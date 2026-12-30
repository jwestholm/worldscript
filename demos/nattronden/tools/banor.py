#!/usr/bin/env python3
"""NATTRONDENs tre banor som data och planritningar (DESIGN.md).

    python3 demos/nattronden/tools/banor.py <ut-mapp>     ritar bana1.png, bana2.png, bana3.png och oversikt.png

Rummen är rektanglar i meter [x0, z0, x1, z1]. Rutten är punkter i meter: "gemensam" före vägvalet, sedan väg "A" och
"B" som möts igen, sedan "slut". Zombier: (x, z, namn, väg) där väg är "" (båda), "A" eller "B". Samma data ska bli
WorldScript-världen (building_shell-rum, turens segment, spelets möten) när banan byggs.
"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFont

BANOR = [
    {
        "namn": "Bana 1: Norrbacka skola (lätt)",
        "rum": [
            ("Entré", [0, 14, 5, 20]), ("Kapprum", [5, 12, 13, 22]), ("Expedition", [13, 12, 19, 21]),
            ("Skåpkorridor", [19, 11, 35, 14]), ("Förråd", [19, 14, 29, 17]), ("Lärarrum", [19, 17, 29, 26]),
            ("Klassrum", [29, 14, 39, 24]), ("Förråd", [29, 24, 39, 26]), ("Korridor", [39, 14, 43, 34]),
            ("Aula", [24, 26, 39, 40]),
        ],
        "gemensam": [(0.8, 17), (8.6, 17), (12, 17)],
        "val": (15.4, 16.6),
        "A": [(15.4, 16.6), (19.8, 19), (24, 20.8), (29.4, 21), (31.6, 19.6)],
        "B": [(15.4, 16.6), (19.4, 13), (30.5, 12.5), (33, 12.8), (33, 16.4), (31.6, 19.6)],
        "slut": [(35.5, 19.3), (40.6, 19.05), (41, 23.6), (41, 31), (36.5, 31.8), (27.5, 33)],
        "zombier": [(33.6, 12.5, "Z1 vaktmästaren", "B"), (37.9, 21.6, "Z2 läraren bakom katedern", ""),
                    (41, 32.6, "Z3 krypare i korridoren", ""), (27.5, 30.8, "Z4 krypare under stolarna", ""),
                    (25.8, 38.2, "Z5 vaktmästaren, tung", "")],
        "skrams": [(8.6, 12.6, "skåp slås upp"), (26.8, 25.4, "porslinshyllan (falsk)"), (33.6, 17.6, "stol skrapar"),
                   (41, 27, "lysrören slocknar"), (36, 30, "uppropet i högtalarna"), (25.4, 33, "en gestalt vid scenen")],
        "bonus": [(25, 25), (24, 11.8), (36, 38)],
        "prylar": {"Kapprum": 13, "Expedition": 9, "Lärarrum": 14, "Skåpkorridor": 13, "Klassrum": 20, "Aula": 30,
                   "Korridor": 9},
        "mal": "luckan bakom ridån",
    },
    {
        "namn": "Bana 2: Gallerian (mellan)",
        "rum": [
            ("Lastkaj", [0, 0, 10, 10]), ("Varugång", [10, 2, 18, 8]), ("Rulltrappshall", [18, 0, 28, 14]),
            ("Torget", [28, 4, 42, 18]), ("Klädbutik", [42, 14, 54, 26]), ("Upplyst gång", [42, 0, 58, 6]),
            ("Food court", [54, 6, 68, 26]), ("Nödutgång", [54, 26, 62, 30]), ("Vaktrum", [62, 26, 68, 32]),
        ],
        "gemensam": [(5, 5), (14, 5), (23, 5), (23, 11), (32, 11)],
        "val": (39, 11),
        "A": [(39, 11), (45, 17), (50, 22), (57, 20)],
        "B": [(39, 11), (45, 3), (55, 3), (60, 9)],
        "slut": [(61, 16), (65, 28), (57, 28)],
        "zombier": [(25, 13, "Z1 åker ned i rulltrappan", ""), (51, 24, "Z2 bland mannekängerna", "A"),
                    (52, 4.5, "Z2 krypare under bänken", "B"), (58, 12, "Z3 vid disken", ""),
                    (66, 22, "Z4 ur köket", ""), (64, 30.5, "Z5 vakten", "")],
        "skrams": [(35, 6, "stängningsjingeln"), (46, 15, "mannekäng faller"), (56, 14, "kundvagn rullar"),
                   (67, 27, "radion svarar"), (23, 1, "rulltrappan startar")],
        "bonus": [(30, 16), (53, 15), (48, 1), (66, 8)],
        "prylar": {"Varugång": 6, "Torget": 10, "Klädbutik": 14, "Upplyst gång": 6, "Food court": 16, "Vaktrum": 6},
        "mal": "nödutgången mot kulverten",
    },
    {
        "namn": "Bana 3: Kulverten och sjukhuset (svår)",
        "rum": [
            ("Lucka", [0, 10, 4, 14]), ("Kulvert", [4, 11, 40, 13]), ("Pannrum", [40, 6, 50, 18]),
            ("Arkivet", [50, 16, 60, 26]), ("Vinterträdgård", [50, 0, 64, 7]), ("Sjukhuskorridor", [60, 7, 64, 26]),
            ("Pumprummet", [64, 14, 78, 30]), ("Trappa upp", [74, 30, 78, 34]),
        ],
        "gemensam": [(2, 12), (10, 12), (38, 12), (45, 12)],
        "val": (48.5, 12),
        "A": [(48.5, 12), (53, 17), (55, 24), (60.5, 22)],
        "B": [(48.5, 12), (52, 5), (62, 4), (62, 8)],
        "slut": [(62, 18), (70, 22), (76, 32)],
        "zombier": [(25, 12, "Z1 längst in i kulverten", ""), (34, 12.6, "Z2 kryper ur ett rör", ""),
                    (47, 8, "Z3 vid pannan", ""), (56, 18, "Z4 bakom hyllan, nära", "A"),
                    (52, 25, "Z5 mellan hyllorna", "A"), (58, 2, "Z4 bakom glaset", "B"), (63, 5.5, "Z5 ur dörren", "B"),
                    (61, 12, "Z6 i korridoren", ""), (74, 18, "Z7 tung (3 kroppsträffar)", ""),
                    (68, 27, "Z8 krypare", ""), (76.5, 24, "Z9 vid ventilen, larmcentralens jacka", "")],
        "skrams": [(12, 11.4, "lampa slocknar"), (20, 11.4, "lampa slocknar"), (28, 11.4, "lampa slocknar"),
                   (43, 15, "ånga sprutar"), (62, 24, "hänger från taket"), (72, 28, "ventilen väser")],
        "bonus": [(16, 11.5), (41, 7), (58, 25), (56, 1), (66, 29)],
        "prylar": {"Pannrum": 8, "Arkivet": 14, "Vinterträdgård": 12, "Sjukhuskorridor": 6, "Pumprummet": 10},
        "mal": "trappan upp i gryningen",
    },
]

PX = 18          # bildpunkter per meter
M = 40           # marginal
LEGEND_H = 150
COL = {"bg": (18, 20, 24), "rum": (52, 56, 64), "kant": (120, 126, 138), "text": (225, 225, 225),
       "rutt": (240, 240, 240), "A": (90, 160, 255), "B": (255, 160, 60), "zombie": (220, 40, 40),
       "skrams": (255, 220, 60), "bonus": (255, 230, 80), "pryl": (150, 110, 70), "val": (80, 230, 230),
       "start": (90, 220, 110)}


def font(size):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "/usr/share/fonts/TTF/DejaVuSans.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def draw(bana):
    x_lo = min(r[0] for _, r in bana["rum"])
    z_lo = min(r[1] for _, r in bana["rum"])
    w_m = max(r[2] for _, r in bana["rum"]) - x_lo
    h_m = max(r[3] for _, r in bana["rum"]) - z_lo
    W, H = int(w_m * PX) + 2 * M, int(h_m * PX) + 2 * M + 40 + LEGEND_H
    im = Image.new("RGB", (W, H), COL["bg"])
    d = ImageDraw.Draw(im)
    f, fs, ft = font(13), font(11), font(20)
    P = lambda x, z: (M + (x - x_lo) * PX, M + 40 + (z - z_lo) * PX)
    d.text((M, 12), bana["namn"], fill=COL["text"], font=ft)
    rng = random.Random(bana["namn"])   # samma ritning varje gång
    for namn, (x0, z0, x1, z1) in bana["rum"]:
        d.rectangle([P(x0, z0), P(x1, z1)], fill=COL["rum"], outline=COL["kant"], width=2)
        for _ in range(bana["prylar"].get(namn, 0)):
            x, z = rng.uniform(x0 + 0.5, x1 - 0.5), rng.uniform(z0 + 0.5, z1 - 0.5)
            px, pz = P(x, z)
            d.rectangle([px - 3, pz - 3, px + 3, pz + 3], fill=COL["pryl"])
        d.text((P(x0, z0)[0] + 4, P(x0, z0)[1] + 3), namn, fill=COL["text"], font=f)

    def line(pts, col, w):
        d.line([P(*p) for p in pts], fill=col, width=w, joint="curve")
    line(bana["gemensam"] + [bana["val"]], COL["rutt"], 4)
    line(bana["A"], COL["A"], 4)
    line(bana["B"], COL["B"], 4)
    line([bana["A"][-1]] + bana["slut"], COL["rutt"], 4)
    line([bana["B"][-1]] + bana["slut"][:1], COL["rutt"], 4)
    sx, sz = P(*bana["gemensam"][0])
    d.polygon([(sx - 9, sz - 9), (sx + 11, sz), (sx - 9, sz + 9)], fill=COL["start"])
    ex, ez = P(*bana["slut"][-1])
    d.rectangle([ex - 8, ez - 8, ex + 8, ez + 8], fill=COL["start"])
    vx, vz = P(*bana["val"])
    d.polygon([(vx, vz - 11), (vx + 11, vz), (vx, vz + 11), (vx - 11, vz)], fill=COL["val"])
    for x, z in bana["bonus"]:
        bx, bz = P(x, z)
        d.regular_polygon((bx, bz, 8), 5, fill=COL["bonus"]) if hasattr(d, "regular_polygon") else d.ellipse([bx - 6, bz - 6, bx + 6, bz + 6], fill=COL["bonus"])
    for x, z, _txt in bana["skrams"]:
        kx, kz = P(x, z)
        d.text((kx - 4, kz - 9), "!", fill=COL["skrams"], font=ft)
    for x, z, txt, vag in bana["zombier"]:
        zx, zz = P(x, z)
        ring = COL[vag] if vag else COL["zombie"]
        d.ellipse([zx - 10, zz - 10, zx + 10, zz + 10], fill=COL["zombie"], outline=ring, width=3)
        d.text((zx - 7, zz - 7), txt.split()[0], fill=(255, 255, 255), font=fs)

    # teckenförklaring och listorna
    y = H - LEGEND_H + 6
    items = [("rutt", "rutt"), ("A", "väg A"), ("B", "väg B"), ("val", "vägval (Kinect/skylt)"),
             ("zombie", "zombie (ring = väg)"), ("skrams", "! skrämsel"), ("bonus", "bonus"), ("pryl", "förstörbart")]
    x = M
    for k, txt in items:
        d.rectangle([x, y + 3, x + 12, y + 15], fill=COL[k])
        d.text((x + 16, y + 1), txt, fill=COL["text"], font=fs)
        x += 16 + int(d.textlength(txt, font=fs)) + 18
    zt = " · ".join(f"{t} (väg {v})" if v else t for _x, _z, t, v in bana["zombier"])
    st = " · ".join(t for _x, _z, t in bana["skrams"])
    for i, txt in enumerate(_wrap(d, "Zombier: " + zt, fs, W - 2 * M) + _wrap(d, "Skrämslar: " + st, fs, W - 2 * M)
                            + [f"Mål: {bana['mal']}."]):
        d.text((M, y + 24 + i * 15), txt, fill=COL["text"], font=fs)
    return im


def _wrap(d, text, f, width):
    out, cur = [], ""
    for word in text.split(" "):
        trial = (cur + " " + word).strip()
        if cur and d.textlength(trial, font=f) > width:
            out.append(cur)
            cur = word
        else:
            cur = trial
    return out + ([cur] if cur else [])


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out, exist_ok=True)
    ims = []
    for i, b in enumerate(BANOR, 1):
        im = draw(b)
        im.save(os.path.join(out, f"bana{i}.png"))
        ims.append(im)
    W = max(im.width for im in ims)
    H = sum(im.height for im in ims)
    sheet = Image.new("RGB", (W, H), COL["bg"])
    y = 0
    for im in ims:
        sheet.paste(im, (0, y))
        y += im.height
    sheet.save(os.path.join(out, "oversikt.png"))
    print("ritade", ", ".join(f"bana{i}.png" for i in range(1, len(ims) + 1)), "och oversikt.png i", out)


if __name__ == "__main__":
    main()
