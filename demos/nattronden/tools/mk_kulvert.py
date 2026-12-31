#!/usr/bin/env python3
"""NATTRONDEN bana 2, servicekulverten under Norrbacka skola: skriver worlds/kulvert.json (deterministiskt).
Banans steg läggs i demo.json av mk_skolan.py (game_data.levels).

    python3 demos/nattronden/tools/mk_kulvert.py          skriver världen
    python3 demos/nattronden/tools/mk_kulvert.py --check  kontrollerar att rutten går genom dörrar och rum

Kulverten är låg (2,05 m till taket) och smal (1,6 m mellan väggarna), full av rör. Man landar under luckan i
skolans kök, går österut längs värmerören till pumprummet och väljer där den smala gången eller vägen runt.
Båda går till korsningen före trappan upp till Gallerians lastkaj.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DEMO = os.path.dirname(HERE)
ORIGIN = (20.0, 20.0)
FLOOR_H = 2.05

ROOMS = [
    # id, rect, type, scheme, namn
    ("schakt", [0, 0, 3, 3], "corridor", "kulvert", "Schaktet under köket"),
    ("gang1", [3, 0.6, 19, 2.4], "corridor", "kulvert", "Kulverten"),
    ("pump", [19, 0, 26, 7], "corridor", "pump", "Pumprummet"),
    ("smal", [21.8, 7, 23.6, 19.2], "corridor", "kulvert", "Smala gången"),
    ("tvar", [21.8, 19.2, 36, 21], "corridor", "kulvert", "Tvärgången"),
    ("gang2", [26, 2.6, 38, 4.4], "corridor", "kulvert", "Kulverten mot Gallerian"),
    ("gang3", [36.2, 4.4, 38, 18], "corridor", "kulvert", "Kulverten mot Gallerian"),
    ("kors", [36, 18, 42, 24], "corridor", "pump", "Korsningen"),
    ("trapp", [42, 18, 47, 24], "corridor", "kulvert", "Trappan upp"),
]
# trappan i två lopp med vilplan: man går in från kulverten vid x-min (lopp A längs +z-sidan), vänder vid x-max
KAJ_Y = FLOOR_H + 0.3
STAIR = {"id": "kajtrappan", "from": "k", "to": "kaj", "rect": [43.0, 19.6, 46.9, 22.2], "entry": "-x"}
UPPER = [("trapphus", [42, 18, 47, 24], "Trapphuset"), ("kajgang", [36, 18, 42, 24], "Mot lastkajen")]
DOORS = [
    # at, w, type, state
    ((3, 1.5), 1.2, "plain", "gone"),
    ((19, 1.5), 1.2, "plain", "gone"),
    ((22.7, 7), 1.0, "plain", "gone"),
    ((22.7, 19.2), 1.2, "plain", "gone"),
    ((26, 3.5), 1.2, "plain", "gone"),
    ((37.1, 4.4), 1.2, "plain", "gone"),
    ((37.1, 18), 1.2, "plain", "gone"),
    ((36, 20.1), 1.2, "plain", "gone"),
    ((42, 21), 1.2, "plain", "gone"),
]

SCHEMES = {
    "exterior": {"lower": [0.45, 0.45, 0.43], "upper": [0.5, 0.5, 0.48], "dado": 0, "mode": "paint", "floor": "concrete",
                 "floor_color": [0.4, 0.4, 0.4], "ceiling": [0.5, 0.5, 0.48]},
    "kulvert": {"mode": "paint", "lower": [0.36, 0.36, 0.34], "upper": [0.46, 0.45, 0.42], "dado": 1.0, "floor": "concrete",
                "floor_color": [0.3, 0.3, 0.29], "ceiling": [0.4, 0.4, 0.38]},
    "room": {"mode": "paint", "lower": [0.36, 0.36, 0.34], "upper": [0.46, 0.45, 0.42], "dado": 1.0, "floor": "concrete",
             "floor_color": [0.3, 0.3, 0.29], "ceiling": [0.4, 0.4, 0.38]},
    "pump": {"mode": "paint", "lower": [0.34, 0.38, 0.36], "upper": [0.5, 0.5, 0.46], "dado": 1.2, "floor": "concrete",
             "floor_color": [0.32, 0.31, 0.29], "ceiling": [0.42, 0.42, 0.4]},
}


def rel(room, x, z):
    r = next(rr for rid, rr, *_ in ROOMS if rid == room)
    return [round((x - r[0]) / (r[2] - r[0]), 3), round((z - r[1]) / (r[3] - r[1]), 3)]


def W(x, z):
    return [round(ORIGIN[0] + x, 2), round(ORIGIN[1] + z, 2)]


def P(pts):
    return [W(x, z) for x, z in pts]


def bulb(room, x, z):
    """Naken glödlampa i sladd (arbetsbelysningen), vid sidan av gången så att kameran inte går in i den."""
    return {"kind": "ceiling_lamp", "at": rel(room, x, z), "place": "ceiling", "variant": 2}


# rörknippen tvärs över gången, lågt: man hukar under dem (ducks i banan)
LOW_PIPES = [("gang1", 10.0, 0.62, -90), ("smal", 21.9, 13.0, 0), ("gang3", 36.3, 11.0, 0), ("gang2", 31.5, 2.7, -90)]


def low_pipe(room, x, z, rot):
    pipes = [[0.0, -0.42, 0.13, True], [0.32, -0.38, 0.09, True], [0.55, -0.3, 0.05, False]]
    return {"kind": "pipe_run", "at": rel(room, x, z), "place": "ceiling", "rot_deg": rot,
            "params": {"length_m": 1.8, "pipes": pipes, "hanger_m": 0.8, "condition": 0.9}}


def ducks():
    out = []
    for _room, x, z, rot in LOW_PIPES:
        out.append({"at": W(*((x + 0.9, z) if rot == 0 else (x, z + 0.9))), "r": 1.3, "m": 0.42})
    return out


def furniture():
    by_room = {
        "schakt": [bulb("schakt", 1.0, 0.7), {"kind": "debris", "at": rel("schakt", 2.2, 2.4), "variant": 0},
                   {"kind": "fuse_box", "at": rel("schakt", 0.05, 2.0), "rot_deg": 90}],
        "gang1": [bulb("gang1", 7, 1.0), bulb("gang1", 13, 1.0), bulb("gang1", 18, 1.0),
                  {"kind": "debris", "at": rel("gang1", 10, 2.0), "variant": 1},
                  {"kind": "cardboard_box", "at": rel("gang1", 15.5, 2.05), "variant": 3, "rot_deg": 20}],
        # pumprummet: pannan (pumpen) mitt i, lådor staplade i hörnet (bakhållet), elcentral
        "pump": [bulb("pump", 21, 2.5), bulb("pump", 24.5, 5.5),
                 {"kind": "boiler", "at": rel("pump", 24.6, 0.9), "rot_deg": 0},
                 {"kind": "cardboard_box", "at": rel("pump", 20.0, 6.3), "variant": 0, "rot_deg": 10},
                 {"kind": "cardboard_box", "at": rel("pump", 20.6, 6.4), "variant": 2, "rot_deg": -5},
                 {"kind": "cardboard_box", "at": rel("pump", 19.6, 5.6), "variant": 0, "rot_deg": 80},
                 {"kind": "fuse_box", "at": rel("pump", 25.95, 5.5), "rot_deg": -90},
                 {"kind": "old_cabinet", "at": rel("pump", 25.6, 6.6), "rot_deg": -90, "variant": 5},
                 {"kind": "debris", "at": rel("pump", 22, 4.5), "variant": 2}],
        "smal": [bulb("smal", 23.1, 10), bulb("smal", 23.1, 16), {"kind": "debris", "at": rel("smal", 22.4, 13), "variant": 0}],
        "tvar": [bulb("tvar", 27, 20.6), bulb("tvar", 33, 20.6)],
        "gang2": [bulb("gang2", 30, 4.0), bulb("gang2", 35, 4.0), {"kind": "cardboard_box", "at": rel("gang2", 33, 3.0), "variant": 1}],
        "gang3": [bulb("gang3", 37.6, 8), bulb("gang3", 37.6, 14), {"kind": "debris", "at": rel("gang3", 36.8, 11), "variant": 1}],
        "kors": [bulb("kors", 40.6, 19.0), {"kind": "old_cabinet", "at": rel("kors", 41.6, 19.0), "rot_deg": -90, "variant": 1},
                 {"kind": "cardboard_box", "at": rel("kors", 36.6, 23.3), "variant": 2}],
        "trapp": [bulb("trapp", 42.9, 19.0)],
    }
    for room, x, z, rot in LOW_PIPES:
        by_room[room].append(low_pipe(room, x, z, rot))
    everywhere = [{"kind": "cobweb", "count": [2, 4], "place": "ceiling_corner", "variants": 6, "data": {"scale": 1.5}},
                  {"kind": "litter", "chance": 0.3, "place": "floor", "variants": 3}]
    return by_room, everywhere


def world():
    by_room, everywhere = furniture()
    # de breda rummen (pumprummet, korsningen, trappan) får mindre förfall i taket: där syns taket och
    # takmålningens flagor blir stora fläckar; i gångarna skyms det av rören
    rooms = [{"id": rid, "floor": "k", "rect": r, "type": t, "scheme": sc, "decay": 0.8 if min(r[2] - r[0], r[3] - r[1]) < 2 else 0.35,
              "name": nm, "windows": "none",
              "ceiling": "flat"} for rid, r, t, sc, nm in ROOMS]
    # trapphuset upp mot Gallerians lastkaj: ovanför trapprummet, med en låst ståldörr mot kajen
    rooms += [{"id": rid, "floor": "kaj", "rect": r, "type": "corridor", "scheme": "kulvert", "decay": 0.35, "name": nm,
               "windows": "none", "ceiling": "flat"} for rid, r, nm in UPPER]
    doors = [{"floor": "k", "at": list(at), "w": w, "type": ty, "state": st} for at, w, ty, st in DOORS]
    doors.append({"floor": "kaj", "at": [42, 22.8], "w": 1.0, "type": "plain", "state": "closed"})
    pipes = [[0.0, -0.18, 0.11, True], [0.3, -0.16, 0.08, True], [0.55, -0.12, 0.04, False], [0.75, -0.1, 0.03, False]]
    return {
        "schema_version": 3, "world_id": "nattronden_kulvert", "title": "NATTRONDEN: Kulverten", "seed": "0xc1e7",
        "size_m": 90, "margin_m": 20, "environment": "park", "season": "autumn", "time_of_day": "night",
        "soundscape": "abandoned_school",
        "layers": [
            {"use": "terrain.heightfield", "id": "terrain", "params": {"height_m": 0.0, "detail_m": 0.0, "edge_rise_m": 0}},
            {"use": "building.plan", "id": "kulvert", "params": {
                "origin": list(ORIGIN), "plinth_m": 0.3, "floors": [{"id": "k", "y": 0, "h": FLOOR_H}, {"id": "kaj", "y": KAJ_Y, "h": 2.6}],
                "stairs": [STAIR],
                "wall_t": 0.2, "ext_t": 0.45, "rooms": rooms, "doors": doors,
                "wall_mat": {"exterior": "concrete", "interior": "concrete"},
                "door_wear": {"fallen": 0.0, "hanging": 0.0, "gone": 0.0}, "door_wear_scale": 0.6,
                "style": {"interior_ambient": 0.16, "room_ambient": 0.3, "window_fill": 0.0, "broken_glass": 0.0,
                          "facade_decay": 0.8, "interior_ambient_color": [0.6, 0.58, 0.52]},
                "shell_data": {"schemes": SCHEMES},
                "roof": {"blocks": [{"rect": [-0.5, -0.5, 47.5, 24.5], "pitch": 0.36, "ridge": "x"}]}}},
            {"use": "decor.pipes", "id": "ror", "params": {"building": "kulvert", "room_types": ["corridor", "boiler", "storage"],
                                                          "wall_gap_m": 0.2, "data": {"pipes": pipes, "condition": 0.85}}},
            {"use": "interior.furnish", "id": "inredning", "params": {
                "building": "kulvert", "keep_clear_m": 0, "min_passage_m": 0, "by_type": {}, "everywhere": everywhere,
                "by_room": by_room}},
        ]}


def steps():
    return [
        # landningen under luckan: man reser sig, lamporna bakom slocknar
        {"wait": 1.2},
        {"text": "LENA: Jag har ingen bild där nere. Håll dig vid rören, och se upp med huvudet.", "s": 3.5, "hold": 1.0,
         "voice": "lena_k1"},
        {"scare": "knock", "at": W(18.5, 1.5), "y": 1.8, "times": [0.0, 0.35, 0.7, 1.6, 1.95, 2.3]},
        {"text": "LENA: Hör du slagen i röret? Det är jag som slår. Gå mot ljudet.", "s": 3.5, "hold": 0.5, "voice": "lena_k1b"},
        {"go": P([(1.5, 1.5), (5.5, 1.5)]), "mps": 0.8},
        {"scare": "lights_out", "at": W(1.0, 0.7), "s": 0.8},
        {"go": P([(5.5, 1.5), (8.5, 1.5)]), "mps": 0.9},
        # någon annan är här nere: ropar långt bort i tunnlarna (31/12, ElevenLabs)
        {"cry": "man_eko", "at": W(37, 12), "unit_m": 25, "db": 2},
        # fastighetsskötaren hukar i en rörnisch längst bort i gången
        {"encounter": [{"at": W(20.0, 0.55), "face": W(19, 1.5), "path": P([(19.6, 1.5), (16.0, 1.5)]), "role": "vaktmastare",
                        "start": "crouch", "time_s": 7}]},
        {"go": P([(8.5, 1.5), (14.0, 1.5)]), "mps": 1.0},
        {"text": "LENA: De är där nere också... Fortsätt mot slagen.", "s": 2.5, "hold": 1.0, "voice": "lena_k_ocksa"},
        {"go": P([(14.0, 1.5), (19.8, 1.5), (20.8, 2.6)]), "look": W(24, 3.5)},
        # pumprummet: lådorna i hörnet (bakhåll)
        {"turn": W(20.2, 6.0), "s": 1.2},
        {"wait": 0.8},
        {"encounter": [{"at": W(19.8, 6.6), "face": W(21, 3), "burst": W(20.2, 6.1), "start": "burst", "role": "personal",
                        "time_s": 6, "warn": False}]},
        # någon annan bryter in på kanalen och tystnar mitt i (31/12, ElevenLabs)
        {"text": "OKÄND (radion): ...hör någon mig? Vi är fyra, vi sitter fast i källaren under kyrkan... de är vid dörren—",
         "s": 6.0, "hold": 0.6, "voice": "man_radio"},
        {"text": "LENA: Vem... vem var det där? Hallå? ...Han är borta.", "s": 3.5, "hold": 1.0, "voice": "lena_vem"},
        # snett mellan gångarna: den smala (A) går åt höger, runt (B) rakt fram till vänster (31/12: sidorna var
        # omkastade, man lutade höger och gick åt andra hållet)
        {"turn": W(26.0, 7.8), "s": 1.0},
        {"choose": {"left": {"label": "Runt", "branch": "B"}, "right": {"label": "Smala gången", "branch": "A"},
                    "default": "right", "s": 9, "voice": "lena_kval",
                    "text": "LENA: Höger är den smala gången. Vänster går runt. Båda kommer till trappan."}},
        # mannen som ropade i tunnlarna: bakom en, vid pumprummet
        {"cry": "man_slapp", "at": W(20, 4), "unit_m": 25, "db": 2},
        # korsningen före trappan
        {"turn": W(42.2, 22.6), "s": 1.0},
        # kryparen ligger i korsningens hörn (syns snett framför, tre meter bort) och släpar sig fram
        {"encounter": [{"at": W(41.7, 22.9), "face": W(39, 21), "path": P([(40.6, 21.8)]), "role": "kund", "start": "crawl",
                        "time_s": 13}]},
        {"wait": 3.5},
        {"go": P([(39.0, 21.0), (42.4, 21.0), (42.6, 21.6)]), "look": W(46.5, 21.6)},
        {"text": "LENA: Där framme är trappan upp till lastkajen.", "s": 3.0, "hold": 1.0,
         "voice": "lena_k2"},
        {"scare": "knock", "at": W(44.0, 19.9), "y": KAJ_Y + 1.6, "times": [0.0, 0.4, 0.8]},
        {"wait": 2.0},
        {"end": True, "next": True, "text": "LENA: Det där var inte jag. Jag har inte slagit på en stund... Upp, fort!", "voice": "lena_k_intejag"},
    ]


def branches():
    return {
        "A": [  # den smala gången: trångt, en krypare under rören, slagen framför
            {"go": P([(22.7, 3.5), (22.7, 7.6), (22.7, 11.0)]), "mps": 0.9, "look": W(22.7, 18)},
            {"encounter": [{"at": W(22.4, 17.6), "face": W(22.7, 10), "path": P([(22.7, 15.5)]), "role": "personal", "start": "crawl",
                            "time_s": 7}]},
            {"go": P([(22.7, 11.0), (22.7, 18.0), (22.7, 20.1), (24.5, 20.1)]), "look": W(35, 20.1)},
            {"scare": "knock", "at": W(34, 20.1), "y": 1.8},
            {"wait": 3.0},
            {"go": P([(24.5, 20.1), (33.0, 20.1), (36.6, 20.1), (39.0, 21.0)])},
        ],
        "B": [  # runt: längre, en gestalt längst bort, sedan kommer den
            {"go": P([(23.0, 3.5), (27.0, 3.5), (30.0, 3.5)]), "look": W(37, 3.5)},
            {"scare": "figure", "zombie": "k_runt", "at": W(37.1, 6.0), "to": W(37.1, 10.5), "s": 2.4},
            {"wait": 1.5},
            # fram till korsningen och titta in i gången där gestalten försvann (den ska synas hela vägen fram)
            {"go": P([(30.0, 3.5), (34.5, 3.5), (36.9, 3.5)]), "look": W(37.1, 12.0)},
            {"wait": 0.8},
            # skrämseln: ljuset dör, och när det sprakar igång kommer den springande ur mörkret
            {"scare": "blackout", "s": 1.6},
            {"encounter": [{"id": "k_runt", "start_at": W(37.1, 6.0), "at": W(37.1, 10.5), "face": W(37.1, 3.5),
                            "path": P([(37.1, 5.4)]), "role": "larare", "time_s": 7,
                            # mörk i gången (man anar en gestalt), ljuset tänds först 5,5 m bort med ett skrik
                            "dark": True, "dark_m": 5.5}]},
            {"go": P([(36.9, 3.5), (37.1, 3.5), (37.1, 8.0), (37.1, 17.0), (37.1, 19.4), (39.0, 21.0)])},
        ],
    }


def level():
    """Banan som den läggs i demo.json (game_data.levels)."""
    st = steps()
    return {"world": "kulvert.json", "subtitle": "Bana 2: Kulverten", "eye_m": 1.62, "crouch_m": 0.22, "look_down_deg": 7.0, "time_s": 7,
            "start": W(1.5, 1.5), "steps": st, "branches": branches(), "ducks": ducks(), "life": life(), "on_break": ON_BREAK}


# proppskåpen (schaktet, pumprummet): ljuset där nere går (Lena har ingen bild här, hon hör bara smällen)
ON_BREAK = [{"kind": "fuse_box", "do": {"lights": "off", "set": "power_out", "delay_s": 1.8, "s": 4.0, "voice": "lena_strom_kulvert",
                                        "text": "LENA: Vad var det som small? Är ljuset borta där nere? Håll ficklampan framför dig."}}]


def life():
    """Små levande händelser i kulverten: droppar ur rören, en råtta, ånga ur en skarv, en nattfjäril."""
    def W3(x, y, z):
        w = W(x, z)
        return [w[0], y, w[1]]
    return {"every": [12, 24], "range": 10, "events": [
        {"type": "drip", "at": W3(9.5, 2.3, 1.1)},
        {"type": "rat", "at": W(12.6, 2.25), "to": W(13.8, 0.75)},
        {"type": "steam", "at": W3(16.5, 2.1, 2.3), "dir": [0, -0.3, -1]},
        {"type": "drip", "at": W3(22.7, 2.3, 13.0)},
        {"type": "moth", "at": W3(22.7, 2.2, 9.0), "range": 6},
        {"type": "rat", "at": W(31.0, 4.25), "to": W(32.6, 2.75)},
        {"type": "steam", "at": W3(29.0, 2.2, 20.9), "dir": [0, -0.2, -1]},
        {"type": "drip", "at": W3(34.0, 2.3, 20.0)},
    ]}


def check():
    sys.path.insert(0, HERE)
    import mk_skolan as S
    S.ROOMS, S.DOORS, S.ORIGIN = ROOMS, DOORS, ORIGIN
    S.furniture, S.steps, S.branches = furniture, steps, branches
    return S.check()


def main():
    if "--check" in sys.argv:
        sys.exit(1 if check() else 0)
    os.makedirs(os.path.join(DEMO, "worlds"), exist_ok=True)
    with open(os.path.join(DEMO, "worlds", "kulvert.json"), "w") as f:
        json.dump(world(), f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("skrev worlds/kulvert.json")
    check()


if __name__ == "__main__":
    main()
