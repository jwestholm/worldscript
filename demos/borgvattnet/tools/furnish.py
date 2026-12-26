# Bygger interior.furnish-lagret för prästgården (rum för rum efter referenserna). Kinds som inte finns hoppas över.
import json, os, sys
import os
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
have = set(os.listdir(ROOT + '/content/kinds'))
if 'all' not in sys.argv:
    have -= {'old_bed', 'old_table', 'old_chair', 'old_sofa', 'old_cabinet', 'sewing_machine', 'mora_clock', 'hearth', 'wall_decor', 'old_lamp'}
def K(kind, at=None, rot=0, variant=None, place=None, data=None, count=None):
    r = {"kind": kind, "variants": 1}
    if at is not None: r["at"] = at
    if rot: r["rot_deg"] = rot
    if variant is not None: r["variant"] = variant
    if place: r["place"] = place
    if data: r["data"] = data
    if count: r["count"] = count
    return r
LACE_W = K("curtains", variant=2, place="each_window")
def curt(v, col=None): 
    r = K("curtains", variant=v, place="each_window")
    if col: r["data"] = {"color": col}
    return r
RAD = K("radiator", place="each_window")
def lamp(v): return K("old_lamp", at=[0.5, 0.5], variant=v, place="ceiling")
def deco(v, at, rot, text=None, hang=1.55):
    d = {"hang_y": hang}
    if text: d["text"] = text
    return K("wall_decor", at=at, rot=rot, variant=v, data=d)
def pic(subject, at, rot, hang=1.6): return K("picture", at=at, rot=rot, data={"subject": subject, "hang_y": hang, "tilt_deg": 0.01, "dust": 0.1})
rooms = {
 "n_hall": [K("rug", at=[0.5, 0.55], rot=90, variant=1, data={"w": 3.6, "d": 0.85}),
            K("mora_clock", at=[0.1, 0.3], rot=90, variant=0),
            K("old_chair", at=[0.88, 0.62], rot=-90, variant=0),
            deco(2, [0.97, 0.75], -90, "Herren välsigne detta hus"), lamp(2),
            pic(3, [0.04, 0.82], 90)],
 "n_trapphall": [lamp(2), pic(0, [0.04, 0.75], 90)],
 "n_exp": [K("rug", at=[0.55, 0.5], rot=0, variant=0, data={"w": 3.0, "d": 2.2}),
           K("old_table", at=[0.55, 0.5], rot=0, variant=2),
           K("old_chair", at=[[0.43, 0.38], [0.67, 0.38], [0.43, 0.63], [0.67, 0.63]], rot=[0, 0, 180, 180], variant=1, count=[4, 4]),
           K("old_bed", at=[[0.2, 0.16], [0.42, 0.16]], rot=[0, 0], variant=0, count=[2, 2]),
           K("old_bed", at=[0.1, 0.66], rot=90, variant=0),
           K("old_cabinet", at=[0.94, 0.3], rot=-90, variant=0),
           deco(4, [0.97, 0.3], -90, hang=1.75),
           deco(2, [0.7, 0.03], 0, "Jag är A och O, begynnelsen och änden"),
           deco(3, [0.97, 0.7], -90, hang=1.6), lamp(0), RAD, curt(2)],
 "n_rosa": [K("old_bed", at=[0.22, 0.55], rot=90, variant=0),
            K("old_table", at=[0.75, 0.72], variant=0),
            K("old_chair", at=[0.75, 0.3], rot=200, variant=2),
            K("mora_clock", at=[0.92, 0.25], rot=-90, variant=0),
            deco(0, [0.5, 0.04], 0, hang=1.6), K("rug", at=[0.55, 0.5], rot=90, variant=1, data={"w": 1.8, "d": 0.8}),
            RAD, curt(0)],
 "n_kok": [K("hearth", at=[0.15, 0.5], rot=90, variant=2),
           # (dörren till trapphallen sitter i köksväggens norra ände, z 0.9, framför trappans ingång)
           K("old_table", at=[0.55, 0.5], rot=90, variant=2),
           K("old_chair", at=[[0.35, 0.4], [0.75, 0.4], [0.35, 0.63], [0.75, 0.63]], rot=[90, -90, 90, -90], variant=0, count=[4, 4]),
           K("old_cabinet", at=[0.75, 0.07], rot=0, variant=1),
           K("rug", at=[0.55, 0.5], rot=90, variant=1, data={"w": 2.6, "d": 0.9}), lamp(1), RAD, curt(2)],
 "n_kammaren": [K("old_table", at=[0.5, 0.82], rot=180, variant=3),
                K("old_chair", at=[0.5, 0.66], rot=0, variant=0),
                K("mora_clock", at=[0.08, 0.3], rot=90, variant=1),
                K("old_cabinet", at=[0.82, 0.12], rot=0, variant=2),
                deco(5, [0.96, 0.5], -90, hang=1.6), deco(1, [0.5, 0.03], 0, hang=1.7), deco(0, [0.04, 0.65], 90),
                K("rug", at=[0.5, 0.45], variant=0, data={"w": 1.8, "d": 1.3}), lamp(1), RAD, curt(2)],
 "n_salen": [K("hearth", at=[0.5, 0.08], rot=0, variant=1),
             K("rocking_chair", at=[0.36, 0.34], rot=155, variant=0),
             K("old_sofa", at=[0.95, 0.5], rot=-90, variant=1),
             K("old_chair", at=[0.71, 0.3], rot=232, variant=3),
             K("old_table", at=[0.8, 0.5], rot=90, variant=1),
             K("rug", at=[0.55, 0.45], variant=0, data={"w": 3.4, "d": 2.4}),
             pic(0, [0.03, 0.15], 90), pic(1, [0.2, 0.03], 0), lamp(0), RAD, curt(2)],
 "n_matsal": [K("old_table", at=[0.5, 0.5], rot=90, variant=2),
              K("old_chair", at=[[0.3, 0.4], [0.3, 0.6], [0.7, 0.4], [0.7, 0.6]], rot=[90, 90, -90, -90], variant=1, count=[4, 4]),
              K("old_cabinet", at=[0.92, 0.5], rot=-90, variant=3),
              K("rug", at=[0.5, 0.5], rot=90, variant=0, data={"w": 3.0, "d": 2.0}),
              pic(3, [0.04, 0.5], 90), lamp(0), RAD, curt(2)],
 "n_wc": [K("toilet", at=[0.5, 0.15], rot=0), K("sink", at=[0.15, 0.6], rot=90)],
 "n_skafferi": [K("old_cabinet", at=[0.5, 0.15], variant=1)],
 "n_linne": [K("old_cabinet", at=[0.5, 0.2], variant=1)],
 "o_grat": [K("old_bed", at=[0.4, 0.2], rot=0, variant=1),
            K("old_sofa", at=[0.62, 0.86], rot=180, variant=0),
            K("old_table", at=[0.5, 0.55], variant=1),
            K("old_cabinet", at=[0.94, 0.3], rot=-90, variant=4),
            K("old_cabinet", at=[0.06, 0.55], rot=90, variant=0),
            K("rug", at=[0.5, 0.55], variant=1, data={"w": 2.2, "d": 0.9}), lamp(1), RAD, curt(2)],
 "o_bla": [K("old_bed", at=[0.3, 0.25], rot=0, variant=3),
           K("sewing_machine", at=[0.85, 0.8], rot=180),
           K("old_chair", at=[0.65, 0.55], rot=220, variant=3),
           pic(1, [0.6, 0.04], 0), K("rug", at=[0.45, 0.6], variant=2, data={"w": 1.4, "d": 1.4}), lamp(2), RAD, curt(1)],
 "o_gula": [K("old_bed", at=[[0.2, 0.3], [0.55, 0.3]], rot=[0, 0], variant=2, count=[2, 2]),
            K("old_chair", at=[0.85, 0.6], rot=-90, variant=0),
            deco(2, [0.97, 0.5], -90, "Små små ord af kärlek tala hvarje dag, hemmet gör till himmel, lifvet till behag"),
            deco(3, [0.03, 0.5], 90), lamp(3), RAD, curt(2)],
 "o_allrum": [K("rug", at=[0.5, 0.75], rot=90, variant=1, data={"w": 3.0, "d": 0.9}),
              K("old_chair", at=[[0.15, 0.6], [0.15, 0.85]], rot=[90, 90], variant=0, count=[2, 2]),
              K("old_cabinet", at=[0.85, 0.75], rot=-90, variant=1), lamp(2), RAD, curt(2)],
 "o_kammare": [K("old_bed", at=[0.3, 0.3], rot=0, variant=0), K("old_chair", at=[0.75, 0.6], rot=-90, variant=0), RAD, curt(2)],
 "o_forrad": [K("old_cabinet", at=[0.3, 0.2], variant=2), K("old_cabinet", at=[0.7, 0.15], variant=1)],
 "o_linne": [K("old_cabinet", at=[0.3, 0.15], variant=1), K("old_cabinet", at=[0.7, 0.2], variant=2)],
}

# ---- läsbara dokument (E i spelet) ----
SIGN_TEXT = ("1927  Tvätten som hängts på tork på vinden ligger nedriven på golvet, gång på gång.\n\n"
 "1930  Kyrkoherde Rudolf Tängdén ser en grå kvinna i matsalen. Hon går mot Expeditionen och försvinner över tröskeln.\n\n"
 "1930-talet  Kyrkoherde Otto Lindgren och hans hustru hör steg i tamburen om nätterna, och musik som tycks komma ur elementet.\n\n"
 "1941  Stiftssekreteraren Inga Flodin vaknar klockan fyra i rummet på vinden. Tre kvinnor i svart, lila och grått sitter i en soffa som inte fanns där när hon somnade. De stirrar på henne.\n\n"
 "1945–47  Kyrkoherde Erik Lindgren kastas ur gungstolen i Stora salen, tre gånger. Han hör hur möbler släpas på övervåningen och hundarna skäller på ingenting.\n\n"
 "1975  Besökare berättar om steg i trappan när ingen är där.")
NEWS_TEXT = ("Spökhistorierna från prästgården i Borgvattnet har nu nått domkapitlet. Kyrkoherde Erik Lindgren har för "
 "församlingsborna berättat att han vid flera tillfällen kastats ur gungstolen i salen, och att han om nätterna hör hur "
 "tunga möbler släpas fram och tillbaka på övervåningen, där ingen bor.\n\n"
 "Biskopen vill att saken undersöks på ett vetenskapligt sätt innan man drar några slutsatser.\n\n"
 "En slagruteman som besökt gården menar att stolens rörelser har en naturlig förklaring: under huset ska det gå "
 "starka vattenådror. Ortsborna är inte övertygade. Prästgården har haft rykte om sig sedan länge.")
CERT_TEXT = ("Härmed intygas att innehavaren har tillbringat en natt i Borgvattnets prästgård\n"
 "och med egna ögon och öron tagit del av husets märkligheter.\n\n"
 "Den som stannar till morgonen får sitt intyg, som det varit sed sedan prästgården blev pensionat år 1970.")
GUEST_TEXT = ("14 aug.  Vaknade 03.10 av att någon gick i trappan. Alla andra sov.  /M.\n\n"
 "3 sept.  Gungstolen gungade när vi kom ner på morgonen. Ingen hade suttit i den.  /K. och J.\n\n"
 "22 okt.  Hörde ett barn gråta någonstans i huset. Det finns inga barn här.  /A.\n\n"
 "2 nov.  Gardinerna i det här rummet rörde sig fast fönstret var stängt. Sov med lampan tänd.  /E.")
def doc(v, at, rot=0, **data): return K("document", at=at, rot=rot, variant=v, data=data)
DOCS = {
 "n_hall": [doc(0, [0.98, 0.4], -90, title="Några av de beskrivna spökerierna i Prästgården", text=SIGN_TEXT, hang_y=1.5,
                foot="Efter vittnesmål och tidningsreferat."),
            doc(2, [0.02, 0.12], 90, title="Spökcertifikat", sub="Borgvattnets prästgård", text=CERT_TEXT, hang_y=1.5,
                foot="Utfärdat i spelet, inte ett riktigt intyg.")],
 "n_matsal": [doc(1, [0.47, 0.42], 10, title="Vippande gungstolen ett slagrutefenomen!", kicker="Tidningsurklipp, sommaren 1947",
                  sub="Biskopen vill ha prästgården i Borgvattnet undersökt", text=NEWS_TEXT, table_h=0.758,
                  foot="Fri återgivning efter tidningsreferat från 1947.")],
 "o_grat": [doc(3, [0.52, 0.53], -15, title="Gästboken", text=GUEST_TEXT, table_h=0.76,
                foot="Påhittade inlägg i spelets gästbok.")],
}
for rid, lst in DOCS.items():
    rooms.setdefault(rid, []).extend(lst)
by_room = {}
missing = set()
for rid, rules in rooms.items():
    ok = [r for r in rules if r["kind"] in have]
    missing |= {r["kind"] for r in rules if r["kind"] not in have}
    by_room[rid] = ok
p = ROOT + '/demos/borgvattnet/worlds/dag.json'
d = json.load(open(p))
layer = {"use": "interior.furnish", "id": "inredning", "params": {"building": "huset", "by_type": {}, "everywhere": [], "keep_clear_m": 0.0, "min_passage_m": 0.0, "by_room": by_room}}
d['layers'] = [L for L in d['layers'] if L['id'] != 'inredning']
idx = [i for i, L in enumerate(d['layers']) if L['id'] == 'huset'][0]
d['layers'].insert(idx + 1, layer)
json.dump(d, open(p, 'w'), ensure_ascii=False, indent=1)
print("saknas:", sorted(missing))
