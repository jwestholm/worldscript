#!/usr/bin/env python3
"""Text -> spel (prototyp, utan AI): en mening på svenska blir ett WorldScript-demo ur katalogens spel.

    python3 tools/text_to_game.py "Jag vill ha två fiender som rycker fram i en skitig stadsmiljö, vi ska bekämpa dem innan de hinner skjuta oss"
    python3 tools/text_to_game.py --name tva_fiender "..."      mappens namn (annars ett kort namn ur meningen)

Skriver demos/genererat/<namn>/demo.json och worlds/gatan.json och säger hur man kör det. Deterministisk: samma
mening ger samma demo. Tolkningen är enkla nyckelord. Den visar kedjan som en AI senare gör med katalogen som kontrakt
(`godot4 ... -- --catalog fil.json`: spelen är typen game, med schema för game_data):

    mening -> spel ur katalogen (game.framryckning) -> game_data (antal, fart, vågor, liv) -> värld (miljö, skick)

Skriver ut vad den förstod och vad den inte kunde göra (miljöer som inte finns än)."""
import argparse
import hashlib
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "demos", "framryckning", "tools"))
import mk_gatan  # noqa: E402  (bakgatan: värld, startpunkter och skydd)

NUM = {"en": 1, "ett": 1, "två": 2, "tre": 3, "fyra": 4, "fem": 5, "sex": 6, "sju": 7, "åtta": 8, "nio": 9, "tio": 10,
       "ensam": 1, "par": 2, "några": 3, "många": 6}
NUM_RE = r"(\d+|en|ett|två|tre|fyra|fem|sex|sju|åtta|nio|tio|några|många)"
ENEMY = r"(fiende|fiender|fienden|soldat|soldater|motståndare|terrorist|terrorister|anfallare|banditer|bandit)"


def number(word):
    return int(word) if word.isdigit() else NUM.get(word, 0)


def understand(text):
    """Meningen -> ett speldokument i ord (mall, antal, tempo, vågor, liv, miljö) plus anteckningar."""
    t = text.lower()
    notes = []
    want = {"template": "framryckning", "enemies": 2, "tempo": "normal", "waves": 1, "lives": 3,
            "env": "street", "grime": 0.7, "graffiti": 1.0, "mess": 1.0}
    if re.search(r"sönder|förstör|krossa|pang|vandalis", t) and not re.search(ENEMY, t):
        want["template"] = "pang"
    m = re.search(NUM_RE + r"\s+(?:\w+\s+){0,2}" + ENEMY, t)
    if m:
        want["enemies"] = max(1, min(12, number(m.group(1))))
    elif re.search(ENEMY, t):
        notes.append("inget antal fiender: två")
    m = re.search(NUM_RE + r"\s+vågor", t)
    if m:
        want["waves"] = max(1, min(6, number(m.group(1))))
    elif re.search(r"fler och fler|våg efter våg|vågor", t):
        want["waves"] = 3
    m = re.search(NUM_RE + r"\s+liv", t)
    if m:
        want["lives"] = max(1, min(9, number(m.group(1))))
    if re.search(r"snabb|stress|svår|aggressiv|hets|blixt", t):
        want["tempo"] = "fast"
    elif re.search(r"lugn|långsam|lätt|nybörjare|barn|enkel", t):
        want["tempo"] = "slow"
    if re.search(r"skitig|smutsig|sliten|förfallen|ruffig|nedgången|sunkig|ful", t):
        want["grime"] = 0.95
        want["graffiti"] = 1.6
        want["mess"] = 1.8
    elif re.search(r"\bren\b|fin|städad|ny", t):
        want["grime"] = 0.25
        want["graffiti"] = 0.3
        want["mess"] = 0.3
    if re.search(r"skog|öken|berg|strand|snö|vinter|djungel|by\b|landsbygd", t):
        notes.append("bara bakgatan (stad) finns som miljö för fiender än: använder den")
    elif not re.search(r"stad|gata|gränd|urban|förort|bakgård|kvarter|stadsmiljö", t):
        notes.append("ingen miljö nämnd: bakgatan")
    if want["template"] == "pang":
        notes.append("allt-går-sönder (game.pang) finns i demos/pang; den här prototypen gör bara fiendespel än")
        want["template"] = "framryckning"
    if re.search(r"hinner skjuta|skjuter på oss|skjuter tillbaka|skjuta oss", t):
        notes.append("fienderna skjuter (sikta-skjuta vid varje skydd)")
    return want, notes


def enemy_paths(n, wave, tempo):
    """n fiender: varannan sida, startar efter varandra, långt bort -> nära genom gatans skydd."""
    walk = {"slow": 1.6, "normal": 2.1, "fast": 2.8}[tempo] + 0.15 * wave
    aim = max(1.2, {"slow": 4.2, "normal": 3.3, "fast": 2.3}[tempo] - 0.25 * wave)
    gap = {"slow": 2.4, "normal": 1.6, "fast": 1.0}[tempo]
    out = []
    for i in range(n):
        k = i + wave
        path = [mk_gatan.STARTS[k % len(mk_gatan.STARTS)], mk_gatan.COVERS["far"][k % 4],
                mk_gatan.COVERS["mid"][(k + 1) % 4], mk_gatan.COVERS["near"][(k + 2) % 4]]
        out.append({"path": [[round(x, 2), round(z, 2)] for x, z in path], "delay": round(i * gap, 2),
                    "aim_s": round(aim + 0.2 * (i % 3), 2), "walk_mps": round(walk - 0.1 * (i % 2), 2)})
    return out


def build(text, want):
    base = json.load(open(os.path.join(ROOT, "demos", "framryckning", "demo.json")))
    waves = []
    names = ["Bakgatan", "Förstärkning", "Sista stöten", "Fler kommer", "Ingen reträtt", "Slutet"]
    for w in range(want["waves"]):
        n = min(12, want["enemies"] + w)
        waves.append({"name": names[w % len(names)], "view": 0, "enemies": enemy_paths(n, w, want["tempo"])})
    demo = dict(base)
    demo["title"] = "FRAMRYCKNING"
    demo["summary"] = text
    demo["game_data"] = {"title": "FRAMRYCKNING", "lives": want["lives"], "kind": "soldier", "waves": waves}
    world = mk_gatan.world(grime=want["grime"], graffiti_scale=want["graffiti"], mess=want["mess"])
    return demo, world


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("text")
    ap.add_argument("--name", default="")
    a = ap.parse_args()
    want, notes = understand(a.text)
    demo, world = build(a.text, want)
    name = a.name or "spel_" + hashlib.sha1(a.text.strip().encode()).hexdigest()[:6]
    out = os.path.join(ROOT, "demos", "genererat", name)
    os.makedirs(os.path.join(out, "worlds"), exist_ok=True)
    with open(os.path.join(out, "demo.json"), "w") as f:
        json.dump(demo, f, ensure_ascii=False, indent=1)
        f.write("\n")
    with open(os.path.join(out, "worlds", "gatan.json"), "w") as f:
        json.dump(world, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("förstod: spel game.%s, %d fiender, %d våg(or), %d liv, tempo %s, miljö bakgatan (smuts %.2f)" % (
        want["template"], want["enemies"], want["waves"], want["lives"], want["tempo"], want["grime"]))
    for n in notes:
        print("  -", n)
    rel = os.path.relpath(out, ROOT)
    print("skrev %s/demo.json" % rel)
    print("kör:  godot4 --audio-driver Dummy --path . -- --demo res://%s/demo.json" % rel)


if __name__ == "__main__":
    main()
