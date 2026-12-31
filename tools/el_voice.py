#!/usr/bin/env python3
"""Röster från ElevenLabs, genererade i förväg (utvecklingsverktyg: spelaren gör aldrig nätanrop).

Ett manus (json) listar röster och repliker. Verktyget
- räknar kostnaden (1 kredit per tecken med v3/v4; taggarna räknas med) och frågar kontot hur mycket som finns kvar,
- vägrar om omgången kostar mer än --max (standard 1500) eller mer än vad som finns kvar,
- genererar en replik i taget (aldrig parallellt, inga automatiska omförsök) och skriver aldrig om en fil som finns
  (--redo <id> gör om just den repliken, medvetet),
- sparar den råa mp3:n i <ut>/ra/<id>.mp3 och för en loggbok (<ut>/logg.jsonl: röst-id, modell, text, inställningar,
  seed, tecken, krediter före och efter), så att varje ljud kan göras om,
- lägger effekterna lokalt (tools/audio_fx.py): <ut>/<id>.wav (rent) och <ut>/<id>_<fx>.wav per effektkedja.

Manus:
  {"model": "eleven_v4", "language": "sv", "settings": {"stability": 0.4, "similarity_boost": 0.75},
   "voices": {"lena": {"voice_id": "...", "name": "Elin", "public_owner_id": "..."}},
   "lines": [{"id": "lena_01", "voice": "lena", "text": "[tense, hushed] Larmet gick...", "seed": 11,
              "fx": [["radio"], ["far"]], "settings": {"stability": 0.3}, "model": "eleven_v3"}]}

Kör:
  python3 tools/el_voice.py manus.json --out DIR --plan          vad som skulle göras och vad det kostar (inga anrop)
  python3 tools/el_voice.py manus.json --out DIR [--only a,b] [--max 1500]
  python3 tools/el_voice.py manus.json --out DIR --fx-only       bara effekterna om (inga krediter)
  python3 tools/el_voice.py manus.json --add-voices              lägg till bibliotekets röster i kontot (tar en plats var)
CLI:t: elevenlabs i PATH, $EL_CLI eller npx-cachen (~/.npm/_npx/*/node_modules/.bin/elevenlabs).
"""
from __future__ import annotations

import argparse
import glob
import json
import os
import shutil
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audio_fx  # noqa: E402


def cli() -> str:
    for c in [os.environ.get("EL_CLI", ""), shutil.which("elevenlabs") or ""] + sorted(
            glob.glob(os.path.expanduser("~/.npm/_npx/*/node_modules/.bin/elevenlabs"))):
        if c and os.access(c, os.X_OK):
            return c
    sys.exit("hittar inte elevenlabs-CLI:t (sätt EL_CLI)")


def run_json(args: list[str]) -> object:
    p = subprocess.run([cli()] + args + ["--format", "json"], capture_output=True, text=True)
    if p.returncode != 0:
        sys.exit("elevenlabs %s: %s" % (" ".join(args[:3]), (p.stderr or p.stdout).strip()[:400]))
    return json.loads(p.stdout)


def credits_left() -> tuple[int, int]:
    d = run_json(["user", "subscription", "get"])
    return int(d["character_limit"]) - int(d["character_count"]), int(d["character_count"])


def my_voices() -> set[str]:
    d = run_json(["voices", "search", "--page-size", "100"])
    return {v["voice_id"] for v in (d.get("voices", []) if isinstance(d, dict) else d)}


def cost(line: dict) -> int:
    return len(line["text"])


def settings_of(doc: dict, line: dict) -> dict:
    s = dict(doc.get("settings", {}))
    s.update(line.get("settings", {}))
    return s


def raw_path(out: str, line: dict) -> str:
    return os.path.join(out, "ra", line["id"] + ".mp3")


def make_fx(out: str, line: dict) -> list[str]:
    src = raw_path(out, line)
    if not os.path.exists(src):
        return []
    a = audio_fx.normalize(audio_fx.load(src))
    made = []
    clean = os.path.join(out, line["id"] + ".wav")
    audio_fx.save(clean, a)
    made.append(clean)
    for chain in line.get("fx", []):
        chain = [chain] if isinstance(chain, str) else list(chain)
        p = os.path.join(out, "%s_%s.wav" % (line["id"], "+".join(chain)))
        audio_fx.save(p, audio_fx.apply(a, chain, seed=int(line.get("seed", 0))))
        made.append(p)
    return made


def generate(doc: dict, out: str, line: dict) -> bool:
    voice = doc["voices"][line["voice"]]
    model = line.get("model", doc.get("model", "eleven_v4"))
    st = settings_of(doc, line)
    dst = raw_path(out, line)
    tmp = dst + ".part"
    args = [cli(), "text-to-speech", "convert", "--voice-id", voice["voice_id"], "--model-id", model,
            "--text", line["text"], "--output-format", doc.get("format", "mp3_44100_128"), "--output", tmp,
            "--no-retry", "--quiet"]
    if doc.get("language"):
        args += ["--language-code", doc["language"]]
    # (seed skickas inte: v3 och v4 svarar 400 invalid_parameters på den; den används bara för effekterna här)
    if st:
        args += ["--voice-settings", json.dumps(st)]
    t0 = time.time()
    p = subprocess.run(args, capture_output=True, text=True)
    if p.returncode != 0 or not os.path.exists(tmp) or os.path.getsize(tmp) < 1000:
        err = (p.stderr or p.stdout)
        print("  FEL %s: %s" % (line["id"], " ".join(err.split())[:400]))
        if os.path.exists(tmp):
            os.remove(tmp)
        if "rate_limit" in err or "quota" in err:
            sys.exit("stoppar: kontots gräns (inga omförsök)")
        return False
    os.replace(tmp, dst)
    rec = {"id": line["id"], "voice": line["voice"], "voice_id": voice["voice_id"], "voice_name": voice.get("name", ""),
           "model": model, "text": line["text"], "settings": st, "seed": line.get("seed"),
           "language": doc.get("language"), "chars": cost(line),
           "s": round(time.time() - t0, 1), "at": time.strftime("%Y-%m-%d %H:%M:%S")}
    with open(os.path.join(out, "logg.jsonl"), "a", encoding="utf-8") as f:
        f.write(json.dumps(rec, ensure_ascii=False) + "\n")
    print("  ok %-22s %4d tecken (%.1f s)" % (line["id"], cost(line), rec["s"]))
    time.sleep(1.5)   # lugnt: gratiskontot har en låg gräns för anrop
    return True


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("manus")
    ap.add_argument("--out", required=False)
    ap.add_argument("--plan", action="store_true")
    ap.add_argument("--only", default="")
    ap.add_argument("--redo", default="")
    ap.add_argument("--max", type=int, default=1500)
    ap.add_argument("--fx-only", action="store_true")
    ap.add_argument("--add-voices", action="store_true")
    a = ap.parse_args()
    doc = json.load(open(a.manus, encoding="utf-8"))
    if a.add_voices:
        have = my_voices()
        for key, v in doc["voices"].items():
            if v["voice_id"] in have:
                print("  finns redan: %s (%s)" % (key, v.get("name")))
                continue
            run_json(["voices", "share", "--public-user-id", v["public_owner_id"], "--voice-id", v["voice_id"],
                      "--new-name", v.get("name", key)])
            print("  lade till: %s (%s)" % (key, v.get("name")))
        return 0
    if not a.out:
        sys.exit("--out behövs")
    os.makedirs(os.path.join(a.out, "ra"), exist_ok=True)
    only = {x for x in a.only.split(",") if x}
    redo = {x for x in a.redo.split(",") if x}
    lines = [ln for ln in doc["lines"] if not only or ln["id"] in only or ln["id"] in redo]
    ids = [ln["id"] for ln in doc["lines"]]
    if len(ids) != len(set(ids)):
        sys.exit("samma id två gånger i manuset")
    if a.fx_only:
        for ln in lines:
            for p in make_fx(a.out, ln):
                print("  " + p)
        return 0
    todo = [ln for ln in lines if ln["id"] in redo or not os.path.exists(raw_path(a.out, ln))]
    total = sum(cost(ln) for ln in todo)
    left, used = credits_left()
    print("%d repliker att göra (%d finns redan), %d krediter; kontot har %d kvar (%d använda)" % (
        len(todo), len(lines) - len(todo), total, left, used))
    for ln in todo:
        print("  %-22s %-8s %4d  %s" % (ln["id"], ln["voice"], cost(ln), ln["text"][:90]))
    if a.plan:
        return 0
    if total > a.max:
        sys.exit("omgången kostar %d krediter, mer än --max %d: dela upp den eller höj gränsen medvetet" % (total, a.max))
    if total > left:
        sys.exit("kontot har bara %d krediter kvar" % left)
    for ln in todo:   # en i taget; ett fel stoppar inte de andra, men inget görs om automatiskt
        if ln["id"] in redo and os.path.exists(raw_path(a.out, ln)):
            os.remove(raw_path(a.out, ln))
        if generate(doc, a.out, ln):
            make_fx(a.out, ln)
    print("kvar på kontot: %d krediter" % credits_left()[0])
    return 0


if __name__ == "__main__":
    sys.exit(main())
