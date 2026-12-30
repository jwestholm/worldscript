#!/usr/bin/env python3
"""Bakgatan: en smutsig gata mellan två slitna tvåvåningshus, parkerade bilar och bråte som skydd.
Fienderna kommer från gatans bortre ände och springer mellan skydden mot skytten (FRAMRYCKNING).
Deterministisk: samma fil varje gång. Kör: python3 demos/framryckning/tools/mk_gatan.py"""
import json, os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "worlds", "gatan.json")

SX = 35.0          # gatans mitt (x)
W = 9.0            # gatans bredd mellan husen
Z0, Z1 = 4.0, 66.0 # husens längd längs gatan


# Var fienderna kan dyka upp och ta skydd (gatans gatusida av bilar och lårar), långt bort -> nära.
# Används av demots vågor och av tools/text_to_game.py.
STARTS = [(33.0, 52.0), (37.5, 54.0), (35.0, 58.0), (36.5, 56.0), (34.8, 60.0), (35.8, 60.0)]
COVERS = {
    "far": [(33.7, 41.2), (36.3, 47.6), (34.2, 46.0), (36.4, 42.4)],
    "mid": [(34.6, 33.5), (36.3, 33.6), (32.8, 35.6), (36.4, 28.4)],
    "near": [(33.7, 26.6), (37.0, 22.2), (33.8, 22.5), (35.6, 24.0)],
}


def house(hid, x0, x1, decay):
    """Ett långt tvåvåningshus längs gatan: rum i rad (kontor, förråd), slitna."""
    rooms = []
    z = 0.0
    n = 0
    while z < Z1 - Z0 - 0.1:
        l = min(7.0 if n % 2 == 0 else 5.5, Z1 - Z0 - z)
        for fl in ("1", "2"):
            rooms.append({"id": "%s_%d" % (fl, n), "floor": fl, "rect": [0, round(z, 2), round(x1 - x0, 2), round(z + l, 2)],
                          "type": "storage" if n % 3 == 1 else "office", "decay": decay, "name": "Rum"})
        z += l
        n += 1
    return {"use": "building.plan", "id": hid, "params": {
        "origin": [x0, Z0], "plinth_m": 0.5,
        "floors": [{"id": "1", "y": 0, "h": 3.4}, {"id": "2", "y": 3.7, "h": 3.2}],
        "wall_t": 0.2, "ext_t": 0.45, "window_spacing_m": 3.0, "rooms": rooms}}


def fond(hid, x0, x1, z0, decay):
    """Huset tvärs över gatans bortre ände: gatan blir en bakgata, inte en väg ut i det blå."""
    rooms = []
    for n, (a, b) in enumerate([(0, 8), (8, 16), (16, x1 - x0)]):
        for fl in ("1", "2"):
            rooms.append({"id": "%s_%d" % (fl, n), "floor": fl, "rect": [a, 0, b, 7.0], "type": "storage", "decay": decay, "name": "Lager"})
    return {"use": "building.plan", "id": hid, "params": {
        "origin": [x0, z0], "plinth_m": 0.5,
        "floors": [{"id": "1", "y": 0, "h": 3.4}, {"id": "2", "y": 3.7, "h": 3.2}],
        "wall_t": 0.2, "ext_t": 0.45, "window_spacing_m": 3.0, "rooms": rooms}}


def graffiti(hid, seed_tags, scale=1.0):
    return {"use": "decor.graffiti", "id": hid + "_klotter", "params": {
        "building": hid, "count": 0, "exterior_count": int(round(46 * scale)), "auto_tags": 16, "tags": seed_tags,
        "texts": ["UT HÄRIFRÅN", "VI SER ER", "INGEN VÄG", "2026", "STOPP"],
        "exterior_mix": {"tag": 0.45, "throwup": 0.3, "piece": 0.1, "message": 0.15}}}


def place(lid, kind, at, data=None):
    return {"use": "structure.place", "id": lid, "params": {"kind": kind, "at": at, "data": data or {}}}


def world(grime=0.7, graffiti_scale=1.0, mess=1.0):
    left = (SX - W / 2 - 8.0, SX - W / 2)
    right = (SX + W / 2, SX + W / 2 + 8.0)
    layers = [
        {"use": "terrain.heightfield", "id": "terrain", "params": {"height_m": 0.0, "frequency": 0.01, "edge_rise_m": 0}},
        {"use": "path.trail", "id": "gatan", "params": {"width_m": 8.0, "wiggle": 0.0, "wiggle_fine": 0.0, "depth_m": 0.02,
                                                        "surface": "asphalt", "surface_kind": "asphalt", "direction": "z", "offset": SX / 70.0}},
        house("vanster", left[0], left[1], 0.55),
        house("hoger", right[0], right[1], 0.5),
        fond("fond", SX - W / 2 - 8.0, SX + W / 2 + 8.0, Z1 + 1.0, 0.8),
        graffiti("vanster", ["KRAX", "ZEKO", "BRS"], graffiti_scale),
        graffiti("hoger", ["SÄTE", "OVO", "NKV"], graffiti_scale),
        graffiti("fond", ["DVS", "KRAX"], graffiti_scale),
        # skydd: parkerade bilar snett längs trottoarerna, vedlårar och bråte
        place("bilar", "car_estate", [[SX - 2.9, 24.0, 4], [SX - 2.8, 38.0, 186]], {"color": "silver"}),
        place("bilar_vita", "car_estate", [[SX + 2.9, 31.0, 178], [SX + 3.0, 45.0, 2]], {"color": "white"}),
        place("lador", "wood_bin", [[SX + 3.4, 20.0, 90], [SX - 3.5, 34.0, 270]]),
        place("lyktor", "lamp_post", [[SX - 4.0, 14.0, 0], [SX + 4.0, 26.0, 0], [SX - 4.0, 38.0, 0], [SX + 4.0, 50.0, 0], [SX - 4.0, 62.0, 0]],
              {"lit": "off"}),
        {"use": "scatter.objects", "id": "skrap", "params": {"kind": "litter", "count": int(round(70 * mess)), "spacing_m": 1.2, "variants": 4}},
        {"use": "scatter.objects", "id": "bråte", "params": {"kind": "debris", "count": int(round(26 * mess)), "spacing_m": 2.5, "variants": 4}},
    ]
    return {"schema_version": 3, "world_id": "framryckning_gatan", "title": "Bakgatan", "seed": "0x6a7a",
            "size_m": 70, "margin_m": 20, "environment": "city", "season": "summer", "time_of_day": "day",
            # svag vind: vajande gräs och löv blir många små förändringar som skjutbanans skottsökning tar för pricken
            # (som skjutprylarnas trädgård och KRIGSSTIGEN, provet 30/12)
            "wind": {"strength": 0.1},
            "aged": {"dust": 0.5, "grime": grime},
            # ljus, sliten asfalt: skjutbanans färgguide vill ha marken ljus nog för att kameran ska se kulhål
            "palette": {"asphalt": [0.66, 0.65, 0.62]},
            # högt solljus längs gatan (inte husens skugga över hela gatan) och ljust omgivningsljus: kameran
            # på skjutbanan ser kulhål i ljusa ytor (färgguiden: nivå 120+)
            "atmosphere": {"sun_elevation_deg": 70, "sun_azimuth_deg": 200, "ambient": 2.0, "exposure": 1.5,
                           "ambient_color": [0.95, 0.93, 0.88], "ambient_sky": 0.25, "ssao_intensity": 1.4},
            "layers": layers}


if __name__ == "__main__":
    with open(OUT, "w") as f:
        json.dump(world(), f, ensure_ascii=False, indent=1)
    print("skrev", os.path.relpath(OUT))
