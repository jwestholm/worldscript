#!/usr/bin/env python3
"""NATTRONDEN bana 4-5: dekoren i Gallerian (den nya flygeln, övervåningen, vaktrummet, bron).

mk_gallerian2.py world() hämtar decor(rel) och lägger den till det som spelar med. Inget här står i rutten
(kameran, Lena) eller vid mötena och vägspärrarna: kontrollera med

    python3 demos/nattronden/tools/mk_gallerian2_decor.py      (skriver ut allt som står för nära)

Två månader efter utbrottet, natt, strömmen borta: stängda butiker med gallret nere, serveringens bord och
brickor som lämnades, matbutiken plundrad, Lenas läger i vaktrummet (madrassen, skärmarna, streck på väggen),
ett läger i personalgången, nödutgångsskyltar (gröna, på batteri: "följ de gröna skyltarna") längs vägen ut.
Klotter sitter på väggytan (place "ceiling" så att möbleraren inte flyttar ut det från väggen: y_off = höjden).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)


def _rects():
    import mk_gallerian2 as G2
    return {rid: rr for rid, rr, *_ in G2.ROOMS + G2.UPPER}


def decor(rel):
    R = _rects()

    def it(room, kind, x, z, rot=0, v=None, **kw):
        d = {"kind": kind, "at": rel(room, x, z), "rot_deg": rot}
        if v is not None:
            d["variant"] = v
        d.update(kw)
        return d

    def on(room, kind, x, z, y, rot=0, v=None, **data):
        """Något som står på ett bord eller en bänk (y = höjden)."""
        return it(room, kind, x, z, rot, v, data={"y_off": y, **data})

    def front(room, x, z, rot, w, sign, color, v=2):
        """Butik med gallret nere (eller krossad) mot väggen: skylten ovanför, släckt."""
        return it(room, "shop_front", x, z, rot, v, data={"w": w, "sign": sign, "color": color, "lit": False})

    def exit_(room, x, z, rot, v=2):
        return it(room, "exit_sign", x, z, rot, v, place="wall", over_door=True)

    def wall(room, side, t, y, text, style="graffiti_style.message", size=0.25, pal=0, seed=1, slant=0.0, op=0.9):
        """Klotter på väggytan: side n/s/w/e = rummets vägg (min z, max z, min x, max x), t = läget längs den."""
        r = R[room]
        off = 0.16   # från väggens mitt: innanför både de tunna (0,2) och de tjocka ytterväggarna (0,45)
        x, z, rot = {"n": (t, r[1] + off, 0), "s": (t, r[3] - off, 180), "w": (r[0] + off, t, 90),
                     "e": (r[2] - off, t, -90)}[side]
        return it(room, "graffiti", x, z, rot, place="ceiling",
                  data={"y_off": y, "text": text, "style_id": style, "size": size, "palette": pal, "seed": seed,
                        "slant": slant, "opacity": op})

    cam = lambda room, x, z, rot, pan=0: it(room, "security_camera", x, z, rot, 0, place="ceiling", data={"pan_deg": pan})
    peel = lambda n: {"kind": "ceiling_peel", "count": n, "place": "ceiling_scatter", "variants": 6}
    tiles = lambda n: {"kind": "ceiling_tile", "count": n, "place": "ceiling_scatter", "variants": 4}
    shelf = lambda room, x, z, v, rot=0, double=True: it(room, "store_shelf", x, z, rot, v, data={"double": double})
    box = lambda room, x, z, v, rot=0: it(room, "cardboard_box", x, z, rot, v)
    pallet = lambda room, x, z, v, rot=0: it(room, "pallet", x, z, rot, v)
    chair = lambda room, x, z, rot, v=0: it(room, "chair", x, z, rot, v)
    table = lambda room, x, z, rot, v=0: it(room, "table", x, z, rot, v)
    tray = lambda room, x, z, rot, v, y=0.0: on(room, "canteen_tray", x, z, y, rot, v)
    can = lambda room, x, z, v, rot=0: it(room, "tin_can", x, z, rot, v)
    plant = lambda room, x, z, v=3, wilt=0.95: it(room, "potted_plant", x, z, 0, v, data={"wilt": wilt})
    bench = lambda room, x, z, rot, color="brown": it(room, "bench", x, z, rot, data={"color": color})

    out = {}

    # ------------------------------------------------------------------ bottenvåningen, den nya flygeln
    # Serveringen: tre matställen med gallret nere längs norra väggen (disken framför), borden som lämnades
    serv = [
        front("serv", 61.5, -6.0, 0, 3.0, "KEBAB & GRILL", [0.9, 0.35, 0.1]),
        front("serv", 65.5, -6.0, 0, 3.0, "THAIKÖKET", [0.85, 0.75, 0.2], v=1),
        front("serv", 69.5, -6.0, 0, 3.0, "KAFÉ KANELEN", [0.75, 0.45, 0.25]),
    ]
    for x0, n, col in ((60.3, 4, "grey"), (64.3, 4, "black"), (68.3, 4, "oak")):
        for i in range(n):
            serv.append(it("serv", "kitchen_unit", x0 + 0.6 * i + 0.3, -5.45, 0, (0, 1, 0, 2)[i],
                           data={"width_m": 0.6, "color": col, "counter": "grey_stone" if col != "oak" else "black_stone"}))
    serv += [
        on("serv", "kitchen_appliance", 61.3, -5.55, 0.9, 0, 0), on("serv", "kitchen_appliance", 69.0, -5.55, 0.9, 10, 3),
        on("serv", "kitchen_appliance", 70.2, -5.6, 0.9, -8, 8), on("serv", "kitchen_appliance", 65.0, -5.55, 0.9, 0, 5),
        # borden: några stående med brickorna kvar, några välta, stolarna huller om buller
        table("serv", 60.6, -3.2, 0), chair("serv", 60.0, -2.5, 160), chair("serv", 61.3, -2.4, 200, 1),
        chair("serv", 61.0, -4.0, 20), tray("serv", 60.4, -3.2, 10, 0, 0.75), tray("serv", 61.0, -3.1, -20, 2, 0.75),
        table("serv", 64.0, -2.6, 35, 1), chair("serv", 63.1, -1.6, 110, 1), chair("serv", 64.9, -1.4, 250, 2),
        tray("serv", 63.6, -1.2, 40, 3), tray("serv", 62.2, -0.8, 120, 1),
        table("serv", 69.6, 4.4, 10), chair("serv", 68.8, 3.6, 60), chair("serv", 70.4, 3.6, 20, 1),
        tray("serv", 69.4, 4.5, 80, 0, 0.75), tray("serv", 69.9, 4.3, 0, 1, 0.75),
        table("serv", 72.6, 2.8, 80, 1), chair("serv", 73.2, 4.2, 300, 1),
        # fler bord i norra halvan (rutten går i den södra)
        table("serv", 63.3, -4.0, 0), chair("serv", 62.7, -3.3, 170), chair("serv", 63.9, -3.2, 200, 0),
        tray("serv", 63.1, -4.0, 0, 1, 0.75),
        table("serv", 60.3, -0.6, 90), chair("serv", 59.6, -1.3, 70, 1), chair("serv", 61.1, 0.2, 260),
        table("serv", 62.9, -0.3, 15, 1), chair("serv", 62.3, 0.6, 40, 2),
        table("serv", 66.0, 0.2, 100), chair("serv", 66.7, -0.5, 280), chair("serv", 65.3, 1.0, 120, 1),
        tray("serv", 66.0, 0.0, 190, 2, 0.75), tray("serv", 66.1, 0.5, 30, 0, 0.75),
        table("serv", 68.6, -3.9, 0, 0), chair("serv", 68.0, -3.2, 180), chair("serv", 69.3, -3.0, 160, 2),
        table("serv", 67.6, 8.7, 10), chair("serv", 66.9, 9.4, 160), chair("serv", 68.3, 8.0, 330, 1),
        tray("serv", 67.6, 8.7, 50, 1, 0.75),
        plant("serv", 64.8, -1.4, 0, 0.9), plant("serv", 59.0, 6.5, 3),
        table("serv", 60.4, 4.2, 95, 0), chair("serv", 59.4, 4.4, 80), tray("serv", 60.5, 4.0, 100, 2, 0.75),
        bench("serv", 58.45, -4.6, 90), plant("serv", 73.5, -1.2, 3), plant("serv", 73.5, 9.35, 0, 0.9),
        can("serv", 67.9, -3.8, 1, 40), can("serv", 62.9, 0.2, 1), tray("serv", 67.5, 2.6, 200, 3),
        it("serv", "papers", 66.5, -4.0, 0, 1), it("serv", "debris", 71.4, 0.4, 0, 2),
        it("serv", "ceiling_wires", 60.6, -1.0, 0, 2, place="ceiling"),
        cam("serv", 73.8, 9.8, 180), peel([2, 4]),
        exit_("serv", 72.0, 9.95, 180),
        wall("serv", "e", 5.0, 1.5, "STÄNGT", "graffiti_style.message", 0.3, 1, 3, -0.05),
    ]
    out["serv"] = serv

    # Matbutiken: plundrad, hyllrader vid väggarna, varor och burkar på golvet
    mat = [shelf("mat", x, 13.0, (2, 0)[i % 2]) for i, x in enumerate([60.6, 61.85])]
    mat += [shelf("mat", x, 19.3, (1, 2)[i % 2]) for i, x in enumerate([60.6, 61.85])]
    mat += [shelf("mat", 58.35, z, (2, 1, 2, 0, 2)[i], 90, False) for i, z in enumerate([11.2, 14.6, 15.85, 17.7, 20.9])]
    mat += [shelf("mat", x, 21.65, (0, 2, 1, 2, 2)[i], 180, False) for i, x in enumerate([59.6, 60.85, 62.1, 65.7, 66.95])]
    mat += [shelf("mat", 69.65, z, (2, 0)[i], -90, False) for i, z in enumerate([11.0, 16.3])]
    mat += [
        can("mat", 62.9, 15.2, 3, 30), can("mat", 63.0, 16.9, 1), can("mat", 62.8, 17.3, 3, 110), can("mat", 59.4, 16.5, 1, 70),
        can("mat", 65.5, 14.9, 3, 200), can("mat", 59.3, 12.0, 4), can("mat", 66.2, 20.6, 3, 15),
        box("mat", 59.3, 18.0, 3, 20), box("mat", 67.2, 20.5, 2, -15), box("mat", 62.5, 10.9, 0, 5),
        it("mat", "papers", 60.5, 17.6, 0, 2), it("mat", "debris", 67.8, 11.2, 0, 3),
        tiles([1, 3]), peel([0, 2]), cam("mat", 58.2, 21.8, 90),
        exit_("mat", 69.95, 19.0, -90),
        wall("mat", "n", 60.5, 2.2, "ALLT ÄR TAGET", "graffiti_style.message", 0.22, 0, 7, 0.04),
    ]
    out["mat"] = mat

    # Varumottagningen: pallar och kartonger längs väggarna, rörgatan i taket
    out["varu"] = [
        pallet("varu", 71.0, 15.6, 3, 90), pallet("varu", 71.0, 21.0, 1, 90), pallet("varu", 74.6, 21.3, 2, 3),
        pallet("varu", 76.2, 21.3, 0, -4), pallet("varu", 79.25, 16.2, 2, 90),
        shelf("varu", 79.7, 18.9, 0, -90, False),
        box("varu", 73.4, 20.2, 0, 25), box("varu", 77.6, 20.0, 3, -10), box("varu", 71.6, 16.7, 1, 60),
        box("varu", 74.6, 21.3, 0, 8), box("varu", 75.8, 20.3, 2, 40),
        it("varu", "fuse_box", 74.0, 21.85, 180), it("varu", "wall_conduit", 76.0, 21.95, 180, 1),
        it("varu", "pipe_run", 70.5, 21.2, 0, place="ceiling", data={"length_m": 9.0}),
        it("varu", "debris", 77.6, 17.9, 0, 0), it("varu", "papers", 78.0, 17.6, 0, 3),
        cam("varu", 79.8, 21.8, 180), peel([1, 2]),
        exit_("varu", 77.0, 10.05, 0),
        wall("varu", "w", 14.5, 1.3, "SPRING", "graffiti_style.blood", 0.3, 0, 5, 0.08),
    ]
    # butikstrappans fot, förrådet (Emmas gömställe: madrassen, burkarna, teckningarna), trapphuset
    out["btrapp"] = [box("btrapp", 74.75, 9.3, 3, 15), box("btrapp", 74.8, 8.5, 0, -20), it("btrapp", "papers", 75.0, 7.4, 0, 1)]
    out["forrad"] = [
        it("forrad", "mattress", 29.45, 6.9, 0, 1), box("forrad", 26.5, 7.5, 0, 10), box("forrad", 26.5, 6.6, 2, -5),
        box("forrad", 27.2, 7.6, 3, 80), can("forrad", 28.9, 7.7, 1), can("forrad", 29.5, 5.45, 3, 40), can("forrad", 26.5, 5.9, 1, 120),
        tray("forrad", 28.5, 7.55, 20, 2), it("forrad", "papers", 27.4, 6.6, 0, 0), tiles([0, 1]),
    ]
    # apoteket (bana 3:s rum): skylten över dörren till serveringen, den första man ser när ljuset gått
    out["apotek"] = [exit_("apotek", 57.95, 8.0, -90)]

    # ------------------------------------------------------------------ övervåningen
    # Vaktrummet: Lenas läger. Skärmväggen (släckt) bakom henne, skrivbordet, madrassen, streck på väggen
    vakt = [
        table("vakt", 40.0, 21.35, 180),
        chair("vakt", 40.1, 20.5, 0),
        on("vakt", "home_electronics", 39.6, 21.45, 0.75, 180, 3, on=False),
        on("vakt", "home_electronics", 40.55, 21.55, 0.75, 170, 5),
        on("vakt", "kitchen_appliance", 40.95, 21.5, 0.75, 190, 3),
        it("vakt", "mattress", 40.2, 14.75, 90, 1),
        box("vakt", 42.6, 14.45, 0, 5), box("vakt", 42.5, 14.5, 2, 30),
        can("vakt", 41.5, 14.5, 3), can("vakt", 41.7, 15.0, 1, 30), can("vakt", 39.1, 15.6, 1, 80),
        tray("vakt", 41.3, 15.5, 30, 2), it("vakt", "papers", 41.4, 19.6, 0, 3),
        it("vakt", "wall_phone", 38.1, 15.6, 90, place="wall"),
        it("vakt", "picture", 38.1, 20.9, 90, 8, data={"hang_y": 1.6, "subject": 11}),
    ]
    for j, (x, y) in enumerate([(39.2, 1.35), (40.35, 1.35), (39.2, 1.95), (40.35, 1.95)]):
        vakt.append(it("vakt", "home_tv", x, 21.85, 180, 2, place="wall", data={"hang_y": y, "on": False}))
    for j, y in enumerate([1.15, 0.98, 0.81, 0.64]):
        vakt.append(wall("vakt", "n", 40.3, y, "IIII IIII IIII IIII" if j < 3 else "IIII IIII I", "graffiti_style.scratch",
                         0.09, 0, 11 + j, 0.0, 0.8))
    out["vakt"] = vakt

    # personalgången: låsta skåp, ett läger längst in i väster (madrassen, det välta bordet), rörgatan
    out["pers"] = [
        *[it("pers", "locker", x, -9.7, 0, i % 2) for i, x in enumerate([32.6, 33.2, 33.8, 34.4, 35.0])],
        *[it("pers", "locker", x, -9.7, 0, (i + 1) % 2) for i, x in enumerate([])],
        it("pers", "mattress", 35.6, -6.55, 90, 0), pallet("pers", 32.7, -7.0, 1, 90),
        table("pers", 37.6, -7.6, 30, 1), chair("pers", 36.8, -8.6, 140, 2), chair("pers", 38.6, -8.4, 60, 1),
        box("pers", 33.6, -6.5, 0, 0), box("pers", 37.9, -6.45, 3, 12), can("pers", 34.6, -7.6, 1), can("pers", 36.6, -7.2, 3, 60),
        it("pers", "wheelchair", 38.6, -9.35, 20, 0),
        it("pers", "fuse_box", 43.0, -6.15, 180), it("pers", "wall_conduit", 45.0, -9.93, 0, 2), it("pers", "wall_phone", 39.1, -9.95, 0, place="wall"),
        it("pers", "pipe_run", 32.3, -9.5, 0, place="ceiling", data={"length_m": 17.4}),
        it("pers", "papers", 35.5, -8.2, 0, 2), it("pers", "debris", 36.0, -9.2, 0, 1),
        peel([1, 3]), cam("pers", 49.8, -9.8, -90, -45),
        exit_("pers", 41.0, -9.95, 0),
        wall("pers", "s", 45.8, 1.45, "STÄNG DÖRRARNA", "graffiti_style.message", 0.17, 2, 4, -0.04),
        wall("pers", "n", 37.0, 1.5, "DE HÖR ER", "graffiti_style.blood", 0.26, 0, 9, 0.05),
    ]

    # balkongerna runt ljusschaktet: butiker med gallret nere (skyltarna släckta), en bänk och krukväxter
    out["bal_n"] = [
        front("bal_n", 35.1, -6.0, 0, 3.0, "BOKHANDELN", [0.2, 0.45, 0.75]),
        front("bal_n", 44.6, -6.0, 0, 3.0, "OPTIKERN", [0.85, 0.85, 0.85]),
        exit_("bal_n", 41.0, -5.95, 0),
    ]
    out["bal_s"] = [
        front("bal_s", 39.8, 14.0, 180, 3.0, "LEKSAKSLÅDAN", [0.95, 0.3, 0.3]),
        front("bal_s", 43.6, 14.0, 180, 3.0, "GULDSMEDEN", [0.9, 0.75, 0.3]),
        wall("bal_s", "s", 47.6, 2.2, "HJÄLP", "graffiti_style.message_roller", 0.4, 0, 6, -0.05),
    ]
    out["bal_v"] = [
        front("bal_v", 32.0, 1.3, 90, 3.0, "BLOMSTERHÖRNAN", [0.35, 0.75, 0.35]),
        front("bal_v", 32.0, 7.7, 90, 3.0, "FRISÖR SAX & KAM", [0.8, 0.5, 0.8]),
    ]
    out["bal_o"] = [bench("bal_o", 47.6, 2.2, 90), plant("bal_o", 47.5, 5.6, 0, 0.9), plant("bal_o", 47.5, -1.3, 3)]

    # övre gången: butikerna längs båda väggarna, bänkar och vissna växter, en omkullvält skyltdocka
    out["ovre"] = [
        front("ovre", 53.6, 4.0, 0, 3.0, "ELEKTROHUSET", [0.2, 0.6, 0.9]),
        front("ovre", 57.6, 4.0, 0, 3.0, "KLOCKMAKARN", [0.85, 0.8, 0.6], v=1),
        front("ovre", 65.0, 4.0, 0, 3.0, "SPORT & FRITID", [0.9, 0.25, 0.2]),
        front("ovre", 69.0, 4.0, 0, 3.0, "PARFYMERIET", [0.85, 0.55, 0.7]),
        front("ovre", 55.5, 10.0, 180, 3.0, "LEKOTEKET", [0.3, 0.7, 0.9]),
        front("ovre", 59.5, 10.0, 180, 3.0, "MODE MARIA", [0.9, 0.9, 0.85], v=1),
        front("ovre", 63.5, 10.0, 180, 3.0, "HEMTEX-HÖRNAN", [0.6, 0.4, 0.3]),
        front("ovre", 67.5, 10.0, 180, 3.0, "FOTO-BLIXTEN", [0.95, 0.8, 0.2]),
        front("ovre", 71.5, 10.0, 180, 3.0, "SKOMAKARN", [0.6, 0.6, 0.6]),
        bench("ovre", 61.3, 4.5, 0), plant("ovre", 60.0, 4.45, 0, 0.9), plant("ovre", 62.6, 4.45, 3),
        bench("ovre", 61.6, 9.5, 180, "grey"),
        it("ovre", "mannequin", 59.2, 9.3, 80, 3), it("ovre", "mannequin", 58.4, 9.5, 190, 2, data={"grey": True}),
        it("ovre", "wheelchair", 70.6, 9.3, 200, 1),
        box("ovre", 66.2, 4.55, 3, 10), can("ovre", 64.0, 9.4, 1), it("ovre", "papers", 67.0, 5.0, 0, 1),
        it("ovre", "papers", 56.9, 9.2, 0, 2),
        cam("ovre", 73.8, 4.2, -90), peel([2, 4]),
        it("ovre", "ceiling_wires", 62.0, 5.0, 0, 4, place="ceiling"),
        exit_("ovre", 50.05, 7.0, 90),
        wall("ovre", "w", 4.85, 1.55, "BRON ÄR LÅST", "graffiti_style.message", 0.13, 1, 8, 0.03),
    ]
    out["btr_o"] = [box("btr_o", 79.3, 9.35, 2, 20), box("btr_o", 79.35, 8.6, 0, -8), exit_("btr_o", 74.05, 8.0, 90)]
    out["pers_s"] = [box("pers_s", 32.7, 21.3, 0, 5), it("pers_s", "wheelchair", 33.0, 15.3, 60, 1)]

    # bron: en bänk, skräp, skylten över dörren till parkeringshuset
    out["bro"] = [
        bench("bro", 39.5, -14.5, 90, "grey"), plant("bro", 42.6, -12.2, 3), plant("bro", 39.45, -19.8, 0, 0.9),
        it("bro", "papers", 42.2, -18.6, 0, 0), it("bro", "litter", 39.6, -21.6, 0, 1), can("bro", 42.5, -16.0, 1, 40),
        peel([1, 3]),
        exit_("bro", 41.0, -23.95, 0),
        wall("bro", "e", -15.5, 1.5, "P-HUSET →", "graffiti_style.message", 0.24, 0, 10, 0.02),
    ]
    return out


def layers():
    return []


# ------------------------------------------------------------------ kontroll: inget i rutten eller vid mötena

FLAT = {"papers", "litter", "graffiti", "exit_sign", "shop_front", "picture", "wall_phone", "wall_conduit", "home_tv"}


def check():
    import json
    import mk_gallerian2 as G2
    R = _rects()
    up = {rid for rid, *_ in G2.UPPER}
    kinds = os.path.join(HERE, "..", "..", "..", "content", "kinds")
    o = G2.ORIGIN
    un = lambda p: (p[0] - o[0], p[1] - o[1])
    segs = {"g": [], "o": []}
    pts = {"g": [], "o": []}

    def walk(steps, floor):
        last = None
        for s in steps:
            fl = floor
            if "go" in s:
                ps = [un(p) for p in s["go"]]
                for a, b in zip(ps, ps[1:]):
                    f = fl
                    if floor == "g" and 44 <= a[0] <= 50 and 14 <= a[1] <= 22:
                        f = "go"
                    for ff in f:
                        segs[ff].append((a, b))
            for e in s.get("encounter", []):
                f = "o" if e.get("y") else fl
                for p in [e["at"]] + e["path"] + ([e["burst"]] if "burst" in e else []):
                    pts[f].append((un(p), 1.5, "möte"))
            if "block" in s:
                pts[fl].append((un(s["block"]["at"]), 1.5, "spärr"))
            if "companion" in s and "at" in s["companion"]:
                f = "o" if s["companion"].get("y") else fl
                pts[f].append((un(s["companion"]["at"]), 1.0, "följeslagare"))
            if "door_open" in s:
                pts[fl].append((un(s["door_open"]), 1.2, "dörr"))

    walk(G2.steps4(), "g")
    for b in G2.branches4().values():
        walk(b, "g")
    walk(G2.steps5(), "o")
    for b in G2.branches5().values():
        walk(b, "o")
    for h in G2._horde():
        pts["o"].append((un(h["at"]), 1.5, "horden"))
        pts["o"].append((un(h["lure_to"]), 1.5, "horden (räcket)"))
    pts["o"] += [((48.5, -6.0), 1.5, "plankdörren"), ((41.0, -10.0), 1.5, "nöddörren")]

    def dseg(p, a, b):
        ax, az = b[0] - a[0], b[1] - a[1]
        L = ax * ax + az * az
        t = 0 if L == 0 else max(0, min(1, ((p[0] - a[0]) * ax + (p[1] - a[1]) * az) / L))
        return ((p[0] - a[0] - t * ax) ** 2 + (p[1] - a[1] - t * az) ** 2) ** 0.5

    bad = 0
    n = 0
    for room, items in decor(G2.rel).items():
        r = R[room]
        f = "o" if room in up else "g"
        if room == "schakt":
            print("!! schakt: bara i taket")
        for d in items:
            if "at" not in d or str(d.get("place", "")).startswith("ceiling"):
                continue
            n += 1
            p = (r[0] + d["at"][0] * (r[2] - r[0]), r[1] + d["at"][1] * (r[3] - r[1]))
            if not (0 <= d["at"][0] <= 1 and 0 <= d["at"][1] <= 1):
                print("!! utanför rummet", room, d["kind"], p)
                bad += 1
            fp = json.load(open(os.path.join(kinds, d["kind"], "manifest.json"))).get("footprint_m", [0.6, 0.6])
            if d["kind"] in FLAT:
                continue   # platt mot väggen (eller över dörren): står inte i vägen
            import math
            ro = math.radians(float(d.get("rot_deg", 0)))
            ax, az = (math.cos(ro), -math.sin(ro)), (math.sin(ro), math.cos(ro))
            samp = [(p[0] + ax[0] * u * fp[0] / 2 + az[0] * w * fp[1] / 2, p[1] + ax[1] * u * fp[0] / 2 + az[1] * w * fp[1] / 2)
                    for u in (-1, -0.5, 0, 0.5, 1) for w in (-1, -0.5, 0, 0.5, 1)]
            rad = 0.0
            for a, b in segs[f]:
                dd = min(dseg(q, a, b) for q in samp)
                if dd < 1.0:
                    print("!! %-6s %-16s (%.1f, %.1f) %.2f m från rutten %s-%s" % (room, d["kind"], p[0], p[1], dd, a, b))
                    bad += 1
                    break
            for q, lim, what in pts[f]:
                dd = min(((c[0] - q[0]) ** 2 + (c[1] - q[1]) ** 2) ** 0.5 for c in samp)
                if dd < lim:
                    print("!! %-6s %-16s (%.1f, %.1f) %.2f m från %s %s" % (room, d["kind"], p[0], p[1], dd, what, q))
                    bad += 1
    print("%d föremål kontrollerade, %d för nära" % (n, bad))
    return bad


if __name__ == "__main__":
    sys.exit(1 if check() else 0)
