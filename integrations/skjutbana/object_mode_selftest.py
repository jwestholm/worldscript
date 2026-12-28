#!/usr/bin/env python3
"""Självtest för adapterns objektläge (WORLDSCRIPT_OBJECT_REGIONS=1), mot skjutbanans riktiga register för träffytor.

    cd /home/jw/skjutbana/skjutbana && SDL_VIDEODRIVER=dummy PYTHONPATH=. \\
        python3 /home/jw/worldscript/integrations/skjutbana/object_mode_selftest.py

Startar ingen Godot, kamera eller mikrofon. Kontrollerar:
- "[WS] REGIONS" blir spelytans träffytor med objektfrågan (täthetsmetoden), som skjutbanans eget Skjutprylar.
- Skottets frysta ögonblicksbild bär ytorna.
- Ett bekräftat mål ger HIT i objektfrågans punkt, allt annat ger MISS, och varje skott besvaras en gång.
- Den vanliga träffen är bara jämförelse för ett sådant skott; en simulerad träff (musen) går fram som vanligt.
- Utan objektläge eller utan mål: inga ytor (skjutbanans täthetssökning över hela spelytan).
"""
import importlib.util
import os
import sys
import time
from types import SimpleNamespace

os.environ.setdefault("SDL_VIDEODRIVER", "dummy")
import pygame  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("worldscript_game", os.path.join(HERE, "worldscript_game.py"))
wg = importlib.util.module_from_spec(spec)
spec.loader.exec_module(wg)

from src.engine.input.object_hit_v2223 import object_hit_registry_v2223  # noqa: E402

fails = 0


def ok(cond, what):
    global fails
    print(("  ok   " if cond else "  FEL  ") + what)
    if not cond:
        fails += 1


def game(object_mode):
    os.environ["WORLDSCRIPT_OBJECT_REGIONS"] = "1" if object_mode else "0"
    g = wg.WorldScriptGame("/nonexistent", pygame.Rect(0, 0, 760, 580))
    g.sent = []
    g._send = lambda line: g.sent.append(line.strip()) or True
    return g


pygame.init()
g = game(True)
ok(g.get_hit_regions() == (), "inga mål än: inga ytor")
g._parse_regions("REGIONS 1024 805 2 st0_mal0/at0 166 475 15 24 st0_mal0/at3 581 453 30 44")
regs = g.get_hit_regions()
ok(len(regs) == 2 and abs(regs[0].x - 166 * 760 / 1024) < 1e-6 and abs(regs[0].height - 24 * 580 / 805) < 1e-6,
   "REGIONS skalas från WorldScripts fönster till spelytan (%d ytor)" % len(regs))
q = regs[0].metadata.get("physical_query", {})
ok(q.get("mode") == "OBJECT" and q.get("result_semantics") == "OBJECT_HIT" and q.get("evidence_method") == "dense"
   and q.get("surface_after_ts") is not None, "ytorna begär objektfrågan med täthetsmetoden, efter att bilden syntes")

# skjutbanans register tar en ögonblicksbild av ytorna när skottet hörs
sid = 900001
object_hit_registry_v2223.snapshot(sid, time.time(), g)
ok(g._object_owned(sid), "skottets ögonblicksbild bär adapterns ytor")
ok(not g._object_owned(sid + 1), "ett skott utan ögonblicksbild hör inte till objektfrågan")

hit = SimpleNamespace(game_x=200.0, game_y=380.0, shot_id=sid, is_simulated=False)
g._on_hit(hit)
ok(g.sent == [], "den vanliga träffen är jämförelse när objektfrågan avgör skottet")
g._on_hit(SimpleNamespace(game_x=200.0, game_y=380.0, shot_id=None, is_simulated=True))
ok(len(g.sent) == 1 and g.sent[0].startswith("HIT 200.00 380.00 760 580"), "en simulerad träff (musen) går fram")
g.sent.clear()

g._on_object_event({"event": "physical.object_result", "data": {"shot_id": sid, "final": True, "object_decision": {
    "state": "OBJECT_HIT", "object_id": "st0_mal0/at0",
    "hypothesis": {"confirmed": True, "game_xy": [129.0, 402.0]}}}})
g.update(0.016)
ok(g.sent == ["HIT 129.00 402.00 760 580 %d 0" % sid], "bekräftat mål: HIT i objektfrågans punkt (%s)" % g.sent)
g.sent.clear()
g._on_object_event({"event": "physical.object_result", "data": {"shot_id": sid, "final": True,
                                                                 "object_decision": {"state": "UNKNOWN"}}})
g.update(0.016)
ok(g.sent == [], "samma skott besvaras en gång")

sid2 = sid + 2
object_hit_registry_v2223.snapshot(sid2, time.time(), g)
g._on_object_event({"event": "physical.object_result", "data": {"shot_id": sid2, "final": False}})
g._on_object_event({"event": "physical.object_result", "data": {"shot_id": sid2, "final": True, "object_decision": {
    "state": "UNKNOWN", "reason": "multiple_supported_objects"}}})
g.update(0.016)
ok(g.sent == ["MISS %d" % sid2], "inget bekräftat mål: MISS, och inget svar innan det är slutligt (%s)" % g.sent)
g.sent.clear()

sid3 = sid + 3
object_hit_registry_v2223.snapshot(sid3, time.time(), g)
g._on_object_event({"event": "physical.object_result", "data": {"shot_id": sid3, "final": True, "object_decision": {
    "state": "OBJECT_HIT", "object_id": "x", "hypothesis": {"confirmed": False, "game_xy": [1.0, 2.0]}}}})
g.update(0.016)
ok(g.sent == ["MISS %d" % sid3], "en obekräftad punkt räknas inte som träff")
g.sent.clear()

g._parse_regions("REGIONS 1024 805 0")
ok(g.get_hit_regions() == (), "mellan skotten (inga mål): inga ytor, skjutbanans vanliga väg")
sid4 = sid + 4
object_hit_registry_v2223.snapshot(sid4, time.time(), g)
g._on_hit(SimpleNamespace(game_x=300.0, game_y=300.0, shot_id=sid4, is_simulated=False))
ok(len(g.sent) == 1 and g.sent[0].startswith("HIT 300.00 300.00"), "ett skott utan ytor går den vanliga vägen")

off = game(False)
off._parse_regions("REGIONS 1024 805 1 a 10 10 20 20")
ok(off.get_hit_regions() == (), "utan objektläge: inga ytor (som förut)")

print("OBJEKTLÄGE %s (%d fel)" % ("OK" if fails == 0 else "FEL", fails))
sys.exit(1 if fails else 0)
