#!/usr/bin/env python3
"""OSM (Overpass JSON) + en körväg (OSRM GeoJSON) -> kompakt stadsdata för generatorn city.osm.

Körs en gång när ett demo skapas; spelaren gör aldrig nätanrop (utvecklingskontraktet punkt 7).
Data © OpenStreetMap-bidragsgivare, ODbL (https://www.openstreetmap.org/copyright).

  python3 tools/osm_city.py overpass.json route.json ut.json [--band 230] [--ends 380] [--lowrise-start 600]

Koordinater: meter, x österut, z söderut (Godots -z = norr), förskjutna så att allt ligger i [pad, size - pad].
"""
import json
import math
import sys

R = 6371008.8


def proj(lat0, lon0):
    k = math.cos(math.radians(lat0))
    return lambda lat, lon: (math.radians(lon - lon0) * R * k, -math.radians(lat - lat0) * R)


def seg_dist(p, a, b):
    ax, az = a
    bx, bz = b
    px, pz = p
    dx, dz = bx - ax, bz - az
    L = dx * dx + dz * dz
    t = 0.0 if L == 0 else max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / L))
    qx, qz = ax + dx * t, az + dz * t
    return math.hypot(px - qx, pz - qz)


class Near:
    """Avstånd till körvägen via ett grovt rutnät över vägens delsträckor."""

    def __init__(self, line, cell=100.0):
        self.cell = cell
        self.g = {}
        for i in range(len(line) - 1):
            a, b = line[i], line[i + 1]
            for k in range(0, 11):
                x = a[0] + (b[0] - a[0]) * k / 10
                z = a[1] + (b[1] - a[1]) * k / 10
                self.g.setdefault((int(x // cell), int(z // cell)), set()).add(i)
        self.line = line

    def dist(self, p, maxd):
        r = int(maxd // self.cell) + 1
        cx, cz = int(p[0] // self.cell), int(p[1] // self.cell)
        best = 1e18
        for ix in range(cx - r, cx + r + 1):
            for iz in range(cz - r, cz + r + 1):
                for i in self.g.get((ix, iz), ()):
                    best = min(best, seg_dist(p, self.line[i], self.line[i + 1]))
        return best


ROAD_W = {"motorway": 11.0, "motorway_link": 5.5, "trunk": 10.0, "primary": 9.0, "secondary": 8.0, "secondary_link": 5.0,
          "tertiary": 7.0, "tertiary_link": 5.0, "residential": 6.0, "unclassified": 6.0, "living_street": 5.0, "service": 3.8,
          "pedestrian": 6.0, "cycleway": 2.6, "footway": 2.0, "path": 1.6, "steps": 2.0}


def levels_guess(t, area):
    if "building:levels" in t:
        try:
            return max(1, int(float(t["building:levels"].split(";")[0])))
        except ValueError:
            pass
    b = t.get("building", "yes")
    if b in ("garage", "garages", "shed", "roof", "carport", "hut", "kiosk", "service"):
        return 1
    if b in ("house", "detached", "semidetached_house", "terrace", "bungalow"):
        return 2 if area > 90 else 1
    if b == "apartments":
        return 4 if area < 900 else 6
    if b in ("industrial", "warehouse", "retail", "supermarket", "commercial"):
        return 2
    if b in ("church", "cathedral"):
        return 4
    # building=yes: gissa på storleken (små = villa/radhus, mellan = flerbostadshus, stora = industri/handel)
    if area < 60:
        return 1
    if area < 260:
        return 2
    if area < 1500:
        return 4
    return 3


def area_of(pts):
    s = 0.0
    for i in range(len(pts)):
        x1, z1 = pts[i]
        x2, z2 = pts[(i + 1) % len(pts)]
        s += x1 * z2 - x2 * z1
    return abs(s) * 0.5


def main():
    a = sys.argv[1:]
    if len(a) < 3:
        print(__doc__)
        sys.exit(1)
    band = float(a[a.index("--band") + 1]) if "--band" in a else 230.0
    ends = float(a[a.index("--ends") + 1]) if "--ends" in a else 380.0
    osm = json.load(open(a[0]))
    route = json.load(open(a[1]))["routes"][0]["geometry"]["coordinates"]
    lat0 = sum(c[1] for c in route) / len(route)
    lon0 = sum(c[0] for c in route) / len(route)
    P = proj(lat0, lon0)
    line = [P(c[1], c[0]) for c in route]
    near = Near(line)
    e0, e1 = line[0], line[-1]

    def keep(pts, d):
        for p in pts[:: max(1, len(pts) // 8)] + [pts[-1]]:
            if near.dist(p, d) < d or math.hypot(p[0] - e0[0], p[1] - e0[1]) < ends or math.hypot(p[0] - e1[0], p[1] - e1[1]) < ends:
                return True
        return False

    out_b, out_r, out_a = [], [], []
    for e in osm["elements"]:
        if e.get("type") != "way" or "geometry" not in e:
            continue
        t = e.get("tags", {})
        pts = [P(g["lat"], g["lon"]) for g in e["geometry"]]
        if len(pts) < 2:
            continue
        if "building" in t and t["building"] not in ("bridge", "construction"):
            if pts[0] == pts[-1]:
                pts = pts[:-1]
            if len(pts) < 3 or not keep(pts, band):
                continue
            ar = area_of(pts)
            lv = levels_guess(t, ar)
            h = None
            if "height" in t:
                try:
                    h = float(t["height"].replace("m", "").strip())
                except ValueError:
                    h = None
            out_b.append({"id": e["id"], "t": t["building"], "lv": lv, "h": round(h if h else lv * 3.0 + 0.6, 1),
                          "name": t.get("name", ""), "mat": t.get("building:material", ""), "roof": t.get("roof:shape", ""),
                          "pts": [[round(x, 2), round(z, 2)] for x, z in pts]})
        elif "highway" in t and t["highway"] in ROAD_W:
            if not keep(pts, band + 60):
                continue
            w = ROAD_W[t["highway"]]
            if "lanes" in t:
                try:
                    w = max(w, float(t["lanes"]) * 3.4)
                except ValueError:
                    pass
            out_r.append({"id": e["id"], "c": t["highway"], "w": w, "name": t.get("name", ""), "oneway": t.get("oneway", "") == "yes",
                          "bridge": t.get("bridge", "") == "yes", "layer": int(t.get("layer", "0") or 0) if t.get("layer", "0").lstrip("-").isdigit() else 0,
                          "pts": [[round(x, 2), round(z, 2)] for x, z in pts]})
        else:
            cls = t.get("landuse") or t.get("leisure") or t.get("natural") or ""
            if cls in ("grass", "park", "meadow", "recreation_ground", "forest", "wood", "scrub", "water", "pitch", "playground", "village_green", "cemetery") and pts[0] == pts[-1]:
                if not keep(pts, band + 150):
                    continue
                out_a.append({"id": e["id"], "c": cls, "pts": [[round(x, 2), round(z, 2)] for x, z in pts[:-1]]})
    # låghusområde vid starten (t.ex. 1960-talets radhus och villor): building=yes utan våningar blir 1-2 våningar
    if "--lowrise-start" in a:
        lr = float(a[a.index("--lowrise-start") + 1])
        for b in out_b:
            c = (sum(p[0] for p in b["pts"]) / len(b["pts"]), sum(p[1] for p in b["pts"]) / len(b["pts"]))
            if b["t"] == "yes" and math.hypot(c[0] - e0[0], c[1] - e0[1]) < lr and area_of(b["pts"]) < 1400:
                b["lv"] = 1 if area_of(b["pts"]) < 45 else 2
                b["h"] = round(b["lv"] * 2.8 + 0.5, 1)
                b["low"] = 1
    # förskjut så att allt ligger i [pad, size - pad]
    xs = [p[0] for p in line] + [p[0] for b in out_b for p in b["pts"]]
    zs = [p[1] for p in line] + [p[1] for b in out_b for p in b["pts"]]
    pad = 60.0
    ox, oz = min(xs) - pad, min(zs) - pad
    size = max(max(xs) - min(xs), max(zs) - min(zs)) + 2 * pad
    sh = lambda pts: [[round(x - ox, 2), round(z - oz, 2)] for x, z in pts]
    for coll in (out_b, out_r, out_a):
        for it in coll:
            it["pts"] = sh(it["pts"])
    res = {"source": "© OpenStreetMap-bidragsgivare (ODbL), körväg OSRM", "origin_latlon": [lat0, lon0], "offset_m": [ox, oz],
           "size_m": math.ceil(size), "route": sh(line), "buildings": out_b, "roads": out_r, "areas": out_a}
    json.dump(res, open(a[2], "w"), ensure_ascii=False, separators=(",", ":"))
    print("byggnader %d, vägar %d, ytor %d, storlek %d m, väg %.0f m" % (len(out_b), len(out_r), len(out_a), res["size_m"],
          sum(math.hypot(line[i + 1][0] - line[i][0], line[i + 1][1] - line[i][1]) for i in range(len(line) - 1))))


if __name__ == "__main__":
    main()
