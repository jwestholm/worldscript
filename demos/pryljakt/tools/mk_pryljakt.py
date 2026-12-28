#!/usr/bin/env python3
"""PRYLJAKT: mål dyker upp, med SKJUTPRYLAR:s bord och prylar (demos/skjutprylar/tools/mk_skjutprylar.py).

Skriver demos/pryljakt/worlds/garden.json och demo.json. Samma stationer, mått och prylar som SKJUTPRYLAR; spelet
(content/games/pryljakt) pekar ut en pryl i taget med en pil.

    python3 demos/pryljakt/tools/mk_pryljakt.py
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DEMO = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(os.path.dirname(DEMO), "skjutprylar", "tools"))
import mk_skjutprylar as sp  # noqa: E402

SAY = {"NALLEBJÖRN": "NALLETRÄFF!", "GLASFLASKA": "GLASKROSS!", "GULDBURK": "GULD!"}


def world(dist=sp.DIST_M, season="summer", seed="0x9a1c"):
    w = sp.world(dist, season, seed, world_id="pryljakt")
    w["title"] = "Pryljakt"
    return w


def demo(dist=sp.DIST_M, calls=7, time_s=5.0):
    d = sp.demo(dist)
    d["title"] = "PRYLJAKT"
    d["summary"] = ("Mål dyker upp: en pil pekar ut en pryl i taget på bordet 20 meter bort, och den ska träffas innan "
                    "tiden går ut. Snabbare träff ger mer, tiden krymper. Två spelare, var sin station.")
    d["game"] = "res://content/games/pryljakt/game.gd"
    gd = d["game_data"]
    gd.pop("shots", None)
    gd.update({"calls": calls, "time_s": time_s, "time_min_s": 3.0, "time_step_s": 0.3, "wait_s": [1.0, 2.0]})
    for t in gd["targets"]:
        t["say"] = SAY.get(t["name"], "")
    return d


if __name__ == "__main__":
    with open(os.path.join(DEMO, "worlds", "garden.json"), "w") as f:
        json.dump(world(), f, ensure_ascii=False, indent=1)
        f.write("\n")
    with open(os.path.join(DEMO, "demo.json"), "w") as f:
        json.dump(demo(), f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("skrev", os.path.relpath(DEMO))
