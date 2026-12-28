#!/usr/bin/env python3
"""SKJUTPRYLAR 3D: skjutbanans Skjutprylar (content/games/can_shootout_game.py) i WorldScript.

Skriver demos/skjutprylar/worlds/garden.json och demo.json. Sex skjutstationer på en ljus sommargräsmatta, var och en
med ett skjutbord (target_stand) i egen höjd och sidled och originalets sju mål i originalets ordning och storlek,
20 m från skytten. En spelare skjuter vid en station; matchen tar två, nästa match två andra (skjutbanans lagade hål
hamnar inte under nya mål). Mått som skjutbanan: ögat 165 cm, duken 105-175 cm, 6,3 m bort, skala 1 (skyttens
riktiga vinklar): 20 m bort syns 2,86 m brett och marken upp till ~1,97 m, därför bordshöjder 0,4-1,55 m.

    python3 demos/skjutprylar/tools/mk_skjutprylar.py

Funktionerna tar avstånd (10-45 m), skott, årstid och frö (tools/text_to_game.py: "skjutprylar på 30 meter, tre
skott var, vinter"). Bordshöjder och sidled följer vad duken visar på avståndet; 20 m ger originalets mått.
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
DEMO = os.path.dirname(HERE)
DIST_M = 20.0          # skyttens avstånd till målen (originalets standard)
WALL_M = 6.3           # skyttens avstånd till duken
TABLE_Z = 12.0
# originalets mål: namn, undertext, poäng, (kind, variant, data), sidled (m)
TARGETS = [
    ("MINIBURK", "Liten men dryg", 225, ("tin_can", 0, {}), -0.90),
    ("LÄSKBURK", "Klassikern", 125, ("tin_can", 1, {}), -0.60),
    ("GLASFLASKA", "Krossbart glas", 175, ("home_vessel", 9, {"size": 0.88}), -0.30),
    ("GULDBURK", "Helt onödigt blank", 300, ("tin_can", 2, {}), 0.0),
    ("NALLEBJÖRN", "Lösa armar, mjuk landning", 250, ("home_decor", 6, {"color": [0.98, 0.83, 0.3]}), 0.30),
    ("BÖNBURK XXL", "Stor. Inte smart.", 100, ("tin_can", 3, {}), 0.60),
    ("SARDINER", "Låg profil", 275, ("tin_can", 4, {}), 0.90),
]
SAY = {"NALLEBJÖRN": "NALLETRÄFF!", "GLASFLASKA": "GLASKROSS!", "BÖNBURK XXL": "BÖNOR ÖVERALLT!",
       "SARDINER": "SARDINTRÄFF!", "GULDBURK": "GULD!"}
# stationerna: bordets höjd (m) och sidled (m) mot vyns mitt; olika nog att träffarna inte hamnar i samma hål
STATIONS = [(0.55, -0.30), (1.20, 0.35), (0.40, 0.10), (1.50, -0.40), (0.85, 0.40), (1.05, -0.10)]
SPACING = 8.0
X0 = 10.0
EYE_M, SCREEN_LO_M, SCREEN_HI_M = 1.65, 1.05, 1.75


def layout(dist):
    """Bordshöjd och sidled per station, och målens sidled, för avståndet: inom det duken visar där (marken syns
    upp till ögat - 0,6 * d / 6,3, himlen börjar vid ögat + 0,1 * d / 6,3, poängraden tar dukens översta 13 %)."""
    lo = max(0.4, EYE_M - (EYE_M - SCREEN_LO_M) * dist / WALL_M + 0.1)
    # överst: spelets ljusa poängrad täcker dukens översta 13 %; nallen (0,25 m) ska stå helt under den
    hud_m = 0.13 * (SCREEN_HI_M - SCREEN_LO_M)
    hi = min(1.5, EYE_M + (SCREEN_HI_M - EYE_M - hud_m) * dist / WALL_M - 0.36)
    side_k = min(1.0, dist / DIST_M)
    st = [(round(lo + (h - 0.4) / 1.1 * (hi - lo), 3), round(side * side_k, 3)) for h, side in STATIONS]
    return st, side_k


def world(dist=DIST_M, season="summer", seed="0x5c4a", world_id="skjutprylar"):
    """decor false: en klippt gräsmatta (grästuvor framför bordet skymde målen och tog skotten)."""
    stations, side_k = layout(dist)
    layers = [{"use": "terrain.heightfield", "id": "terrain", "params": {"height_m": 0.0, "detail_m": 0.03, "edge_rise_m": 4}},
              {"use": "vegetation.forest", "id": "trees", "params": {"tree_count": 0, "border_m": 30, "border_density": 0.55,
               "species": [{"kind": "broadleaf", "share": 0.5, "patch": 0.3}, {"kind": "birch", "share": 0.5, "patch": 0.5}]}}]
    for k, (h, side) in enumerate(stations):
        cx = X0 + SPACING * k + side
        layers.append({"use": "structure.place", "id": "st%d_bord" % k,
                       "params": {"kind": "target_stand", "at": [[cx, TABLE_Z, 0]],
                                  "data": {"height_m": h, "width_m": round(max(1.2, 2.3 * side_k), 2)}}})
        groups = {}
        for i, (_n, _s, _p, (kind, var, data), lat) in enumerate(TARGETS):
            key = (kind, json.dumps(data, sort_keys=True))
            groups.setdefault(key, {"kind": kind, "data": dict(data, lift_m=h), "at": [], "idx": []})
            groups[key]["at"].append([round(cx + lat * side_k, 3), TABLE_Z, 0, var])
            groups[key]["idx"].append(i)
        for gi, g in enumerate(groups.values()):
            layers.append({"use": "structure.place", "id": "st%d_mal%d" % (k, gi),
                           "params": {"kind": g["kind"], "at": g["at"], "data": g["data"]}})
    w = {"schema_version": 3, "world_id": world_id, "title": "Skjutprylar", "seed": seed,
            "size_m": 64, "margin_m": 34, "decor": False, "environment": "park", "season": season, "soundscape": "forest_calm",
            "wind": {"strength": 0.15},
            "palette": {"leaf_a": [0.56, 0.72, 0.3], "leaf_b": [0.46, 0.64, 0.24], "broadleaf_a": [0.5, 0.68, 0.28],
                        "broadleaf_b": [0.42, 0.6, 0.22], "bush": [0.4, 0.56, 0.22], "ground_a": [0.6, 0.76, 0.36],
                        "ground_b": [0.66, 0.8, 0.4], "grass": [0.64, 0.78, 0.36], "grass_dry": [0.76, 0.72, 0.42],
                        "moss_ground": [0.6, 0.76, 0.32], "bark": [0.5, 0.4, 0.3], "bark_dark": [0.38, 0.3, 0.22]},
            "atmosphere": {"ambient": 1.8, "fog_density": 0.01, "sun_elevation_deg": 48, "exposure": 1.3,
                           "ambient_color": [0.95, 0.96, 0.92], "ambient_sky": 0.4},
            "layers": layers, "rules": []}
    season_look(w, season)
    return w


def season_look(w, season):
    """Årstidens färger i en ljus park som skjutbanans kamera ser hålen i (används också av ballongparken i
    tools/text_to_game.py). Höstens och vårens egna färger var för mörka (16-27 % bra): ljust halmgult gräs och gula
    löv på hösten, sommarens ljusa gräs och vårgröna löv på våren, båda lite ljusare. Vintern: snön är ljus nog."""
    w.setdefault("palette", {})
    w.setdefault("atmosphere", {})
    if season == "autumn":
        w["palette"].update({"ground_a": [0.9, 0.86, 0.64], "ground_b": [0.94, 0.9, 0.7], "grass": [0.9, 0.86, 0.64],
                             "grass_dry": [0.94, 0.88, 0.68], "moss_ground": [0.86, 0.84, 0.62],
                             "leaf_a": [0.94, 0.7, 0.26], "leaf_b": [0.9, 0.6, 0.2], "broadleaf_a": [0.92, 0.66, 0.24],
                             "broadleaf_b": [0.86, 0.56, 0.18], "bush": [0.76, 0.6, 0.26]})
        w["atmosphere"].update({"ambient": 2.0, "exposure": 1.4})
    elif season == "spring":
        w["palette"].update({"leaf_a": [0.66, 0.84, 0.36], "leaf_b": [0.58, 0.78, 0.3], "broadleaf_a": [0.62, 0.82, 0.34],
                             "broadleaf_b": [0.54, 0.74, 0.28]})
        w["atmosphere"].update({"ambient": 2.0, "exposure": 1.4})
    elif season == "winter":
        w.pop("palette")
        w["atmosphere"] = {"ambient": 1.1, "fog_density": 0.008, "sun_elevation_deg": 30, "exposure": 0.9}


def entity_ids(k):
    """Målens entity-id vid station k, i originalets ordning (structure.place: <lager>/at<i>)."""
    groups = {}
    for i, (_n, _s, _p, (kind, var, data), _lat) in enumerate(TARGETS):
        key = (kind, json.dumps(data, sort_keys=True))
        groups.setdefault(key, [])
        groups[key].append(i)
    out = [""] * len(TARGETS)
    for gi, idx in enumerate(groups.values()):
        for j, i in enumerate(idx):
            out[i] = "st%d_mal%d/at%d" % (k, gi, j)
    return out


def demo(dist=DIST_M, shots=5):
    views = []
    stations = []
    for k, (_h, _side) in enumerate(STATIONS):
        x = X0 + SPACING * k
        views.append({"name": "Station %d" % (k + 1), "screen": [x, TABLE_Z + dist - WALL_M], "toward": [x, TABLE_Z]})
        stations.append({"view": k, "targets": entity_ids(k)})
    return {"demo": 1, "title": "SKJUTPRYLAR",
            "summary": "Två spelare, fem skott var mot sju prylar på ett bord 20 meter bort: burkar som bucklas och flyger, "
                       "en glasflaska som krossas, en nallebjörn. Skjutbanans Skjutprylar i WorldScript.",
            "worlds_dir": "worlds", "start_world": "garden.json",
            "player": {"eye_m": 1.65, "walk_mps": 1.6, "fly_mps": 4.0, "radius_m": 0.3, "quality": "High", "hud": False,
                       "shoot": {"_note": "luftgevär 4,5 mm (0,5 g, ca 175 m/s): ca 8 J, 0,09 Ns",
                                 "energy_j": 8, "impulse_ns": 0.09, "penetration": 1, "sound": "gunshot", "db": -10}},
            "range": {"wall_distance_m": WALL_M, "screen_w_cm": 90, "screen_h_cm": 70, "screen_bottom_cm": 105, "eye_cm": 165,
                      "scale": 1.0, "_note": "skjutbanans mått och skala 1: skyttens riktiga vinklar, målen i verklig storlek 20 m bort"},
            "views": views, "game": "res://content/games/skjutprylar/game.gd",
            "game_data": {"distance_m": dist, "shots": shots, "stations": stations,
                          "targets": [{"name": n, "say": SAY.get(n, ""), "sub": s, "points": p} for n, s, p, _k, _l in TARGETS]}}


if __name__ == "__main__":
    with open(os.path.join(DEMO, "worlds", "garden.json"), "w") as f:
        json.dump(world(), f, ensure_ascii=False, indent=1)
        f.write("\n")
    with open(os.path.join(DEMO, "demo.json"), "w") as f:
        json.dump(demo(), f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("skrev", os.path.relpath(DEMO))
