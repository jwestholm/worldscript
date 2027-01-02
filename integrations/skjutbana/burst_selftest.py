#!/usr/bin/env python3
"""Självtest för adapterns skottserier i skanningsläget ("scan": true), med en låtsad illum-skanning.

    cd /home/jw/skjutbana/skjutbana && SDL_VIDEODRIVER=dummy PYTHONPATH=. \\
        python3 /home/jw/worldscript/integrations/skjutbana/burst_selftest.py

Startar ingen Godot, kamera, projektor eller mikrofon. Kontrollerar (beslut 1/1 kväll):
- 2-3 snabba skott (inom burst_s = 1 s från seriens första) går alla fram som SHOT.
- Ett skott senare än så medan pausen syns räknas inte (inget SHOT).
- Skanningen får ge lika många träffar som serien hade skott (skilda hål), inte fler.
- Träffar från den vanliga vägen räknas av; fler vanliga träffar än skott släpps inte fram.
- En serie utan träff blir MISS per skott (annars räknar spelet inte skotten), och en SERIE-rad skrivs.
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

import src.engine.illum_assist as ia_mod  # noqa: E402

fails = 0


def ok(cond, what):
    global fails
    print(("  ok   " if cond else "  FEL  ") + what)
    if not cond:
        fails += 1


class FakeIllum:
    """Det adaptern läser av illum_assist: results_since, pass_info, state, working_on, ref, ref_crop."""

    def __init__(self):
        self.results = []
        self.pass_info = {}
        self.state = "idle"
        self.ref = None
        self.ref_crop = None

    def results_since(self, seq):
        out = self.results[seq:]
        return len(self.results), out

    def working_on(self, peak_ts, tol=0.5):
        return False


fake = FakeIllum()
ia_mod.illum_assist = fake


def game():
    os.environ["WORLDSCRIPT_SCAN"] = "1"
    os.environ["WORLDSCRIPT_OBJECT_REGIONS"] = "0"
    g = wg.WorldScriptGame("/nonexistent", pygame.Rect(0, 0, 760, 580))
    g.scan = True
    g.sent = []
    g._send = lambda line: g.sent.append(line.strip()) or True
    return g


def peak(g, t):
    g._on_audio_peak(SimpleNamespace(timestamp=t))


def measure(peak_ts, holes):
    return {"kind": "measure", "peak_ts": peak_ts, "valid": True, "n_holes": len(holes),
            "holes": [{"game_xy": [x, y], "peak": 0.2, "mass": 5.0} for x, y in holes]}


def finish(g, sh):
    """Låter tiden gå: serien avslutas och MISS-fristen löper ut."""
    sh["done_at"] = time.time() - 10.0
    g._scan_step()


pygame.init()

# 1) trippelskott inom en sekund + ett sent skott i pausen
g = game()
t0 = time.time() - 3.0
for dt in (0.0, 0.25, 0.5):
    peak(g, t0 + dt)
peak(g, t0 + 1.4)
shots = [s for s in g.sent if s.startswith("SHOT")]
ok(len(shots) == 3, "tre snabba skott ger tre SHOT, skottet 1,4 s in i pausen inget (%d)" % len(shots))
sh = g._shot
ok(sh["n"] == 3 and sh["late"] == 1, "serien: 3 skott, 1 i pausen")

# 1b) varje skott ger två ljudtoppar ~0,07 s isär (knall + kulan): den andra är samma skott
g2 = game()
tb = time.time() - 3.0
for dt in (0.0, 0.07, 0.3, 0.372, 0.6, 0.668):
    peak(g2, tb + dt)
ok(len([s for s in g2.sent if s.startswith("SHOT")]) == 3 and g2._shot["n"] == 3,
   "sex ljudtoppar i par (0,07 s) = tre skott (%d SHOT, n %d)" % (len([s for s in g2.sent if s.startswith("SHOT")]), g2._shot["n"]))

# 2) skanningen hittar fyra skilda hål: högst tre träffar
g.sent.clear()
fake.results.append(measure(t0, [(100, 100), (300, 200), (500, 300), (600, 400)]))
g._scan_step()
hits = [s for s in g.sent if s.startswith("HIT")]
ok(len(hits) == 3, "skanningen ger lika många träffar som seriens skott (%d)" % len(hits))
finish(g, sh)
ok(not any(s.startswith("MISS") for s in g.sent), "inga MISS när alla skott träffade")

# 3) en vanlig träff först, sedan skanningen med tre hål: två till från skanningen
g = game()
g._scan_seq = len(fake.results)
t1 = time.time() - 3.0
for dt in (0.0, 0.3, 0.6):
    peak(g, t1 + dt)
g._on_hit(SimpleNamespace(game_x=120.0, game_y=130.0, shot_id=7, is_simulated=False))
g.sent.clear()
fake.results.append(measure(t1, [(120, 131), (320, 210), (520, 310)]))
g._scan_step()
hits = [s for s in g.sent if s.startswith("HIT")]
ok(len(hits) == 2, "en vanlig träff + skanningen: två träffar till (%d: %s)" % (len(hits), hits))

# 4) vanliga vägen kan inte ge fler träffar än serien har skott
g = game()
g._scan_seq = len(fake.results)
t2 = time.time() - 3.0
peak(g, t2)
for i in range(3):
    g._on_hit(SimpleNamespace(game_x=200.0 + 50 * i, game_y=200.0, shot_id=20 + i, is_simulated=False))
hits = [s for s in g.sent if s.startswith("HIT")]
ok(len(hits) == 1, "ett skott: högst en vanlig träff (%d)" % len(hits))

# 5) serie utan träff: MISS per skott och en SERIE-rad
g = game()
g._scan_seq = len(fake.results)
t3 = time.time() - 3.0
peak(g, t3)
peak(g, t3 + 0.3)
fake.results.append(measure(t3, []))
g.sent.clear()
g._scan_step()
ok(g._shot["done"] and not any(s.startswith("MISS") for s in g.sent), "MISS väntar på fristen (sena vanliga träffar)")
finish(g, g._shot)
misses = [s for s in g.sent if s.startswith("MISS")]
ok(len(misses) == 2, "två skott utan träff: två MISS (%s)" % misses)
g._scan_step()
ok(len([s for s in g.sent if s.startswith("MISS")]) == 2, "serien sammanfattas en gång")

print("%s (%d fel)" % ("KLART" if fails == 0 else "FEL", fails))
sys.exit(1 if fails else 0)
