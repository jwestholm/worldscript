"""Rumsmallar för PANG2!-banor: ett rum av en viss sort i valfri bredd, möblerat som ett vanligt svenskt hem.

Används av tools/text_to_game.py (en mening -> en bana) men går att använda i vilket recept som helst:

    from banlib import Bana
    import rumsmallar as rm
    b = Bana("mitt", "Mitt hem", seed="0x1234")
    rm.bygg(b, [("vardagsrum", {}), ("kok", {"luckor": "sage"})], bredd=4.8)
    b.save()

Varje rum är `bredd` x 4,6 m med fönster i söder (bakom skytten) och en vy genom duken mot norra väggen, där det
mesta står. Allt följer banlibs färgregel och regeln om inga människor. Mallarna lägger dukens plan 0,6 m innanför
fönsterväggen och inga möbler närmare den än 0,75 m (tools/range_cuts.gd ska ge 0).
"""
from __future__ import annotations

from banlib import WHITE, BIRCH, ASH, SAGE_WALL, BUTTER_WALL, MINT_WALL, SKY_WALL

DJUP = 4.6
DORR_Z = 3.4      # dörren mellan två rum (mitt i öppningen, meter från norra väggen): sidoväggarna fria 2,9-3,9
SOFA = {"salvia": [0.74, 0.8, 0.72], "sand": [0.86, 0.82, 0.72], "ljusgrå": [0.8, 0.82, 0.82], "smör": [0.93, 0.86, 0.62]}
LINEN = [0.9, 0.87, 0.8]
RUG = [0.85, 0.83, 0.76]
SHADE = [0.94, 0.93, 0.9]
SHADE_YELLOW = [0.96, 0.88, 0.55]
PELARGON = [0.95, 0.55, 0.62]
VAGG = {"vit": WHITE, "grön": SAGE_WALL, "gul": BUTTER_WALL, "mint": MINT_WALL, "blå": SKY_WALL}
LUCKOR = {"vit": "white", "grön": "sage", "gul": "butter"}
SHELF_TOP = 2.02
BENCH_WHITE = 0.45
BENCH_OAK = 0.48
TABLE = 0.74

NAMN = {"vardagsrum": "Vardagsrummet", "kok": "Köket", "sovrum": "Sovrummet", "arbetsrum": "Arbetsrummet"}
TYP = {"vardagsrum": "living", "kok": "kitchen", "sovrum": "bedroom", "arbetsrum": "room"}


def _fonster(r):
    r.put("radiator", 0, 0, 0, 0, place="each_window", condition=0.0)
    r.put("curtains", 0, 0, 0, 0, place="each_window", fabric=True, valance=False, color=LINEN)
    r.put("potted_plant", 0, 0, 0, 0, place="window_sill", sill_offset_m=0.3, flower_color=PELARGON)


def _tavla(r, x, sub, w=0.5, h=0.38, v=8, y=1.6, wall="n"):
    if wall == "n":
        return r.put("picture", x, 0.01, 0, v, hang_y=y, dust=0.0, pane=True, subject=sub, width_m=w, height_m=h)
    if wall == "w":
        return r.put("picture", 0.01, x, 90, v, hang_y=y, dust=0.0, pane=True, subject=sub, width_m=w, height_m=h)
    return r.put("picture", r.w - 0.01, x, -90, v, hang_y=y, dust=0.0, pane=True, subject=sub, width_m=w, height_m=h)


def vardagsrum(r, o: dict) -> None:
    """Tv-väggen i norr (tv-bänk, tv, bokhyllor på sidorna), soffa med ryggen mot skytten, soffbord och matta,
    skänk med lampor mot västra väggen."""
    w = r.w
    c = w * 0.5
    r.on_wall("n", c, "home_media_bench", 0)
    if o.get("tv", True):
        r.put("home_tv", c, 0.2, 0, 1 if w >= 4.6 else 0, on=True, base_y=BENCH_WHITE)
        r.put("home_electronics", c - 0.55, 0.22, 0, 0, y_off=BENCH_WHITE)
        r.put("home_electronics", c + 0.6, 0.22, 0, 4, y_off=BENCH_WHITE)
    r.put("home_vessel", c - 0.85, 0.25, 0, 11, y_off=BENCH_WHITE)
    r.put("home_decor", c + 0.85, 0.2, 0, 4, y_off=BENCH_WHITE)
    if o.get("bokhyllor", True):
        r.on_wall("n", 0.55, "home_shelf", 0, fill=0.85)
        r.on_wall("n", w - 0.55, "home_shelf", 1, fill=0.8)
        r.put("home_vessel", 0.5, 0.18, 0, 1, y_off=SHELF_TOP, color=[0.78, 0.86, 0.78])
        r.put("home_vessel", w - 0.5, 0.18, 0, 10, y_off=SHELF_TOP, size=0.8)
    # soffan vänd mot tv:n, ryggen mot skytten; soffbord och matta emellan
    sz = DJUP - 1.35
    r.put("home_sofa", c, sz, 180, 0, color=SOFA.get(o.get("soffa", "sand"), SOFA["sand"]), accent=SHADE_YELLOW)
    r.put("home_coffee_table", c, sz - 1.05, 0, 0)
    for dx, dz, v in ((-0.15, -0.08, 11), (0.12, 0.08, 2), (0.2, -0.12, 4), (-0.1, 0.12, 3)):
        r.put("home_vessel", c + dx, sz - 1.05 + dz, 0, v, y_off=0.45)
    r.put("home_electronics", c + 0.05, sz - 1.25, 20, 6, y_off=0.45)
    r.put("rug", c, sz - 0.9, 0, 1, w=min(2.8, w - 1.4), d=1.7, color=RUG)
    # skänken mot västra väggen med lampor och vaser; tavlor ovanför
    r.on_wall("w", 1.9, "home_media_bench", 1)
    r.put("home_lamp", 0.22, 1.35, 0, 1, y_off=BENCH_OAK, color=SHADE)
    r.put("home_lamp", 0.22, 2.45, 0, 1, y_off=BENCH_OAK, color=SHADE_YELLOW)
    r.put("home_vessel", 0.2, 1.7, 0, 0, y_off=BENCH_OAK)
    r.put("home_vessel", 0.22, 2.05, 0, 8, y_off=BENCH_OAK)
    _tavla(r, 1.5, 0, 0.6, 0.45, 9, 1.55, "w")
    _tavla(r, 2.3, 10, 0.4, 0.5, 8, 1.6, "w")
    # östra väggen: golvlampa, krukväxt, klocka
    r.put("home_lamp", w - 0.4, 1.0, 0, 0, color=SHADE)
    r.put("potted_plant", w - 0.4, 2.3, 0, 2, flower_color=PELARGON)
    r.put("home_clock", w - 0.01, 1.9, -90, None, hang_y=1.8, rim="oak", time="19:20")
    for i in range(int(o.get("lampor", 1))):
        r.put("home_lamp", c + (i - (int(o.get("lampor", 1)) - 1) * 0.5) * 1.2, 1.8, 0, 2 if i % 2 == 0 else 3,
              place="ceiling", color=SHADE)
    if o.get("vaxter", False):
        r.put("home_vessel", 0.35, 0.35, 0, 10, size=1.5)
        r.put("potted_plant", w - 1.1, 0.35, 0, 0, flower_color=PELARGON)
    _fonster(r)


def kok(r, o: dict) -> None:
    """Köksraden längs norra väggen (kyl, lådor, diskbänk, spis med fläkt, lådor), runt matbord med stolar framför."""
    w = r.w
    sek = [(5, 0.6), (0, 0.6), (1, 0.8), (2, 0.6)]
    pos = 0.2 + sum(s[1] for s in sek)
    while pos + 0.6 <= w - 0.2:
        sek.append((0, 0.6))
        pos += 0.6
    r.kitchen("n", 0.2, sek, color=LUCKOR.get(o.get("luckor", "vit"), o.get("luckor", "white")),
              counter="birch" if o.get("trä", False) else "white_stone", fridge=o.get("kyl", "steel"))
    r.counter_item("n", 1.1, "kitchen_appliance", 3)
    r.counter_item("n", 1.45, "home_vessel", 6, depth=0.25)
    r.counter_item("n", 2.85, "kitchen_appliance", 1)
    if pos > 3.6:
        r.counter_item("n", 3.35, "kitchen_appliance", 2)
        r.counter_item("n", 3.7, "kitchen_appliance", 8, depth=0.32)
    # runt matbord med tre stolar, dukat
    tx, tz = w * 0.5, DJUP - 2.0
    r.put("home_table", tx, tz, 0, 1)
    r.put("home_chair", tx - 0.75, tz, 90, 1)
    r.put("home_chair", tx + 0.75, tz, -90, 1)
    r.put("home_chair", tx, tz - 0.72, 0, 1)
    for dx, dz, v in ((-0.2, 0.1, 7), (0.22, 0.05, 7), (0.0, -0.18, 3), (0.05, 0.05, 8), (-0.05, -0.02, 0)):
        r.put("home_vessel", tx + dx, tz + dz, 0, v, y_off=TABLE)
    r.put("home_lamp", tx, tz, 0, 3, place="ceiling", hang_m=0.9)
    r.put("home_clock", 0.01, 2.6, 90, None, hang_y=1.85, rim="white", time="07:45")
    r.put("potted_plant", w - 0.4, 2.3, 0, 2, flower_color=PELARGON)
    _fonster(r)


def sovrum(r, o: dict) -> None:
    """Dubbelsäng med gaveln mot norra väggen, sängbord och lampor på båda sidor, tavla över sängen, garderob och
    byrå mot sidoväggarna, matta."""
    w = r.w
    c = w * 0.5
    r.on_wall("n", c, "home_bed", 0, color=[0.86, 0.84, 0.78], duvet_color=[0.92, 0.94, 0.95])
    for x in (c - 1.15, c + 1.15):
        r.on_wall("n", x, "home_nightstand", 0)
        r.put("home_lamp", x, 0.25, 0, 1, y_off=0.55, color=SHADE)
    r.put("home_decor", c - 1.25, 0.3, 0, 0, y_off=0.55)
    r.put("home_decor", c + 1.05, 0.3, 0, 3, y_off=0.55)
    _tavla(r, c, 0, 1.0, 0.55, 9, 1.65)
    r.put("rug", c, 2.6, 0, 1, w=2.2, d=1.5, color=RUG)
    r.on_wall("e", 1.0, "home_wardrobe", 2)
    r.on_wall("w", 2.3, "home_dresser", 0)
    r.put("home_vessel", 0.25, 2.0, 0, 1, y_off=0.78, color=[0.94, 0.9, 0.78])
    r.put("home_decor", 0.25, 2.5, 90, 2, y_off=0.78)
    r.put("home_decor", 0.25, 2.75, 90, 6, y_off=0.78)
    _tavla(r, 2.3, 11, 0.4, 0.5, 8, 1.6, "w")
    r.put("home_lamp", c, 2.0, 0, 3, place="ceiling")
    _fonster(r)


def arbetsrum(r, o: dict) -> None:
    """Skrivbord mot norra väggen med stol, dator och lampa, bokhyllor på båda sidor, hylla och tavlor."""
    w = r.w
    c = w * 0.5
    r.on_wall("n", c, "home_table", 2)
    r.put("home_chair", c, 0.95, 180, 2)
    r.put("home_electronics", c - 0.15, 0.36, 0, 3, y_off=TABLE)
    r.put("home_lamp", c + 0.55, 0.25, 0, 1, y_off=TABLE, color=SHADE_YELLOW)
    r.put("home_vessel", c + 0.3, 0.45, 0, 6, y_off=TABLE, color=[0.95, 0.8, 0.55])
    r.put("home_decor", c - 0.6, 0.3, 0, 1, y_off=TABLE)
    for x in (0.55, w - 0.55):
        r.on_wall("n", x, "home_shelf", 0, fill=0.9)
    r.on_wall("w", 2.2, "home_shelf", 1, fill=0.75)
    _tavla(r, c - 0.45, 3, 0.4, 0.5, 8, 1.7)
    _tavla(r, c + 0.45, 11, 0.4, 0.5, 9, 1.7)
    r.put("potted_plant", w - 0.4, 2.4, 0, 0, flower_color=PELARGON)
    r.put("home_lamp", c, 1.8, 0, 2, place="ceiling", color=SHADE)
    _fonster(r)


MALLAR = {"vardagsrum": vardagsrum, "kok": kok, "sovrum": sovrum, "arbetsrum": arbetsrum}


def bygg(b, rum: list, bredd: float = 4.8, vagg: str = "vit", golv: str = "björk") -> None:
    """Rummen i en rad från väster till öster med en dörr emellan, ett rum per (sort, val). En vy per rum."""
    x0 = 0.0
    for i, (sort, o) in enumerate(rum):
        rid = f"{sort}{i}" if [s for s, _ in rum].count(sort) > 1 else sort
        wall = VAGG.get(o.get("vagg", vagg), WHITE)
        r = b.room(rid, (x0, 0, x0 + bredd, DJUP), TYP[sort], windows=("s",), count=1 if bredd < 4.6 else 2,
                   wall=wall, floor=ASH if golv == "ask" else BIRCH)
        MALLAR[sort](r, o)
        if i > 0:
            b.door((x0, DORR_Z), w=0.9)
        b.view(NAMN[sort], rid, (bredd * 0.5, DJUP - 0.6), (bredd * 0.5, 0.0), scale=min(3.4, bredd * 0.66),
               view_m=3.4)
        x0 += bredd
