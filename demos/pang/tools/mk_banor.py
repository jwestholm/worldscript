"""PANG2!:s banor 2-10 (bana 1 är lägenheten, mk_lagenhet.py). Kör: python3 demos/pang/tools/mk_banor.py [id ...]

Varje bana är ett hem eller en lokal som de ser ut i Sverige (referenser: ljusa skandinaviska rum med vita väggar och
ljust trä, IKEA-kök med vita eller ljusa luckor, ljusa textilier). Priserna står i kindernas break.value_sek.
Färgerna följer skjutbanans färgguide (banlib.py vägrar spara annars).
"""
from __future__ import annotations

import sys

from banlib import (Bana, write_demo, WHITE, OFFWHITE, SAGE_WALL, BUTTER_WALL, MINT_WALL, SKY_WALL, BIRCH, ASH, PINE,
                    LIGHT_GREY)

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


def etta() -> dict:
    """Studentettan, 1 rok 28 m²: säng och skrivbord vid fönstret, kokvrå längs ena väggen, liten soffa."""
    b = Bana("etta", "Studentettan", seed="0x5e11")
    r = b.room("rum", (0, 0, 5.6, 4.4), "living", windows=("n",), count=1, wall=WHITE, floor=BIRCH)
    # kokvrå längs östra väggen: kyl, diskbänk, spis, bänkskåp
    r.kitchen("e", 0.9, [(5, 0.6), (1, 0.8), (2, 0.6), (0, 0.6)], color="white", counter="birch", fridge="integrated")
    r.counter_item("e", 1.55, "kitchen_appliance", 3)
    r.counter_item("e", 2.9, "kitchen_appliance", 1)
    r.counter_item("e", 3.15, "kitchen_appliance", 2)
    r.counter_item("e", 1.85, "home_vessel", 6, depth=0.25)
    r.counter_item("e", 2.65, "kitchen_appliance", 8, depth=0.32)
    # säng med gaveln mot västra väggen och sängbord på båda sidor; skrivbord under fönstret i norr
    r.put("home_bed", 1.05, 2.6, 90, 1, duvet_color=[0.82, 0.88, 0.94])
    r.put("home_nightstand", 0.25, 1.75, 90, 2)
    r.put("home_lamp", 0.25, 1.75, 0, 1, y_off=0.5, color=SHADE_WHITE)
    r.put("home_nightstand", 0.25, 3.45, 90, 1)
    r.put("home_decor", 0.22, 3.4, 90, 0, y_off=0.52)
    r.put("home_decor", 0.28, 3.55, 80, 1, y_off=0.52)
    r.put("home_table", 2.8, 0.36, 0, 2)
    r.put("home_chair", 2.8, 0.95, 180, 2)
    r.put("home_electronics", 2.65, 0.36, 0, 3, y_off=0.74)
    r.put("home_lamp", 3.38, 0.25, 0, 1, y_off=0.74, color=SHADE_YELLOW)
    r.put("home_vessel", 3.1, 0.45, 0, 6, y_off=0.74, color=[0.95, 0.8, 0.55])
    r.put("home_decor", 2.25, 0.3, 0, 1, y_off=0.74)
    r.on_wall("n", 4.6, "home_shelf", 0, fill=0.75)
    r.on_wall("n", 1.2, "home_shelf", 0, fill=0.6)
    r.put("home_vessel", 4.6, 0.2, 0, 10, y_off=2.02)
    # soffa mot södra väggen, soffbord och virkad matta framför
    r.put("home_sofa", 3.45, 4.0, 180, 2, color=SOFA_SAGE, accent=[0.96, 0.88, 0.55])
    r.put("home_coffee_table", 3.1, 3.05, 0, 2)
    r.put("home_vessel", 2.95, 3.0, 0, 4, y_off=0.42)
    r.put("home_vessel", 3.25, 3.1, 0, 5, y_off=0.42)
    r.put("home_vessel", 3.1, 2.9, 0, 11, y_off=0.42)
    r.put("home_electronics", 3.3, 2.95, 30, 6, y_off=0.42)
    r.put("rug", 3.0, 3.0, 0, 2, w=1.6, d=1.6, color=RUG_LIGHT)
    r.put("potted_plant", 0, 0, 0, 0, place="window_sill", sill_offset_m=0.3)
    r.put("picture", 0.01, 2.6, 90, 9, hang_y=1.45, dust=0.0, pane=True, subject=0, width_m=0.7, height_m=0.5)
    r.put("picture", 2.6, 4.39, 180, 8, hang_y=1.6, dust=0.0, pane=True, subject=3, width_m=0.5, height_m=0.4)
    r.put("home_clock", 1.4, 4.39, 180, None, hang_y=1.75, rim="white", time="23:10")
    r.put("home_lamp", 2.8, 2.2, 0, 3, place="ceiling")
    r.put("radiator", 0, 0, 0, 0, place="each_window", condition=0.0)
    r.put("curtains", 0, 0, 0, 0, place="each_window", fabric=True, valance=False, color=LINEN)
    b.view("Sängen", "rum", (4.65, 2.3), (0.0, 2.3), scale=2.9, view_m=3.4)
    b.view("Kokvrån", "rum", (2.5, 2.3), (5.6, 2.3), scale=2.6, view_m=3.2)
    return b.save()


BANOR = {"etta": etta}
# banor 3-10 i egna filer (byggda parallellt): banor_a.py och banor_b.py har var sin BANOR
for _mod in ("banor_a", "banor_b"):
    try:
        BANOR.update(__import__(_mod).BANOR)
    except ModuleNotFoundError:
        pass


def main(argv) -> int:
    want = argv[1:] or list(BANOR.keys())
    out = []
    for k in BANOR:
        if k in want:
            out.append(BANOR[k]())
            print("ok", k)
    if not argv[1:]:
        # bana 1 = lägenheten (vyerna i demots "views")
        import json, os
        from banlib import ROOT
        d = json.load(open(os.path.join(ROOT, "demos", "pang", "demo.json")))
        first = {"name": "Lägenheten", "world": "lagenhet.json", "rooms": d["game_data"]["rooms"], "views": None}
        write_demo([first] + out)
    else:
        print("(demo.json lämnas orörd när bara vissa banor byggs)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
