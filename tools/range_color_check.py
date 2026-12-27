#!/usr/bin/env python3
"""Färgkontroll för projicerade skjutbanebilder: syns ett kulhål för kameran?

Skjutbanans uppmätta modell (COLOR_GUIDE, exponering 167): kameran ser nästan bara grönt.
    nivå = 16*R^2.2 + 115*G^2.2 + 35*B^2.2 + 37      (R, G, B i 0..1)
>= 120 bra där skott landar, 80-120 marginellt, < 80 svårt, < 50 osynligt.

    python3 tools/range_color_check.py BILD.png [BILD2.png ...] [--heat UT_KATALOG] [--top 0.08]
--top hoppar över översta andelen av bilden (HUD-raden). Skriver en rad JSON per bild, och med --heat en
värmekarta (grönt >= 120, gult 80-120, rött < 80) över bilden.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image


def camera_level(rgb: np.ndarray) -> np.ndarray:
    f = rgb.astype(np.float32) / 255.0
    return 16 * f[..., 0] ** 2.2 + 115 * f[..., 1] ** 2.2 + 35 * f[..., 2] ** 2.2 + 37


def summarise(rgb: np.ndarray) -> dict:
    lvl = camera_level(rgb)
    return dict(good_ge120=round(float((lvl >= 120).mean()), 3),
                marginal_80_120=round(float(((lvl >= 80) & (lvl < 120)).mean()), 3),
                dark_lt80=round(float((lvl < 80).mean()), 3),
                invisible_lt50=round(float((lvl < 50).mean()), 3),
                median_level=round(float(np.median(lvl)), 1))


def heat(rgb: np.ndarray) -> np.ndarray:
    lvl = camera_level(rgb)
    h = np.zeros(rgb.shape, np.uint8)
    h[lvl >= 120] = (60, 200, 60)
    h[(lvl >= 80) & (lvl < 120)] = (230, 200, 40)
    h[lvl < 80] = (220, 40, 40)
    return (0.55 * rgb + 0.45 * h).astype(np.uint8)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("images", nargs="+")
    p.add_argument("--heat")
    p.add_argument("--top", type=float, default=0.08)
    a = p.parse_args()
    for path in a.images:
        rgb = np.asarray(Image.open(path).convert("RGB"))
        rgb = rgb[int(rgb.shape[0] * a.top):]
        res = {"image": Path(path).name, **summarise(rgb)}
        print(json.dumps(res))
        if a.heat:
            out = Path(a.heat)
            out.mkdir(parents=True, exist_ok=True)
            Image.fromarray(heat(rgb)).save(out / (Path(path).stem + "_heat.png"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
