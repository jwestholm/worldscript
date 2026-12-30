"""Krigsstigen, första stoppet: FRAMRYCKNING framför Säters fasta paviljong i dagsljus.

Världen ärver Säter i dagsljus (demos/sater/worlds/sater_dag.json) utan spökhändelser och lägger till skydd på
gården och vägen framför huset (add_layers). Fienderna kommer runt husets hörn och ut genom entrén och springer
mellan skydden mot skytten, som står på andra sidan vägen och ser huset genom duken.

    python3 demos/krigsstigen/tools/mk_krigsstigen.py      skriver demo.json och worlds/sater_strid.json
    python3 demos/krigsstigen/tools/mk_krigsstigen.py --check   ingen fiende går genom ett skydd
"""
from __future__ import annotations

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DEMO = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(DEMO))
sys.path.insert(0, os.path.join(ROOT, "demos", "skjutprylar", "tools"))
import mk_skjutprylar  # noqa: E402  (höstens ljusa färger som skjutbanans kamera ser)

# paviljongen: x 32..88, fasaden mot vägen vid z 59,4, entrén mitt på (60); vägen (x-led, slingrar +-6 m) går
# framför huset. Duken står 18 m från fasaden; skala 4 och kameran 3,2 m bakom duken: fasaden ryms (ca 24 m bred i
# bilden), de närmaste skydden ca 7 m bort (ca 12 m bred bild där).
SCREEN = [60.0, 75.0]
TOWARD = [60.0, 40.0]
VIEW = {"scale": 4.0, "view_m": 3.2}
# skydden [x, z, vridning], låga närmast så att de bortre syns
COVERS = {
    "far": [[49.5, 62.8, 88], [70.5, 62.8, 272]],       # bilar parkerade vid husets sidor (x 47..52 / 68..73)
    "mid": [[53.5, 66.2, 0], [66.5, 66.0, 0]],          # parkbänkar på gräset
    "near": [[56.6, 70.2, 10], [63.6, 70.4, 350]],      # stenblock (skala NEAR_SCALE)
}
# där fienden står vid varje skydd (bakom det sett från skytten, vid bilarnas inre ände). Fienden går rakt mellan
# stoppen, så platserna är valda så att ingen sträcka går genom en bil, bänk eller sten (kontrolleras i
# tests/run_tests.gd).
NEAR_SCALE = 1.5   # stenblocken: ca 2,4 m breda och en meter höga (en vedlår, 0,54 m, skyddade inte ens en hukande)
STANDS = {
    "far": [[52.6, 62.4], [67.4, 62.4]],
    "mid": [[55.0, 64.9], [65.0, 64.7]],
    "near": [[56.6, 68.2], [63.6, 68.4]],
}
# runt husets hörn (framför bilarna, utanför bilden) och ut genom entrén
STARTS = [[45.0, 64.5], [75.0, 64.5], [58.4, 61.0], [61.6, 61.0]]


def world():
    w = {
        "schema_version": 3,
        "extends": "../../sater/worlds/sater_dag.json",
        "world_id": "sater_strid",
        "title": "Säter – framryckning vid paviljongen",
        # ljust nog för skjutbanans kamera (som skjutprylarnas höst och vår): mer omgivningsljus, högre exponering
        # solen bakom skytten (azimut 20: ljuset går mot -z, rakt på fasaden; Säters vanliga 215 lägger den i skugga)
        "atmosphere": {"fog_density": 0.003, "ambient": 2.0, "exposure": 1.4, "sun_azimuth_deg": 20,
                       "sun_elevation_deg": 38,
                       "grade": {"contrast": 1.0, "saturation": 0.9, "brightness": 1.1}},
        # taket ljusare tegelrött (det mörka teglet var en tiondel av bilden och för mörkt för kameran)
        # lugnt för skjutbanans kamera: Säters vind (0,6) fick gräset i förgrunden att vaja och svalorna flög framför
        # fasaden; skjutbanans skottsökning såg då många små förändringar lika starka som pricken (provet 30/12: 5 av
        # 15 skott hittade). Svag vind som skjutprylarnas trädgård, inga svalor.
        "wind": {"strength": 0.1},
        "layer_params": {"fasta": {"roof": {"color": [0.8, 0.52, 0.42]}}, "svalor": {"data": {"count": 0}}},
        "haunts": [],
        "rules": [],
        "add_layers": [
            {"use": "structure.place", "id": "skydd_bilar",
             "params": {"kind": "car_estate", "at": COVERS["far"], "data": {"color": "white"}}},
            {"use": "structure.place", "id": "skydd_bankar", "params": {"kind": "bench", "at": COVERS["mid"], "data": {}}},
            {"use": "structure.place", "id": "skydd_stenar",
             "params": {"kind": "rock", "at": COVERS["near"], "scale": NEAR_SCALE, "data": {}}},
        ],
    }
    atm = dict(w["atmosphere"])
    mk_skjutprylar.season_look(w, "autumn")   # ljust halmgult gräs och ljus mark
    w["atmosphere"] = atm
    return w


def enemy(start, side, delay, aim, walk, via_far=True, hide=1.0):
    path = [start] + ([STANDS["far"][side]] if via_far else []) + [STANDS["mid"][side], STANDS["near"][side]]
    return {"path": path, "delay": delay, "aim_s": aim, "walk_mps": walk, "hide_s": hide}


def enemy_paths(n, wave, tempo, hide_s=1.0):
    """n fiender för text till spel: varannan sida, runt hörnen eller ur entrén, genom gårdens skydd mot skytten."""
    walk = {"slow": 1.6, "normal": 2.1, "fast": 2.8}[tempo] + 0.15 * wave
    aim = max(1.2, {"slow": 4.2, "normal": 3.3, "fast": 2.3}[tempo] - 0.25 * wave)
    gap = {"slow": 2.4, "normal": 1.6, "fast": 1.0}[tempo]
    out = []
    for i in range(n):
        k = i + wave
        side = k % 2
        door = (k // 2) % 2 == 1   # varannan omgång ur entrén (via bänkarna), annars runt hörnet
        e = enemy(STARTS[2 + side] if door else STARTS[side], side, round(i * gap, 2), round(aim + 0.2 * (i % 3), 2),
                  round(walk - 0.1 * (i % 2), 2), via_far=door, hide=hide_s)
        out.append(e)
    return out


def demo():
    base = json.load(open(os.path.join(ROOT, "demos", "framryckning", "demo.json")))
    waves = [
        {"name": "Framsidan", "view": 0, "enemies": [
            enemy(STARTS[0], 0, 0.0, 3.4, 2.2, via_far=False), enemy(STARTS[1], 1, 2.5, 3.6, 2.0, via_far=False)]},
        {"name": "Ur entrén", "view": 0, "enemies": [
            enemy(STARTS[2], 0, 0.0, 3.0, 2.4), enemy(STARTS[3], 1, 1.2, 3.2, 2.3),
            enemy(STARTS[0], 0, 3.0, 2.8, 2.5, via_far=False)]},
        {"name": "Sista stöten", "view": 0, "enemies": [
            enemy(STARTS[2], 0, 0.0, 2.6, 2.6), enemy(STARTS[3], 1, 0.8, 2.8, 2.5),
            enemy(STARTS[0], 0, 2.0, 2.6, 2.6, via_far=False), enemy(STARTS[1], 1, 3.2, 2.7, 2.5, via_far=False)]},
    ]
    gd = dict(base["game_data"])
    gd["title"] = "KRIGSSTIGEN"
    gd["waves"] = waves
    return {
        "demo": 1,
        "title": "KRIGSSTIGEN",
        "summary": "Första stoppet på krigsstigen: fiender kommer ut ur Säters fasta paviljong i dagsljus och rycker "
                   "fram mellan bilar, bänkar och stenblock. Skjut dem innan de hinner skjuta dig.",
        "worlds_dir": "worlds",
        "start_world": "sater_strid.json",
        "player": base["player"],
        "range": base["range"],
        "views": [dict({"name": "Paviljongen", "screen": SCREEN, "toward": TOWARD}, **VIEW)],
        "game": base["game"],
        "game_data": gd,
    }


KINDS = {"far": "car_estate", "mid": "bench", "near": "rock"}
SCALE = {"near": NEAR_SCALE}


def check(radius=0.3):
    """Ingen sträcka i någon våg (demot och text till spel) går genom ett skydd: fiendens kropp (radius) mot
    skyddens fotavtryck (footprint_m i kindens manifest, vridet). Ger listan över fel."""
    import math
    boxes = []
    for key, kind in KINDS.items():
        fp = json.load(open(os.path.join(ROOT, "content", "kinds", kind, "manifest.json")))["footprint_m"]
        for x, z, rot in COVERS[key]:
            sc = SCALE.get(key, 1.0)
            boxes.append((kind, x, z, math.radians(rot), fp[0] * sc / 2 + radius, fp[1] * sc / 2 + radius))
    paths = [e["path"] for w in demo()["game_data"]["waves"] for e in w["enemies"]]
    paths += [e["path"] for wave in range(4) for tempo in ("slow", "fast") for e in enemy_paths(6, wave, tempo)]
    bad = []
    for path in paths:
        for a, b in zip(path, path[1:]):
            for i in range(41):
                t = i / 40
                px, pz = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                for kind, x, z, r, hx, hz in boxes:
                    # in i skyddets egna axlar (vridning kring y, som Godot: x' = x cos + z sin)
                    dx, dz = px - x, pz - z
                    lx = dx * math.cos(r) - dz * math.sin(r)
                    lz = dx * math.sin(r) + dz * math.cos(r)
                    if abs(lx) < hx and abs(lz) < hz:
                        bad.append("%s -> %s genom %s vid (%.1f, %.1f)" % (a, b, kind, x, z))
                        break
                else:
                    continue
                break
    return sorted(set(bad))


def write(path, doc):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(json.dumps(doc, ensure_ascii=False, indent=1) + "\n")
    print("skrev", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    if sys.argv[1:] == ["--check"]:
        errs = check()
        for e in errs:
            print("FEL ", e)
        print("KRIGSSTIGEN_CHECK %d fel" % len(errs))
        sys.exit(1 if errs else 0)
    write(os.path.join(DEMO, "worlds", "sater_strid.json"), world())
    write(os.path.join(DEMO, "demo.json"), demo())
