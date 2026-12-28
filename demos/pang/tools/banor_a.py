"""PANG2!-banor (del A): familjeköket, villans vardagsrum, hemmakontoret, sommarstugan. Se banlib.py och mk_banor.py.

Varje bana är ett vanligt svenskt hem eller en lokal: möblerna står mot väggarna, gångarna är fria, inget står framför
fönstren utom det som hör dit (element, gardiner, pelargoner, skrivbord). Föremål på möbler står på skivans höjd
(y_off): matbord och skrivbord 0,74, soffbord i ek 0,45, tv-bänk 0,45 (vit) / 0,48 (ek), sängbord 0,5-0,55,
byrå 0,78, bokhyllans topp 2,02, bänkskivan 0,9 (counter_item).
"""
from __future__ import annotations

from banlib import Bana, WHITE, OFFWHITE, SAGE_WALL, BUTTER_WALL, MINT_WALL, SKY_WALL, BIRCH, ASH, PINE, LIGHT_GREY

SOFA_SAGE = [0.74, 0.8, 0.72]
SOFA_SAND = [0.86, 0.82, 0.72]
SOFA_LIGHT = [0.8, 0.82, 0.82]
SOFA_BUTTER = [0.93, 0.86, 0.62]
LINEN = [0.9, 0.87, 0.8]
RUG_LIGHT = [0.85, 0.83, 0.76]
RUG_SAGE = [0.76, 0.84, 0.74]
RUG_BUTTER = [0.93, 0.88, 0.7]
SHADE_WHITE = [0.94, 0.93, 0.9]
SHADE_SAGE = [0.78, 0.86, 0.78]
SHADE_YELLOW = [0.96, 0.88, 0.55]
CREAM = [0.94, 0.9, 0.78]
MINT = [0.8, 0.9, 0.84]
PELARGON = [0.95, 0.55, 0.62]   # ljusrosa pelargoner (rent rött syns inte i kameran)
PELARGON_WHITE = [0.96, 0.94, 0.9]
PINE_LIGHT = [0.93, 0.85, 0.68]   # ljust lackad furu (PINE blir mörk i kameran när golvet fyller bilden)

TABLE = 0.74      # matbordets och skrivbordets skiva
OAK_COFFEE = 0.45  # runt soffbord i ek (0)
BENCH_WHITE = 0.45  # vit tv-bänk (0)
BENCH_OAK = 0.48   # skänk i ek (1)
SHELF_TOP = 2.02


def _dukning(r, cx, cz, platser, mitt=True):
    """Dukat bord: tallrikar och glas vid varje plats (x, z), och karaff, fruktskål, vas och ljuslykta i mitten."""
    for (px, pz) in platser:
        tx = cx + (px - cx) * 0.55
        tz = cz + (pz - cz) * 0.55
        r.put("home_vessel", tx, tz, 0, 7, y_off=TABLE)
        gx = tx + (0.12 if pz != cz else 0.0)
        gz = tz + (0.12 if pz == cz else 0.0)
        r.put("home_vessel", gx, gz, 0, 3, y_off=TABLE)
    if mitt:
        r.put("home_vessel", cx - 0.25, cz + 0.02, 0, 9, y_off=TABLE)
        r.put("home_vessel", cx + 0.05, cz - 0.05, 0, 8, y_off=TABLE)
        r.put("home_vessel", cx + 0.32, cz + 0.06, 0, 0, y_off=TABLE)
        r.put("home_vessel", cx - 0.05, cz + 0.12, 0, 11, y_off=TABLE)


def familjekok() -> dict:
    """Familjeköket, 5,8 x 4,6 m: L-kök i salvia längs norr- och östväggen, långbord i ek vid södra fönstren med
    fyra pinnstolar, skänk och vitrinskåp mot västra väggen, pendlar över bordet."""
    b = Bana("familjekok", "Familjeköket", seed="0xfa31")
    r = b.room("kok", (0, 0, 5.8, 4.6), "kitchen", windows=("s",), count=2, wall=WHITE, floor=BIRCH)
    # köksraden längs norra väggen: kyl, lådor, diskbänk, smal lådsektion, spis med fläkt, lådor till hörnet
    r.kitchen("n", 2.0, [(5, 0.6), (0, 0.6), (1, 0.8), (0, 0.4), (2, 0.6), (0, 0.8)], color="sage", counter="white_stone")
    # och längs östra väggen från hörnet: tre bänkskåp, öppen hylla i mitten i stället för väggskåp
    r.kitchen("e", 0.62, [(0, 0.6), (0, 0.8), (0, 0.6)], color="sage", counter="white_stone", gaps=(1,))
    r.on_wall("e", 1.62, "kitchen_hood", 1)
    # på bänken (norr): kryddhylla, vattenkokare, diskställ vid hon, kaffebryggare och knivblock i hörnet
    r.counter_item("n", 2.78, "kitchen_appliance", 7, depth=0.18)
    r.counter_item("n", 3.05, "kitchen_appliance", 1)
    r.counter_item("n", 4.2, "kitchen_appliance", 8, depth=0.3)
    r.counter_item("n", 5.22, "kitchen_appliance", 3)
    r.counter_item("n", 5.55, "kitchen_appliance", 5, depth=0.2)
    r.counter_item("n", 2.95, "home_vessel", 6, depth=0.45)
    # på bänken (öster): mikro, brödrost, skärbräda med limpa, köksmaskin, hushållspapper och fruktskål
    r.counter_item("e", 0.92, "kitchen_appliance", 0, depth=0.28)
    r.counter_item("e", 1.38, "kitchen_appliance", 2, color=MINT)
    r.counter_item("e", 1.82, "kitchen_appliance", 6, depth=0.35)
    r.counter_item("e", 2.3, "kitchen_appliance", 4, depth=0.3, color=CREAM)
    r.counter_item("e", 2.52, "kitchen_appliance", 9, depth=0.12)
    r.counter_item("e", 1.62, "home_vessel", 1, depth=0.12, color=SHADE_SAGE)
    # matplatsen: långbord i ek vid södra fönstren, två pinnstolar på varje långsida
    cx, cz = 1.6, 2.7
    r.put("home_table", cx, cz, 0, 0)
    platser = [(1.15, 1.95), (2.05, 1.95), (1.15, 3.45), (2.05, 3.45)]
    for (px, pz) in platser:
        r.put("home_chair", px, pz, 0 if pz < cz else 180, 0)
    _dukning(r, cx, cz, platser)
    r.put("home_vessel", 2.25, 2.62, 0, 5, y_off=TABLE)
    r.put("home_vessel", 0.95, 2.72, 0, 2, y_off=TABLE)
    r.put("home_lamp", 1.2, cz, 0, 2, place="ceiling", hang_m=0.9, color=SHADE_SAGE)
    r.put("home_lamp", 2.0, cz, 0, 2, place="ceiling", hang_m=0.9, color=SHADE_SAGE)
    r.put("home_lamp", 4.0, 1.5, 0, 3, place="ceiling")
    # västra väggen: skänk i ek med lampa och skålar, tavlor och klocka ovanför
    r.on_wall("w", 1.05, "home_media_bench", 1)
    r.put("home_lamp", 0.22, 0.5, 0, 1, y_off=BENCH_OAK, color=SHADE_WHITE)
    r.put("home_vessel", 0.2, 0.95, 0, 7, y_off=BENCH_OAK)
    r.put("home_vessel", 0.22, 1.22, 0, 2, y_off=BENCH_OAK)
    r.put("home_vessel", 0.2, 1.55, 0, 1, y_off=BENCH_OAK, color=[0.85, 0.9, 0.86])
    r.put("home_vessel", 0.25, 1.75, 0, 11, y_off=BENCH_OAK)
    r.put("picture", 0.01, 0.75, 90, 8, hang_y=1.5, dust=0.0, pane=True, subject=0, width_m=0.6, height_m=0.45)
    r.put("picture", 0.01, 1.45, 90, 9, hang_y=1.55, dust=0.0, pane=True, subject=3, width_m=0.45, height_m=0.55)
    r.put("home_clock", 0.01, 3.55, 90, None, hang_y=1.75, rim="white", time="07:35")
    r.put("home_vessel", 0.35, 4.25, 0, 10, size=1.5)
    # vitrinskåp med porslin mellan skänken och kylen, svärmorstunga i hörnet vid kylen
    r.on_wall("n", 1.15, "home_shelf", 2, fill=0.5)
    r.put("home_vessel", 1.05, 0.18, 0, 9, y_off=SHELF_TOP)
    r.put("home_vessel", 1.3, 0.18, 0, 1, y_off=SHELF_TOP, color=[0.9, 0.92, 0.88])
    r.put("home_vessel", 1.78, 0.25, 0, 10)
    r.put("potted_plant", 0, 0, 0, 0, place="window_sill", sill_offset_m=-0.3, flower_color=PELARGON)
    r.put("home_vessel", 0, 0, 0, 0, place="window_sill", sill_offset_m=0.3)
    r.put("radiator", 0, 0, 0, 0, place="each_window", condition=0.0)
    r.put("curtains", 0, 0, 0, 0, place="each_window", fabric=True, valance=False, color=LINEN)
    r.put("rug", 3.9, 1.35, 0, 1, w=2.2, d=0.75, color=RUG_SAGE)
    b.view("Köksraden", "kok", (3.9, 3.95), (3.9, 0.0), scale=3.2, view_m=3.4)
    b.view("Matplatsen", "kok", (4.6, 2.5), (0.0, 2.5), scale=3.0, view_m=3.4)
    b.view("Spishörnan", "kok", (2.9, 2.6), (5.8, 0.6), scale=2.8, view_m=3.2)
    return b.save()


def villa() -> dict:
    """Villans vardagsrum 6,6 x 5,0 m och matsalen intill (4,2 x 5,0 m) genom en bred öppning. Hörnsoffa mot norra
    väggen med bokhyllor på sidorna, 65-tums tv på tv-bänken mellan de två fönstren i söder, skänk mot västra väggen.
    Matsalen: långbord i ek med sex stolar, skänk och vitrinskåp mot norra väggen."""
    b = Bana("villa", "Villans vardagsrum", seed="0x7111a")
    v = b.room("vardag", (0, 0, 6.6, 5.0), "living", windows=("s",), count=2, wall=WHITE, floor=ASH)
    m = b.room("matsal", (6.6, 0, 10.8, 5.0), "living", windows=("e", "s"), count=1, wall=SAGE_WALL, floor=ASH)
    b.door((6.6, 2.5), w=1.8)
    # norra väggen: hörnsoffa med schäslongen åt öster, bokhyllor på båda sidor, golvlampa och sidobord
    v.put("home_sofa", 3.3, 0.47, 0, 1, color=SOFA_SAND, accent=SOFA_SAGE)
    v.on_wall("n", 1.2, "home_shelf", 0, fill=0.85)
    v.on_wall("n", 5.4, "home_shelf", 1, fill=0.8)
    v.put("home_vessel", 1.05, 0.18, 0, 1, y_off=SHELF_TOP, color=SHADE_SAGE)
    v.put("home_vessel", 1.38, 0.18, 0, 11, y_off=SHELF_TOP)
    v.put("home_vessel", 5.4, 0.18, 0, 10, y_off=SHELF_TOP, size=0.8)
    v.put("home_lamp", 1.8, 0.3, 0, 0, color=SHADE_WHITE)
    v.put("home_nightstand", 4.8, 0.25, 0, 2)
    v.put("home_lamp", 4.8, 0.25, 0, 1, y_off=0.5, color=SHADE_WHITE)
    for i, (x, sub, wd, ht) in enumerate([(2.4, 0, 0.5, 0.36), (3.3, 3, 0.42, 0.5), (4.2, 0, 0.5, 0.36)]):
        v.put("picture", x, 0.01, 0, 8, hang_y=1.6, dust=0.0, pane=True, subject=sub, width_m=wd, height_m=ht)
    # soffbord i ek framför soffan med ljuslykta, skål, glas och fjärrkontroll; trasmatta under
    v.put("home_coffee_table", 2.7, 1.5, 0, 0)
    v.put("home_vessel", 2.55, 1.42, 0, 11, y_off=OAK_COFFEE)
    v.put("home_vessel", 2.82, 1.6, 0, 2, y_off=OAK_COFFEE)
    v.put("home_vessel", 2.9, 1.35, 0, 4, y_off=OAK_COFFEE)
    v.put("home_vessel", 2.6, 1.7, 0, 3, y_off=OAK_COFFEE)
    v.put("home_electronics", 2.75, 1.25, 20, 6, y_off=OAK_COFFEE)
    v.put("home_decor", 2.45, 1.62, 10, 1, y_off=OAK_COFFEE)
    v.put("rug", 3.3, 1.75, 0, 1, w=2.8, d=1.7, color=RUG_LIGHT)
    v.put("home_lamp", 3.0, 1.45, 0, 2, place="ceiling", color=SHADE_WHITE)
    # södra väggen: vit tv-bänk med 65-tums tv mellan fönstren, golvhögtalare på var sida
    v.on_wall("s", 3.3, "home_media_bench", 0)
    v.put("home_tv", 3.3, 4.8, 180, 1, on=True, base_y=BENCH_WHITE)
    v.put("home_electronics", 2.28, 4.82, 180, 1, finish="white")
    v.put("home_electronics", 4.32, 4.82, 180, 1, finish="white")
    v.put("home_electronics", 2.8, 4.8, 180, 0, y_off=BENCH_WHITE)
    v.put("home_electronics", 3.95, 4.8, 180, 4, y_off=BENCH_WHITE)
    v.put("home_vessel", 2.75, 4.72, 0, 11, y_off=BENCH_WHITE)
    v.put("home_vessel", 3.85, 4.74, 0, 1, y_off=BENCH_WHITE, color=CREAM, size=0.8)
    v.put("home_decor", 2.62, 4.82, 180, 1, y_off=BENCH_WHITE)
    v.put("home_lamp", 2.5, 4.72, 0, 1, y_off=BENCH_WHITE, color=SHADE_WHITE)
    v.put("home_lamp", 4.1, 4.72, 0, 1, y_off=BENCH_WHITE, color=SHADE_WHITE)
    v.put("home_decor", 3.0, 4.86, 175, 4, y_off=BENCH_WHITE)
    v.put("home_decor", 3.65, 4.86, 180, 5, y_off=BENCH_WHITE)
    v.put("potted_plant", 0.4, 3.9, 0, 0, flower_color=PELARGON)
    # västra väggen: skänk i ek med bordslampor, vaser och fotoram; tavlor ovanför
    v.on_wall("w", 2.5, "home_media_bench", 1)
    v.put("home_lamp", 0.22, 1.85, 0, 1, y_off=BENCH_OAK, color=SHADE_WHITE)
    v.put("home_lamp", 0.22, 3.15, 0, 1, y_off=BENCH_OAK, color=SHADE_YELLOW)
    v.put("home_vessel", 0.2, 2.2, 0, 0, y_off=BENCH_OAK)
    v.put("home_vessel", 0.22, 2.55, 0, 8, y_off=BENCH_OAK)
    v.put("home_decor", 0.2, 2.85, 90, 4, y_off=BENCH_OAK)
    v.put("picture", 0.01, 2.15, 90, 9, hang_y=1.55, dust=0.0, pane=True, subject=0, width_m=0.7, height_m=0.5)
    v.put("picture", 0.01, 2.9, 90, 8, hang_y=1.55, dust=0.0, pane=True, subject=10, width_m=0.5, height_m=0.4)
    v.put("home_vessel", 0.35, 4.6, 0, 10, size=1.6)
    v.put("home_vessel", 0.35, 0.35, 0, 10, size=1.3)
    # östra väggen norr om öppningen: vitrinskåp; söder om: krukväxt och klocka
    v.on_wall("e", 0.8, "home_shelf", 2, fill=0.6)
    v.put("home_vessel", 6.42, 0.7, 0, 9, y_off=SHELF_TOP)
    v.put("potted_plant", 6.3, 4.6, 0, 2, flower_color=PELARGON)
    v.put("home_clock", 6.59, 4.1, -90, None, hang_y=1.75, rim="oak", time="19:20")
    v.put("potted_plant", 0, 0, 0, 0, place="window_sill", sill_offset_m=0.35, flower_color=PELARGON_WHITE)
    v.put("radiator", 0, 0, 0, 0, place="each_window", condition=0.0)
    v.put("curtains", 0, 0, 0, 0, place="each_window", fabric=True, valance=False, color=LINEN)
    # matsalen: långbord i ek med sex stolar, pendlar över, skänk och vitrin mot norra väggen
    cx, cz = 2.0, 2.2
    m.put("home_table", cx, cz, 90, 0)
    platser = [(1.25, 1.75), (1.25, 2.65), (2.75, 1.75), (2.75, 2.65), (2.0, 0.97)]
    rots = [90, 90, -90, -90, 0]
    for (px, pz), rt in zip(platser, rots):
        m.put("home_chair", px, pz, rt, 1 if pz < 1.0 else 0)
    _dukning(m, cx, cz, platser, mitt=False)
    m.put("home_vessel", cx + 0.02, cz - 0.3, 0, 9, y_off=TABLE)
    m.put("home_vessel", cx - 0.05, cz, 0, 0, y_off=TABLE)
    m.put("home_vessel", cx + 0.06, cz + 0.32, 0, 8, y_off=TABLE)
    m.put("home_vessel", cx - 0.08, cz + 0.55, 0, 5, y_off=TABLE)
    m.put("home_vessel", cx + 0.1, cz - 0.6, 0, 11, y_off=TABLE)
    m.put("home_lamp", cx, 1.75, 0, 2, place="ceiling", hang_m=0.9, color=SHADE_WHITE)
    m.put("home_lamp", cx, 2.65, 0, 2, place="ceiling", hang_m=0.9, color=SHADE_WHITE)
    m.on_wall("n", 1.9, "home_media_bench", 1)
    m.put("home_lamp", 1.3, 0.22, 0, 1, y_off=BENCH_OAK, color=SHADE_WHITE)
    m.put("home_vessel", 1.75, 0.2, 0, 7, y_off=BENCH_OAK)
    m.put("home_vessel", 2.05, 0.22, 0, 9, y_off=BENCH_OAK)
    m.put("home_vessel", 2.3, 0.2, 0, 4, y_off=BENCH_OAK)
    m.put("home_vessel", 2.5, 0.24, 0, 1, y_off=BENCH_OAK, color=CREAM)
    m.put("picture", 1.9, 0.01, 0, 9, hang_y=1.6, dust=0.0, pane=True, subject=0, width_m=0.9, height_m=0.6)
    m.on_wall("n", 3.55, "home_shelf", 2, fill=0.55)
    m.put("home_vessel", 3.55, 0.18, 0, 1, y_off=SHELF_TOP, color=SHADE_SAGE)
    m.put("home_clock", 0.01, 4.2, 90, None, hang_y=1.8, rim="white", time="18:05")
    m.put("home_vessel", 0.35, 0.35, 0, 10, size=1.4)
    m.put("potted_plant", 0, 0, 0, 0, place="window_sill", sill_offset_m=0.3, flower_color=PELARGON)
    m.put("radiator", 0, 0, 0, 0, place="each_window", condition=0.0)
    m.put("curtains", 0, 0, 0, 0, place="each_window", fabric=True, valance=False, color=LINEN)
    b.view("Soffan", "vardag", (3.3, 4.27), (3.3, 0.0), scale=3.4, view_m=3.6)
    b.view("TV-väggen", "vardag", (3.3, 2.1), (3.3, 5.0), scale=3.0, view_m=3.5, screen_bottom_m=0.3)
    b.view("Matsalen", "matsal", (2.0, 4.45), (2.0, 0.0), scale=3.0, view_m=3.4)
    return b.save()


def kontor() -> dict:
    """Hemmakontoret: ett kontorsrum 6,4 x 4,6 m med tre skrivbord under fönstren i norr och ett mot östra väggen,
    bokhyllor och en vit bänk mot södra väggen; fikarummet intill (3,4 x 4,6 m) med pentry och runt bord."""
    b = Bana("kontor", "Hemmakontoret", seed="0xc0f1")
    f = b.room("fika", (0, 0, 3.4, 4.6), "kitchen", windows=("w",), count=1, wall=WHITE, floor=ASH)
    k = b.room("kontor", (3.4, 0, 9.8, 4.6), "room", windows=("n",), count=3, wall=WHITE, floor=ASH)
    b.door((3.4, 3.7), w=0.9)
    # kontoret: skrivbord under varje fönster med dator, lampa, mugg och småsaker; kontorsstol framför
    for i, x in enumerate([1.07, 3.2, 5.33]):
        k.put("home_table", x, 0.33, 0, 2)
        k.put("home_chair", x + 0.3, 1.05, 180 + (8 if i % 2 else -10), 2)
        k.put("home_electronics", x - 0.15, 0.32, 0 + (5 if i == 1 else 0), 3, y_off=TABLE)
        k.put("home_decor", x + 0.55, 0.2, 0, [1, 5, 1][i], y_off=TABLE)
        k.put("home_vessel", x + 0.3, 0.45, 0, 6, y_off=TABLE, color=[CREAM, MINT, WHITE][i])
        k.put("home_decor", x - 0.55, 0.22, 0, [5, 1, 4][i], y_off=TABLE)
        k.put("home_vessel", x - 0.5, 0.48, 0, 3, y_off=TABLE)
    k.put("potted_plant", 0, 0, 0, 0, place="window_sill", sill_offset_m=-0.4, flower_color=PELARGON)
    # fjärde skrivbordet mot östra väggen
    k.put("home_table", 6.07, 2.5, -90, 2)
    k.put("home_chair", 5.4, 2.55, 95, 2)
    k.put("home_electronics", 6.05, 2.6, -90, 3, y_off=TABLE)
    k.put("home_lamp", 6.2, 1.95, 0, 1, y_off=TABLE, color=SHADE_WHITE)
    k.put("home_vessel", 5.92, 2.05, 0, 6, y_off=TABLE)
    k.put("home_decor", 6.2, 3.05, -90, 1, y_off=TABLE)
    k.put("home_vessel", 6.0, 3.0, 0, 9, y_off=TABLE)
    k.put("picture", 6.39, 2.5, -90, 8, hang_y=1.6, dust=0.0, pane=True, subject=0, width_m=0.8, height_m=0.55)
    # södra väggen: tre bokhyllor, vit bänk med router, skrivare-plats och krukväxt; tavlor och klocka
    for j, x in enumerate([1.3, 2.1, 2.9]):
        k.on_wall("s", x, "home_shelf", [0, 2, 0][j], fill=[0.95, 0.85, 0.9][j])
    k.put("home_electronics", 2.1, 4.42, 180, 4, y_off=SHELF_TOP)
    k.put("home_vessel", 1.25, 4.42, 0, 1, y_off=SHELF_TOP, color=SHADE_SAGE)
    k.put("home_vessel", 2.95, 4.42, 0, 10, y_off=SHELF_TOP, size=0.7)
    k.on_wall("s", 4.75, "home_media_bench", 0)
    k.put("home_vessel", 4.1, 4.4, 0, 9, y_off=BENCH_WHITE)
    k.put("home_vessel", 4.3, 4.45, 0, 3, y_off=BENCH_WHITE)
    k.put("home_vessel", 4.45, 4.35, 0, 3, y_off=BENCH_WHITE)
    k.put("home_decor", 4.9, 4.42, 180, 1, y_off=BENCH_WHITE)
    k.put("home_lamp", 5.3, 4.42, 0, 1, y_off=BENCH_WHITE, color=SHADE_WHITE)
    k.put("home_decor", 5.55, 4.42, 180, 5, y_off=BENCH_WHITE)
    k.put("picture", 4.4, 4.59, 180, 9, hang_y=1.55, dust=0.0, pane=True, subject=3, width_m=0.5, height_m=0.4)
    k.put("picture", 5.15, 4.59, 180, 8, hang_y=1.55, dust=0.0, pane=True, subject=0, width_m=0.5, height_m=0.4)
    k.put("home_vessel", 6.05, 4.25, 0, 10, size=1.5)
    k.put("home_vessel", 0.35, 0.95, 0, 10, size=1.4)
    k.put("picture", 0.01, 1.9, 90, 9, hang_y=1.6, dust=0.0, pane=True, subject=11, width_m=0.6, height_m=0.45)
    k.put("home_lamp", 2.1, 1.25, 0, 3, place="ceiling")
    k.put("home_lamp", 4.3, 1.25, 0, 3, place="ceiling")
    k.put("picture", 2.13, 0.01, 0, 8, hang_y=1.7, dust=0.0, pane=True, subject=0, width_m=0.35, height_m=0.45)
    k.put("home_clock", 4.27, 0.01, 0, None, hang_y=1.85, rim="white", time="10:25")
    k.put("home_vessel", 3.55, 4.3, 0, 10, size=1.2)
    k.put("radiator", 0, 0, 0, 0, place="each_window", condition=0.0)
    k.put("curtains", 0, 0, 0, 0, place="each_window", fabric=True, valance=False, color=LINEN)
    # fikarummet: pentry längs norra väggen, runt bord med tre stolar i hörnet vid fönstret
    f.kitchen("n", 0.4, [(5, 0.6), (1, 0.8), (0, 0.6), (0, 0.6)], color="white", counter="birch")
    f.counter_item("n", 1.2, "kitchen_appliance", 8, depth=0.3)
    f.counter_item("n", 1.95, "kitchen_appliance", 3)
    f.counter_item("n", 2.25, "kitchen_appliance", 1)
    f.counter_item("n", 2.72, "kitchen_appliance", 0, depth=0.28)
    f.counter_item("n", 2.05, "home_vessel", 6, depth=0.48)
    f.counter_item("n", 2.2, "home_vessel", 6, depth=0.5, color=MINT)
    f.counter_item("n", 2.4, "home_vessel", 6, depth=0.45, color=CREAM)
    f.counter_item("n", 1.75, "kitchen_appliance", 9, depth=0.12)
    cx, cz = 0.95, 2.85
    f.put("home_table", cx, cz, 0, 1)
    f.put("home_chair", cx, 2.12, 0, 1)
    f.put("home_chair", 1.68, cz + 0.05, -80, 1)
    f.put("home_chair", cx, 3.58, 180, 1)
    f.put("home_vessel", cx - 0.1, cz - 0.15, 0, 6, y_off=TABLE)
    f.put("home_vessel", cx + 0.22, cz + 0.05, 0, 6, y_off=TABLE, color=MINT)
    f.put("home_vessel", cx - 0.05, cz + 0.22, 0, 6, y_off=TABLE, color=CREAM)
    f.put("home_vessel", cx + 0.05, cz, 0, 8, y_off=TABLE)
    f.put("home_vessel", cx - 0.28, cz + 0.05, 0, 0, y_off=TABLE)
    f.put("home_vessel", cx + 0.25, cz - 0.25, 0, 7, y_off=TABLE)
    f.put("home_lamp", cx, cz, 0, 2, place="ceiling", hang_m=0.85, color=SHADE_WHITE)
    f.put("home_lamp", 1.7, 3.6, 0, 3, place="ceiling")   # taklampa med opalglob (fikarummet blev dunkelt)
    f.on_wall("w", 1.05, "kitchen_hood", 1)
    f.put("picture", 0.01, 3.6, 90, 9, hang_y=1.55, dust=0.0, pane=True, subject=0, width_m=0.5, height_m=0.38)
    f.put("potted_plant", 0.3, 4.35, 0, 0, flower_color=PELARGON)
    f.put("rug", cx, cz, 0, 2, w=1.6, d=1.6, color=RUG_LIGHT)
    f.put("home_clock", 3.39, 2.6, -90, None, hang_y=1.8, rim="white", time="15:00")
    f.put("home_vessel", 3.1, 4.3, 0, 10, size=1.3)
    f.put("potted_plant", 0, 0, 0, 0, place="window_sill", sill_offset_m=0.3, flower_color=PELARGON)
    f.put("radiator", 0, 0, 0, 0, place="each_window", condition=0.0)
    f.put("curtains", 0, 0, 0, 0, place="each_window", fabric=True, valance=False, color=LINEN)
    b.view("Skrivborden", "kontor", (2.95, 3.4), (2.95, 0.0), scale=3.0, view_m=3.4)
    b.view("Bokhyllorna", "kontor", (3.0, 1.95), (3.0, 4.6), scale=2.9, view_m=3.3)
    b.view("Fikarummet", "fika", (2.95, 2.35), (0.0, 2.35), scale=2.6, view_m=3.2)
    return b.save()


def stuga() -> dict:
    """Sommarstugan: kök med matplats 4,6 x 4,8 m (smörgula luckor, runt bord med pinnstolar vid västra fönstret)
    och kammaren intill 4,0 x 4,8 m med dubbelsäng, soffa, byrå och trasmattor. Golv av ljus furu."""
    b = Bana("stuga", "Sommarstugan", seed="0x57a9")
    b.plan["style"]["room_ambient"] = 0.85   # stugan blev dunklare än de andra (range_report median ~117): mer rumsljus
    k = b.room("kok", (0, 0, 4.6, 4.8), "kitchen", windows=("s", "w"), count=1, wall=WHITE, floor=PINE_LIGHT)
    s = b.room("kammare", (4.6, 0, 8.6, 4.8), "bedroom", windows=("e",), count=1, wall=SAGE_WALL, floor=PINE_LIGHT)
    b.door((4.6, 3.6), w=0.9)
    # köksraden längs norra väggen: kyl, smal lådsektion, diskbänk, spis med fläkt, lådor
    k.kitchen("n", 0.9, [(5, 0.6), (0, 0.4), (1, 0.8), (2, 0.6), (0, 0.8)], color="butter", counter="birch")
    k.counter_item("n", 1.7, "kitchen_appliance", 1)
    k.counter_item("n", 3.45, "kitchen_appliance", 3)
    k.counter_item("n", 3.85, "home_electronics", 5, depth=0.22)
    k.counter_item("n", 2.15, "kitchen_appliance", 8, depth=0.3)
    k.counter_item("n", 3.7, "kitchen_appliance", 6, depth=0.42)
    k.counter_item("n", 1.6, "home_vessel", 0, depth=0.45)
    k.on_wall("e", 0.55, "home_vessel", 10)
    # runt bord med tre pinnstolar vid västra fönstret, pendel med gul skärm
    cx, cz = 0.95, 3.6
    k.put("home_table", cx, cz, 0, 1)
    k.put("home_chair", cx, 2.88, 0, 0)
    k.put("home_chair", 1.68, cz, -90, 0)
    k.put("home_chair", cx, 4.32, 180, 0)
    k.put("home_vessel", cx - 0.2, cz - 0.15, 0, 7, y_off=TABLE)
    k.put("home_vessel", cx + 0.22, cz + 0.1, 0, 6, y_off=TABLE, color=CREAM)
    k.put("home_vessel", cx - 0.05, cz + 0.25, 0, 6, y_off=TABLE, color=MINT)
    k.put("home_vessel", cx + 0.05, cz - 0.05, 0, 0, y_off=TABLE)
    k.put("home_vessel", cx + 0.28, cz - 0.22, 0, 3, y_off=TABLE)
    k.put("home_vessel", cx - 0.3, cz + 0.12, 0, 9, y_off=TABLE)
    k.put("home_vessel", cx + 0.1, cz + 0.4, 0, 11, y_off=TABLE)
    k.put("home_lamp", cx, cz, 0, 2, place="ceiling", hang_m=0.85, color=SHADE_WHITE)
    k.put("home_lamp", 2.3, 1.5, 0, 3, place="ceiling")   # taklampa med opalglob över köksgolvet
    k.put("rug", cx, cz, 0, 2, w=1.7, d=1.7, color=RUG_LIGHT)
    k.on_wall("w", 4.1, "kitchen_hood", 1)
    k.put("rug", 2.5, 1.3, 0, 1, w=2.2, d=0.7, color=RUG_BUTTER)
    # östra väggen: vit bokhylla, klocka; tavlor och vägghylla vid bordet
    k.on_wall("e", 1.6, "home_shelf", 0, fill=0.7)
    k.put("home_vessel", 4.42, 1.45, 0, 1, y_off=SHELF_TOP, color=CREAM)
    k.put("home_vessel", 4.42, 1.8, 0, 11, y_off=SHELF_TOP)
    k.put("home_clock", 4.59, 2.6, -90, None, hang_y=1.75, rim="white", time="12:00")
    k.put("picture", 0.01, 3.45, 90, 8, hang_y=1.6, dust=0.0, pane=True, subject=3, width_m=0.45, height_m=0.35)
    k.put("picture", 0.75, 4.79, 180, 9, hang_y=1.6, dust=0.0, pane=True, subject=0, width_m=0.5, height_m=0.4)
    k.put("potted_plant", 0, 0, 0, 0, place="window_sill", sill_offset_m=-0.3, flower_color=PELARGON)
    k.put("potted_plant", 0, 0, 0, 0, place="window_sill", sill_offset_m=0.3, flower_color=PELARGON_WHITE)
    k.put("radiator", 0, 0, 0, 0, place="each_window", condition=0.0)
    k.put("curtains", 0, 0, 0, 0, place="each_window", fabric=True, valance=False, color=PELARGON_WHITE)
    # kammaren: dubbelsäng med ekgavel mot norra väggen, sängbord med lampa, radio och väckarklocka
    s.put("home_bed", 2.0, 1.05, 0, 0, color=SOFA_SAGE, duvet_color=LINEN)
    s.put("home_nightstand", 0.8, 0.27, 0, 0)
    s.put("home_lamp", 0.75, 0.22, 0, 1, y_off=0.55, color=SHADE_WHITE)
    s.put("home_decor", 0.95, 0.35, -10, 0, y_off=0.55)
    s.put("home_nightstand", 3.2, 0.26, 0, 1)
    s.put("home_electronics", 3.2, 0.25, 0, 5, y_off=0.52)
    s.put("picture", 2.0, 0.01, 0, 8, hang_y=1.5, dust=0.0, pane=True, subject=0, width_m=0.8, height_m=0.5)
    # soffa mot södra väggen, trasmatta framför, byrå med spegel mot östra väggen, bokhylla vid dörren
    s.on_wall("s", 1.95, "home_sofa", 2, color=SOFA_BUTTER, accent=SOFA_SAGE)
    s.put("rug", 2.0, 3.0, 0, 1, w=2.0, d=1.0, color=RUG_LIGHT)
    s.put("home_nightstand", 3.2, 4.52, 0, 2)
    s.put("home_lamp", 3.2, 4.52, 0, 1, y_off=0.5, color=SHADE_YELLOW)
    s.on_wall("s", 0.55, "home_shelf", 0, fill=0.75)
    s.put("picture", 1.55, 4.79, 180, 9, hang_y=1.55, dust=0.0, pane=True, subject=3, width_m=0.4, height_m=0.3)
    s.put("picture", 2.4, 4.79, 180, 8, hang_y=1.6, dust=0.0, pane=True, subject=11, width_m=0.35, height_m=0.28)
    s.on_wall("e", 0.75, "home_dresser", 0)
    s.put("home_decor", 3.82, 0.5, -90, 3, y_off=0.78)
    s.put("home_decor", 3.8, 0.95, -90, 4, y_off=0.78)
    s.put("home_vessel", 3.8, 0.75, 0, 0, y_off=0.78)
    s.put("home_clock", 3.99, 4.0, -90, None, hang_y=1.75, rim="oak", time="21:40")
    s.on_wall("w", 1.0, "home_shelf", 0, fill=0.6)
    s.put("home_vessel", 0.2, 1.0, 0, 1, y_off=SHELF_TOP, color=SHADE_SAGE)
    s.put("home_lamp", 2.0, 2.55, 0, 3, place="ceiling", hang_m=0.4)
    s.put("potted_plant", 0, 0, 0, 0, place="window_sill", sill_offset_m=0.25, flower_color=PELARGON)
    s.put("radiator", 0, 0, 0, 0, place="each_window", condition=0.0)
    s.put("curtains", 0, 0, 0, 0, place="each_window", fabric=True, valance=False, color=PELARGON_WHITE)
    b.view("Stugköket", "kok", (3.0, 4.2), (2.9, 0.0), scale=2.8, view_m=3.2)
    b.view("Matbordet", "kok", (3.9, 3.3), (0.0, 3.3), scale=2.6, view_m=3.2)
    b.view("Kammaren", "kammare", (2.0, 3.6), (2.0, 0.0), scale=2.8, view_m=3.2)
    return b.save()


BANOR: dict = {"familjekok": familjekok, "villa": villa, "kontor": kontor, "stuga": stuga}
