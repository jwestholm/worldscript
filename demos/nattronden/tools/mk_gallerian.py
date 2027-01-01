#!/usr/bin/env python3
"""NATTRONDEN bana 3, Gallerian: skriver worlds/gallerian.json (deterministiskt).
Banans steg läggs i demo.json av mk_skolan.py (game_data.levels).

    python3 demos/nattronden/tools/mk_gallerian.py          skriver världen
    python3 demos/nattronden/tools/mk_gallerian.py --check  kontrollerar att rutten går genom dörrar och rum

Trappan från kulverten kommer upp på Gallerians lastkaj. Därifrån genom lagret (hyllrader), serviceganges
och ut på torget: butikerna runt om är mörka, ett par skyltar lyser fortfarande, i klädbutikens fönster står
skyltdockor. Vaktrummet, där Lena sitter, ligger på torgets bortre sida. Allt är samma våning (4 m i tak);
lagret, gången och butikerna har undertak.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DEMO = os.path.dirname(HERE)
ORIGIN = (20.0, 20.0)
FLOOR_H = 4.0

ROOMS = [
    # id, rect, type, scheme, namn, tak
    ("kaj", [0, 0, 10, 8], "corridor", "kaj", "Lastkajen", "flat"),
    ("lager", [10, 0, 22, 8], "corridor", "kaj", "Lagret", "dropped"),
    ("gang", [22, 3, 32, 5], "corridor", "service", "Servicegången", "dropped"),
    ("torget", [32, -6, 50, 14], "corridor", "torg", "Ljusgården", "flat"),
    ("klader", [50, -5, 58, 4], "corridor", "butik", "Klädbutiken", "dropped"),
    ("apotek", [50, 6, 58, 13], "corridor", "butik", "Apoteket", "dropped"),
    ("kiosk", [26, -6, 32, 2], "corridor", "butik", "Kiosken", "dropped"),
    ("skor", [36, -12, 44, -6], "corridor", "butik", "Skobutiken", "dropped"),
    ("vakt", [44, 14, 50, 19], "corridor", "service", "Trapphuset", "dropped"),
]
DOORS = [
    # at, w, type, state
    ((10, 4.0), 2.4, "plain", "gone"),        # kajen -> lagret (en bred öppning, plastridåerna borta)
    ((22, 4.0), 1.4, "double", "open"),       # lagret -> servicegången
    ((32, 4.0), 1.4, "double", "open"),       # servicegången -> torget
    ((50, -0.5), 3.6, "plain", "gone"),       # klädbutikens skyltfönster (shop_front)
    ((50, 9.5), 3.2, "sliding", "shut"),     # apotekets entré
    ((32, -2.0), 3.6, "plain", "gone"),       # kioskens (gallret nere)
    ((40, -6.0), 3.6, "plain", "gone"),       # skobutikens (krossat)
    ((47, 14), 1.0, "plain", "shut"),         # trapphuset (stängd; Lena öppnar, door_open i slutet)
]

SCHEMES = {
    "exterior": {"lower": [0.45, 0.45, 0.43], "upper": [0.5, 0.5, 0.48], "dado": 0, "mode": "paint", "floor": "concrete",
                 "floor_color": [0.4, 0.4, 0.4], "ceiling": [0.5, 0.5, 0.48]},
    "room": {"mode": "paint", "lower": [0.4, 0.4, 0.38], "upper": [0.5, 0.5, 0.48], "dado": 1.0, "floor": "concrete",
             "floor_color": [0.32, 0.32, 0.31], "ceiling": [0.45, 0.45, 0.43]},
    "kaj": {"mode": "paint", "lower": [0.32, 0.34, 0.36], "upper": [0.55, 0.55, 0.52], "dado": 1.2, "floor": "concrete",
            "floor_color": [0.33, 0.33, 0.32], "ceiling": [0.45, 0.45, 0.43]},
    "service": {"mode": "paint", "lower": [0.52, 0.5, 0.45], "upper": [0.62, 0.61, 0.57], "dado": 1.1, "floor": "linoleum",
                "floor_color": [0.36, 0.34, 0.3], "ceiling": [0.6, 0.6, 0.58]},
    "torg": {"mode": "paint", "lower": [0.6, 0.58, 0.55], "upper": [0.66, 0.65, 0.62], "dado": 0, "floor": "granite",
             "floor_color": [0.52, 0.5, 0.47], "ceiling": [0.58, 0.58, 0.56]},
    "butik": {"mode": "paint", "lower": [0.7, 0.69, 0.66], "upper": [0.72, 0.71, 0.68], "dado": 0, "floor": "tile",
              "floor_color": [0.6, 0.59, 0.56], "ceiling": [0.62, 0.62, 0.6]},
}


def rel(room, x, z):
    r = next(rr for rid, rr, *_ in ROOMS if rid == room)
    return [round((x - r[0]) / (r[2] - r[0]), 3), round((z - r[1]) / (r[3] - r[1]), 3)]


def W(x, z):
    return [round(ORIGIN[0] + x, 2), round(ORIGIN[1] + z, 2)]


def P(pts):
    return [W(x, z) for x, z in pts]


def cam(room, x, z, rot, pan=0, v=0):
    """Övervakningskamera (security_camera): Lena följer en på kamerorna. I ett takhörn: lokala +x och +z in i rummet
    (rot 0: hörnet vid min x, min z; -90: max x, min z; 180: max x, max z; 90: min x, max z). pan -45: på en vägg,
    tittar längs den."""
    return {"kind": "security_camera", "at": rel(room, x, z), "place": "ceiling", "rot_deg": rot, "variant": v,
            "data": {"pan_deg": pan}}


def lamp(room, x, z, v=0):
    return {"kind": "ceiling_lamp", "at": rel(room, x, z), "place": "ceiling", "variant": v}


def shelf(room, x, z, v, rot=0, double=True):
    return {"kind": "store_shelf", "at": rel(room, x, z), "variant": v, "rot_deg": rot, "data": {"double": double}}


def front(room, x, z, rot, w, v, sign="", color=None, lit=False, sign_only=False):
    p = {"w": w}
    if sign:
        p.update({"sign": sign, "color": color or [0.8, 0.2, 0.15], "lit": lit})
    if sign_only:
        p["sign_only"] = True
    return {"kind": "shop_front", "at": rel(room, x, z), "rot_deg": rot, "variant": v, "data": p}


def pallet(room, x, z, v, rot=0):
    return {"kind": "pallet", "at": rel(room, x, z), "variant": v, "rot_deg": rot}


def box(room, x, z, v, rot=0):
    return {"kind": "cardboard_box", "at": rel(room, x, z), "variant": v, "rot_deg": rot}


# hyllraderna i lagret: två dubbla rader längs gången, en tvärgång i mitten (x 15-16)
SHELF_X = [12.1, 13.35, 14.6, 16.6, 17.85, 19.1]
# kablar som hänger ned från ett trasigt undertak i servicegången: man hukar under dem
DUCKS = [{"at": W(27.0, 4.0), "r": 1.3, "m": 0.45}]


def furniture():
    lager = [lamp("lager", 13, 4, 1), lamp("lager", 19, 4, 1)]
    for i, x in enumerate(SHELF_X):
        lager.append(shelf("lager", x, 2.3, (i * 2) % 3))
        lager.append(shelf("lager", x, 5.7, (i * 2 + 1) % 3))
    # bakhållet: kartonger staplade i hörnet längst bort (zombien bakom)
    lager += [box("lager", 21.0, 6.3, 0, 10), box("lager", 21.5, 6.8, 2, -5), box("lager", 20.8, 7.0, 0, 80),
              box("lager", 21.4, 6.2, 1, 30)]
    torget = [
        lamp("torget", 36, 0, 0), lamp("torget", 44, 0, 0), lamp("torget", 36, 9, 0), lamp("torget", 45, 9, 0),
        front("torget", 50, -0.5, -90, 3.6, 0, "MODEHUSET NOVA", [0.85, 0.75, 0.6]),
        front("torget", 50, 9.5, -90, 3.6, 1, "APOTEK", [0.2, 0.85, 0.4], True, sign_only=True),
        front("torget", 32, -2.0, 90, 3.6, 2, "TIDNINGAR & TOBAK", [0.85, 0.6, 0.15]),
        front("torget", 40, -6.0, 0, 3.6, 1, "SKOHÖRNAN", [0.75, 0.15, 0.15]),
        {"kind": "bench", "at": rel("torget", 39.5, 13.45), "rot_deg": 180, "data": {"color": "brown"}},
        {"kind": "bench", "at": rel("torget", 41.0, 4.0), "rot_deg": 90, "data": {"color": "brown"}},
        {"kind": "potted_plant", "at": rel("torget", 41.0, 2.4)}, {"kind": "potted_plant", "at": rel("torget", 41.0, 5.6)},
        {"kind": "potted_plant", "at": rel("torget", 33.0, 13.0)},
        # kaféets möbler, kullslagna (bord och stolar framför kiosken)
        {"kind": "table", "at": rel("torget", 35.0, -3.5), "variant": 1, "rot_deg": 30},
        {"kind": "chair", "at": rel("torget", 34.2, -2.6), "rot_deg": 70}, {"kind": "chair", "at": rel("torget", 36.2, -4.4), "rot_deg": 200},
        {"kind": "debris", "at": rel("torget", 46, 3), "variant": 1}, {"kind": "papers", "at": rel("torget", 38, 7)},
        {"kind": "papers", "at": rel("torget", 47, -2)},
    ]
    klader = [lamp("klader", 54, 0, 1),
              {"kind": "mannequin", "at": rel("klader", 50.8, -1.7), "rot_deg": -90, "variant": 1},
              {"kind": "mannequin", "at": rel("klader", 50.9, 1.0), "rot_deg": -100, "variant": 0, "data": {"grey": True}},
              {"kind": "mannequin", "at": rel("klader", 51.3, 1.9), "rot_deg": -60, "variant": 2},
              {"kind": "mannequin", "at": rel("klader", 53.5, -3.5), "rot_deg": 0, "variant": 3},
              shelf("klader", 56.5, -4.6, 2, 0, False), shelf("klader", 56.5, 3.6, 2, 180, False)]
    apotek = [lamp("apotek", 54, 9.5, 1), shelf("apotek", 54.5, 12.6, 1, 180, False), shelf("apotek", 55.75, 12.6, 1, 180, False),
              shelf("apotek", 54.5, 6.4, 2, 0, False), {"kind": "debris", "at": rel("apotek", 52, 8), "variant": 2}]
    # lastkajen: pallar längs väggarna (en stapel tomma, en inplastad leverans som aldrig packades upp, en halvtömd)
    kaj = [lamp("kaj", 3, 4, 2), lamp("kaj", 8, 4, 2), box("kaj", 2.0, 7.3, 0, 5), box("kaj", 2.7, 7.4, 2, -10),
           {"kind": "fuse_box", "at": rel("kaj", 0.05, 6.0), "rot_deg": 90},
           pallet("kaj", 1.3, 0.75, 1, 0), pallet("kaj", 3.2, 0.75, 2, 4), pallet("kaj", 6.8, 0.8, 3, -6),
           pallet("kaj", 8.9, 6.9, 2, 90), pallet("kaj", 5.0, 7.1, 0, 12),
           {"kind": "debris", "at": rel("kaj", 6.2, 6.6), "variant": 0}]
    gang = [lamp("gang", 24, 4, 1), lamp("gang", 30, 4, 1), {"kind": "ceiling_wires", "at": rel("gang", 27.0, 4.0), "place": "ceiling"},
            {"kind": "wall_phone", "at": rel("gang", 25.0, 3.0), "place": "wall"},
            {"kind": "fuse_box", "at": rel("gang", 29.5, 4.95), "rot_deg": 180}]
    kiosk = [shelf("kiosk", 28.0, -5.6, 0, 0, False), shelf("kiosk", 29.25, -5.6, 2, 0, False)]
    skor = [shelf("skor", 38.0, -11.6, 2, 0, False), shelf("skor", 41.5, -11.6, 2, 0, False)]
    vakt = [lamp("vakt", 47, 16.5, 1)]
    by_room = {"kaj": kaj, "lager": lager, "gang": gang, "torget": torget, "klader": klader, "apotek": apotek,
               "kiosk": kiosk, "skor": skor, "vakt": vakt}
    # kamerorna Lena ser en på ("Nu har jag bild igen", "Jag ser fler på skärmarna", "Nu ser jag dig!" vid dörren)
    kaj.append(cam("kaj", 9.8, 0.2, -90))
    gang.append(cam("gang", 31.8, 3.2, -90))
    torget.append(cam("torget", 49.8, 13.8, 180))
    for rid, _r, _t, _sc, _nm, ce in ROOMS:
        if ce == "dropped":   # undertakets lösa plattor rasar när de skjuts (ceiling_tile)
            by_room.setdefault(rid, []).append({"kind": "ceiling_tile", "count": [1, 3], "place": "ceiling_scatter", "variants": 4})
    everywhere = [{"kind": "litter", "chance": 0.4, "place": "floor", "variants": 3},
                  {"kind": "cobweb", "count": [1, 3], "place": "ceiling_corner", "variants": 6, "data": {"scale": 1.6}}]
    return by_room, everywhere


def world():
    by_room, everywhere = furniture()
    rooms = [{"id": rid, "floor": "g", "rect": r, "type": t, "scheme": sc, "decay": 0.3 if rid == "torget" else 0.5,
              "name": nm, "windows": "none", "ceiling": ce, **({"loose_tiles": True} if ce == "dropped" else {})}
             for rid, r, t, sc, nm, ce in ROOMS]
    doors = [{"floor": "g", "at": list(at), "w": w, "type": ty, "state": st} for at, w, ty, st in DOORS]
    return {
        "schema_version": 3, "world_id": "nattronden_gallerian", "title": "NATTRONDEN: Gallerian", "seed": "0x6a11",
        "size_m": 100, "margin_m": 20, "environment": "park", "season": "autumn", "time_of_day": "night",
        "soundscape": "abandoned_school",
        "layers": [
            {"use": "terrain.heightfield", "id": "terrain", "params": {"height_m": 0.0, "detail_m": 0.0, "edge_rise_m": 0}},
            {"use": "building.plan", "id": "gallerian", "params": {
                "origin": list(ORIGIN), "plinth_m": 0.3, "floors": [{"id": "g", "y": 0, "h": FLOOR_H}],
                "wall_t": 0.2, "ext_t": 0.45, "rooms": rooms, "doors": doors,
                "wall_mat": {"exterior": "concrete", "interior": "stud"},
                "door_wear": {"fallen": 0.0, "hanging": 0.0, "gone": 0.0}, "door_wear_scale": 0.4,
                "style": {"interior_ambient": 0.14, "room_ambient": 0.28, "window_fill": 0.0, "broken_glass": 0.0,
                          "facade_decay": 0.6, "interior_ambient_color": [0.55, 0.58, 0.62]},
                "shell_data": {"schemes": SCHEMES},
                "roof": {"blocks": [{"rect": [-0.5, -12.5, 58.5, 19.5], "pitch": 0.14, "ridge": "x"}]}}},
            {"use": "interior.furnish", "id": "inredning", "params": {
                "building": "gallerian", "keep_clear_m": 0, "min_passage_m": 0, "by_type": {}, "everywhere": everywhere,
                "by_room": by_room}},
        ]}


def steps():
    return [
        {"wait": 1.0},
        {"text": "LENA: Nu har jag bild igen. Rakt in genom lagret.", "s": 3.5, "hold": 1.0,
         "voice": "lena_g1"},
        {"go": P([(1.5, 4.0), (6.0, 4.0), (11.6, 4.0)]), "mps": 0.9, "look": W(22, 4)},
        # bakom en, vid lastkajens dörr: någon bankar och ber att få komma in (31/12, ElevenLabs). Dörren är låst.
        {"scare": "knock", "at": W(-0.6, 4.0), "y": 1.3, "times": [0.0, 0.3, 0.6, 1.5, 1.8, 2.1]},
        {"cry": "man_ber", "at": W(-0.6, 4.0), "unit_m": 10, "db": 2},
        # en kund går omkring längst bort i lagret, vid tvärgången; den vänder sig mot dig och kommer längs gången
        {"wait": 1.5},
        {"encounter": [{"at": W(20.8, 2.0), "face": W(20.8, 6.0), "path": P([(20.6, 4.0), (13.5, 4.0)]),
                        "role": "kund", "time_s": 9}]},
        {"go": P([(11.6, 4.0), (16.0, 4.0), (18.4, 4.0)]), "look": W(22, 4)},
        # bakhållet: kartongerna i hörnet
        {"turn": W(21.0, 6.4), "s": 0.9},
        {"wait": 0.6},
        {"encounter": [{"at": W(21.5, 7.5), "face": W(18.4, 4.0), "burst": W(21.1, 6.5), "path": P([(21.1, 5.6), (20.6, 4.3)]), "start": "burst", "role": "personal",
                        "time_s": 6, "warn": False}]},
        {"turn": W(24, 4), "s": 1.0},
        {"go": P([(18.4, 4.0), (21.4, 4.0), (22.8, 4.0), (25.0, 4.0)]), "look": W(32, 4)},
        {"text": "HÖGTALARNA: ...Kära kunder. Gallerian stänger om femton minuter. Välkommen åter...", "s": 5.5, "hold": 1.0,
         "voice": "upprop_03", "alt": [{"flag": "power_out", "skip": True}]},   # ingen ström: högtalarna tiger
        {"text": "LENA: Lyssna inte på den. Den har hängt sig... samma femton minuter, sen den natten.", "s": 3.0, "hold": 0.3,
         "voice": "lena_hangt", "alt": [{"flag": "power_out", "skip": True}]},
        {"scare": "flicker", "at": W(30, 4), "s": 1.2},
        # bakom en dörr i servicegången: Emma, som gömt sig, ringer sin mamma (31/12, ElevenLabs)
        {"cry": "emma_telefon", "at": W(28.0, 6.0), "unit_m": 8, "db": 0},   # Emma: mamman som ropade i skolan
        {"go": P([(25.0, 4.0), (29.0, 4.0), (31.0, 4.0), (33.2, 4.0)]), "mps": 0.9, "look": W(44, 4)},
        # torget: två som går omkring långt bort; de vänder sig mot dig och kommer, en i taget
        {"text": "LENA: Jag ser fler på skärmarna, de kommer ut ur butikerna. Dörren på andra sidan ljusgården, där sitter jag.", "s": 6.0, "hold": 0.8,
         "voice": "lena_g2",
         "alt": [{"flag": "power_out", "voice": "lena_g2_morkt",
                  "text": "LENA: Jag hör dem därute, de kommer ut ur butikerna. Dörren på andra sidan ljusgården, där sitter jag."}]},
        {"encounter": [{"at": W(45.0, -2.0), "face": W(33, 4), "path": P([(40.0, 1.0), (35.0, 3.6)]), "role": "vaktmastare",
                        "time_s": 8}]},
        # någon springer för livet längre bort i gallerian
        {"cry": "man_spring", "at": W(52, -4), "unit_m": 25, "db": 2},
        {"turn": W(45, 9), "s": 1.0},
        # den andra sitter på huk och äter av någon vid fontänen; reser sig och vrålar när den ser dig
        {"encounter": [{"at": W(46.5, 8.5), "face": W(33, 4), "path": P([(40.0, 8.0), (35.0, 4.6)]), "role": "kund",
                        "start": "feed", "time_s": 8,
                        "victim": {"at": W(45.0, 8.2), "face": W(44.0, 8.0), "role": "personal", "back": True}}]},
        {"turn": W(44, 4), "s": 1.0},
        # en främmande kvinna på kanalen, avbruten; Lena kan inget göra
        # (1/1 2027, bana 4-6: det är Emmas mamma, som överlevde skolan; röst saknas tills den spelats in)
        {"text": "KVINNAN (radion): ...är det någon där? Jag letar efter min dotter... Emma. Jag är i parkeringshuset "
                 "vid Gallerian, jag kommer inte längre—", "s": 6.5, "hold": 0.6, "voice": "kv_radio_mamma"},
        {"text": "LENA: Jag kan inte hjälpa henne... jag kan inte. Fortsätt.", "s": 3.0, "hold": 0.8, "voice": "lena_kan_inte_henne"},
        {"choose": {"left": {"label": "Längs butikerna", "branch": "A"}, "right": {"label": "Rakt över", "branch": "B"},
                    "default": "right", "s": 8, "voice": "lena_gval",
                    "text": "LENA: Vänster längs butikerna. Höger rakt över ljusgården."}},
        # vid vaktrummets dörr: det knackar inifrån
        {"turn": W(47, 14), "s": 1.0},
        {"go": P([(46.0, 12.0), (47.0, 13.0)]), "look": W(47, 14)},
        {"scare": "knock", "at": W(47, 14.1), "y": 1.2, "times": [0.0, 0.35]},
        {"wait": 1.5},
        {"text": "LENA: Nu ser jag dig! Dörren är öppen, kom in, fort!", "voice": "lena_g3", "s": 2.0, "hold": 0.4,
         "alt": [{"flag": "power_out", "text": "LENA: Jag hör dig! Dörren är öppen, kom in, fort!", "voice": "lena_g3_morkt"}]},
        # slutet: dörren glider upp (knarrar), man går in i trapphusets mörker; kapitelpaus, sedan bana 4 (Lena
        # där uppe). (1/1 2027: var segern; pilotens "två minuter" struken)
        {"door_open": W(47, 14), "s": 2.6, "deg": 100},
        {"go": P([(47.0, 13.0), (47.0, 14.6), (47.0, 16.4)]), "mps": 0.75, "look": W(47, 19)},
        {"end": True, "next": True, "voice": "lena_trappan", "text": "LENA: Trappan, uppför trappan! Jag är här uppe."},
    ]


def branches():
    return {
        "A": [  # längs butikerna: förbi skobutiken, och vid klädbutikens fönster står skyltdockorna; en av dem går genom glaset
            {"go": P([(33.2, 4.0), (37.0, 2.6), (44.5, 1.8)]), "look": W(50, 0)},
            {"turn": W(50.6, 0.0), "s": 1.2},
            {"wait": 1.6},
            # den står stilla bland dockorna innanför den öppna dörren (vrider inte ens huvudet) tills den kommer ut
            {"encounter": [{"at": W(51.1, -0.5), "face": W(44.5, 1.8), "path": P([(50.6, -0.5), (49.2, -0.2)]), "role": "larare",
                            "time_s": 5.5, "still": True, "params": {"outfit_mesh": "kofta"}}]},
            {"turn": W(46, 12), "s": 1.0},
            {"go": P([(44.5, 1.8), (45.4, 8.0), (46.0, 12.0)]), "look": W(47, 14)},
        ],
        "B": [  # rakt över: under glastaket, och vid bänken ligger någon som inte är död
            {"go": P([(33.2, 4.0), (37.0, 7.5), (41.0, 11.0)]), "look": W(47, 13)},
            {"turn": W(38.0, 12.8), "s": 1.0},
            {"encounter": [{"at": W(37.6, 13.2), "face": W(41, 11), "path": P([(38.4, 12.1), (40.0, 11.6)]), "role": "personal",
                            "start": "crawl", "time_s": 7}]},
            {"turn": W(46, 12), "s": 1.0},
            {"go": P([(41.0, 11.0), (44.5, 11.8), (46.0, 12.0)]), "look": W(47, 14)},
        ],
    }


def level():
    """Banan som den läggs i demo.json (game_data.levels)."""
    return {"world": "gallerian.json", "subtitle": "Bana 3: Gallerian", "eye_m": 1.65, "time_s": 7,
            "start": W(1.5, 4.0), "steps": steps(), "branches": branches(), "ducks": DUCKS, "life": life(), "on_break": ON_BREAK, "dead": DEAD, "blood": BLOOD}


# proppskåpen (lastkajen, servicegången mellan lagret och ljusgården): strömmen går i hela Gallerian, skärmarna i
# vaktrummet slocknar (Lena ser en inte längre: hennes repliker byter till "alt"), bara ficklampan lyser
# lik bland zombierna (lagret, ljusgården): de reser sig aldrig, men man vet inte det
DEAD = [{"at": W(16.5, 6.1), "face": W(15.2, 6.9), "role": "personal", "back": True},
        {"at": W(39.5, 5.6), "face": W(40.8, 6.3), "role": "kund", "back": False}]


def H(x, h, z):
    """En punkt på en vägg: [x, höjd över golvet, z] i världen."""
    w = W(x, z)
    return [w[0], h, w[1]]


# blod som dekor (31/12): händer i karmen till servicegången, ett släpspår genom gången (man ser det framför sig), en
# hand nedför väggen, och ett spår från fontänen (där en äter) bort mot apoteket
BLOOD = [
    {"hand": H(21.6, 1.3, 2.9), "dir": [1, 0], "rot": -15},
    {"smear": H(21.6, 1.95, 5.15), "dir": [1, 0], "len": 1.0},
    {"trail": [W(x, z) for x, z in [(31.4, 4.1), (29.2, 3.85), (26.8, 4.05), (24.0, 4.25), (22.6, 4.1)]], "w": 0.5},
    {"smear": H(27.6, 1.9, 3.3), "dir": [0, -1], "len": 1.1},
    {"hand": H(29.9, 1.15, 4.7), "dir": [0, 1], "rot": 10},
    {"trail": [W(x, z) for x, z in [(49.4, 9.6), (47.6, 9.1), (45.6, 8.4)]], "w": 0.55},
]
ON_BREAK = [{"kind": "fuse_box", "do": {"lights": "off", "set": "power_out", "delay_s": 1.8, "s": 4.5, "voice": "lena_strom", "cams": "off",
                                        "text": "LENA: Nej... alla skärmar slocknade. Jag ser dig inte längre. Du får lita på ficklampan."}}]


def life():
    """Små levande händelser i Gallerian: en bil utanför lastkajen, en råtta i lagret, en duva i ljusgården."""
    def W3(x, y, z):
        w = W(x, z)
        return [w[0], y, w[1]]
    return {"every": [14, 26], "range": 14, "events": [
        {"type": "lights", "at": W3(2.0, 1.4, 7.9), "to": W3(9.0, 1.2, 7.9), "src": W3(-9.0, 1.0, 1.0)},
        {"type": "rat", "at": W(14.0, 6.8), "to": W(15.6, 1.4)},
        {"type": "steam", "at": W3(27.0, 2.6, 3.1), "dir": [0, -0.2, 1]},
        {"type": "bird", "at": W3(35.0, 5.5, -3.0), "to": W3(48.0, 6.5, 11.0), "sound": "bird_small", "speed": 5.0},
        {"type": "rat", "at": W(38.0, 13.0), "to": W(42.0, 12.6)},
        {"type": "moth", "at": W3(46.5, 2.3, 16.0), "range": 6},
    ]}


def check():
    sys.path.insert(0, HERE)
    import mk_skolan as S
    S.ROOMS, S.DOORS, S.ORIGIN = [r[:5] for r in ROOMS], DOORS, ORIGIN
    S.furniture, S.steps, S.branches = furniture, steps, branches
    return S.check()


def main():
    if "--check" in sys.argv:
        sys.exit(1 if check() else 0)
    os.makedirs(os.path.join(DEMO, "worlds"), exist_ok=True)
    with open(os.path.join(DEMO, "worlds", "gallerian.json"), "w") as f:
        json.dump(world(), f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("skrev worlds/gallerian.json")
    check()


if __name__ == "__main__":
    main()
