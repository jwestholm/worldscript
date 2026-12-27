"""Provar adaptern (worldscript_game.py) mot skjutbanans egna moduler utan att ändra något i skjutbanan.

    PYTHONDONTWRITEBYTECODE=1 SKJUTBANA_DESKTOP_PREVIEW=1 python3 integrations/skjutbana/try_adapter.py \
        [--skjutbana /home/jw/skjutbana/skjutbana] [--seconds 40]

Startar WorldScript som skjutbanan skulle göra (fönstret över spelytan), skickar ett skottljud och en träff mitt på
spelytan och några till, och skriver ut vad WorldScript svarar. Inga kameror eller projektorer används
(förhandsvisningsläget).
"""
from __future__ import annotations

import argparse
import importlib.util
import os
import sys
import time
from pathlib import Path
from types import SimpleNamespace


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--skjutbana", default="/home/jw/skjutbana/skjutbana")
    ap.add_argument("--seconds", type=float, default=40.0)
    ap.add_argument("--dot", action="store_true", help="prova testhålen: ett projicerat provskott i mitten (DOT)")
    ap.add_argument("--menu", default="", help="menyns id (t.ex. pang2): bygg spelet som menyn/startGame gör")
    ap.add_argument("--window-at", default="", help="x,y för spelytans hörn (standard: skjutbanans fönster)")
    a = ap.parse_args()
    os.environ.setdefault("PYTHONDONTWRITEBYTECODE", "1")
    sys.dont_write_bytecode = True
    os.environ.setdefault("SKJUTBANA_DESKTOP_PREVIEW", "1")
    os.environ.setdefault("SDL_VIDEODRIVER", "dummy")
    os.environ.setdefault("SDL_AUDIODRIVER", "dummy")
    os.environ.setdefault("WORLDSCRIPT_GODOT_ARGS", "--audio-driver Dummy")   # tyst: bara plinget får höras
    os.chdir(a.skjutbana)
    sys.path.insert(0, a.skjutbana)
    import pygame
    pygame.init()
    pygame.display.set_mode((800, 600))
    from src.engine.settings import load_viewport_rect
    vp = load_viewport_rect() or pygame.Rect(20, 10, 760, 580)
    here = Path(__file__).resolve().parent
    if a.menu:
        # samma väg som menyn och automations-API:ts startGame: content/menu.json -> GameScene -> create_game
        from src.engine.scene_factory import game_scene_from_menu_id
        outer = game_scene_from_menu_id(a.menu)
        outer.on_enter()                      # GameScene.on_enter: create_game + game.on_enter
        scene = outer
        while not hasattr(scene, "game") and hasattr(scene, "inner"):   # OverlayScene runt GameScene
            scene = scene.inner
        game = scene.game
        print(f"[TRY] meny {a.menu}: {type(game).__name__} ur {getattr(scene, 'script_path', '?')}, "
              f"shot_input_mode={getattr(scene, 'shot_input_mode', '?')}", flush=True)
    else:
        spec = importlib.util.spec_from_file_location("worldscript_game", here / "worldscript_game.py")
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        game = mod.create_game("assets/games/worldscript", vp)
        game.on_enter()
        outer = game
    t0 = time.monotonic()
    shots = [(18.0, 0.5, 0.5), (22.0, 0.3, 0.4), (26.0, 0.7, 0.45), (30.0, 0.5, 0.75)]
    sent = 0
    try:
        while time.monotonic() - t0 < a.seconds:
            outer.update(1 / 30)
            now = time.monotonic() - t0
            if sent < len(shots) and now >= shots[sent][0] and game.playable:
                _, u, v = shots[sent]
                game._on_audio_peak(SimpleNamespace(timestamp=time.time()))
                time.sleep(0.25)   # kameran hittar hålet en stund efter smällen
                game._on_hit(SimpleNamespace(game_x=u * vp.width, game_y=v * vp.height, shot_id=f"test{sent}",
                                             is_simulated=True))
                print(f"[TRY] skott {sent}: {u:.2f},{v:.2f}", flush=True)
                if a.dot and sent == 0:
                    # som automations-API:ts testShot: skjutbanan ritar hålet i sitt fönster; adaptern skickar det vidare
                    from src.engine.test_shots import test_shots
                    test_shots.holes.append((vp.left + u * vp.width, vp.top + v * vp.height))
                sent += 1
            time.sleep(1 / 30)
    finally:
        if a.dot:   # lappa tavlan: DOTS CLEAR
            from src.engine.test_shots import test_shots
            test_shots.clear_holes()
            outer.update(1 / 30)
            time.sleep(0.5)
        outer.on_exit()
    print(f"[TRY] klart: {sent} skott, spelbar={game.playable}, logg {game.log_path}")
    return 0 if sent == len(shots) else 1


if __name__ == "__main__":
    raise SystemExit(main())
