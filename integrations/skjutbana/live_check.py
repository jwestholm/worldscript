"""Prov av PANG2! på den riktiga skjutbanan utan gevär: projicerade provskott genom hela kedjan.

Skjutbanan måste vara igång (projektor, kamera, kalibrering). Skriptet använder skjutbanans automations-API
(127.0.0.1:8765, docs/NETWORK_AUTOMATION.md i skjutbanan):

  1. startGame pang2 och väntar tills WorldScript är spelbart (/data/skjutbana/worldscript_game.log)
  2. testShot på kända punkter: skjutbanan ritar ett mörkt hål (adaptern skickar det till WorldScript som DOT,
     överst i bilden), skickar ett syntetiskt skottljud (WorldScript fryser), kameran letar hålet
  3. jämför: provskottets punkt, kamerans träff (testShotResults) och vad WorldScript sköt (`[WS] HIT`)
  4. clearTestHoles och tillbaka till menyn (keyPress ESC)

    cd /home/jw/skjutbana/skjutbana && python3 /home/jw/worldscript/integrations/skjutbana/live_check.py [--n 9]
    ... live_check.py --game skjutprylar3d --targets --n 7     provskott mitt på målen (med och utan
                                                              WORLDSCRIPT_OBJECT_REGIONS=1 i skjutbanans miljö)

Projicerade hål är inte riktiga kulhål (de prövar kedjan spel/motor, inte pappershålets fysik).
"""
from __future__ import annotations

import argparse
import json
import math
import os
import sys
import time
from pathlib import Path

LOG = Path("/data/skjutbana/worldscript_game.log")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--skjutbana", default="/home/jw/skjutbana/skjutbana")
    ap.add_argument("--n", type=int, default=9, help="antal provskott (rutnät 3 x 3, sedan slump)")
    ap.add_argument("--game", default="pang2")
    ap.add_argument("--gap", type=float, default=5.0, help="sekunder mellan provskotten")
    ap.add_argument("--no-start", action="store_true", help="spelet är redan igång")
    ap.add_argument("--targets", action="store_true",
                    help="sikta på spelets mål ([WS] REGIONS, t.ex. skjutprylar3d) i stället för rutnätet: "
                         "ett provskott mitt på ett mål som står kvar, före varje skott")
    a = ap.parse_args()
    sys.path.insert(0, a.skjutbana)
    sys.dont_write_bytecode = True
    # skjutbanans inställningar (bildytan) läses relativt arbetskatalogen: utan detta blev ytan standardens 800x600
    # i stället för den kalibrerade (20,10,760,580), och rutnätet och målens punkter räknades om fel (5 % skala)
    os.chdir(a.skjutbana)
    from src.engine.communication.tcp_network_handler import send_command
    from src.engine.settings import load_viewport_rect

    vp = load_viewport_rect()
    w, h = (vp.width, vp.height) if vp is not None else (760, 580)
    log_pos = LOG.stat().st_size if LOG.exists() else 0

    regions_line = [""]
    called = [False]   # PRYLJAKT pekade ut en pryl sedan förra skottet

    def new_log() -> list[str]:
        nonlocal log_pos
        if not LOG.exists():
            return []
        if LOG.stat().st_size < log_pos:
            log_pos = 0   # adaptern skriver om loggen från början när ett spel startar
        with LOG.open("r", errors="replace") as f:
            f.seek(log_pos)
            text = f.read()
            log_pos = f.tell()
        lines = text.splitlines()
        for ln in lines:
            if "[WS] REGIONS " in ln:
                regions_line[0] = ln
            if "utpekning" in ln and "[PRYL]" in ln:
                called[0] = True
        return lines

    def target_point():
        """Mitten på första målet i senaste [WS] REGIONS, i spelytans bildpunkter (None om inga mål syns)."""
        a = regions_line[0].split("[WS] REGIONS ", 1)[-1].split()
        try:
            rw, rh, n = float(a[0]), float(a[1]), int(a[2])
            if n < 1:
                return None, ""
            x, y, bw, bh = (float(v) for v in a[4:8])
            return ((x + bw / 2) * w / rw, (y + bh / 2) * h / rh), a[3]
        except (IndexError, ValueError):
            return None, ""

    if not a.no_start:
        print("startGame", send_command("startGame", {"id": a.game}), flush=True)
        t0 = time.time()
        ready = False
        seen = []
        while time.time() - t0 < 90 and not ready:
            lines = new_log()
            seen += lines
            ready = any("[WS] PLAYABLE" in ln for ln in lines)
            time.sleep(0.5)
        if not ready:
            print("WorldScript blev inte spelbart på 90 s (se loggen)", flush=True)
            return 2
        time.sleep(2.0)
        seen += new_log()
        # fönstret: ligger WorldScripts bild exakt på spelytan (fönsterhanteraren kan flytta eller förstora det)?
        win = next((ln.strip() for ln in reversed(seen) if "[WS] WINDOW " in ln and "sätts om" not in ln), "")
        print("fönster:", win or "ingen [WS] WINDOW-rad än (äldre WorldScript?)", flush=True)
        if "FEL" in win:
            print("VARNING: WorldScript-fönstret ligger inte där skjutbanan bad om: träffarna hamnar fel", flush=True)
    send_command("testShotResults", {})   # töm gamla resultat
    pts = [(fx * w, fy * h) for fy in (0.3, 0.55, 0.8) for fx in (0.2, 0.5, 0.8)][: a.n]
    rows = []
    for i in range(a.n if a.targets else len(pts)):
        aim = ""
        if a.targets:
            if called[0] or "pryljakt" in a.game:
                # PRYLJAKT: skjut på en utpekning som inte redan fått ett skott (den kan ha kommit under förra
                # skottets väntan), annars vänta på nästa
                for _ in range(40):
                    new_log()
                    if called[0]:
                        break
                    time.sleep(0.25)
                called[0] = False
                time.sleep(0.3)   # målen i ny ordning (den utpekade först) hinner komma i loggen
            for _ in range(20):   # målen syns bara under skjuttiden: vänta in nästa
                new_log()
                pt, aim = target_point()
                if pt is not None:
                    break
                time.sleep(0.5)
            if pt is None:
                print("inga mål på skärmen ([WS] REGIONS): slut", flush=True)
                break
            gx, gy = pt
            time.sleep(1.0)   # objektfrågan vill ha bilder av målen före skottet
            new_log()
            pt2, aim2 = target_point()   # rörliga mål (FRAMRYCKNING): där målet är nu, inte för en sekund sedan
            if pt2 is not None:
                (gx, gy), aim = pt2, aim2
        else:
            gx, gy = pts[i]
        r = send_command("testShot", {"mode": "xy", "x": round(gx, 1), "y": round(gy, 1)})
        time.sleep(a.gap)
        res = send_command("testShotResults", {}).get("data", {}).get("results", [])
        ws = [ln for ln in new_log() if "[WS] HIT" in ln or "[WS] FROZEN" in ln or "[WS] MISS" in ln or "[PRYL]" in ln]
        rec = res[-1] if res else {}
        hits = rec.get("hits") or []
        best = min(hits, key=lambda x: x.get("error_px", 1e9)) if hits else None
        ws_hit = next((ln for ln in reversed(ws) if "[WS] HIT" in ln), "")
        frozen = any("[WS] FROZEN" in ln for ln in ws)
        uv = ws_hit.split()[-1] if ws_hit else ""
        ws_err = None
        try:
            u, v = (float(x) for x in uv.split(","))
            ws_err = round(math.hypot(u * w - gx, v * h - gy), 1)
        except ValueError:
            pass   # ingen träffrad, eller en rad i annat format: inget fel att mäta
        game = [ln.strip() for ln in ws if "[PRYL]" in ln or "[WS] MISS" in ln or "[WS] HIT" in ln]
        row = dict(n=i + 1, truth=[round(gx), round(gy)], frozen=frozen, verdict=rec.get("verdict", "inget svar"),
                   camera_err_px=best.get("error_px") if best else None, ws_hit=" ".join(ws_hit.split()[2:4]),
                   ws_err_px=ws_err, ok=r.get("success"))
        if a.targets:
            row.update(aim=aim, game=game)
        rows.append(row)
        print(json.dumps(row, ensure_ascii=False), flush=True)
    send_command("clearTestHoles", {})
    if not a.no_start:
        send_command("keyPress", ["ESC"])
    ok = sum(1 for r in rows if r["verdict"] == "hit_ok")
    fr = sum(1 for r in rows if r["frozen"])
    errs = sorted(r["ws_err_px"] for r in rows if r["ws_err_px"] is not None)
    med = f"{errs[len(errs) // 2]} px ({len(errs)} skott)" if errs else "- (ingen WorldScript-träff)"
    print(f"\n{ok}/{len(rows)} hit_ok (kameran inom 6 px), {fr}/{len(rows)} frysta, WorldScript-fel median {med}",
          flush=True)
    if a.targets:
        lines = [g for r in rows for g in r.get("game", [])]
        if not any("[PRYL]" in g for g in lines):
            # spel utan egna rader (FRAMRYCKNING): vad WorldScripts skott träffade, per slag ("-" = ingenting)
            what = {}
            for g in lines:
                parts = g.split()
                if "[WS] HIT" in g and len(parts) > 3:
                    what[parts[3]] = what.get(parts[3], 0) + 1
            print(f"spelet: {', '.join(f'{k} {v}' for k, v in sorted(what.items())) or 'inga träffrader'}, "
                  f"{sum(1 for g in lines if '[WS] MISS' in g)} bom", flush=True)
            return 0 if ok == len(rows) else 1
        hits = sum(1 for g in lines if "träff" in g and "kantträff" not in g)
        print(f"spelet: {hits} träffar, {sum(1 for g in lines if '[PRYL]' in g and ': miss' in g)} bom, "
              f"{sum(1 for g in lines if 'fel pryl' in g)} fel pryl, {sum(1 for g in lines if 'för sent' in g)} för sent, "
              f"{sum(1 for g in lines if 'för tidigt' in g)} för tidigt", flush=True)
    return 0 if ok == len(rows) else 1


if __name__ == "__main__":
    raise SystemExit(main())
