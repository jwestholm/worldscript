#!/usr/bin/env python3
"""Hur ser skjutbanans kamera varje vy i ett demo? Renderar alla dukvyer (range) och mäter kameranivån.

    python3 tools/range_report.py res://demos/genererat/min_lagenhet/demo.json [--colorsafe mild] [--heat UT_KATALOG]

För varje värld i demot (start_world med views, och views_by_world) och varje vy: en bild med godot (--shot, --view N),
sedan skjutbanans modell (tools/range_color_check.py): andel bra (>= 120), marginell, mörk (< 80) och median.
En vy med mer än 20 % mörkt eller median under 100 markeras: där syns kulhålen dåligt, ljusa upp väggar, golv och
stora möbler. Med --heat sparas värmekartor (grönt bra, gult marginellt, rött mörkt). Slutkod 1 om någon vy markeras.
Kör med fönster (inte headless): bilderna renderas på riktigt. Ljudet av (--audio-driver Dummy).
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
import time

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import range_color_check as rcc  # noqa: E402

DARK_MAX = 0.20
MEDIAN_MIN = 100.0


def res_to_path(res: str) -> str:
    return os.path.join(ROOT, res[len("res://"):]) if res.startswith("res://") else res


def views_of(demo: dict) -> list:
    """[(värld, vyns namn, vyns nummer 1..)]"""
    out = []
    start = demo.get("start_world", demo.get("world", ""))
    if start and demo.get("views"):
        out += [(os.path.basename(start), v.get("name", ""), i + 1) for i, v in enumerate(demo["views"]) if "screen" in v]
    for w, vs in demo.get("views_by_world", {}).items():
        if w == os.path.basename(start):
            continue
        out += [(w, v.get("name", ""), i + 1) for i, v in enumerate(vs) if "screen" in v]
    return out


def render(demo_res: str, world_res: str, view: int, out: str, colorsafe: str) -> bool:
    """En bild av vyn; godot dödas när bilden är skriven (låser sig ibland vid avslut)."""
    args = ["godot4", "--audio-driver", "Dummy", "--path", ROOT, "--", "--demo", demo_res, "--world", world_res,
            "--shot", out, "--fly", "--no-hud", "--wait", "--view", str(view)]
    if colorsafe != "off":
        args += ["--colorsafe", colorsafe]
    log = tempfile.TemporaryFile(mode="w+")
    p = subprocess.Popen(args, stdout=log, stderr=subprocess.STDOUT)
    t0 = time.time()
    done = False
    while time.time() - t0 < 300:
        if p.poll() is not None:
            break
        log.seek(0)
        if "\nSHOT " in "\n" + log.read():
            done = True
            time.sleep(3)
            break
        time.sleep(1)
    p.kill()
    p.wait()
    log.seek(0)
    done = done or "\nSHOT " in "\n" + log.read()   # godot kan ha hunnit skriva bilden och avsluta själv
    return done and os.path.exists(out)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("demo", help="res://.../demo.json")
    ap.add_argument("--colorsafe", default="mild", help="off | mild | medium | strong (skjutbanans PANG2! kör mild)")
    ap.add_argument("--heat", default="", help="katalog för värmekartor")
    a = ap.parse_args()
    demo = json.load(open(res_to_path(a.demo)))
    base = os.path.dirname(a.demo)
    wdir = demo.get("worlds_dir", "worlds")
    flagged = 0
    tmp = tempfile.mkdtemp(prefix="range_report_")
    rows = views_of(demo)
    if not rows:
        print("inga dukvyer i demot")
        return 0
    print("%-26s %-28s %6s %6s %6s %7s" % ("värld", "vy", "bra", "marg", "mörk", "median"))
    for world, name, idx in rows:
        out = os.path.join(tmp, "%s_%d.png" % (world.replace(".json", ""), idx))
        if not render(a.demo, "%s/%s/%s" % (base, wdir, world), idx, out, a.colorsafe):
            print("%-26s %-28s ingen bild" % (world, name))
            flagged += 1
            continue
        rgb = np.asarray(Image.open(out).convert("RGB"))
        s = rcc.summarise(rgb)
        bad = s["dark_lt80"] > DARK_MAX or s["median_level"] < MEDIAN_MIN
        flagged += bad
        print("%-26s %-28s %5.0f%% %5.0f%% %5.0f%% %7.1f%s" % (world, name[:28], 100 * s["good_ge120"], 100 * s["marginal_80_120"],
                                                          100 * s["dark_lt80"], s["median_level"], "  <- för mörkt" if bad else ""))
        if a.heat:
            os.makedirs(a.heat, exist_ok=True)
            Image.fromarray(rcc.heat(rgb)).save(os.path.join(a.heat, os.path.basename(out)))
    print("RANGE_REPORT %d markerade av %d vyer (färglager %s)" % (flagged, len(rows), a.colorsafe))
    return 1 if flagged else 0


if __name__ == "__main__":
    sys.exit(main())
