"""Bygger PANG2!:s banor: en byggnad med rum, möbler i meter, köksrader längs väggarna och vyerna genom duken.

Återanvändbart: en bana är ett litet Python-recept som ger en världsfil (worlds/<id>.json) och demots vyer och rum.

    from banlib import Bana
    b = Bana("etta", "Studentettan", seed="0x5e11")
    r = b.room("rum", (0, 0, 5.0, 4.2), "living", windows=("n",), count=2, wall=WHITE, floor=BIRCH)
    r.put("home_bed", 1.0, 3.2, 90, 1)
    r.kitchen("e", 0.3, [(5, 0.6), (1, 0.8), (2, 0.6)], color="white", counter="birch")
    b.view("Rummet", "rum", (2.5, 4.05), (2.5, 0.0))
    b.save()

Färgregeln (skjutbanans uppmätta kameramodell, skjutbana/docs/COLOR_GUIDE.md): kameran ser nästan bara grönt,
nivå = 16 R^2.2 + 115 G^2.2 + 35 B^2.2 + 37. Väggar, golv, tak och stora tygytor ska ligga på minst SURFACE_MIN;
alla färger som anges i data minst ITEM_MIN (inget svart, mörkrött, rent rött, blått, lila, mörkt trä).
Inga människor: tavlor bara med motiv ur PEOPLE_FREE, inga figurer (PANG2! är prylar och pengar).
save() vägrar skriva en bana som bryter mot regeln.
"""
from __future__ import annotations

import copy
import json
import os

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
WORLDS = os.path.join(ROOT, "demos", "pang", "worlds")

SURFACE_MIN = 112.0   # väggar, golv, tak, soffor, sängar, mattor, köksluckor (där skott landar)
ITEM_MIN = 85.0       # övriga färger i data (kuddar, vaser, skärmar)
# tavlornas motiv utan människor (picture.subject): landskap, huset 1912, abstrakt och botanisk affisch
PEOPLE_FREE = {0, 3, 10, 11}

# ljusa ytor som kameran ser
WHITE = [0.94, 0.94, 0.92]
OFFWHITE = [0.92, 0.9, 0.85]
SAGE_WALL = [0.82, 0.88, 0.8]
BUTTER_WALL = [0.95, 0.92, 0.78]
MINT_WALL = [0.82, 0.9, 0.86]
SKY_WALL = [0.82, 0.89, 0.92]
BIRCH = [0.86, 0.78, 0.63]
ASH = [0.88, 0.82, 0.7]
PINE = [0.9, 0.8, 0.6]
LIGHT_GREY = [0.82, 0.82, 0.8]

KITCHEN_DOOR = {"white": [0.93, 0.93, 0.91], "greygreen": [0.6, 0.65, 0.6], "oak": [0.68, 0.52, 0.35],
                "grey": [0.36, 0.37, 0.38], "black": [0.1, 0.1, 0.11], "sage": [0.76, 0.83, 0.75],
                "birch": [0.86, 0.78, 0.62], "butter": [0.95, 0.9, 0.68]}
KITCHEN_COUNTER = {"white_stone": [0.9, 0.89, 0.86], "grey_stone": [0.55, 0.55, 0.54], "black_stone": [0.12, 0.12, 0.13],
                   "oak": [0.64, 0.47, 0.3], "birch": [0.86, 0.77, 0.6], "light_grey": [0.8, 0.8, 0.78]}
# stora mjuka/målade föremål vars färg täcker mycket av bilden
SURFACE_KINDS = {"home_sofa", "home_bed", "rug", "curtains", "kitchen_unit", "home_wardrobe"}


def camera_level(c) -> float:
    r, g, b = (max(0.0, min(1.0, float(x))) for x in c[:3])
    return 16 * r ** 2.2 + 115 * g ** 2.2 + 35 * b ** 2.2 + 37


WALL_ROT = {"n": 0, "s": 180, "w": 90, "e": -90}


def color_problems(schemes: dict, by_room: dict) -> list:
    """Färger i en bana som skjutbanans kamera har svårt att se (tom lista = ok)."""
    out = []
    for sid, sc in schemes.items():
        if sid == "exterior":
            continue
        for key in ("lower", "floor_color", "ceiling"):
            if key in sc and camera_level(sc[key]) < SURFACE_MIN:
                out.append(f"{sid}.{key} {sc[key]} nivå {camera_level(sc[key]):.0f} < {SURFACE_MIN:.0f}")
    for rid, items in by_room.items():
        for e in items:
            k = e["kind"]
            d = e.get("data", {})
            if k in ("table", "chair"):
                out.append(f"{rid}: {k} är mörka lådmöbler, använd home_table/home_chair")
            if k == "picture" and int(d.get("subject", -1)) not in PEOPLE_FREE:
                out.append(f"{rid}: tavla med motiv {d.get('subject', -1)} (PANG2!: inga människor, använd {sorted(PEOPLE_FREE)})")
            if k in ("hunter", "soldier", "shadow_figure"):
                out.append(f"{rid}: {k} (PANG2!: inga människor eller figurer)")
            if k == "rug" and e.get("variant", 0) in (0, 3, 4):
                out.append(f"{rid}: rug variant {e.get('variant', 0)} har mörka mönster (använd 1 eller 2 med ljus färg)")
            if k == "kitchen_unit":
                for key, table, dflt in (("color", KITCHEN_DOOR, "white"), ("counter", KITCHEN_COUNTER, "white_stone")):
                    c = table.get(d.get(key, dflt), [0.9, 0.9, 0.9])
                    if camera_level(c) < SURFACE_MIN:
                        out.append(f"{rid}: kitchen_unit {key}={d.get(key)} nivå {camera_level(c):.0f}")
            for key in ("color", "duvet_color", "accent"):
                c = d.get(key)
                if isinstance(c, list) and len(c) >= 3:
                    lim = SURFACE_MIN if (k in SURFACE_KINDS and key != "accent") else ITEM_MIN
                    if k == "potted_plant":
                        lim = 0.0   # blommor är små
                    if camera_level(c) < lim:
                        out.append(f"{rid}: {k} {key}={c} nivå {camera_level(c):.0f} < {lim:.0f}")
    return out


def check_world(path: str) -> list:
    """color_problems för en färdig världsfil."""
    w = json.load(open(path))
    schemes, by_room = {}, {}
    for layer in w.get("layers", []):
        if layer["use"] == "building.plan":
            schemes = layer["params"].get("shell_data", {}).get("schemes", {})
        if layer["use"] == "interior.furnish":
            by_room = layer["params"].get("by_room", {})
    return color_problems(schemes, by_room)


class Room:
    def __init__(self, bana: "Bana", rid: str, rect, rtype: str, scheme: str):
        self.b = bana
        self.id = rid
        self.rect = rect
        self.type = rtype
        self.scheme = scheme
        self.items: list = []

    @property
    def w(self) -> float:
        return self.rect[2] - self.rect[0]

    @property
    def d(self) -> float:
        return self.rect[3] - self.rect[1]

    def uv(self, x: float, z: float):
        return [round(x / self.w, 4), round(z / self.d, 4)]

    def put(self, kind: str, x: float = 0.0, z: float = 0.0, rot: float = 0, variant=None, place=None, **data):
        """x, z i meter från rummets nordvästra hörn (x österut, z söderut). rot: 0 = framsidan mot söder."""
        e = {"kind": kind}
        if place not in ("each_window", "window_sill"):
            e["at"] = self.uv(x, z)
            e["rot_deg"] = rot
        if variant is not None:
            e["variant"] = variant
        if place:
            e["place"] = place
        if data:
            e["data"] = data
        self.items.append(e)
        return e

    def on_wall(self, wall: str, along: float, kind: str, variant=None, **data):
        """Något med baksidan mot en vägg (along = meter längs väggen från väster/norr)."""
        x, z = self._wall_xy(wall, along)
        return self.put(kind, x, z, WALL_ROT[wall], variant, **data)

    def _wall_xy(self, wall: str, along: float):
        if wall == "n":
            return along, 0.0
        if wall == "s":
            return along, self.d
        if wall == "w":
            return 0.0, along
        return self.w, along

    def kitchen(self, wall: str, start: float, sections, color: str = "white", counter: str = "white_stone",
                uppers: bool = True, tiles: bool = True, hood_at: int = -1, gaps=(), fridge: str = "steel"):
        """En köksrad längs väggen: sections = [(variant, bredd_m), ...] från start (meter längs väggen).
        Väggskåp (3, var tredje vitrin 4) över bänkskåpen, kakel mellan, fläkt över spisen (variant 2).
        fridge: "steel" (fristående i rostfritt) eller "integrated" (högskåp med luckor i köksfärgen)."""
        pos = start
        n = len(sections)
        for i, (v, wd) in enumerate(sections):
            mid = pos + wd * 0.5
            data = {"color": color, "counter": counter, "width_m": wd}
            if v == 5:
                data["fridge"] = fridge
            if i == 0:
                data["end_panel"] = "left" if wall in ("n", "e") else "right"
            if i == n - 1:
                data["end_panel"] = "right" if wall in ("n", "e") else "left"
            self.on_wall(wall, mid, "kitchen_unit", v, **data)
            if v != 5:
                if tiles:
                    self.on_wall(wall, mid, "kitchen_hood", 2, width_m=wd)
                if v == 2 or i == hood_at:
                    self.on_wall(wall, mid, "kitchen_hood", 0, top_m=2.6)
                elif uppers and i not in gaps:
                    self.on_wall(wall, mid, "kitchen_unit", 4 if i % 3 == 1 else 3, color=color, counter=counter, width_m=wd)
            pos += wd
        return pos

    def counter_item(self, wall: str, along: float, kind: str, variant, depth: float = 0.3, rot_extra: float = 0, **data):
        """Något på bänkskivan (0,9 m) en bit ut från väggen."""
        x, z = self._wall_xy(wall, along)
        if wall == "n":
            z += depth
        elif wall == "s":
            z -= depth
        elif wall == "w":
            x += depth
        else:
            x -= depth
        data.setdefault("y_off", 0.9)
        return self.put(kind, x, z, WALL_ROT[wall] + rot_extra, variant, **data)


class Bana:
    def __init__(self, bid: str, name: str, seed: str = "0x1", origin=(10.0, 10.0), environment: str = "park",
                 time_of_day: str = "day", worlds_dir: str = ""):
        base = json.load(open(os.path.join(WORLDS, "prylar_b.json")))
        self.worlds_dir = worlds_dir or WORLDS   # var save() skriver världen (text_to_game: demos/genererat/<namn>/worlds)
        self.w = copy.deepcopy(base)
        self.id = bid
        self.name = name
        self.w["aged"] = {"dust": 0.0, "grime": 0.0}
        self.w["world_id"] = "pang_" + bid
        self.w["title"] = "PANG2! " + name
        self.w["seed"] = seed
        self.w["environment"] = environment
        self.w["time_of_day"] = time_of_day
        self.origin = origin
        self.rooms: dict = {}
        self.doors: list = []
        self.views: list = []
        self.game_rooms: list = []
        self.schemes: dict = {}
        for layer in self.w["layers"]:
            if layer["use"] == "building.plan":
                self.plan = layer["params"]
            if layer["use"] == "interior.furnish":
                self.furnish = layer["params"]
        self.plan["origin"] = list(origin)
        st = self.plan["style"]
        st.update({"bars": False, "sill_streaks": False, "cell_shutters": 0.0, "glass_wear": 0.0, "broken_glass": 0.0})
        # ljusare rum: en skjutbanekamera behöver ljusa ytor (mätt med tools/range_color_check.py)
        st["room_ambient"] = 0.72
        st["interior_ambient"] = 0.6
        st["window_fill"] = 2.0
        self._windows: dict = {}

    def room(self, rid: str, rect, rtype: str = "room", windows=("n",), count: int = 1, wall=WHITE, floor=BIRCH,
             ceiling=(0.97, 0.97, 0.96), floor_kind: str = "wood") -> Room:
        scheme = "s_" + rid
        self.schemes[scheme] = {"mode": "paint", "lower": list(wall), "upper": list(wall), "dado": 0, "floor": floor_kind,
                                "floor_color": list(floor), "ceiling": list(ceiling)}
        r = Room(self, rid, rect, rtype, scheme)
        self.rooms[rid] = r
        self._windows[rid] = (list(windows), count)
        return r

    def door(self, at, w: float = 0.9):
        self.doors.append({"floor": "1", "at": list(at), "type": "none", "w": w, "state": "open"})

    def view(self, name: str, rid: str, screen, toward, wall_name: str = "Väggen (spackel och målning)",
             wall_sek: int = 180, **opts):
        """En vy genom duken: screen och toward i rummets meter. opts: scale, view_m, screen_bottom_m."""
        r = self.rooms[rid]
        ox, oz = self.origin
        sx, sz = ox + r.rect[0] + screen[0], oz + r.rect[1] + screen[1]
        tx, tz = ox + r.rect[0] + toward[0], oz + r.rect[1] + toward[1]
        v = {"name": name, "screen": [round(sx, 3), round(sz, 3)], "toward": [round(tx, 3), round(tz, 3)]}
        v.update(opts)
        self.views.append(v)
        self.game_rooms.append({"name": name, "view": len(self.views) - 1, "wall": wall_name, "wall_sek": wall_sek})
        return v

    # ------------------------------------------------------------ färgregeln
    def color_problems(self) -> list:
        return color_problems(self.schemes, {rid: r.items for rid, r in self.rooms.items()})

    # ------------------------------------------------------------ spara
    def save(self) -> dict:
        probs = self.color_problems()
        if probs:
            raise SystemExit(f"{self.id}: färger kameran inte ser:\n  " + "\n  ".join(probs))
        self.plan["rooms"] = [{"id": rid, "floor": "1", "rect": list(r.rect), "type": r.type, "scheme": r.scheme,
                               "windows": "auto", "window_count": self._windows[rid][1],
                               "window_sides": self._windows[rid][0], "decay": 0.0} for rid, r in self.rooms.items()]
        self.plan["doors"] = self.doors
        sch = self.plan["shell_data"]["schemes"]
        for k in list(sch.keys()):
            if k not in ("exterior", "room"):
                del sch[k]
        sch.update(self.schemes)
        sch["room"] = dict(next(iter(self.schemes.values())))
        x0 = min(r.rect[0] for r in self.rooms.values())
        z0 = min(r.rect[1] for r in self.rooms.values())
        x1 = max(r.rect[2] for r in self.rooms.values())
        z1 = max(r.rect[3] for r in self.rooms.values())
        self.plan["roof"] = {"blocks": [{"rect": [x0 - 0.3, z0 - 0.3, x1 + 0.3, z1 + 0.3], "pitch": 20, "ridge": "x"}]}
        n = 0
        for r in self.rooms.values():
            for e in r.items:
                if e["kind"] == "picture" and "tilt_deg" not in e.setdefault("data", {}):
                    n += 1
                    e["data"]["tilt_deg"] = [0.6, -0.8, 0.4, -0.5, 0.9, -0.3][n % 6]
        self.furnish["by_room"] = {rid: r.items for rid, r in self.rooms.items()}
        path = os.path.join(self.worlds_dir, self.id + ".json")
        json.dump(self.w, open(path, "w"), indent=1, ensure_ascii=False)
        return {"name": self.name, "world": self.id + ".json", "rooms": self.game_rooms, "views": self.views}


def write_demo(banor: list) -> None:
    """Skriver banorna in i demos/pang/demo.json: game_data.banor och views_by_world."""
    p = os.path.join(ROOT, "demos", "pang", "demo.json")
    d = json.load(open(p))
    d.setdefault("views_by_world", {})
    gd = d["game_data"]
    gd["banor"] = []
    for b in banor:
        gd["banor"].append({"name": b["name"], "world": b["world"], "rooms": b["rooms"]})
        if b.get("views") is not None:
            d["views_by_world"][b["world"]] = b["views"]
    json.dump(d, open(p, "w"), indent=1, ensure_ascii=False)
