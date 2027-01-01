#!/usr/bin/env python3
"""NATTRONDEN bana 4 och 5 (förslaget i BANA4_6_FORSLAG.md, 1/1 2027): Gallerian igen, nu med den nya flygeln
(serveringen, matbutiken, varumottagningen, butikstrappan), övervåningen runt ljusschaktet, vaktrummet ovanför
trapphuset och bron över gatan till parkeringshuset.

    python3 demos/nattronden/tools/mk_gallerian2.py     skriver worlds/gallerian_ovre.json

Bottenvåningen är bana 3:s (mk_gallerian.py), med trapphuset förlängt (trappan upp till vaktrummet). Banornas
steg (level4(), level5()) läggs i demo.json av mk_skolan.py. SKELETT: rummen, rutten, mötena och vägvalen först;
inredning och detaljer läggs på efter hand.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mk_gallerian as G  # noqa: E402

DEMO = G.DEMO
ORIGIN = G.ORIGIN
W, P = G.W, G.P
UP_Y = 4.4       # övervåningens golv
OY = UP_Y + 0.3  # dess höjd i världen (sockeln 0,3)
UP_H = 4.0

# bottenvåningen: bana 3:s rum, trapphuset förlängt (trappan), den nya flygeln österut
ROOMS = [r for r in G.ROOMS if r[0] != "vakt"] + [
    ("trapp", [44, 14, 50, 22], "corridor", "service", "Trapphuset", "flat"),
    ("forrad", [26, 5, 30, 8], "corridor", "service", "Förrådet", "dropped"),
    ("serv", [58, -6, 74, 10], "corridor", "torg", "Serveringen", "flat"),
    ("mat", [58, 10, 70, 22], "corridor", "butik", "Matbutiken", "dropped"),
    ("varu", [70, 10, 80, 22], "corridor", "kaj", "Varumottagningen", "flat"),
    ("btrapp", [74, -6, 80, 10], "corridor", "service", "Butikstrappan", "flat"),
]
DOORS = [d for d in G.DOORS if d[0] not in ((47, 14), (50, 9.5))] + [
    ((50, 9.5), 3.2, "sliding", "shut"),     # apotekets entré: skjutdörrarna går på batteri (öppnas och plingar i mörkret)
    ((47, 14), 1.0, "plain", "open"),        # vaktrummets dörr (står öppen: man kom in här i slutet av bana 3)
    ((28, 5), 0.9, "plain", "shut"),         # Emmas förråd
    ((58, -0.5), 3.6, "plain", "gone"),      # klädbutiken -> serveringen
    ((58, 8.0), 1.6, "sliding", "shut"),     # apoteket -> serveringen (batteri, som entrén)
    # strömlös sedan dieseln dog (bana 4): står uppe
    ((64, 10), 1.6, "sliding", "dead"),      # serveringen -> matbutiken
    ((72, 10), 1.2, "plain", "open"),        # serveringen -> varumottagningen
    ((70, 19), 1.6, "plain", "gone"),        # matbutiken -> varumottagningen (bakre delen)
    ((77, 10), 1.6, "double", "open"),       # varumottagningen -> butikstrappan
]
VOID = [35, -2, 47, 11]
UPPER = [
    ("bal_n", [32, -6, 50, -2], "Norra balkongen"), ("bal_s", [32, 11, 50, 14], "Södra balkongen"),
    ("bal_v", [32, -2, 35, 11], "Västra balkongen"), ("bal_o", [47, -2, 50, 11], "Östra balkongen"),
    ("schakt", VOID, "Ljusschaktet"),
    ("pers", [32, -10, 50, -6], "Personalgången"), ("ovre", [50, 4, 74, 10], "Övre gången"),
    ("btr_o", [74, -6, 80, 10], "Butikstrappan"), ("vakt", [38, 14, 50, 22], "Vaktrummet"),
    ("pers_s", [32, 14, 38, 22], "Personalgången syd"), ("bro", [39, -24, 43, -10], "Bron"),
]
UP_DOORS = [
    ((74, 8), 1.6, "double", "open"),        # butikstrappan -> övre gången
    ((50, 7), 2.4, "double", "gone"),        # övre gången -> östra balkongen (glasdörrarna; skjutdörrar när de finns)
    ((41, -6), 1.2, "plain", "open"),        # norra balkongen -> personalgången (nödutgångens väg)
    ((48.5, -6), 1.0, "plain", "open"),      # norra balkongens östra ände -> personalgången (plankdörren, väg 11b)
    ((41, -10), 1.2, "plain", "shut"),       # personalgången -> bron (kedjad)
    ((41, -24), 1.2, "plain", "shut"),       # bron -> parkeringshuset (bana 6)
    ((38, 18), 1.0, "plain", "shut"),        # vaktrummets sidodörr -> personalgången syd
    ((35, 14), 1.4, "plain", "gone"),        # personalgången syd -> södra balkongen
]
STAIRS = [
    # vaktrummets trappa: in vid z-min (från dörren), lopp A längs x-max-halvan, vilplan vid z-max, lopp B upp mot z-min
    {"id": "vakttrappan", "from": "g", "to": "o", "rect": [44.4, 15.5, 49.6, 21.7], "entry": "-z"},
    # butikstrappan: in vid z-max (från varumottagningen), upp mot övre gången
    {"id": "butikstrappan", "from": "g", "to": "o", "rect": [74.4, -4.0, 79.6, 6.0], "entry": "+z"},
]


def rel(room, x, z):
    r = next((rr for rid, rr, *_ in ROOMS + UPPER if rid == room))
    return [round((x - r[0]) / (r[2] - r[0]), 3), round((z - r[1]) / (r[3] - r[1]), 3)]


def shelf(room, x, z, v, rot=0, double=True):
    return {"kind": "store_shelf", "at": rel(room, x, z), "variant": v, "rot_deg": rot, "data": {"double": double}}


def world():
    by_room, everywhere = G.furniture()
    by_room.pop("vakt", None)
    lamp = lambda room, x, z, v=0: {"kind": "ceiling_lamp", "at": rel(room, x, z), "place": "ceiling", "variant": v}
    # skelett: ljus och det som spelar med (hyllan över trappan, kronan, plankdörren); resten senare
    by_room.update({
        "trapp": [lamp("trapp", 46.5, 14.8, 1)],
        "serv": [lamp("serv", 62, 0, 0), lamp("serv", 70, 4, 0),
                 {"kind": "table", "at": rel("serv", 62.0, 2.0), "variant": 1, "rot_deg": 20},
                 {"kind": "table", "at": rel("serv", 66.5, -2.5), "variant": 1, "rot_deg": 70},
                 {"kind": "chair", "at": rel("serv", 61.2, 3.0), "rot_deg": 100},
                 {"kind": "chair", "at": rel("serv", 67.4, -1.6), "rot_deg": 250}],
        "mat": [lamp("mat", 64, 14, 1), lamp("mat", 64, 19, 1)] +
               [shelf("mat", x, 16.0, i % 3) for i, x in enumerate([60.6, 61.85, 66.6, 67.85])],
        "varu": [lamp("varu", 75, 16, 2), {"kind": "pallet", "at": rel("varu", 71.2, 12.0), "variant": 1}, {"kind": "pallet", "at": rel("varu", 79.0, 20.8), "variant": 2, "rot_deg": 90}],
        # den välta hyllan över trappan (måste skjutas: stolpen): ligger snett vid trappans fot, inte mitt i bilden
        "btrapp": [lamp("btrapp", 77, 8, 1),
                   {"kind": "store_shelf", "at": rel("btrapp", 78.4, 6.9), "variant": 0, "rot_deg": 65, "data": {"double": False}}],
    })
    up_by_room = {
        "ovre": [lamp("ovre", 56, 7, 0), lamp("ovre", 66, 7, 0)],
        "btr_o": [lamp("btr_o", 76, 8, 1)],
        "vakt": [lamp("vakt", 41, 17, 1), {"kind": "old_cabinet", "at": rel("vakt", 38.45, 19.2), "rot_deg": 90}],
        "pers": [lamp("pers", 41, -8, 1), lamp("pers", 46, -8, 1),
                 # personalgångens plankdörr (väg 11b: skjut loss plankorna)
                 {"kind": "plank_door", "at": rel("pers", 48.5, -6.0), "variant": 1, "data": {"w": 0.9}}],
        "bro": [lamp("bro", 41, -17, 1)],
        # takkronan: SKELETT, en taklampa mitt i schaktet (en riktig kristallkrona kommer sedan)
        "schakt": [{"kind": "chandelier", "at": rel("schakt", 41, 4.5), "place": "ceiling", "data": {"drop_m": 1.6}}],
    }
    rooms = [{"id": rid, "floor": "g", "rect": r, "type": t, "scheme": sc, "decay": 0.3 if rid in ("torget", "serv") else 0.5,
              "name": nm, "windows": "none", "ceiling": ce, **({"loose_tiles": True} if ce == "dropped" else {})}
             for rid, r, t, sc, nm, ce in ROOMS]
    rooms += [{"id": rid, "floor": "o", "rect": r, "type": "corridor", "scheme": "torg" if rid.startswith("bal") or rid == "schakt" else "service",
               "decay": 0.4, "name": nm, "windows": "none", "ceiling": "flat", **({"open": True} if rid == "schakt" else {})}
              for rid, r, nm in UPPER]
    doors = [{"floor": "g", "at": list(at), "w": w, "type": ty, "state": st, **({"state_open": 1.0} if st == "dead" else {})}
             for at, w, ty, st in DOORS]
    doors += [{"floor": "o", "at": list(at), "w": w, "type": ty, "state": st} for at, w, ty, st in UP_DOORS]
    for k, v in up_by_room.items():
        by_room[k] = v
    # dekoren (mk_gallerian2_decor.py): läggs till det som spelar med, rör inte rutten eller vägspärrarna
    try:
        import mk_gallerian2_decor as D
        for k, v in D.decor(rel).items():
            by_room.setdefault(k, []).extend(v)
        extra_layers = D.layers() if hasattr(D, "layers") else []
    except ImportError:
        extra_layers = []
    # Kedjan sitter i midjehöjd på personalgångens sida av nödutgången.
    by_room["pers"].append(
        {"kind": "padlock_chain", "at": rel("pers", 41.72, -9.9), "data": {"y_off": 1.0}})  # på väggen intill dörren (öglorna sitter kvar i väggen)
    return {
        "schema_version": 3, "world_id": "nattronden_gallerian_ovre", "title": "NATTRONDEN: Gallerian, övervåningen",
        "seed": "0x6a12", "size_m": 140, "margin_m": 20, "environment": "park", "season": "autumn", "time_of_day": "night",
        "soundscape": "abandoned_school",
        "layers": [
            {"use": "terrain.heightfield", "id": "terrain", "params": {"height_m": 0.0, "detail_m": 0.0, "edge_rise_m": 0}},
            {"use": "building.plan", "id": "gallerian", "params": {
                "origin": list(ORIGIN), "plinth_m": 0.3,
                "floors": [{"id": "g", "y": 0, "h": G.FLOOR_H}, {"id": "o", "y": UP_Y, "h": UP_H}],
                "wall_t": 0.2, "ext_t": 0.45, "rooms": rooms, "doors": doors, "stairs": STAIRS,
                "wall_mat": {"exterior": "concrete", "interior": "stud"},
                "door_wear": {"fallen": 0.0, "hanging": 0.0, "gone": 0.0}, "door_wear_scale": 0.4,
                "style": {"interior_ambient": 0.14, "room_ambient": 0.28, "window_fill": 0.0, "broken_glass": 0.0,
                          "facade_decay": 0.6, "interior_ambient_color": [0.55, 0.58, 0.62]},
                "shell_data": {"schemes": G.SCHEMES},
                "roof": {"blocks": [{"rect": [-0.5, -12.5, 80.5, 22.5], "pitch": 0.14, "ridge": "x"}]}}},
            {"use": "interior.furnish", "id": "inredning", "params": {
                "building": "gallerian", "keep_clear_m": 0, "min_passage_m": 0, "by_type": {}, "everywhere": everywhere,
                "by_room": by_room}},
        ] + extra_layers}


def main():
    os.makedirs(os.path.join(DEMO, "worlds"), exist_ok=True)
    with open(os.path.join(DEMO, "worlds", "gallerian_ovre.json"), "w") as f:
        json.dump(world(), f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("skrev worlds/gallerian_ovre.json")


# ---------------------------------------------------------------- banorna (SKELETT: röster saknas, texten visas)

def T(text, voice="", s=None, **kw):
    """En replik: texten visas "s" sekunder (hold = s tills rösten finns, sedan väntar steget på rösten)."""
    s = s or max(2.0, len(text) / 14.0)
    d = {"text": text, "s": s, "hold": s}
    if voice:
        d["voice"] = voice
        if os.path.exists(os.path.join(DEMO, "audio", voice + ".wav")):
            d["hold"] = 0.4  # rösten finns: steget väntar på den (inte på textens längd)
    d.update(kw)
    return d


def Z(at, face, path, role="kund", **kw):
    d = {"at": W(*at), "face": W(*face), "path": P(path), "role": role, "time_s": kw.pop("time_s", 8)}
    d.update(kw)
    return d


LENA_LINES = {
    "hit": T("LENA: Men vad fan gör du?!", "b4_lena_traff", 2.0),
    "hit_again": T("LENA: Sluta! SLUTA!", "b4_lena_sluta", 1.8),
    "near": T("LENA: Akta! Du skjuter nästan på mig!", "b4_lena_akta", 2.2),
    "grabbed": T("LENA: Hjälp! Ta bort den, ta bort den!", "b4_lena_hjalp", 2.0, urgent=True),
    "saved": T("LENA: ...Tack. Tack.", "b4_lena_tack", 1.8),
    "lost": {"text": "PILOTEN (radion): Lena? Lena, svara!", "voice": "b4_pilot_lena", "s": 3.0},
}
EMMA_LINES = {
    "hit": T("LENA: Akta henne!", "b4_lena_akta_henne", 1.6),
    "hit_again": T("LENA: EMMA! Sluta skjuta!", "b4_lena_emma_sluta", 1.8),
    "grabbed": T("EMMA: MAMMA! LENA!", "b4_emma_skrik", 1.8, urgent=True),
    "dies": T("LENA: Nej... nej, nej, nej...", "b4_lena_nej", 2.5),
}
MAMMA_LINES = {
    "hit": T("MAMMAN: Aj! Vad gör du?!", "b6_mamma_aj", 1.6),
    "grabbed": T("MAMMAN: Hjälp mig!", "b6_mamma_hjalp", 1.6, urgent=True),
    "dies": T("LENA: Nej...", "b6_lena_nej", 2.0),
}
COMPANION_LINES = {"lena": LENA_LINES, "emma": EMMA_LINES, "mamma": MAMMA_LINES}


def steps4():
    return [
        {"companion": {"id": "lena", "mode": "stay", "at": W(42.8, 20.6), "face": W(44.6, 16.0), "y": OY}},
        {"wait": 0.6},
        # uppför vaktrummets trappa: lopp A (x 47-49,6) mot z-max, vilplanet, lopp B (x 44,4-47) upp mot z-min
        {"go": P([(47.0, 14.6), (48.3, 15.4), (48.3, 20.6), (47.0, 21.1), (45.7, 20.6), (45.7, 15.6), (45.7, 15.0)]),
         "mps": 1.0, "look": W(45.7, 14.0)},
        {"go": P([(45.7, 15.0), (44.2, 15.5)]), "mps": 0.7, "look": W(42.8, 20.6)},
        T("LENA: Men herregud... du kom ju. Jag trodde inte att någon skulle komma.", "b4_lena_hej", 4.0),
        # sidodörren slår i karmen (personalgången bakom), skåpet glider
        {"scare": "knock", "at": W(37.95, 18.0), "y": 1.3, "times": [0.0, 0.25, 0.5, 1.1, 1.3, 1.5, 1.7]},
        {"turn": W(38.2, 18.0), "s": 1.0},
        T("LENA: Nej, nej, nej...", "b4_lena_nejnej", 1.8),
        {"encounter": [Z((36.6, 18.0), (41.6, 17.6), [(38.6, 18.0), (40.6, 17.8)], "personal", start="burst",
                         burst=W(37.95, 18.0), warn=False, time_s=11, target="lena", y=OY)]},
        {"wait": 1.0},
        {"turn": W(42.8, 20.6), "s": 0.8},
        T("LENA: Vi måste ner igen. Genom hela Gallerian, upp för trappan längst bort. Halvvägs tillbaka går en bro "
          "över till parkeringshuset. Där kan de landa, glastaket här bär inte.", "b4_lena_plan", 8.0),
        T("PILOTEN (radion): Uppfattat. Parkeringshusets tak. Vi väntar där.", "b4_pilot_uppfattat", 3.2),
        T("LENA: Flickan... hon sitter kvar där inne. I förrådet vid servicegången.", "b4_lena_flickan", 3.6),
        {"companion": {"id": "lena", "mode": "follow", "gap": 1.5}},
        # ned igen
        {"go": P([(44.2, 15.5), (45.7, 15.0), (45.7, 20.6), (47.0, 21.1), (48.3, 20.6), (48.3, 15.4), (47.0, 14.6),
                  (47.0, 13.0)]), "mps": 0.9, "look": W(44.0, 6.0)},
        # dieseln tar slut: ljusen slocknar, bara nödskyltarna och ficklampan
        {"event": {"lights": "off", "set": "power_out", "sfx": "power_down"}},
        {"wait": 1.5},
        T("LENA: Dieseln... Nu ser jag ingenting längre. Följ de gröna skyltarna.", "b4_lena_diesel", 3.6),
        {"choose": {"left": {"label": "Emma", "branch": "emma"}, "right": {"label": "Vidare", "branch": "vidare"},
                    "voice": "b4_lena_val1", "text": "LENA: Vänster, till flickan. Höger, vidare."}},
        # (båda vägarna möts vid apoteket)
        {"go": P([(47.0, 11.0), (50.6, 9.0), (54.0, 8.6), (57.0, 8.0)]), "look": W(64, 4)},
        {"go": P([(57.0, 8.0), (59.6, 8.0), (62.5, 5.0)]), "look": W(70, 2)},
        {"companion": {"id": "lena", "mode": "lead", "gap": 3.5}},
        T("LENA: Jag hittar här, jag går först.", "b4_lena_forst", 2.2),
        {"go": P([(62.5, 5.0), (64.5, 3.0)]), "look": W(72, 2)},
        {"scare": "knock", "at": W(72.5, -4.0), "y": 1.0, "times": [0.0, 0.4]},
        {"encounter": [Z((73.0, -4.5), (66, 3), [(71.0, -2.0), (68.5, 1.0)], "kund", time_s=8, target="lena")]},
        # pinget bakom oss: apotekets skjutdörr (batteri) går upp igen, något kom efter (zombien öppnar den själv)
        {"encounter": [Z((51.0, 12.5), (64.5, 3), [(53.0, 10.0), (57.0, 8.0), (59.8, 8.0), (62.4, 5.4)], "kund", time_s=11)]},
        {"companion": {"id": "lena", "mode": "follow", "gap": 1.5}},
        {"choose": {"left": {"label": "Matbutiken", "branch": "mat"}, "right": {"label": "Varumottagningen", "branch": "varu"},
                    "voice": "b4_lena_val2", "text": "LENA: Vänster, genom matbutiken. Höger, varumottagningen."}},
        # butikstrappan: den välta hyllan (skjut stolpen)
        {"go": P([(77.0, 12.0), (77.2, 9.4), (77.6, 8.4)]), "mps": 0.8, "look": W(76.6, 5.0)},
        {"block": {"at": W(78.4, 6.9), "r": 1.8, "kinds": ["store_shelf"], "ray_r": 0.6, "hits": 2, "y": 0.9, "hint_s": 7,
                   "hint": T("LENA: Stolpen, den är sprucken. Skjut den!", "b4_lena_stolpen", 2.4)}},
        {"wait": 1.2},
        {"go": P([(77.6, 8.4), (78.3, 6.2), (78.3, -2.2), (77.0, -3.4), (75.7, -2.2), (75.7, 5.6)]), "mps": 0.8, "look": W(75.7, 8.0)},
        {"end": True, "next": True, "text": "LENA: Vänta... hör du? Det är tyst där uppe. För tyst.", "voice": "b4_lena_tyst"},
    ]


def branches4():
    return {
        "emma": [  # tillbaka västerut i mörkret, till förrådet vid servicegången
            {"go": P([(47.0, 13.0), (41.0, 8.0), (35.0, 4.6), (32.6, 4.0)]), "look": W(22, 4)},
            {"encounter": [Z((33.2, -4.8), (34, 4), [(33.8, -1.0), (34.0, 2.4)], "kund", time_s=8, start="feed")]},
            {"go": P([(32.6, 4.0), (31.2, 4.0)]), "mps": 0.8, "look": W(27.5, 4.6)},
            # vid förrådsdörren står en och kliar
            {"encounter": [Z((26.6, 4.3), (28.0, 5.0), [(29.6, 4.0)], "personal", time_s=6, start="stand")]},
            {"go": P([(31.2, 4.0), (29.6, 4.0)]), "mps": 0.7, "look": W(28.0, 5.4)},
            {"companion": {"id": "lena", "mode": "stay", "at": W(27.3, 4.6), "face": W(28.0, 5.3)}},  # vid sidan av dörren, inte framför den
            T("LENA: Emma? Det är Lena, från vaktrummet. Vi ska härifrån nu.", "b4_lena_emma", 3.6),
            {"door_open": W(28.0, 5.0), "s": 1.6, "deg": 70},
            T("EMMA: Mamma sa att hon skulle komma.", "b4_emma_mamma", 3.0),
            T("LENA: Jag vet, gumman. Jag vet. Ta min hand.", "b4_lena_gumman", 3.0),
            {"companion": {"id": "emma", "mode": "follow", "gap": 2.6, "at": W(28.0, 6.2), "face": W(28, 4)}},
            {"companion": {"id": "lena", "mode": "follow", "gap": 1.5}},
            {"go": P([(29.2, 4.0), (32.6, 4.0), (37.0, 6.0), (43.0, 9.5)]), "look": W(47, 10)},
            {"encounter": [Z((47.0, 13.6), (43, 9.5), [(46.0, 11.6)], "kund", time_s=9)]},
            {"go": P([(43.0, 9.5), (47.0, 11.0)]), "look": W(52, 9)},
        ],
        "vidare": [],
        "mat": [  # genom matbutiken: fri sikt mellan hyllorna
            {"go": P([(64.5, 3.0), (64.0, 9.2), (64.0, 12.0), (64.2, 19.0)]), "look": W(70, 19)},
            {"encounter": [Z((69.2, 20.6), (64, 17), [(66.0, 19.8)], "kund", time_s=8)]},
            {"go": P([(64.2, 19.0), (69.0, 19.0), (73.0, 18.0), (77.0, 14.5), (77.0, 12.0)]), "look": W(77, 8)},
        ],
        "varu": [  # varumottagningen: kort, ett blindhörn
            {"go": P([(64.5, 3.0), (71.0, 7.5), (72.0, 9.2), (72.0, 11.5)]), "look": W(72, 20)},
            {"turn": W(76, 13), "s": 0.9},
            {"encounter": [Z((79.0, 13.0), (72, 12), [(74.5, 12.6)], "personal", time_s=5, start="burst", burst=W(78.0, 13.0), warn=True)]},
            {"go": P([(72.0, 11.5), (75.0, 12.5), (77.0, 12.0)]), "look": W(77, 8)},
        ],
    }


# horden på övervåningen: står längs balkongerna; "lure_to" = vid räcket (mot schaktet) när kronan rasat
def _horde():
    pts = [  # (x, z) plan, räcket där den går
        ((33.5, -4.5), (34.5, -2.5)), ((36.5, -3.6), (36.8, -2.4)), ((38.8, -5.0), (38.9, -2.4)), ((43.5, -4.2), (43.2, -2.4)),
        ((45.6, -3.5), (45.4, -2.4)), ((33.0, 0.5), (34.6, 0.8)), ((33.4, 6.0), (34.6, 5.8)), ((47.0, 13.2), (46.5, 11.5)),
        ((34.0, 12.6), (35.5, 11.5)), ((38.0, 13.2), (38.2, 11.5)), ((41.5, 12.4), (41.5, 11.5)), ((45.0, 13.0), (44.6, 11.5)),
        ((33.2, 4.0), (34.6, 4.2)), ((33.6, 8.0), (34.6, 7.6)), ((35.2, 17.0), (35.0, 13.0)), ((36.5, 19.5), (35.1, 13.0)),
    ]
    roles = ["kund", "personal", "kund", "vaktmastare", "kund", "personal", "kund", "larare"]
    return [{"at": W(*a), "face": W(41, 4.5), "lure_to": W(*b), "role": roles[i % len(roles)], "y": OY} for i, (a, b) in enumerate(pts)]


def steps5():
    return [
        {"event": {"lights": "off", "set": "power_out"}},  # (dieseln dog i bana 4)
        {"companion": {"id": "lena", "mode": "follow", "gap": 1.5}},
        {"go": P([(75.7, 6.6), (75.7, 8.0), (73.0, 8.0), (66.0, 7.0), (58.0, 7.0)]), "look": W(50, 7)},
        {"encounter": [Z((52.5, 8.8), (58, 7), [(55.0, 7.6)], "kund", time_s=8)]},
        {"go": P([(58.0, 7.0), (51.0, 7.0), (49.0, 6.4)]), "mps": 0.7, "look": W(44, 4.5)},
        T("LENA: Stanna. ...Vi kommer aldrig förbi alla de där.", "b5_lena_stanna", 3.2),
        {"turn": W(43.6, 3.2), "s": 1.2, "pitch": 4},  # (1/1 kväll: 14° skar bort kronan i nederkanten)
        T("LENA: Ser du den stora takkronan? Skjut den.", "b5_lena_kronan", 2.8),
        {"block": {"at": W(41.0, 4.5), "r": 2.5, "kinds": ["chandelier"], "hits": 2, "y": 1.9, "ray_r": 0.55, "hint_s": 8,
                   "hint": T("LENA: Kronan! Uppe i taket!", "b5_lena_kronan2", 2.0)}},
        {"event": {"sfx": "glass_big", "db": 4.0}},
        {"turn": W(41, 4.5), "s": 1.0, "pitch": -12},
        {"lure": {"s": 3.2}},
        {"wait": 3.0},
        {"turn": W(49, -2), "s": 1.0},
        {"choose": {"left": {"label": "Längs räcket", "branch": "racket"}, "right": {"label": "Personalgången", "branch": "pers"},
                    "voice": "b5_lena_val3", "text": "LENA: Längs räcket, bakom dem. Eller personalgången, det tar längre tid."}},
        # nödutgången: kedjan med hänglåset (höger om dörren, i midjehöjd)
        {"go": P([(41.5, -8.0), (41.0, -8.6)]), "mps": 0.7, "look": W(41.0, -10.0)},
        {"turn": W(41.3, -10.0), "s": 1.0, "pitch": -13},
        {"block": {"at": W(41.72, -9.9), "r": 0.9, "kinds": ["padlock_chain"], "ray_r": 0.35, "hits": 1, "y": 1.0, "hint_s": 7,
                   "hint": T("LENA: Hänglåset! Skjut låset!", "b5_lena_laset", 2.0)}},
        {"door_open": W(41.0, -10.0), "s": 1.4, "deg": 95},
        {"turn": W(41.0, -24.0), "s": 0.8},
        {"go": P([(41.0, -8.6), (41.0, -11.0), (41.0, -17.0)]), "look": W(41, -24)},
        T("PILOTEN (radion): Jag ser er lampa! Fortsätt uppåt.", "b5_pilot_lampa", 2.8, nowait=True),
        {"go": P([(41.0, -17.0), (41.0, -23.2)]), "look": W(41, -25)},
        {"end": True, "next": True, "text": "MAMMAN (långt bort): Emma?... EMMA!", "voice": "b5_mamma_rop"},
    ]


def branches5():
    return {
        "racket": [  # längs norra balkongen, bakom deras ryggar
            T("LENA: Gå. Titta inte på dem.", "b5_lena_ga", 2.0, nowait=True),
            {"go": P([(49.0, 6.4), (49.3, 5.0), (49.3, -1.0), (48.6, -4.8), (44.0, -5.2), (41.6, -5.2)]), "mps": 0.7,
             "look": W(41, -7)},
            {"go": P([(41.6, -5.2), (41.5, -6.6), (41.5, -8.0)]), "mps": 0.8, "look": W(41, -10)},
        ],
        "pers": [  # personalgången: plankdörren i balkongens östra ände
            {"go": P([(49.0, 6.4), (49.3, 5.0), (49.3, -1.0), (48.6, -4.4)]), "mps": 0.8, "look": W(47.2, -7)},
            {"block": {"at": W(48.5, -6.0), "r": 1.2, "kinds": ["plank_door"], "ray_r": 0.5, "hits": 3, "y": 1.2, "hint_s": 7,
                       "hint": T("LENA: Plankorna! Skjut loss dem!", "b5_lena_plankor", 2.0)}},
            {"go": P([(48.6, -4.4), (48.5, -6.8), (48.0, -8.0), (44.0, -8.0)]), "look": W(36, -8)},
            {"encounter": [Z((34.6, -8.6), (44, -8), [(39.5, -8.0)], "kund", time_s=9, start="feed")]},
            {"go": P([(44.0, -8.0), (41.5, -8.0)]), "look": W(41, -10)},
        ],
    }


BRIEF4 = T("LENA (radion): Dörren är öppen. Trappan upp, jag är här uppe. Räck upp handen när du är redo.", "b4_brief", 6.0)
BRIEF5 = T("LENA: Övervåningen. Sist jag såg var de flest där uppe... Räck upp handen när du är redo.", "b5_brief", 6.0)


def level6():
    import mk_phuset
    d = mk_phuset.level6()
    d["companion_lines"] = COMPANION_LINES
    return d


def level4():
    return {"world": "gallerian_ovre.json", "subtitle": "Bana 4: Vaktrummet", "eye_m": 1.65, "time_s": 8, "floors": True, "lives_min": 3,
            "start": W(47.0, 14.6), "steps": steps4(), "branches": branches4(), "companion_lines": COMPANION_LINES,
            "ducks": G.DUCKS, "brief": BRIEF4, "dust": 140}


def level5():
    return {"world": "gallerian_ovre.json", "subtitle": "Bana 5: Övervåningen", "eye_m": 1.65, "time_s": 8, "floors": True, "lives_min": 3,
            "start": W(75.7, 6.6), "start_y": OY, "party": ["lena"], "steps": steps5(), "branches": branches5(), "companion_lines": COMPANION_LINES,
            "horde": _horde(), "brief": BRIEF5, "dust": 140}


if __name__ == "__main__":
    main()
