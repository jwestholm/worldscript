"""Dagens prov utan vapen i ett svep: live_check.py för varje spel i skjutbanans meny, sedan en tabell.

Skjutbanan måste vara igång (projektor, kamera, kalibrering), som för live_check.py. Varje steg startar spelet
via skjutbanans automations-API, skjuter provskott och går tillbaka till menyn.

    cd /home/jw/skjutbana/skjutbana && python3 /home/jw/worldscript/integrations/skjutbana/day_test.py
    ... day_test.py --only pryljakt3d           bara de steg vars spel heter så
    ... day_test.py --dry                      torrkörning utan skjutbana (live_check_dryrun.py, eget fönster)

Utskriften från varje steg går rakt igenom; tabellen på slutet tar sammanfattningsraderna. Hela körningen sparas
också i worldscript_day_test.log i datorns temp-mapp.
"""
from __future__ import annotations

import argparse
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
# (spel, extra argument): rutnätet först för varje spel, sedan provskott på spelens mål
STEPS = [
    ("pang2", []),
    ("pop3d", []),
    ("skjutprylar3d", []),
    ("pryljakt3d", []),
    ("framryckning", []),
    ("krigsstigen", []),
    ("skjutprylar3d", ["--targets", "--n", "7"]),
    ("pryljakt3d", ["--targets", "--n", "7"]),
    ("framryckning", ["--targets", "--n", "6"]),
    ("krigsstigen", ["--targets", "--n", "6"]),
]


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--dry", action="store_true", help="torrkörning (live_check_dryrun.py) i stället för skjutbanan")
    ap.add_argument("--only", action="append", default=[], help="bara detta spel (kan ges flera gånger)")
    ap.add_argument("--pause", type=float, default=3.0, help="sekunder mellan stegen (menyn hinner tillbaka)")
    a = ap.parse_args()
    script = HERE / ("live_check_dryrun.py" if a.dry else "live_check.py")
    steps = [s for s in STEPS if not a.only or s[0] in a.only]
    log = Path(tempfile.gettempdir()) / "worldscript_day_test.log"
    table = []
    with log.open("w", encoding="utf-8", buffering=1) as f:   # radvis: loggen visar läget om något hänger
        for k, (game, extra) in enumerate(steps):
            if k:
                time.sleep(a.pause)
            cmd = [sys.executable, str(script), "--game", game] + extra
            head = f"== {game} {' '.join(extra)}".rstrip()
            print(head, flush=True)
            f.write(head + "\n")
            t0 = time.time()
            p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
            summary, game_line = "", ""
            for ln in p.stdout:
                sys.stdout.write(ln)
                sys.stdout.flush()
                f.write(ln)
                if "hit_ok (kameran" in ln:
                    summary = ln.strip()
                elif ln.startswith("spelet:"):
                    game_line = ln.strip()
            code = p.wait()
            table.append((head[3:], code, summary or "ingen sammanfattning (se utskriften)", game_line,
                          round(time.time() - t0)))
        print("\n== sammanfattning", flush=True)
        f.write("\n== sammanfattning\n")
        for name, code, summary, game_line, secs in table:
            row = f"{'OK ' if code == 0 else 'FEL'} {name:32s} {summary}" + (f"  |  {game_line}" if game_line else "") \
                + f"  ({secs} s)"
            print(row, flush=True)
            f.write(row + "\n")
    print(f"\nsparat: {log}", flush=True)
    return 0 if all(code == 0 for _, code, *_ in table) else 1


if __name__ == "__main__":
    raise SystemExit(main())
