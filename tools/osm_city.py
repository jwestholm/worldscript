#!/usr/bin/env python3
"""OSM (Overpass JSON, `out geom`) + en körväg (OSRM GeoJSON) -> kompakt stadsdata för generatorn city.osm.

Körs en gång när ett demo skapas; spelaren gör aldrig nätanrop (utvecklingskontraktet punkt 7).
Data © OpenStreetMap-bidragsgivare, ODbL (https://www.openstreetmap.org/copyright). Kräver numpy (bara verktyget).

  python3 tools/osm_city.py overpass.json route.json|- ut.json [--bbox s,w,n,e] [--center lat,lon] [--seed N]
      [--street-trees R]

route.json kan vara - (ingen körväg). --center är stadens centrum för husgissningen (standard: mitten av --bbox,
annars mitten av datan). --street-trees R: gatuträd längs större gator och gågator inom R m från centrum.

Allt i Overpass-svaret tas med. Hus utan våningar får en gissning efter markanvändning, storlek, form och avstånd
till centrum (--center). Träd, gatlyktor och övergångsställen läggs ut på fria ytor (deterministiskt, --seed).

Koordinater: meter, x österut, z söderut (Godots -z = norr), förskjutna så att allt ligger i [pad, size - pad].
"""
import json
import math
import sys
import zlib

import numpy as np

R = 6371008.8

ROAD_W = {"motorway": 11.0, "motorway_link": 5.5, "trunk": 10.0, "trunk_link": 5.5, "primary": 9.0, "primary_link": 5.5,
          "secondary": 8.0, "secondary_link": 5.0, "tertiary": 7.0, "tertiary_link": 5.0, "residential": 6.0,
          "unclassified": 6.0, "living_street": 5.0, "service": 3.8, "pedestrian": 6.0, "cycleway": 2.6, "footway": 2.0,
          "path": 1.6, "steps": 2.0, "track": 3.0, "bridleway": 2.0}
CAR_ROADS = {"motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link", "secondary", "secondary_link",
             "tertiary", "tertiary_link", "residential", "unclassified", "living_street", "service"}
AREA_CLS = {"grass", "park", "meadow", "recreation_ground", "forest", "wood", "scrub", "water", "pitch", "playground",
            "village_green", "cemetery", "grassland", "garden", "beach", "sand", "allotments", "farmland", "orchard",
            "parking", "roofpark", "pedestrian", "square", "railway", "construction", "brownfield", "industrial", "retail",
            "commercial", "residential", "marina", "sports_centre", "wetland", "heath", "flowerbed", "greenfield",
            "religious", "education", "school", "university", "hospital", "dog_park", "garages", "plant_nursery"}
CSS = {"white": "ffffff", "lightyellow": "fff8d8", "yellow": "e8d060", "tan": "d2b48c", "salmon": "e09070",
       "darksalmon": "d08a70", "bisque": "f0d8b8", "firebrick": "9a3328", "red": "9a3328", "gray": "8a8a8a",
       "grey": "8a8a8a", "brown": "6a4a32", "beige": "e0d4b0", "black": "303030", "silver": "b8b8b8",
       "lightgrey": "c8c8c8", "lightgray": "c8c8c8", "darkgray": "5a5a5a", "darkgrey": "5a5a5a", "orange": "d08040",
       "green": "4a6a40", "blue": "4a5a7a", "cream": "f0e6c8", "ivory": "f4f0e0", "maroon": "6a2a22", "khaki": "c8b880",
       "wheat": "e8d8b0", "sienna": "8a4a30", "peru": "c08850", "linen": "f0e8dc", "lightblue": "a8c0d8"}


def proj(lat0, lon0):
    k = math.cos(math.radians(lat0))
    return lambda lat, lon: (math.radians(lon - lon0) * R * k, -math.radians(lat - lat0) * R)


def area_signed(pts):
    s = 0.0
    for i in range(len(pts)):
        x1, z1 = pts[i]
        x2, z2 = pts[(i + 1) % len(pts)]
        s += x1 * z2 - x2 * z1
    return s * 0.5


def centroid(pts):
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


def inside(p, poly):
    x, z = p
    c = False
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[i - 1]
        if (z1 > z) != (z2 > z) and x < (x2 - x1) * (z - z1) / (z2 - z1) + x1:
            c = not c
    return c


def obb(pts):
    """Omslutande rektangel längs den längsta sidan: (bredd, längd)."""
    best, ax = 0.0, (1.0, 0.0)
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        if L > best:
            best, ax = L, ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
    ay = (-ax[1], ax[0])
    us = [p[0] * ax[0] + p[1] * ax[1] for p in pts]
    vs = [p[0] * ay[0] + p[1] * ay[1] for p in pts]
    w, l = max(vs) - min(vs), max(us) - min(us)
    return (min(w, l), max(w, l))


def clip_rect(pts, x0, z0, x1, z1):
    """Sutherland-Hodgman mot en rektangel (fungerar för icke-konvexa polygoner; kanter längs rutan kan bli dubbla)."""
    def clip(poly, inside_f, cross_f):
        out = []
        n = len(poly)
        for i in range(n):
            cur, prv = poly[i], poly[i - 1]
            ci, pi = inside_f(cur), inside_f(prv)
            if ci:
                if not pi:
                    out.append(cross_f(prv, cur))
                out.append(cur)
            elif pi:
                out.append(cross_f(prv, cur))
        return out

    def ix(a, b, x):
        t = (x - a[0]) / (b[0] - a[0])
        return (x, a[1] + (b[1] - a[1]) * t)

    def iz(a, b, z):
        t = (z - a[1]) / (b[1] - a[1])
        return (a[0] + (b[0] - a[0]) * t, z)

    poly = [tuple(p) for p in pts]
    for f, c in ((lambda p: p[0] >= x0, lambda a, b: ix(a, b, x0)), (lambda p: p[0] <= x1, lambda a, b: ix(a, b, x1)),
                 (lambda p: p[1] >= z0, lambda a, b: iz(a, b, z0)), (lambda p: p[1] <= z1, lambda a, b: iz(a, b, z1))):
        if not poly:
            break
        poly = clip(poly, f, c)
    return poly


def h01(*a):
    return (zlib.crc32(repr(a).encode()) & 0xFFFFFF) / float(0xFFFFFF)


def num(s):
    try:
        return float(str(s).replace("m", "").replace(",", ".").replace("'", "").split(";")[0].strip())
    except ValueError:
        return None


def stitch(ways):
    """Ytterleder i en relation -> slutna ringar (lederna kan gå åt olika håll)."""
    segs = [list(w) for w in ways if len(w) >= 2]
    rings = []
    while segs:
        cur = segs.pop(0)
        changed = True
        while cur[0] != cur[-1] and changed:
            changed = False
            for i, s in enumerate(segs):
                if s[0] == cur[-1]:
                    cur += s[1:]
                elif s[-1] == cur[-1]:
                    cur += s[::-1][1:]
                elif s[-1] == cur[0]:
                    cur = s + cur[1:]
                elif s[0] == cur[0]:
                    cur = s[::-1] + cur[1:]
                else:
                    continue
                segs.pop(i)
                changed = True
                break
        if cur[0] == cur[-1] and len(cur) >= 4:
            rings.append(cur[:-1])
    return rings


class Grid:
    """Grovt rutnät över ytor (för: vilken markanvändning ligger huset i)."""

    def __init__(self, cell=200.0):
        self.cell = cell
        self.g = {}

    def add(self, item, pts):
        xs = [p[0] for p in pts]
        zs = [p[1] for p in pts]
        for ix in range(int(min(xs) // self.cell), int(max(xs) // self.cell) + 1):
            for iz in range(int(min(zs) // self.cell), int(max(zs) // self.cell) + 1):
                self.g.setdefault((ix, iz), []).append((item, pts))

    def at(self, p):
        return [it for it, pts in self.g.get((int(p[0] // self.cell), int(p[1] // self.cell)), []) if inside(p, pts)]


def guess(t, pts, lu, dist_c, hid):
    """-> (våningar, höjd till takfot, taktyp, låghus). Taggar går före; annars efter typ, storlek, form och läge."""
    a = abs(area_signed(pts))
    w, L = obb(pts)
    b = t.get("building", t.get("building:part", "yes"))
    r = h01(hid, "r")
    lv = None
    if "building:levels" in t:
        lv = num(t["building:levels"])
        lv = max(1, int(lv)) if lv is not None and lv > 0 else None
    h = num(t["height"]) if "height" in t else None
    roof = t.get("roof:shape", "")
    low = 0
    if lv is None:
        if b in ("garage", "garages", "shed", "roof", "carport", "hut", "kiosk", "service", "toilets", "storage_tank"):
            lv = 1
        elif b in ("house", "detached", "semidetached_house", "bungalow"):
            lv = 2 if a > 110 and r > 0.35 else 1
            low = 1
        elif b == "terrace":
            lv = 2 if r > 0.4 else 1
            low = 1
        elif b in ("industrial", "warehouse", "retail", "supermarket", "commercial", "sports_hall"):
            lv = 2
        elif b in ("church", "cathedral", "chapel"):
            lv = 3
        elif b in ("school", "hospital", "public", "office", "university"):
            lv = 3 if a < 2500 else 4
        elif b in ("apartments", "residential"):
            lv = 3 + int(r * 3) if dist_c > 900 else 4 + int(r * 3)
        else:
            if a < 32:
                lv = 1
            elif "industrial" in lu or "commercial" in lu or "retail" in lu or "railway" in lu:
                lv = 2 if a < 600 else 1
            elif dist_c < 950:
                # innerstaden: kvarter med 4-6 våningar, små gårdshus lägre
                # små hus i innerstaden (gårdshus, trähus på Kyrkbacken) är låga; kvartershusen 4-6 våningar
                lv = (2 + int(r * 1.6)) if a < 160 else ((2 + int(r * 2.5)) if a < 380 else ((3 + int(r * 2.5)) if a < 900 else (4 + int(r * 3))))
            elif "residential" in lu or "garages" in lu or (dist_c > 1300 and not lu):
                weff = a / max(L, 1.0)  # förskjutna radhuslängor: den omslutande rektangeln är för bred
                if a < 230 and w < 14:
                    lv = 1 if (a < 115 or r < 0.45) else 2
                    low = 1
                elif weff < 12.0 and L > 20 and a < 2200:
                    lv = 1 if r < 0.55 else 2  # radhuslängor
                    low = 1
                elif a < 1400:
                    lv = 3 if r < 0.6 else 4  # lamellhus
                else:
                    lv = 4 + int(r * 5)
            else:
                lv = 1 if a < 120 else (2 if a < 600 else (3 if a < 2500 else 2))
    if h is None:
        fh = 2.8 if low else 3.1
        if b in ("industrial", "warehouse", "retail", "supermarket", "sports_hall") or (a > 2500 and lv <= 2):
            fh = 4.5
        h = lv * fh + (0.6 if not low else 0.4)
    if roof == "":
        if low or a < 32:
            roof = "gabled" if r < 0.72 else "hipped"
        elif dist_c < 950 and a < 1500:
            roof = "hipped" if r < 0.45 else ("gabled" if r < 0.7 else "flat")
        elif b in ("church", "chapel"):
            roof = "gabled"
        elif lv <= 4 and w < 16 and a < 1400:
            roof = "gabled" if r < 0.65 else "flat"
        else:
            roof = "flat"
    return lv, round(h, 1), roof, low


def main():
    a = sys.argv[1:]
    if len(a) < 3:
        print(__doc__)
        sys.exit(1)
    osm = json.load(open(a[0]))
    route = [] if a[1] == "-" else json.load(open(a[1]))["routes"][0]["geometry"]["coordinates"]
    seed = int(a[a.index("--seed") + 1]) if "--seed" in a else 7
    lats, lons = [], []
    for e in osm["elements"]:
        for g in e.get("geometry", []) or []:
            lats.append(g["lat"])
            lons.append(g["lon"])
    bb = None
    if "--bbox" in a:
        bb = [float(v) for v in a[a.index("--bbox") + 1].split(",")]  # s,w,n,e
    lat0 = (bb[0] + bb[2]) / 2 if bb else sum(lats) / len(lats)
    lon0 = (bb[1] + bb[3]) / 2 if bb else sum(lons) / len(lons)
    P = proj(lat0, lon0)
    cen = (lat0, lon0)
    if "--center" in a:
        cen = tuple(float(v) for v in a[a.index("--center") + 1].split(","))
    C = P(*cen)
    line = [P(c[1], c[0]) for c in route]

    def clip_ok(pts):
        if not bb:
            return True
        x0, z1 = P(bb[0], bb[1])
        x1, z0 = P(bb[2], bb[3])
        return any(x0 - 50 < p[0] < x1 + 50 and z0 - 50 < p[1] < z1 + 50 for p in pts)

    ways = {}
    for e in osm["elements"]:
        if e.get("type") == "way" and "geometry" in e:
            ways[e["id"]] = [P(g["lat"], g["lon"]) for g in e["geometry"] if g]

    # ytor först (markanvändning för husens gissning)
    out_a, lu_grid = [], Grid()
    areas_src = []
    for e in osm["elements"]:
        t = e.get("tags", {})
        cls = t.get("landuse") or t.get("leisure") or t.get("natural") or t.get("amenity") or t.get("place") or ""
        if t.get("highway") == "pedestrian" and t.get("area") == "yes":
            cls = "pedestrian"
        if t.get("place") == "square":
            cls = "square"
        if cls == "parking" and t.get("parking") in ("multi-storey", "underground"):
            continue
        if cls == "parking" and t.get("parking") == "rooftop":
            cls = "roofpark"  # läggs på huset den ligger på (nedan), ritas inte på marken
        if cls not in AREA_CLS:
            continue
        rings = []
        if e["type"] == "way" and e["id"] in ways:
            pts = ways[e["id"]]
            if len(pts) >= 4 and pts[0] == pts[-1]:
                rings = [pts[:-1]]
        elif e["type"] == "relation":
            outer = [[P(g["lat"], g["lon"]) for g in m.get("geometry", []) if g] for m in e.get("members", [])
                     if m.get("role") == "outer" and m.get("geometry")]
            rings = stitch(outer)
        for pts in rings:
            if not clip_ok(pts):
                continue
            areas_src.append((cls, pts, e["id"]))
            if cls in ("residential", "industrial", "commercial", "retail", "railway", "garages", "education",
                       "school", "university", "hospital", "religious"):
                lu_grid.add(cls, pts)
    # stora ytor först så att små (gräs i en park) hamnar ovanpå
    areas_src.sort(key=lambda x: -abs(area_signed(x[1])))
    for cls, pts, eid in areas_src:
        if cls in ("residential", "commercial", "retail", "education", "school", "university", "hospital", "religious",
                   "garages", "construction", "brownfield", "greenfield"):
            pass_cls = cls
        else:
            pass_cls = cls
        out_a.append({"id": eid, "c": pass_cls, "pts": pts})

    # hus (vägar med building, relationer med ytterringar och gårdar, byggnadsdelar)
    out_b = []
    for e in osm["elements"]:
        t = e.get("tags", {})
        if "building" not in t and "building:part" not in t:
            continue
        if t.get("building") in ("bridge", "construction", "no") or t.get("building:part") == "no":
            continue
        rings, holes = [], []
        if e["type"] == "way" and e["id"] in ways:
            pts = ways[e["id"]]
            if len(pts) >= 4 and pts[0] == pts[-1]:
                rings = [pts[:-1]]
        elif e["type"] == "relation":
            outer = [[P(g["lat"], g["lon"]) for g in m.get("geometry", []) if g] for m in e.get("members", [])
                     if m.get("role") == "outer" and m.get("geometry")]
            inner = [[P(g["lat"], g["lon"]) for g in m.get("geometry", []) if g] for m in e.get("members", [])
                     if m.get("role") == "inner" and m.get("geometry")]
            rings = stitch(outer)
            holes = stitch(inner)
        for pts in rings:
            if len(pts) < 3 or not clip_ok(pts) or abs(area_signed(pts)) < 4.0:
                continue
            c = centroid(pts)
            lu = lu_grid.at(c)
            dist_c = math.hypot(c[0] - C[0], c[1] - C[1])
            lv, h, roof, low = guess(t, pts, lu, dist_c, e["id"])
            it = {"id": e["id"], "t": t.get("building", "part"), "lv": lv, "h": h, "roof": roof,
                  "pts": pts}
            if low:
                it["low"] = 1
            if "building:part" in t and "building" not in t:
                it["part"] = 1
            mh = num(t.get("min_height", "")) if "min_height" in t else None
            if mh:
                it["mh"] = mh
            if t.get("name"):
                it["name"] = t["name"]
            col = t.get("building:colour", "").lower().strip()
            if col:
                it["col"] = col.lstrip("#") if col.startswith("#") else CSS.get(col, "")
            rc = t.get("roof:colour", "").lower().strip()
            if rc:
                it["rcol"] = rc.lstrip("#") if rc.startswith("#") else CSS.get(rc, "")
            mat = t.get("building:material", "")
            if mat:
                it["mat"] = mat
            if "roof:height" in t and num(t["roof:height"]):
                it["rh"] = num(t["roof:height"])
            if "residential" in lu and not low and dist_c > 950:
                it["sub"] = 1  # förort
            if dist_c < 950:
                it["city"] = 1
            hs = [hh for hh in holes if inside(centroid(hh), pts)]
            if hs:
                it["holes"] = hs
            out_b.append(it)
    # delar som står på ett hus: huset självt lämnas (spiran står på kyrkan); ett hus som helt täcks av delar sänks
    # inte här, kinden ritar båda

    # vägar, järnväg, vattendrag
    out_r, out_w = [], []
    for e in osm["elements"]:
        if e.get("type") != "way" or e["id"] not in ways:
            continue
        t = e.get("tags", {})
        pts = ways[e["id"]]
        if len(pts) < 2 or not clip_ok(pts):
            continue
        if "highway" in t and t["highway"] in ROAD_W and t.get("area") != "yes":
            c = t["highway"]
            w = ROAD_W[c]
            if "width" in t and num(t["width"]):
                w = max(1.2, min(30.0, num(t["width"])))
            elif "lanes" in t and num(t["lanes"]):
                w = max(w, num(t["lanes"]) * (3.5 if c.startswith("motorway") or c.startswith("trunk") else 3.2))
            lay = num(t.get("layer", "0")) or 0
            it = {"id": e["id"], "c": c, "w": round(w, 1), "pts": pts}
            if t.get("name"):
                it["name"] = t["name"]
            if t.get("oneway") == "yes" or c in ("motorway", "motorway_link") or t.get("junction") == "roundabout":
                it["ow"] = 1
            if t.get("bridge", "no") not in ("no", ""):
                it["br"] = 1
            if t.get("tunnel", "no") not in ("no", ""):
                it["tu"] = 1
            if lay:
                it["ly"] = int(lay)
            if num(t.get("lanes", "")):
                it["ln"] = int(num(t["lanes"]))
            if t.get("surface") in ("paving_stones", "sett", "cobblestone", "unhewn_cobblestone"):
                it["sf"] = "stone"
            elif t.get("surface") in ("gravel", "fine_gravel", "compacted", "dirt", "ground", "grass"):
                it["sf"] = "gravel"
            if t.get("junction") == "roundabout":
                it["rb"] = 1
            out_r.append(it)
        elif t.get("railway") in ("rail", "light_rail", "tram", "narrow_gauge", "disused", "abandoned") and t.get("railway") != "abandoned":
            it = {"id": e["id"], "c": "rail", "w": 3.4, "pts": pts}
            if t.get("bridge", "no") not in ("no", ""):
                it["br"] = 1
            lay = num(t.get("layer", "0")) or 0
            if lay:
                it["ly"] = int(lay)
            if t.get("service") in ("yard", "siding", "spur"):
                it["sv"] = 1
            out_r.append(it)
        elif t.get("railway") == "platform":
            if pts[0] == pts[-1] and len(pts) >= 4:
                out_a.append({"id": e["id"], "c": "platform", "pts": pts[:-1]})
        elif t.get("waterway") in ("river", "stream", "canal", "ditch", "drain"):
            out_w.append({"id": e["id"], "c": t["waterway"], "w": {"river": 18.0, "canal": 10.0, "stream": 3.0}.get(t["waterway"], 1.5),
                          "pts": pts, "name": t.get("name", "")})
        elif t.get("barrier") in ("hedge", "fence", "wall", "retaining_wall", "city_wall"):
            out_r.append({"id": e["id"], "c": "b_" + t["barrier"], "w": 0.8 if t["barrier"] == "hedge" else 0.25, "pts": pts})
        elif t.get("man_made") in ("pier", "breakwater", "quay") or t.get("natural") == "tree_row":
            c = "pier" if t.get("man_made") else "tree_row"
            if c == "pier" and pts[0] == pts[-1]:
                out_a.append({"id": e["id"], "c": "pier", "pts": pts[:-1]})
            else:
                out_r.append({"id": e["id"], "c": c, "w": 3.0, "pts": pts})

    # punkter
    out_p = []
    for e in osm["elements"]:
        if e.get("type") != "node":
            continue
        t = e.get("tags", {})
        p = P(e["lat"], e["lon"])
        k = None
        if t.get("natural") == "tree":
            k = "tree"
        elif t.get("highway") in ("street_lamp", "traffic_signals", "bus_stop", "crossing"):
            k = t["highway"]
        elif "shop" in t and t.get("name"):
            k = "shop"
        elif t.get("amenity") in ("restaurant", "cafe", "fast_food", "pub", "bar", "bank", "pharmacy", "cinema", "theatre",
                                  "ice_cream", "fuel", "library", "nightclub") and t.get("name"):
            k = "shop"
        elif t.get("amenity") in ("bench", "waste_basket", "bicycle_parking", "fountain", "recycling", "post_box", "parking_entrance"):
            k = t["amenity"]
        elif t.get("tourism") in ("hotel", "museum", "artwork", "attraction", "viewpoint", "information") :
            k = "t_" + t["tourism"]
        elif t.get("man_made") in ("flagpole", "lighthouse", "mast", "tower", "chimney"):
            k = t["man_made"]
        elif t.get("advertising"):
            k = "ad"
        elif t.get("railway") in ("station", "halt"):
            k = "station"
        elif t.get("leisure") in ("playground", "picnic_table", "fitness_station"):
            k = t["leisure"]
        if k is None:
            continue
        it = {"k": k, "p": [round(p[0], 2), round(p[1], 2)]}
        nm = t.get("name") or t.get("brand") or ""
        if nm:
            it["n"] = nm
        if k == "shop":
            it["s"] = t.get("shop") or t.get("amenity") or ""
        if k == "crossing" and t.get("crossing") not in ("zebra", "marked", "uncontrolled", "traffic_signals"):
            continue
        out_p.append(it)

    # förskjut: allt i [pad, size - pad]
    xs = [p[0] for b in out_b for p in b["pts"]] + [p[0] for p in line]
    zs = [p[1] for b in out_b for p in b["pts"]] + [p[1] for p in line]
    if bb:
        x0, z1 = P(bb[0], bb[1])
        x1, z0 = P(bb[2], bb[3])
        xs += [x0, x1]
        zs += [z0, z1]
    pad = 60.0
    ox, oz = min(xs) - pad, min(zs) - pad
    size = max(max(xs) - min(xs), max(zs) - min(zs)) + 2 * pad
    r2 = lambda pts: [[round(x - ox, 2), round(z - oz, 2)] for x, z in pts]
    for coll in (out_b, out_r, out_a, out_w):
        for it in coll:
            it["pts"] = r2(it["pts"])
            if "holes" in it:
                it["holes"] = [r2(hh) for hh in it["holes"]]
    for it in out_p:
        it["p"] = [round(it["p"][0] - ox, 2), round(it["p"][1] - oz, 2)]
    # ytor som går utanför världen klipps grovt (punkter läggs in i rutan)
    S = math.ceil(size)
    kept = []
    for it in out_a:
        cp = clip_rect(it["pts"], 0.0, 0.0, float(S), float(S))
        if len(cp) >= 3 and abs(area_signed(cp)) > 1.0:
            it["pts"] = [[round(x, 2), round(z, 2)] for x, z in cp]
            kept.append(it)
    out_a[:] = kept

    # takparkeringar: på det hus som deras mittpunkt ligger i (b["rp"] = ytan), annars bort
    for it in [a for a in out_a if a["c"] == "roofpark"]:
        c = centroid(it["pts"])
        host = [b for b in out_b if not b.get("part") and inside(c, b["pts"])]
        if host:
            max(host, key=lambda b: abs(area_signed(b["pts"]))).setdefault("rp", []).append(it["pts"])
    out_a[:] = [a for a in out_a if a["c"] != "roofpark"]

    # butiker och restauranger: namnet blir en skylt på närmaste hus (inom 25 m)
    bgrid = {}
    for bi, it in enumerate(out_b):
        cx, cz = centroid(it["pts"])
        bgrid.setdefault((int(cx // 50), int(cz // 50)), []).append(bi)
    for p in out_p:
        if p["k"] != "shop" or not p.get("n"):
            continue
        px, pz = p["p"]
        best, bd = None, 25.0
        for ix in range(int(px // 50) - 1, int(px // 50) + 2):
            for iz in range(int(pz // 50) - 1, int(pz // 50) + 2):
                for bi in bgrid.get((ix, iz), []):
                    pts = out_b[bi]["pts"]
                    for i in range(len(pts)):
                        a1, b1 = pts[i], pts[i - 1]
                        dx, dz = b1[0] - a1[0], b1[1] - a1[1]
                        L2 = dx * dx + dz * dz
                        t = 0.0 if L2 == 0 else max(0.0, min(1.0, ((px - a1[0]) * dx + (pz - a1[1]) * dz) / L2))
                        dd = math.hypot(px - a1[0] - dx * t, pz - a1[1] - dz * t)
                        if dd < bd:
                            bd, best = dd, bi
        if best is not None:
            out_b[best].setdefault("signs", []).append([p["n"][:28], px, pz])
    # gatumöbler: övergångsställen, trafikljus, hållplatser får närmaste bilvägs riktning, bredd och sida
    grid = {}
    for ri, r in enumerate(out_r):
        if r["c"] not in CAR_ROADS:
            continue
        for k in range(1, len(r["pts"])):
            a1, b1 = r["pts"][k - 1], r["pts"][k]
            for gx in range(int(min(a1[0], b1[0]) // 50), int(max(a1[0], b1[0]) // 50) + 1):
                for gz in range(int(min(a1[1], b1[1]) // 50), int(max(a1[1], b1[1]) // 50) + 1):
                    grid.setdefault((gx, gz), []).append((ri, k))
    for p in out_p:
        if p["k"] not in ("crossing", "traffic_signals", "bus_stop"):
            continue
        px, pz = p["p"]
        bd, bs = 18.0, None
        for gx in (int(px // 50) - 1, int(px // 50), int(px // 50) + 1):
            for gz in (int(pz // 50) - 1, int(pz // 50), int(pz // 50) + 1):
                for ri, k in grid.get((gx, gz), []):
                    a1, b1 = out_r[ri]["pts"][k - 1], out_r[ri]["pts"][k]
                    dx, dz = b1[0] - a1[0], b1[1] - a1[1]
                    L2 = dx * dx + dz * dz
                    t = 0.0 if L2 == 0 else max(0.0, min(1.0, ((px - a1[0]) * dx + (pz - a1[1]) * dz) / L2))
                    qx, qz = a1[0] + dx * t, a1[1] + dz * t
                    dd = math.hypot(px - qx, pz - qz)
                    if dd < bd:
                        side = (dx * (pz - a1[1]) - dz * (px - a1[0]))
                        bd, bs = dd, (math.atan2(dx, dz), out_r[ri]["w"], qx, qz, 1 if side > 0 else -1, out_r[ri].get("br"))
        if bs is not None and not bs[5]:
            p["a"] = round(bs[0], 3)
            p["w"] = bs[1]
            p["sd"] = bs[4]
            p["q"] = [round(bs[2], 1), round(bs[3], 1)]
    street_r = float(a[a.index("--street-trees") + 1]) if "--street-trees" in a else 0.0
    gen = place_extras(out_b, out_r, out_a, out_w, out_p, S, seed, (C[0] - ox, C[1] - oz), street_r)
    res = {"source": "© OpenStreetMap-bidragsgivare (ODbL), körväg OSRM", "origin_latlon": [lat0, lon0],
           "offset_m": [ox, oz], "size_m": S, "center": [round(C[0] - ox, 1), round(C[1] - oz, 1)],
           "route": r2(line), "buildings": out_b, "roads": out_r, "areas": out_a, "water": out_w, "points": out_p,
           "gen": gen}
    json.dump(res, open(a[2], "w"), ensure_ascii=False, separators=(",", ":"))
    print("byggnader %d, vägar %d, ytor %d, vatten %d, punkter %d, träd %d, lyktor %d, storlek %d m" % (
        len(out_b), len(out_r), len(out_a), len(out_w), len(out_p), len(gen["trees"]), len(gen["lamps"]), S))


def place_extras(out_b, out_r, out_a, out_w, out_p, S, seed, center=(0.0, 0.0), street_r=0.0):
    """Träd på fria gröna ytor och i trädgårdar, gatlyktor längs bilvägarna. Ett rutnät (2 m) över upptaget."""
    cell = 2.0
    n = int(S / cell) + 1
    occ = np.zeros((n, n), dtype=np.uint8)  # 1 = hus/väg/vatten
    green = np.zeros((n, n), dtype=np.uint8)  # 1 = trädgård/förort, 2 = park/gräs, 3 = skog

    def fill(poly, arr, val, grow=0.0):
        pts = np.array(poly, dtype=np.float64) / cell
        z0 = max(0, int(pts[:, 1].min()))
        z1 = min(n - 1, int(pts[:, 1].max()) + 1)
        m = len(pts)
        for zi in range(z0, z1 + 1):
            zc = zi + 0.5
            xs = []
            for i in range(m):
                x1, za = pts[i]
                x2, zb = pts[i - 1]
                if (za > zc) != (zb > zc):
                    xs.append(x1 + (zc - za) * (x2 - x1) / (zb - za))
            xs.sort()
            for k in range(0, len(xs) - 1, 2):
                a0 = max(0, int(xs[k] - grow))
                a1 = min(n - 1, int(xs[k + 1] + grow))
                if a1 >= a0:
                    arr[zi, a0:a1 + 1] = np.maximum(arr[zi, a0:a1 + 1], val)

    def stroke(pts, w, arr, val):
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            steps = max(1, int(L / cell))
            for s in range(steps + 1):
                x = (a[0] + (b[0] - a[0]) * s / steps) / cell
                z = (a[1] + (b[1] - a[1]) * s / steps) / cell
                r = int(round((w / 2) / cell))
                xi, zi = int(x), int(z)
                if xi < -r or zi < -r or xi >= n + r or zi >= n + r:
                    continue  # utanför kartan (negativa index i numpy räknas från slutet!)
                arr[max(0, zi - r):min(n, zi + r + 1), max(0, xi - r):min(n, xi + r + 1)] = val

    for it in out_a:
        c = it["c"]
        v = {"residential": 1, "garden": 1, "park": 2, "grass": 2, "village_green": 2, "recreation_ground": 2,
             "cemetery": 2, "meadow": 2, "grassland": 2, "religious": 1, "education": 1, "school": 1,
             "forest": 3, "wood": 3, "scrub": 3}.get(c, 0)
        if v:
            fill(it["pts"], green, v)
    for it in out_a:
        if it["c"] in ("parking", "pitch", "pedestrian", "square", "water", "playground", "platform", "construction",
                       "marina", "sand", "beach"):
            fill(it["pts"], occ, 1)
    for it in out_b:
        fill(it["pts"], occ, 1, grow=0.6)
    for it in out_r:
        stroke(it["pts"], it["w"], occ, 1)
    for it in out_w:
        stroke(it["pts"], it["w"] + 4.0, occ, 1)
    rng = np.random.default_rng(seed)
    print("grönt (rutor): trädgård %d, park %d, skog %d; fria: %d %d %d" % tuple(
        [int((green == v).sum()) for v in (1, 2, 3)] + [int(((green == v) & (occ == 0)).sum()) for v in (1, 2, 3)]))
    trees = []
    for p in out_p:
        if p["k"] == "tree":
            xi, zi = int(p["p"][0] / cell), int(p["p"][1] / cell)
            if not (0 <= xi < n and 0 <= zi < n):
                continue
            trees.append([p["p"][0], p["p"][1], 2])
            occ[max(0, zi - 2):zi + 3, max(0, xi - 2):xi + 3] = 1
    # kandidater: jitter i ett rutnät med täthet efter typ (förort glest, park mer, skog tätt)
    dens = {1: 0.035, 2: 0.07, 3: 0.22}
    for gv, dn in dens.items():
        zz, xx = np.nonzero((green == gv) & (occ == 0))
        if len(zz) == 0:
            continue
        k = int(len(zz) * cell * cell * dn / 4.0)  # per 4 m² rutor
        sel = rng.choice(len(zz), size=min(k, len(zz)), replace=False)
        for i in sel:
            x = (xx[i] + rng.random()) * cell
            z = (zz[i] + rng.random()) * cell
            xi, zi = int(x / cell), int(z / cell)
            if occ[zi, xi]:
                continue
            sp = 0 if gv == 3 else (1 if rng.random() < 0.3 else 2)  # 0 barr/blandat, 1 björk, 2 lövträd
            if gv == 3:
                sp = 0 if rng.random() < 0.45 else (1 if rng.random() < 0.5 else 2)
            trees.append([round(x, 1), round(z, 1), int(sp)])
            r = 2 if gv == 3 else 3
            occ[max(0, zi - r):zi + r + 1, max(0, xi - r):xi + r + 1] = 1
    # trädgårdar: runt villor och radhus står träd (OSM har dem inte): försök vid slumpade väggar, 3-8 m ut
    for bi, it in enumerate(out_b):
        if not it.get("low"):
            continue
        pts = it["pts"]
        if area_signed(pts) < 0:
            pts = pts[::-1]
        per = sum(math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]) for i in range(len(pts)))
        tries = max(2, min(12, int(per / 14.0)))
        for k in range(tries):
            if rng.random() < 0.25:
                continue
            i = int(rng.random() * len(pts))
            a1, b1 = pts[i - 1], pts[i]
            L = math.hypot(b1[0] - a1[0], b1[1] - a1[1])
            if L < 2.0:
                continue
            t = rng.random()
            nx, nz = (b1[1] - a1[1]) / L, -(b1[0] - a1[0]) / L  # utåt för moturs ordning (x öster, z söder)
            dd = 3.0 + rng.random() * 5.0
            for sgn in (1.0, -1.0):
                x = a1[0] + (b1[0] - a1[0]) * t + nx * dd * sgn
                z = a1[1] + (b1[1] - a1[1]) * t + nz * dd * sgn
                xi, zi = int(x / cell), int(z / cell)
                if 0 <= xi < n and 0 <= zi < n and not occ[zi, xi]:
                    trees.append([round(x, 1), round(z, 1), 1 if rng.random() < 0.3 else 2])
                    occ[max(0, zi - 2):zi + 3, max(0, xi - 2):xi + 3] = 1
                    break
    # trädrader och alléer längs större gator i innerstaden finns inte i datan: läggs inte till här (OSM vet bäst)
    for it in out_r:
        if it["c"] == "tree_row":
            pts = it["pts"]
            for i in range(len(pts) - 1):
                a, b = pts[i], pts[i + 1]
                L = math.hypot(b[0] - a[0], b[1] - a[1])
                for s in np.arange(0, L, 9.0):
                    trees.append([round(a[0] + (b[0] - a[0]) * s / L, 1), round(a[1] + (b[1] - a[1]) * s / L, 1), 2])
    # gatuträd (--street-trees R): längs större gator och gågator inom R m från centrum, båda sidor, där det är fritt
    # (OSM har sällan varje gatuträd; flygfoton av svenska stadskärnor visar träd längs de flesta breda gatorna)
    if street_r > 0.0:
        # hårt upptaget: hus, vatten och körbanor (trottoarer och cykelbanor bredvid gatan är OSM-linjer: där står
        # gatuträden i verkligheten, mellan körbana och gångbana)
        hard = np.zeros((n, n), dtype=np.uint8)
        for it in out_b:
            fill(it["pts"], hard, 1, grow=1.0)
        for it in out_a:
            if it["c"] in ("water", "parking", "pitch", "platform"):
                fill(it["pts"], hard, 1)
        for it in out_r:
            if it["c"] in CAR_ROADS or it["c"] == "rail":
                stroke(it["pts"], it["w"] + 1.0, hard, 1)
        for t in trees:
            xi, zi = int(t[0] / cell), int(t[1] / cell)
            if 0 <= xi < n and 0 <= zi < n:
                hard[max(0, zi - 2):zi + 3, max(0, xi - 2):xi + 3] = 1
        for it in out_r:
            c = it["c"]
            if it.get("tu") or it.get("br") or not (c in ("primary", "secondary", "tertiary", "pedestrian") or (c == "residential" and it["w"] >= 7.0)):
                continue
            pts = it["pts"]
            if min(math.hypot(q[0] - center[0], q[1] - center[1]) for q in pts) > street_r:
                continue
            if h01(it["id"] * 7 + 3) < 0.25:
                continue  # en del gator utan träd
            off0 = it["w"] * 0.5 + (0.5 if c == "pedestrian" else 2.6)
            sp = 9.0 + h01(it["id"]) * 4.0
            for i in range(len(pts) - 1):
                a1, b1 = pts[i], pts[i + 1]
                L = math.hypot(b1[0] - a1[0], b1[1] - a1[1])
                if L < 0.5:
                    continue
                d = ((b1[0] - a1[0]) / L, (b1[1] - a1[1]) / L)
                nrm = (-d[1], d[0])
                for sgn in ((1.0,) if c == "pedestrian" else (1.0, -1.0)):
                    s0 = sp * 0.5
                    while s0 < L:
                        x = a1[0] + d[0] * s0 + nrm[0] * off0 * sgn
                        z = a1[1] + d[1] * s0 + nrm[1] * off0 * sgn
                        if math.hypot(x - center[0], z - center[1]) <= street_r:
                            xi, zi = int(x / cell), int(z / cell)
                            if 0 <= xi < n and 0 <= zi < n and not hard[zi, xi]:
                                trees.append([round(x, 1), round(z, 1), 2])
                                occ[max(0, zi - 2):zi + 3, max(0, xi - 2):xi + 3] = 1
                                hard[max(0, zi - 2):zi + 3, max(0, xi - 2):xi + 3] = 1
                        s0 += sp
    # strandträd: längs åar och kanaler står lövträd på båda sidor (OSM har sällan varje träd), där det är fritt
    for it in out_w:
        if it["c"] not in ("river", "canal", "stream"):
            continue
        pts = it["pts"]
        off0 = it["w"] * 0.5 + 3.5
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            if L < 0.5:
                continue
            d = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
            nrm = (-d[1], d[0])
            for sgn in (1.0, -1.0):
                s0 = rng.random() * 9.0
                while s0 < L:
                    if rng.random() < 0.85:
                        off = off0 + rng.random() * 3.0
                        x = a[0] + d[0] * s0 + nrm[0] * off * sgn
                        z = a[1] + d[1] * s0 + nrm[1] * off * sgn
                        xi, zi = int(x / cell), int(z / cell)
                        if 0 <= xi < n and 0 <= zi < n and not occ[zi, xi]:
                            trees.append([round(x, 1), round(z, 1), 1 if rng.random() < 0.15 else 2])
                            occ[max(0, zi - 2):zi + 3, max(0, xi - 2):xi + 3] = 1
                    s0 += 8.0 + rng.random() * 4.0
    # och längs strandkanten på mindre vattenytor (åns breda delar, dammar), 3-6 m upp på land
    for it in out_a:
        if it["c"] != "water" or abs(area_signed(it["pts"])) > 400000.0:
            continue
        pts = it["pts"]
        sg_in = 1.0 if area_signed(pts) > 0 else -1.0
        for i in range(len(pts)):
            a, b = pts[i - 1], pts[i]
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            if L < 0.5:
                continue
            d = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
            out_n = (d[1] * sg_in, -d[0] * sg_in)  # bort från vattnet
            s0 = rng.random() * 9.0
            while s0 < L:
                if rng.random() < 0.8:
                    off = 3.0 + rng.random() * 3.0
                    x = a[0] + d[0] * s0 + out_n[0] * off
                    z = a[1] + d[1] * s0 + out_n[1] * off
                    xi, zi = int(x / cell), int(z / cell)
                    if 0 <= xi < n and 0 <= zi < n and not occ[zi, xi]:
                        trees.append([round(x, 1), round(z, 1), 1 if rng.random() < 0.15 else 2])
                        occ[max(0, zi - 2):zi + 3, max(0, xi - 2):xi + 3] = 1
                s0 += 8.0 + rng.random() * 4.0
    # gatlyktor: längs bilvägar (ej motorväg), var 32:e meter, växelvis sidor; motorväg: mitträcket var 50:e
    lamps = []
    for it in out_r:
        c = it["c"]
        if c not in CAR_ROADS or c == "service" or it.get("tu"):
            continue
        pts = it["pts"]
        step = 50.0 if c.startswith("motorway") else 32.0
        acc = h01(it["id"]) * step
        side = 1
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            if L < 0.1:
                continue
            d = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
            nrm = (-d[1], d[0])
            s = acc
            while s < L:
                off = it["w"] * 0.5 + 1.2
                if c.startswith("motorway"):
                    off = it["w"] * 0.5 + 1.0
                x = a[0] + d[0] * s + nrm[0] * off * side
                z = a[1] + d[1] * s + nrm[1] * off * side
                lamps.append([round(x, 1), round(z, 1), round(math.atan2(-nrm[0] * side, -nrm[1] * side), 2), 1 if c.startswith("motorway") or c in ("trunk", "primary") else 0])
                if c not in ("residential", "living_street", "unclassified"):
                    side = -side
                s += step
            acc = s - L
    return {"trees": trees, "lamps": lamps}


if __name__ == "__main__":
    main()
