#!/usr/bin/env python3
"""NATTRONDEN bana 1, Norrbacka skola: skriver worlds/skolan.json och demo.json (deterministiskt).

    python3 demos/nattronden/tools/mk_skolan.py          skriver filerna
    python3 demos/nattronden/tools/mk_skolan.py --check  kontrollerar att rutten går genom dörrar och rum

Planens koordinater (meter) läggs på ORIGIN i världen. Rutten är dukens punkt (kameran står view_m bakom den).
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DEMO = os.path.dirname(HERE)
ORIGIN = (20.0, 20.0)
FLOOR_H = 3.2

ROOMS = [
    # id, rect, type, scheme, namn
    ("entre", [0, 14, 5, 20], "hall", "korridor", "Entré"),
    ("kapprum", [5, 12, 13, 22], "room", "korridor", "Kapprum"),
    ("expedition", [13, 12, 19, 21], "office", "expedition", "Expedition"),
    ("skapkorr", [19, 11, 35, 14], "corridor", "korridor", "Skåpkorridor"),
    ("forrad1", [19, 14, 29, 17], "storage", "forrad", "Förråd"),
    ("lararrum", [19, 17, 29, 26], "room", "lararrum", "Lärarrum"),
    ("klassrum", [29, 14, 39, 24], "room", "klassrum", "Klassrum"),
    ("forrad2", [29, 24, 39, 26], "storage", "forrad", "Förråd"),
    ("korridor", [39, 14, 43, 34], "corridor", "korridor", "Korridor"),
    ("aula", [24, 26, 39, 40], "hall", "aula", "Aula"),
]
DOORS = [
    # at, w, type, state
    ((5, 17), 1.6, "double", "open"),
    ((13, 17), 1.0, "plain", "open"),
    ((19, 13), 0.9, "plain", "open"),
    ((19, 19), 0.9, "plain", "open"),
    ((29, 21), 0.9, "plain", "open"),
    ((33, 14), 0.9, "plain", "open"),
    ((39, 19), 1.0, "plain", "open"),
    ((39, 31), 1.6, "double", "open"),
    ((24, 14), 0.9, "plain", "closed"),
    ((39, 25), 0.9, "plain", "closed"),
]

SCHEMES = {
    "exterior": {"lower": [0.62, 0.55, 0.48], "upper": [0.66, 0.6, 0.52], "dado": 0, "mode": "paint", "floor": "concrete",
                 "floor_color": [0.5, 0.5, 0.5], "ceiling": [0.8, 0.8, 0.78]},
    "korridor": {"mode": "paint", "lower": [0.42, 0.55, 0.46], "upper": [0.82, 0.8, 0.72], "dado": 1.2, "floor": "linoleum",
                 "floor_color": [0.45, 0.4, 0.33], "ceiling": [0.78, 0.77, 0.72]},
    "klassrum": {"mode": "paint", "lower": [0.7, 0.66, 0.5], "upper": [0.84, 0.82, 0.74], "dado": 1.0, "floor": "linoleum",
                 "floor_color": [0.5, 0.38, 0.3], "ceiling": [0.82, 0.81, 0.76]},
    "lararrum": {"mode": "paint", "lower": [0.66, 0.58, 0.5], "upper": [0.8, 0.76, 0.66], "dado": 0, "floor": "wood",
                 "floor_color": [0.55, 0.42, 0.3], "ceiling": [0.82, 0.81, 0.76]},
    "expedition": {"mode": "paint", "lower": [0.6, 0.64, 0.66], "upper": [0.8, 0.8, 0.76], "dado": 0, "floor": "linoleum",
                   "floor_color": [0.38, 0.4, 0.42], "ceiling": [0.82, 0.81, 0.76]},
    "aula": {"mode": "paint", "lower": [0.5, 0.36, 0.3], "upper": [0.76, 0.7, 0.6], "dado": 1.4, "floor": "wood",
             "floor_color": [0.5, 0.36, 0.24], "ceiling": [0.7, 0.68, 0.62]},
    "forrad": {"mode": "paint", "lower": [0.55, 0.55, 0.52], "upper": [0.65, 0.65, 0.62], "dado": 0, "floor": "concrete",
               "floor_color": [0.45, 0.45, 0.44], "ceiling": [0.7, 0.7, 0.68]},
    "room": {"mode": "paint", "lower": [0.7, 0.7, 0.66], "upper": [0.8, 0.8, 0.76], "dado": 0, "floor": "linoleum",
             "floor_color": [0.45, 0.42, 0.38], "ceiling": [0.82, 0.81, 0.76]},
}


def rel(room, x, z):
    """Planens punkt som [u, v] i rummet."""
    r = next(rr for rid, rr, *_ in ROOMS if rid == room)
    return [round((x - r[0]) / (r[2] - r[0]), 3), round((z - r[1]) / (r[3] - r[1]), 3)]


def W(x, z):
    """Planens punkt i världen."""
    return [round(ORIGIN[0] + x, 2), round(ORIGIN[1] + z, 2)]


def lamp(room, x, z, v=0):
    return {"kind": "ceiling_lamp", "at": rel(room, x, z), "place": "ceiling", "variant": v}


def furniture():
    by_room = {
        "entre": [lamp("entre", 2.5, 17), {"kind": "potted_plant", "at": rel("entre", 0.5, 14.5), "variant": 0},
                  {"kind": "picture", "at": rel("entre", 2.5, 14.05), "variant": 1, "data": {"hang_y": 1.6}},
                  {"kind": "papers", "at": rel("entre", 3, 18.5), "variant": 0}],
        "kapprum": [lamp("kapprum", 9, 17, 1)]
        + [{"kind": "locker", "at": rel("kapprum", x, 12.3), "variant": i % 2} for i, x in enumerate([6.2, 7.0, 7.8, 8.6, 9.4, 10.2, 11.0])]
        + [{"kind": "locker", "at": rel("kapprum", x, 21.7), "rot_deg": 180, "variant": i % 2} for i, x in enumerate([6.6, 7.4, 8.2, 9.8, 10.6, 11.4])]
        + [{"kind": "papers", "at": rel("kapprum", 8, 16), "variant": 1}, {"kind": "debris", "at": rel("kapprum", 11, 19), "variant": 2},
           {"kind": "chair", "at": rel("kapprum", 12, 20.5), "variant": 1, "rot_deg": 40}],
        "expedition": [lamp("expedition", 16, 16.5),
                       {"kind": "table", "at": rel("expedition", 16.5, 19.6), "variant": 0},
                       {"kind": "chair", "at": rel("expedition", 16.5, 20.4), "variant": 0, "rot_deg": 180},
                       {"kind": "table_ornament", "at": rel("expedition", 16.2, 19.5), "variant": 0, "data": {"y_off": 0.75}},
                       {"kind": "old_cabinet", "at": rel("expedition", 13.4, 13.5), "variant": 0, "rot_deg": 90},
                       {"kind": "bookshelf", "at": rel("expedition", 15.5, 12.3), "variant": 1},
                       {"kind": "wall_phone", "at": rel("expedition", 18.9, 15.5), "rot_deg": -90},
                       {"kind": "potted_plant", "at": rel("expedition", 18.5, 20.5), "variant": 1},
                       {"kind": "papers", "at": rel("expedition", 15, 17.5), "variant": 2},
                       {"kind": "fuse_box", "at": rel("expedition", 13.05, 19.5), "rot_deg": 90}],
        "skapkorr": [lamp("skapkorr", 23, 12.5), lamp("skapkorr", 28, 12.5, 2), lamp("skapkorr", 33, 12.5)]
        + [{"kind": "locker", "at": rel("skapkorr", x, 11.25), "variant": i % 2} for i, x in enumerate(range(21, 34, 1)) if x not in (24, 25)]
        + [{"kind": "radiator", "at": rel("skapkorr", 26, 13.85), "rot_deg": 180},
           {"kind": "papers", "at": rel("skapkorr", 25, 12.6), "variant": 0}, {"kind": "debris", "at": rel("skapkorr", 30, 13), "variant": 1}],
        "lararrum": [lamp("lararrum", 24, 21.5),
                     {"kind": "table", "at": rel("lararrum", 24.5, 23.5), "variant": 1},
                     {"kind": "chair", "at": rel("lararrum", 23.5, 24.3), "variant": 0, "rot_deg": 180},
                     {"kind": "chair", "at": rel("lararrum", 25.5, 24.3), "variant": 0, "rot_deg": 200},
                     {"kind": "chair", "at": rel("lararrum", 24.5, 22.7), "variant": 2},
                     {"kind": "table_ornament", "at": rel("lararrum", 24.2, 23.4), "variant": 1, "data": {"y_off": 0.75}},
                     {"kind": "table_ornament", "at": rel("lararrum", 24.9, 23.6), "variant": 2, "data": {"y_off": 0.75}},
                     {"kind": "kitchen_shelf", "at": rel("lararrum", 27.5, 25.75), "rot_deg": 180, "variant": 0},
                     {"kind": "kitchen_shelf", "at": rel("lararrum", 26.0, 25.75), "rot_deg": 180, "variant": 1},
                     {"kind": "kitchen_sink", "at": rel("lararrum", 21.0, 25.6), "rot_deg": 180},
                     {"kind": "old_sofa", "at": rel("lararrum", 19.5, 22.5), "rot_deg": 90, "variant": 0},
                     {"kind": "mora_clock", "at": rel("lararrum", 28.6, 17.5), "rot_deg": -90},
                     {"kind": "picture", "at": rel("lararrum", 23, 17.05), "variant": 2, "data": {"hang_y": 1.6}},
                     {"kind": "potted_plant", "at": rel("lararrum", 28.5, 24.5), "variant": 0}],
        "klassrum": [lamp("klassrum", 32, 17), lamp("klassrum", 36, 17, 1), lamp("klassrum", 32, 21.5), lamp("klassrum", 36, 21.5, 3)]
        + [{"kind": "table", "at": rel("klassrum", x, z), "variant": 0, "rot_deg": 90} for x in (31.0, 32.8, 34.6) for z in (15.6, 16.9, 22.4, 23.4)]
        + [{"kind": "chair", "at": rel("klassrum", x - 0.6, z), "variant": 0, "rot_deg": 90} for x in (31.0, 32.8, 34.6) for z in (15.6, 22.4)]
        + [{"kind": "table", "at": rel("klassrum", 37.2, 21.2), "variant": 1, "rot_deg": 90},
           {"kind": "chair", "at": rel("klassrum", 38.2, 21.2), "variant": 1, "rot_deg": -90},
           {"kind": "abacus", "at": rel("klassrum", 38.5, 16), "rot_deg": -90},
           {"kind": "bookshelf", "at": rel("klassrum", 38.75, 23), "rot_deg": -90, "variant": 0},
           {"kind": "picture", "at": rel("klassrum", 38.95, 18.0), "rot_deg": -90, "variant": 3, "data": {"hang_y": 1.7}},
           {"kind": "table_ornament", "at": rel("klassrum", 37.0, 21.0), "variant": 3, "data": {"y_off": 0.75}},
           {"kind": "papers", "at": rel("klassrum", 34, 19.5), "variant": 1}, {"kind": "papers", "at": rel("klassrum", 30.5, 19), "variant": 2}],
        "korridor": [lamp("korridor", 41, 17), lamp("korridor", 41, 22, 2), lamp("korridor", 41, 27), lamp("korridor", 41, 32, 1),
                     {"kind": "radiator", "at": rel("korridor", 42.85, 21), "rot_deg": -90},
                     {"kind": "radiator", "at": rel("korridor", 42.85, 28), "rot_deg": -90},
                     {"kind": "picture", "at": rel("korridor", 42.95, 24.5), "rot_deg": -90, "variant": 0, "data": {"hang_y": 1.6}},
                     {"kind": "wall_phone", "at": rel("korridor", 39.05, 28), "rot_deg": 90},
                     {"kind": "chair", "at": rel("korridor", 42.4, 30.5), "variant": 2, "rot_deg": -60},
                     {"kind": "locker", "at": rel("korridor", 42.75, 16), "rot_deg": -90, "variant": 0},
                     {"kind": "locker", "at": rel("korridor", 42.75, 16.8), "rot_deg": -90, "variant": 1},
                     {"kind": "papers", "at": rel("korridor", 40.5, 25), "variant": 0}, {"kind": "debris", "at": rel("korridor", 41.8, 29), "variant": 3}],
        "aula": [lamp("aula", 28, 30), lamp("aula", 34, 30, 1), lamp("aula", 28, 36, 2), lamp("aula", 34, 36)]
        + [{"kind": "chair", "at": rel("aula", x, z), "variant": 0, "rot_deg": -90} for x in (30.0, 31.2, 32.4) for z in (28.0, 28.7, 29.4, 30.1, 34.3, 35.0, 35.7, 36.4, 37.1)]
        + [{"kind": "table", "at": rel("aula", 25.5, 33), "variant": 1, "rot_deg": 90},
           {"kind": "potted_plant", "at": rel("aula", 24.6, 27), "variant": 1}, {"kind": "potted_plant", "at": rel("aula", 24.6, 39.2), "variant": 0},
           {"kind": "curtains", "at": rel("aula", 24.1, 33), "rot_deg": 90},
           {"kind": "picture", "at": rel("aula", 31.5, 39.95), "rot_deg": 180, "variant": 1, "data": {"hang_y": 1.8}},
           {"kind": "papers", "at": rel("aula", 33, 32), "variant": 2}],
        "forrad1": [{"kind": "bookshelf", "at": rel("forrad1", 22, 14.3), "variant": 2}],
        "forrad2": [{"kind": "bookshelf", "at": rel("forrad2", 33, 24.3), "variant": 2}],
    }
    everywhere = [{"kind": "cobweb", "count": [1, 3], "place": "ceiling_corner", "variants": 6},
                  {"kind": "ceiling_peel", "count": [0, 2], "place": "ceiling_scatter", "variants": 6},
                  {"kind": "litter", "chance": 0.4, "place": "floor", "variants": 3}]
    return by_room, everywhere


def world():
    by_room, everywhere = furniture()
    rooms = [{"id": rid, "floor": "1", "rect": r, "type": t, "scheme": sc, "decay": 0.55, "name": nm,
              "windows": "none" if t in ("corridor", "storage") or rid in ("kapprum", "expedition") else "auto",
              "ceiling": "dropped" if rid in ("klassrum", "expedition", "lararrum") else "flat"}
             for rid, r, t, sc, nm in ROOMS]
    doors = [{"floor": "1", "at": list(at), "w": w, "type": ty, "state": st} for at, w, ty, st in DOORS]
    return {
        "schema_version": 3, "world_id": "nattronden_skolan", "title": "NATTRONDEN: Norrbacka skola", "seed": "0x5c01",
        "size_m": 90, "margin_m": 20, "environment": "park", "season": "autumn", "time_of_day": "night",
        "layers": [
            {"use": "terrain.heightfield", "id": "terrain", "params": {"height_m": 0.0, "detail_m": 0.0, "edge_rise_m": 0}},
            {"use": "building.plan", "id": "skolan", "params": {
                "origin": list(ORIGIN), "plinth_m": 0.3, "floors": [{"id": "1", "y": 0, "h": FLOOR_H}],
                "wall_t": 0.2, "ext_t": 0.45, "rooms": rooms, "doors": doors,
                "entrances": [{"at": [0, 17], "side": "-x", "w": 1.6}],
                "door_wear": {"fallen": 0.0, "hanging": 0.0, "gone": 0.0}, "door_wear_scale": 0.6,
                "style": {"interior_ambient": 0.28, "room_ambient": 0.5, "window_fill": 0.55, "broken_glass": 0.35,
                          "facade_decay": 0.5, "interior_ambient_color": [0.62, 0.66, 0.72]},
                "shell_data": {"schemes": SCHEMES},
                "roof": {"blocks": [{"rect": [-0.5, 10.5, 43.5, 40.5], "pitch": 8, "ridge": "x"}]}}},
            {"use": "interior.furnish", "id": "inredning", "params": {
                "building": "skolan", "keep_clear_m": 0, "min_passage_m": 0, "by_type": {}, "everywhere": everywhere,
                "by_room": by_room}},
        ]}


# --- rutten (planens koordinater; W() lägger dem i världen) ---

def P(pts):
    return [W(x, z) for x, z in pts]


def steps():
    return [
        {"go": P([(0.8, 17), (3.6, 17)]), "mps": 0.9},
        {"text": "LENA (radion): Larmet kommer från sektion B. Gå in och titta. Jag är kvar på linjen.", "s": 4.0, "hold": 2.0},
        {"go": P([(3.6, 17), (8.6, 17)])},
        {"scare": "push", "at": W(8.6, 12.4), "to": W(8.6, 14.5), "energy": 80, "impulse": 9, "y": 1.2},
        {"turn": W(8.6, 12.5), "s": 0.6},
        {"wait": 1.2},
        {"turn": W(13, 17), "s": 1.0},
        {"scare": "flicker", "at": W(9, 17), "s": 1.2},
        {"go": P([(8.6, 17), (12.0, 17), (15.4, 16.6)]), "look": W(19, 16.6)},
        {"choose": {"left": {"label": "Skåpkorridoren", "branch": "B"}, "right": {"label": "Lärarrummet", "branch": "A"},
                    "default": "right", "s": 8}},
        {"turn": W(38, 19.6), "s": 1.2},
        {"scare": "push", "at": W(33.6, 17.6), "to": W(35, 18.3), "energy": 50, "impulse": 7, "y": 0.4},
        {"wait": 1.5},
        {"encounter": [{"at": W(37.9, 21.6), "role": "larare", "start": "crouch", "time_s": 12}]},
        {"go": P([(35.5, 19.3), (37.8, 19.05), (40.6, 19.05)]), "look": W(41, 30)},
        {"go": P([(41, 21), (41, 23.6)])},
        {"scare": "lights_out", "at": W(41, 27), "s": 1.0},
        {"wait": 1.0},
        {"text": "LENA: ...hör du mig? Det brusar.", "s": 2.5, "hold": 1.0},
        {"encounter": [{"at": W(41, 32.6), "role": "personal", "start": "crawl", "time_s": 12}]},
        {"go": P([(41, 27), (41, 31)]), "look": W(30, 31)},
        {"go": P([(39.8, 31), (36.5, 31.8)]), "look": W(27, 31)},
        {"text": "HÖGTALARNA: ...Anna Berg. Olof Strand. Karin Lund...", "sub": "(uppropet)", "s": 3.5, "hold": 1.5},
        {"scare": "figure", "at": W(25.4, 29), "to": W(25.4, 38), "s": 3.5, "role": "larare"},
        {"wait": 2.0},
        {"encounter": [{"at": W(27.5, 30.8), "role": "personal", "start": "crawl", "time_s": 11}]},
        {"turn": W(26, 37.5), "s": 1.0},
        {"encounter": [{"at": W(25.8, 38.2), "role": "vaktmastare", "time_s": 11, "tough": True}]},
        {"go": P([(33, 34.5), (27.5, 33)]), "look": W(25, 33)},
        {"text": "Bakom ridån står luckan till kulverten öppen.", "s": 3.0, "hold": 2.5},
        {"end": "Sektion B är tom. Nästan."},
    ]


def branches():
    return {
        "A": [  # Lärarrummet: porslin, falsk skrämsel, ingen zombie
            {"go": P([(17.6, 18.2), (19.8, 19.0), (22.0, 20.3), (24.0, 20.8)]), "look": W(27, 25.2)},
            {"scare": "push", "at": W(26.8, 25.6), "to": W(26.8, 24.0), "energy": 70, "impulse": 8, "y": 1.4},
            {"wait": 2.2},
            {"text": "Bara ett skåp. Andas.", "s": 2.0, "hold": 1.0},
            {"go": P([(26.5, 21.2), (29.4, 21.0), (31.6, 19.6)])},
        ],
        "B": [  # Skåpkorridoren: vaktmästaren
            {"go": P([(17.6, 14.6), (19.4, 13.0), (21.2, 12.5)]), "look": W(34, 12.5)},
            {"encounter": [{"at": W(33.6, 12.5), "role": "vaktmastare", "time_s": 14}]},
            {"go": P([(30.5, 12.5), (33.0, 12.8)]), "look": W(33, 17)},
            {"go": P([(33.0, 13.6), (33.0, 16.4)])},
            {"turn": W(38, 19.6), "s": 1.0},
            {"go": P([(31.6, 19.6)])},
        ],
    }


def demo():
    st = steps()
    return {
        "demo": 1, "title": "NATTRONDEN",
        "summary": "Skräck på räls genom en övergiven skola på natten. Enstaka zombier, en i taget: huvudskott dödar, "
                   "benskott fäller, kroppen tål två. Luta dig vid vägvalen (Kinect) eller för att kika runt hörn.",
        "worlds_dir": "worlds", "start_world": "skolan.json",
        "player": {"eye_m": 1.65, "walk_mps": 1.4, "fly_mps": 4.0, "radius_m": 0.3, "quality": "High", "hud": False,
                   "flashlight": True, "flashlight_flicker": 0.0,
                   "shoot": {"_note": "9x19 mm (8 g, ca 360 m/s): ca 520 J", "energy_j": 520, "impulse_ns": 2.9,
                             "penetration": 8, "sound": "gunshot", "db": -6}},
        "range": {"wall_distance_m": 6.3, "screen_w_cm": 90, "screen_h_cm": 70, "screen_bottom_cm": 105, "eye_cm": 165,
                  "scale": 3.2, "view_m": 2.8, "screen_on_floor": True, "screen_bottom_m": 0.5,
                  "_note": "skjutbanans mått; scale 3,2 och view_m 2,8: ca 55 grader brett, korridorerna ryms"},
        "views": [{"name": "Entré", "screen": st[0]["go"][0], "toward": st[0]["go"][1]}],
        "game": "res://content/games/nattronden/game.gd",
        "game_data": {"title": "NATTRONDEN", "subtitle": "Bana 1: Norrbacka skola", "lives": 3, "kind": "zombie",
                      "move_mps": 1.25, "time_s": 12, "body_hits": 2, "peek_m": 0.7, "peek_deg": 7,
                      "steps": st, "branches": branches()},
    }


def check():
    """Rutten: varje sträcka ligger i ett rum eller går genom en dörr."""
    errs = 0

    def room_of(x, z):
        for rid, r, *_ in ROOMS:
            if r[0] + 0.15 <= x <= r[2] - 0.15 and r[1] + 0.15 <= z <= r[3] - 0.15:
                return rid
        return None

    def through_door(a, b):
        for (dx, dz), w, *_ in DOORS:
            for k in range(41):
                t = k / 40
                x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                if abs(x - dx) < 0.25 and abs(z - dz) < w / 2 - 0.1 or abs(z - dz) < 0.25 and abs(x - dx) < w / 2 - 0.1:
                    return True
        return False

    def walk(seq, name):
        nonlocal errs
        prev = None
        for s in seq:
            for p in s.get("go", []):
                q = (p[0] - ORIGIN[0], p[1] - ORIGIN[1])
                if room_of(*q) is None:
                    print(f"FEL {name}: punkten {q} ligger inte i något rum")
                    errs += 1
                if prev and room_of(*prev) != room_of(*q) and not through_door(prev, q):
                    print(f"FEL {name}: {prev} -> {q} går genom en vägg")
                    errs += 1
                prev = q
        return prev

    walk(steps()[:10], "början")
    for b, seq in branches().items():
        walk([{"go": [W(15.4, 16.6)]}] + seq, "gren " + b)
    walk([{"go": [W(31.6, 19.6)]}] + steps()[10:], "slutet")
    for s in steps() + [x for v in branches().values() for x in v]:
        for z in s.get("encounter", []):
            q = (z["at"][0] - ORIGIN[0], z["at"][1] - ORIGIN[1])
            if room_of(*q) is None:
                print(f"FEL zombie {q} ligger inte i något rum")
                errs += 1
    print(f"{errs} fel")
    return errs


def main():
    if "--check" in sys.argv:
        sys.exit(1 if check() else 0)
    os.makedirs(os.path.join(DEMO, "worlds"), exist_ok=True)
    with open(os.path.join(DEMO, "worlds", "skolan.json"), "w") as f:
        json.dump(world(), f, ensure_ascii=False, indent=1)
        f.write("\n")
    with open(os.path.join(DEMO, "demo.json"), "w") as f:
        json.dump(demo(), f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("skrev worlds/skolan.json och demo.json")
    check()


if __name__ == "__main__":
    main()
