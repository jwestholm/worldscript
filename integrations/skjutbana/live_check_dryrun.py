"""live_check.py utan skjutbana: en låtsasskjutbana med samma automations-API kör hela provet mot WorldScript.

    python3 integrations/skjutbana/live_check_dryrun.py --game pryljakt3d --targets --n 7
    python3 integrations/skjutbana/live_check_dryrun.py --game pang2

Låtsasskjutbanan startar WorldScript själv (som adaptern: --stdin-shots, fönster 760x580, loggen i en tillfällig
fil) och gör testShot till SHOT + HIT i punkten; kameran svarar alltid hit_ok. Provet prövar alltså live_check och
spelets svar (loggen, målen, PRYLJAKT:s pil, sammanfattningen), inte kameran. Så hittades två fel som annars hade
synts först vid projektorn: loggen som skrivs om vid varje start, och medianen som kraschade.
"""
from __future__ import annotations

import importlib.util
import os
import signal
import subprocess
import sys
import tempfile
import time
import types
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
W, H = 760, 580
# menyraderna i skjutbanan (assets/games/<id>/worldscript.json) och deras demon
DEMOS = {"pang2": "res://demos/pang/demo.json", "framryckning": "res://demos/framryckning/demo.json",
         "pop3d": "res://demos/ballonger/demo.json", "skjutprylar3d": "res://demos/skjutprylar/demo.json",
         "pryljakt3d": "res://demos/pryljakt/demo.json",
         "krigsstigen": "res://demos/krigsstigen/demo.json"}   # inte i skjutbanans meny än


class FakeRange:
    def __init__(self, log: Path):
        self.log = log
        self.p: subprocess.Popen | None = None
        self.sid = 0

    def send_command(self, cmd, data):
        if cmd == "startGame":
            lf = open(self.log, "w")
            self.p = subprocess.Popen(["godot4", "--audio-driver", "Dummy", "--path", str(ROOT), "--", "--demo",
                                       DEMOS[data["id"]], "--window", "100,100,%d,%d" % (W, H), "--stdin-shots"],
                                      stdin=subprocess.PIPE, stdout=lf, stderr=subprocess.STDOUT, text=True, bufsize=1)
            return {"success": True}
        if cmd == "testShot" and self.p is not None:
            self.sid += 1
            self._say("SHOT %.3f 0.15" % time.time())   # skottljudet kom 0,15 s efter smällen
            time.sleep(0.05)
            self._say("HIT %.1f %.1f %d %d %d 0" % (data["x"], data["y"], W, H, self.sid))
            return {"success": True}
        if cmd == "testShotResults":
            return {"data": {"results": [{"verdict": "hit_ok", "hits": [{"error_px": 1.0}]}]}}
        if cmd == "keyPress" and self.p is not None:
            self._say("QUIT")
            try:
                self.p.wait(5)
            except subprocess.TimeoutExpired:
                self.p.kill()
        return {"success": True}

    def _say(self, line: str):
        try:
            self.p.stdin.write(line + "\n")
            self.p.stdin.flush()
        except (BrokenPipeError, OSError):
            pass


def _interrupted(*_):
    raise KeyboardInterrupt


def main() -> int:
    # avbruten med SIGTERM (t.ex. timeout): som Ctrl-C, så att finally nedan stänger Godot och inget blir kvar
    signal.signal(signal.SIGTERM, _interrupted)
    log = Path(tempfile.gettempdir()) / "worldscript_live_check_dryrun.log"
    fake = FakeRange(log)
    # skjutbanans moduler som live_check importerar
    for name in ("src", "src.engine", "src.engine.communication"):
        sys.modules[name] = types.ModuleType(name)
    tcp = types.ModuleType("src.engine.communication.tcp_network_handler")
    tcp.send_command = fake.send_command
    sys.modules[tcp.__name__] = tcp
    settings = types.ModuleType("src.engine.settings")
    settings.load_viewport_rect = lambda: types.SimpleNamespace(width=W, height=H)
    sys.modules[settings.__name__] = settings
    spec = importlib.util.spec_from_file_location("live_check", Path(__file__).with_name("live_check.py"))
    lc = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(lc)
    lc.LOG = log
    sys.argv = [sys.argv[0], "--skjutbana", tempfile.gettempdir(), "--gap", "3"] + sys.argv[1:]
    try:
        return lc.main()
    finally:
        if fake.p is not None and fake.p.poll() is None:
            fake.p.kill()


if __name__ == "__main__":
    raise SystemExit(main())
