#!/usr/bin/env python3
"""NATTRONDEN bana 6 (BANA4_6_FORSLAG.md, 1/1 2027): parkeringshuset vid Gallerian. Plan 3 (dit bron leder),
trapphuset och uppfarten till takdäcket, där helikoptern landar på plattan.

    python3 demos/nattronden/tools/mk_phuset.py     skriver worlds/phuset.json

Takdäcket är en våning med 1,1 m höga ytterväggar (bröstvärnet) och inget tak. SKELETT: rummen, bilarna,
rutten och mötena; detaljer sedan.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mk_gallerian as G  # noqa: E402

DEMO = G.DEMO
ORIGIN = (30, 30)
TAK_Y = 3.2
TY = TAK_Y + 0.3  # takdäckets höjd i världen


def W(x, z):
    return [round(x + ORIGIN[0], 2), round(z + ORIGIN[1], 2)]


def P(pts):
    return [W(x, z) for x, z in pts]


# plan 3: ett stort däck (x 0-34, z 0-26); trapphuset i nordvästra hörnet, uppfarten längs östra sidan
ROOMS = [
    ("p3", [7, 0, 34, 26], "Plan 3", "g", "flat"),
    ("p3_v", [0, 8, 7, 26], "Plan 3", "g", "flat"),
    ("trh", [0, 0, 7, 8], "Trapphuset", "g", "flat"),
    ("tak", [7, 0, 34, 26], "Takdäcket", "t", "none"),
    ("tak_v", [0, 8, 7, 26], "Takdäcket", "t", "none"),
    ("trh_t", [0, 0, 7, 8], "Trapphuset", "t", "none"),
]
DOORS = [
    ((16, 26), 1.2, "plain", "open", "g"),     # bron -> plan 3 (man kom in här)
    ((4.5, 8), 1.2, "plain", "shut", "g"),     # plan 3 -> trapphuset
    ((7, 17), 17.4, "none", "gone", "g"),      # plan 3: däcket är ett (ingen vägg mellan delarna)
    # takdäcket är ett däck: bröstvärnen mellan dess delar bort (öppningar över hela väggarna)
    ((3.5, 8), 6.4, "none", "gone", "t"),
    ((7, 4), 7.4, "none", "gone", "t"),
    ((7, 17), 17.4, "none", "gone", "t"),
]
STAIRS = [
    {"id": "trapphuset", "from": "g", "to": "t", "rect": [0.6, 0.6, 6.4, 7.4], "entry": "+z"},
    # uppfarten (väg 15a): längs östra väggen, upp mot norr
    {"id": "uppfarten", "type": "ramp", "from": "g", "to": "t", "w": 4.6, "path": [[30.6, 24.0], [30.6, 6.0]]},
]
# bilarna: [x, z, vridning, färg] (plan 3 och takdäcket)
CARS_P3 = [(9.5, 18.0, 90, "silver"), (9.5, 13.0, 95, "white"), (21.0, 18.5, 268, "dark_blue"), (21.5, 13.0, 272, "red"),
           (13.5, 4.0, 180, "black"), (20.0, 4.2, 176, "silver"), (26.0, 4.4, 182, "white")]
CARS_TAK = [(12.0, 18.0, 90, "white"), (12.3, 12.5, 84, "silver"), (20.0, 20.0, 268, "black"), (24.5, 14.0, 10, "red")]
PAD = (20.0, 6.5)   # plattan (H): takdäckets norra del


def rel(room, x, z):
    r = next((rr for rid, rr, *_ in ROOMS if rid == room))
    return [round((x - r[0]) / (r[2] - r[0]), 3), round((z - r[1]) / (r[3] - r[1]), 3)]


def world():
    lamp = lambda room, x, z, v=1: {"kind": "ceiling_lamp", "at": rel(room, x, z), "place": "ceiling", "variant": v}
    models = ["estate", "sedan", "hatchback", "city", "suv", "van"]
    cnt = [0]

    def car(room, x, z, rot, col):
        cnt[0] += 1
        m = models[(cnt[0] * 5) % len(models)]
        return {"kind": "car", "at": rel(room, x, z), "rot_deg": rot,
                "data": {"color": col, "model": m, "dirty": cnt[0] % 2 == 0, "flat_tires": ["rl"] if cnt[0] % 4 == 1 else []}}
    by_room = {
        "p3": [lamp("p3", 10, 8), lamp("p3", 22, 8), lamp("p3", 10, 20), lamp("p3", 22, 20)]
              + [car("p3", *c) for c in CARS_P3]
              # vägbommen vid uppfartens fot (väg 15a: skjut den)
              + [{"kind": "boom_barrier", "at": rel("p3", 30.6, 23.0), "rot_deg": 0, "data": {"length_m": 4.2}}],
        "trh": [lamp("trh", 3.5, 4, 1)],
        "tak": [car("tak", *c) for c in CARS_TAK],
    }
    try:
        import mk_phuset_decor as D
        for k, v in D.decor(rel).items():
            by_room.setdefault(k, []).extend(v)
        extra_layers = D.layers() if hasattr(D, "layers") else []
    except ImportError:
        extra_layers = []
    # Gallret hänger framför trapphusdörren på däckets sida (väg 15b).
    by_room.setdefault("p3_v", []).append(
        {"kind": "vent_grate", "at": rel("p3_v", 4.3, 8.25), "data": {"y_off": 1.9}})
    rooms = [{"id": rid, "floor": fl, "rect": r, "type": "corridor", "scheme": "kaj", "decay": 0.5, "name": nm,
              "windows": "none", "ceiling": ce} for rid, r, nm, fl, ce in ROOMS]
    doors = [{"floor": fl, "at": list(at), "w": w, "type": ty, "state": st} for at, w, ty, st, fl in DOORS]
    return {
        "schema_version": 3, "world_id": "nattronden_phuset", "title": "NATTRONDEN: Parkeringshuset",
        "seed": "0x6a13", "size_m": 100, "margin_m": 20, "environment": "park", "season": "autumn", "time_of_day": "night",
        "soundscape": "abandoned_school",
        "layers": [
            {"use": "terrain.heightfield", "id": "terrain", "params": {"height_m": 0.0, "detail_m": 0.0, "edge_rise_m": 0}},
            {"use": "building.plan", "id": "phuset", "params": {
                "origin": list(ORIGIN), "plinth_m": 0.3,
                "floors": [{"id": "g", "y": 0, "h": TAK_Y}, {"id": "t", "y": TAK_Y, "h": 1.1}],
                "wall_t": 0.25, "ext_t": 0.35, "rooms": rooms, "doors": doors, "stairs": STAIRS,
                "wall_mat": {"exterior": "concrete", "interior": "concrete"},
                "door_wear": {"fallen": 0.0, "hanging": 0.0, "gone": 0.0}, "door_wear_scale": 0.5,
                "style": {"interior_ambient": 0.12, "room_ambient": 0.22, "window_fill": 0.0, "broken_glass": 0.0,
                          "facade_decay": 0.6, "interior_ambient_color": [0.55, 0.58, 0.62]},
                "shell_data": {"schemes": G.SCHEMES}, "roof": {}}},
            {"use": "interior.furnish", "id": "inredning", "params": {
                "building": "phuset", "keep_clear_m": 0, "min_passage_m": 0, "by_type": {}, "everywhere": [],
                "by_room": by_room}},
        ] + extra_layers}


def main():
    os.makedirs(os.path.join(DEMO, "worlds"), exist_ok=True)
    with open(os.path.join(DEMO, "worlds", "phuset.json"), "w") as f:
        json.dump(world(), f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("skrev worlds/phuset.json")


# ---------------------------------------------------------------- bana 6 (SKELETT: röster saknas, texten visas)

def T(text, voice="", s=None, **kw):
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


def H(t, x, y, z, yaw=0.0, bank=0.0):
    w = W(x, z)
    return [t, w[0], y, w[1], yaw, bank]


MAMMA_AT = (24.6, 16.2)


def steps6():
    return [
        {"go": P([(16.0, 25.0), (16.0, 22.5)]), "mps": 0.8, "look": W(*MAMMA_AT)},
        # mamman ropar någonstans på planet (hon hittas bara vid uppfarten, väg 15a)
        T("MAMMAN (långt bort): Emma? ...Är det någon där?", "b6_mamma_rop2", 2.8, nowait=True),
        T("LENA: Kom. Upp till taket, nu.", "b6_lena_upp", 2.2),
        {"choose": {"left": {"label": "Uppfarten", "branch": "uppfarten"}, "right": {"label": "Trapphuset", "branch": "trapphuset"},
                    "voice": "b6_lena_val4", "text": "LENA: Uppfarten, där ser vi dem. Eller trapphuset, det är trångt."}},
        # takdäcket: helikoptern över huset
        {"heli": {"heli": [H(0, 60, 40, -30, 220, 10), H(10, 30, 26, -4, 200, 8), H(18, 20, 20, 6.5, 180, 0),
                           H(90, 20, 20, 6.5, 180, 0)], "land": W(*PAD)}},
        T("PILOTEN (radion): Få undan dem vid plattan så går jag ner.", "b6_pilot_plattan", 3.2),
        {"choose": {"left": {"label": "Mellan bilarna", "branch": "bilarna"}, "right": {"label": "Rakt över", "branch": "rakt"},
                    "voice": "b6_lena_val5", "text": "LENA: Mellan bilarna. Eller rakt över, fort."}},
        # plattan: strålkastaren hittar dem en i taget
        {"go": P([(16.0, 9.5), (17.5, 8.8)]), "mps": 0.7, "look": W(*PAD)},
        {"encounter": [Z((22.5, 1.2), PAD, [(21.0, 4.2)], "kund", time_s=8, y=TY),
                       Z((13.0, 2.2), PAD, [(16.5, 5.6)], "personal", time_s=8, y=TY),
                       Z((24.5, 12.5), PAD, [(21.5, 8.6)], "kund", time_s=8, y=TY)]},
        # en bakifrån, mot Lena
        {"encounter": [Z((9.5, 21.5), (17, 9), [(13.0, 14.0)], "kund", time_s=9, target="lena", y=TY)]},
        T("PILOTEN (radion): Fritt! Jag går ner!", "b6_pilot_fritt", 2.0),
        {"heli": {"heli": [H(0, 20, 20, 6.5, 180, 0), H(6, 20, 9, 6.5, 180, 0), H(10, 20, TY + 1.5, 6.5, 180, 0),
                           H(60, 20, TY + 1.5, 6.5, 180, 0)], "land": W(*PAD), "wait": False}},
        {"wait": 9.0},
        {"companion": {"id": "lena", "mode": "lead", "gap": 2.0}},
        {"go": P([(17.5, 8.8), (19.0, 8.4), (19.7, 7.5)]), "mps": 0.9, "look": W(21.5, 6.5)},
        T("PILOTEN (radion): In, in, in!", "b6_pilot_in", 2.0),
        # slutet efter vilka som kom fram (förslaget: en tom plats där någon skulle ha suttit)
        {"ending": {
            "alla": T("EMMA: Mamma.", "b6_emma_slut", 1.6),
            "emma": T("EMMA: Såg du mamma?", "b6_emma_sag", 2.0),
            "mamma": T("MAMMAN: Vänta... vi kan inte... Emma!", "b6_mamma_vanta", 3.0),
            "ingen": T("LENA: Det var de som fanns kvar.", "b6_lena_kvar", 2.6)}},
        # outrot: helikoptern lyfter, sedd av en zombie som ligger kvar på taket (i ögonhöjd med asfalten)
        {"heli": {"heli": [H(0, 20, TY + 1.5, 6.5, 180, 0), H(3, 20, TY + 1.7, 6.5, 182, 0), H(7, 20, TY + 6, 6.0, 190, 3),
                           H(12, 15, 16, -4, 215, -9), H(20, 2, 30, -28, 235, -12), H(30, -20, 45, -60, 240, -10)],
                  "land": W(*PAD)}},
        {"wait": 2.2},
        {"view": {"at": W(25.5, 10.5), "y": 0.22, "roll": 16}, "s": 11},
        {"end": True, "victory": True},
    ]


def branches6():
    return {
        "uppfarten": [  # mamman bakom en bil, sedan vägbommen vid uppfartens fot (skjut den), sedan uppför
            {"go": P([(16.0, 22.5), (19.0, 22.0)]), "mps": 0.8, "look": W(*MAMMA_AT)},
            {"companion": {"id": "mamma", "mode": "stay", "at": W(*MAMMA_AT), "face": W(16, 22)}},
            {"wait": 0.5},
            # (förslaget, punkt 14: Emma känner igen henne; utan Emma frågar hon efter henne)
            T("MAMMAN: Är det... Emma? EMMA!", "b6_mamma_emma", 2.6,
              alt=[{"noflag": "with_emma", "text": "MAMMAN: Har ni sett en liten flicka? Emma... hon är nio år.",
                                                            "voice": "b6_mamma_sett", "s": 3.6, "hold": 3.6}]),
            T("EMMA: Det är mamma!", "b6_emma_mamma", 2.0, alt=[{"noflag": "with_emma", "skip": True}]),
            # en reser sig ur baksätet på bilen bredvid henne
            {"encounter": [Z((20.3, 20.4), MAMMA_AT, [(22.8, 18.6)], "kund", time_s=7, target="mamma", start="stand")]},
            {"companion": {"id": "mamma", "mode": "follow", "gap": 3.6}},
            {"go": P([(19.0, 22.0), (22.0, 23.8), (27.0, 24.2)]), "look": W(31, 21)},
            {"block": {"at": W(30.6, 23.0), "r": 2.4, "kinds": ["boom_barrier"], "ray_r": 0.45, "hits": 3, "y": 1.0, "hint_s": 7,
                       "hint": T("LENA: Bommen! Skjut sönder den!", "b6_lena_bommen", 2.0)}},
            {"go": P([(27.0, 24.2), (30.6, 24.6), (30.6, 21.0)]), "mps": 0.8, "look": W(30.6, 8)},
            {"encounter": [Z((30.6, 7.0), (30.6, 20), [(30.6, 14.0)], "kund", time_s=9, y=TY)]},
            {"go": P([(30.6, 21.0), (30.6, 6.0), (30.0, 3.0), (26.0, 3.6), (16.0, 12.0)]), "mps": 0.9, "look": W(*PAD)},
        ],
        "trapphuset": [  # gallret hänger i en skruv framför trapphusdörren
            {"go": P([(16.0, 22.5), (11.5, 15.5), (5.6, 10.0)]), "look": W(5.8, 7.0)},
            {"turn": W(5.0, 7.0), "s": 1.0, "pitch": 7},
            {"block": {"at": W(4.3, 8.25), "r": 1.0, "kinds": ["vent_grate"], "ray_r": 0.4, "hits": 2, "y": 1.9, "hint_s": 7,
                       "hint": T("LENA: Gallret, det hänger i en skruv. Skjut det!", "b6_lena_gallret", 2.6)}},
            {"door_open": W(4.5, 8.0), "s": 1.4, "deg": 95},
            {"turn": W(4.95, 6.8), "s": 0.6},
            {"go": P([(5.6, 10.0), (4.95, 8.4), (4.95, 6.8), (4.95, 2.0), (3.5, 1.2), (2.05, 2.0), (2.05, 7.2), (2.6, 9.6),
                      (8.0, 12.5)]), "mps": 0.85, "look": W(16, 12)},
            {"encounter": [Z((3.6, 22.5), (8, 12.5), [(5.0, 17.0), (7.0, 14.4)], "kund", time_s=8, y=TY)]},
            {"go": P([(8.0, 12.5), (16.0, 12.0)]), "look": W(*PAD)},
        ],
        "bilarna": [  # mellan bilarna: en krälar fram under en bil
            {"go": P([(16.0, 12.0), (16.2, 15.5), (17.0, 11.0)]), "look": W(20, 6)},
            {"encounter": [Z((21.0, 18.0), (16.5, 12), [(18.0, 13.0)], "kund", time_s=10, start="crawl", y=TY)]},
            {"go": P([(17.0, 11.0), (16.0, 9.5)]), "look": W(*PAD)},
        ],
        "rakt": [  # rakt över: öppet, de kommer från två håll
            {"go": P([(16.0, 12.0), (16.0, 9.5)]), "mps": 1.0, "look": W(*PAD)},
            {"encounter": [Z((27.0, 19.5), (16, 10), [(27.0, 12.0), (21.5, 11.0)], "kund", time_s=9, y=TY),
                           Z((9.0, 2.5), (16, 10), [(13.0, 7.0)], "personal", time_s=8, y=TY)]},
        ],
    }


BRIEF6 = T("LENA: Parkeringshuset. Taket är två våningar upp... Räck upp handen när du är redo.", "b6_brief", 5.0)


def level6():
    return {"world": "phuset.json", "subtitle": "Bana 6: Parkeringshuset", "eye_m": 1.65, "time_s": 8, "floors": True, "lives_min": 3,
            "start": W(16.0, 25.0), "party": ["lena"], "steps": steps6(), "branches": branches6(), "brief": BRIEF6, "dust": 60}


if __name__ == "__main__":
    main()
