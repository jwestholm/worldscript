#!/usr/bin/env python3
"""Text -> spel (prototyp, utan AI): en mening på svenska blir ett WorldScript-demo ur katalogens spel.

    python3 tools/text_to_game.py "Jag vill ha två fiender som rycker fram i en skitig stadsmiljö, vi ska bekämpa dem innan de hinner skjuta oss"
    python3 tools/text_to_game.py --name tva_fiender "..."      mappens namn (annars ett kort namn ur meningen)
    python3 tools/text_to_game.py "En stor lägenhet med vardagsrum, kök och sovrum där allt går sönder, gröna väggar"

Två spel ur katalogen: fiender (game.framryckning, bakgatan) eller allt-går-sönder (game.pang: rummen ur
demos/pang/tools/rumsmallar.py: vardagsrum, kök, sovrum, arbetsrum; storlek, väggfärg, köksluckor, tv, bokhyllor,
lampor, växter). Skriver demos/genererat/<namn>/demo.json och worlds/ och säger hur man kör det. Deterministisk: samma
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
sys.path.insert(0, os.path.join(ROOT, "demos", "pang", "tools"))
import banlib  # noqa: E402  (PANG2!:s banor: färgregeln, inga människor)
import rumsmallar  # noqa: E402  (rum i valfri bredd)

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
    if want["template"] != "pang" and re.search(r"skog|öken|berg|strand|snö|vinter|djungel|by\b|landsbygd", t):
        notes.append("bara bakgatan (stad) finns som miljö för fiender än: använder den")
    elif want["template"] != "pang" and not re.search(r"stad|gata|gränd|urban|förort|bakgård|kvarter|stadsmiljö", t):
        notes.append("ingen miljö nämnd: bakgatan")
    if want["template"] == "pang":
        want.update(understand_rooms(t, notes))
    if re.search(r"hinner skjuta|skjuter på oss|skjuter tillbaka|skjuta oss", t):
        notes.append("fienderna skjuter (sikta-skjuta vid varje skydd)")
    return want, notes


ROOMS = [("vardagsrum", r"vardagsrum|soffa|tv-hörna|tv:n|\btv\b|vardagsrummet"),
         ("kok", r"\bkök|köket|köks|kyl|spis|diskbänk"),
         ("sovrum", r"sovrum|säng|sovrummet"),
         ("arbetsrum", r"arbetsrum|kontor|skrivbord|hemmakontor")]


def understand_rooms(t, notes):
    """Allt-går-sönder: vilka rum, i vilken ordning de nämns, hur stora, färger och prylar."""
    found = []
    for sort, rx in ROOMS:
        m = re.search(rx, t)
        if m:
            found.append((m.start(), sort))
    rooms = [s for _, s in sorted(found)]
    if not rooms:
        rooms = ["vardagsrum", "kok"]
        notes.append("inga rum nämnda: vardagsrum och kök")
    if len(rooms) > 4:
        rooms = rooms[:4]
    width = 4.8
    if re.search(r"\bliten|litet|små|trång|etta|studentlya", t):
        width = 4.2
    elif re.search(r"\bstor|stort|rymlig|villa|lyxig|dyr", t):
        width = 5.6
    wall = "vit"
    for word, key in (("grön", "grön"), ("gul", "gul"), ("mint", "mint"), ("blå", "blå")):
        if re.search(word + r"\w*\s+(vägg|väggar|tapet)", t):
            wall = key
    luckor = "vit"
    for word, key in (("grön", "grön"), ("gul", "gul")):
        if re.search(word + r"\w*\s+(kök|köks|lucko)", t):
            luckor = key
    if re.search(r"röd|svart|mörk", t):
        notes.append("röda, svarta och mörka ytor syns inte i skjutbanans kamera: ljusa färger i stället")
    opts = {"tv": not re.search(r"ingen tv|utan tv", t), "bokhyllor": not re.search(r"inga bokhyllor|utan bokhyllor", t),
            "lampor": 2 if re.search(r"lampor|ljuskronor|mycket ljus", t) else 1,
            "vaxter": bool(re.search(r"växt|blomm|grönt", t)), "luckor": luckor}
    if re.search(r"människ|person|folk|fiend|spöke", t):
        notes.append("PANG2! har inga människor eller fiender: bara prylar")
    return {"rooms": rooms, "width": width, "wall": wall, "room_opts": opts}


def build_pang(text, want, name, out):
    """Allt-går-sönder: en bana ur rumsmallarna i demots mapp, demot ärver PANG2!:s regler och priser."""
    base = json.load(open(os.path.join(ROOT, "demos", "pang", "demo.json")))
    seed = "0x" + hashlib.sha1(text.strip().encode()).hexdigest()[:6]
    bid = re.sub(r"[^a-z0-9_]", "_", name.lower())
    b = banlib.Bana(bid, "Din bana", seed=seed, worlds_dir=os.path.join(out, "worlds"))
    rumsmallar.bygg(b, [(s, dict(want["room_opts"])) for s in want["rooms"]], bredd=want["width"], vagg=want["wall"])
    bana = b.save()
    demo = dict(base)
    demo["summary"] = text
    demo["start_world"] = bana["world"]
    demo["views"] = bana["views"]
    demo["views_by_world"] = {}
    gd = dict(base["game_data"])
    gd["banor"] = [{"name": bana["name"], "world": bana["world"], "rooms": bana["rooms"]}]
    demo["game_data"] = gd
    return demo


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
    name = a.name or "spel_" + hashlib.sha1(a.text.strip().encode()).hexdigest()[:6]
    out = os.path.join(ROOT, "demos", "genererat", name)
    os.makedirs(os.path.join(out, "worlds"), exist_ok=True)
    rel = os.path.relpath(out, ROOT)
    if want["template"] == "pang":
        demo = build_pang(a.text, want, name, out)
        with open(os.path.join(out, "demo.json"), "w") as f:
            json.dump(demo, f, ensure_ascii=False, indent=1)
            f.write("\n")
        print("förstod: spel game.pang (allt går sönder), rum: %s, bredd %.1f m, väggar %s" % (
            ", ".join(want["rooms"]), want["width"], want["wall"]))
        for n in notes:
            print("  -", n)
        print("skrev %s/demo.json" % rel)
        print("kör:  godot4 --audio-driver Dummy --path . -- --demo res://%s/demo.json" % rel)
        return
    demo, world = build(a.text, want)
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
    print("skrev %s/demo.json" % rel)
    print("kör:  godot4 --audio-driver Dummy --path . -- --demo res://%s/demo.json" % rel)


if __name__ == "__main__":
    main()
