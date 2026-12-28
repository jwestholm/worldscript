#!/usr/bin/env python3
"""Självtest för adapterns objektläge (WORLDSCRIPT_OBJECT_REGIONS=1), mot skjutbanans riktiga register för träffytor.

    cd /home/jw/skjutbana/skjutbana && SDL_VIDEODRIVER=dummy PYTHONPATH=. \\
        python3 /home/jw/worldscript/integrations/skjutbana/object_mode_selftest.py

Startar ingen Godot, kamera eller mikrofon. Kontrollerar:
- "[WS] REGIONS" blir spelytans träffytor med objektfrågan (täthetsmetoden), som skjutbanans eget Skjutprylar.
- Skottets frysta ögonblicksbild bär ytorna.
- En bekräftad punkt i ett mål ger HIT där, även när två mål överlappar.
- Saknar objektfrågan bild före skottet gäller den vanliga träffen.
- Allt annat ger MISS. Varje skott besvaras en gång; ett eko av samma skott får inget eget svar.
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
g._parse_regions("REGIONS 1024 782 2 st0_mal0/at0 166 475 15 24 st0_mal0/at3 581 453 30 44")
regs = g.get_hit_regions()
ok(len(regs) == 2 and abs(regs[0].x - 166 * 760 / 1024) < 1e-6 and abs(regs[0].height - 24 * 580 / 782) < 1e-6,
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
    "hypothesis": {"confirmed": True, "game_xy": [129.0, 360.0]}}}})
g.update(0.016)
ok(g.sent == ["HIT 129.00 360.00 760 580 %d 0" % sid], "bekräftat mål: HIT i objektfrågans punkt (%s)" % g.sent)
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

# två måls rektanglar överlappar: skjutbanan säger UNKNOWN (flera mål), men punkten är bekräftad och ligger i ett
# mål; WorldScript avgör vilket (strålen), så HIT
sid5 = sid + 5
object_hit_registry_v2223.snapshot(sid5, time.time(), g)
g._on_object_event({"event": "physical.object_result", "data": {"shot_id": sid5, "final": True,
    "object_decision": {"state": "UNKNOWN", "reason": "multiple_supported_objects"},
    "hypotheses": [{"confirmed": True, "game_xy": [129.0, 364.0]}]}})
g.update(0.016)
ok(g.sent == ["HIT 129.00 364.00 760 580 %d 0" % sid5], "överlappande mål: bekräftad punkt i ett mål ger HIT (%s)" % g.sent)
g.sent.clear()
# ett eko av samma skott (andra ljudtoppen) får inget eget svar
sid6 = sid + 6
object_hit_registry_v2223.snapshot(sid6, time.time(), g)
g._on_object_event({"event": "physical.object_result", "data": {"shot_id": sid6, "final": True, "paired_follower_of": sid5,
    "object_decision": {"state": "UNKNOWN"}}})
g.update(0.016)
ok(g.sent == [], "ekot av ett skott får inget eget svar")
# objektfrågan saknade bild före skottet (målen syntes nyss): den vanliga träffen gäller, före eller efter svaret
sid7 = sid + 7
object_hit_registry_v2223.snapshot(sid7, time.time(), g)
g._on_hit(SimpleNamespace(game_x=210.0, game_y=390.0, shot_id=sid7, is_simulated=False))
g._on_object_event({"event": "physical.object_result", "data": {"shot_id": sid7, "final": True,
    "object_decision": {"state": "UNKNOWN", "reason": "no_causal_recent_surface"}}})
g.update(0.016)
ok(g.sent == ["HIT 210.00 390.00 760 580 %d 0" % sid7], "utan bild före skottet: den vanliga träffen (%s)" % g.sent)
g.sent.clear()
sid8 = sid + 8
object_hit_registry_v2223.snapshot(sid8, time.time(), g)
g._on_object_event({"event": "physical.object_result", "data": {"shot_id": sid8, "final": True,
    "object_decision": {"state": "UNKNOWN", "reason": "recent_surface_too_old"}}})
g.update(0.016)
g._on_hit(SimpleNamespace(game_x=220.0, game_y=395.0, shot_id=sid8, is_simulated=False))
ok(g.sent == [], "den vanliga träffen tas om hand i update(), inte i skjutbanans tråd")
g.update(0.016)
ok(g.sent == ["HIT 220.00 395.00 760 580 %d 0" % sid8], "den vanliga träffen som kommer efter svaret går också fram")
g.sent.clear()
sid9 = sid + 9
object_hit_registry_v2223.snapshot(sid9, time.time(), g)
g._on_object_event({"event": "physical.object_result", "data": {"shot_id": sid9, "final": True,
    "object_decision": {"state": "UNKNOWN", "reason": "no_causal_recent_surface"}}})
g.update(0.016)
g._await_ordinary[sid9] = time.monotonic() - 1.0
g.update(0.016)
ok(g.sent == ["MISS %d" % sid9], "ingen vanlig träff heller: bom efter tidsgränsen")
g.sent.clear()

g._parse_regions("REGIONS 1024 782 0")
ok(g.get_hit_regions() == (), "mellan skotten (inga mål): inga ytor, skjutbanans vanliga väg")
sid4 = sid + 4
object_hit_registry_v2223.snapshot(sid4, time.time(), g)
g._on_hit(SimpleNamespace(game_x=300.0, game_y=300.0, shot_id=sid4, is_simulated=False))
ok(len(g.sent) == 1 and g.sent[0].startswith("HIT 300.00 300.00"), "ett skott utan ytor går den vanliga vägen")

g._parse_regions("REGIONS 1024 900 1 a 10 10 20 20")
ok(g.get_hit_regions() == (), "WorldScripts yta har inte spelytans form: objektläget av")
g._parse_regions("REGIONS 1024 782 1 a 10 10 20 20")
ok(len(g.get_hit_regions()) == 1, "samma form: ytorna gäller igen")

off = game(False)
off._parse_regions("REGIONS 1024 782 1 a 10 10 20 20")
ok(off.get_hit_regions() == (), "utan objektläge: inga ytor (som förut)")

print("OBJEKTLÄGE %s (%d fel)" % ("OK" if fails == 0 else "FEL", fails))
sys.exit(1 if fails else 0)
