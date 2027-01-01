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
    ("matsal", [13, 26, 24, 35], "hall", "matsal", "Matsal"),
    ("kok", [13, 35, 24, 40], "room", "kok", "Kök"),
]
# skolan är byggd i tegel med bärande betongväggar; förråden, expeditionen och lärarrummet fick regelväggar
# (gips på reglar) senare: där går en pistolkula igenom, och en zombie bakom väggen kan träffas
STUD_ROOMS = {"forrad1": "stud", "forrad2": "stud", "expedition": "stud", "lararrum": "stud"}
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
    ((24, 27.3), 1.0, "plain", "open"),     # aulan -> matsalen, bredvid scenen
    ((20.5, 35), 0.9, "plain", "gone"),     # matsalen -> köket: plankdörren (plank_door) står i karmen
]

SCHEMES = {
    "exterior": {"lower": [0.62, 0.55, 0.48], "upper": [0.66, 0.6, 0.52], "dado": 0, "mode": "paint", "floor": "concrete",
                 "floor_color": [0.5, 0.5, 0.5], "ceiling": [0.8, 0.8, 0.78]},
    "korridor": {"mode": "tile", "lower": [0.3, 0.48, 0.38], "upper": [0.84, 0.82, 0.74], "dado": 1.5, "floor": "linoleum",
                 "floor_color": [0.45, 0.4, 0.33], "ceiling": [0.78, 0.77, 0.72]},
    "klassrum": {"mode": "paint", "lower": [0.7, 0.66, 0.5], "upper": [0.84, 0.82, 0.74], "dado": 1.0, "floor": "linoleum",
                 "floor_color": [0.5, 0.38, 0.3], "ceiling": [0.82, 0.81, 0.76]},
    "lararrum": {"mode": "wallpaper", "pattern": 2, "lower": [0.55, 0.45, 0.32], "paper": [0.82, 0.76, 0.62], "upper": [0.8, 0.76, 0.66], "dado": 0, "floor": "wood",
                 "floor_color": [0.55, 0.42, 0.3], "ceiling": [0.82, 0.81, 0.76]},
    "expedition": {"mode": "paint", "lower": [0.6, 0.64, 0.66], "upper": [0.8, 0.8, 0.76], "dado": 0, "floor": "linoleum",
                   "floor_color": [0.38, 0.4, 0.42], "ceiling": [0.82, 0.81, 0.76]},
    "aula": {"mode": "beadboard", "lower": [0.52, 0.38, 0.24], "upper": [0.8, 0.76, 0.64], "dado": 1.2, "floor": "wood",
             "floor_color": [0.5, 0.36, 0.24], "ceiling": [0.7, 0.68, 0.62]},
    "matsal": {"mode": "beadboard", "lower": [0.6, 0.62, 0.5], "upper": [0.86, 0.84, 0.74], "dado": 1.1, "floor": "linoleum",
               "floor_color": [0.42, 0.44, 0.4], "ceiling": [0.8, 0.79, 0.74]},
    "kok": {"mode": "tile", "lower": [0.86, 0.86, 0.82], "upper": [0.7, 0.7, 0.66], "dado": 2.0, "floor": "concrete",
            "floor_color": [0.46, 0.44, 0.4], "ceiling": [0.78, 0.78, 0.76]},
    "forrad": {"mode": "brick", "lower": [0.55, 0.55, 0.52], "upper": [0.65, 0.65, 0.62], "dado": 0, "floor": "concrete",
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


def cam(room, x, z, rot, pan=0, v=0):
    """Övervakningskamera (security_camera): Lena följer en på kamerorna. I ett takhörn: lokala +x och +z in i rummet
    (rot 0: hörnet vid min x, min z; -90: max x, min z; 180: max x, max z; 90: min x, max z). pan -45: på en vägg,
    tittar längs den."""
    return {"kind": "security_camera", "at": rel(room, x, z), "place": "ceiling", "rot_deg": rot, "variant": v,
            "data": {"pan_deg": pan}}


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
        "skapkorr": [lamp("skapkorr", 23, 12.5), lamp("skapkorr", 28, 12.5, 2), lamp("skapkorr", 33, 12.5),
                     # flyttkartonger som vaktmästaren hukar bakom: kulan går rakt igenom papp
                     {"kind": "cardboard_box", "at": rel("skapkorr", 34.0, 12.0), "variant": 2, "rot_deg": 90},
                     {"kind": "cardboard_box", "at": rel("skapkorr", 34.05, 12.7), "variant": 0, "rot_deg": 95}]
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
                     {"kind": "picture", "at": rel("lararrum", 21.2, 17.05), "variant": 2, "data": {"hang_y": 1.6}},
                     # whiteboarden med veckans schema (tusch), ingen blodig hand här
                     {"kind": "school_board", "at": rel("lararrum", 25.0, 17.02), "variant": 2, "data": {"hang_y": 1.5, "blood": False}},
                     {"kind": "potted_plant", "at": rel("lararrum", 28.5, 24.5), "variant": 0}],
        "klassrum": [lamp("klassrum", 32, 17), lamp("klassrum", 36, 17, 1), lamp("klassrum", 32, 21.5), lamp("klassrum", 36, 21.5, 3)]
        + [{"kind": "table", "at": rel("klassrum", x, z), "variant": 0, "rot_deg": 90} for x in (31.0, 32.8, 34.6) for z in (15.6, 16.9, 22.4, 23.4)]
        + [{"kind": "chair", "at": rel("klassrum", x - 0.6, z), "variant": 0, "rot_deg": 90} for x in (31.0, 32.8, 34.6) for z in (15.6, 22.4)]
        + [{"kind": "table", "at": rel("klassrum", 37.2, 22.0), "variant": 1, "rot_deg": 90},
           {"kind": "chair", "at": rel("klassrum", 38.4, 20.2), "variant": 1, "rot_deg": 40},
           {"kind": "abacus", "at": rel("klassrum", 38.5, 16), "rot_deg": -90},
           {"kind": "bookshelf", "at": rel("klassrum", 38.75, 23.45), "rot_deg": -90, "variant": 0},
           # svarta tavlan (grön krita) bakom katedern, bredvid dörren ut till korridoren
           {"kind": "school_board", "at": rel("klassrum", 38.98, 21.2), "rot_deg": -90, "variant": 0, "data": {"hang_y": 1.45}},
           {"kind": "picture", "at": rel("klassrum", 38.95, 18.0), "rot_deg": -90, "variant": 3, "data": {"hang_y": 1.7}},
           {"kind": "table_ornament", "at": rel("klassrum", 37.0, 21.8), "variant": 3, "data": {"y_off": 0.75}},
           {"kind": "papers", "at": rel("klassrum", 34, 19.5), "variant": 1}, {"kind": "papers", "at": rel("klassrum", 30.5, 19), "variant": 2}],
        "korridor": [lamp("korridor", 41, 17), lamp("korridor", 41, 22, 2), lamp("korridor", 41, 27), lamp("korridor", 41, 32, 1),
                     {"kind": "radiator", "at": rel("korridor", 42.85, 21), "rot_deg": -90},
                     {"kind": "radiator", "at": rel("korridor", 42.85, 28), "rot_deg": -90},
                     {"kind": "picture", "at": rel("korridor", 42.95, 24.5), "rot_deg": -90, "variant": 0, "data": {"hang_y": 1.6}},
                     {"kind": "wall_phone", "at": rel("korridor", 39.05, 28), "rot_deg": 90},
                     {"kind": "chair", "at": rel("korridor", 42.4, 30.5), "variant": 2, "rot_deg": -60},
                     {"kind": "locker", "at": rel("korridor", 42.75, 16), "rot_deg": -90, "variant": 0},
                     {"kind": "locker", "at": rel("korridor", 42.75, 16.8), "rot_deg": -90, "variant": 1},
                     {"kind": "papers", "at": rel("korridor", 40.5, 25), "variant": 0}, {"kind": "debris", "at": rel("korridor", 41.8, 29), "variant": 3},
                     {"kind": "cardboard_box", "at": rel("korridor", 39.6, 30.4), "variant": 2, "rot_deg": 90},
                     {"kind": "cardboard_box", "at": rel("korridor", 39.55, 29.6), "variant": 3, "rot_deg": 80}],
        "aula": [lamp("aula", 28, 30), lamp("aula", 34, 30, 1), lamp("aula", 28, 36, 2), lamp("aula", 34, 36)]
        + [{"kind": "chair", "at": rel("aula", x, z), "variant": 0, "rot_deg": -90} for x in (30.0, 31.2, 32.4) for z in (28.0, 28.7, 29.4, 30.1, 34.3, 35.0, 35.7, 36.4, 37.1)]
        + [{"kind": "table", "at": rel("aula", 25.5, 33), "variant": 1, "rot_deg": 90},
           {"kind": "potted_plant", "at": rel("aula", 24.6, 27), "variant": 1}, {"kind": "potted_plant", "at": rel("aula", 24.6, 39.2), "variant": 0},
           {"kind": "picture", "at": rel("aula", 31.5, 39.95), "rot_deg": 180, "variant": 1, "data": {"hang_y": 1.8}},
           {"kind": "papers", "at": rel("aula", 33, 32), "variant": 2}],
        "forrad1": [{"kind": "bookshelf", "at": rel("forrad1", 22, 14.3), "variant": 2}],
        # matsalen: långbord med stolar (några vältade); lampan över bordsraden där en zombie kryper fram
        "matsal": [lamp("matsal", 16.5, 30.5, 1), lamp("matsal", 21, 30.5), lamp("matsal", 16.5, 33.2, 2)]
        + [{"kind": "table", "at": rel("matsal", x, z), "variant": 0, "rot_deg": 0} for x in (15.0, 16.3, 17.6) for z in (28.6, 32.0)]
        + [{"kind": "chair", "at": rel("matsal", x, z + dz), "variant": 0, "rot_deg": 180 if dz < 0 else 0}
           for x in (15.0, 16.3, 17.6) for z in (28.6, 32.0) for dz in (-0.55, 0.55) if (x, z, dz) not in ((16.3, 32.0, -0.55), (15.0, 28.6, 0.55))]
        # dukat: brickor med tallrikar och matrester där eleverna satt (lunchen avbröts), några platser tomma
        + [{"kind": "canteen_tray", "at": rel("matsal", x + dx, z + 0.17 * sz), "variant": (i * 7 + 3) % 4,
            "rot_deg": 180 if sz < 0 else 0, "data": {"y_off": 0.75}}
           for i, (x, z, dx, sz) in enumerate([(x, z, dx, sz) for x in (15.0, 16.3, 17.6) for z in (28.6, 32.0)
                                               for dx in (-0.3, 0.3) for sz in (-1, 1)])
           if (i * 5) % 7 not in (0, 3)]
        + [{"kind": "chair", "at": rel("matsal", 16.8, 31.0), "variant": 0, "rot_deg": 70},
           {"kind": "chair", "at": rel("matsal", 21.6, 33.6), "variant": 1, "rot_deg": 130},
           {"kind": "papers", "at": rel("matsal", 19, 31), "variant": 0}, {"kind": "debris", "at": rel("matsal", 14, 34.2), "variant": 1},
           {"kind": "radiator", "at": rel("matsal", 13.15, 30), "rot_deg": 90},
           {"kind": "picture", "at": rel("matsal", 18.5, 26.05), "variant": 0, "data": {"hang_y": 1.7}},
           {"kind": "kitchen_shelf", "at": rel("matsal", 23.7, 33.5), "rot_deg": -90, "variant": 1}],
        # köket: bänkar längs väggarna, ett högt skåp som går att välta, luckan i golvet vid väggen
        "kok": [lamp("kok", 18.5, 37.5, 3), {"kind": "plank_door", "at": rel("kok", 20.5, 35.0), "variant": 1, "data": {"w": 0.9}},
                {"kind": "kitchen_unit", "at": rel("kok", 18.0, 39.7), "rot_deg": 180, "variant": 0},
                {"kind": "kitchen_sink", "at": rel("kok", 20.5, 39.7), "rot_deg": 180},
                # spisen med fläkten på östra väggen (fläkten hängde framför ett fönster, över en lådsektion)
                {"kind": "kitchen_unit", "at": rel("kok", 23.7, 37.5), "rot_deg": -90, "variant": 2},
                {"kind": "kitchen_hood", "at": rel("kok", 23.8, 37.5), "rot_deg": -90, "place": "wall"},
                # klädskåpet framför fönstret (en barrikad; mötet nedan hukar vid det och det välter när man skjuter)
                {"kind": "old_cabinet", "at": rel("kok", 13.35, 36.4), "rot_deg": 90, "variant": 1},
                # luckan är stängd tills man fäller upp den (hatch_open)
                {"kind": "floor_hatch", "at": rel("kok", 15.4, 38.7), "variant": 0, "data": {"closed": True}},
                # nödutgången över köksdörren: det gröna skenet drar blicken dit när Lena säger "gå inte ut"
                {"kind": "exit_sign", "at": rel("kok", 13.0, 38.8), "rot_deg": 90, "variant": 2, "place": "wall", "over_door": True},
                {"kind": "cardboard_box", "at": rel("kok", 22.8, 35.6), "variant": 0},
                {"kind": "debris", "at": rel("kok", 17.0, 36.5), "variant": 0}],
        "forrad2": [{"kind": "bookshelf", "at": rel("forrad2", 33, 24.3), "variant": 2}],
    }
    for rid in ("klassrum", "expedition", "lararrum"):
        by_room.setdefault(rid, []).append({"kind": "ceiling_tile", "count": [2, 4], "place": "ceiling_scatter", "variants": 4})
    # kamerorna Lena följer en på (31/12: "Jag följer dig på kamerorna"): i takhörnen, inte i alla rum. Korridorens
    # (längst bort) dör när lamporna där slocknar ("Bilden försvann..."). Kulverten har inga ("Jag har ingen bild där
    # nere"). Spelets bild är bara ca 56 grader bred: hörnen framför i gångriktningen.
    for rid, c in (("entre", cam("entre", 4.8, 14.2, -90)), ("korridor", cam("korridor", 42.8, 33.8, 180)),
                   ("matsal", cam("matsal", 13.2, 26.2, 0)), ("kok", cam("kok", 23.8, 39.8, 180))):
        by_room.setdefault(rid, []).append(c)
    everywhere = [{"kind": "cobweb", "count": [2, 4], "place": "ceiling_corner", "variants": 6, "data": {"scale": 1.7}},
                  {"kind": "ceiling_peel", "count": [0, 2], "place": "ceiling_scatter", "variants": 6},
                  {"kind": "litter", "chance": 0.4, "place": "floor", "variants": 3}]
    return by_room, everywhere


# förfallet per rumstyp (förr 0,55 överallt: alla väggar flagnade som på ett mentalsjukhus)
DECAY = {"korridor": 0.4, "klassrum": 0.32, "lararrum": 0.38, "expedition": 0.3, "aula": 0.45, "matsal": 0.42,
         "kok": 0.5, "forrad": 0.6}


def W3(x, y, z):
    """Planens punkt med höjd över golvet: [x, y, z] i världen."""
    w = W(x, z)
    return [w[0], y, w[1]]


# händelser när något skjuts sönder (game.gd on_break): proppskåpet (elcentralen i expeditionen) -> strömmen går,
# kamerorna dör, bara ficklampan lyser
# lik: människor som dog här och aldrig reser sig, bland zombierna som spelar döda (man vet aldrig vilken som rör sig)
DEAD = [{"at": W(19.6, 26.9), "face": W(18.2, 27.4), "role": "personal", "back": False},
        {"at": W(41.9, 24.6), "face": W(41.6, 26.2), "role": "larare", "back": True}]


def H(x, h, z):
    """En punkt på en vägg: [x, höjd över golvet, z] i världen."""
    w = W(x, z)
    return [w[0], h, w[1]]


# blod som dekor (31/12, zombiefilm): någon släpades in i klassrummet (där läraren äter av eleven), händer som tog
# tag i dörrkarmen, en hand som drogs nedför korridorväggen, ett spår fram till liket i korridoren, händer på väggen
# vid köksdörren
BLOOD = [
    {"trail": [W(x, z) for x, z in [(39.4, 19.25), (38.5, 19.5), (37.7, 20.4), (37.0, 21.4), (36.7, 21.85)]], "w": 0.55},
    {"hand": H(38.6, 1.25, 18.25), "dir": [1, 0], "rot": -12},
    {"hand": H(38.6, 0.95, 18.15), "dir": [1, 0], "rot": 20},
    {"smear": H(42.6, 1.95, 27.0), "dir": [1, 0], "len": 1.1},
    {"trail": [W(x, z) for x, z in [(41.0, 31.6), (41.4, 28.6), (41.7, 26.9), (41.85, 25.2)]], "w": 0.5},
    {"hand": H(19.8, 1.4, 34.6), "dir": [0, 1], "rot": 8},
    {"smear": H(21.3, 1.3, 34.6), "dir": [0, 1], "len": 0.85},
]
ON_BREAK = [{"kind": "fuse_box", "do": {"lights": "off", "set": "power_out", "delay_s": 1.8, "s": 4.0, "voice": "lena_strom_skola", "cams": "off",
                                        "text": "LENA: Vad hände? Allt blev svart på skärmarna... Jag ser dig inte längre. Använd ficklampan."}}]

# små levande händelser (game_data.life): var och en en gång, när det är lugnt och stället syns
LIFE = {"every": [16, 30], "range": 11, "events": [
    {"type": "rat", "at": W(12.4, 15.4), "to": W(13.7, 18.6)},          # kapprummet: över golvet framför en
    {"type": "moth", "at": W3(41, 2.3, 24.5), "range": 6},                        # korridoren vid lampan
    {"type": "stone", "at": W3(13.0, 1.5, 30.5), "from": W3(8.0, 1.3, 30.0)},   # matsalens fönster mot gården
    {"type": "bird", "at": W3(11.2, 2.4, 25.5), "to": W3(11.0, 2.0, 36.0), "sound": "bird_small"},
    {"type": "rat", "at": W(31.5, 39.4), "to": W(26.5, 39.5)},          # aulan längs väggen
]}


def world():
    by_room, everywhere = furniture()
    rooms = [{"id": rid, "floor": "1", "rect": r, "type": t, "scheme": sc, "decay": DECAY.get(sc, 0.5), "name": nm,
              "windows": "none" if t in ("corridor", "storage") or rid in ("kapprum", "expedition") else "auto",
              "ceiling": "dropped" if rid in ("klassrum", "expedition", "lararrum") else "flat",
              # undertakets lösa plattor är egna föremål (ceiling_tile) som rasar när de skjuts
              **({"loose_tiles": True} if rid in ("klassrum", "expedition", "lararrum") else {}),
              # köksfönstren utan galler: flocken på torget kan klättra in genom dem (STORM)
              **({"bars": False} if rid == "kok" else {}),
              **({"wall_mat": STUD_ROOMS[rid]} if rid in STUD_ROOMS else {})}
             for rid, r, t, sc, nm in ROOMS]
    doors = [{"floor": "1", "at": list(at), "w": w, "type": ty, "state": st} for at, w, ty, st in DOORS]
    return {
        "schema_version": 3, "world_id": "nattronden_skolan", "title": "NATTRONDEN: Norrbacka skola", "seed": "0x5c01",
        "size_m": 90, "margin_m": 20, "environment": "park", "season": "autumn", "time_of_day": "night",
        "soundscape": "abandoned_school",
        "layers": [
            {"use": "terrain.heightfield", "id": "terrain", "params": {"height_m": 0.0, "detail_m": 0.0, "edge_rise_m": 0}},
            # torget utanför köket: fullt av dem (syns genom köksfönstren när Lena säger att gatan är stängd), i skenet
            # från en gatlykta; de står och vaggar, vända mot skolan
            {"use": "structure.place", "id": "horden", "params": {"kind": "zombie", "data": {"role": "kund"}, "at": HORDE}},
            {"use": "structure.place", "id": "gatlykta", "params": {"kind": "lamp_post", "data": {"lit": "on"},
                                                                    "at": [W(16.2, 43.2) + [0], W(21.0, 44.6) + [0]]}},
            {"use": "building.plan", "id": "skolan", "params": {
                "origin": list(ORIGIN), "plinth_m": 0.3, "floors": [{"id": "1", "y": 0, "h": FLOOR_H}],
                "wall_t": 0.2, "ext_t": 0.45, "rooms": rooms, "doors": doors,
                "wall_mat": {"exterior": "brick", "interior": "concrete"},
                # köksdörren ut mot skolgården (1/1: där Lena säger "gå inte ut" fanns bara fönster), stängd, bakom luckan
                "entrances": [{"at": [0, 17], "side": "-x", "w": 1.6},
                              {"at": [13, 38.8], "side": "-x", "w": 0.9, "type": "plain", "state": "closed"}],
                "door_wear": {"fallen": 0.0, "hanging": 0.0, "gone": 0.0}, "door_wear_scale": 0.6,
                "style": {"interior_ambient": 0.28, "room_ambient": 0.5, "window_fill": 0.55, "broken_glass": 0.35,
                          "facade_decay": 0.5, "interior_ambient_color": [0.62, 0.66, 0.72]},
                "shell_data": {"schemes": SCHEMES},
                "roof": {"blocks": [{"rect": [-0.5, 10.5, 43.5, 40.5], "pitch": 0.14, "ridge": "x"}]}}},
            {"use": "interior.furnish", "id": "inredning", "params": {
                "building": "skolan", "keep_clear_m": 0, "min_passage_m": 0, "by_type": {}, "everywhere": everywhere,
                "by_room": by_room}},
        ]}


# --- rutten (planens koordinater; W() lägger dem i världen) ---

# horden på torget söder om köket: [x, z, vridning, variant] i världen (180: vända mot skolan)
HORDE = [[round(20.0 + x, 2), round(20.0 + z, 2), r, 0] for x, z, r in [
    (15.0, 42.4, 170), (16.6, 44.0, 190), (17.9, 42.5, 175), (18.6, 45.6, 200), (14.4, 44.8, 165), (20.0, 43.6, 185),
    (15.6, 46.4, 160), (17.2, 47.4, 195), (19.8, 47.0, 180), (13.4, 43.4, 170), (21.4, 45.8, 150)]]


def P(pts):
    return [W(x, z) for x, z in pts]


# --- introt (31/12): helikoptern, genomgången, nedfirningen (game.gd _intro_step) ---

def _wav_s(vid, default=4.0):
    """Hur lång en replik är (introts tider följer rösterna)."""
    import wave
    try:
        with wave.open(os.path.join(HERE, "..", "audio", vid + ".wav")) as w:
            return w.getnframes() / w.getframerate()
    except (OSError, EOFError):
        return default


def grounds():
    """Skolgården runt skolan (bara utseende, ingen fysik): asfalt runt huset och på gården framför entrén, vägen och
    cykelbanan västerut mot parken och Gallerian, parkeringen, träd längs vägen, häckar, lekparken söder om huset,
    skylten vid entrén. Häckar och träd längs världens kant så att markrutan inte syns uppifrån."""
    import random
    rnd = random.Random(31)

    def w(x, z):
        return [round(x + 20.0, 2), round(z + 20.0, 2)]
    road = [w(-14, 17), w(-48, 14), w(-95, 7)]
    bike = [w(-12, 29), w(-48, 26), w(-95, 19)]
    trees, bushes = [], []
    for (a, b) in ((road[0], road[1]), (road[1], road[2])):        # trädrad mellan vägen och cykelbanan
        ax, az, bx, bz = a[0], a[1] + 6.0, b[0], b[1] + 6.0
        n = int(abs(bx - ax) / 9.0)
        for i in range(n):
            u = (i + 0.5) / n
            trees.append([round(ax + (bx - ax) * u + rnd.uniform(-1, 1), 2), round(az + (bz - az) * u + rnd.uniform(-0.6, 0.6), 2),
                          round(rnd.uniform(0.8, 1.25), 2)])
    for i in range(16):                                         # dungen öster om huset och vid lekparken
        trees.append([round(rnd.uniform(70, 106), 2), round(rnd.uniform(-10, 70), 2), round(rnd.uniform(0.8, 1.4), 2)])
    for i in range(9):
        trees.append([round(rnd.uniform(-2, 40), 2), round(rnd.uniform(-14, -4), 2), round(rnd.uniform(0.8, 1.3), 2)])
    # häckar längs asfaltens kant (öppningar för vägen, cykelbanan och lekparken)
    def hedge(x0, z0, x1, z1, gaps=()):
        n = int(max(abs(x1 - x0), abs(z1 - z0)) / 1.6)
        for i in range(n + 1):
            u = i / max(n, 1)
            x, z = x0 + (x1 - x0) * u, z0 + (z1 - z0) * u
            if any(g[0] <= (x if abs(x1 - x0) > abs(z1 - z0) else z) <= g[1] for g in gaps):
                continue
            bushes.append([round(x + rnd.uniform(-0.3, 0.3), 2), round(z + rnd.uniform(-0.3, 0.3), 2), round(rnd.uniform(0.8, 1.3), 2)])
    hedge(5.0, 72.5, 71.5, 72.5)                                 # norr om gården
    hedge(71.5, 21.0, 71.5, 72.5)                                # öster
    hedge(5.0, 21.0, 71.5, 21.0, gaps=((16.0, 38.0),))           # söder (öppning mot lekparken)
    hedge(5.0, 21.0, 5.0, 72.5, gaps=((31.0, 51.0),))            # väster (vägen och cykelbanan in)
    # världens kant (markrutan -20..110): buskar och träd tätt, utom där vägen och cykelbanan går ut
    for i in range(70):
        u = i / 69.0
        x = -20.0 + 130.0 * u
        for z in (-20.0, 110.0):
            bushes.append([round(x + rnd.uniform(-1.5, 1.5), 2), round(z + rnd.uniform(-2.0, 2.0), 2), round(rnd.uniform(1.0, 1.8), 2)])
        zz = -20.0 + 130.0 * u
        for x2 in (-20.0, 110.0):
            if x2 < 0 and 18.0 < zz < 50.0:
                continue
            bushes.append([round(x2 + rnd.uniform(-2.0, 2.0), 2), round(zz + rnd.uniform(-1.5, 1.5), 2), round(rnd.uniform(1.0, 1.8), 2)])
        if i % 3 == 0:
            for z in (-23.0, 113.0):
                trees.append([round(x + rnd.uniform(-2, 2), 2), round(z + rnd.uniform(-2, 2), 2), round(rnd.uniform(0.9, 1.4), 2)])
            if not 14.0 < zz < 54.0:
                trees.append([round(-23.0 + rnd.uniform(-2, 2), 2), round(zz, 2), round(rnd.uniform(0.9, 1.4), 2)])
            trees.append([round(113.0 + rnd.uniform(-2, 2), 2), round(zz, 2), round(rnd.uniform(0.9, 1.4), 2)])
    return {
        "lawn": [-20.0, -20.0, 110.0, 110.0],
        "asphalt": [w(-14, 3) + w(50, 52)],
        "roads": [[road, 7.0, "asphalt"], [bike, 3.0, "bike"], [[w(-24, 15.5), w(-24, 3)], 6.0, "asphalt"]],
        "parking": w(-36, -10) + w(-16, 4), "cars": 5,
        "trees": trees, "bushes": bushes,
        "playground": w(14, -9) + [0.0],
        "sign": w(-1.6, 20.2) + [-115.0, "NORRBACKA SKOLA"],   # i bild när man landat och går mot entrén
        "lamps": [w(-30, 20.5), w(-52, 17.5), w(-74, 14.5)],
    }


def intro():
    """Helikoptern kommer in över staden, cirklar över skolan (dörren mot skolan) medan piloten gör genomgången,
    sjunker och svävar över skolgården; man firar ner sig och snurrar ett varv; den lyfter och försvinner västerut."""
    import math
    cx, cz = 41.5, 45.5                      # skolans mitt (världen)
    land, face = W(-7.5, 17), W(0.8, 17)
    b1, b2, bn, b3 = (_wav_s(v) for v in ("pilot_brief_1", "pilot_brief_2", "pilot_ner", "pilot_3"))
    t_b1 = 2.5
    t_b2 = t_b1 + b1 + 0.7
    ta = 9.0                                 # framme vid cirkeln
    to = max(28.0, t_b2 + b2 + 0.5)          # cirkeln klar
    th = to + 9.0                            # svävar
    t_ner = th - 1.2
    door = t_ner + max(bn - 2.6, 0.5 * bn)  # fram till dörren medan han säger det sista
    r0 = t_ner + bn + 0.4
    r1 = r0 + 7.0
    t_b3 = r1 + 0.7
    end = t_b3 + b3 + 1.2
    R, alt = 64.0, 44.0
    th0, th1 = math.radians(205.0), math.radians(205.0 + 270.0)
    hov = (land[0] - 1.15, 13.0, land[1] - 0.15)
    th_h = math.atan2(hov[2] - cz, hov[0] - cx) + 2 * math.pi * 2
    while th_h - th1 > 2 * math.pi:
        th_h -= 2 * math.pi
    while th_h < th1:
        th_h += 2 * math.pi
    r_h = math.hypot(hov[0] - cx, hov[2] - cz)
    # Gallerian syns bakom skolan (sett från cirkeln) när piloten pekar dit, ca 4 s in i hans andra replik
    t_pt = min(to, t_b2 + 4.0)
    town_deg = (math.degrees(th0 + (th1 - th0) * (t_pt - ta) / (to - ta)) + 180.0) % 360.0

    def orbit(a, r, y):
        return (cx + r * math.cos(a), y, cz + r * math.sin(a))

    def yaw_of(dx, dz):
        return math.degrees(math.atan2(-dx, -dz))

    e = orbit(th0, R, alt)
    d0 = (-math.sin(th0), math.cos(th0))
    keys, look = [], []
    gate = [face[0] + 13.0, 2.5, face[1]]
    t = 0.0
    while t <= end + 0.01:
        if t < ta:                           # inflygningen: rakt mot cirkeln, sjunker
            u = t / ta
            dist = 125.0 * (1.0 - u)
            p = (e[0] - d0[0] * dist, alt + 20.0 * (1.0 - u) ** 2, e[2] - d0[1] * dist)
            yaw, bank = yaw_of(*d0), 12.0 * u * u
        elif t < to:                         # cirkeln: dörren mot skolan, krängd
            u = (t - ta) / (to - ta)
            a = th0 + (th1 - th0) * u
            p = orbit(a, R, alt)
            yaw, bank = yaw_of(-math.sin(a), math.cos(a)), 12.0
        elif t < th:                         # sjunker in mot skolgården och bromsar
            u = (t - to) / (th - to)
            ue = 1.0 - (1.0 - u) ** 2.2
            a = th1 + (th_h - th1) * ue
            p = orbit(a, R + (r_h - R) * ue, alt + (hov[1] - alt) * (u * u * (3 - 2 * u)))
            tyaw = yaw_of(-math.sin(a), math.cos(a))
            yaw, bank = tyaw + (0.0 - tyaw) * ue, 12.0 * (1.0 - ue)
        elif t < r1 + 0.8:                   # svävar
            p, yaw, bank = hov, 0.0, 0.0
        else:                                # lyfter, svänger västerut och försvinner
            u = min(1.0, (t - r1 - 0.8) / 7.0)
            p = (hov[0] - 45.0 * u * u, hov[1] + 22.0 * u, hov[2] - 12.0 * u * u)
            yaw, bank = 75.0 * (u * (2 - u)), -8.0 * math.sin(math.pi * u)
        keys.append([round(t, 2), round(p[0], 2), round(p[1], 2), round(p[2], 2), round(yaw, 1), round(bank, 1)])
        # blicken inifrån: ut genom dörren, över skolan mot horisonten (skolan i bildens nedre del, staden ovanför)
        fx, fz = -math.sin(math.radians(yaw)), -math.cos(math.radians(yaw))
        rx, rz = -fz, fx
        if t < ta:
            lx, lz = 0.85 * rx + 0.5 * fx, 0.85 * rz + 0.5 * fz
        else:
            lx, lz = cx - p[0], cz - p[2]
        ln = math.hypot(lx, lz) or 1.0
        if t < th - 2.0:
            look.append([round(t, 2), round(p[0] + lx / ln * 170.0, 2), 0.0, round(p[2] + lz / ln * 170.0, 2)])
        t += 0.75
    for i in range(1, len(keys)):            # giren utan hopp (359 -> 1)
        while keys[i][4] - keys[i - 1][4] > 180:
            keys[i][4] -= 360
        while keys[i][4] - keys[i - 1][4] < -180:
            keys[i][4] += 360
    look += [[round(th, 2)] + gate, [round(r1, 2)] + gate]
    return {
        "heli": keys, "look": look, "door": round(door, 2), "rope": [round(r0, 2), round(r1, 2)], "s": round(end, 2),
        "hold": [round(r0 - 0.05, 2)], "land": land, "face": face, "sound": "heli", "rope_sound": "rope",
        "lines": [
            [t_b1, "pilot_brief_1", "PILOTEN (radion): Hör du mig? Bra. Lyssna nu, jag säger det bara en gång. Norrbacka "
                   "har varit tyst i två månader. Ingen som har åkt in har kommit ut. Men i förrgår fick vi ett anrop. En "
                   "kvinna, Lena. Hon har klarat sig i vaktrummet i Gallerian. Dieseln till aggregatet tar slut i natt."],
            [round(t_b2, 2), "pilot_brief_2", "PILOTEN (radion): Ditt uppdrag är att ta dig dit och få ut henne. Där "
                   "borta, bakom parken, det är Gallerian. Vi kan inte landa där, det är fullt av dem runt hela huset. "
                   "Vi släpper dig vid gamla skolan."],
            [round(t_ner, 2), "pilot_ner", "PILOTEN (radion): Nej... de reser på sig! Jag kan inte sätta ner den! Repet är "
                   "ute, fira dig ner! In genom skolan, fort, innan de är vid dörren!"],
            [round(t_b3, 2), "pilot_3", "PILOTEN (radion): Jag kan inte stanna här! Lycka till där nere!"],
        ],
        # rörelser i mörkret: bakom skolan (syns från cirkeln) och i skolgårdens kant (syns när man snurrar)
        "walkers": [[W(47.5, 14), W(46.5, 34), "personal"], [W(50, 30), W(46.0, 18), "kund"],
                    [W(53, 22), W(48, 40), "vaktmastare"], [W(-14, 3), W(-9, 9), "kund"], [W(-16, 30), W(-12, 25), "personal"]],
        # skolgården vaknar när helikoptern sjunker ("de reser på sig"): ur mörkret mot landningsplatsen, stannar
        # några meter ifrån (inte mellan landningen och dörren). [från, till, start_s, gångtid_s, roll]
        "cockpit": [5.5, 9.0],                # öppningsbilden: in i cockpit (piloten), sedan mot dörren
        "rope_look_up": 1.2,                  # mitt i firningen: blicken upp mot helikopterns buk och rotorn
        "neon_out": [42.0, 1.8],              # "vi kan inte landa där": neonskylten slocknar, vaktrummets fönster lyser
        "grounds": grounds(),
        "rush": [[W(-27, 4), W(-14.5, 11.5), round(th - 4.0, 2), 15.0, "kund"],
                 [W(-30, 19), W(-15.5, 17.5), round(th - 3.2, 2), 14.0, "personal"],
                 [W(-25, 33), W(-13.5, 23.5), round(th - 2.5, 2), 14.5, "vaktmastare"],
                 [W(-21, -2), W(-11.5, 9.0), round(th - 1.5, 2), 13.0, "larare"],
                 [W(-33, 11), W(-17.5, 14.0), round(th - 0.5, 2), 16.0, "kund"]],
        "skyline": {"center": [cx, cz], "forest": [105, 200], "trees": 420, "r": [215, 430], "n": 95,
                    "city_deg": [35, 165], "church": [120, 255, 52], "seed": 11,
                    # vägen till Gallerian: bakom skolan just när piloten säger "där borta, bakom parken"
                    "moon": [round((town_deg + 38.0) % 360.0, 1), 21.0], "cloud_y": 190,
                    "town": {"deg": round(town_deg, 1), "w_deg": 24, "mall_r": 300, "park": [72, 236], "park_w": 120,
                             "park_trees": 46, "horde": 360}},
    }


def steps():
    return [
        {"intro": intro()},
        # Lena hör av sig när man har landat; man smyger fram och in medan hon pratar (stod man kvar i dörröppningen
        # lyste dörrbladen som två vita pelare på projektorn, och "gå in" kom när man redan var inne)
        {"text": "LENA (radion): Hallå? Hör du mig? Det är Lena, jag ser dig på kamerorna. Gå inte över parken, där är fullt "
                 "av dem. Gå genom skolan, till köket längst in. Gå in.", "s": 4.0, "voice": "lena_hej", "nowait": True},
        {"go": P([(0.8, 17), (6.6, 17)]), "mps": 0.5},
        {"quiet": True},
        # en mamma ropar efter sin dotter långt inne i skolan (31/12, ElevenLabs): rösterna berättar, ingen text
        {"cry": "kv_emma", "at": W(18, 36), "unit_m": 25, "db": 2},
        {"go": P([(6.6, 17), (8.6, 17)])},
        {"scare": "push", "at": W(8.6, 12.4), "to": W(8.6, 14.5), "energy": 80, "impulse": 9, "y": 1.2},
        {"turn": W(8.6, 12.5), "s": 0.6},
        {"wait": 1.2},
        {"turn": W(13, 17), "s": 1.0},
        {"scare": "flicker", "at": W(9, 17), "s": 1.2},
        {"go": P([(8.6, 17), (12.0, 17), (14.0, 17), (15.4, 16.6)]), "look": W(19, 16.6)},
        {"choose": {"left": {"label": "Skåpkorridoren", "branch": "B"}, "right": {"label": "Lärarrummet", "branch": "A"},
                    "default": "right", "s": 9, "voice": "lena_val",
                    "text": "LENA: Vänster är skåpkorridoren, höger lärarrummet. Båda leder mot matsalen."}},
        {"turn": W(37.4, 21.0), "s": 1.2},
        {"scare": "push", "at": W(33.6, 17.6), "to": W(35, 18.3), "energy": 50, "impulse": 7, "y": 0.4},
        {"wait": 1.5},
        # i hörnet: en lärare som äter av en elev (31/12, zombiefilm); reser sig och vrålar när mötet kommer
        {"encounter": [{"at": W(37.95, 22.0), "face": W(36.4, 21.2), "path": P([(38.15, 23.3), (36.2, 23.4), (35.7, 21.0)]),
                        "role": "larare", "start": "feed", "time_s": 8,
                        "victim": {"at": W(36.5, 21.95), "face": W(35.5, 21.95), "role": "personal", "back": True}}]},
        {"go": P([(35.5, 19.3), (37.8, 19.05), (40.6, 19.05)]), "look": W(41, 30)},
        {"cry": "kv_hjalp", "at": W(18, 36), "unit_m": 25, "db": 2},
        {"go": P([(41, 21), (41, 23.6)])},
        {"scare": "lights_out", "at": W(41, 27), "s": 1.0},
        {"wait": 1.0},
        {"text": "LENA: Bilden försvann... Jag är kvar, hör du mig?", "s": 2.5, "hold": 1.0, "voice": "lena_02", "cams": "off",
         "alt": [{"flag": "power_out", "text": "LENA: Jag har fortfarande ingen bild... Är du kvar? Hör du mig?", "voice": "lena_02_morkt"}]},
        {"encounter": [{"at": W(41, 32.6), "role": "personal", "start": "crawl", "time_s": 9}]},
        {"go": P([(41, 27), (41, 31)]), "look": W(30, 31)},
        {"go": P([(39.8, 31), (36.5, 31.8)]), "look": W(27, 31)},
        # mamman igen, närmare: hon skriker och tystnar tvärt. Sedan är det tyst tills entrédörren slår upp
        {"cry": "kv_skrik", "at": W(18, 36), "unit_m": 25, "db": 2},
        {"wait": 3.4},
        # bakom en: entrédörren slår upp och många kommer in (de följde efter)
        {"scare": "horde", "at": W(1.5, 17), "points": [W(0.8, 16), W(2.0, 17.5), W(1.0, 18.5)], "n": 5, "db": -9.0},
        {"text": "LENA: Skynda dig! De har kommit in i skolan efter dig, entrén står öppen.", "s": 3.5, "hold": 1.0,
         "voice": "lena_skynda"},
        {"scare": "figure", "zombie": "vakt_aula", "at": W(24.65, 29.2), "to": W(24.7, 38.3), "s": 5.0},
        {"wait": 2.0},
        {"encounter": [{"at": W(27.5, 30.8), "role": "personal", "start": "crawl", "time_s": 8}]},
        {"turn": W(26, 37.5), "s": 1.0},
        {"encounter": [{"id": "vakt_aula", "start_at": W(24.65, 29.2), "face": W(23.5, 29.2), "at": W(24.7, 38.3),
                        "path": P([(33.6, 38.5), (35.0, 33.4)]), "role": "vaktmastare", "time_s": 9}]},
        # matsalen: dörren bredvid scenen
        {"go": P([(33.5, 32.2), (28.6, 32.2), (26.4, 28.6), (25.6, 27.3)]), "look": W(20, 27.3)},
        # liket vid bordet: ligger still (inget stön), kastar sig fram när man gått förbi och står intill
        {"go": P([(25.6, 27.3), (23.4, 27.3)]), "look": W(20, 28.4)},
        {"wait": 0.4},
        {"encounter": [{"id": "matsal_lik", "at": W(21.6, 28.7), "face": W(25, 27.3), "role": "kund", "start": "lunge",
                        "warn": False, "delay": 0.2, "time_s": 5.0, "lunge_k": 1.2}]},
        {"go": P([(23.4, 27.3), (22.6, 27.3), (20.5, 28.4)]), "look": W(16, 31)},
        {"text": "LENA: Genom matsalen. Köket ligger längst in.", "s": 3.0, "hold": 1.5, "voice": "lena_kok"},
        # (31/12: kryparen mellan borden var svår att se och träffa: blicken ner mot golvet där hon kommer)
        {"turn": W(16.5, 30.3), "pitch": -9, "s": 0.8},
        {"encounter": [{"at": W(14.3, 30.3), "path": P([(15.6, 30.3), (18.4, 30.3), (19.6, 29.6)]), "role": "personal", "start": "crawl",
                        "time_s": 9}]},
        # plankdörren till köket: något rör sig där bakom (syns genom glipan)
        {"turn": W(20.5, 35), "s": 1.2},
        {"scare": "figure", "zombie": "kok_bakhall", "at": W(22.4, 36.6), "to": W(20.5, 35.8), "s": 2.6},
        {"wait": 2.0},
        {"go": P([(20.5, 28.4), (20.5, 31.0)]), "mps": 0.6},
        {"wait": 1.2},
        {"encounter": [{"id": "kok_bakhall", "start_at": W(22.4, 36.6), "face": W(20.5, 34), "at": W(20.5, 35.8),
                        "burst": W(20.5, 35.0), "start": "burst", "tear_s": 3.4, "role": "larare", "time_s": 6.5,
                        "warn": False}]},
        # fram till dörren och sparka bort det som sitter kvar (plankorna flyger in i köket; ingen fot syns)
        {"go": P([(20.5, 31.0), (20.5, 34.4)]), "look": W(20.5, 36)},
        {"kick": W(20.5, 35.0), "n": 4, "gap": 0.75},
        {"go": P([(20.5, 34.4), (20.5, 36.0)]), "look": W(16, 37.5)},
        # köket: den sista kommer bakom det höga skåpet (skjut skåpet så att det välter över den)
        {"encounter": [{"at": W(14.05, 36.7), "face": W(20, 37.5), "path": P([(14.6, 37.4), (16.6, 37.0)]), "role": "kund",
                        "start": "crouch", "time_s": 8}]},
        # (31/12) Lena varnar innan fönstren syns: utan varning sköt alla (också boten) på flocken genom glaset
        {"text": "LENA: Vänta! Skjut inte nu... de står precis utanför fönstren.", "s": 3.0, "hold": 0.3,
         "voice": "lena_vanta"},
        {"go": P([(20.5, 36.0), (17.0, 37.6)]), "look": W(15.4, 38.7)},
        # genom köksfönstret: torget, och de som står där
        {"turn": W(15.6, 41.0), "s": 1.3},
        {"scare": "horde", "at": W(18, 45), "points": [W(15, 44), W(19, 46), W(22, 44), W(17, 48)], "n": 10, "db": -4.0},
        {"text": "LENA: Gå inte ut! Hela skolgården är fullt av dem.", "s": 4.0, "hold": 0.6,
         "voice": "lena_gata"},
        # håll tyst: flocken utanför har inte sett en. Ett skott, och de närmaste kommer in genom fönstren (STORM)
        # fresh_s: en av flocken som dog före Lenas varning (en kula genom fönsterbågen vid läraren) väcker dem inte
        {"hush": {"s": 7.5, "branch": "STORM", "voice": "lena_stilla", "watch": ["torg_", "storm_"], "fresh_s": 15.0,
                  "text": "LENA: Stilla nu... skjut inte. De har inte sett dig. Gå bort till luckan, tyst."}},
        # fram till luckan och fäll upp den (den är stängd från början; 1/1)
        {"go": P([(17.0, 37.6), (16.35, 38.05)]), "look": W(15.4, 38.7)},
        {"turn": W(15.4, 38.7), "pitch": -38, "s": 0.9},
        {"hatch_open": W(15.4, 38.7), "s": 1.5},
        {"text": "LENA: Luckan i golvet går ner i kulverten. Den går under parken, ända hit till Gallerian.", "s": 4.0, "hold": 1.0,
         "voice": "lena_kulvert"},
        {"turn": W(15.5, 38.75), "pitch": -52, "s": 1.0},
        {"scare": "knock", "at": W(15.4, 38.7), "y": -1.5},
        {"wait": 0.9},   # 31/12: 3,6 s stilla vid luckan kändes som att det hängde sig
        {"end": True, "drop": True, "next": True, "text": "LENA: Ner där, nu! Jag är kvar på radion.", "voice": "lena_ner"},
    ]


# flocken på torget (köksfönstret): står och vankar, vaknar aldrig (CROWD läggs aldrig in i rutten). De tre närmast
# fönstren bryter sig in om man skjuter (STORM).
CROWD = [(13.5, 44.0, "personal"), (16.0, 46.5, "kund"), (19.0, 44.5, "vaktmastare"), (21.5, 47.0, "personal"),
         (14.5, 48.5, "kund"), (18.0, 49.5, "larare"), (23.0, 44.0, "kund")]
STORMERS = [(14.6, 41.3, "kund", 0.0), (17.4, 41.1, "personal", 0.9), (20.0, 41.5, "larare", 1.8)]


def branches():
    return {
        "CROWD": [{"encounter": [{"id": "torg_%d" % k, "at": W(x, z), "face": W(16, 38), "role": r, "start": "stand"}
                                  for k, (x, z, r) in enumerate(CROWD)]}],
        "STORM": [
            {"text": "LENA: Nej! De hörde dig... de kommer genom fönstren!", "s": 2.0, "hold": 0.2, "voice": "lena_fonster"},
            {"encounter": [{"id": "storm_%d" % k, "at": W(x, z), "face": W(x, 38), "burst": W(x, 40.0), "window": True,
                            "start": "burst", "warn": False, "delay": d, "role": r, "time_s": 4.5}
                           for k, (x, z, r, d) in enumerate(STORMERS)], "all": True},
        ],
        "A": [  # Lärarrummet: porslin, falsk skrämsel, ingen zombie
            {"go": P([(17.0, 19.0), (18.0, 19.0), (19.9, 19.0), (22.0, 20.3), (24.0, 20.8)]), "look": W(27, 25.2)},
            {"scare": "push", "at": W(26.8, 25.6), "to": W(26.8, 24.0), "energy": 70, "impulse": 8, "y": 1.4},
            {"wait": 2.2},
            {"text": "LENA: Vad var det? Var försiktig, det rör sig där inne.", "s": 2.0, "hold": 1.0, "voice": "lena_skap"},
            # någon har gömt sig i förrådet och viskar genom dörren
            {"cry": "man_dorr", "at": W(27.4, 26.6), "unit_m": 8, "db": 0},
            {"wait": 2.5},
            {"go": P([(26.5, 21.2), (29.4, 21.0), (31.6, 19.6)])},
        ],
        "B": [  # Skåpkorridoren: vaktmästaren
            {"go": P([(17.0, 13.0), (18.0, 13.0), (19.9, 13.0), (21.2, 12.5)]), "look": W(34, 12.5)},
            # vaktmästaren hukar bakom flyttkartongerna och bryter igenom dem när man kommer (bakhåll)
            {"encounter": [{"at": W(34.75, 12.4), "face": W(30, 12.4), "path": P([(34.7, 13.6), (32.0, 13.55)]), "role": "vaktmastare",
                            "start": "burst", "burst": W(34.05, 12.4), "warn": False, "time_s": 9, "delay": 0.6}]},
            {"go": P([(30.5, 12.5), (33.0, 12.8)]), "look": W(33, 17)},
            {"go": P([(33.0, 13.6), (33.0, 14.5), (33.45, 14.95), (33.45, 18.4)])},
            {"turn": W(38, 19.6), "s": 1.0},
            {"go": P([(31.6, 19.6)])},
        ],
    }


def _gallerian_level():
    sys.path.insert(0, HERE)
    import mk_gallerian
    return mk_gallerian.level()


def _gallerian2_levels():
    sys.path.insert(0, HERE)
    import mk_gallerian2
    return [mk_gallerian2.level4(), mk_gallerian2.level5(), mk_gallerian2.level6()]


def _kulvert_level():
    sys.path.insert(0, HERE)
    import mk_kulvert
    return mk_kulvert.level()


# Lenas reaktioner i skolan (game.gd _cue): första zombien syns, anfaller, dör; första gången den greppar en.
CUES = {
    # (31/12, Jimmy: Lena har levt bland dem i två månader, hon vet vad de är: inte "vad är det där?")
    "first_seen": {"voice": "lena_sett", "s": 2.5, "text": "LENA: Stanna... Där framme. En av dem."},
    "first_charge": {"voice": "lena_skjut", "s": 2.5, "urgent": True, "text": "LENA: Skjut! Skjut dem, de dödar dig annars!"},
    "first_kill": {"voice": "lena_vanliga", "s": 3.5,
                   "text": "LENA: Bra. Sikta på huvudet. Fortsätt mot matsalen."},
    "grabbed": {"voice": "lena_loss", "s": 2.0, "urgent": True, "text": "LENA: Slå dig loss! Skjut!"},
}


# Paus mellan banorna (game.gd _brief_start): Lena på radion medan tavlan lappas; Enter eller handen upp fortsätter.
# TILLFÄLLIGA repliker: storyn är inte godkänd än (byts när den är det).
BRIEF = {
    2: {"voice": "lena_brief_2", "s": 14.0,
        "text": "LENA (radion): Du klarade dig ut. Andas. Jag sitter i vaktrummet i Gallerian, på andra sidan parken. "
                "Följ värmerören hela vägen hit. Räck upp handen när du är redo."},
    3: {"voice": "lena_brief_3", "s": 14.0,
        "text": "LENA (radion): Du är under Gallerian nu. Genom lagret, sen ut i ljusgården. Jag sitter på andra "
                "sidan, jag öppnar när jag ser dig. Räck upp handen när du är redo."},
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
                  "scale": SCALE, "view_m": VIEW_M, "screen_on_floor": True, "screen_bottom_m": 1.4,
                  "_note": "skjutbanans mått; scale 0,8 och view_m 0,68: ca 56 grader brett och duken bara 0,72 m bred i världen, så att den går genom dörrarna utan att skära väggarna (kameran står 0,68 m bakom); screen_bottom_m 1,4: horisonten mitt i bilden"},
        "views": [{"name": "Entré", "screen": st[2]["go"][0], "toward": st[2]["go"][1]}],
        "game": "res://content/games/nattronden/game.gd",
        "game_data": {"title": "NATTRONDEN", "subtitle": "Bana 1: Norrbacka skola", "lives": 3, "kind": "zombie",
                      "move_mps": 1.25, "time_s": 8, "body_hits": 1, "peek_m": 0.7, "peek_deg": 7, "grab_m": GRAB_M, "voice_dir": "res://demos/nattronden/audio/",
                      "lost": {"text": "LENA: Hallå? Svara! Hör du mig?", "voice": "lena_tyst"},
                      # stämning: damm i luften, och ljuset som glappar då och då (aldrig när en zombie syns)
                      "dust": 380, "blackout_every": [30, 60],
                      # zombiernas eget ljus: av (Jimmy 31/12: de såg upplysta ut av en egen lampa). Skanningen lyser
                      # upp duken vid skottet och hittar hålet även i en mörk zombie; ficklampan lyser upp dem nära
                      "zombie_light": 0.0,
                      # biten: VHS-bandet spolas bakåt och allt hoppar tillbaka 4 s (livet är förlorat ändå)
                      "rewind_s": 4.0,
                      # magasinpaus (1/1 kväll, avstängd: magasinen är fyllda och man får använda det man har).
                      # På: t.ex. [18, 18, 15] = paus efter vart och ett tills man bytt (Enter eller handen upp)
                      "magazines": [],
                      "steps": st, "branches": branches(),
                      # banorna i följd: skolan (stegen ovan), kulverten (mk_kulvert.py), Gallerian (mk_gallerian.py); liven följer med
                      "levels": [{"world": "skolan.json", "cues": CUES, "dust": 70, "life": LIFE, "on_break": ON_BREAK, "dead": DEAD, "blood": BLOOD},
                                 # dammet: tätt i kulverten (källaren), lite i skolan och Gallerian
                                 dict(_kulvert_level(), brief=BRIEF[2], dust=600),
                                 dict(_gallerian_level(), brief=BRIEF[3], dust=140)] + _gallerian2_levels()},
    }


SCALE, VIEW_M = 0.8, 0.68   # skjutbanevyn: duken är 0,72 m bred i världen, kameran 0,68 m bakom (ca 56 grader)
HALF_W = 0.9 * SCALE / 2
GRAB_M = 0.9
ZOMBIE_R = 0.22


def walls():
    """Väggarnas linjer [(axel, läge, från, till, tjocklek)] ur rummen (delade väggar en gång) och dörröppningarna."""
    segs = {}
    for _rid, (x0, z0, x1, z1), *_ in ROOMS:
        for key in (("x", x0, z0, z1), ("x", x1, z0, z1), ("z", z0, x0, x1), ("z", z1, x0, x1)):
            segs.setdefault((key[0], key[1]), []).append((key[2], key[3]))
    out = []
    for (ax, at), spans in segs.items():
        for a0, a1 in spans:
            out.append((ax, at, a0, a1))
    return out


def _door_at(ax, at, along):
    for (dx, dz), w, *_rest in DOORS:
        if _rest[1] == "closed":
            continue
        if ax == "x" and abs(dx - at) < 0.05 and abs(along - dz) < w / 2 - 0.06:
            return True
        if ax == "z" and abs(dz - at) < 0.05 and abs(along - dx) < w / 2 - 0.06:
            return True
    return False


def wall_hits(a, b, margin=0.12):
    """Där sträckan a-b (planens koordinater) går in i en vägg (utanför en öppen dörr): [(punkt, vägg)]."""
    hits = []
    for ax, at, lo, hi in walls():
        i = 0 if ax == "x" else 1
        j = 1 - i
        for off in (-margin, margin):
            line = at + off
            da, db = a[i] - line, b[i] - line
            if da * db > 0 or da == db:
                continue
            t = da / (da - db)
            along = a[j] + (b[j] - a[j]) * t
            if lo - margin <= along <= hi + margin and not _door_at(ax, at, along):
                hits.append(((round(a[0] + (b[0] - a[0]) * t, 2), round(a[1] + (b[1] - a[1]) * t, 2)), f"{ax}={at}"))
                break
    return hits


def furniture_boxes():
    """Möblerna som rektanglar i planen (mått ur kindens manifest, uppblåsta med zombiens radie): [(kind, mitt, halv_x, halv_z)]."""
    import math
    by_room, _ = furniture()
    root = os.path.dirname(os.path.dirname(DEMO))
    out = []
    for rid, items in by_room.items():
        r = next(rr for i, rr, *_ in ROOMS if i == rid)
        for it in items:
            # plankdörren: bakhållets zombie bryter igenom den (start "burst") innan rutten går dit
            if it.get("place") in ("ceiling", "wall") or "at" not in it or it["kind"] in ("plank_door", "floor_hatch", "shop_front"):
                continue
            try:
                with open(os.path.join(root, "content", "kinds", it["kind"], "manifest.json")) as f:
                    fp = json.load(f).get("footprint_m")
            except OSError:
                fp = None
            if not fp or max(fp) < 0.3 or it["kind"] in ("picture", "wall_phone", "papers", "debris", "fuse_box", "curtains"):
                continue
            cx = r[0] + it["at"][0] * (r[2] - r[0])
            cz = r[1] + it["at"][1] * (r[3] - r[1])
            a = math.radians(it.get("rot_deg", 0))
            hx = abs(math.cos(a)) * fp[0] / 2 + abs(math.sin(a)) * fp[1] / 2
            hz = abs(math.sin(a)) * fp[0] / 2 + abs(math.cos(a)) * fp[1] / 2
            out.append((it["kind"], (cx, cz), hx + ZOMBIE_R, hz + ZOMBIE_R))
    return out


def furniture_hits(a, b, boxes):
    hits = []
    n = max(2, int(math.dist(a, b) / 0.05)) if (math := __import__("math")) else 2
    for kind, (cx, cz), hx, hz in boxes:
        for k in range(n + 1):
            t = k / n
            x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            if abs(x - cx) < hx and abs(z - cz) < hz:
                hits.append((kind, (round(cx, 2), round(cz, 2))))
                break
    return hits


def simulate(seq, sp, d):
    """Kamerans väg som spelet går den (game.gd: _go, turn), 60 bilder i sekunden. Ger [(steg, sp, riktning)] och
    mötena [(steg, sp, riktning, zombie)]."""
    import math
    dt = 1 / 60
    frames, meets = [], []

    def turn_dir(fr, to, step):
        a = math.atan2(fr[0] * to[1] - fr[1] * to[0], fr[0] * to[0] + fr[1] * to[1])
        a = max(-step, min(step, a))
        c, s_ = math.cos(a), math.sin(a)
        return (fr[0] * c - fr[1] * s_, fr[0] * s_ + fr[1] * c)

    def norm(v):
        L = math.hypot(*v) or 1.0
        return (v[0] / L, v[1] / L)

    for si, st in enumerate(seq):
        if "go" in st:
            pts = [(p[0] - ORIGIN[0], p[1] - ORIGIN[1]) for p in st["go"]]
            i = 1 if math.dist(pts[0], sp) < 0.05 else 0
            mps = st.get("mps", 1.25)
            while i < len(pts):
                step = mps * dt
                to = (pts[i][0] - sp[0], pts[i][1] - sp[1])
                L = math.hypot(*to)
                if L <= step:
                    sp = pts[i]
                    i += 1
                else:
                    sp = (sp[0] + to[0] / L * step, sp[1] + to[1] / L * step)
                if L > 0.01:
                    d = turn_dir(d, norm(to), 2.2 * dt)
                frames.append((si, sp, d))
            if "look" in st:
                lk = (st["look"][0] - ORIGIN[0], st["look"][1] - ORIGIN[1])
                for _ in range(600):
                    want = norm((lk[0] - sp[0], lk[1] - sp[1]))
                    d = turn_dir(d, want, 2.5 * dt)
                    frames.append((si, sp, d))
                    if abs(math.atan2(d[0] * want[1] - d[1] * want[0], d[0] * want[0] + d[1] * want[1])) < 0.03:
                        break
        elif "turn" in st:
            tp = (st["turn"][0] - ORIGIN[0], st["turn"][1] - ORIGIN[1])
            a0 = math.atan2(d[0], d[1])
            a1 = math.atan2(tp[0] - sp[0], tp[1] - sp[1])
            da = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
            n = max(1, int(st.get("s", 1.2) / dt))
            for k in range(1, n + 1):
                f = k / n
                f = f * f * (3 - 2 * f)
                a = a0 + da * f
                d = (math.sin(a), math.cos(a))
                frames.append((si, sp, d))
        elif "encounter" in st:
            for z in st["encounter"]:
                meets.append((si, sp, d, z))
        elif st.get("scare") == "figure":
            meets.append((si, sp, d, {"at": st["at"], "path": [st["to"]], "role": "gestalt", "figure": True}))
    return frames, meets, sp, d


def check():
    """Rutten genom väggarna: duken (fönstret i världen) får inte skära en vägg utanför en dörröppning; zombiernas väg
    fram till skytten får inte gå genom väggar eller möbler."""
    errs = 0
    boxes = furniture_boxes()
    st = steps()
    choose_i = next((i for i, s_ in enumerate(st) if "choose" in s_), -1)
    g0 = next(s_ for s_ in st if "go" in s_)
    start = (g0["go"][0][0] - ORIGIN[0], g0["go"][0][1] - ORIGIN[1])
    d0 = (1.0, 0.0)
    # bara grenarna som vägvalet pekar på är vägar (CROWD läggs aldrig in, STORM bara när man skjuter vid fönstret:
    # de zombierna går genom ett fönster, inte en dörr)
    picks = {st[choose_i]["choose"][k]["branch"] for k in ("left", "right")} if choose_i >= 0 else set()
    ways = [("väg " + b, st[:choose_i] + br + st[choose_i + 1:]) for b, br in branches().items() if b in picks] \
        if choose_i >= 0 else [("vägen", st)]
    for name, seq in ways:
        frames, meets, _sp, _d = simulate(seq, start, d0)
        seen = set()
        cam_boxes = [(k, c, hx - ZOMBIE_R + 0.08, hz - ZOMBIE_R + 0.08) for k, c, hx, hz in boxes]
        for si, sp, d in frames:
            cam = (sp[0] - d[0] * VIEW_M, sp[1] - d[1] * VIEW_M)
            for k, (cx, cz), hx, hz in cam_boxes:
                for pt, what in ((cam, "kameran"), (sp, "duken")):
                    if abs(pt[0] - cx) < hx and abs(pt[1] - cz) < hz and (si, k, what) not in seen:
                        seen.add((si, k, what))
                        print(f"FEL {name}, steg {si}: {what} går genom {k} vid {(round(cx, 2), round(cz, 2))}")
                        errs += 1
            right = (-d[1], d[0])
            a = (sp[0] - right[0] * (HALF_W + 0.05), sp[1] - right[1] * (HALF_W + 0.05))
            b = (sp[0] + right[0] * (HALF_W + 0.05), sp[1] + right[1] * (HALF_W + 0.05))
            for pt, wall in wall_hits(a, b, margin=0.1):
                key = (si, wall)
                if key not in seen:
                    seen.add(key)
                    print(f"FEL {name}, steg {si} ({list(seq[si])[0]}): duken skär väggen {wall} vid {pt}, dukens punkt {tuple(round(v, 2) for v in sp)}")
                    errs += 1
        for si, sp, d, z in meets:
            tgt = [] if z.get("figure") else [(sp[0] + d[0] * GRAB_M, sp[1] + d[1] * GRAB_M)]
            pts = [(z["at"][0] - ORIGIN[0], z["at"][1] - ORIGIN[1])] + [(p[0] - ORIGIN[0], p[1] - ORIGIN[1]) for p in z.get("path", [])] + tgt
            for p, q in zip(pts, pts[1:]):
                for pt, wall in wall_hits(p, q, margin=ZOMBIE_R):
                    print(f"FEL {name}, steg {si}: zombien ({z['role']}) går genom väggen {wall} vid {pt}")
                    errs += 1
                for kind, c in furniture_hits(p, q, boxes):
                    bp = z.get("burst")
                    if bp and abs(c[0] - (bp[0] - ORIGIN[0])) < 1.0 and abs(c[1] - (bp[1] - ORIGIN[1])) < 1.0:
                        continue  # bakhållet: zombien bryter igenom det som står där (lådorna flyger)
                    print(f"FEL {name}, steg {si}: zombien ({z['role']}) går genom {kind} vid {c}")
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
