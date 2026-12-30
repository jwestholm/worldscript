#!/usr/bin/env python3
"""Text -> spel (prototyp, utan AI): en mening på svenska blir ett WorldScript-demo ur katalogens spel.

    python3 tools/text_to_game.py "Jag vill ha två fiender som rycker fram i en skitig stadsmiljö, vi ska bekämpa dem innan de hinner skjuta oss"
    python3 tools/text_to_game.py --name tva_fiender "..."      mappens namn (annars ett kort namn ur meningen)
    python3 tools/text_to_game.py --check "..."                 pröva också skjutbanans kamerakrav (range_report)
    python3 tools/text_to_game.py --selftest                    meningarna i ROUTES blir rätt spel
    python3 tools/text_to_game.py "En stor lägenhet med vardagsrum, kök och sovrum där allt går sönder, gröna väggar"
    python3 tools/text_to_game.py "Ballongspel för två i en snöig park med gröna och gula ballonger, 15 var, snabba"
    python3 tools/text_to_game.py "Skjuta burkar på ett bord 30 meter bort, tre skott var, på vintern"
    python3 tools/text_to_game.py "Prylar som dyker upp en i taget, tio prylar var, fyra sekunder, på hösten"

Fem spel ur katalogen: ballonger för två (game.ballonger: antal, färger, tid, missar, fart, storlek, årstid i
parken), burkar och prylar på ett bord för två (game.skjutprylar: avstånd, skott, årstid), prylar som pekas ut en i
taget på tid (game.pryljakt: "mål dyker upp", avstånd, antal, sekunder, årstid), fiender (game.framryckning, bakgatan) eller allt-går-sönder (game.pang: rummen ur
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
sys.path.insert(0, os.path.join(ROOT, "demos", "krigsstigen", "tools"))
import mk_krigsstigen  # noqa: E402  (Säters paviljong i dagsljus: krigsstigens första stopp)
sys.path.insert(0, os.path.join(ROOT, "demos", "pang", "tools"))
import banlib  # noqa: E402  (PANG2!:s banor: färgregeln, inga människor)
import rumsmallar  # noqa: E402  (rum i valfri bredd)
sys.path.insert(0, os.path.join(ROOT, "demos", "skjutprylar", "tools"))
import mk_skjutprylar  # noqa: E402  (stationerna med bord och prylar)
sys.path.insert(0, os.path.join(ROOT, "demos", "pryljakt", "tools"))
import mk_pryljakt  # noqa: E402  (samma bord, en pryl i taget pekas ut)

NUM = {"en": 1, "ett": 1, "två": 2, "tre": 3, "fyra": 4, "fem": 5, "sex": 6, "sju": 7, "åtta": 8, "nio": 9, "tio": 10,
       "ensam": 1, "par": 2, "några": 3, "många": 6}
NUM_RE = r"(\d+|en|ett|två|tre|fyra|fem|sex|sju|åtta|nio|tio|några|många)"
ENEMY = r"(fiende|fiender|fienden|soldat|soldater|motståndare|terrorist|terrorister|anfallare|banditer|bandit)"
# mål dyker upp (PRYLJAKT): en pryl i taget, på tid ("hinner skjuta" hör till fiendemeningen och räknas inte)
POPUP = r"dyker upp|pekas ut|pekar ut|\bpilen?\b|reaktion|reflex|snabbhet|innan tiden|på tid\b|tidsgräns"


def number(word):
    return int(word) if word.isdigit() else NUM.get(word, 0)


def understand(text):
    """Meningen -> ett speldokument i ord (mall, antal, tempo, vågor, liv, miljö) plus anteckningar."""
    t = text.lower()
    # "så många (prylar) som möjligt" är inget antal (annars blir "många" sex)
    t = re.sub(r"\bså många\b", "så", t)
    notes = []
    want = {"template": "framryckning", "enemies": 2, "tempo": "normal", "waves": 1, "lives": 3,
            "env": "street", "grime": 0.7, "graffiti": 1.0, "mess": 1.0}
    if re.search(r"ballong", t):
        want["template"] = "ballonger"
        want.update(understand_balloons(t, notes))
        return want, notes
    rooms = re.search(r"lägenhet|vardagsrum|sovrum|kök|arbetsrum|kontor|villa|\brum\b|rummet", t)
    # inte allt-går-sönder ("krossa allt innan tiden ...") och inte skjutprylar med skott ("fem skott, snabbhet")
    popup = bool(re.search(POPUP, t)) and not rooms and not re.search(r"sönder|förstör|krossa|pang|vandalis", t) \
        and not re.search(NUM_RE + r"\s+skott", t)
    if (popup or re.search(r"burk|skjutpryl|nallebjörn|pryljakt|\bpryl", t) or (not rooms and re.search(r"\bflask", t) and not re.search(r"sönder|förstör|krossa|pang|vandalis", t)) or
            (not rooms and re.search(r"(?:flask|pryl|grej|sak|nalle)\w*\b.{0,30}\b(?:bord|hylla|planka)", t))) \
            and not re.search(ENEMY, t):
        popup = popup or "pryljakt" in t
        want["template"] = "pryljakt" if popup else "skjutprylar"
        want.update(understand_cans(t, notes, popup))
        return want, notes
    # ett rum utan fiender är allt-går-sönder ("skjuta flaskor i köket", "ett rum med en tv och en lampa")
    if (rooms or re.search(r"sönder|förstör|krossa|pang|vandalis", t)) and not re.search(ENEMY, t):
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
    if re.search(r"snabb|\bfort\b|kvick|stress|svår|aggressiv|hets|blixt", t):
        want["tempo"] = "fast"
    elif re.search(r"lugn|långsam|lätt|nybörjare|barn|enkel", t):
        want["tempo"] = "slow"
    if re.search(r"skitig|smutsig|sliten|förfallen|ruffig|nedgången|sunkig|ful", t):
        want["grime"] = 0.95
        want["graffiti"] = 1.6
        want["mess"] = 1.8
    elif re.search(r"\bren\b|\bfin\b|\bfint\b|städad|\bny\b|\bnytt\b|nybyggd", t):
        want["grime"] = 0.25
        want["graffiti"] = 0.3
        want["mess"] = 0.3
    if want["template"] != "pang" and re.search(r"säter|sjukhus|paviljong|dårhus|anstalt|hospital", t):
        want["env"] = "sater"
        notes.append("miljö: Säters fasta paviljong i dagsljus (krigsstigens första stopp)")
    elif want["template"] != "pang" and re.search(r"skog|öken|berg|strand|snö|vinter|djungel|by\b|landsbygd|\bpark\b|\bparken\b", t):
        notes.append("bara bakgatan (stad) finns som miljö för fiender än: använder den")
    elif want["template"] != "pang" and not re.search(r"stad|gata|gränd|urban|förort|bakgård|kvarter|stadsmiljö", t):
        notes.append("ingen miljö nämnd: bakgatan")
    if want["template"] == "pang":
        want.update(understand_rooms(t, notes))
    # hur länge fienderna hukar bakom varje skydd innan de reser sig och siktar
    if re.search(r"(?:inte|aldrig) (?:gömmer|hukar|tar skydd)|(?:gömmer sig|hukar|tar skydd) (?:inte|aldrig)|"
                 r"utan skydd|står öppet|i det öppna", t):
        want["hide_s"] = 0.0
        notes.append("fienderna tar inte skydd: siktar direkt vid varje stopp")
    elif re.search(r"gömmer sig|hukar|tar skydd|bakom (?:bilar|skydd|containrar|hörn)|lömsk|fega", t):
        want["hide_s"] = 2.2
        notes.append("fienderna hukar länge bakom skydden innan de reser sig")
    if re.search(r"hinner skjuta|skjuter på oss|skjuter tillbaka|skjuta oss", t):
        notes.append("fienderna skjuter (sikta-skjuta vid varje skydd)")
    return want, notes


# ljusa nyanser som skjutbanans kamera ser (COLOR_GUIDE: ingen ren röd, inget mörkt)
COLORS = [("blå", r"\bblå", [0.45, 0.72, 1.0]), ("rosa", r"\brosa|\bröd", [1.0, 0.67, 0.65]),
          ("gul", r"\bgul", [1.0, 0.86, 0.3]), ("grön", r"\bgrön", [0.55, 0.9, 0.5]),
          ("lila", r"\blila|violett", [0.78, 0.66, 1.0]), ("orange", r"\borange", [1.0, 0.72, 0.4]),
          ("turkos", r"turkos", [0.45, 0.9, 0.88]), ("vit", r"\bvit", [0.96, 0.96, 0.94])]


def understand_balloons(t, notes):
    """Ballongspelet: antal per spelare, färgerna i den ordning de nämns, tid, missar, nivåer, fart, storlek, årstid."""
    out = {}
    m = re.search(NUM_RE + r"\s+(?:ballonger|st|var|per spelare|styck)", t)
    out["balloons"] = max(1, min(60, number(m.group(1)))) if m else 30
    m = re.search(NUM_RE + r"\s+sekunder", t)
    out["shot_s"] = max(3, min(120, number(m.group(1)))) if m else 20
    m = re.search(NUM_RE + r"\s+miss", t)
    out["misses"] = max(1, min(10, number(m.group(1)))) if m else 3
    m = re.search(NUM_RE + r"\s+(?:nivåer|omgångar|rundor)", t)
    out["levels"] = max(1, min(99, number(m.group(1)))) if m else 30
    found = sorted((mm.start(), name, rgb) for name, rx, rgb in COLORS for mm in [re.search(rx, t)] if mm)
    if re.search(r"\bröd", t):
        notes.append("röd syns inte för skjutbanans kamera: ljust korallrosa i stället")
    cols = [(n, c) for _, n, c in found][:2]
    for n, c in [("blå", COLORS[0][2]), ("rosa", COLORS[1][2])]:
        if len(cols) < 2 and n not in [x[0] for x in cols]:
            cols.append((n, c))
    if len(found) < 2:
        notes.append("färger: %s (spelare 1) och %s (spelare 2)" % (cols[0][0], cols[1][0]))
    used = [n for n, _ in cols]
    rgb = {n: c for n, _, c in COLORS}
    pn = next(n for n in ("gul", "vit", "turkos") if n not in used)   # powerups: tydligt annan än spelarnas
    power = (pn, rgb[pn])
    out["colors"] = [c for _, c in cols]
    out["color_names"] = used
    out["power"] = power
    out["speed"] = 1.5 if re.search(r"snabb|svår|stress|hets", t) else 0.7 if re.search(r"lugn|långsam|lätt|barn|enkel", t) else 1.0
    out["radius"] = 32.0 if re.search(r"stora ballong|jättestora|stor ballong", t) else 18.0 if re.search(r"små ballong|pyttesmå|liten ballong", t) else 24.0
    out["season"] = ("winter" if re.search(r"vinter|snö", t) else "autumn" if re.search(r"höst", t) else
                     "spring" if re.search(r"vår\b|våren", t) else "summer")
    if not re.search(r"park", t):
        notes.append("ingen plats nämnd: parken")
    elif re.search(r"strand|skog|stad|inne|rum", t):
        notes.append("bara parken finns för ballongerna än")
    return out


def understand_cans(t, notes, popup=False):
    """Skjutprylar: avstånd, skott per spelare, årstid (bordet står på en gräsmatta i parken). PRYLJAKT (popup):
    utpekningar per spelare och tiden för första prylen i stället för skott."""
    out = {}
    if popup:
        m = re.search(NUM_RE + r"\s+(?:\w+\s+)?(?:prylar|mål|utpekningar|gånger|burkar)", t)
        out["calls"] = max(1, min(30, number(m.group(1)))) if m else 7
        m = re.search(r"(\d+(?:[.,]\d+)?|" + NUM_RE[1:-1] + r")\s*(?:s\b|sek)", t)
        ts = (float(m.group(1).replace(",", ".")) if m and m.group(1)[0].isdigit() else float(number(m.group(1)))) if m else 5.0
        if m and not 1.5 <= ts <= 15.0:
            notes.append("%s s går inte: mellan 1,5 och 15 s" % m.group(1))
        out["time_s"] = max(1.5, min(15.0, ts))
        if re.search(r"snabb|svår|stress", t) and not m:
            out["time_s"] = 3.5
        if out["calls"] > 7:
            notes.append("sju prylar står på bordet: de som missas kan pekas ut igen")
    m = re.search(r"(\d+)\s*(?:m\b|meter)", t)
    d = int(m.group(1)) if m else 20
    if not m:
        notes.append("inget avstånd: 20 meter (originalets)")
    elif d < 10 or d > 45:
        notes.append("avståndet %d m går inte: duken visar bordet bara mellan 10 och 45 m" % d)
    out["dist"] = float(max(10, min(45, d)))
    m = re.search(NUM_RE + r"\s+skott", t)
    out["shots"] = max(1, min(20, number(m.group(1)))) if m else 5
    out["season"] = ("winter" if re.search(r"vinter|snö", t) else "autumn" if re.search(r"höst", t) else
                     "spring" if re.search(r"vår\b|våren", t) else "summer")
    if re.search(r"ensam|en spelare|själv\b", t):
        notes.append("spelet är för två (turas om): en spelare kan skjuta båda omgångarna")
    if re.search(r"inne|rum\b|kök|källare|skog|strand", t):
        notes.append("bara gräsmattan i parken finns för bordet än")
    return out


def build_cans(text, want, name, out):
    """Skjutprylar: stationerna ur demos/skjutprylar på valt avstånd och i vald årstid, game_data ur meningen."""
    seed = "0x" + hashlib.sha1(text.strip().encode()).hexdigest()[:6]
    world = mk_skjutprylar.world(want["dist"], want["season"], seed, re.sub(r"[^a-z0-9_]", "_", name.lower()))
    if want["template"] == "pryljakt":
        world["title"] = "Pryljakt"
    with open(os.path.join(out, "worlds", "garden.json"), "w") as f:
        json.dump(world, f, ensure_ascii=False, indent=1)
        f.write("\n")
    if want["template"] == "pryljakt":
        demo = mk_pryljakt.demo(want["dist"], want["calls"], want["time_s"])
        demo["game_data"]["time_min_s"] = min(3.0, want["time_s"])
    else:
        demo = mk_skjutprylar.demo(want["dist"], want["shots"])
    demo["summary"] = text
    return demo


def build_balloons(text, want, name, out):
    """Ballongspelet: parken ur demos/ballonger i vald årstid, game_data ur meningen."""
    base = json.load(open(os.path.join(ROOT, "demos", "ballonger", "demo.json")))
    world = json.load(open(os.path.join(ROOT, "demos", "ballonger", "worlds", "parken.json")))
    world["world_id"] = re.sub(r"[^a-z0-9_]", "_", name.lower())
    world["seed"] = "0x" + hashlib.sha1(text.strip().encode()).hexdigest()[:6]
    world["season"] = want["season"]
    # (vintern: snön är ljus nog, utan extra exponering bränns den och ballongerna ut)
    mk_skjutprylar.season_look(world, want["season"])
    with open(os.path.join(out, "worlds", "parken.json"), "w") as f:
        json.dump(world, f, ensure_ascii=False, indent=1)
        f.write("\n")
    demo = dict(base)
    demo["summary"] = text
    demo["game_data"] = {"balloons": want["balloons"], "shot_s": float(want["shot_s"]), "misses": want["misses"],
                         "levels": want["levels"], "colors": want["colors"], "power_color": want["power"][1],
                         "speed": want["speed"], "radius_px": want["radius"]}   # inget frö: nytt parti varje gång
    return demo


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
    other = re.findall(r"badrum\w*|toalett\w*|tvättstug\w*|hallen\b|\bhall\b|källare\w*|garage\w*|barnrum\w*", t)
    if other:
        notes.append("%s finns inte än: %s" % (", ".join(dict.fromkeys(other)),
                                              "de andra rummen" if rooms else "vardagsrum och kök"))
    if not rooms:
        rooms = ["vardagsrum", "kok"]
        if not other:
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


def enemy_paths(n, wave, tempo, hide_s=1.0):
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
                    "aim_s": round(aim + 0.2 * (i % 3), 2), "walk_mps": round(walk - 0.1 * (i % 2), 2),
                    "hide_s": hide_s})   # hukar bakom skyddet en stund innan den reser sig och siktar
    return out


def build(text, want):
    sater = want.get("env") == "sater"
    base = json.load(open(os.path.join(ROOT, "demos", "krigsstigen" if sater else "framryckning", "demo.json")))
    waves = []
    names = (["Framsidan", "Ur entrén", "Sista stöten", "Fler kommer", "Ingen reträtt", "Slutet"] if sater else
             ["Bakgatan", "Förstärkning", "Sista stöten", "Fler kommer", "Ingen reträtt", "Slutet"])
    paths = mk_krigsstigen.enemy_paths if sater else enemy_paths
    for w in range(want["waves"]):
        n = min(12, want["enemies"] + w)
        waves.append({"name": names[w % len(names)], "view": 0, "enemies": paths(n, w, want["tempo"], want.get("hide_s", 1.0))})
    demo = dict(base)
    title = "KRIGSSTIGEN" if sater else "FRAMRYCKNING"
    demo["title"] = title
    demo["summary"] = text
    demo["game_data"] = {"title": title, "lives": want["lives"], "kind": "soldier", "waves": waves}
    if sater:
        # krigsstigens värld som den är (skydd, ljus för kameran), från demos/genererat/<namn>/worlds/
        world = {"schema_version": 3, "extends": "../../../krigsstigen/worlds/sater_strid.json",
                 "world_id": "sater_strid", "title": "Säter – " + text[:60]}
    else:
        world = mk_gatan.world(grime=want["grime"], graffiti_scale=want["graffiti"], mess=want["mess"])
    return demo, world


# meningar och spelet de ska bli (--selftest): exemplen överst och fall som gått fel förut
ROUTES = [
    ("Jag vill ha två fiender som rycker fram i en skitig stadsmiljö, vi ska bekämpa dem innan de hinner skjuta oss", "framryckning"),
    ("En stor lägenhet med vardagsrum, kök och sovrum där allt går sönder, gröna väggar", "pang"),
    ("Ballongspel för två i en snöig park med gröna och gula ballonger, 15 var, snabba", "ballonger"),
    ("Skjuta burkar på ett bord 30 meter bort, tre skott var, på vintern", "skjutprylar"),
    ("Prylar som dyker upp en i taget, tio prylar var, fyra sekunder, på hösten", "pryljakt"),
    ("Skjut ner flaskor från ett bord", "skjutprylar"),
    ("Allt går sönder på tid", "pang"),
    ("Krossa allt innan tiden tar slut", "pang"),
    ("Skjuta flaskor på en hylla, fem skott, snabbhet", "skjutprylar"),
    ("Fiender som dyker upp bakom husen", "framryckning"),
    ("Mål som dyker upp på ett bord 25 meter bort, 3 sekunder", "pryljakt"),
    ("Jag vill skjuta på flaskor i skogen på sommaren", "skjutprylar"),
    ("Krossa flaskor i köket", "pang"),
    ("Ett badrum fullt av saker som går sönder", "pang"),
    ("Tre fiender i en park som springer snabbt", "framryckning"),
    ("Fiender som kommer ut ur sjukhuset i Säter", "framryckning"),
    ("Krossa alla flaskor", "pang"),
    ("Slå sönder flaskor i källaren", "pang"),
    # som rösten hör dem ("skapa spel ..." i skjutbanans meny): korta, gemener, siffror
    ("skjuta flaskor i köket", "pang"),
    ("ett rum med en tv och en lampa", "pang"),
    ("10 prylar på vintern", "skjutprylar"),
    ("3 fiender som gömmer sig vid sjukhuset i säter", "framryckning"),
    ("fem ballonger", "ballonger"),
]


def selftest():
    bad = 0
    for text, want in ROUTES:
        got = understand(text)[0]["template"]
        if got != want:
            bad += 1
        print("%s  %-12s %s" % ("ok " if got == want else "FEL", got, text))
    w = understand("pryljakt med 5 mål, 2,5 sek")[0]
    if (w.get("calls"), w.get("time_s")) != (5, 2.5):
        bad += 1
        print("FEL  antal och sekunder: %s" % w)
    for text, hide in (("Fiender som gömmer sig bakom bilar och skjuter", 2.2), ("Två fiender som står öppet", 0.0),
                       ("Fienderna gömmer sig inte", 0.0), ("Fiender som aldrig hukar", 0.0),
                       ("Två fiender i en stad", None)):
        got = understand(text)[0].get("hide_s")
        if got != hide:
            bad += 1
            print("FEL  hukandet i '%s': %s" % (text, got))
    if any("bara bakgatan" in n for n in understand("Fiender bakom parkerade bilar på gatan")[1]):
        bad += 1
        print("FEL  'parkerade' räknades som en park")
    if understand("Två fiender i en ny stad som finns")[0]["grime"] != 0.25 or \
            understand("Två fiender där det finns smuts")[0]["grime"] != 0.7:
        bad += 1
        print("FEL  'finns' räknades som 'fin'")
    if understand("Tre fiender vid Säters paviljong")[0].get("env") != "sater" or \
            understand("Två fiender i en stad")[0].get("env") != "street":
        bad += 1
        print("FEL  miljön för fiender (Säter eller bakgatan)")
    w = understand("Skjut så många prylar som möjligt innan tiden tar slut")[0]
    if w.get("calls") != 7:
        bad += 1
        print("FEL  'så många som möjligt' blev ett antal: %s" % w.get("calls"))
    print("TEXT_TO_GAME %d fel" % bad)
    return 1 if bad else 0


def main():
    if sys.argv[1:] == ["--selftest"]:
        sys.exit(selftest())
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("text")
    ap.add_argument("--name", default="")
    ap.add_argument("--check", action="store_true",
                    help="pröva skjutbanans kamerakrav direkt (tools/range_report.py, färglager mild): slutkod 1 om en vy är för mörk")
    a = ap.parse_args()
    rel = generate(a)
    if a.check:
        import subprocess
        print("kollar kameran (tools/range_report.py) ...", flush=True)
        r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "range_report.py"), "res://%s/demo.json" % rel,
                            "--colorsafe", "mild"], capture_output=True, text=True)
        lines = [ln for ln in r.stdout.splitlines() if "%" in ln or ln.startswith(("RANGE_REPORT", "värld"))]
        print("\n".join(lines[-12:]))
        sys.exit(r.returncode)


def generate(a):
    """Meningen -> demot på disk; ger mappen (relativt repot)."""
    want, notes = understand(a.text)
    name = a.name or "spel_" + hashlib.sha1(a.text.strip().encode()).hexdigest()[:6]
    out = os.path.join(ROOT, "demos", "genererat", name)
    os.makedirs(os.path.join(out, "worlds"), exist_ok=True)
    rel = os.path.relpath(out, ROOT)
    if want["template"] == "ballonger":
        demo = build_balloons(a.text, want, name, out)
        with open(os.path.join(out, "demo.json"), "w") as f:
            json.dump(demo, f, ensure_ascii=False, indent=1)
            f.write("\n")
        print("förstod: spel game.ballonger (två spelare), %d ballonger var, %s mot %s, powerups %s, %d s, %d missar, "
              "%d nivåer, fart %.1f, radie %.0f, parken (%s)" % (want["balloons"], want["color_names"][0],
              want["color_names"][1], want["power"][0], want["shot_s"], want["misses"], want["levels"], want["speed"],
              want["radius"], want["season"]))
        for n in notes:
            print("  -", n)
        print("skrev %s/demo.json" % rel)
        print("kör:  godot4 --audio-driver Dummy --path . -- --demo res://%s/demo.json" % rel)
        return rel
    if want["template"] in ("skjutprylar", "pryljakt"):
        demo = build_cans(a.text, want, name, out)
        with open(os.path.join(out, "demo.json"), "w") as f:
            json.dump(demo, f, ensure_ascii=False, indent=1)
            f.write("\n")
        if want["template"] == "pryljakt":
            print("förstod: spel game.pryljakt (två spelare, mål dyker upp), %d prylar var, %s s för den första, bord %.0f m "
                  "bort, parken (%s)" % (want["calls"], ("%.1f" % want["time_s"]).replace(".", ","), want["dist"], want["season"]))
        else:
            print("förstod: spel game.skjutprylar (två spelare), %d skott var, sju prylar på bord %.0f m bort, parken (%s)" % (
                want["shots"], want["dist"], want["season"]))
        for n in notes:
            print("  -", n)
        print("skrev %s/demo.json" % rel)
        print("kör:  godot4 --audio-driver Dummy --path . -- --demo res://%s/demo.json" % rel)
        return rel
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
        return rel
    demo, world = build(a.text, want)
    with open(os.path.join(out, "demo.json"), "w") as f:
        json.dump(demo, f, ensure_ascii=False, indent=1)
        f.write("\n")
    with open(os.path.join(out, "worlds", demo["start_world"]), "w") as f:
        json.dump(world, f, ensure_ascii=False, indent=1)
        f.write("\n")
    env = "Säters paviljong" if want.get("env") == "sater" else "bakgatan (smuts %.2f)" % want["grime"]
    print("förstod: spel game.%s, %d fiender, %d våg(or), %d liv, tempo %s, miljö %s" % (
        want["template"], want["enemies"], want["waves"], want["lives"], want["tempo"], env))
    for n in notes:
        print("  -", n)
    print("skrev %s/demo.json" % rel)
    print("kör:  godot4 --audio-driver Dummy --path . -- --demo res://%s/demo.json" % rel)
    return rel


if __name__ == "__main__":
    main()
