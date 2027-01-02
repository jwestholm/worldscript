#!/usr/bin/env python3
"""Spelar NATTRONDEN automatiskt genom värdprotokollet (stdin-skott) och berättar hur det gick.

    python3 demos/nattronden/tools/speltest.py [--aim head|body|leg|mix|none] [--lean left|right|none]  (none: vägvalet väntar för evigt)
        [--react 1.5] [--frames DIR] [--window x,y,w,h] [--timeout 400]

Skytten väntar --react sekunder efter att en zombie syns (REGIONS) och skjuter sedan SHOT + HIT mot den del som --aim
säger (mix: benet först, sedan huvudet). Vid vägvalet lutar den med LEAN åt --lean. Spelets logg ([NR]) skrivs ut;
sist en sammanfattning. Godot körs med --audio-driver Dummy.
"""
import argparse
import os
import queue
import subprocess
import sys
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--aim", default="head")
    ap.add_argument("--lean", default="left")
    ap.add_argument("--react", type=float, default=1.5)
    ap.add_argument("--lean-hold", type=float, default=None, help="skicka den här lutningen hela tiden (prova kikandet)")
    ap.add_argument("--gap", type=float, default=2.0, help="sekunder mellan skotten (omladdning + frysning)")
    ap.add_argument("--freeze", type=float, default=0.0, help="skjutbanans frysning vid varje skott (s); 0 = av (skärmprov)")
    ap.add_argument("--frames", default="")
    ap.add_argument("--frame-s", default="1.0")
    ap.add_argument("--frame-from", default="", help="bildrutorna först från spelets klocka (s)")
    ap.add_argument("--window", default="60,60,800,600")
    ap.add_argument("--headless", action="store_true", help="utan fönster (bara loggen; när någon spelar på skärmen)")
    ap.add_argument("--sound", action="store_true", help="med ljud och hörbara skott (en visning, som en film); annars tyst")
    ap.add_argument("--timeout", type=float, default=400)
    ap.add_argument("--demo", default="demos/nattronden/demo.json")
    ap.add_argument("--from-step", default="", help="hoppa fram till spelets steg N (felsökning)")
    ap.add_argument("--colorsafe", default="", help="färglagret som på skjutbanan (mild | medium | strong)")
    a = ap.parse_args()
    cmd = ["godot4"] + (["--headless"] if a.headless else []) + ([] if a.sound else ["--audio-driver", "Dummy"]) + ["--path", ROOT] + (["--print-fps"] if os.environ.get("NR_FPS") else []) + ["--", "--demo", a.demo, "--window", a.window,
           "--no-start-menu", "--stdin-shots", "--game-log", "--no-watch"] + (["--break-log"] if os.environ.get("NR_BRK") else []) + (["--audio-log"] if os.environ.get("NR_AUDIO") else []) + (["--spike-log"] if os.environ.get("NR_SPIKE") else [])
    if a.frames:
        cmd += ["--frames", a.frames, a.frame_s] + ([a.frame_from] if a.frame_from else [])
    if a.colorsafe:
        cmd += ["--colorsafe", a.colorsafe]
    if a.from_step:
        cmd += ["--nr-from", a.from_step]
    if a.sound:
        cmd += ["--loud-shots"]
    if os.environ.get("NR_LIVES"):
        cmd += ["--nr-lives", os.environ["NR_LIVES"]]
    cmd += [x for x in os.environ.get("NR_EXTRA", "").split() if x]  # t.ex. NR_EXTRA=--break-log (tid per träff och trimesh)
    if os.environ.get("NR_LEVEL"):
        cmd += ["--nr-level", os.environ["NR_LEVEL"]]  # börja på bana N (game_data.levels)
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
    lines = queue.Queue()
    threading.Thread(target=lambda: [lines.put(ln) for ln in p.stdout], daemon=True).start()

    def send(s):
        try:
            p.stdin.write(s + "\n")
            p.stdin.flush()
        except BrokenPipeError:
            pass

    send(f"FREEZE {a.freeze}")
    t0 = time.time()
    seen = {}       # zombie-id -> när den syntes första gången
    shots_at = {}   # zombie-id -> antal skott mot den
    misses = {}     # zombie-id -> [missar i rad, senaste] (1/1: i köksstormen sköt den om och om igen på en i
    last_target = ""  # bildkanten som den missade, och blev biten av dem som kom in)
    last_shot = 0.0
    regions = {}
    vs = (800, 600)
    choosing_until = 0.0
    key_plan = []
    choose_out = float('inf')
    fired_on = set()
    hold_fire = False
    enter_at = 0.0
    lean_v = {"left": -0.9, "right": 0.9}.get(a.lean, 0.0)
    result = None
    errors = []
    ends = 0
    planned = sorted([tuple(float(v) for v in p_.split(":")) for p_ in os.environ.get("NR_SHOTS", "").split(",") if p_])
    end_wait = 0.0
    while time.time() - t0 < a.timeout and not (end_wait and time.time() > end_wait):
        try:
            ln = lines.get(timeout=0.05).rstrip()
        except queue.Empty:
            ln = None
        now = time.time()
        if ln is not None:
            if ln.startswith("[NR]"):
                print(f"{now - t0:6.1f} {ln}")
                if " STEP " in ln and ln.endswith("choose"):
                    # valet är ett kliv: stå i mitten, kliv ut åt sidan tills spelet säger CHOICE_ARMED, kliv tillbaka
                    choosing_until = now + 12.0
                    choose_out = now + 1.0
                    if os.environ.get("NR_KEYS"):
                        # (1/1 kväll) tangentbordet i stället för Kinect: pil (markerar), sedan Enter (bekräftar)
                        key_plan = [(now + 2.0, "KEY " + ("LEFT" if a.lean == "left" else "RIGHT")), (now + 3.5, "KEY ENTER")]
                if " CHOICE_ARMED " in ln:
                    choose_out = float("inf")
                if " CHOSE " in ln:
                    choosing_until = 0.0
                # NR_SHOTS_ON="mönster|s|x|y;...": skott mot punkten s sekunder efter att loggraden med mönstret kom
                for spec in [q for q in os.environ.get("NR_SHOTS_ON", "").split(";") if q]:
                    pat, dl, sx_, sy_ = spec.split("|")
                    if pat in ln and spec not in fired_on:
                        fired_on.add(spec)
                        planned.append((now - t0 + float(dl), float(sx_), float(sy_)))
                        planned.sort()
                # NR_HOLD_FIRE=hush: skjut inte under ett steg med det namnet (prova att hålla tyst vid fönstret)
                hf = os.environ.get("NR_HOLD_FIRE", "")
                if hf and " STEP " in ln:
                    hold_fire = ln.rstrip().endswith(" " + hf)
                # NR_HOLD_ON="början|slut": håll elden från loggraden med "början" till den med "slut" (som en
                # spelare som lyder Lena: "SAY lena_vanta|HUSH ")
                ho = os.environ.get("NR_HOLD_ON", "")
                if ho and "|" in ho:
                    h0, h1 = ho.split("|", 1)
                    if h0 in ln:
                        hold_fire = True
                        print(f"{now - t0:6.1f} håller elden")
                    elif h1 in ln and hold_fire:
                        hold_fire = False
                        print(f"{now - t0:6.1f} skjuter igen")
                if " BRIEF bana" in ln:
                    enter_at = now + float(os.environ.get("NR_PAUSE_S", "3"))  # pausen mellan banorna: "Enter" efter en stund (NR_PAUSE_S)
                if last_target and " MISS " in ln:
                    mm = misses.setdefault(last_target, [0, 0.0])
                    mm[0] += 1
                    mm[1] = now
                elif last_target and " HIT zombie" in ln:
                    misses.pop(last_target, None)
                if " END " in ln or " VICTORY " in ln:
                    result = ln if " END " in ln or not result else result + " | " + ln.strip()
                    # NR_CHAIN=1: en vunnen bana går vidare till nästa (game_data.levels); vänta på nästa END.
                    # VICTORY (hela spelet vunnet) är alltid slutet (1/1: med NR_CHAIN=3 och tre banor väntade den
                    # på ett fjärde END som aldrig kom, och Godot stod kvar tills tiden gick ut)
                    if " VICTORY " not in ln and os.environ.get("NR_CHAIN") and " END won" in ln and ends < int(os.environ.get("NR_CHAIN")):
                        ends += 1
                        continue
                    # NR_END_WAIT=s: stå kvar efter slutet (se slutkortet i bilderna)
                    if os.environ.get("NR_END_WAIT") and not end_wait:
                        end_wait = now + float(os.environ["NR_END_WAIT"])
                        continue
                    break
            elif ln.startswith("[WS] PAUSE board"):
                enter_at = now + float(os.environ.get("NR_PAUSE_S", "3"))  # NR_PAUSE_S: stå kvar i pausen (se ikonen)
            elif ln.startswith("[WS] REGIONS"):
                if os.environ.get("NR_REG"):
                    print(f"{now - t0:6.1f} {ln[:110]}")
                f = ln.split()
                vs = (int(f[2]), int(f[3]))
                n = int(f[4])
                regions = {}
                for i in range(n):
                    rid, x, y, w, h = f[5 + 5 * i: 10 + 5 * i]
                    if not (rid.startswith("zombie/") or rid == "block"):
                        continue  # (introts "helikopter" är hela bilden: inget mål för boten)
                    regions[rid] = (int(x), int(y), int(w), int(h))
                    seen.setdefault(rid, now)
            elif ln.startswith("Project FPS") or ln.startswith("SPIKE ") or ln.startswith("  frame ") or ln.startswith("BREAK ") or ln.startswith("  trimesh ") or ln.startswith("AUDIO "):
                print(f"{now - t0:6.1f} {ln}")
            elif "SCRIPT ERROR" in ln or "ERROR:" in ln:
                errors.append(ln)
                print("   ", ln)
            elif ln.strip().startswith("at: ") and errors:
                print("      ", ln.strip())  # var felet sitter (Godots stackrad efter felet)
        # NR_SHOTS="t:x:y,...": skott mot en punkt i fönstret t s efter starten (pröva saker, inte zombier)
        while planned and now - t0 >= planned[0][0]:
            _t, px, py = planned.pop(0)
            ww, wh = [int(v) for v in a.window.split(",")[2:4]]
            send("SHOT 0 0.05")
            send(f"HIT {px:.0f} {py:.0f} {ww} {wh} speltest 0")
            print(f"{now - t0:6.1f} skott mot punkten ({px:.0f},{py:.0f})")
        if enter_at and now >= enter_at:
            enter_at = 0.0
            send("KEY ENTER")
            print(f"{now - t0:6.1f} Enter (pausen)")
        while key_plan and now >= key_plan[0][0]:
            send(key_plan.pop(0)[1])
            print(f"{now - t0:6.1f} tangent (vägvalet)")
        if choosing_until > now and lean_v != 0.0 and not os.environ.get("NR_KEYS"):
            # (1/1) valet kan börja efter en omladdning: mitten 2 s, ut 6 s, om igen tills spelet säger CHOICE_ARMED
            ph = (now - choose_out) % 8.0 if choose_out != float("inf") else -1.0
            send(f"LEAN {lean_v if 0.0 <= ph - 2.0 < 6.0 or 0.0 <= now - choose_out < 6.0 else 0.0:.2f}")
            if choose_out != float("inf"):
                choosing_until = max(choosing_until, now + 1.0)
        elif a.lean_hold is not None:
            send(f"LEAN {a.lean_hold:.2f}")
        if a.aim != "none" and regions and now - last_shot >= a.gap and not hold_fire:
            ready = [rid for rid in regions if now - seen.get(rid, now) >= a.react]
            for rid in ready:
                mm = misses.get(rid)
                if mm and now - mm[1] >= 5.0:
                    misses.pop(rid, None)
            # missat två gånger i rad: en annan först, om det finns någon (annars skjuter den vidare på den)
            fresh = [rid for rid in ready if not (misses.get(rid) and misses[rid][0] >= 2)]
            # (codex 1/1) alla missade: den som missades längst sedan först
            order = fresh or sorted(ready, key=lambda r_: misses[r_][1])
            if "block" in ready:
                order = ["block"]  # (1/1) spärren först: så som banan är tänkt att spelas (horden får stå)
            for rid in order:
                x, y, w, h = regions[rid]
                k = shots_at.get(rid, 0)
                part = a.aim if a.aim != "mix" else ("leg" if k == 0 else "head")
                fy = {"head": 0.07, "body": 0.38, "leg": 0.8}.get(part, 0.4)
                if w > h * 1.2 or rid == "block":  # ligger (kryper) eller vägspärren: sikta mitt på
                    fy = 0.5
                sx, sy = x + w * 0.5, y + h * fy
                send("SHOT 0 0.05")
                if a.aim == "miss":
                    # (2/1) skjutbanan såg inget hål: MISS för skottet (provar spelets skyddsnät zombie_assist)
                    send(f"MISS speltest{shots_at.get(rid, 0)}")
                else:
                    send(f"HIT {sx:.0f} {sy:.0f} {vs[0]} {vs[1]} speltest 0")
                shots_at[rid] = k + 1
                last_target = rid
                last_shot = now
                print(f"{now - t0:6.1f} skott {part} mot {rid} ({sx:.0f},{sy:.0f})")
                break
    send("QUIT")
    try:
        p.wait(timeout=10)
    except subprocess.TimeoutExpired:
        p.kill()
    print("RESULTAT:", result or "inget slut (timeout)")
    if errors:
        print(f"{len(errors)} fel i loggen")
    return 0 if result else 1


if __name__ == "__main__":
    sys.exit(main())
