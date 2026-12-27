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
def plant(v, colors, offset=0.25):
    return dict(K("potted_plant", variant=v, place="window_sill", data={"flower_color": colors}),
                by_window=True, sill_offset_m=offset)
DARK_CHAIR = {"wood": [0.08, 0.055, 0.045], "seat": [0.3, 0.2, 0.19]}  # salens svartbetsade matstolar
def lamp(v, data=None): return K("old_lamp", at=[0.5, 0.5], variant=v, place="ceiling", data=data)
def deco(v, at, rot, text=None, hang=1.55, **data):
    d = {"hang_y": hang, **data}
    if text: d["text"] = text
    return K("wall_decor", at=at, rot=rot, variant=v, data=d)
PIC_FRAME = {0: 0, 1: 1, 2: 2, 3: 3, 4: 7, 5: 4, 6: 5, 7: 6}  # motiv -> ram (stående ram för porträtten)
def small_photo(at, rot, hang):  # litet gammalt porträttfoto i svart fotoram
    r = pic(4, at, rot, hang)
    r["data"] = dict(r["data"], width_m=0.09, height_m=0.13)
    return r
def sill_picture(subject, frame, offset):
    return dict(K("picture", variant=frame, place="window_sill",
                  data={"standing": True, "subject": subject, "width_m": 0.12, "height_m": 0.16, "dust": 0.18}),
                by_window=True, sill_offset_m=offset)
def pic(subject, at, rot, hang=1.6): return K("picture", at=at, rot=rot, variant=PIC_FRAME[subject], data={"subject": subject, "hang_y": hang, "tilt_deg": 0.01, "dust": 0.1})
rooms = {
 "n_hall": [K("rug", at=[0.66, 0.5], rot=90, variant=1, data={"w": 4.4, "d": 0.8}),
            K("rug", at=[0.76, 0.86], variant=0, data={"w": 1.4, "d": 0.9}),
            K("mora_clock", at=[0.93, 0.12], rot=-90, variant=0),
            K("old_chair", at=[0.9, 0.52], rot=-90, variant=0),
            deco(2, [0.97, 0.38], -90, "Herren välsigne detta hus"), lamp(2),
            pic(3, [0.97, 0.6], -90)],
 "n_exp": [  # Expeditionen: tre sängar med gröna överkast, påfågelsjalen, spegel över tvättkommoden, bord med fyra stolar (RUM.md)
           K("rug", at=[0.28, 0.64], variant=4, data={"w": 3.4, "d": 2.4, "color": [0.32, 0.075, 0.075]}),
           K("old_table", at=[0.216, 0.79], variant=2),
           dict(K("old_chair", at=[[0.139, 0.67], [0.293, 0.67], [0.139, 0.906], [0.293, 0.906]],
                  rot=[0, 0, 180, 180], variant=1, count=[4, 4]), by_window=True),
           K("old_bed", at=[[0.88, 0.3], [0.88, 0.62]], rot=[-90, -90], variant=4, count=[2, 2]),
           K("old_bed", at=[0.45, 0.13], rot=0, variant=4),
           K("old_cabinet", at=[0.04, 0.42], rot=90, variant=0), deco(4, [0.02, 0.42], 90, hang=1.75),
           deco(3, [0.97, 0.46], -90, hang=1.6, shawl_pattern="peacock"),
           deco(2, [0.45, 0.02], 0, "Jag är A och O, begynnelsen och änden", hang=1.6),
           pic(0, [0.2, 0.02], 0), lamp(0, {"arms": 4}), RAD, curt(2)],
 "n_rosa": [  # Rosa rummet: cerise spetsgardiner, vit moraklocka, Madonnan, runt bord med spetsduk, röd sammetsfåtölj (RUM.md)
            K("old_bed", at=[0.8, 0.64], rot=180, variant=0),  # gaveln mot innerväggen, inte mot fönstret
            K("old_table", at=[0.35, 0.2], variant=0),
            K("old_chair", at=[0.2, 0.3], rot=120, variant=1), K("old_chair", at=[0.45, 0.78], rot=200, variant=2),
            K("mora_clock", at=[0.07, 0.9], rot=90, variant=0),
            deco(0, [0.03, 0.18], 90, hang=1.6), pic(1, [0.3, 0.97], 180, 1.7), deco(1, [0.8, 0.97], 180, hang=1.75),
            K("rug", at=[0.5, 0.55], rot=90, variant=4, data={"w": 2.6, "d": 2.0, "color": [0.34, 0.12, 0.13]}),
            lamp(0), RAD, curt(0)],
 "n_kok": [K("hearth", at=[0.15, 0.5], rot=90, variant=2),
           K("old_table", at=[0.55, 0.5], rot=90, variant=2),
           K("old_chair", at=[[0.35, 0.4], [0.75, 0.4], [0.35, 0.63], [0.75, 0.63]], rot=[90, -90, 90, -90], variant=0, count=[4, 4]),
           K("kitchen_sink", at=[0.7, 0.9], rot=180),
           K("rug", at=[0.55, 0.5], rot=90, variant=1, data={"w": 2.6, "d": 0.9, "color": [0.53, 0.36, 0.26]}),
           lamp(1), RAD, curt(2),
           K("kitchen_shelf", at=[0.7, 0.96], rot=180),
           K("wood_bin", at=[0.108, 0.7475], variant=0, data={"fill": 9})],
 "n_kammaren": [  # prästens mottagningsrum: kors på alla väggar, golvur, rosa säng, kistan, bibeln på bordet (RUM.md)
                K("old_table", at=[0.3, 0.55], variant=1),
                K("old_table", at=[0.81, 0.665], rot=-90, variant=3, data={"desk_glass": "#c8bea2"}),
                K("old_chair", at=[0.64, 0.665], rot=90, variant=0),
                K("old_bed", at=[0.82, 0.22], rot=-90, variant=0, data={"cover": [0.78, 0.32, 0.42]}),
                K("mora_clock", at=[0.07, 0.1], rot=45, variant=1),
                K("old_cabinet", at=[0.45, 0.08], rot=0, variant=2, data={"paint": [0.2, 0.13, 0.08], "initials": "A. L."}),  # illustrativa initialer
                K("picture", at=[0.03, 0.55], rot=90, variant=6, data={"hang_y": 1.65, "tilt_deg": 0.01, "dust": 0.1, "backboard_color": "#24372c"}),
                deco(1, [0.25, 0.03], 0, hang=1.8), deco(1, [0.7, 0.97], 180, hang=1.75),
                deco(0, [0.62, 0.03], 0), deco(1, [0.03, 0.85], 90, hang=1.8),
                pic(4, [0.5, 0.97], 180, 1.65), pic(4, [0.44, 0.03], 0, 1.6),
                K("rug", at=[0.35, 0.55], variant=4, data={"w": 2.0, "d": 1.4, "color": [0.6, 0.5, 0.36]}), lamp(2), RAD, curt(2, [0.62, 0.64, 0.7])],
 "n_salen": [  # Stora salen: långbord med rödviolett duk, gungstolen i hörnet vid kakelugnen, blåvita tallrikar (RUM.md)
             K("old_table", at=[0.45, 0.45], rot=0, variant=2, data={"cloth": [0.5, 0.2, 0.34]}),
             K("old_table", at=[0.76, 0.3], rot=90, variant=2, data={"cloth": [0.9, 0.88, 0.82]}),
             K("old_chair", at=[[0.4, 0.33], [0.5, 0.33], [0.4, 0.57], [0.5, 0.57]], rot=[0, 0, 180, 180], variant=1, count=[4, 4], data=DARK_CHAIR),
             K("old_chair", at=[[0.33, 0.45], [0.57, 0.45]], rot=[90, -90], variant=1, count=[2, 2], data=DARK_CHAIR),
             K("old_chair", at=[[0.69, 0.22], [0.69, 0.38], [0.83, 0.22]], rot=[90, 90, -90], variant=1, count=[3, 3], data=DARK_CHAIR),
             K("rug", at=[0.45, 0.45], variant=3, data={"w": 3.6, "d": 2.6, "color": [0.3, 0.34, 0.3]}),
             # gungstolen: svartmålad, löpare med rosor, vid den grå kakelugnen; porträttfoto ovanför
             K("hearth", at=[0.955, 0.8], rot=-90, variant=0, data={"glaze": [0.4, 0.41, 0.41]}),
             K("rocking_chair", at=[0.9, 0.64], rot=-120, variant=0, data={"wood": [0.04, 0.035, 0.03], "cushion": [0.55, 0.12, 0.12]}),
             K("rug", at=[0.89, 0.64], rot=90, variant=3, data={"w": 1.2, "d": 0.8, "color": [0.42, 0.5, 0.44]}),
             pic(2, [0.97, 0.7], -90, 1.75),
             # öppna spisen med spegeln och målningen (kvinna i blått) på östra väggen
             K("hearth", at=[0.04, 0.6], rot=90, variant=1), deco(4, [0.03, 0.6], 90, hang=1.85),
             K("old_cabinet", at=[0.05, 0.22], rot=90, variant=1),
             K("old_cabinet", at=[0.955, 0.2], rot=-90, variant=3),
             # porträttet mellan fönstren
             pic(1, [0.5, 0.02], 0, 1.7),
             K("old_lamp", at=[0.43, 0.02], rot=0, variant=4, data={"hang_y": 1.62}), K("old_lamp", at=[0.57, 0.02], rot=0, variant=4, data={"hang_y": 1.62}),
             lamp(0), RAD, curt(2, [0.62, 0.72, 0.85])]
 + [deco(6, [0.975, v], -90, hang=h) for v, h in  # tallrikarna oregelbundet runt en liten tavla, som på fotot
    [(0.39, 1.97), (0.45, 2.04), (0.52, 2.02), (0.575, 1.93), (0.37, 1.62), (0.595, 1.6), (0.385, 1.27), (0.45, 1.2), (0.515, 1.22), (0.575, 1.3)]]
 + [pic(2, [0.975, 0.48], -90, 1.6)],
 "n_matsal": [  # Arbetsrummet: skrivbord vid fönstret (Lindgren lyftes ur skrivbordsstolen), bokskåp, soffa
              K("old_table", at=[0.5, 0.9], rot=180, variant=3),
              K("old_chair", at=[0.5, 0.78], rot=0, variant=0),
              K("old_cabinet", at=[0.95, 0.25], rot=-90, variant=1),
              K("old_sofa", at=[0.5, 0.06], rot=0, variant=1), K("old_table", at=[0.5, 0.22], variant=1),
              K("old_chair", at=[0.85, 0.3], rot=-110, variant=2),
              K("rug", at=[0.5, 0.45], variant=0, data={"w": 3.0, "d": 2.0}),
              pic(3, [0.97, 0.75], -90), deco(2, [0.2, 0.02], 0, "Vaken och bed"), lamp(1), RAD, curt(2),
              K("bookshelf", at=[0.955, 0.5], rot=-90, variant=0),  # prästens böcker
              K("mora_clock", at=[0.04, 0.5], rot=90, variant=1)],
 "n_wc": [K("toilet", at=[0.5, 0.15], rot=0), K("sink", at=[0.1, 0.55], rot=90), lamp(2)],
 "n_skafferi": [K("old_cabinet", at=[0.5, 0.15], variant=1)],
 "o_grat": [K("old_bed", at=[0.4, 0.2], rot=0, variant=1),
            dict(K("old_sofa", at=[0.06, 0.72], rot=90, variant=0), by_window=True),  # under gavelfönstret, ryggen lägre än bänken
            K("old_table", at=[0.5, 0.7], variant=1),  # fritt från sängens fotgavel
            K("old_cabinet", at=[0.94, 0.3], rot=-90, variant=4),
            K("old_cabinet", at=[0.72, 0.05], rot=0, variant=0),
            K("rug", at=[0.5, 0.66], variant=0, data={"w": 2.4, "d": 1.6}), pic(6, [0.4, 0.02], 0, 1.72), pic(4, [0.25, 0.02], 0, 1.58), lamp(1), RAD, curt(2)],
 "o_bla": [  # Blå rummet: två sängar med blå överkast, porträttet av pojken, symaskinen under fönstret, blå fåtölj (RUM.md)
           K("old_bed", at=[[0.25, 0.2], [0.5, 0.2]], rot=[0, 0], variant=3, count=[2, 2], data={"cover": [0.1, 0.22, 0.58]}),
           dict(K("sewing_machine", at=[0.85, 0.85], rot=180), by_window=True),  # under fönstret som på fotot
           K("old_chair", at=[0.75, 0.5], rot=220, variant=3),
           K("old_chair", at=[0.15, 0.6], rot=90, variant=0, data={"seat_fabric": "woven"}),
           deco(8, [0.25, 0.02], 0, hang=1.36), pic(5, [0.25, 0.02], 0, 2.08),  # svartvit blomsterbonad bakom sängen, pojken ovanför (fotot)
           deco(2, [0.075, 0.02], 0, "Låt barnen komma till mig", hang=1.5),
           K("rug", at=[0.5, 0.6], variant=4, data={"w": 3.4, "d": 2.2, "color": [0.47, 0.105, 0.1]}),
           lamp(2, {"glass_color": "#5c8b69"}), RAD, curt(1, [0.07, 0.11, 0.38]),
           K("wall_crack", at=[0.64, 0.0], rot=0, data={"hang_y": 1.64, "length_m": 0.82, "angle_deg": -23, "setback_m": 0.074})],
 "o_gula": [  # Gula rummet (speglas): två sängar med huvudändan mot gavelfönstret, bonaden "Små små ord", sjalen (RUM.md)
            K("old_bed", at=[[0.82, 0.2], [0.82, 0.8]], rot=[-90, -90], variant=2, count=[2, 2], data={"cover": [0.56, 0.44, 0.3]}),  # rutiga brunbeige överkast (foto)
            K("old_table", at=[0.95, 0.5], rot=-90, variant=4),
            K("old_chair", at=[0.45, 0.8], rot=200, variant=6),
            K("rug", at=[0.55, 0.5], rot=90, variant=4, data={"w": 2.4, "d": 1.4, "color": [0.5, 0.36, 0.26]}),
            deco(2, [0.45, 0.97], 180, "Små små ord af kärlek tala hvarje dag, hemmet gör till himmel, lifvet till behag"),
            deco(3, [0.15, 0.97], 180, hang=1.6), pic(2, [0.75, 0.97], 180, 1.6),
            dict(deco(8, [0.6, 0.975], 180, hang=1.5), data={"hang_y": 1.5, "thread": [0.55, 0.26, 0.08], "ground": [0.86, 0.8, 0.66]}),  # bonad med bruna/orange rosetter (foto)
            *[small_photo([u, 0.97], 180, h) for u, h in ((0.885, 1.62), (0.91, 1.42), (0.935, 1.6))],  # tre små gamla foton i grupp vid sängarna (foto)
            lamp(1), RAD, curt(2, [0.9, 0.75, 0.4])],
 "o_allrum": [  # Salongen uppe: soffa och fåtöljer, vitrinskåp, gästböcker, kristallkrona (RUM.md)
              K("old_sofa", at=[0.06, 0.22], rot=90, variant=2),
              K("old_table", at=[0.25, 0.22], variant=1),
              K("old_chair", at=[[0.42, 0.15], [0.42, 0.3]], rot=[-90, -90], variant=4, count=[2, 2]),
              K("old_cabinet", at=[0.94, 0.22], rot=-90, variant=1),
              deco(7, [0.975, 0.22], -90, hang=2.28),  # väggur ovanför vitrinskåpet (foto)
              K("bookshelf", at=[0.94, 0.62], rot=-90, variant=1),  # gästböckerna
              K("rug", at=[0.3, 0.22], rot=90, variant=0, data={"w": 2.2, "d": 1.6, "color": [0.45, 0.5, 0.4]}),
              K("old_chair", at=[0.15, 0.6], rot=90, variant=0),
              K("abacus", at=[0.76, 0.06], rot=0), K("old_lamp", at=[0.28, 0.22], variant=5, place="ceiling"), RAD, curt(2),  # kristallkronan över soffgruppen (foto)
              dict(K("old_chair", at=[0.32, 0.92], rot=175, variant=5), by_window=True)],
 "o_kammare": [  # påhittat gästrum, med fritt stråk från dörren till sängen och fönstret
               K("old_bed", at=[0.28, 0.31], variant=0, data={"cover": [0.74, 0.73, 0.62]}),
               K("old_chair", at=[0.72, 0.75], rot=-140, variant=0), RAD, curt(2),
               K("old_table", at=[0.40, 0.13], variant=4),
               K("old_cabinet", at=[0.25, 0.88], rot=180, variant=2, data={"paint": [0.29, 0.27, 0.22]}),
               K("rug", at=[0.49, 0.53], rot=90, variant=1, data={"w": 1.75, "d": 0.70, "color": [0.39, 0.32, 0.28]}),
               pic(4, [0.42, 0.02], 0, 1.53), lamp(1)],
 "o_forrad": [K("old_cabinet", at=[0.3, 0.9], rot=180, variant=2), K("old_cabinet", at=[0.7, 0.92], rot=180, variant=1)],
 "o_linne": [K("toilet", at=[0.1, 0.5], rot=90), K("sink", at=[0.4, 0.06], rot=0), RAD, curt(2)],
 "o_vind": [K("attic_stair", at=[0.075, 0.5], rot=90, variant=0, data={"h": 2.55, "run": 1.6}), K("attic_stair", at=[0.93, 0.5], rot=-90, variant=1), K("old_cabinet", at=[0.5, 0.15], rot=0, variant=2),
            K("clothesline", at=[0.52, 0.37], data={"length_m": 2.4, "height_m": 2.193, "count": 5})],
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
BIBLE_TEXT = ("Den som sitter under den Högstes beskärm och vilar under den Allsmäktiges skugga,\n"
 "han säger till HERREN: »Min tillflykt och min borg, min Gud, på vilken jag förtröstar.»\n\n"
 "Ty han räddar dig från fågelfängarens snara, från fördärvets pest.\n\n"
 "Du behöver icke frukta för nattens fasor, ej för pilen som flyger om dagen,\n"
 "ej för pesten som går fram i mörkret, ej för sjukdomen som ödelägger vid middagstiden.\n\n"
 "(I marginalen, med blyerts, en darrig hand: »Lördag natten. Steg i salen igen. Läste högt tills det tystnade.»)")
def doc(v, at, rot=0, **data): return K("document", at=at, rot=rot, variant=v, data=data)
DOCS = {
 "n_hall": [doc(2, [0.98, 0.25], -90, title="Spökcertifikat", sub="Borgvattnets prästgård", text=CERT_TEXT, hang_y=1.5,
                foot="Utfärdat i spelet, inte ett riktigt intyg.")],
 "n_kammaren": [doc(4, [0.3, 0.55], 8, title="Psaltaren 91", text=BIBLE_TEXT, table_h=0.758,
                    foot="Fritt efter 1917 års kyrkobibel. Anteckningen i marginalen är påhittad i spelet.")],
 "n_salen": [doc(1, [0.47, 0.42], 10, title="Vippande gungstolen ett slagrutefenomen!", kicker="Tidningsurklipp, sommaren 1947",
                  sub="Biskopen vill ha prästgården i Borgvattnet undersökt", text=NEWS_TEXT, table_h=0.762,
                  foot="Fri återgivning efter tidningsreferat från 1947.")],
 "o_grat": [doc(3, [0.52, 0.68], -15, title="Gästboken", text=GUEST_TEXT, table_h=0.76,
                foot="Påhittade inlägg i spelets gästbok.")],
}
for rid, lst in DOCS.items():
    rooms.setdefault(rid, []).extend(lst)
# rummen på övervåningen bytte sida när planen rättades (höger om entrén är väster): spegla i x
rooms["n_salen"].append(plant(0, [0.83, 0.15, 0.19]))
rooms["n_exp"].append(plant(0, [0.91, 0.48, 0.57], -0.27))
rooms["n_rosa"].append(plant(0, [0.97, 0.71, 0.78]))
rooms["o_bla"].append(plant(2, [0.91, 0.55, 0.16], -0.23))
rooms["o_gula"].append(plant(0, [0.81, 0.20, 0.13]))

rooms["n_exp"].extend([
    K("table_ornament", at=[0.216, 0.79], variant=0, data={"y_off": 0.755, "flower_color": "#d881a1"}),
    deco(9, [0.65, 0.03], 0, hang=1.56, thread="#274879", ground="#eee8d8"),
])
rooms["n_kammaren"].extend([
    K("old_cabinet", at=[0.11, 0.32], rot=90, variant=5),
    K("table_ornament", at=[0.11, 0.32], rot=90, variant=1, data={"y_off": 0.69}),
    K("table_ornament", at=[0.45, 0.08], variant=2, data={"y_off": 0.568}),
    sill_picture(8, 4, 0.31), sill_picture(9, 7, -0.31),
    deco(10, [0.98, 0.34], -90, hang=1.64), deco(11, [0.83, 0.97], 180, hang=1.7),
    deco(9, [0.25, 0.97], 180, hang=1.59, striped=True, thread="#774c36", ground="#c3a484"),
    deco(9, [0.8, 0.03], 0, hang=1.80, thread="#292626", ground="#ece4d7"),
])

MIRROR_X = {"o_bla", "o_gula", "o_grat", "o_kammare", "o_forrad"}
def _mx(r):
    r = dict(r)
    if "at" in r:
        a = r["at"]
        r["at"] = [[1.0 - q[0], q[1]] for q in a] if isinstance(a[0], list) else [1.0 - a[0], a[1]]
    if "rot_deg" in r:
        rd = r["rot_deg"]
        r["rot_deg"] = [(-x) % 360 if x % 180 else x for x in rd] if isinstance(rd, list) else ((-rd) % 360 if rd % 180 else rd)
    return r
for rid in MIRROR_X:
    rooms[rid] = [_mx(r) for r in rooms[rid]]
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
# Blomstertapeten i Expeditionen är blek och något sliten.
expedition = next(room for room in d['layers'][idx]['params']['rooms'] if room['id'] == 'n_exp')
expedition['decay'] = 0.16
json.dump(d, open(p, 'w'), ensure_ascii=False, indent=1)
print("saknas:", sorted(missing))
