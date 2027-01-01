#!/usr/bin/env python3
"""NATTRONDEN bana 6: parkeringshusets dekor (importeras av mk_phuset.py: decor(rel) och layers()).

Plan 3: pelare, målade parkeringsrutor (osm_areas "parking"), planets nummer på väggarna, nödutgångar, rör och
elrör i taket, skräp, de överlevandes läger bakom bilen där mamman gömde sig, klotter. Takdäcket: rutor,
helikopterplattan (H och ring av vita ränder, street_furniture "crossing"), lyktstolpar. Runt huset: gatorna,
Gallerian i söder (med bron), hus åt alla håll och gatlyktor, så att staden syns från taket.

    python3 demos/nattronden/tools/mk_phuset_decor.py     kontrollerar avstånden till rutterna och mötena

Koordinater i planen (som mk_phuset.py); världen = planen + ORIGIN.
"""
import math

ORIGIN = (30, 30)
TAK_Y = 3.2
PAD = (20.0, 6.5)


def _W(x, z):
    return [round(x + ORIGIN[0], 2), round(z + ORIGIN[1], 2)]


# ------------------------------------------------------------------ hjälpare (rum väljs efter x/z och våning)

def _room(x, z, fl):
    if fl == "g":
        if x < 7:
            return "trh" if z < 8 else "p3_v"
        return "p3"
    if x < 7:
        return "trh_t" if z < 8 else "tak_v"
    return "tak"


class _Out:
    def __init__(self, rel):
        self.rel = rel
        self.by = {}
        self.log = []   # (kind, x, z, fl, höjd) för kontrollen

    def add(self, kind, x, z, fl="g", rot=0, variant=None, data=None, place=None, h=None, room=None, **kw):
        rid = room or _room(x, z, fl)
        it = {"kind": kind, "at": self.rel(rid, x, z), "rot_deg": rot}
        if variant is not None:
            it["variant"] = variant
        if data:
            it["data"] = data
        if place:
            it["place"] = place
        it.update(kw)
        self.by.setdefault(rid, []).append(it)
        self.log.append((kind, x, z, fl, h))
        return it


def _spike_poly(x0, z0, x1, z1, cx=None, cz=None):
    """Rektangel för osm_areas, med en hårfin spets som flyttar mittpunkten (rutornas mönster räknas från
    den omslutande rektangelns mitt) så att rutorna hamnar där bilarna står."""
    pts = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    if cz is not None:
        # förläng i z åt ena hållet: spets ut från kanten närmast
        mx = (x0 + x1) * 0.5
        if cz < (z0 + z1) * 0.5:
            tip = 2 * cz - z1
            pts = [(x0, z0), (mx - 0.01, z0), (mx, tip), (mx + 0.01, z0), (x1, z0), (x1, z1), (x0, z1)]
        else:
            tip = 2 * cz - z0
            pts = [(x0, z0), (x1, z0), (x1, z1), (mx + 0.01, z1), (mx, tip), (mx - 0.01, z1), (x0, z1)]
    if cx is not None:
        mz = (z0 + z1) * 0.5
        if cx < (x0 + x1) * 0.5:
            tip = 2 * cx - x1
            i = pts.index((x0, z1))
            pts[i + 1:i + 1] = [(x0, mz + 0.01), (tip, mz), (x0, mz - 0.01)]
        else:
            tip = 2 * cx - x0
            i = pts.index((x1, z0))
            pts[i + 1:i + 1] = [(x1, mz - 0.01), (tip, mz), (x1, mz + 0.01)]
    return pts


def _areas(o, fl, ex, ez, polys):
    """osm_areas-entitet i (ex, ez); polys = [(punkter, klass)] i planens koordinater."""
    a = []
    for i, (pts, cls) in enumerate(polys):
        flat = []
        for x, z in pts:
            flat += [round(x - ex, 3), round(z - ez, 3)]
        a.append([flat, cls, 11 + i])
    o.add("osm_areas", ex, ez, fl, data={"a": a}, h=0.05)


# ------------------------------------------------------------------ plan 3

PILLARS = [(7.0, 15.5), (7.0, 20.0), (7.0, 24.6), (15.3, 8.0), (15.3, 13.0), (15.3, 17.5),
           (27.5, 8.0), (27.5, 13.0), (27.5, 18.0)]


def _plan3(o):
    g = "g"
    # pelarna (en kort, kvadratisk perimeter_wall från marken upp till takdäcket), i världskoordinater
    for i, (x, z) in enumerate(PILLARS):
        a, b = _W(x, z - 0.25), _W(x, z + 0.25)
        o.add("perimeter_wall", x + (0.6 if x <= 7.0 else 0.0), z, g, h=3.2,
              data={"segments": [[a[0], a[1], b[0], b[1]]], "height_m": TAK_Y + 0.3, "thickness_m": 0.5,
                    "decay": 0.08, "plaster": [0.6, 0.6, 0.58]})
        # gul-svart påkörningsskydd saknas; planets nummer målat på pelarens sidor
        if i % 2 == 0:
            o.add("graffiti", x, z + 0.27, g, rot=0, place="ceiling",
                  data={"text": "3", "style_id": "graffiti_style.stencil", "palette": 1, "size": 0.32,
                        "seed": 30 + i, "opacity": 0.8, "y_off": 1.75})
        else:
            o.add("graffiti", x, z - 0.27, g, rot=180, place="ceiling",
                  data={"text": "3", "style_id": "graffiti_style.stencil", "palette": 1, "size": 0.32,
                        "seed": 40 + i, "opacity": 0.8, "y_off": 1.75})
    # parkeringsrutorna: tre fält (väster, öster, norra raden); takdäckets rutor i _roof
    _areas(o, g, 18.0, 16.0, [
        (_spike_poly(2.2, 9.4, 12.0, 24.5, cx=7.0), "parking"),        # västra raden, bilarna längs x vid x 9,5
        (_spike_poly(18.6, 9.0, 28.0, 22.0, cx=23.6), "parking"),      # östra raden, bilarna vid x 21
        (_spike_poly(8.6, 0.4, 27.6, 6.9, cz=1.7), "parking"),         # norra raden, bilarna längs z vid z 4
    ])
    # planets nummer stort på väggarna (stencil), P och pilar
    o.add("graffiti", 17.5, 0.25, g, rot=0, place="ceiling",
          data={"text": "PLAN 3", "style_id": "graffiti_style.stencil", "palette": 1, "size": 0.55, "seed": 3,
                "opacity": 0.85, "y_off": 2.2})
    o.add("graffiti", 0.25, 17.0, g, rot=90, place="ceiling",
          data={"text": "3", "style_id": "graffiti_style.stencil", "palette": 1, "size": 1.1, "seed": 5,
                "opacity": 0.8, "y_off": 1.7})
    o.add("graffiti", 9.5, 25.75, g, rot=180, place="ceiling",
          data={"text": "P3", "style_id": "graffiti_style.stencil", "palette": 1, "size": 0.7, "seed": 7,
                "opacity": 0.8, "y_off": 1.9})
    o.add("graffiti", 22.5, 25.75, g, rot=180, place="ceiling",
          data={"text": "GALLERIAN >", "style_id": "graffiti_style.stencil", "palette": 0, "size": 0.3, "seed": 8,
                "opacity": 0.75, "y_off": 2.2})
    o.add("graffiti", 33.75, 24.8, g, rot=-90, place="ceiling",
          data={"text": "UPPFART TAK", "style_id": "graffiti_style.stencil", "palette": 1, "size": 0.28, "seed": 9,
                "opacity": 0.75, "y_off": 2.3})
    o.add("graffiti", 6.75, 4.0, g, rot=90, place="ceiling", room="p3",
          data={"text": "TRAPPA", "style_id": "graffiti_style.stencil", "palette": 1, "size": 0.28, "seed": 10,
                "opacity": 0.75, "y_off": 2.2})
    # nödutgångarna: över trapphusets dörr och bron
    o.add("exit_sign", 4.5, 8.2, g, rot=0, variant=2, place="wall", over_door=True, h=2.45)
    o.add("exit_sign", 16.0, 25.8, g, rot=180, variant=2, place="wall", over_door=True, h=2.45)
    o.add("exit_sign", 7.3, 2.5, g, rot=90, variant=1, place="wall", h=2.45)
    o.add("exit_sign", 0.2, 12.0, g, rot=90, variant=1, place="wall", h=2.45)
    # elcentral och elrör på väggarna, kamera i hörnen
    o.add("fuse_box", 0.15, 22.5, g, rot=90, h=1.8)
    o.add("wall_conduit", 12.0, 0.2, g, rot=0, variant=0, place="wall", h=3.2)
    o.add("wall_conduit", 24.0, 0.2, g, rot=0, variant=2, place="wall", h=3.2)
    o.add("wall_conduit", 0.2, 19.0, g, rot=90, variant=1, place="wall", h=3.2)
    o.add("wall_conduit", 5.0, 25.8, g, rot=180, variant=3, place="wall", h=3.2)
    o.add("security_camera", 33.8, 25.8, g, rot=180, place="ceiling", variant=0, h=3.2)
    o.add("security_camera", 0.2, 25.8, g, rot=90, place="ceiling", variant=1, h=3.2, room="p3_v")
    o.add("wall_crack", 19.0, 0.2, g, rot=0, data={"length_m": 1.4, "angle_deg": 30, "hang_y": 1.2}, h=2)
    o.add("wall_crack", 0.2, 14.0, g, rot=90, data={"length_m": 1.0, "angle_deg": -50, "hang_y": 2.2}, h=2)
    # rörgator i taket: längs norra väggen och längs södra, och en över västra delen
    pipes = [[0.0, -0.22, 0.11, True], [0.3, -0.2, 0.07, True], [0.55, -0.16, 0.04, False]]
    o.add("pipe_run", 8.0, 1.0, g, rot=0, place="ceiling", h=3.2, room="p3",
          data={"length_m": 19.0, "pipes": pipes, "hanger_m": 1.8, "condition": 0.7, "y_off": TAK_Y - 0.02})
    o.add("pipe_run", 1.0, 25.0, g, rot=0, place="ceiling", h=3.2, room="p3_v",
          data={"length_m": 13.5, "pipes": pipes[:2], "hanger_m": 1.8, "condition": 0.6, "y_off": TAK_Y - 0.02})
    o.add("pipe_run", 18.0, 25.2, g, rot=0, place="ceiling", h=3.2, room="p3",
          data={"length_m": 9.0, "pipes": [[0.0, -0.18, 0.05, False], [0.2, -0.18, 0.05, False]], "hanger_m": 1.5,
                "condition": 0.5, "y_off": TAK_Y - 0.02})
    o.add("ceiling_wires", 13.0, 10.5, g, place="ceiling", h=3.2)
    o.add("ceiling_wires", 25.0, 21.5, g, place="ceiling", h=3.2)
    # fler lampor: mest döda (nedfallen = variant 3), en naken glödlampa
    o.add("ceiling_lamp", 16.0, 3.5, g, place="ceiling", variant=3, h=3.2)
    o.add("ceiling_lamp", 3.5, 17.0, g, place="ceiling", variant=2, h=3.2)
    o.add("ceiling_lamp", 26.0, 11.0, g, place="ceiling", variant=0, h=3.2)
    o.add("cobweb", 33.7, 0.3, g, place="ceiling", h=3.2)
    # skräp på golvet
    for x, z, v in [(12.5, 7.5, 0), (19.0, 10.0, 1), (25.0, 8.0, 2), (4.0, 20.5, 1), (11.5, 22.5, 0), (23.5, 20.8, 2),
                    (30.0, 2.0, 1), (2.0, 24.5, 0), (17.5, 15.0, 2)]:
        o.add("litter", x, z, g, variant=v, h=0.25)
    for x, z, v in [(13.0, 16.0, 0), (22.0, 10.5, 1), (3.0, 12.5, 2), (26.5, 24.6, 3), (18.5, 1.2, 1)]:
        o.add("papers", x, z, g, variant=v, rot=x * 37 % 360, h=0.05)
    o.add("debris", 33.0, 1.2, g, variant=1, h=0.4)
    o.add("debris", 1.2, 10.0, g, variant=2, h=0.4)
    # fler övergivna bilar (car_estate; färgerna som finns)
    o.add("car", 9.5, 22.6, g, rot=92, data={"color": "green", "model": "van"}, h=1.5)
    o.add("car", 16.8, 4.3, g, rot=174, data={"color": "beige", "model": "city", "broken_windows": ["fl"]}, h=1.5)
    o.add("cardboard_box", 11.8, 24.9, g, variant=0, rot=12, h=0.42)
    o.add("cardboard_box", 12.6, 25.2, g, variant=3, rot=-20, h=0.42)
    o.add("tin_can", 18.6, 19.8, g, variant=1, rot=40, h=0.15)
    o.add("chair", 8.5, 24.5, g, variant=1, rot=130, h=0.9)
    # de överlevandes läger bakom bilarna (mamman satt bakom bilen vid (24,6, 16,2)): madrasser, kartonger,
    # en barrikad av pallar och en vält bord mot uppfarten, burkar, och en lapp på pelaren
    o.add("mattress", 26.0, 14.0, g, variant=0, rot=80, h=0.15)
    o.add("mattress", 25.6, 11.8, g, variant=1, rot=95, h=0.15)
    o.add("pallet", 26.6, 17.6, g, variant=1, rot=90, h=0.45)
    o.add("pallet", 26.9, 15.6, g, variant=3, rot=84, h=0.5)
    o.add("cardboard_box", 26.1, 19.9, g, variant=2, rot=20, h=0.42)
    o.add("cardboard_box", 26.6, 20.4, g, variant=0, rot=-15, h=0.42)
    o.add("chair", 25.4, 20.6, g, variant=1, rot=200, h=0.9)
    o.add("cardboard_box", 24.0, 10.9, g, variant=2, rot=10, h=0.42)
    o.add("cardboard_box", 24.6, 10.6, g, variant=1, rot=-30, h=0.42)
    o.add("tin_can", 25.2, 13.2, g, variant=3, rot=10, h=0.15)
    o.add("tin_can", 25.4, 13.0, g, variant=1, rot=70, h=0.15)
    o.add("tin_can", 24.7, 12.7, g, variant=4, rot=0, h=0.15)
    o.add("papers", 25.0, 14.8, g, variant=0, rot=20, h=0.05)
    o.add("rug", 26.0, 13.0, g, variant=1, rot=85, data={"w": 2.6, "d": 2.2}, h=0.02)
    o.add("home_lamp", 24.9, 11.2, g, variant=1, rot=200, data={"on": True}, h=0.5)
    o.add("canteen_tray", 25.0, 12.4, g, variant=0, rot=30, h=0.05)
    o.add("home_vessel", 24.6, 13.4, g, variant=5, rot=0, h=0.3)
    o.add("home_vessel", 24.8, 13.6, g, variant=3, rot=0, h=0.15)
    o.add("clothesline", 26.9, 12.6, g, rot=90, data={"length_m": 2.6, "height_m": 1.9, "count": 3}, h=2.0)
    o.add("graffiti", 27.23, 13.0, g, rot=-90, place="ceiling",
          data={"text": "EMMA 9 ÅR", "style_id": "graffiti_style.message", "palette": 0, "size": 0.12,
                "seed": 12, "opacity": 0.9, "y_off": 1.55})
    o.add("graffiti", 27.23, 8.0, g, rot=-90, place="ceiling",
          data={"text": "VI ÄR KVAR", "style_id": "graffiti_style.message", "palette": 1, "size": 0.1,
                "seed": 13, "opacity": 0.9, "y_off": 1.5})
    o.add("graffiti", 28.3, 0.25, g, rot=0, place="ceiling",
          data={"text": "HELIKOPTERN KOMMER", "style_id": "graffiti_style.message_roller", "palette": 0, "size": 0.32,
                "seed": 14, "opacity": 0.85, "y_off": 1.5})
    # blod, sparsamt: en hand mot pelaren vid trapphuset och ett släp vid norra raden
    o.add("graffiti", 7.0, 15.23, g, rot=180, place="ceiling",
          data={"text": "///", "style_id": "graffiti_style.blood", "palette": 0, "size": 0.22, "seed": 15,
                "opacity": 0.8, "y_off": 1.1})
    o.add("graffiti", 0.25, 9.6, g, rot=90, place="ceiling",
          data={"text": "STÄNG DÖRREN", "style_id": "graffiti_style.blood", "palette": 1, "size": 0.16, "seed": 16,
                "opacity": 0.85, "y_off": 1.6})


# ------------------------------------------------------------------ takdäcket

def _roof(o):
    t = "t"
    # rutor på däcket (bilarna längs x vid x 12 och x 20)
    _areas(o, t, 20.0, 18.0, [
        (_spike_poly(4.6, 9.6, 15.2, 25.2, cx=9.5), "parking"),
        (_spike_poly(17.4, 15.0, 27.6, 25.4), "parking"),
    ])
    # plattan: H (två ben och tvärslå, 1 m breda band) och en ring av dubbla ränder runt den
    f = [["crossing", sx * 1.5, sz * 0.75, 0.0, 1.0, 0] for sx in (-1, 1) for sz in (-1, 1)]
    f.append(["crossing", 0.0, 0.0, math.pi / 2, 1.0, 0])
    n = 12
    r = 1.5 / math.sin(math.pi / n) - 0.05   # ränderna (3 m) möts i hörnen: en tolvhörning, 1 m bred
    for i in range(n):
        a = 2 * math.pi * (i + 0.5) / n
        # randens riktning = tangenten (fw)
        f.append(["crossing", round(r * math.sin(a), 3), round(r * math.cos(a), 3), round(a + math.pi / 2, 4), 1.0, 0])
    o.add("street_furniture", PAD[0], PAD[1], t, data={"f": f, "y_off": -0.14}, h=0.02)
    # lyktstolparna längs bröstvärnet (tänds: piloten ser plattan)
    for x, z in [(1.0, 25.2), (12.5, 25.3), (25.0, 25.3), (1.0, 14.0), (14.0, 0.7), (26.0, 0.7)]:
        o.add("lamp_post", x, z, t, data={"lit": "on", "height_m": 4.2}, h=4.5)
    # skräp och spår: en väska (kartong), papper som blåst upp mot bröstvärnet, glas
    for x, z, v in [(9.0, 7.5, 0), (26.5, 22.5, 2), (3.0, 20.0, 1), (16.5, 24.5, 0)]:
        o.add("litter", x, z, t, variant=v, h=0.25)
    for x, z, v in [(8.0, 1.2, 1), (33.0, 24.5, 2), (2.0, 10.0, 3), (27.5, 12.5, 0)]:
        o.add("papers", x, z, t, variant=v, rot=z * 41 % 360, h=0.05)
    o.add("debris", 33.0, 1.0, t, variant=0, h=0.4)
    o.add("car", 20.3, 24.2, t, rot=274, data={"color": "silver", "model": "suv"}, h=1.5)
    o.add("cardboard_box", 9.2, 24.9, t, variant=1, rot=30, h=0.42)
    o.add("graffiti", 7.5, 25.78, t, rot=180, place="ceiling",
          data={"text": "HJÄLP", "style_id": "graffiti_style.message_roller", "palette": 0, "size": 0.32, "seed": 21,
                "opacity": 0.85, "y_off": 0.62})
    o.add("graffiti", 33.78, 17.0, t, rot=-90, place="ceiling",
          data={"text": "P", "style_id": "graffiti_style.stencil", "palette": 1, "size": 0.55, "seed": 22,
                "opacity": 0.8, "y_off": 0.55})


def decor(rel):
    o = _Out(rel)
    _plan3(o)
    _roof(o)
    decor.log = o.log
    return o.by


# ------------------------------------------------------------------ staden runt huset

def _rect(x0, z0, x1, z1):
    """Plan -> världens punkter, platt lista (osm_* vill ha lokala meter; entiteten står i världens origo)."""
    out = []
    for x, z in [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]:
        w = _W(x, z)
        out += w
    return out


def _line(pts):
    out = []
    for x, z in pts:
        out += _W(x, z)
    return out


def layers():
    # gatorna: söder om huset (mellan huset och Gallerian), norr om, och tvärgator i öster och väster
    roads = [
        {"p": _line([(-48, 31.5), (88, 31.5)]), "w": 8.0, "c": "secondary"},
        {"p": _line([(-48, -8.0), (88, -8.0)]), "w": 8.0, "c": "tertiary"},
        {"p": _line([(42.0, -48), (42.0, 88)]), "w": 8.0, "c": "tertiary"},
        {"p": _line([(-12.0, -48), (-12.0, 88)]), "w": 7.0, "c": "residential"},
    ]
    # husen: Gallerian i söder (tegel, skylt mot huset), bron över gatan till plan 3, kvarter runt om
    b = [
        {"p": _rect(-8, 37, 40, 68), "h": 13.0, "t": "retail", "lv": 3, "s": 3, "r": "flat", "ci": 1,
         "sg": "GALLERIAN", "sa": _W(16, 20), "ss": [["APOTEK", 30.0, 37.0], ["KLÄDER", 0.0, 37.0]]},
        {"p": _rect(48, 38, 80, 62), "h": 18.0, "t": "apartments", "lv": 6, "s": 11, "r": "flat"},
        {"p": _rect(-44, 38, -18, 60), "h": 15.0, "t": "apartments", "lv": 5, "s": 12, "r": "gabled"},
        {"p": _rect(-6, -46, 20, -16), "h": 21.0, "t": "apartments", "lv": 7, "s": 13, "r": "flat"},
        {"p": _rect(24, -40, 36, -15), "h": 12.0, "t": "office", "lv": 4, "s": 14, "r": "flat"},
        {"p": _rect(48, -44, 82, -16), "h": 24.0, "t": "apartments", "lv": 8, "s": 15, "r": "flat"},
        {"p": _rect(-44, -44, -20, -16), "h": 12.0, "t": "apartments", "lv": 4, "s": 16, "r": "hipped"},
        {"p": _rect(50, 0, 74, 24), "h": 9.0, "t": "industrial", "lv": 2, "s": 17, "r": "flat",
         "sg": "BYGG & JÄRN", "sa": _W(30, 12)},
        {"p": _rect(-44, -2, -20, 22), "h": 16.0, "t": "apartments", "lv": 5, "s": 18, "r": "flat"},
        {"p": _rect(-44, 26, -22, 34), "h": 6.0, "t": "retail", "lv": 2, "s": 19, "r": "flat"},
    ]
    # ytor: trottoarer (torg/sten) längs husen och en parkering i öster
    areas = [
        [_rect(-48, 26.3, 88, 27.5), "square", 1],
        [_rect(-48, 35.5, 88, 37.0), "square", 2],
        [_rect(46.5, 26, 80, 34), "parking", 3],
    ]
    # gatlyktor (lyser; strömmen finns kvar här och där) och övergivna bilar på gatan
    lamps = []
    for x in (-30, -2, 26, 54, 80):
        lamps.append(_W(x, 35.9) + [math.pi, 0])
        lamps.append(_W(x + 14, -3.2) + [0.0, 0])
    for z in (-30, 12, 56):
        lamps.append(_W(46.8, z) + [-math.pi / 2, 0])
    furn = [["parked", *_W(4.0, 29.0), math.pi / 2, 0, 0], ["parked", *_W(23.5, 33.2), math.pi / 2 + 0.3, 2, 0],
            ["parked", *_W(38.0, 30.0), math.pi / 2 - 0.5, 4, 0], ["parked", *_W(30.0, -9.5), math.pi / 2, 1, 0],
            ["parked", *_W(42.5, 18.0), 0.2, 3, 0], ["crossing", *_W(42.0, 31.0), math.pi / 2, 8.0, 0],
            ["bus_stop", *_W(-2.0, 31.0), math.pi / 2, 9.0, -1], ["bench", *_W(56.0, 36.2), math.pi, 0, 0]]
    org = [[0.0, 0.0, 0]]
    return [
        {"use": "structure.place", "id": "stad_gator", "params": {"kind": "osm_roads", "data": {"r": roads}, "at": org}},
        {"use": "structure.place", "id": "stad_ytor", "params": {"kind": "osm_areas", "data": {"a": areas}, "at": org}},
        {"use": "structure.place", "id": "stad_hus", "params": {"kind": "osm_buildings", "data": {"b": b, "lit_share": 0.02}, "at": org}},
        {"use": "structure.place", "id": "stad_lyktor", "params": {"kind": "osm_lamps", "data": {"l": lamps}, "at": org}},
        {"use": "structure.place", "id": "stad_gatan", "params": {"kind": "street_furniture", "data": {"f": furn}, "at": org}},
        {"use": "decor.graffiti", "id": "klotter", "params": {
            "building": "phuset", "count": 26, "exterior_count": 10,
            "texts": ["DÖD", "HJÄLP", "TAKET", "DE HÖR", "GÅ INTE NER"], "tags": ["KRAX", "ZEKO", "VST"],
            "blood_texts": ["UT"], "mix": {"tag": 0.55, "message": 0.25, "throwup": 0.12, "blood": 0.03, "stencil": 0.05}}},
    ]


# ------------------------------------------------------------------ kontroll: avstånd till rutterna

def _check():
    import os
    import sys
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import mk_phuset as M
    decor(M.rel)
    wx = lambda p: (p[0] - ORIGIN[0], p[1] - ORIGIN[1])
    segs = []    # (a, b, floor or None)
    pts = []     # (p, floor)

    def walk(steps):
        for s in steps:
            if "go" in s:
                g = [wx(p) for p in s["go"]]
                for a, b in zip(g, g[1:]):
                    segs.append((a, b))
            if "encounter" in s:
                for z in s["encounter"]:
                    fl = "t" if z.get("y", 0) > 1 else "g"
                    for p in [z["at"]] + z["path"]:
                        pts.append((wx(p), fl))
    walk(M.steps6())
    for br in M.branches6().values():
        walk(br)
    tak_ref = [(16.0, 12.0), (16.0, 9.5), (17.5, 8.8), (17.0, 11.0), (8.0, 12.5), (16.2, 15.5), (19.0, 8.4),
               (19.7, 7.5), (30.6, 6.0), (30.0, 3.0), (26.0, 3.6)]

    def seg_floor(a, b):
        return "t" if (a in tak_ref or b in tak_ref) and not (a == (30.6, 21.0) and b == (30.6, 6.0)) else "g"

    def dseg(p, a, b):
        ax, az = b[0] - a[0], b[1] - a[1]
        L = ax * ax + az * az
        u = 0 if L == 0 else max(0, min(1, ((p[0] - a[0]) * ax + (p[1] - a[1]) * az) / L))
        return math.hypot(p[0] - a[0] - u * ax, p[1] - a[1] - u * az)

    bad = 0
    for kind, x, z, fl, h in decor.log:
        if kind in ("osm_areas", "street_furniture") or (h is not None and h <= 0.1):
            continue
        if kind in ("graffiti", "wall_crack", "exit_sign", "wall_conduit", "security_camera", "cobweb", "pipe_run"):
            continue
        p = (x, z)
        for a, b in segs:
            if seg_floor(a, b) == fl and dseg(p, a, b) < 1.0:
                print("RUTT", kind, p, fl, a, b, round(dseg(p, a, b), 2)); bad += 1
        for q, qf in pts:
            if qf == fl and math.hypot(x - q[0], z - q[1]) < 1.5:
                print("MÖTE", kind, p, q); bad += 1
        if fl == "t" and math.hypot(x - PAD[0], z - PAD[1]) < 5.0:
            print("PLATTAN", kind, p); bad += 1
        if 27.8 < x < 33.4 and 5.5 < z < 24.5:
            print("UPPFARTEN", kind, p, fl); bad += 1
        for d in [(4.5, 8.0), (16.0, 26.0), (30.6, 23.0)]:
            if fl == "g" and math.hypot(x - d[0], z - d[1]) < 1.2:
                print("DÖRR", kind, p, d); bad += 1
    print("fel:", bad, "föremål:", len(decor.log))


if __name__ == "__main__":
    _check()
