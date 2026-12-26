#!/usr/bin/env python3
"""Verktyg för turer och utplacering i en OSM-stad (stadsdata från tools/osm_city.py). Kräver numpy (bara verktyget).

  python3 tools/osm_tour.py check demo.json stad.json [--tall x,z,h ...]
      Kontrollerar varje kamerabana i demots tour: lägsta fria höjd över hus (+3 m) och träd (14 m) och farten.
      "<<< FÖR LÅGT" när banan går närmare än 4 m. --tall lägger till höga saker som inte är hus i datan (torn, spiror).
  python3 tools/osm_tour.py place annonser.json ut.json stad.json [--kind billboard]
      Placerar skyltar längs stadens körväg på fri mark (inte i hus eller på väg). Varje annons: {m: meter längs
      vägen, side: 1 höger | -1 vänster, width_m, ...data}. Ut: rekvisita för världens props.
  python3 tools/osm_tour.py water banor.json stad.json
      Listar punkter på torra land längs slutna banor ({id: [[x, z], ...]}), till exempel båtar.

Som bibliotek: `from osm_tour import City, Clearance, catmull, check_segment`.
Koordinater som i stadsdatan: meter, x österut, z söderut.
"""
import json
import math
import sys

import numpy as np


def inside(q, pts):
    c = False
    for i in range(len(pts)):
        a = pts[i]
        b = pts[i - 1]
        if (a[1] > q[1]) != (b[1] > q[1]) and q[0] < (b[0] - a[0]) * (q[1] - a[1]) / (b[1] - a[1]) + a[0]:
            c = not c
    return c


def seg_dist(q, a, b):
    ab = (b[0] - a[0], b[1] - a[1])
    l2 = ab[0] ** 2 + ab[1] ** 2 or 1e-6
    t = max(0.0, min(1.0, ((q[0] - a[0]) * ab[0] + (q[1] - a[1]) * ab[1]) / l2))
    return math.dist(q, (a[0] + ab[0] * t, a[1] + ab[1] * t))


class City:
    """Stadsdatan med uppslag: körvägen i meter, vattnet, husen och vägarna."""

    def __init__(self, path):
        self.d = json.load(open(path))
        self.size = float(self.d["size_m"])
        self.route = [tuple(p) for p in self.d.get("route", [])]
        self.cum = [0.0]
        for i in range(1, len(self.route)):
            self.cum.append(self.cum[-1] + math.dist(self.route[i - 1], self.route[i]))
        self.water = [a["pts"] for a in self.d.get("areas", []) if a["c"] == "water"]
        self.buildings = [b["pts"] for b in self.d.get("buildings", [])]

    def at(self, m):
        """Punkt och riktning m meter längs körvägen."""
        r = self.route
        for i in range(1, len(r)):
            if self.cum[i] >= m:
                t = (m - self.cum[i - 1]) / max(1e-6, self.cum[i] - self.cum[i - 1])
                a, b = r[i - 1], r[i]
                n = math.dist(a, b) or 1e-6
                return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), ((b[0] - a[0]) / n, (b[1] - a[1]) / n)
        return r[-1], (1.0, 0.0)

    def wet(self, q):
        return any(inside(q, p) for p in self.water)

    def free(self, q, w):
        """Ingen byggnad inom w*0.6+2 m och ingen väg (utom trädrader och broar) inom halva bredden + 2,5 m."""
        for pts in self.buildings:
            if abs(pts[0][0] - q[0]) < 200 and abs(pts[0][1] - q[1]) < 200:
                if inside(q, pts):
                    return False
                for i in range(len(pts)):
                    if seg_dist(q, pts[i - 1], pts[i]) < w * 0.6 + 2:
                        return False
        for r in self.d.get("roads", []):
            if r["c"] == "tree_row" or r["c"].startswith("b_"):
                continue
            pts = r["pts"]
            if abs(pts[0][0] - q[0]) > 1500 and abs(pts[-1][0] - q[0]) > 1500:
                continue
            for i in range(1, len(pts)):
                if seg_dist(q, pts[i - 1], pts[i]) < r["w"] / 2 + 2.5:
                    return False
        return True


class Clearance:
    """Höjdkarta (cell meter) över hus (+3 m) och träd (14 m), utvidgad en cell åt varje håll."""

    def __init__(self, city, cell=4.0, tall=()):
        s = city.size
        c = cell
        n = int(s / c) + 1
        h = np.zeros((n, n), np.float32)
        for b in city.d.get("buildings", []):
            pts = b["pts"]
            hb = float(b["h"]) + 3.0
            zs = [p[1] for p in pts]
            z0, z1 = int(max(0, min(zs)) / c), int(min(s - 1, max(zs)) / c) + 1
            for zi in range(z0, min(n - 1, z1) + 1):
                z = zi * c
                xs = []
                for i in range(len(pts)):
                    a = pts[i - 1]
                    q = pts[i]
                    if (a[1] > z) != (q[1] > z):
                        xs.append(a[0] + (z - a[1]) * (q[0] - a[0]) / (q[1] - a[1]))
                xs.sort()
                for k in range(0, len(xs) - 1, 2):
                    i0 = max(0, int(xs[k] / c))
                    i1 = min(n - 1, int(xs[k + 1] / c))
                    h[zi, i0:i1 + 1] = np.maximum(h[zi, i0:i1 + 1], hb)
        for t in city.d.get("gen", {}).get("trees", []):
            xi, zi = int(t[0] / c), int(t[1] / c)
            if 0 <= xi < n and 0 <= zi < n:
                h[zi, xi] = max(h[zi, xi], 14.0)
        p = np.pad(h, 1)
        h = np.max(np.stack([p[1 + dz:1 + dz + n, 1 + dx:1 + dx + n] for dz in (-1, 0, 1) for dx in (-1, 0, 1)]),
                   axis=0)
        for x, z, th in tall:
            xi, zi = int(x / c), int(z / c)
            h[max(0, zi - 3):zi + 4, max(0, xi - 3):xi + 4] = th
        self.h = h
        self.c = c
        self.n = n

    def at(self, x, z):
        xi, zi = int(x / self.c), int(z / self.c)
        return float(self.h[zi, xi]) if 0 <= xi < self.n and 0 <= zi < self.n else 0.0


def catmull(keys, e):
    """Samma bana som spelarens shot-segment: Catmull-Rom över [pos, look] med båglängd (look väger 0,1).
    Ger ([pos, look], banans längd)."""
    n = len(keys)
    v = lambda a: np.array(a, float)
    cum = [0.0]
    for i in range(1, n):
        cum.append(cum[-1] + max(0.01, np.linalg.norm(v(keys[i][0]) - v(keys[i - 1][0]))
                                 + 0.1 * np.linalg.norm(v(keys[i][1]) - v(keys[i - 1][1]))))
    t0 = e * cum[-1]
    i = 1
    while i < n - 1 and cum[i] < t0:
        i += 1
    t = min(1, max(0, (t0 - cum[i - 1]) / max(1e-6, cum[i] - cum[i - 1])))
    out = []
    for k in range(2):
        p1 = v(keys[i - 1][k])
        p2 = v(keys[i][k])
        p0 = v(keys[i - 2][k]) if i - 2 >= 0 else p1 - (p2 - p1)
        p3 = v(keys[i + 1][k]) if i + 1 < n else p2 + (p2 - p1)
        out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                          + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    return out, cum[-1]


def check_segment(name, seg, clr, low=4.0):
    """Skriver banans lägsta fria höjd och fart för shot- och orbit-segment; ger fria höjden (None för andra)."""
    worst = (1e9, None)
    if "keys" in seg:
        length = 0.0
        for j in range(201):
            (p, _), length = catmull(seg["keys"], j / 200)
            cl = p[1] - clr.at(p[0], p[2])
            if cl < worst[0]:
                worst = (cl, [round(float(x)) for x in p])
        speed = length / seg["s"]
    elif seg.get("do") == "orbit":
        c = seg["center"]
        r = seg["radius_m"]
        for j in range(101):
            a = math.radians(seg["start_deg"] + seg["sweep_deg"] * j / 100)
            p = [c[0] + math.sin(a) * r, c[1] + seg["height"], c[2] + math.cos(a) * r]
            cl = p[1] - clr.at(p[0], p[2])
            if cl < worst[0]:
                worst = (cl, [round(x) for x in p])
        speed = math.radians(abs(seg["sweep_deg"])) * r / seg["s"]
    else:
        return None
    flag = "  <<< FÖR LÅGT" if worst[0] < low else ""
    print("%-14s fri höjd %6.1f m vid %s, fart %.1f m/s%s" % (name, worst[0], worst[1], speed, flag))
    return worst[0]


def place_along_route(city, ads, kind="billboard", look_back_m=90.0):
    """Skyltar längs körvägen: sök fri mark nära ads[i].m, 14–40 m från vägen; framsidan mot vägen look_back_m bakåt."""
    out = []
    for ad0 in ads:
        ad = dict(ad0)
        m = ad.pop("m")
        side = ad.pop("side", 1)
        w = ad.get("width_m", 12)
        ok = None
        for dm in range(0, 80, 6):
            for off in (14, 18, 22, 27, 33, 40):
                for mm in (m + dm, m - dm):
                    p, t = city.at(mm)
                    r = (-t[1] * side, t[0] * side)
                    q = (p[0] + r[0] * off, p[1] + r[1] * off)
                    if city.free(q, w):
                        ok = (q, mm)
                        break
                if ok:
                    break
            if ok:
                break
        if not ok:
            print("ingen plats:", ad.get("text", ad))
            continue
        q, mm = ok
        f, _ = city.at(max(0, mm - look_back_m))
        out.append({"id": "%s_%d" % (kind, len(out)), "kind": kind, "at": [round(q[0], 1), round(q[1], 1)],
                    "face": [round(f[0], 1), round(f[1], 1)], "data": ad})
        print(ad.get("text", ""), round(mm), [round(v, 1) for v in q])
    return out


def dry_points(city, path, steps=10):
    dry = []
    for i in range(len(path)):
        a = path[i - 1]
        b = path[i]
        for k in range(steps):
            q = (a[0] + (b[0] - a[0]) * k / steps, a[1] + (b[1] - a[1]) * k / steps)
            if not city.wet(q):
                dry.append([round(q[0]), round(q[1])])
    return dry


def _opt_all(a, name):
    return [a[i + 1] for i in range(len(a) - 1) if a[i] == name]


def main():
    a = sys.argv[1:]
    if not a:
        print(__doc__)
        sys.exit(1)
    cmd = a[0]
    if cmd == "check" and len(a) >= 3:
        tall = [tuple(float(v) for v in s.split(",")) for s in _opt_all(a, "--tall")]
        city = City(a[2])
        clr = Clearance(city, tall=tall)
        tour = json.load(open(a[1]))["tour"]
        total = 0.0
        for i, seg in enumerate(tour.get("segments", [])):
            check_segment("%d %s" % (i, seg.get("do", "")), seg, clr)
            total += float(seg.get("s", 0))
        print("längd %.1f s" % total)
    elif cmd == "place" and len(a) >= 4:
        kind = _opt_all(a, "--kind")
        out = place_along_route(City(a[3]), json.load(open(a[1])), kind[0] if kind else "billboard")
        json.dump(out, open(a[2], "w"), ensure_ascii=False)
    elif cmd == "water" and len(a) >= 3:
        city = City(a[2])
        bad = 0
        for bid, path in json.load(open(a[1])).items():
            dry = dry_points(city, path)
            bad += len(dry)
            print(bid, "torra punkter:", len(dry), dry[:4])
        sys.exit(1 if bad else 0)
    else:
        print(__doc__)
        sys.exit(1)


if __name__ == "__main__":
    main()
