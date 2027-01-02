"""Skjutbanans spel som använder WorldScript som världsmotor (källa: worldscript/integrations/skjutbana/worldscript_game.py).

WorldScript och skjutbanan är två fristående produkter. WorldScript vet inget om skjutbanan; det har ett allmänt
värdprotokoll (worldscript/docs/host-protocol.md): ett ramlöst fönster över spelytan, skott på stdin och ett färglager.
Den här filen är skjutbanans sida: den startar WorldScript över den kalibrerade spelytan och skickar vidare det
skjutbanan redan vet (skottljudet och träffen som kameran hittat i duken).

Läggs in i skjutbanan som content/games/worldscript_game.py med en rad i content/menu.json, t.ex.
    {"id": "worldscript_pang", "kind": "item", "type": "game", "title": "PANG! (WorldScript)",
     "script": "content/games/worldscript_game.py", "path": "assets/games/worldscript",
     "led": {"enabled": false}}
Miljövariabler (alla frivilliga):
    WORLDSCRIPT_DIR        WorldScript-projektet (standard /home/jw/worldscript)
    WORLDSCRIPT_GODOT      godot-programmet (standard godot4)
    WORLDSCRIPT_DEMO       demot (standard res://demos/pang/demo.json)
    WORLDSCRIPT_TEXT       en mening i stället för ett demo ("Prylar som dyker upp en i taget, på hösten"):
                           WorldScripts tools/text_to_game.py bygger spelet (demos/genererat/_tal_<hash>), som startas
    WORLDSCRIPT_COLORSAFE  WorldScripts färglager: off | mild | medium | strong (standard off: banorna har
                           redan färger som kameran ser)
    WORLDSCRIPT_FREEZE_S   hur länge bilden står still efter skottljudet (standard 1.4, som hit_freeze)
    WORLDSCRIPT_REWIND_S   hur långt före skottet den frysta bilden är (standard 0.35: skjutbanans PRE-bilder, 0,12-0,20 s
                           före smällen, visar det Godot ritade ca 0,35 s före; prov och bildmatchning 30/12)
    WORLDSCRIPT_WEAPON_PROFILE vapnet (airgun_4_5mm, co2_ar15, co2_pistol); tomt = skjutbanans standard och ljudet
    WORLDSCRIPT_GODOT_ARGS extra flaggor till godot före --path (t.ex. "--audio-driver Dummy" för tysta tester)
    WORLDSCRIPT_VOICE_TEXT      sätts av skjutbanans röststyrning ("skapa spel <mening>" i menyn, bekräftad med ja)
                           tillsammans med WORLDSCRIPT_VOICE_TEXT_TS; läses en gång och bara om den är färsk.
    WORLDSCRIPT_REWIND_BLEND_S  frysbilden som medelvärdet av bilderna inom +-s/2 kring REWIND (standard 0.09: täcker
                           PRE-bildernas ca 80 ms, så en fiende som går blir inget mörkt "hål"; 0 = en bild)
    WORLDSCRIPT_PRESENT    mailbox | off | on: Godots bildkö (standard: projektets vsync); WORLDSCRIPT_MAX_FPS taket
    WORLDSCRIPT_MOTION_REGIONS  1: rita målens konturer under fönstret (skjutbanans rörelsespärr; av som standard);
                           WORLDSCRIPT_MOTION_DELAY_S fördröjningen (0.11)
    WORLDSCRIPT_KINECT     1: skyttens lutning från Kinect (WorldScripts integrations/skjutbana/kinect_lean.py) skickas
                           som "LEAN v" (NATTRONDEN: vägval och kika runt hörn); WORLDSCRIPT_KINECT_MIRROR 1 om
                           Kinect står framför skytten. Bakgrunden (tom bana) sparas med kinect_lean.py --calibrate.
    WORLDSCRIPT_OBJECT_REGIONS  1: objektläge för spel med mål (SKJUTPRYLAR): WorldScripts mål ("[WS] REGIONS")
                           blir skjutbanans träffytor och objektfrågan (täthetsmetoden, som skjutbanans eget
                           Skjutprylar) avgör varje skott: bekräftat mål -> HIT i punkten, annars MISS. Den vanliga
                           träffen är då bara jämförelse. Utan mål på skärmen (mellan skotten) gäller vanliga vägen.

Flöde: skottljudet (audio_peak_detector) -> "SHOT t": WorldScript fryser bilden, så att inget rör sig i duken
medan kameran jämför före och efter. Kamerans träff (hit_input, game_x/game_y i spelytans bildpunkter) ->
"HIT x y w h id sim": WorldScript skjuter genom samma punkt när bilden släpper. Godot avslutas -> menyn.
"""
from __future__ import annotations

import json
from collections import deque
import os
import queue
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

import pygame

from src.engine.scene import SceneSwitch


class WorldScriptGame:
    # vanlig träffdetektering (kameran hittar hålet och ger spelkoordinater)
    shot_input_mode = "PHYSICAL_COORDINATE"
    wants_mouse_simulated_hits = True
    colorsafe = "off"          # pygame-ytan syns inte under Godot-fönstret; WorldScript har ett eget färglager
    precision_flash = "off"    # blixten ritas av pygame och skulle hamna under Godot-fönstret

    def __init__(self, game_root, viewport):
        from src.engine.display_guard import desktop_preview
        self.desktop_preview = desktop_preview is True
        self.viewport = viewport.copy()
        # spelets inställningar: <menyns path>/worldscript.json (demo, colorsafe, freeze_s, rewind_s, dir);
        # miljövariablerna WORLDSCRIPT_* går före. Ett nytt WorldScript-spel = en mapp med den filen + en rad i menu.json.
        self.cfg = {}
        try:
            cfg_path = Path(game_root) / "worldscript.json"
            if cfg_path.is_file():
                self.cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
        except (OSError, ValueError) as exc:
            print(f"[WORLDSCRIPT] worldscript.json ej läst: {exc!r}", flush=True)
        # (2/1) skanningens bilder (referens, mätning, mörkerkarta) sparas för analys i efterhand: "illum_save_dir" i
        # worldscript.json (tom = av); gäller bara om ingen annan redan satt SKJUTBANA_ILLUM_SAVE_DIR
        sd = str(self.cfg.get("illum_save_dir", "") or "")
        if sd and not os.environ.get("SKJUTBANA_ILLUM_SAVE_DIR"):
            os.environ["SKJUTBANA_ILLUM_SAVE_DIR"] = os.path.join(sd, time.strftime("%Y%m%dT%H%M%S"))
            print(f"[WORLDSCRIPT] skanningsbilderna sparas i {os.environ['SKJUTBANA_ILLUM_SAVE_DIR']}", flush=True)
        # en mening från skjutbanans röststyrning ("skapa spel ..." i menyn, bekräftad med ja; src/engine/voice_control.py):
        # tas ur miljön direkt så att den bara gäller detta spel, och bara om den är färsk (högst 30 s gammal)
        self.voice_text = ""
        vt = os.environ.pop("WORLDSCRIPT_VOICE_TEXT", "")
        vts = os.environ.pop("WORLDSCRIPT_VOICE_TEXT_TS", "")
        try:
            if vt.strip() and 0 <= time.time() - float(vts) <= 30:
                self.voice_text = vt.strip()
        except ValueError:
            pass
        self.process = None
        self._dots_sent = 0
        self.font = None
        self.log_path = None
        self._reader = None
        self._events: queue.Queue = queue.Queue(maxsize=256)
        self._launch_pending = False
        self._launch_deadline = 0.0
        self.playable = False
        self.hits_sent = 0
        # objektläget: WorldScripts mål i spelytans bildpunkter och när de syntes första gången (time.time())
        self.object_mode = str(self._opt("object_regions", "false")).lower() in ("1", "true", "yes", "ja")
        self._owner = f"worldscript:{id(self)}"
        self._regions = ()            # ((id, x, y, w, h), ...)
        self._regions_ts = None
        # rörelsespärren: skjutbanans render_motion fångar pygame-ytan, som under WorldScript-fönstret annars står
        # still ("stilla" i stället för "vet inte"). Målens konturer ritas där, fördröjda så att de ligger i samma
        # tidsläge som skjutbanans egna bilder: Godot når kameran ca 0,22 s efter ritningen, pygame ca 0,11 s.
        self.motion_regions = str(self._opt("motion_regions", "false")).lower() in ("1", "true", "yes", "ja")
        self.motion_delay_s = float(self._opt("motion_delay_s", "0.11"))
        self._motion_hist = deque(maxlen=64)   # (time.time(), regions)
        self._object_results: queue.Queue = queue.Queue(maxsize=64)
        self._object_done: dict = {}  # shot_id -> "hit" | "miss" | "ordinary" (svaret har skickats)
        self._ordinary: dict = {}     # shot_id -> HIT-raden från den vanliga vägen (jämförelse, reserv)
        self._ordinary_q: queue.Queue = queue.Queue(maxsize=64)
        self._await_ordinary: dict = {}   # shot_id -> tidsgräns: objektfrågan saknade bild, vänta på vanliga vägen
        self._size_warned = False
        self._kinect = None
        self._lean_sent = 0.0
        # vapnet som skjuter (weapon_profile: airgun_4_5mm, co2_ar15, co2_pistol): skjutbanan läser det som spelets
        # uttryckliga val (källa "game"), så att ljudmodellen inte byter vapen mitt i passet (NATTRONDEN 2026-12-30:
        # luftgevär klassat som CO2 med spelets ljud på högt). Tomt = skjutbanans standard + ljudet avgör.
        wp = str(self._opt("weapon_profile", "")).strip().lower()
        if wp:
            self.weapon_profile = wp
        # skanningen (scan): efter varje skott sveper skjutbanans grå rand över spelytan och jämför med förra svepet,
        # så att ett nytt hål syns även där spelbilden är mörk (en mörk zombie: hålet syns inte i spelbilden).
        # Randen ritas av skjutbanan ovanpå Godot-fönstret (x11_overlay: värdens fönster överst, bortklippt utom
        # randen); WorldScript står fryst med VHS-utseende och paussymbol medan den pågår (SCAN/HOLD), och ett nytt
        # hål som skanningen hittar blir träffen när den vanliga vägen inte hittade något.
        self.scan = str(self._opt("scan", "false")).lower() in ("1", "true", "yes", "ja")
        self._overlay = None
        self._shot = None             # senaste skottet: peak, hit (vanliga vägen skickade HIT), scan_on, done
        self._scan_seq = 0
        self._scan_known: list = []   # spelpunkter för hål som redan avgjorts (räknas inte igen)
        self._hold_sent = 0.0
        self._ref_prev = None         # skanningens belysta bild före skottet (kopia), för fiendens yta
        if self.scan:
            self.illum_assist = "scan"
            self.illum_settle_s = float(self._opt("scan_settle_s", "0.6"))
            self.illum_ignore_scanner_events = True
            self.illum_diagnostics = False
            # långsammare svep och större marginal vid randens kant än PANG: fler belysta bilder per punkt och färre
            # falska rader i randens kant (NATTRONDEN 2026-12-30: rader av 0,07-blobbar i samma höjd trängde undan hålet)
            self.illum_scan_s = float(self._opt("scan_s", "1.0"))
            # randen högre än spelytan (1,3): mitt i svepet är hela ytan grå på en gång, så varje punkt ända ut i
            # kanterna får flera belysta bilder (30/12: låga krypare vid nederkanten var svåra att hitta)
            self.illum_scan_band = float(self._opt("scan_band", "1.3"))
            self.illum_level = int(self._opt("scan_level", "200"))
            self.illum_select_margin = float(self._opt("scan_margin", "0.08"))
            self.scan_min_dark = float(self._opt("scan_min_dark", "0.09"))
            self.illum_edge_margin_px = 6
            # (2/2) spelets egna hålkrav till skjutbanans skanning (illum_assist läser illum_min_darkening, illum_noise_k,
            # illum_min_mass) och till regionregeln: "scan_profile" i worldscript.json, t.ex. {"min_darkening": 0.05,
            # "noise_k": 8, "min_mass": 0.35, "region": {"min_dark": 0.03, "noise_k": 1.25, "unique_k": 1.35,
            # "strong": 0.035, "strong_k": 1.25}} (Codex-testbänken 2/1 med riktiga CO2-hål: fler hål, 0 falsklarm
            # på de skottfria proven). Tom = skjutbanans standard.
            prof = self.cfg.get("scan_profile") or {}
            for key in ("min_darkening", "noise_k", "min_mass"):
                if key in prof:
                    setattr(self, "illum_" + key, float(prof[key]))
            reg = prof.get("region") or {}
            for key, attr in (("min_dark", "REGION_MIN_DARK"), ("noise_k", "REGION_NOISE_K"), ("unique_k", "REGION_UNIQUE_K"),
                              ("strong", "REGION_STRONG"), ("strong_k", "REGION_STRONG_K")):
                if key in reg:
                    setattr(self, attr, float(reg[key]))
            if prof:
                print(f"[WORLDSCRIPT] skanningens profil: {prof} (topp minst {self.scan_min_dark})", flush=True)

    # skanningens krav på ett hål. PANG kräver 0,15, men NATTRONDENs riktiga hål (luftgevär) var 0,11-0,12 mörkare
    # under randen (2026-12-30, hålet bekräftat med en grå bild); brus och randkantsrader 0,065-0,078
    SCAN_MIN_DARKENING = 0.09
    SCAN_MAX_MASS = 30.0

    def illum_wants_measure(self, peak_ts):
        # varje skott skannas (pausen är en del av spelet; referensen hålls aktuell); inte i pausen mellan banorna
        # (tejp som rivs och slag mot tavlan låter som skott)
        return not getattr(self, "_board_pause", False)

    # ---------------------------------------------------------------- livscykel
    def on_enter(self):
        from src.engine.input.hit_input import hit_input
        from src.engine.audio.audio_peak_detector import audio_peak_detector
        self.font = pygame.font.Font(None, 27)
        hit_input.subscribe(self._on_hit)
        audio_peak_detector.subscribe(self._on_audio_peak)
        if self.object_mode:
            from src.engine.events import event_bus
            event_bus.subscribe(self._on_object_event)
        # kalibrera innan WorldScript-fönstret täcker markörerna (som skyttegraven)
        self._launch_deadline = time.monotonic() + 12.0
        self._launch_pending = True
        try:
            from src.engine.startup_calibration import auto_calibration
            if auto_calibration.enabled() and not self.desktop_preview:
                auto_calibration.request("game_start", delay_s=0.3)
        except Exception as exc:
            print(f"[WORLDSCRIPT] kalibrering ej startad: {exc!r}", flush=True)

    def _calibration_idle(self):
        try:
            from src.engine.startup_calibration import auto_calibration
            return auto_calibration.pending_reason is None
        except Exception:
            return True

    def _launch(self):
        self._launch_pending = False
        ws = Path(self._opt("dir", "/home/jw/worldscript"))
        godot = self._opt("godot", "godot4")
        demo = self._opt("demo", "res://demos/pang/demo.json")
        text = self.voice_text or self._opt("text", "").strip()
        if text:
            built = self._demo_from_text(ws, text)
            if built is None:
                print(f"[WORLDSCRIPT] meningen blev inget spel, kör {demo}: {text!r}", flush=True)
            demo = built or demo
        colorsafe = self._opt("colorsafe", "off")
        x, y = 0, 0
        try:
            from src.engine.display_window import display_window
            x, y = display_window().position
        except Exception:
            pass
        vp = self.viewport
        window = f"{int(x) + vp.left},{int(y) + vp.top},{vp.width},{vp.height}"
        extra = os.environ.get("WORLDSCRIPT_GODOT_ARGS", "").split()   # t.ex. "--audio-driver Dummy" i tester
        if str(self._opt("max_fps", "")).strip():
            extra += ["--max-fps", str(self._opt("max_fps", "")).strip()]
        args = [godot, *extra, "--path", str(ws), "--", "--demo", demo, "--window", window, "--stdin-shots",
                "--colorsafe", colorsafe]
        present = str(self._opt("present", "")).strip()
        if present:
            args += ["--present", present]   # mailbox: kortare bildkö till duken (provas mot kameran)
        if str(self._opt("still", "false")).lower() in ("1", "true", "yes", "ja"):
            args.append("--still")   # inga ständiga animationer, om kameran ser rörelse som hål
        log_dir = Path("/data/skjutbana")
        if not log_dir.is_dir() or not os.access(log_dir, os.W_OK):
            log_dir = Path(tempfile.gettempdir())
        self.log_path = log_dir / "worldscript_game.log"
        logfile = open(self.log_path, "w", encoding="utf-8")
        try:
            self.process = subprocess.Popen(args, cwd=str(ws), stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                            stderr=subprocess.STDOUT, bufsize=0, start_new_session=True)
        except OSError as ex:
            # godot4 saknas eller går inte att starta: tillbaka till menyn i stället för att krascha skjutbanan
            logfile.write(f"kunde inte starta Godot: {ex}\n")
            logfile.close()
            self.process = None
            print(f"[WORLDSCRIPT] kunde inte starta Godot: {ex}", flush=True)
            return False
        proc = self.process

        def read():
            try:
                log_ok = True
                for raw in proc.stdout:
                    line = raw.decode("utf-8", errors="replace")
                    if log_ok:
                        try:
                            logfile.write(line)
                            logfile.flush()
                        except Exception as ex:
                            # full disk: sluta logga men fortsätt tömma röret (annars fastnar Godot i print)
                            log_ok = False
                            print(f"[WORLDSCRIPT] loggen gick inte att skriva ({ex}); fortsätter utan logg", flush=True)
                    if line.startswith("[WS] "):
                        ev = line[5:].strip()
                        try:
                            self._events.put_nowait(ev)
                        except queue.Full:
                            # REGIONS kommer ofta och får tappas; PAUSE, RESUME, PLAYABLE m.fl. får inte det
                            if not ev.startswith("REGIONS"):
                                try:
                                    self._events.put(ev, timeout=2.0)
                                except queue.Full:
                                    print(f"[WORLDSCRIPT] tappade händelsen {ev[:40]}", flush=True)
            finally:
                try:
                    logfile.close()
                except Exception:
                    pass
        self._reader = threading.Thread(target=read, name="worldscript-out", daemon=True)
        self._reader.start()
        os.set_blocking(self.process.stdin.fileno(), False)
        self._send("FREEZE %s\n" % self._opt("freeze_s", "1.4"))
        self._send("REWIND %s\n" % self._opt("rewind_s", "0.35"))
        # frysbilden som medelvärdet av bilderna inom +-blend/2: skjutbanans PRE är 3 bilder över ca 80 ms
        self._send("BLEND %s\n" % self._opt("rewind_blend_s", "0.09"))
        if str(self._opt("kinect", "false")).lower() in ("1", "true", "yes", "ja"):
            self._start_kinect(ws)
        print(f"[WORLDSCRIPT] startad i {window}: {demo} ({'worldscript.json' if self.cfg else 'standard'}); logg {self.log_path}", flush=True)

    def _start_kinect(self, ws):
        """Kinect-läsaren från WorldScript (fristående modul); utan Kinect eller libfreenect: ingen lutning."""
        try:
            import importlib.util
            spec = importlib.util.spec_from_file_location("kinect_lean", str(ws / "integrations" / "skjutbana" / "kinect_lean.py"))
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            mirror = str(self._opt("kinect_mirror", "false")).lower() in ("1", "true", "yes", "ja")
            # kinect_mode "lean" (lutning mot där man ställde sig) eller "position" (höger/vänster om kinect_center_m,
            # t.ex. i en dörröppning); en arm rakt ut åt sidan väljer alltid det hållet
            kmode = str(self._opt("kinect_mode", "lean")).strip().lower()
            center = float(self._opt("kinect_center_m", "0") or 0.0)
            self._kinect = mod.KinectLean(mirror=mirror, mode=kmode, center_m=center).start()
            print(f"[WORLDSCRIPT] Kinect: {kmode} på (spegelvänd {mirror}, mitt {center:+.2f} m)", flush=True)
        except Exception as exc:
            print(f"[WORLDSCRIPT] Kinect gick inte att starta: {exc!r}", flush=True)
            self._kinect = None

    def _send_lean(self):
        k = self._kinect
        if k is None or self.process is None:
            return
        if getattr(self, "_board_pause", False) and getattr(k, "hand_up", False) and time.monotonic() - getattr(self, "_enter_sent", 0.0) > 3.0:
            if self._send("KEY ENTER\n") is not False:
                self._enter_sent = time.monotonic()
            print("[WORLDSCRIPT] handen upp: fortsätter", flush=True)
        now = time.monotonic()
        if now - self._lean_sent < 0.05:
            return
        self._lean_sent = now
        if k.value is not None:
            self._send("LEAN %.2f\n" % k.value)

    def on_exit(self):
        from src.engine.input.hit_input import hit_input
        from src.engine.audio.audio_peak_detector import audio_peak_detector
        hit_input.unsubscribe(self._on_hit)
        audio_peak_detector.unsubscribe(self._on_audio_peak)
        if self._kinect is not None:
            self._kinect.stop()
            self._kinect = None
        if self._overlay is not None:
            self._overlay.stop()
            self._overlay = None
        if self.object_mode:
            from src.engine.events import event_bus
            event_bus.unsubscribe(self._on_object_event)
        if self.process is None:
            return
        if self.process.poll() is None:
            self._send("QUIT\n")
            try:
                self.process.wait(timeout=3)
            except subprocess.TimeoutExpired:
                self.process.terminate()
                try:
                    self.process.wait(timeout=2)
                except subprocess.TimeoutExpired:
                    self.process.kill()
        self.process = None

    # ---------------------------------------------------------------- skott och träffar
    def _send(self, line: str) -> bool:
        if self.process is None or self.process.poll() is not None:
            return False
        try:
            os.write(self.process.stdin.fileno(), line.encode("ascii"))
            return True
        except (BlockingIOError, BrokenPipeError, OSError):
            return False

    def _on_audio_peak(self, event):
        if getattr(self, "_board_pause", False):
            return   # pausen mellan banorna: tavlan lappas, inga skott
        # skottet hördes: WorldScript står still och visar bilden från REWIND före skottet (som skyttegraven),
        # så att kameran ser samma bild före och efter skottet; åldern låter WorldScript räkna från skottet
        try:
            t = float(event.timestamp)
        except (TypeError, ValueError, AttributeError):
            t = time.time()
        age = min(max(time.time() - t, 0.0), 0.4)
        # (2/1) varje CO2-skott ger två ljudtoppar 0,065-0,085 s isär (knallen och kulan i duken/ekot; körningarna
        # 1/1 kväll: serierna hade 2, 4, 6 toppar för 1, 2, 3 skott, riktiga skott >= ~0,17 s isär): den andra är
        # samma skott
        pair_s = float(self._opt("pair_s", 0.13))
        prev = getattr(self, "_shot_peak_t", None)
        if prev is not None and 0.0 <= t - prev < pair_s:
            return
        self._shot_peak_t = t
        sh = self._shot
        burst_s = float(self._opt("burst_s", 1.0))
        if self.scan and sh is not None and not sh["done"]:
            if t - sh["peak"] <= burst_s:
                # (1/1 kväll) dubbel- och trippelskott: alla räknas, skanningen får ge lika många träffar
                sh["n"] += 1
                sh["last"] = t
            else:
                # pausen har synts (~1 s): skott nu är fusk och räknas inte
                sh["late"] += 1
                print(f"[WORLDSCRIPT] skott i pausen ({t - sh['peak']:.2f} s efter seriens första): räknas inte", flush=True)
                return
        elif self.scan:
            self._shot = dict(peak=t, last=t, n=1, late=0, hits=0, hit=False, scan_on=False, done=False,
                              regions=tuple(self._regions))
        self._send(f"SHOT {t:.6f} {age:.4f}\n")
        self._last_peak = t   # VHS-bilden först när det varit tyst 0,55 s

    def _on_hit(self, hit):
        gx = float(getattr(hit, "game_x", -1.0))
        gy = float(getattr(hit, "game_y", -1.0))
        if not (0.0 <= gx <= self.viewport.width and 0.0 <= gy <= self.viewport.height):
            return
        sid0 = getattr(hit, "shot_id", None)
        if self.object_mode and not getattr(hit, "is_simulated", False) and self._object_owned(sid0):
            # objektfrågan avgör det här skottet (som skjutbanans Skjutprylar): den vanliga träffen är jämförelse,
            # och reserv när objektfrågan inte hade någon bild före skottet
            # (kan komma från täthetssökningens tråd: update() tar hand om den, som objektfrågans svar)
            line = f"HIT {gx:.2f} {gy:.2f} {self.viewport.width} {self.viewport.height} {sid0} 0\n"
            try:
                self._ordinary_q.put_nowait((int(sid0), line))
            except queue.Full:
                pass
            print(f"[WORLDSCRIPT] vanlig träff {gx:.1f},{gy:.1f} (jämförelse, objektfrågan avgör)", flush=True)
            return
        sh = self._shot
        if sh is not None and not getattr(hit, "is_simulated", False):
            if sh.get("scan_hit"):
                return   # skanningen har redan gett seriens träffar
            if sh["hits"] >= sh["n"]:
                print("[WORLDSCRIPT] träff utöver seriens skott (skott i pausen): räknas inte", flush=True)
                return
            sh["hits"] += 1
            sh["hit"] = True
            self._scan_known.append((gx, gy))
        self.hits_sent += 1
        sid = getattr(hit, "shot_id", None) or f"h{self.hits_sent}"
        sim = 1 if getattr(hit, "is_simulated", False) else 0
        # punkten inne i en fiende som syntes när skottet gick: spelet får ta fienden om strålen går nära kroppen
        # (30/12: en vanlig träff i zombiens ruta blev "regel i väggen" strax bredvid kroppen)
        near = ""
        if sh is not None and not getattr(hit, "is_simulated", False):
            for rid, x, y, w, h in sh.get("regions") or ():
                if x <= gx <= x + w and y <= gy <= y + h:
                    near = f" near={rid}"
                    break
        self._send(f"HIT {gx:.2f} {gy:.2f} {self.viewport.width} {self.viewport.height} {sid} {sim}{near}\n")

    # ---------------------------------------------------------------- objektläget
    def _object_owned(self, shot_id) -> bool:
        """Hade skottet våra träffytor när det gick (då kör skjutbanan objektfrågan över dem)?"""
        if shot_id is None:
            return False
        try:
            from src.engine.input.hit_regions import hit_context_snapshot_for_shot
            snap = hit_context_snapshot_for_shot(int(shot_id))
        except Exception:
            return False
        return snap is not None and any(getattr(r, "metadata", {}).get("ws_owner") == self._owner
                                        for r in getattr(snap, "game_regions", ()))

    def _on_object_event(self, message):
        # kan komma från en annan tråd: svaret tas om hand i update()
        if isinstance(message, dict) and message.get("event") == "physical.object_result":
            try:
                self._object_results.put_nowait(message.get("data") or {})
            except queue.Full:
                pass

    # objektfrågan hade ingen bild av målen före skottet (de syntes nyss): då avgör den vanliga vägen
    _SURFACE_REASONS = ("no_causal_recent_surface", "recent_surface_too_old", "missing_frozen_camera_regions_or_transform",
                        "board_audit_active")

    def _our_rects(self, sid):
        try:
            from src.engine.input.hit_regions import hit_context_snapshot_for_shot
            snap = hit_context_snapshot_for_shot(int(sid))
        except Exception:
            return []
        return [(r.x, r.y, r.x + r.width, r.y + r.height) for r in getattr(snap, "game_regions", ())
                if getattr(r, "metadata", {}).get("ws_owner") == self._owner]

    def _object_result(self, physical):
        """Ett slutligt svar från objektfrågan. En bekräftad punkt i något av målen -> HIT där (WorldScript avgör
        själv vilket mål: strålen och kantregeln, även där två måls rektanglar överlappar); objektfrågan utan bild
        före skottet -> den vanliga träffen; annars -> MISS (en bom)."""
        if physical.get("final", True) is not True:
            return
        if physical.get("paired_follower_of") or physical.get("gameplay_owner") is False:
            return   # ett eko av samma skott (två ljudtoppar): det första svaret gäller
        try:
            sid = int(physical.get("shot_id"))
        except (TypeError, ValueError):
            return
        if sid in self._object_done or sid in self._await_ordinary or not self._object_owned(sid):
            return
        decision = physical.get("object_decision") or {}
        rects = self._our_rects(sid)
        cands = [decision.get("hypothesis") or {}] + list(physical.get("hypotheses") or ())[:3]
        pick = None
        for h in cands:
            xy = h.get("game_xy") if isinstance(h, dict) else None
            if h.get("confirmed") and xy is not None and any(x0 <= xy[0] <= x1 and y0 <= xy[1] <= y1 for x0, y0, x1, y1 in rects):
                pick = (float(xy[0]), float(xy[1]))
                break
        reason = str(decision.get("reason") or physical.get("reason") or "")
        if pick is not None:
            self._object_done[sid] = "hit"
            self.hits_sent += 1
            self._send(f"HIT {pick[0]:.2f} {pick[1]:.2f} {self.viewport.width} {self.viewport.height} {sid} 0\n")
            print(f"[WORLDSCRIPT] objektfrågan: {decision.get('state')} {decision.get('object_id') or reason} vid "
                  f"{pick[0]:.1f},{pick[1]:.1f} (skott {sid})", flush=True)
        elif any(r in reason for r in self._SURFACE_REASONS):
            line = self._ordinary.pop(sid, None)
            if line is not None:
                self._object_done[sid] = "ordinary"
                self.hits_sent += 1
                self._send(line)
                print(f"[WORLDSCRIPT] objektfrågan saknade bild ({reason}): vanliga träffen (skott {sid})", flush=True)
            else:
                self._await_ordinary[sid] = time.monotonic() + 2.0
                print(f"[WORLDSCRIPT] objektfrågan saknade bild ({reason}): väntar på vanliga träffen (skott {sid})", flush=True)
        else:
            self._object_done[sid] = "miss"
            self._send(f"MISS {sid}\n")
            print(f"[WORLDSCRIPT] objektfrågan: {decision.get('state', '?')} ({reason}), bom (skott {sid})", flush=True)
        while len(self._object_done) > 256:
            self._object_done.pop(next(iter(self._object_done)))

    def _take_ordinary(self):
        while True:
            try:
                sid, line = self._ordinary_q.get_nowait()
            except queue.Empty:
                return
            if sid in self._await_ordinary and sid not in self._object_done:
                self._await_ordinary.pop(sid, None)
                self._object_done[sid] = "ordinary"
                self.hits_sent += 1
                self._send(line)
                print(f"[WORLDSCRIPT] objektfrågan saknade bild: vanliga träffen (skott {sid})", flush=True)
                continue
            self._ordinary[sid] = line
            while len(self._ordinary) > 64:
                self._ordinary.pop(next(iter(self._ordinary)))

    def _expire_waits(self):
        now = time.monotonic()
        for sid, until in list(self._await_ordinary.items()):
            if now > until:
                self._await_ordinary.pop(sid, None)
                self._object_done[sid] = "miss"
                self._send(f"MISS {sid}\n")
                print(f"[WORLDSCRIPT] ingen vanlig träff heller: bom (skott {sid})", flush=True)

    def _parse_regions(self, ev: str):
        """'REGIONS w h n [id x y bw bh]...' i WorldScripts fönster -> spelytans bildpunkter."""
        a = ev.split()
        try:
            w, h, n = float(a[1]), float(a[2]), int(a[3])
            if abs(w / max(h, 1.0) - self.viewport.width / max(self.viewport.height, 1)) > 0.01:
                # WorldScripts fönster har inte spelytans form ([WS] WINDOW ... FEL): bilden ligger inte där
                # kalibreringen tror, så inga ytor (den vanliga vägen gäller)
                if not self._size_warned:
                    self._size_warned = True
                    print(f"[WORLDSCRIPT] VARNING: WorldScripts yta {w:.0f}x{h:.0f} har inte spelytans form "
                          f"{self.viewport.width}x{self.viewport.height}: objektläget av", flush=True)
                self._regions, self._regions_ts = (), None
                return
            sx, sy = self.viewport.width / max(w, 1.0), self.viewport.height / max(h, 1.0)
            out = tuple((a[4 + 5 * i], float(a[5 + 5 * i]) * sx, float(a[6 + 5 * i]) * sy,
                         float(a[7 + 5 * i]) * sx, float(a[8 + 5 * i]) * sy) for i in range(n))
        except (IndexError, ValueError):
            return
        ids_before = {r[0] for r in self._regions}
        self._regions = out
        self._motion_hist.append((time.time(), out))
        if out and (not ids_before or {r[0] for r in out} != ids_before):
            # bilden med målen syns i duken först en eller ett par bildrutor senare
            self._regions_ts = time.time() + 0.1
        elif not out:
            self._regions_ts = None

    # ---------------------------------------------------------------- scenen
    def update(self, dt):
        if self._launch_pending:
            if self._calibration_idle() or time.monotonic() > self._launch_deadline:
                if self._launch() is False:
                    from src.engine.scenes.menu import MenuScene
                    return SceneSwitch(MenuScene())
            return None
        while True:
            try:
                ev = self._events.get_nowait()
            except queue.Empty:
                break
            if ev.startswith("PLAYABLE"):
                self.playable = True
                if self.scan and self._overlay is None:
                    self._start_overlay()
            elif ev.startswith("HIT") or ev.startswith("MISS"):
                print(f"[WORLDSCRIPT] {ev}", flush=True)
            elif ev.startswith("REGIONS"):
                self._parse_regions(ev)
            elif ev.startswith("PAUSE board"):
                # paus mellan banorna: tavlan lappas; Enter (skjutbanans tangentbord) eller handen upp fortsätter
                self._board_pause = True
                self._shot = None
                self._send("SCAN 0\n")       # en skanning som pågick när pausen kom ska inte ligga kvar
                self._send("MARKS CLEAR\n")
                print("[WORLDSCRIPT] paus: tavlan kan lappas (Enter eller handen upp fortsätter)", flush=True)
            elif ev.startswith("PATCH light"):
                # radion har sagt sitt: duken lyser vit så att man ser att lappa, och hålen ringas in
                if self._overlay is None:
                    self._start_overlay()
                self._patch = dict(phase="white", t=time.time(), holes=[], n=-1)
            elif ev.startswith("RESUME board"):
                self._patch = None
                self._board_pause = False
                self._shot = None
                self._ref_prev = None
                self._send("SCAN 0\n")
                self._send("MARKS CLEAR\n")
                # (1/1 kväll) ingen ny jämförelsebild här: den gav två vita svep över bilden vid varje banstart utan
                # skott. Lappade hål ljusnar (räknas inte som nya); flyttad tavla ger en ogiltig mätning, och då tar
                # skjutbanan själv en ny referens. Bara VHS-skanningen när man faktiskt skjuter.
                if str(self._opt("scan_reset_on_resume", "false")).lower() in ("1", "true", "yes", "ja"):
                    try:
                        from src.engine.illum_assist import illum_assist
                        illum_assist.reset()
                    except Exception:
                        pass
                print("[WORLDSCRIPT] fortsätter efter pausen", flush=True)
        self._take_ordinary()
        while True:
            try:
                self._object_result(self._object_results.get_nowait())
            except queue.Empty:
                break
        self._take_ordinary()
        self._expire_waits()
        if self.scan:
            self._scan_step()
        self._holes_check_step()
        self._patch_step()
        self._forward_test_holes()
        self._send_lean()
        if self.process is not None and self.process.poll() is not None:
            print(f"[WORLDSCRIPT] avslutades: {self.process.returncode}", flush=True)
            from src.engine.scenes.menu import MenuScene
            return SceneSwitch(MenuScene())
        return None

    # ---------------------------------------------------------------- lappningen (pausen mellan banorna)
    # Duken lyser vit (överlägget ovanpå Godot). Var 2:e sekund: vit en stund medan kameran letar hål (bara tydliga:
    # PATCH_MIN_D gråsteg), sedan röda ringar runt dem, pausikonen och en uppsträckt hand (= räck upp handen när du är
    # klar). Ett lappat hål syns inte längre och ringen försvinner vid nästa varv.
    PATCH_WHITE_S = 0.7
    PATCH_MARK_S = 1.3
    PATCH_MIN_D = 6.0

    def _patch_step(self):
        p = getattr(self, "_patch", None)
        if p is None:
            return
        now = time.time()
        if p["phase"] == "white" and now - p["t"] >= self.PATCH_WHITE_S:
            try:
                holes = self._find_holes(p["t"] + 0.35, now, 20, min_d=self.PATCH_MIN_D)
            except Exception as exc:
                holes = p["holes"]
                if not p.get("err"):
                    p["err"] = True
                    print(f"[WORLDSCRIPT] lappningen: hålen gick inte att hitta: {exc!r}", flush=True)
            if len(holes) != p["n"]:
                print(f"[WORLDSCRIPT] lappningen: {len(holes)} hål att lappa", flush=True)
            p.update(phase="marks", t=now, holes=holes, n=len(holes))
        elif p["phase"] == "marks" and now - p["t"] >= self.PATCH_MARK_S:
            p.update(phase="white", t=now)

    def _draw_patch(self, screen, vr):
        x0, y0, w, h = vr
        screen.fill((self.HC_GREY,) * 3, vr)
        p = self._patch
        if p["phase"] != "marks":
            return
        r = max(10, int(0.035 * h))
        for x, y, _d in p["holes"]:
            c = (int(x0 + x), int(y0 + y))
            pygame.draw.circle(screen, (0, 0, 0), c, r + 3, 7)
            pygame.draw.circle(screen, (230, 20, 20), c, r, 4)
        # pausikonen (som i skanningen) uppe till höger
        bw, bh = max(6, int(0.022 * h)), int(0.09 * h)
        px, py = x0 + w - int(0.06 * h) - 3 * bw, y0 + int(0.05 * h)
        for k in (0, 2):
            pygame.draw.rect(screen, (40, 40, 40), (px + k * bw, py, bw, bh))
        # en uppsträckt hand nederst i mitten: räck upp handen (eller Enter) när tavlan är lappad
        u = max(3, int(0.012 * h))
        hx, hy = x0 + w // 2, y0 + h - int(0.06 * h)
        col = (40, 40, 40)
        pygame.draw.rect(screen, col, (hx - 4 * u, hy - 6 * u, 8 * u, 6 * u), border_radius=2 * u)
        for k, ln in enumerate((7, 9, 8.5, 6.5)):
            pygame.draw.rect(screen, col, (hx - 4 * u + k * 2 * u, hy - 6 * u - int(ln * u), int(1.6 * u), int(ln * u) + u),
                             border_radius=u)
        pygame.draw.polygon(screen, col, [(hx - 4 * u, hy - 4 * u), (hx - 7 * u, hy - 8 * u), (hx - 5.6 * u, hy - 8.8 * u),
                                          (hx - 3 * u, hy - 5.5 * u)])

    # ---------------------------------------------------------------- hålkontrollen (H)
    # Spelet fryses, skjutbanan lägger en jämnt grå yta över spelytan (ovanpå Godot, x11_overlay) och kameran letar
    # hål i duken; sedan ritar WorldScript ett hårkors på varje hål (MARK). Sitter korsen på hålen stämmer hela kedjan
    # kamera -> spelkoordinater -> Godot -> projektor -> duk. H igen: bort med korsen, spelet fortsätter.
    HC_GREY = 255           # vit: mest ljus bakom hålen (kameran ~210, inte mättad med exponeringen 167)
    HC_SETTLE_S = 0.45
    HC_COLLECT_S = 0.8

    def _holes_check_toggle(self):
        hc = getattr(self, "_hc", None)
        if hc is not None:
            self._hc = None
            self._send("MARKS CLEAR\n")
            print("[WORLDSCRIPT] hålkontrollen av", flush=True)
            return
        if self._overlay is None:
            self._start_overlay()
        self._hc = dict(phase="grey", t0=time.time())
        self._send(f"SHOT {time.time():.6f} 0\n")
        print("[WORLDSCRIPT] hålkontrollen: grå yta, kameran letar hål", flush=True)

    def _holes_check_step(self):
        hc = getattr(self, "_hc", None)
        if hc is None:
            return
        now = time.time()
        if now - self._hold_sent > 0.15:
            self._hold_sent = now
            self._send("HOLD 0.5\n")
        if hc["phase"] != "grey" or now - hc["t0"] < self.HC_SETTLE_S + self.HC_COLLECT_S:
            return
        hc["phase"] = "marks"
        try:
            holes = self._find_holes(hc["t0"] + self.HC_SETTLE_S, hc["t0"] + self.HC_SETTLE_S + self.HC_COLLECT_S,
                                     int(self._opt("holes_expected", "10")))
        except Exception as exc:
            print(f"[WORLDSCRIPT] hålkontrollen gick inte: {exc!r}", flush=True)
            holes = []
        self._send("MARKS CLEAR\n")
        for x, y, d in holes:
            self._send(f"MARK {x:.1f} {y:.1f} {self.viewport.width} {self.viewport.height}\n")
        print(f"[WORLDSCRIPT] hålkontrollen: {len(holes)} hål " + ", ".join(f"({x:.0f},{y:.0f} {d:.0f})" for x, y, d in holes), flush=True)

    def _find_holes(self, t0, t1, n_max=10, min_d=2.0):
        """Hål i duken: de n_max mörkaste fläckarna (minst 25 kamerapunkter isär) i kamerans bilder av den ljusa ytan
        -> spelytans punkter (x, y, kontrast). Nya hål i rena papper är svaga (4-20 gråsteg; bruset ~2,5)."""
        import numpy as np
        import cv2
        from src.engine.camera.camera_manager import camera_manager
        from src.engine.illum_assist import _game_to_camera, _camera_to_game
        frames = [f for f in camera_manager.get_ring_snapshot() if t0 <= f.timestamp <= t1]
        if len(frames) < 3:
            raise RuntimeError(f"för få kamerabilder ({len(frames)})")
        w, h = self.viewport.width, self.viewport.height
        pts = [_game_to_camera(x, y) for x, y in ((0, 0), (w, 0), (w, h), (0, h))]
        if any(p is None for p in pts):
            raise RuntimeError("ingen kalibrering kamera <-> spelyta")
        xs, ys = [p[0] for p in pts], [p[1] for p in pts]
        x0, y0 = max(0, int(min(xs)) - 5), max(0, int(min(ys)) - 5)
        x1, y1 = int(max(xs)) + 5, int(max(ys)) + 5
        img = np.median(np.stack([cv2.cvtColor(f.frame_bgr[y0:y1, x0:x1], cv2.COLOR_BGR2GRAY) for f in frames]), axis=0).astype(np.float32)
        img = cv2.GaussianBlur(img, (0, 0), 1.0)
        mk = np.zeros(img.shape, np.uint8)
        cv2.fillPoly(mk, [np.array([[p[0] - x0, p[1] - y0] for p in pts], np.int32)], 1)
        mk = cv2.erode(mk, np.ones((21, 21), np.uint8)).astype(bool)
        loc = np.where(mk, img - cv2.GaussianBlur(img, (0, 0), 9), 0.0)
        base = loc.copy()
        out = []
        tries = 0
        while len(out) < n_max and tries < 200:
            tries += 1
            yy, xx = np.unravel_index(int(loc.argmin()), loc.shape)
            d = -float(loc[yy, xx])
            if d < min_d:
                break
            # bara själva fläcken spärras (två hål kan sitta tätt: 30/12 missades ett hål 25 punkter från ett annat)
            loc[max(0, yy - 7):yy + 8, max(0, xx - 7):xx + 8] = 0.0
            # formen vid halva djupet: ett hål är litet och runt; en tejpkant eller en bokstav är avlång
            a0, b0 = max(0, yy - 20), max(0, xx - 20)
            win = (base[a0:yy + 21, b0:xx + 21] < -d / 2).astype(np.uint8)
            n_, lab_, st_, _ = cv2.connectedComponentsWithStats(win)
            k_ = lab_[yy - a0, xx - b0]
            bw, bh = int(st_[k_][2]), int(st_[k_][3])
            if max(bw, bh) > 14 or max(bw, bh) > 2.5 * max(1, min(bw, bh)):
                continue
            g = _camera_to_game(float(xx + x0), float(yy + y0))
            if g is not None and 0 <= g[0] <= w and 0 <= g[1] <= h:
                out.append((float(g[0]), float(g[1]), d))
        return out

    # ---------------------------------------------------------------- skanningen
    def _start_overlay(self):
        try:
            import importlib.util
            ws = Path(self._opt("dir", "/home/jw/worldscript"))
            spec = importlib.util.spec_from_file_location("x11_overlay", str(ws / "integrations" / "skjutbana" / "x11_overlay.py"))
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            self._overlay = mod.Overlay(pygame.display.get_wm_info()["window"]).start()
            print(f"[WORLDSCRIPT] skanningsranden ovanpå WorldScript: {'på' if self._overlay.ok else 'X11 saknas'}", flush=True)
        except Exception as exc:
            print(f"[WORLDSCRIPT] fönsterformen gick inte: {exc!r}", flush=True)
            self._overlay = None

    def _band_rect(self):
        """Randens rader just nu (samma geometri som skjutbanans illum_assist), i fönstrets bildpunkter, med marginal."""
        try:
            from src.engine.illum_assist import illum_assist, SCAN_BAND, SCAN_S
        except Exception:
            return None
        info = illum_assist.pass_info or {}
        if illum_assist.state != "pass" or info.get("mode") != "scan":
            return None
        rx, ry, rw, rh = info.get("rect") or (0.0, 0.0, self.viewport.width, self.viewport.height)
        band = info.get("band", SCAN_BAND) * rh
        u = min(1.0, max(0.0, (time.time() - illum_assist.t0) / info.get("scan_s", SCAN_S)))
        if info.get("_u") is not None:
            u = max(u, float(info["_u"]))
        c = self.viewport.top + ry - band / 2 + (rh + band) * u
        pad = 0.12 * band
        y0, y1 = max(self.viewport.top + ry, c - band / 2 - pad), min(self.viewport.top + ry + rh, c + band / 2 + pad)
        if y1 <= y0:
            return None
        return (self.viewport.left + rx, y0, rw, y1 - y0)

    # fiendens yta: ett nytt hål inne i en fiende som syntes när skottet gick. Ytan är liten, så gränsen kan vara
    # mycket lägre än över hela bilden (NATTRONDEN 2026-12-30, 10 skott i rena A4-ark: hålen 2,7-10 % mörkare under
    # randen, bruset ~1 %; 6 av 7 skott mot en synlig zombie hade räknats, förut 2)
    MISS_GRACE_S = 1.5       # (2/1) vanliga vägens sena träffar hinner komma innan serien räknas som bom
    REGION_MIN_DARK = 0.02   # 30/12 kväll: ett zombieskott gav 0,023 (näst 0,009, brus 0,008) och missades med 0,025
    REGION_NOISE_K = 1.5     # och minst så många gånger bruset (99,9:e percentilen över hela den belysta ytan)
    REGION_UNIQUE_K = 2.0    # och tydligt mörkare än näst mörkaste fläcken i samma ruta
    REGION_STRONG = 0.035
    REGION_STRONG_K = 1.5

    def _ref_copy(self, ia):
        ref, crop = ia.ref, ia.ref_crop
        self._ref_prev = None if ref is None or crop is None else (ref.copy(), tuple(crop))

    def _region_hole(self, ia, regions, n_shots=1):
        """[(x, y, mål-id), ...] för nya hål inne i målen, jämfört med förra skanningen (starkast först, högst
        n_shots); None om inget. (2/1) Flera skott i serien: två hål i samma ruta är väntade, så det näst mörkaste
        stället underkänner inte det mörkaste (1/1 kväll: 0,075 mot 0,054 i en trippelserie blev "nej"); klarar det
        näst mörkaste också golvet och bruset är det seriens andra hål."""
        prev, new, crop = self._ref_prev, ia.ref, ia.ref_crop
        if prev is None or new is None or crop is None or prev[1] != tuple(crop) or prev[0].shape != new.shape:
            return None
        import numpy as np
        import cv2
        from src.engine.illum_assist import _game_to_camera, _camera_to_game
        old = prev[0]
        on = new[new > 0]
        if on.size == 0:
            return None
        lv = 0.6 * float(np.median(on))
        lit = cv2.erode(((old > lv) & (new > lv)).astype(np.uint8), np.ones((9, 9), np.uint8)).astype(bool)
        if lit.sum() < 1000:
            return None
        r = cv2.GaussianBlur(new.astype(np.float32), (0, 0), 1.2) / np.maximum(cv2.GaussianBlur(old.astype(np.float32), (0, 0), 1.2), 1.0)
        r[~lit] = 1.0
        loc = r - cv2.GaussianBlur(r, (0, 0), 8)
        noise = float(np.percentile(-loc[lit], 99.9))
        found = []
        for rid, x, y, w, h in regions:
            pts = [_game_to_camera(px, py) for px, py in ((x, y), (x + w, y), (x + w, y + h), (x, y + h))]
            if any(p is None for p in pts):
                continue
            mk = np.zeros(loc.shape, np.uint8)
            cv2.fillPoly(mk, [np.array([[p[0] - crop[0], p[1] - crop[1]] for p in pts], np.int32)], 1)
            mk = mk.astype(bool) & lit
            if mk.sum() < 50:
                continue
            lm = np.where(mk, loc, 0.0)
            yy, xx = np.unravel_index(int(lm.argmin()), lm.shape)
            d = -float(lm[yy, xx])
            lm[max(0, yy - 20):yy + 20, max(0, xx - 20):xx + 20] = 0.0
            yy2, xx2 = np.unravel_index(int(lm.argmin()), lm.shape)
            d2 = -float(lm[yy2, xx2])
            floor = max(self.REGION_MIN_DARK, self.REGION_NOISE_K * noise)
            ok = d >= floor and d >= self.REGION_UNIQUE_K * max(d2, 1e-6)
            # en tydlig fläck (≥ 0,035) räcker med 1,5 gånger näst mörkaste: en liggande zombies ruta är bred och har
            # fler brusfläckar (30/12: 0,031 mot 0,022 i en krypares ruta)
            ok = ok or (d >= self.REGION_STRONG and d >= self.REGION_STRONG_K * max(d2, 1e-6) and d >= self.REGION_NOISE_K * noise)
            two = n_shots >= 2 and d >= floor and d2 >= floor
            tag = "träff" if ok else ("två hål" if two else "nej")
            print(f"[WORLDSCRIPT] fiendens yta {rid}: mörkast {d:.3f}, näst {d2:.3f}, brus {noise:.3f} -> {tag}", flush=True)
            if self._shot is not None:
                self._shot["region_best"] = round(max(float(self._shot.get("region_best") or 0.0), d), 3)
            for dd, (py, px) in ([(d, (yy, xx))] if ok or two else []) + ([(d2, (yy2, xx2))] if two else []):
                g = _camera_to_game(px + crop[0], py + crop[1])
                if g is not None:
                    found.append((dd, float(g[0]), float(g[1]), rid))
        found.sort(key=lambda f: -f[0])
        return [f[1:] for f in found[:max(1, n_shots)]] or None

    def _burst_summary(self, sh):
        """(2/1) en rad per serie i loggen (för analys), och MISS för skotten som inte gav någon träff: annars
        räknade spelet dem inte alls (1/1 kväll: 24 skott i statistiken av många fler)."""
        if sh.get("summarized") or time.time() - sh.get("done_at", time.time()) < self.MISS_GRACE_S:
            return
        sh["summarized"] = True
        got = sh["hits"] + sh.get("scan_hits", 0)
        miss = max(0, sh["n"] - got)
        print(f"[WORLDSCRIPT] SERIE peak={sh['peak']:.3f} skott={sh['n']} i_pausen={sh['late']} vanliga={sh['hits']} "
              f"skanning={sh.get('scan_hits', 0)} hål={sh.get('scan_n', '-')} giltig={sh.get('scan_valid', '-')} "
              f"region={sh.get('region_best', '-')} bom={miss}", flush=True)
        if self.options_bool("send_miss", True):
            for i in range(miss):
                self._send(f"MISS m{sh['peak']:.3f}_{i}\n")

    def options_bool(self, key, default):
        return str(self._opt(key, default)).lower() in ("1", "true", "yes", "ja")

    def _scan_step(self):
        try:
            from src.engine.illum_assist import illum_assist
        except Exception:
            return
        # skanningens svar hämtas alltid: kopian av den belysta bilden ska vara den före nästa skott
        self._scan_seq, results = illum_assist.results_since(self._scan_seq)
        sh = self._shot
        if sh is not None and sh["done"]:
            self._burst_summary(sh)
        if sh is None or sh["done"]:
            if results or self._ref_prev is None:
                self._ref_copy(illum_assist)
            return
        now = time.time()
        info = illum_assist.pass_info or {}
        # (1/1 kväll) pausen och VHS-bilden först, sedan svepet: strax före randen (settle 0,6 s), men efter kamerans
        # efterbilder för den vanliga vägen (~0,5 s efter skottet), som inte ska se VHS-bilden
        early = float(self._opt("scan_fx_s", "0.55"))
        if not sh["scan_on"] and early >= 0.0 and now - max(sh["peak"], getattr(self, "_last_peak", 0.0)) >= early:
            sh["scan_on"] = True
            self._send(f"SCAN 1 {int(sh['peak'] * 1000) % 100000}\n")
        if (not sh["scan_on"] and illum_assist.state in ("pass", "processing") and info.get("kind") == "measure"
                and abs(float(info.get("peak_ts") or 0.0) - sh["peak"]) < 0.6):
            sh["scan_on"] = True
            self._send(f"SCAN 1 {int(sh['peak'] * 1000) % 100000}\n")
        try:
            busy = illum_assist.working_on(sh["peak"], tol=0.6)
        except Exception:
            busy = False
        waiting = busy or now - sh["last"] < self.illum_settle_s + 0.4
        if waiting and now - sh["peak"] < 6.0 and now - self._hold_sent > 0.15:
            self._hold_sent = now
            self._send("HOLD 0.5\n")   # frysbilden står kvar medan skanningen pågår
        found = next((r for r in results if r.get("kind") == "measure" and r.get("peak_ts")
                      and sh["peak"] - 0.6 <= float(r["peak_ts"]) <= sh["last"] + 0.6), None)
        if found is None and waiting and now - sh["peak"] < 8.0:
            if results:
                self._ref_copy(illum_assist)
            return
        sh["done"] = True
        sh["done_at"] = now
        if sh["scan_on"]:
            self._send("SCAN 0\n")
        if found is None:
            self._ref_copy(illum_assist)
            return
        valid = bool(found.get("valid") and not found.get("error"))
        sh["scan_valid"] = valid
        sh["scan_n"] = int(found.get("n_holes") or 0)
        want = max(0, sh["n"] - sh["hits"])   # träffar skanningen får ge: seriens skott minus de vanliga vägen gav
        rh = None
        if valid and sh.get("regions") and want > 0:
            try:
                rh = self._region_hole(illum_assist, sh["regions"], want)
            except Exception as exc:
                print(f"[WORLDSCRIPT] fiendens yta gick inte: {exc!r}", flush=True)
        self._ref_copy(illum_assist)
        for x, y, rid in (rh or [])[:want]:
            self._scan_known.append((x, y))
            sh["scan_hit"] = True
            sh["scan_hits"] = sh.get("scan_hits", 0) + 1
            self.hits_sent += 1
            self._send(f"HIT {x:.2f} {y:.2f} {self.viewport.width} {self.viewport.height} s{self.hits_sent} 0 near={rid}\n")
            print(f"[WORLDSCRIPT] skanningen: nytt hål i {rid} vid {x:.0f},{y:.0f}", flush=True)
            want -= 1
        if rh and want <= 0:
            return
        allh = [h for h in (found.get("holes") or []) if h.get("game_xy")]
        # en rad av fläckar i samma höjd är randens kant (en bildruta där randen låg fel), inte hål
        row = lambda h: sum(1 for o in allh if o is not h and abs(o["game_xy"][1] - h["game_xy"][1]) <= 4.0) >= 2
        cands = [h for h in allh if valid and not row(h)
                 and float(h.get("peak") or 0.0) >= getattr(self, "scan_min_dark", self.SCAN_MIN_DARKENING) and float(h.get("mass") or 0.0) <= self.SCAN_MAX_MASS
                 and all((h["game_xy"][0] - a) ** 2 + (h["game_xy"][1] - b) ** 2 > 36 for a, b in self._scan_known)]
        cands.sort(key=lambda h: -float(h.get("peak") or 0.0))
        print(f"[WORLDSCRIPT] skanningen: giltig {valid}, hål {[(round(h['game_xy'][0]), round(h['game_xy'][1]), round(float(h.get('peak') or 0), 2)) for h in cands[:3]]}"
              f" (vanliga vägen {'träff' if sh['hit'] else 'inget'})", flush=True)
        if not cands:
            return
        # hål nära varandra (inom 6 px) är samma hål; högst så många som serien hade skott kvar
        picked = []
        for h in cands:
            x, y = float(h["game_xy"][0]), float(h["game_xy"][1])
            if all((x - a) ** 2 + (y - b) ** 2 > 36 for a, b in picked):
                picked.append((x, y))
        for i, (x, y) in enumerate(picked[:max(sh["n"], 1)]):
            self._scan_known.append((x, y))
            if i >= want:
                continue      # hålet finns redan som träff (vanliga vägen) eller hör till skott i pausen
            sh["scan_hit"] = True
            sh["scan_hits"] = sh.get("scan_hits", 0) + 1
            self.hits_sent += 1
            self._send(f"HIT {x:.2f} {y:.2f} {self.viewport.width} {self.viewport.height} s{self.hits_sent} 0\n")

    def _forward_test_holes(self):
        """Skjutbanans projicerade provskott (automations-API:ts testShot) ritas i skjutbanans fönster, som ligger
        under WorldScript-fönstret: skicka hålen vidare så att kameran ser dem (DOT), och töm när tavlan lappas."""
        try:
            from src.engine.test_shots import test_shots, RADIUS
        except Exception:
            return
        holes = test_shots.holes
        if len(holes) < self._dots_sent:
            self._send("DOTS CLEAR\n")
            self._dots_sent = 0
        while self._dots_sent < len(holes):
            sx, sy = holes[self._dots_sent]
            gx, gy = sx - self.viewport.left, sy - self.viewport.top
            # graderade provhål (testShot darken 0-1) ritas lika mörka i WorldScript; utan darken helmörkt
            d = getattr(test_shots, "hole_darken", {}).get(self._dots_sent)
            dark = f" {float(d):.3f}" if d is not None else ""
            self._send(f"DOT {gx:.1f} {gy:.1f} {self.viewport.width} {self.viewport.height} {RADIUS}{dark}\n")
            self._dots_sent += 1

    @staticmethod
    def _demo_from_text(ws, text):
        """En mening -> ett WorldScript-demo (tools/text_to_game.py, deterministiskt och utan nät: samma mening ger
        samma spel). Ger demots res://-sökväg, eller None om det inte gick (då startar standarddemot)."""
        import hashlib
        name = "_tal_" + hashlib.sha1(text.encode("utf-8")).hexdigest()[:8]
        try:
            r = subprocess.run([sys.executable, str(ws / "tools" / "text_to_game.py"), "--name", name, text],
                               cwd=str(ws), capture_output=True, text=True, timeout=30)
        except (OSError, subprocess.TimeoutExpired) as e:
            print(f"[WORLDSCRIPT] text till spel gick inte: {e}", flush=True)
            return None
        for ln in r.stdout.splitlines():
            if ln.startswith(("förstod:", "  -")):
                print(f"[WORLDSCRIPT] {ln.strip()}", flush=True)
            if ln.startswith("skrev ") and ln.endswith("/demo.json"):
                return "res://" + ln[len("skrev "):].strip()
        print(f"[WORLDSCRIPT] text till spel gav inget demo ({r.returncode}): {r.stderr.strip()[-300:]}", flush=True)
        return None

    def _opt(self, key, default):
        """WORLDSCRIPT_<NYCKEL> i miljön, annars worldscript.json i spelets mapp, annars standardvärdet."""
        env = os.environ.get("WORLDSCRIPT_" + key.upper())
        if env not in (None, ""):
            return env
        return str(self.cfg.get(key, default))

    # tangenter som WorldScript-spelet använder (PANG2!: vänster/höger byter bana); skjutbanans fönster har
    # tangentbordet, WorldScripts fönster bara visar bilden. ESC hanteras av GameScene (tillbaka till menyn).
    _KEYS = {pygame.K_LEFT: "LEFT", pygame.K_RIGHT: "RIGHT", pygame.K_UP: "UP", pygame.K_DOWN: "DOWN",
             pygame.K_RETURN: "ENTER", pygame.K_SPACE: "SPACE"}

    def handle_event(self, event):
        if event.type == pygame.KEYDOWN and event.key == pygame.K_h:
            self._holes_check_toggle()
            return None
        if event.type == pygame.KEYDOWN and event.key in self._KEYS:
            self._send("KEY %s\n" % self._KEYS[event.key])
        return None

    def render(self, screen):
        # syns bara innan WorldScript-fönstret öppnats (och i förhandsvisningen bakom det)
        if self.font:
            text = "WorldScript laddar ..." if not self.playable else "WorldScript"
            surface = self.font.render(text, True, (230, 230, 230))
            screen.blit(surface, (self.viewport.left + 20, self.viewport.top + 30))
        if self.motion_regions and self._motion_hist:
            self._draw_motion(screen)
        hc = getattr(self, "_hc", None)
        if self._overlay is not None and getattr(self, "_patch", None) is not None:
            vr = (self.viewport.left, self.viewport.top, self.viewport.width, self.viewport.height)
            self._draw_patch(screen, vr)
            self._overlay.set_rects((vr,))
        elif self._overlay is not None and hc is not None and hc["phase"] == "grey":
            vr = (self.viewport.left, self.viewport.top, self.viewport.width, self.viewport.height)
            screen.fill((self.HC_GREY,) * 3, vr)
            self._overlay.set_rects((vr,))
        elif self._overlay is not None:
            r = self._band_rect()
            if r is not None:
                self._draw_band_noise(screen, r)
            self._overlay.set_rects(() if r is None else (r,))

    def _draw_band_noise(self, screen, r):
        """Under randen (som skjutbanan ritar ovanpå): VHS-brus i kanterna, olika för varje skott och bildruta.
        Randens mitt täcker det helt; bara kanterna och marginalen syns."""
        import random
        x, y, w, h = (int(round(v)) for v in r)
        seed = int((self._shot or {}).get("peak", 0.0) * 1000)
        rnd = random.Random(seed * 7919 + pygame.time.get_ticks() // 50)
        # grått med ljusa och mörka linjer (inte svart: ett svart parti på duken döljer hål där)
        screen.fill((150, 150, 150), (x, y, w, h))
        hue = random.Random(seed).choice(((215, 215, 215), (200, 205, 210), (210, 205, 195), (95, 95, 95)))
        for _ in range(26):
            yy = y + rnd.randrange(max(1, h))
            xx = x + rnd.randrange(max(1, w))
            ln = rnd.randrange(20, max(21, w // 2))
            k = rnd.uniform(0.3, 1.0)
            pygame.draw.line(screen, tuple(int(c * k) for c in hue), (xx, yy), (min(x + w, xx + ln), yy), rnd.choice((1, 1, 2)))

    def _draw_motion(self, screen):
        """Målens konturer som de såg ut motion_delay_s sedan, under WorldScript-fönstret (kameran ser dem inte):
        flyttar sig en fiende ändras pixlarna vid kanterna, och skjutbanans rörelsespärr stryker hålkandidater där.
        Bara konturer: ett riktigt hål mitt på en fiende som går ska inte strykas."""
        at = time.time() - self.motion_delay_s
        regions = ()
        for t, r in self._motion_hist:
            if t > at:
                break
            regions = r
        for _rid, x, y, w, h in regions:
            rect = pygame.Rect(int(round(self.viewport.left + x)), int(round(self.viewport.top + y)),
                               max(1, int(round(w))), max(1, int(round(h))))
            pygame.draw.rect(screen, (200, 200, 200), rect, 3)

    def get_hit_regions(self):
        # utan objektläge (eller utan mål på skärmen): inga ytor, skjutbanans täthetssökning över hela spelytan
        if not self.object_mode or not self._regions or self._regions_ts is None:
            return ()
        from src.engine.input.hit_regions import HitRegion, object_hit_regions
        regions = tuple(HitRegion(object_id=rid, x=x, y=y, width=w, height=h, owner=self._owner,
                                  metadata={"ws_owner": self._owner}) for rid, x, y, w, h in self._regions)
        return object_hit_regions(regions, top_k=3, owner=self._owner, evidence_method="dense",
                                  surface_after_ts=self._regions_ts, require_presented_surface=True)


def create_game(game_root, viewport):
    return WorldScriptGame(game_root, viewport)
