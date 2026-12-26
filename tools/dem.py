#!/usr/bin/env python3
"""Höjddata (Copernicus DEM GLO-30, öppen och fri) -> höjdrutnät i JSON för generatorn terrain.dem.

Körs en gång när ett demo skapas; spelaren gör aldrig nätanrop (utvecklingskontraktet punkt 7).
Copernicus DEM © DLR e.V. 2010-2014 och © Airbus Defence and Space GmbH 2014-2018, tillhandahållen under
programmet COPERNICUS av Europeiska unionen och Europeiska rymdorganisationen (fri användning med källangivelse).
Rutorna hämtas från den öppna AWS-spegeln (ingen inloggning). Kräver numpy och Pillow (bara verktyget).

  python3 tools/dem.py stad.json ut.json [--step 5] [--pad 300] [--cache katalog]
      samma koordinater som en fil från tools/osm_city.py (origin_latlon, offset_m, size_m)
  python3 tools/dem.py --center lat,lon --size 3000 ut.json [--step 5] [--cache katalog]
      ett kvadratiskt område med centrum mitt i (x, z i [0, size])

Utdata: {"dem": 1, "source", "origin": [x0, z0], "step_m", "nx", "nz", "base_m", "h_dm": [...]}
  höjden i punkt (i, j) = base_m + h_dm[j * nx + i] / 10, i = (x - x0) / step_m, j = (z - z0) / step_m.
  Koordinater: meter, x österut, z söderut. Copernicus är en ytmodell (trädtoppar ingår); --smooth jämnar ut.
"""
import json
import math
import os
import sys
import urllib.request

import numpy as np
from PIL import Image

R = 6371008.8
URL = "https://copernicus-dem-30m.s3.amazonaws.com/{n}/{n}.tif"


def tile_name(lat, lon):
    ns = "N" if lat >= 0 else "S"
    ew = "E" if lon >= 0 else "W"
    return "Copernicus_DSM_COG_10_%s%02d_00_%s%03d_00_DEM" % (ns, abs(int(math.floor(lat))), ew, abs(int(math.floor(lon))))


def load_tile(lat, lon, cache):
    n = tile_name(lat, lon)
    path = os.path.join(cache, n + ".tif")
    if not os.path.exists(path):
        os.makedirs(cache, exist_ok=True)
        req = urllib.request.Request(URL.format(n=n), headers={"User-Agent": "worldscript-tools/0.1"})
        print("hämtar", n)
        with urllib.request.urlopen(req) as r, open(path, "wb") as f:
            f.write(r.read())
    return np.array(Image.open(path), dtype=np.float32)


class Dem:
    def __init__(self, cache):
        self.cache = cache
        self.tiles = {}

    def h(self, lat, lon):
        key = (int(math.floor(lat)), int(math.floor(lon)))
        if key not in self.tiles:
            self.tiles[key] = load_tile(lat, lon, self.cache)
        a = self.tiles[key]
        H, W = a.shape
        r = (key[0] + 1 - lat) * H - 0.5
        c = (lon - key[1]) * W - 0.5
        r0 = min(max(int(math.floor(r)), 0), H - 2)
        c0 = min(max(int(math.floor(c)), 0), W - 2)
        fr = min(max(r - r0, 0.0), 1.0)
        fc = min(max(c - c0, 0.0), 1.0)
        return float(a[r0, c0] * (1 - fr) * (1 - fc) + a[r0 + 1, c0] * fr * (1 - fc) + a[r0, c0 + 1] * (1 - fr) * fc
                     + a[r0 + 1, c0 + 1] * fr * fc)


def main():
    a = sys.argv[1:]
    opt = lambda k, d: a[a.index(k) + 1] if k in a else d
    step = float(opt("--step", "5"))
    pad = float(opt("--pad", "300"))
    smooth = int(opt("--smooth", "1"))
    cache = opt("--cache", os.path.join(os.path.expanduser("~"), ".cache", "worldscript", "dem"))
    pos = [x for i, x in enumerate(a) if not x.startswith("--") and (i == 0 or not a[i - 1].startswith("--"))]
    if "--center" in a:
        lat0, lon0 = map(float, opt("--center", "").split(","))
        size = float(opt("--size", "3000"))
        ox, oz = -size / 2, -size / 2
        out = pos[0]
        x0, z0, x1, z1 = -pad, -pad, size + pad, size + pad
    else:
        city = json.load(open(pos[0]))
        lat0, lon0 = city["origin_latlon"]
        ox, oz = city["offset_m"]
        size = float(city["size_m"])
        out = pos[1]
        x0, z0, x1, z1 = -pad, -pad, size + pad, size + pad
    k = math.cos(math.radians(lat0))
    dem = Dem(cache)
    nx = int((x1 - x0) / step) + 1
    nz = int((z1 - z0) / step) + 1
    g = np.zeros((nz, nx), np.float32)
    for j in range(nz):
        z = z0 + j * step + oz
        lat = lat0 - math.degrees(z / R)
        for i in range(nx):
            x = x0 + i * step + ox
            lon = lon0 + math.degrees(x / (R * k))
            g[j, i] = dem.h(lat, lon)
    # utjämning (ytmodellens trädkronor och 30 m-trappor): enkel 3x3-medel, n gånger
    for _ in range(smooth):
        p = np.pad(g, 1, mode="edge")
        g = sum(p[dj:dj + nz, di:di + nx] for dj in range(3) for di in range(3)) / 9.0
    base = float(math.floor(g.min()))
    hdm = np.round((g - base) * 10).astype(int).flatten().tolist()
    res = {"dem": 1, "source": "Copernicus DEM GLO-30 © DLR e.V. 2010-2014 och © Airbus Defence and Space GmbH 2014-2018, "
           "Copernicus-programmet (EU/ESA)", "origin": [x0, z0], "step_m": step, "nx": nx, "nz": nz, "base_m": base,
           "h_dm": hdm}
    json.dump(res, open(out, "w"), separators=(",", ":"))
    print("rutnät %d x %d, steg %.1f m, höjd %.1f-%.1f m ö.h., %s" % (nx, nz, step, g.min(), g.max(), out))


if __name__ == "__main__":
    main()
