# Bygger kyrkogården (gravrader, mur med grindar) som lager i dag.json, ur OSM-polygonen (landuse=cemetery).
# Kör: python3 demos/borgvattnet/tools/cemetery.py
import json, os, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, '..', 'data', 'borgvattnet.json')
WORLD = os.path.join(HERE, '..', 'worlds', 'dag.json')
osm = json.load(open(DATA))
poly = [a for a in osm['areas'] if a.get('c') == 'cemetery'][0]['pts']

def inside(x, z, P):
    c = False
    for i in range(len(P)):
        (x1, z1), (x2, z2) = P[i], P[(i + 1) % len(P)]
        if (z1 > z) != (z2 > z) and x < (x2 - x1) * (z - z1) / (z2 - z1) + x1:
            c = not c
    return c

def dist_edge(x, z, P):
    best = 1e9
    for i in range(len(P)):
        (x1, z1), (x2, z2) = P[i], P[(i + 1) % len(P)]
        dx, dz = x2 - x1, z2 - z1
        t = max(0, min(1, ((x - x1) * dx + (z - z1) * dz) / (dx * dx + dz * dz)))
        best = min(best, math.hypot(x - x1 - t * dx, z - z1 - t * dz))
    return best

# grindar: där en väg skär polygonens kant
gates = []
for r in osm['roads']:
    pts = r.get('pts', [])
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        for j in range(len(poly)):
            c, d = poly[j], poly[(j + 1) % len(poly)]
            den = (b[0] - a[0]) * (d[1] - c[1]) - (b[1] - a[1]) * (d[0] - c[0])
            if abs(den) < 1e-9:
                continue
            t = ((c[0] - a[0]) * (d[1] - c[1]) - (c[1] - a[1]) * (d[0] - c[0])) / den
            u = ((c[0] - a[0]) * (b[1] - a[1]) - (c[1] - a[1]) * (b[0] - a[0])) / den
            if 0 <= t <= 1 and 0 <= u <= 1:
                gates.append([round(a[0] + t * (b[0] - a[0]), 1), round(a[1] + t * (b[1] - a[1]), 1), 4.0])
# gångar som inte får ha gravar (vägar inne på kyrkogården)
road_pts = []
for r in osm['roads']:
    pts = r.get('pts', [])
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 1.0))
        for k in range(n + 1):
            road_pts.append((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n))
def near_road(x, z, d):
    return any((x - p[0]) ** 2 + (z - p[1]) ** 2 < d * d for p in road_pts if abs(x - p[0]) < d and abs(z - p[1]) < d)

rnd = random.Random(1876)
cx = sum(p[0] for p in poly) / len(poly)
cz = sum(p[1] for p in poly) / len(poly)
plain, lit = [], []
# rader nord-syd (stenarna i väster, framsidan mot öster: rot 90 vrider +z mot +x)
for ri in range(-7, 8):
    x = cx + ri * 3.0
    for gi in range(-16, 17):
        z = cz + gi * 1.6
        if not inside(x, z, poly) or dist_edge(x, z, poly) < 4.0 or near_road(x, z, 2.2):
            continue
        # glesare längre från mitten (en kyrkogård som har vuxit utåt från kyrkan)
        if rnd.random() < 0.25 + 0.5 * min(1.0, math.hypot(x - cx, z - cz) / 45.0):
            continue
        u = rnd.random()
        v = 0 if u < 0.45 else 3 if u < 0.62 else 4 if u < 0.8 else 1 if u < 0.92 else 2
        item = [round(x + rnd.uniform(-0.15, 0.15), 2), round(z + rnd.uniform(-0.1, 0.1), 2), round(90 + rnd.uniform(-3, 3), 1), v]
        (lit if rnd.random() < 0.22 and v != 4 else plain).append(item)
w = json.load(open(WORLD))
w['layers'] = [l for l in w['layers'] if l.get('id') not in ('kyrkogard_mur', 'gravar', 'gravar_lyktor')]
i = next(k for k, l in enumerate(w['layers']) if l.get('id') == 'huset')
new = [
 {"use": "wall.perimeter", "id": "kyrkogard_mur", "params": {"points": poly, "closed": True, "height_m": 1.0, "thickness_m": 0.5,
  "gates": gates, "kind": "perimeter_wall", "decay": 0.12, "plaster": [0.9, 0.89, 0.85], "clear_inside": False}},
 {"use": "structure.place", "id": "gravar", "params": {"kind": "gravestone", "at": plain}},
 {"use": "structure.place", "id": "gravar_lyktor", "params": {"kind": "gravestone", "at": lit, "data": {"lantern": True, "flowers": True}}},
]
w['layers'][i:i] = new
json.dump(w, open(WORLD, 'w'), ensure_ascii=False, indent=1)
print('gravar', len(plain), 'med lykta', len(lit), 'grindar', gates)
