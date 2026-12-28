"""PANG2!-banor (del B): hotellrummet, kaféet, festvåningen, prylbutiken. Se banlib.py och mk_banor.py.

Möbleraren (interior.furnish) håller varje föremål innanför väggarnas insida med kindens footprint_m (samma för
alla varianter), så det som står mot en vägg hamnar UT meter från rummets kantlinje: ytterväggen är 0,3 m tjock
(insidan 0,15 m in), innerväggen 0,12 m. Saker som ställs ovanpå en möbel räknas från möbelns mitt (mot()).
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
SHADE_WHITE = [0.94, 0.93, 0.9]
SHADE_SAGE = [0.78, 0.86, 0.78]
SHADE_YELLOW = [0.96, 0.88, 0.55]
GLAZE_SAGE = [0.78, 0.86, 0.76]
GLAZE_CREAM = [0.95, 0.91, 0.78]
GLAZE_MINT = [0.8, 0.9, 0.86]
GLAZE_YELLOW = [0.96, 0.86, 0.5]
GLAZE_WHITE = [0.95, 0.95, 0.93]

# mot en yttervägg hamnar mitten 0,17 m + halva kindens footprint-djup in från kantlinjen, t.ex. sängbord 0,37,
# byrå 0,41, bokhylla 0,31, tv-bänk 0,395, kökssektion 0,47, matbord/skrivbord 0,62 (footprint 0,9 djupt)


LIGHT_OAK = [0.93, 0.85, 0.7]   # ljust lackad ek: pinnstolar och långbord syns i kameran (range_report)

def mot(r, wall: str, along: float, ut: float):
    """Punkten ut meter in från väggens kantlinje, along meter längs väggen (från väster/norr)."""
    if wall == "n":
        return along, ut
    if wall == "s":
        return along, r.d - ut
    if wall == "w":
        return ut, along
    return r.w - ut, along


ROT = {"n": 0, "s": 180, "w": 90, "e": -90}


def pa(r, wall, along, ut, kind, variant, y, rot_extra=0, **data):
    """Något ovanpå en möbel vid väggen: along längs väggen, ut från kantlinjen, y = möbelns ovansida."""
    x, z = mot(r, wall, along, ut)
    data["y_off"] = y
    return r.put(kind, x, z, ROT[wall] + rot_extra, variant, **data)


def tavla(r, wall, along, sub=0, y=1.55, w=0.6, h=0.45, v=0, **kw):
    v = 8 if v == 0 else 9   # smala nya ramar (vit, ljus ek), inte de gamla förgyllda
    x, z = mot(r, wall, along, 0.01)
    return r.put("picture", x, z, ROT[wall], v, hang_y=y, dust=0.0, pane=True, subject=sub, width_m=w, height_m=h, **kw)


def klocka(r, wall, along, y=1.85, rim="white", time="10:10"):
    x, z = mot(r, wall, along, 0.01)
    return r.put("home_clock", x, z, ROT[wall], None, hang_y=y, rim=rim, time=time)


def fonster(r, curtain=LINEN, sill=True, plant_off=0.3):
    r.put("radiator", 0, 0, 0, 0, place="each_window", condition=0.0)
    if curtain:
        r.put("curtains", 0, 0, 0, 0, place="each_window", fabric=True, valance=False, color=curtain)
    if sill:
        r.put("potted_plant", 0, 0, 0, 0, place="window_sill", sill_offset_m=plant_off)


# ---------------------------------------------------------------------------------------------------- hotell
def hotell() -> dict:
    """Hotellrummet, 4,6 x 6 m: dubbelsäng med gaveln mot väster och sängbord på båda sidor, byrå med vägg-tv
    mittemot, skrivbord under ena fönstret, litet kafébord vid det andra, minibar och skjutdörrsgarderob."""
    b = Bana("hotell", "Hotellrummet", seed="0x40e1")
    r = b.room("rum", (0, 0, 4.6, 6.0), "bedroom", windows=("n",), count=2, wall=BUTTER_WALL, floor=ASH)
    # fönstren i norr: x 0,525-1,775 och 2,825-4,075
    # --- sängväggen (väster)
    r.on_wall("w", 3.3, "home_bed", 0, color=[0.86, 0.84, 0.78], duvet_color=[0.95, 0.95, 0.93])
    for z, deco in ((2.0, ((0, 0.26, -0.1), (3, 0.3, 0.12))), (4.6, ((1, 0.27, 0.1), (4, 0.3, -0.12)))):
        r.on_wall("w", z, "home_nightstand", 0)
        pa(r, "w", z, 0.38, "home_lamp", 1, 0.55, color=SHADE_WHITE)
        for v, ut, dz in deco:
            pa(r, "w", z + dz, ut, "home_decor", v, 0.55)
        pa(r, "w", z + (0.13 if z < 3 else -0.13), 0.42, "home_vessel", 3, 0.55)
    tavla(r, "w", 3.3, sub=0, y=1.6, w=1.1, h=0.6, v=0)
    tavla(r, "w", 2.0, sub=3, y=1.6, w=0.3, h=0.4, v=0)
    tavla(r, "w", 4.6, sub=11, y=1.6, w=0.3, h=0.4, v=0)
    r.put("home_lamp", 0.4, 0.95, 0, 0, color=SHADE_WHITE)        # golvlampa i hörnet vid fönstret
    # --- kafébord vid västra fönstret med två skalstolar
    r.put("home_table", 1.2, 1.15, 0, 3)
    r.put("home_chair", 0.62, 1.2, 90, 1)
    r.put("home_chair", 1.78, 1.2, -90, 1)
    for x, z, v, extra in ((1.08, 1.05, 8, {"color": GLAZE_CREAM}), (1.33, 1.08, 4, {}), (1.3, 1.3, 4, {}),
                           (1.13, 1.3, 11, {})):
        r.put("home_vessel", x, z, 0, v, y_off=0.74, **extra)
    # --- skrivbord under östra fönstret
    r.on_wall("n", 3.4, "home_table", 2)
    r.put("home_chair", 3.4, 1.3, 180, 1)
    pa(r, "n", 3.25, 0.6, "home_electronics", 3, 0.74, on=True)
    pa(r, "n", 2.9, 0.55, "home_decor", 1, 0.74, rot_extra=15)
    pa(r, "n", 3.7, 0.7, "home_vessel", 6, 0.74, color=GLAZE_WHITE)
    pa(r, "n", 2.85, 0.75, "home_vessel", 3, 0.74)
    pa(r, "n", 4.0, 0.75, "home_decor", 5, 0.74)
    # --- tv-väggen (öster): byrå med vägg-tv, minibar, garderob
    r.on_wall("e", 3.15, "home_dresser", 0)
    x, z = mot(r, "e", 3.15, 0.32)
    r.put("home_tv", x, z, -90, 2, on=True, hang_y=1.5)
    # brickan på byrån: vin, glas, karaff, isskål och tulpaner
    for along, ut, v, extra in ((2.75, 0.4, 0, {}), (3.5, 0.42, 5, {}), (3.62, 0.38, 4, {}), (3.62, 0.5, 4, {}),
                                (3.4, 0.5, 9, {}), (3.75, 0.48, 2, {}), (2.98, 0.42, 1, {"color": GLAZE_SAGE})):
        pa(r, "e", along, ut, "home_vessel", v, 0.78, **extra)
    pa(r, "e", 3.2, 0.45, "home_electronics", 6, 0.78, rot_extra=20)
    pa(r, "e", 3.15, 0.33, "home_vessel", 8, 0.78, color=GLAZE_CREAM)
    r.on_wall("e", 4.07, "home_nightstand", 1)                   # minibaren
    for along, ut, v in ((3.98, 0.36, 5), (4.13, 0.36, 3), (4.16, 0.46, 3), (4.0, 0.47, 6)):
        pa(r, "e", along, ut, "home_vessel", v, 0.52)
    klocka(r, "e", 4.07, y=1.75, rim="white", time="21:40")
    r.on_wall("e", 5.1, "home_wardrobe", 2)
    tavla(r, "e", 1.75, sub=0, y=1.5, w=0.5, h=0.7, v=0)
    r.put("home_lamp", 4.15, 2.15, 0, 0, color=SHADE_WHITE)         # golvlampa vid byrån
    r.put("home_vessel", 0.35, 5.6, 0, 10, size=1.5)                # svärmorstunga i hörnet vid bagagebänken
    # --- södra väggen: bagagebänk
    r.on_wall("s", 1.6, "home_media_bench", 1)
    pa(r, "s", 1.25, 0.4, "home_decor", 1, 0.48)
    pa(r, "s", 2.0, 0.38, "home_vessel", 0, 0.48)
    tavla(r, "s", 1.6, sub=3, y=1.55, w=0.7, h=0.5, v=0)
    r.put("rug", 2.2, 3.3, 90, 1, w=2.2, d=1.4, color=RUG_LIGHT)
    r.put("home_lamp", 1.5, 3.3, 0, 3, place="ceiling", hang_m=0.15)
    fonster(r, curtain=LINEN)
    b.view("Sängen", "rum", (3.75, 3.3), (0.0, 3.3), scale=3.0, view_m=3.4)
    b.view("Skrivbordet och tv:n", "rum", (2.4, 2.6), (4.6, 2.6), scale=3.2, view_m=3.2, floor_y=0.3)
    return b.save()


# ---------------------------------------------------------------------------------------------------- kafé
def kafe() -> dict:
    """Kaféet, 7,2 x 5,4 m: disk med kaffebryggare, vitrinskåp och öppna hyllor längs östra väggen, kafésoffa med
    två bord längs västra, två bord med pinnstolar i mitten, fönsterbar med barstolar mot gatan (söder) och ett
    självservicebord med karaffer och glas i norr."""
    b = Bana("kafe", "Kaféet", seed="0xcafe")
    r = b.room("kafe", (0, 0, 7.2, 5.4), "living", windows=("s",), count=2, wall=SAGE_WALL, floor=PINE)
    # fönstren i söder: x 1,175-2,425 och 4,775-6,025
    # --- disken (öster): kyl, bänkskåp, diskho; vitrinskåp och öppna hyllor ovanför
    r.kitchen("e", 0.5, [(5, 0.6), (0, 0.8), (0, 0.8), (1, 0.8), (0, 0.6), (0, 0.8)], color="white",
              counter="birch", uppers=False)
    for along, wd in ((1.5, 0.8), (2.3, 0.8), (4.5, 0.8)):
        r.on_wall("e", along, "kitchen_unit", 4, color="white", counter="birch", width_m=wd, under_light=True)
    r.on_wall("e", 3.1, "kitchen_hood", 1, width_m=0.8, mount_y_m=1.5)
    r.on_wall("e", 3.1, "kitchen_hood", 1, width_m=0.8, mount_y_m=1.92)
    r.on_wall("e", 3.8, "kitchen_hood", 1, width_m=0.6, mount_y_m=1.5)
    r.counter_item("e", 1.3, "kitchen_appliance", 3)
    r.counter_item("e", 1.72, "kitchen_appliance", 3)
    for along, depth in ((2.0, 0.42), (2.15, 0.3), (2.25, 0.45), (2.4, 0.32)):
        r.counter_item("e", along, "home_vessel", 6, depth=depth, color=GLAZE_WHITE)
    r.counter_item("e", 2.6, "home_vessel", 7, depth=0.38)
    r.counter_item("e", 3.42, "kitchen_appliance", 8, depth=0.32)
    r.counter_item("e", 3.72, "kitchen_appliance", 1)
    r.counter_item("e", 3.92, "home_vessel", 9, depth=0.42)
    r.counter_item("e", 4.06, "home_vessel", 9, depth=0.3)
    r.counter_item("e", 4.22, "kitchen_appliance", 6, depth=0.4, rot_extra=10)
    r.counter_item("e", 4.62, "kitchen_appliance", 0, on=True)
    klocka(r, "e", 0.8, y=2.2, rim="white", time="14:25")
    for along in (1.7, 3.4, 4.3):
        x, z = mot(r, "e", along, 0.75)
        r.put("home_lamp", x, z, 0, 2, place="ceiling", hang_m=0.55, color=SHADE_YELLOW)
    for along in (1.9, 4.5):                                    # krukväxter uppe på vitrinskåpen
        x, z = mot(r, "e", along, 0.3)
        r.put("home_vessel", x, z, 0, 10, y_off=2.21, size=0.7)
    # --- kafésoffan (väster) med två bord och skalstolar
    r.on_wall("w", 2.3, "home_sofa", 0, color=SOFA_SAGE, accent=SHADE_YELLOW)
    for z, things in ((1.65, ((6, -0.12, 0.08, GLAZE_WHITE), (3, 0.1, 0.12, None), (0, 0.0, -0.15, None))),
                      (2.95, ((6, -0.1, -0.1, GLAZE_CREAM), (9, 0.12, 0.05, None), (3, -0.05, 0.15, None),
                              (11, 0.1, -0.15, None)))):
        r.put("home_table", 1.5, z, 0, 3)
        r.put("home_chair", 2.2, z, -90, 1)
        for v, dx, dz, c in things:
            r.put("home_vessel", 1.5 + dx, z + dz, 0, v, y_off=0.74, **({"color": c} if c else {}))
        r.put("home_lamp", 1.5, z, 0, 2, place="ceiling", hang_m=0.5, color=SHADE_YELLOW if z < 2 else SHADE_SAGE)
    tavla(r, "w", 1.55, sub=0, y=1.42, w=0.5, h=0.38, v=0)
    tavla(r, "w", 2.3, sub=3, y=1.48, w=0.55, h=0.42, v=0)
    tavla(r, "w", 3.05, sub=0, y=1.4, w=0.38, h=0.5, v=0)
    # --- två bord med pinnstolar i mitten
    for z, things in ((1.1, ((8, 0.0, 0.0, GLAZE_SAGE), (6, -0.18, 0.1, GLAZE_WHITE), (6, 0.18, -0.08, GLAZE_WHITE))),
                      (2.5, ((0, 0.0, 0.0, None), (4, -0.15, 0.12, None), (4, 0.15, 0.1, None), (5, 0.12, -0.15, None)))):
        r.put("home_table", 3.6, z, 0, 3)
        r.put("home_chair", 3.0, z, 90, 0)
        r.put("home_chair", 4.2, z, -90, 0)
        for v, dx, dz, c in things:
            r.put("home_vessel", 3.6 + dx, z + dz, 0, v, y_off=0.74, **({"color": c} if c else {}))
        r.put("home_lamp", 3.6, z, 0, 2, place="ceiling", hang_m=0.7, color=SHADE_WHITE)
    # --- fönsterbaren (söder) med barstolar
    r.kitchen("s", 0.6, [(0, 0.8)] * 4, color="birch", counter="birch", uppers=False, tiles=False)
    for x in (1.0, 1.8, 2.6, 3.4):
        r.put("home_chair", x, 4.42, 0, 3)
    r.counter_item("s", 0.95, "home_vessel", 6, depth=0.4, color=GLAZE_MINT)
    r.counter_item("s", 1.25, "home_vessel", 3, depth=0.35)
    r.counter_item("s", 1.85, "home_vessel", 0, depth=0.3)
    r.counter_item("s", 2.55, "home_electronics", 3, depth=0.4, rot_extra=180, on=True)
    r.counter_item("s", 2.85, "home_vessel", 6, depth=0.42, color=GLAZE_WHITE)
    r.counter_item("s", 3.45, "home_vessel", 4, depth=0.38)
    r.counter_item("s", 3.6, "home_vessel", 9, depth=0.3)
    for x in (1.4, 3.0):
        r.put("home_lamp", x, 4.75, 0, 2, place="ceiling", hang_m=0.7, color=SHADE_WHITE)
    r.put("home_vessel", 4.3, 5.0, 0, 10, size=1.8)
    r.put("home_vessel", 6.05, 5.02, 0, 10, size=1.5)
    # --- norra väggen: bokhyllor, klocka, självservicebord med karaffer och glas, hyllor med burkar ovanför
    for x, v, fill in ((0.75, 1, 0.6), (1.55, 1, 0.7)):
        r.on_wall("n", x, "home_shelf", v, fill=fill)
    pa(r, "n", 0.65, 0.33, "home_vessel", 1, 2.02, color=GLAZE_CREAM)
    pa(r, "n", 0.95, 0.33, "home_vessel", 0, 2.02)
    pa(r, "n", 1.55, 0.33, "home_vessel", 10, 2.02, size=0.8)
    klocka(r, "n", 2.6, y=1.9, rim="oak", time="14:25")
    tavla(r, "n", 3.5, sub=3, y=1.6, w=0.7, h=0.5, v=0)
    r.on_wall("n", 5.2, "home_dresser", 0)
    for along, ut, v in ((4.72, 0.4, 9), (4.9, 0.32, 9), (4.82, 0.52, 11), (5.6, 0.52, 0), (5.45, 0.55, 6), (5.05, 0.47, 3), (5.17, 0.47, 3), (5.29, 0.47, 3),
                         (5.11, 0.34, 3), (5.23, 0.34, 3), (5.45, 0.4, 2), (5.68, 0.4, 7)):
        pa(r, "n", along, ut, "home_vessel", v, 0.78)
    r.on_wall("n", 5.2, "kitchen_hood", 1, width_m=0.8, mount_y_m=1.35)
    r.on_wall("n", 5.2, "kitchen_hood", 1, width_m=0.8, mount_y_m=1.78)
    tavla(r, "n", 6.2, sub=0, y=1.6, w=0.35, h=0.45, v=0)
    r.put("rug", 1.5, 2.3, 90, 1, w=2.6, d=1.2, color=RUG_SAGE)
    fonster(r, curtain=None)
    b.view("Disken", "kafe", (4.5, 2.7), (7.2, 2.7), scale=2.9, view_m=3.4, screen_bottom_m=0.35)
    b.view("Soffan", "kafe", (5.5, 2.3), (0.0, 2.3), scale=3.2, view_m=3.6)
    b.view("Borden", "kafe", (3.4, 4.15), (3.4, 0.0), scale=3.2, view_m=3.4)
    return b.save()


# ---------------------------------------------------------------------------------------------------- fest
def fest() -> dict:
    """Festvåningen (inflyttningsfest): matsal med kök längs västra väggen och ett långbord av två matbord dukat för
    tio med vinglas, vattenglas, tallrikar, flaskor, karaffer, fruktskålar och ljuslyktor; vardagsrum med soffa
    under fönstren, glasbord fullt av glas, tv-vägg med bokhyllor och en bar på ekbyrån."""
    b = Bana("fest", "Festvåningen", seed="0xfe57")
    m = b.room("matsal", (0, 0, 5.0, 6.0), "kitchen", windows=("s",), count=1, wall=WHITE, floor=BIRCH)
    v = b.room("vardag", (5.0, 0, 10.4, 6.0), "living", windows=("e",), count=2, wall=BUTTER_WALL, floor=ASH)
    b.door((5.0, 1.0), 1.1)
    # ===== matsalen: köket längs västra väggen (kyl, bänk, disk, ugn, bänk, bänk)
    m.kitchen("w", 0.8, [(5, 0.6), (0, 0.6), (1, 0.8), (2, 0.6), (0, 0.8), (0, 0.8)], color="sage",
              counter="white_stone")
    for along, depth, kv, kind in ((1.5, 0.32, 5, "home_vessel"), (1.62, 0.45, 5, "home_vessel"),
                                   (1.75, 0.3, 5, "home_vessel"), (1.9, 0.42, 9, "home_vessel"),
                                   (3.55, 0.42, 4, "home_vessel"), (3.68, 0.35, 4, "home_vessel"),
                                   (3.8, 0.45, 4, "home_vessel"), (3.93, 0.36, 4, "home_vessel"),
                                   (4.12, 0.4, 2, "home_vessel"), (4.4, 0.38, 8, "home_vessel"),
                                   (4.62, 0.3, 5, "home_vessel"), (4.75, 0.42, 5, "home_vessel")):
        m.counter_item("w", along, kind, kv, depth=depth)
    m.counter_item("w", 3.25, "kitchen_appliance", 1)
    m.counter_item("w", 4.9, "kitchen_appliance", 7, depth=0.25)
    # långbordet: två matbord i ek på rad (nord-syd) med tio pinnstolar
    for z in (2.1, 3.9):
        m.put("home_table", 2.5, z, 90, 0, color=LIGHT_OAK)
        m.put("home_lamp", 2.5, z, 0, 2, place="ceiling", hang_m=0.8, color=SHADE_WHITE)
    m.put("rug", 2.5, 3.0, 90, 1, w=4.4, d=2.6, color=RUG_LIGHT)
    seats = []
    for z in (1.65, 2.55, 3.45, 4.35):
        m.put("home_chair", 1.78, z, 90, 0, color=LIGHT_OAK)
        m.put("home_chair", 3.22, z, -90, 0, color=LIGHT_OAK)
        seats += [(2.22, z, 1), (2.78, z, -1)]
    m.put("home_chair", 2.5, 0.85, 0, 0, color=LIGHT_OAK)
    m.put("home_chair", 2.5, 5.15, 180, 0, color=LIGHT_OAK)
    for x, z, side in seats:
        m.put("home_vessel", x, z, 0, 7, y_off=0.74, size=0.9)
        m.put("home_vessel", x + side * 0.1, z - 0.24, 0, 4, y_off=0.74)
        m.put("home_vessel", x + side * 0.02, z - 0.3, 0, 3, y_off=0.74)
    for z, zs in ((1.38, -1), (4.62, 1)):
        m.put("home_vessel", 2.5, z, 0, 7, y_off=0.74, size=0.9)
        m.put("home_vessel", 2.68, z + zs * 0.12, 0, 4, y_off=0.74)
    # mitt på bordet
    for z, kv, extra in ((1.75, 11, {}), (2.0, 5, {}), (2.25, 8, {"color": GLAZE_CREAM}), (2.55, 9, {}),
                         (2.8, 0, {}), (3.05, 11, {}), (3.3, 5, {}), (3.55, 2, {}), (3.8, 9, {}),
                         (4.05, 8, {"color": GLAZE_SAGE}), (4.3, 5, {}), (2.65, 11, {})):
        m.put("home_vessel", 2.5 + (0.06 if kv in (5, 9) else -0.04), z, 0, kv, y_off=0.74, **extra)
    # norra väggen: två vitrinskåp med böcker, tavla
    for x in (3.3, 4.1):
        m.on_wall("n", x, "home_shelf", 2, fill=0.7)
    pa(m, "n", 3.3, 0.33, "home_vessel", 1, 2.02, color=GLAZE_MINT)
    pa(m, "n", 4.1, 0.33, "home_vessel", 0, 2.02)
    tavla(m, "n", 1.7, sub=0, y=1.6, w=0.7, h=0.5, v=0)
    # södra väggen: skänk med baren under och bredvid fönstret
    m.on_wall("s", 4.0, "home_media_bench", 1)
    for along, ut, kv in ((3.4, 0.38, 5), (3.55, 0.42, 5), (3.7, 0.36, 9), (3.95, 0.45, 4), (4.08, 0.36, 4),
                          (4.21, 0.45, 4), (4.34, 0.36, 4), (4.6, 0.4, 11)):
        pa(m, "s", along, ut, "home_vessel", kv, 0.48)
    tavla(m, "s", 4.15, sub=3, y=1.55, w=0.6, h=0.45, v=0)
    m.put("home_vessel", 1.1, 5.55, 0, 10, size=1.7)
    tavla(m, "e", 3.5, sub=10, y=1.6, w=0.45, h=0.6, v=0)
    klocka(m, "n", 0.95, y=1.95, rim="white", time="20:45")
    fonster(m, curtain=LINEN)

    # ===== vardagsrummet: tv-vägg i väster (dörren till matsalen i norr), soffa under fönstren i öster
    for z in (1.95, 4.65):
        v.on_wall("w", z, "home_shelf", 0, fill=0.45)
        pa(v, "w", z, 0.24, "home_vessel", 1 if z < 3 else 0, 2.02, color=GLAZE_YELLOW)
    v.on_wall("w", 3.3, "home_media_bench", 0)
    x, z = mot(v, "w", 3.3, 0.3)
    v.put("home_tv", x, z, 90, 0, on=True, base_y=0.45)
    for along, kind, kv in ((2.55, "home_electronics", 2), (4.05, "home_electronics", 2)):
        pa(v, "w", along, 0.3, kind, kv, 0.45)
    pa(v, "w", 2.8, 0.3, "home_vessel", 11, 0.45)
    for along, ut, kv in ((2.95, 0.42, 4), (3.6, 0.44, 4), (3.72, 0.4, 5), (3.5, 0.36, 4), (2.68, 0.42, 8)):
        pa(v, "w", along, ut, "home_vessel", kv, 0.45, **({"color": GLAZE_CREAM} if kv == 8 else {}))
    pa(v, "w", 3.85, 0.3, "home_vessel", 1, 0.45, color=GLAZE_SAGE)
    tavla(v, "w", 3.3, sub=0, y=1.9, w=0.8, h=0.4, v=0)
    v.put("home_lamp", 0.45, 5.5, 0, 0, color=SHADE_WHITE)           # golvlampa i hörnet vid tv-väggen
    v.put("home_lamp", 4.1, 3.0, 0, 3, place="ceiling", hang_m=0.2)
    v.put("home_lamp", 3.25, 3.0, 0, 2, place="ceiling", hang_m=0.35, color=SHADE_WHITE)
    # soffan i öster mellan och under fönstren (z 0,875-2,125 och 3,875-5,125), sidobord och golvlampor
    v.on_wall("e", 3.0, "home_sofa", 0, color=SOFA_SAND, accent=SHADE_SAGE)
    for z in (1.6, 4.4):
        x, _ = mot(v, "e", z, 0.4)
        v.put("home_nightstand", x, z, -90, 2)
        v.put("home_vessel", x + 0.02, z - 0.04, 0, 11, y_off=0.5)
        v.put("home_vessel", x - 0.12, z + 0.13 * (1 if z < 3 else -1), 0, 4, y_off=0.5)
    v.put("home_lamp", 5.0, 0.45, 0, 0, color=SHADE_WHITE)
    v.put("home_lamp", 5.0, 5.55, 0, 0, color=SHADE_YELLOW)
    tavla(v, "e", 3.0, sub=0, y=1.6, w=0.9, h=0.55, v=0)
    # glasbordet
    v.put("home_coffee_table", 3.6, 3.0, 90, 1)
    v.put("rug", 3.6, 3.0, 0, 2, w=2.2, d=2.2, color=RUG_LIGHT)
    for dx, dz, kv in ((-0.15, -0.3, 4), (0.1, -0.35, 4), (-0.12, 0.32, 4), (0.12, 0.3, 4), (0.0, -0.05, 2),
                       (0.05, 0.12, 5), (-0.1, 0.1, 11), (0.14, -0.12, 3), (-0.15, -0.5, 8), (0.12, 0.5, 0),
                       (-0.14, 0.52, 11), (0.15, -0.52, 9)):
        v.put("home_vessel", 3.6 + dx, 3.0 + dz, 0, kv, y_off=0.42)
    v.put("home_electronics", 3.5, 2.8, 90, 6, y_off=0.42)
    # norra väggen: ekbyrån med spegel som bar
    v.on_wall("n", 3.0, "home_dresser", 1)
    for along, ut, kv in ((2.7, 0.36, 5), (2.82, 0.44, 5), (2.97, 0.36, 9), (3.12, 0.45, 4), (3.24, 0.37, 4),
                          (3.32, 0.47, 3)):
        pa(v, "n", along, ut, "home_vessel", kv, 0.9)
    tavla(v, "n", 1.7, sub=3, y=1.55, w=0.5, h=0.4, v=0)
    tavla(v, "n", 4.3, sub=0, y=1.55, w=0.5, h=0.4, v=0)
    klocka(v, "n", 1.0, y=1.9, rim="oak", time="20:45")
    # södra väggen: bokhyllor i ek och en krukväxt
    for x in (2.3, 3.1):
        v.on_wall("s", x, "home_shelf", 1, fill=0.75)
    pa(v, "s", 2.3, 0.33, "home_vessel", 10, 2.02, size=0.8)
    v.put("home_vessel", 1.2, 5.55, 0, 10, size=1.8)
    fonster(v, curtain=LINEN)
    b.view("Långbordet", "matsal", (4.25, 3.0), (0.0, 3.0), scale=3.2, view_m=3.6)
    b.view("Soffan", "vardag", (1.8, 3.0), (5.4, 3.0), scale=2.9, view_m=3.4, screen_bottom_m=0.25)
    b.view("Tv-väggen", "vardag", (2.8, 3.0), (0.0, 3.0), scale=2.8, view_m=3.2, screen_bottom_m=0.2)
    return b.save()


# ---------------------------------------------------------------------------------------------------- butik
def butik() -> dict:
    """Prylbutiken (second hand), 7 x 5,6 m: bokhyllor och vitrinskåp längs norra väggen, gamla möbler fulla av
    lampor, kärl, radioapparater och högtalare längs västra, disk med kassa längs östra, loppisbord mitt i rummet,
    tavlor och väggklockor tätt på väggarna. Skyltfönster mot gatan i söder."""
    b = Bana("butik", "Prylbutiken", seed="0xb071")
    r = b.room("butik", (0, 0, 7.0, 5.6), "living", windows=("s",), count=2, wall=BUTTER_WALL, floor=ASH)
    # fönstren i söder: x 1,125-2,375 och 4,625-5,875
    shades = [SHADE_WHITE, SHADE_YELLOW, SHADE_SAGE, [0.95, 0.85, 0.7], [0.88, 0.92, 0.86]]
    glaze = [GLAZE_SAGE, GLAZE_CREAM, GLAZE_MINT, GLAZE_YELLOW, GLAZE_WHITE]
    # --- norra väggen: fem hyllor (vit, vitrinskåp, ek ...) med kärl ovanpå; ekbyrå med spegel; golvlampor
    for i, (x, sv, fill) in enumerate(((0.75, 0, 0.6), (1.55, 2, 0.5), (2.35, 1, 0.65), (3.15, 0, 0.55),
                                       (3.95, 2, 0.5))):
        r.on_wall("n", x, "home_shelf", sv, fill=fill)
    for x, kv, extra in ((0.62, 1, {"color": GLAZE_SAGE}), (0.88, 9, {}), (1.45, 0, {}), (1.7, 8, {"color": GLAZE_CREAM}),
                         (2.25, 1, {"color": GLAZE_YELLOW, "size": 1.3}), (2.5, 3, {}), (3.05, 11, {}),
                         (3.28, 1, {"color": GLAZE_MINT, "size": 0.8}), (3.85, 9, {}), (4.08, 2, {})):
        pa(r, "n", x, 0.33, "home_vessel", kv, 2.02, **extra)
    r.on_wall("n", 5.0, "home_dresser", 1)
    pa(r, "n", 4.8, 0.34, "home_lamp", 1, 0.9, color=SHADE_YELLOW)
    pa(r, "n", 5.12, 0.34, "home_decor", 3, 0.9)
    pa(r, "n", 5.25, 0.47, "home_decor", 2, 0.9)
    r.put("home_lamp", 5.85, 0.45, 0, 0, color=SHADE_WHITE)
    r.put("home_lamp", 6.4, 0.45, 0, 0, color=SHADE_SAGE)
    klocka(r, "n", 5.0, y=2.15, rim="oak", time="11:05")
    tavla(r, "n", 6.1, sub=3, y=1.85, w=0.4, h=0.3, v=0)
    # --- östra väggen: tv-bänk med radioapparater och högtalare, disken med kassan
    r.on_wall("e", 1.55, "home_media_bench", 1)
    for along, ut, kind, kv in ((0.95, 0.36, "home_electronics", 2), (1.3, 0.38, "home_electronics", 5),
                                (1.65, 0.4, "home_vessel", 1), (1.85, 0.37, "home_decor", 0),
                                (2.15, 0.36, "home_electronics", 2)):
        pa(r, "e", along, ut, kind, kv, 0.48, **({"color": GLAZE_SAGE} if kind == "home_vessel" else {}))
    r.kitchen("e", 2.6, [(0, 0.8), (0, 0.8), (0, 0.6)], color="white", counter="birch", uppers=False, tiles=False)
    r.counter_item("e", 2.95, "home_electronics", 3, depth=0.4, on=True)
    r.counter_item("e", 3.3, "home_electronics", 4, depth=0.3, on=True)
    r.counter_item("e", 3.65, "home_electronics", 5, depth=0.35)
    r.counter_item("e", 3.95, "home_decor", 0, depth=0.3)
    r.counter_item("e", 4.15, "home_vessel", 0, depth=0.35)
    r.counter_item("e", 4.35, "home_vessel", 6, depth=0.42, color=GLAZE_YELLOW)
    r.counter_item("e", 4.55, "home_lamp", 1, depth=0.42, color=SHADE_WHITE)
    for along, depth, kind, kv, extra in ((2.75, 0.45, "home_vessel", 1, {"color": GLAZE_MINT}),
                                          (3.15, 0.5, "home_decor", 4, {}), (3.45, 0.5, "home_vessel", 3, {}),
                                          (3.85, 0.5, "home_vessel", 9, {}), (4.3, 0.3, "home_vessel", 7, {}),
                                          (4.0, 0.52, "home_decor", 3, {})):
        r.counter_item("e", along, kind, kv, depth=depth, **extra)
    r.put("home_lamp", 6.55, 5.1, 0, 0, color=SHADE_YELLOW)       # golvlampa till salu vid disken
    r.put("home_vessel", 6.6, 2.4, 0, 10, size=1.4)
    for along, y, sub, w, h in ((0.95, 1.45, 0, 0.4, 0.3), (1.55, 1.7, 3, 0.6, 0.45), (2.15, 1.4, 11, 0.3, 0.4),
                                (3.1, 1.75, 0, 0.5, 0.35), (4.3, 1.75, 10, 0.5, 0.35)):
        tavla(r, "e", along, sub=sub, y=y, w=w, h=h, v=0)
    klocka(r, "e", 2.15, y=2.05, rim="white", time="11:05")
    klocka(r, "e", 3.7, y=1.8, rim="oak", time="04:40")
    klocka(r, "e", 4.9, y=1.6, rim="black", time="08:20")
    # --- västra väggen: vit byrå, ekskänk, två sängbord, golvlampa; tavlor och klockor tätt ovanför
    r.on_wall("w", 1.0, "home_dresser", 0)
    for along, ut, kind, kv, extra in ((0.6, 0.36, "home_lamp", 1, {"color": SHADE_SAGE}),
                                       (0.95, 0.32, "home_vessel", 1, {"color": GLAZE_CREAM}),
                                       (1.08, 0.48, "home_vessel", 4, {}), (1.2, 0.36, "home_vessel", 9, {}),
                                       (1.42, 0.36, "home_electronics", 5, {}), (0.85, 0.5, "home_decor", 4, {})):
        pa(r, "w", along, ut, kind, kv, 0.78, **extra)
    r.on_wall("w", 2.6, "home_media_bench", 1)
    for along, ut, kind, kv, extra in ((1.95, 0.36, "home_electronics", 2, {}), (2.25, 0.4, "home_vessel", 7, {}),
                                       (2.45, 0.35, "home_lamp", 1, {"color": SHADE_YELLOW}),
                                       (2.75, 0.4, "home_vessel", 8, {"color": GLAZE_MINT}),
                                       (2.95, 0.36, "home_decor", 1, {}), (3.25, 0.36, "home_electronics", 2, {})):
        pa(r, "w", along, ut, kind, kv, 0.48, **extra)
    r.on_wall("w", 3.75, "home_nightstand", 0)
    pa(r, "w", 3.75, 0.38, "home_lamp", 1, 0.55, color=[0.95, 0.85, 0.7])
    r.on_wall("w", 4.3, "home_nightstand", 1)
    pa(r, "w", 4.22, 0.34, "home_vessel", 0, 0.52)
    pa(r, "w", 4.4, 0.42, "home_decor", 6, 0.52)
    r.put("home_lamp", 0.4, 5.05, 0, 0, color=SHADE_YELLOW)
    for along, y, sub, w, h, fv in ((0.55, 1.5, 0, 0.35, 0.45, 0), (1.05, 1.65, 3, 0.55, 0.4, 1),
                                    (1.5, 1.4, 11, 0.25, 0.35, 0), (2.1, 1.35, 0, 0.45, 0.3, 1), (2.45, 1.85, 10, 0.5, 0.35, 0),
                                    (3.0, 1.45, 0, 0.6, 0.45, 0), (3.7, 1.5, 3, 0.35, 0.3, 1), (4.3, 1.45, 0, 0.3, 0.4, 0)):
        tavla(r, "w", along, sub=sub, y=y, w=w, h=h, v=0 if fv == 0 or along > 3 else 1)
    klocka(r, "w", 1.65, y=2.0, rim="oak", time="02:50")
    klocka(r, "w", 3.35, y=2.05, rim="white", time="06:15")
    klocka(r, "w", 4.75, y=1.75, rim="oak", time="09:35")
    # --- loppisbordet mitt i rummet och ett runt bord med lampor och radio
    r.put("home_table", 2.3, 2.8, 0, 0)
    tbl = ((-0.75, -0.25, 4), (-0.62, -0.28, 4), (-0.5, -0.25, 4), (-0.7, -0.1, 3), (-0.56, -0.1, 3), (-0.6, 0.18, 9),
           (-0.35, 0.15, 7), (-0.15, -0.2, 0), (0.05, 0.1, 8), (0.25, -0.22, 2), (0.3, 0.2, 11), (0.5, -0.05, 1),
           (0.65, 0.22, 6), (0.75, -0.25, 6), (0.55, 0.32, 5), (-0.25, 0.32, 3), (0.12, -0.32, 9), (-0.4, -0.1, 6))
    for i, (dx, dz, kv) in enumerate(tbl):
        extra = {"color": glaze[i % 5]} if kv in (1, 6, 8) else {}
        r.put("home_vessel", 2.3 + dx, 2.8 + dz, 0, kv, y_off=0.74, **extra)
    r.put("home_table", 5.3, 1.45, 0, 1)
    for dx, dz, kind, kv, extra in ((-0.25, -0.15, "home_lamp", 1, {"color": shades[3]}),
                                    (0.25, -0.2, "home_lamp", 1, {"color": shades[2]}),
                                    (0.05, 0.25, "home_electronics", 5, {}), (-0.3, 0.25, "home_decor", 0, {}),
                                    (0.35, 0.2, "home_vessel", 0, {})):
        r.put(kind, 5.3 + dx, 1.45 + dz, 0, kv, y_off=0.74, **extra)
    # --- södra väggen: lågt bord under västra fönstret, bokhylla mellan fönstren, stolar till salu
    x, z = mot(r, "s", 1.75, 0.47)
    r.put("home_coffee_table", x, z, 0, 2)
    for dx, kv in ((-0.35, 1), (-0.12, 11), (0.12, 9), (0.35, 8)):
        r.put("home_vessel", x + dx, z, 0, kv, y_off=0.35, **({"color": GLAZE_SAGE} if kv in (1, 8) else {}))
    r.on_wall("s", 3.5, "home_shelf", 1, fill=0.7)
    pa(r, "s", 3.45, 0.33, "home_electronics", 5, 2.02)
    r.put("home_chair", 4.95, 5.0, 160, 0)
    r.put("home_chair", 5.6, 5.0, 200, 1)
    for x, z, c in ((1.6, 1.6, SHADE_WHITE), (3.3, 2.9, SHADE_YELLOW), (5.1, 3.6, SHADE_WHITE)):
        r.put("home_lamp", x, z, 0, 3, place="ceiling", hang_m=0.35)
    fonster(r, curtain=None)
    b.view("Hyllorna", "butik", (2.8, 4.55), (2.8, 0.0), scale=3.2, view_m=3.6)
    b.view("Disken", "butik", (4.3, 3.4), (7.0, 3.4), scale=2.7, view_m=3.4, screen_bottom_m=0.2)
    b.view("Möblerna", "butik", (4.4, 2.8), (0.0, 2.8), scale=3.2, view_m=3.6)
    return b.save()


BANOR: dict = {"hotell": hotell, "kafe": kafe, "fest": fest, "butik": butik}
