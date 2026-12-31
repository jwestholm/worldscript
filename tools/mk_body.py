#!/usr/bin/env python3
"""Zombiens kroppar ur MakeHumans CC0-tillgångar (ADR 0008).

Läser makehuman_system_assets_cc0.zip (proxymesh, hud, kläder, skor), sätter vikter mot riggens 16 leder
(content/kinds/hunter/rig.gd: pelvis, chest, neck, head, l/r_shoulder, l/r_elbow, l/r_hand, l/r_hip, l/r_knee, l/r_ankle),
rätar armarna ur A-posen så att de hänger, målar huden och kläderna som zombie och skriver
content/kinds/zombie/body/: body.bin (kroppen), <dräkt>.bin (kläder, skor och vilka av kroppens trianglar som syns),
och texturerna som jpg. Allt är deterministiskt (samma zip ger samma filer).

Format (.bin): b"WSMB", u32 version, u32 json-längd, json, u32 zlib-längd, zlib(data). Jsonet listar arrayerna (namn,
typ f32/u16/u32/u8, start i byte, antal värden), lederna (namn och viloläge i riggens rum) och ytorna (vilka arrayer,
vilken textur). En yta kan låna kroppens arrayer med "body:<namn>".

Kör: python3 tools/mk_body.py [--zip SÖKVÄG] [--check]
"""
from __future__ import annotations

import argparse
import io
import json
import math
import os
import struct
import sys
import zipfile
import zlib

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "content", "kinds", "zombie", "body")
ZIP = os.path.expanduser("~/Downloads/mpfb_assets/makehuman_system_assets_cc0.zip")
# MakeHumans basmesh (hm08, CC0) ur MPFB: kläder, hår och ögonbryn passas in mot den via sina .mhclo
BASE = os.path.expanduser("~/.config/blender/5.3/extensions/blender_org/mpfb/data/3dobjs/base.obj")

# kropparna: proxymesh, hud, k (proxyns storlek mot mannens: kroppen skalas till mannens mått innan leder, vikter,
# munnen och målningen räknas, så att alla tabeller nedan gäller båda) och slutlig skala (längd i spelet)
PROFILES = {
    "m": {"body": "proxymeshes/male_generic/male_generic.obj", "skin": "skins/old_caucasian_male/old_lightskinned_male_diffuse.png",
          "k": 1.0, "scale": 1.04, "file": "body"},
    "f": {"body": "proxymeshes/female_generic/female_generic.obj",
          "skin": "skins/old_caucasian_female/old_lightskinned_female_diffuse.png", "k": 0.917, "scale": 0.97, "file": "body_f"},
}
# modellerna: kropp, kläder, skor, ljusare (0 = som förlagan, 1 = vitt), hår, skada (rot | scald | pale), beskrivning
MODELS = {
    "overall": ("m", "male_worksuit01", "shoes03", 0.0, "short02", "scald",
                "vaktmästaren: blå overall och vit t-tröja, kängor; skållad av ångan i kulverten"),
    "skjorta": ("m", "male_casualsuit01", "shoes04", 0.3, "short03", "rot", "blå skjorta och jeans, svarta skor; förruttnad"),
    "randig": ("m", "male_casualsuit03", "shoes01", 0.4, "short01", "pale", "randig skjorta och jeans, bruna skor; blek och utmärglad"),
    "kavaj": ("m", "male_elegantsuit01", "shoes02", 0.2, "short02", "rot", "kavaj och slips (rektorn, en kund); förruttnad"),
    "kofta": ("f", "female_casualsuit01", "shoes05", 0.25, "long01", "pale", "kvinna i kofta och byxor, långt hår; blek"),
    "trana": ("f", "female_sportsuit01", "shoes06", 0.2, "ponytail01", "rot", "kvinna i träningskläder, hästsvans; förruttnad"),
    "drakt": ("f", "female_elegantsuit01", "shoes05", 0.25, "bob01", "scald", "kvinna i dräkt, page; skållad"),
}
BODY = PROFILES["m"]["body"]
SKIN = PROFILES["m"]["skin"]
K = 1.0
BROWS = "eyebrow001"
TEETH = "teeth_base"
JOINTS = ["pelvis", "chest", "neck", "head", "l_shoulder", "l_elbow", "l_hand", "r_shoulder", "r_elbow", "r_hand",
          "l_hip", "l_knee", "l_ankle", "r_hip", "r_knee", "r_ankle", "jaw"]
J = {n: i for i, n in enumerate(JOINTS)}
SCALE = 1.04          # MakeHumans medelman är 1,75 m; zombien blir 1,82 (profilens scale)
ZC = 0.02             # bålens mitt i z (framåt) i MakeHumans rum
TEX = 1024

# lederna i MakeHumans rum (meter, fötterna på y = 0, ansiktet mot +z, vänster sida +x), mätta ur proxymeshen
MH = {
    "pelvis": (0.0, 0.97, 0.02), "chest": (0.0, 1.09, 0.02), "neck": (0.0, 1.43, 0.0), "head": (0.0, 1.52, 0.0),
    "l_shoulder": (0.16, 1.39, 0.02), "l_elbow": (0.32, 1.21, 0.03), "l_hand": (0.42, 1.08, 0.17),
    "l_hip": (0.09, 0.92, 0.02), "l_knee": (0.148, 0.50, 0.027), "l_ankle": (0.20, 0.08, 0.0),
    "jaw": (0.0, 1.60, 0.025),   # käkleden framför örat: käken vrids nedåt runt den (munnen gapar)
}
# munnen (male_generic): läpparnas inre möts vid y 1,583 framtill (z 0,16); käkens skiljelinje går därifrån snett
# bakåt upp mot käkleden, och käkranden (hakan till vinkeln under örat) skiljer käken från halsen
MOUTH_Y, MOUTH_Z = 1.583, 0.16
HAND_END = (0.49, 0.97, 0.33)
TOE = (0.20, 0.02, 0.19)
HEAD_TOP = (0.0, 1.75, 0.03)


def v3(t):
    return np.array(t, dtype=np.float64)


def mirror(n):
    return "r" + n[1:] if n.startswith("l_") else n


def mh_joint(n):
    if n.startswith("r_"):
        x, y, z = MH["l" + n[1:]]
        return v3((-x, y, z))
    return v3(MH[n])


def norm(a):
    return a / max(np.linalg.norm(a), 1e-9)


def rot_between(a, b):
    a, b = norm(a), norm(b)
    v = np.cross(a, b)
    c = float(np.dot(a, b))
    if np.linalg.norm(v) < 1e-9:
        return np.eye(3)
    vx = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + vx + vx @ vx * (1.0 / (1.0 + c))


def rest_pose():
    """Riggens viloläge (lederna i riggens rum) och per led rotationen ur MakeHumans pose: armarna hänger
    10 grader ut från kroppen och underarmen är lite böjd framåt; benen som förlagan."""
    rest, rot = {}, {}
    for n in JOINTS:
        rest[n] = SCALE * (mh_joint(n) - v3((0, 0, ZC)))
        rot[n] = np.eye(3)
    for s in (1.0, -1.0):
        p = "l_" if s > 0 else "r_"
        S, E, W = mh_joint(p + "shoulder"), mh_joint(p + "elbow"), mh_joint(p + "hand")
        up_dir = v3((s * math.sin(math.radians(10)), -math.cos(math.radians(10)), 0.0))
        fo_dir = norm(v3((s * 0.10, -0.945, 0.31)))
        rot[p + "shoulder"] = rot_between(E - S, up_dir)
        rot[p + "elbow"] = rot_between(W - E, fo_dir)
        rot[p + "hand"] = rot[p + "elbow"]
        rest[p + "elbow"] = rest[p + "shoulder"] + up_dir * SCALE * np.linalg.norm(E - S)
        rest[p + "hand"] = rest[p + "elbow"] + fo_dir * SCALE * np.linalg.norm(W - E)
    return rest, rot


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def seg_dist(P, a, b):
    ab = b - a
    t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-12), 0.0, 1.0)
    return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)


def weights(P):
    """Vikter (n, 16) för punkter i MakeHumans rum: bålen efter höjd, armar och ben efter läge längs lemmen, mjuka
    övergångar vid lederna."""
    n = len(P)
    W = np.zeros((n, len(JOINTS)))
    y = P[:, 1]
    # bålen: bäcken, bröst, hals, huvud
    hd = mh_joint("head")
    nh = norm(v3((0, 1, 0.55)))
    w_head = smooth(-0.025, 0.025, (P - hd) @ nh)
    w_neck = smooth(MH["neck"][1] - 0.03, MH["neck"][1] + 0.03, y) * (1 - w_head)
    w_chest = smooth(MH["chest"][1] - 0.05, MH["chest"][1] + 0.05, y) * (1 - w_head - w_neck)
    w_pelvis = 1 - w_head - w_neck - w_chest
    torso = np.stack([w_pelvis, w_chest, w_neck, w_head], axis=1)
    take = np.zeros(n)
    limbs = np.zeros((n, len(JOINTS)))
    for s in (1.0, -1.0):
        p = "l_" if s > 0 else "r_"
        side = smooth(-0.015, 0.015, s * P[:, 0])
        # armen
        S, E, Wr, He = mh_joint(p + "shoulder"), mh_joint(p + "elbow"), mh_joint(p + "hand"), v3((s * HAND_END[0],) + HAND_END[1:])
        u_up, u_fo, u_ha = norm(E - S), norm(Wr - E), norm(He - Wr)
        d_arm = np.minimum(np.minimum(seg_dist(P, S, E), seg_dist(P, E, Wr)), seg_dist(P, Wr, He))
        t = (P - S) @ u_up
        arm = (d_arm < 0.11) & (s * P[:, 0] > 0.05) & (y > 0.85)
        w_root = np.where(arm, smooth(-0.04, 0.05, t), 0.0) * side
        w_fore = smooth(-0.035, 0.035, (P - E) @ norm(u_up + u_fo))
        w_hand = smooth(-0.02, 0.02, (P - Wr) @ norm(u_fo + u_ha))
        limbs[:, J[p + "shoulder"]] += w_root * (1 - w_fore)
        limbs[:, J[p + "elbow"]] += w_root * w_fore * (1 - w_hand)
        limbs[:, J[p + "hand"]] += w_root * w_fore * w_hand
        take += w_root
        # benet
        H, K, A, T = mh_joint(p + "hip"), mh_joint(p + "knee"), mh_joint(p + "ankle"), v3((s * TOE[0],) + TOE[1:])
        u_th, u_sh, u_ft = norm(K - H), norm(A - K), norm(T - A)
        leg = ~arm & (y < 1.05)
        w_leg = np.where(leg, smooth(-0.03, 0.09, (P - H) @ u_th), 0.0) * side
        w_shin = smooth(-0.05, 0.05, (P - K) @ norm(u_th + u_sh))
        w_foot = smooth(-0.03, 0.03, (P - A) @ norm(u_sh + u_ft))
        limbs[:, J[p + "hip"]] += w_leg * (1 - w_shin)
        limbs[:, J[p + "knee"]] += w_leg * w_shin * (1 - w_foot)
        limbs[:, J[p + "ankle"]] += w_leg * w_shin * w_foot
        take += w_leg
    take = np.clip(take, 0, 1)
    W[:, :4] = torso * (1 - take)[:, None]
    W += limbs
    W /= W.sum(axis=1, keepdims=True)
    # käken: det som ligger under munnens skiljelinje, framför käkleden och ovanför käkranden följer käkbenet
    z = P[:, 2]
    jz = MH["jaw"][2]
    seam = MOUTH_Y + (MOUTH_Z - z) * (MH["jaw"][1] - MOUTH_Y) / (MOUTH_Z - jz)
    line = 1.42 + (0.09 - z) * 1.0
    wj = smooth(0.002, -0.002, y - seam) * smooth(-0.012, 0.008, y - line) * smooth(0.078, 0.058, np.abs(P[:, 0]))
    wj *= smooth(jz - 0.01, jz + 0.02, z) * (y > 1.38)
    move = W[:, J["head"]] * wj
    W[:, J["head"]] -= move
    W[:, J["jaw"]] += move
    return W


def top4(W):
    idx = np.argsort(-W, axis=1)[:, :4]
    w = np.take_along_axis(W, idx, axis=1)
    w /= w.sum(axis=1, keepdims=True)
    q = np.round(w * 255).astype(np.int32)
    q[:, 0] += 255 - q.sum(axis=1)
    return idx.astype(np.uint8), q.astype(np.uint8)


def retarget(P, N, W, rest, rot):
    out = np.zeros_like(P)
    on = np.zeros_like(N)
    for n in JOINTS:
        w = W[:, J[n]][:, None]
        if not w.any():
            continue
        R = rot[n]
        out += w * (rest[n] + SCALE * (P - mh_joint(n)) @ R.T)
        on += w * (N @ R.T)
    on /= np.maximum(np.linalg.norm(on, axis=1, keepdims=True), 1e-9)
    return out, on


# --- OBJ ---------------------------------------------------------------------------------------------------------

def load_base(path):
    with open(path) as f:
        return np.array([[float(x) for x in ln.split()[1:4]] for ln in f if ln.startswith("v ")])


def fit_mhclo(text: str, base) -> np.ndarray:
    """Kläder (hår, ögonbryn) passade mot basmeshen som MakeHuman gör: varje hörn är en viktad summa av tre
    basmeshhörn plus en förskjutning skalad med basmeshens mått (x_scale, y_scale, z_scale). Enhet: basmeshens (dm)."""
    scale = [1.0, 1.0, 1.0]
    out = []
    in_verts = False
    for ln in text.splitlines():
        t = ln.split()
        if not t or ln.startswith("#"):
            continue
        if t[0] in ("x_scale", "y_scale", "z_scale"):
            a, b, ref = int(t[1]), int(t[2]), float(t[3])
            ax = "xyz".index(t[0][0])
            scale[ax] = abs(base[a, ax] - base[b, ax]) / ref
            continue
        if t[0] == "verts":
            in_verts = True
            continue
        if not in_verts:
            continue
        if not t[0].lstrip("-").isdigit():
            break
        if len(t) == 1:
            out.append(base[int(t[0])])
        elif len(t) >= 9:
            idx = [int(t[0]), int(t[1]), int(t[2])]
            w = [float(t[3]), float(t[4]), float(t[5])]
            d = np.array([float(t[6]), float(t[7]), float(t[8])]) * np.array(scale)
            out.append(w[0] * base[idx[0]] + w[1] * base[idx[1]] + w[2] * base[idx[2]] + d)
        else:
            break
    return np.array(out)


def shaped_base(base, proxy_text, proxy_obj_V):
    """Basmeshen i proxykroppens form: proxyn passad mot den neutrala basmeshen ger hur mycket varje proxyhörn
    flyttats (man, medelkropp); varje basmeshhörn flyttas som de närmaste proxyhörnen (viktat). Då sitter kläder
    som passas mot basmeshen på proxykroppen. Enhet: basmeshens (dm)."""
    neutral = fit_mhclo(proxy_text, base)
    D = proxy_obj_V - neutral
    out = base.copy()
    for i in range(0, len(base), 2000):
        p = base[i:i + 2000]
        d2 = ((p[:, None, :] - neutral[None, :, :]) ** 2).sum(axis=2)
        nn = np.argsort(d2, axis=1)[:, :4]
        dd = np.sqrt(np.take_along_axis(d2, nn, axis=1)) + 1e-4
        w = 1.0 / dd
        w /= w.sum(axis=1, keepdims=True)
        out[i:i + 2000] = p + (D[nn] * w[..., None]).sum(axis=1)
    return out


class Mesh:
    def __init__(self, text: str, floor: float | None = None, fitted=None):
        vs, vts, faces = [], [], []
        for line in text.splitlines():
            if line.startswith("v "):
                vs.append([float(x) for x in line.split()[1:4]])
            elif line.startswith("vt "):
                vts.append([float(x) for x in line.split()[1:3]])
            elif line.startswith("f "):
                faces.append([tuple(int(i) - 1 for i in t.split("/")[:2]) for t in line.split()[1:]])
        if fitted is not None and len(fitted) == len(vs):
            vs = fitted
        self.V = np.array(vs) * 0.1
        self.floor = self.V[:, 1].min() if floor is None else floor
        self.V[:, 1] -= self.floor
        self.V /= K               # i mannens mått (profilens k)
        self.VT = np.array(vts)
        # hörn = (position, uv); trianglar
        key, pos_i, uv_i, tris = {}, [], [], []
        for f in faces:
            ids = []
            for vi, ti in f:
                k = (vi, ti)
                if k not in key:
                    key[k] = len(pos_i)
                    pos_i.append(vi)
                    uv_i.append(ti)
                ids.append(key[k])
            for i in range(1, len(ids) - 1):
                tris.append((ids[0], ids[i], ids[i + 1]))
        self.vi = np.array(pos_i)
        self.uv = self.VT[np.array(uv_i)] * v3((1, -1)) + v3((0, 1))
        self.tris = np.array(tris)
        # mjuka normaler per position (sömmar i uv delar normal)
        P = self.V
        t = self.tris
        fn = np.cross(P[self.vi[t[:, 1]]] - P[self.vi[t[:, 0]]], P[self.vi[t[:, 2]]] - P[self.vi[t[:, 0]]])
        acc = np.zeros_like(P)
        for c in range(3):
            np.add.at(acc, self.vi[t[:, c]], fn)
        acc /= np.maximum(np.linalg.norm(acc, axis=1, keepdims=True), 1e-12)
        self.VN = acc

    @property
    def P(self):
        return self.V[self.vi]

    @property
    def N(self):
        return self.VN[self.vi]


# --- målning i uv-rummet -----------------------------------------------------------------------------------------

def posmap(mesh: Mesh, size: int):
    """Var i rummet varje texel sitter (MakeHumans rum) och vilka texlar som används."""
    P = mesh.P
    uv = mesh.uv * size - 0.5
    pm = np.zeros((size, size, 3))
    mask = np.zeros((size, size), dtype=bool)
    for a, b, c in mesh.tris:
        ua, ub, uc = uv[a], uv[b], uv[c]
        x0 = int(max(0, math.floor(min(ua[0], ub[0], uc[0]))))
        x1 = int(min(size - 1, math.ceil(max(ua[0], ub[0], uc[0]))))
        y0 = int(max(0, math.floor(min(ua[1], ub[1], uc[1]))))
        y1 = int(min(size - 1, math.ceil(max(ua[1], ub[1], uc[1]))))
        if x1 < x0 or y1 < y0:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        d = (ub[1] - uc[1]) * (ua[0] - uc[0]) + (uc[0] - ub[0]) * (ua[1] - uc[1])
        if abs(d) < 1e-12:
            continue
        l1 = ((ub[1] - uc[1]) * (xs - uc[0]) + (uc[0] - ub[0]) * (ys - uc[1])) / d
        l2 = ((uc[1] - ua[1]) * (xs - uc[0]) + (ua[0] - uc[0]) * (ys - uc[1])) / d
        l3 = 1 - l1 - l2
        m = (l1 >= -0.02) & (l2 >= -0.02) & (l3 >= -0.02)
        if not m.any():
            continue
        p = l1[m, None] * P[a] + l2[m, None] * P[b] + l3[m, None] * P[c]
        pm[ys[m], xs[m]] = p
        mask[ys[m], xs[m]] = True
    return pm, mask


def noise3(pm, cell, rng):
    """Värdebrus i rummet (meter): samma fläckar över uv-sömmarna. cell = rutnätets steg."""
    lo = v3((-0.8, -0.1, -0.6))
    dims = (np.ceil(v3((1.6, 2.1, 1.3)) / cell) + 2).astype(int)
    g = rng.random(tuple(dims))
    q = (pm - lo) / cell
    i = np.clip(np.floor(q).astype(int), 0, dims - 2)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * g[i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz]
    return out


def fbm(pm, cell, rng, octaves=3):
    tot, amp, acc = 0.0, 1.0, 0.0
    for _ in range(octaves):
        acc = acc + amp * noise3(pm, cell, rng)
        tot += amp
        amp *= 0.5
        cell *= 0.5
    return acc / tot


def load_tex(z, member, size):
    im = Image.open(io.BytesIO(z.read(member))).convert("RGB").resize((size, size), Image.LANCZOS)
    return np.asarray(im, dtype=np.float64) / 255.0


def blob(pm, center, r, soft=0.5):
    d = np.linalg.norm(pm - v3(center), axis=2)
    return 1.0 - smooth(r * (1 - soft), r, d)


def rag(pm, center, r, rng, stretch=(1.0, 1.0, 1.0), rough=0.5, soft=0.25):
    """Ett sår med trasig kant (inte en rund skiva): radien varierar med brus, utdraget efter stretch."""
    d = np.linalg.norm((pm - v3(center)) / v3(stretch), axis=2)
    rr = r * (1.0 - 0.5 * rough + rough * fbm(pm, r * 0.7, rng, 2))
    return 1.0 - smooth(rr * (1 - soft), rr, d)


def wound(img, pm, center, r, rng, stretch=(1.0, 1.0, 1.0), depth=0.9):
    """Rått kött: svartnad, trasig kant runt mörkröd, flammig vävnad (mörkare gropar, en ljusare sena)."""
    img = mix(img, (0.09, 0.03, 0.03), rag(pm, center, r * 1.3, rng, stretch, 0.6, 0.4) * 0.85 * depth)
    meat = rag(pm, center, r, rng, stretch, 0.55, 0.2)
    tone = fbm(pm, r * 0.25, rng, 2)
    img = mix(img, (0.22, 0.05, 0.04), meat * depth)
    img = mix(img, (0.11, 0.02, 0.02), meat * smooth(0.55, 0.7, tone) * 0.8)
    img = mix(img, (0.42, 0.3, 0.25), meat * smooth(0.72, 0.8, tone) * 0.45)
    return img


def streak(pm, top, bottom, width, rng_w=None):
    """En rinnande rand från top nedåt till bottom (blod): smal, lite slingrig i x."""
    top, bottom = v3(top), v3(bottom)
    y = pm[:, :, 1]
    t = np.clip((top[1] - y) / max(top[1] - bottom[1], 1e-6), 0, 1)
    cx = top[0] + (bottom[0] - top[0]) * t + 0.006 * np.sin(y * 90.0)
    cz = top[2] + (bottom[2] - top[2]) * t
    inside = (y <= top[1]) & (y >= bottom[1])
    w = width * (1.0 - 0.6 * t)
    d = np.hypot(pm[:, :, 0] - cx, (pm[:, :, 2] - cz) * 0.3)
    return np.where(inside, 1.0 - smooth(w * 0.4, w, d), 0.0)


def mix(img, color, a):
    return img * (1 - a[..., None]) + v3(color) * a[..., None]


def paint_skin(z, body: Mesh, dmg="rot", seed=1951):
    """Död hud, inte blek människa: grå med dragning åt grönt, ruttna fläckar, mörka ådror, insjunkna ögonhålor med
    mjölkvita ögon, sönderriven kind, svart blod runt munnen och ner över halsen, bett och sår på armarna, blodiga
    händer. Bröstets mitt (under kläderna) spelar ingen roll; ansiktet hålls ljust nog för kameran."""
    rng = np.random.default_rng(seed)
    img = load_tex(z, SKIN, TEX)
    pm, mask = posmap(body, TEX)
    lum = img @ v3((0.3, 0.59, 0.11))
    lum = lum / max(np.median(lum[mask]), 1e-6)
    pale = dmg == "pale"
    # (31/12: var kritvit med klarröda streck under ficklampan, som smink: nu mörkare och flammig, gul-, grön- och
    # blågrå i stora fält, som död hud i en zombiefilm)
    img = np.clip(lum[..., None] * v3((0.45, 0.47, 0.5) if pale else (0.5, 0.51, 0.44)), 0, 1)
    img *= (0.8 + 0.26 * fbm(pm, 0.12, rng))[..., None]
    mot = fbm(pm, 0.16, rng)
    img = mix(img, (0.42, 0.44, 0.3), smooth(0.45, 0.65, mot) * 0.35)
    img = mix(img, (0.33, 0.33, 0.42), smooth(0.55, 0.35, mot) * 0.3)
    # mörkare kring tinningar, käklinje och hals (insjunket, blodet har sjunkit undan)
    img *= (1.0 - 0.22 * blob(pm, (0.0, 1.5, 0.05), 0.09, 0.9))[..., None]
    # röta: mörka fläckar med gulgrön kant
    rot = fbm(pm, 0.09, rng)
    img = mix(img, (0.5, 0.5, 0.3), smooth(0.5, 0.58, rot) * (0.15 if pale else 0.35))
    img = mix(img, (0.24, 0.22, 0.2), smooth(0.6, 0.72, rot) * (0.3 if pale else 0.6))
    # ådror: två lager mörkt lila nät (tydligare på den bleka)
    for cell, a in ((0.07, 0.35 if pale else 0.25), (0.035, 0.25 if pale else 0.15)):
        vn = fbm(pm, cell, rng, 2)
        img = mix(img, (0.22, 0.2, 0.3), (1.0 - smooth(0.0, 0.014, np.abs(vn - 0.5))) * a)
    # ögonen: stora mörka hålor, röda kanter, mjölkvita ögon
    for s_ in (1, -1):
        img = mix(img, (0.22, 0.14, 0.18), blob(pm, (s_ * 0.034, 1.64, 0.14), 0.045, 0.8) * 0.85)
        img = mix(img, (0.36, 0.1, 0.1), blob(pm, (s_ * 0.032, 1.643, 0.145), 0.019, 0.5) * 0.6)
        img = mix(img, (0.08, 0.05, 0.05), blob(pm, (s_ * 0.032, 1.645, 0.14), 0.018, 0.5) * 0.9)
        # grumligt grå ögon (inte lysande vita), en blek iris och blodsprängt i kanten
        img = mix(img, (0.62, 0.62, 0.57), blob(pm, (s_ * 0.032, 1.645, 0.15), 0.009, 0.35))
        img = mix(img, (0.46, 0.48, 0.47), blob(pm, (s_ * 0.031, 1.645, 0.152), 0.0042, 0.5) * 0.8)
        img = mix(img, (0.4, 0.12, 0.1), (blob(pm, (s_ * 0.032, 1.645, 0.15), 0.0095, 0.2)
                                         - blob(pm, (s_ * 0.032, 1.645, 0.15), 0.0075, 0.3)).clip(0, 1) * 0.5)
    # munnen: svart blod runt läpparna, rinner över hakan och ner på halsen
    img = mix(img, (0.14, 0.03, 0.025), blob(pm, (0.0, 1.575, 0.16), 0.035, 0.5) * 0.95)
    # munnens insida (läpparnas insidor, mungiporna som sträcks när den gapar): mörk, inte hud
    dm = np.linalg.norm((pm - v3((0.0, 1.578, 0.122))) / v3((1.3, 1.0, 1.0)), axis=2)
    img = mix(img, (0.07, 0.015, 0.015), (1.0 - smooth(0.026, 0.034, dm)) * 0.95)
    for x, ln, w in ((0.008, 1.42, 0.012), (-0.014, 1.45, 0.009), (0.02, 1.38, 0.008), (-0.004, 1.33, 0.01)):
        img = mix(img, (0.2, 0.04, 0.03), streak(pm, (x, 1.57, 0.16), (x * 1.5, ln, 0.1), w) * 0.85)
    # sönderriven vänster kind: rått kött med mörk kant
    # (31/12: en smal reva bakåt från mungipan, inte en rund fläck på kinden som såg ut som rouge)
    img = wound(img, pm, (0.042, 1.576, 0.132), 0.011, rng, (2.8, 0.5, 1.8), 0.85)
    # Day of the Dead: underläppen bortsliten (mörkt kött ner mot hakan), ett jack i pannan med blod nedför ansiktet,
    # stora bett ur underarmarna
    img = wound(img, pm, (0.004, 1.553, 0.156), 0.018, rng, (1.4, 0.8, 1.0))
    img = wound(img, pm, (-0.03, 1.72, 0.13), 0.014, rng, (1.6, 0.6, 1.0), 0.8)
    img = mix(img, (0.2, 0.05, 0.035), streak(pm, (-0.03, 1.71, 0.14), (-0.045, 1.6, 0.14), 0.007) * 0.75)
    for c in ((-0.36, 1.0, 0.08), (0.34, 1.05, 0.05)):
        img = wound(img, pm, c, 0.034, rng, (0.8, 1.4, 0.8))
    # bett på halsen, blod nedåt
    img = wound(img, pm, (0.05, 1.47, 0.03), 0.028, rng, (1.0, 0.8, 1.0))
    img = mix(img, (0.24, 0.05, 0.035), streak(pm, (0.05, 1.46, 0.04), (0.07, 1.25, 0.06), 0.02) * 0.9)
    # sår på armarna och blodiga händer
    for c, r in (((-0.37, 1.15, 0.1), 0.035), ((0.3, 1.25, 0.06), 0.03), ((-0.28, 1.28, 0.02), 0.025)):
        img = wound(img, pm, c, r, rng, (0.8, 1.5, 0.8))
    for s_ in (1, -1):
        hand = blob(pm, (s_ * 0.45, 1.02, 0.25), 0.12, 0.6) * smooth(0.55, 0.7, fbm(pm, 0.02, rng))
        img = mix(img, (0.2, 0.05, 0.035), hand * 0.85)
    if dmg == "scald":
        # skållad av ångan: rå, rosaröd hud i stora flak (mest på ena sidan av ansiktet, halsen, armarna och
        # händerna), avflagnad blek hud i kanterna, blåsor
        sc = fbm(pm, 0.08, rng)
        region = smooth(0.85, 1.1, pm[:, :, 1]) * (0.55 + 0.45 * smooth(-0.05, 0.08, pm[:, :, 0]))
        raw = smooth(0.42, 0.55, sc) * region
        edge = (smooth(0.36, 0.42, sc) - smooth(0.42, 0.48, sc)) * region
        img = mix(img, (0.6, 0.55, 0.47), edge * 0.55) # (31/12: var en kritvit fläck i ansiktet)
        img = mix(img, (0.68, 0.28, 0.25), raw * 0.85)
        img = mix(img, (0.42, 0.1, 0.08), raw * smooth(0.6, 0.7, fbm(pm, 0.02, rng)) * 0.7)
        blis = smooth(0.72, 0.78, fbm(pm, 0.008, rng, 2)) * raw
        img = mix(img, (0.66, 0.58, 0.42), blis * 0.6)
    return np.clip(img, 0, 1)


def paint_cloth(z, mesh: Mesh, member, lift, size, seed, shoes=False):
    rng = np.random.default_rng(seed)
    img = load_tex(z, member, size)
    pm, mask = posmap(mesh, size)
    if lift > 0:
        img = 1.0 - (1.0 - img) * (1.0 - lift)
    lum = img @ v3((0.3, 0.59, 0.11))
    img = img * 0.85 + lum[..., None] * 0.15          # blekt
    y = pm[:, :, 1]
    # smuts: allt grått och nött, nertill mörkare, stora fläckar av gyttja och sot (veckor i kulverten)
    img = img * 0.8 + lum[..., None] * 0.2 * v3((0.95, 0.92, 0.85))
    img *= (1.0 - 0.45 * smooth(0.7, 0.0, y) * mask)[..., None]
    img *= (0.72 + 0.22 * fbm(pm, 0.08, rng))[..., None]
    mud = smooth(0.52, 0.66, fbm(pm, 0.12, rng)) * 0.55 * mask
    img = mix(img, (0.27, 0.23, 0.18), mud)
    if not shoes:
        # blod från halsbettet ner över vänster axel och bröstets vänstra sida; vid sidan av bröstets mitt, där
        # skyttarna siktar (kulhålen syns inte i mörkrött, skjutbanans färgguide)
        bl = blob(pm, (0.06, 1.44, 0.04), 0.05, 0.6)
        bl = np.maximum(bl, streak(pm, (0.08, 1.42, 0.08), (0.11, 1.18, 0.12), 0.03))
        bl = np.maximum(bl, streak(pm, (0.12, 1.4, 0.06), (0.14, 1.05, 0.1), 0.02))
        bl = np.maximum(bl, blob(pm, (-0.13, 1.1, 0.06), 0.045, 0.7) * 0.8)
        bl = np.maximum(bl, blob(pm, (-0.37, 1.15, 0.1), 0.05, 0.6))
        spl = smooth(0.7, 0.76, fbm(pm, 0.06, rng, 2)) * smooth(0.9, 1.45, y)
        bl = np.maximum(bl, spl * 0.6)
        # kragen och axlarna genomdränkta (munnen och bettet), torkat blod längs sidorna och nertill
        bl = np.maximum(bl, smooth(1.38, 1.47, y) * smooth(0.04, 0.09, np.abs(pm[:, :, 0])) * smooth(0.3, 0.5, fbm(pm, 0.03, rng, 2)))
        bl = np.maximum(bl, smooth(0.7, 0.78, fbm(pm, 0.1, rng)) * smooth(0.13, 0.2, np.abs(pm[:, :, 0])) * 0.6)
        # 31/12: bröstets mitt hölls ren för kameran; skjutbanan lyser nu upp duken vid skottet (skanningen), så
        # färgen spelar ingen roll. Day of the Dead: framsidan nedsölad från munnen, mörkt och vått.
        keep = 1.0
        # 31/12 eftermiddag: mindre (kläderna var helt röda, färgen och mönstret syntes inte): kragen och droppar ner
        front = smooth(0.0, 0.06, pm[:, :, 2]) * smooth(1.15, 1.45, y) * (1.0 - smooth(0.08, 0.18, np.abs(pm[:, :, 0])))
        bl = np.maximum(bl, front * smooth(0.5, 0.65, fbm(pm, 0.07, rng, 2)) * 0.85)
        for x0, y1, w_, a_ in ((-0.045, 1.12, 0.02, 0.9), (0.035, 0.98, 0.014, 0.75), (0.085, 1.22, 0.017, 0.85)):
            bl = np.maximum(bl, streak(pm, (x0, 1.4, 0.13), (x0 * 1.2 + 0.01, y1, 0.14), w_)
                            * a_ * smooth(0.25, 0.5, fbm(pm, 0.02, rng, 2)))
        fresh = smooth(0.4, 0.6, fbm(pm, 0.05, rng))
        img = mix(img, (0.34, 0.03, 0.03), bl * fresh * 0.95 * keep * mask)
        img = mix(img, (0.17, 0.05, 0.03), bl * (1 - fresh) * 0.95 * keep * mask)
        # revor: hud syns igenom (målad), med mörk kant
        for c, r in (((0.15, 0.48, 0.07), 0.04), ((-0.2, 1.22, 0.05), 0.035), ((0.0, 1.0, 0.13), 0.03),
                     ((-0.12, 0.7, 0.08), 0.035), ((0.21, 1.3, -0.02), 0.03), ((-0.05, 1.15, -0.1), 0.04)):
            rag = blob(pm, c, r * (0.8 + 0.4 * fbm(pm, 0.03, rng, 2)), 0.2)
            edge = blob(pm, c, r * 1.25, 0.3)
            img = mix(img, (0.12, 0.1, 0.09), edge * 0.8)
            img = mix(img, (0.64, 0.64, 0.58), rag)
    return np.clip(img, 0, 1)


def paint_teeth(z, mesh: Mesh):
    """Gula, fläckiga tänder med blod i tandköttet: syns när käken gapar."""
    rng = np.random.default_rng(77)
    img = load_tex(z, f"teeth/{TEETH}/teeth.png", 512)
    pm, mask = posmap(mesh, 512)
    lum = img @ v3((0.3, 0.59, 0.11))
    img = np.clip(lum[..., None] * v3((0.92, 0.82, 0.58)), 0, 1)
    img *= (0.75 + 0.3 * fbm(pm, 0.01, rng))[..., None]
    gum = smooth(0.55, 0.7, fbm(pm, 0.012, rng))
    img = mix(img, (0.42, 0.05, 0.05), gum * 0.8)
    return np.clip(img, 0, 1)


def paint_hair(z, member, size):
    """Håret (med alfa): blekt, grått, tovigt."""
    rgba = np.asarray(Image.open(io.BytesIO(z.read(member))).convert("RGBA").resize((size, size), Image.LANCZOS), dtype=np.float64) / 255.0
    rgb = rgba[..., :3]
    lum = rgb @ v3((0.3, 0.59, 0.11))
    rgb = rgb * 0.7 + lum[..., None] * 0.2 + v3((0.42, 0.4, 0.38)) * 0.1
    rgba[..., :3] = np.clip(rgb, 0, 1)
    return rgba


def save_png(arr, path):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path, "PNG", optimize=True)


def save_jpg(arr, path, q=86):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path, "JPEG", quality=q, optimize=True)


# --- utdata --------------------------------------------------------------------------------------------------------

class Pack:
    def __init__(self):
        self.data = bytearray()
        self.arrays = {}

    def add(self, name, arr, typ):
        a = np.ascontiguousarray(arr).astype({"f32": "<f4", "u16": "<u2", "u32": "<u4", "u8": "u1"}[typ])
        while len(self.data) % 4:
            self.data.append(0)
        self.arrays[name] = {"type": typ, "offset": len(self.data), "count": int(a.size)}
        self.data += a.tobytes()

    def write(self, path, header):
        header = dict(header, arrays=self.arrays)
        js = json.dumps(header, ensure_ascii=False, sort_keys=True).encode()
        zd = zlib.compress(bytes(self.data), 9)
        with open(path, "wb") as f:
            f.write(b"WSMB" + struct.pack("<II", 1, len(js)) + js + struct.pack("<II", len(zd), len(self.data)) + zd)


def add_surface(pk, prefix, mesh: Mesh, rest, rot, tris=None, push=0.0, W=None):
    P, N = mesh.P, mesh.N
    if push:
        P = P + N * push
    if W is None:
        W = weights(P)
    Pr, Nr = retarget(P, N, W, rest, rot)
    bones, wq = top4(W)
    t = mesh.tris if tris is None else tris
    t = t[:, [0, 2, 1]]          # Godot: medurs är framsida
    pk.add(prefix + "pos", Pr, "f32")
    pk.add(prefix + "nrm", Nr, "f32")
    pk.add(prefix + "uv", mesh.uv, "f32")
    pk.add(prefix + "bones", bones, "u8")
    pk.add(prefix + "weights", wq, "u8")
    pk.add(prefix + "idx", t, "u16" if len(P) < 65536 else "u32")
    return Pr


TEETH_LIFT = 0.008  # tandraderna satt ca 1 cm under läpparnas springa (överkäkens framtänder bakom underläppen)


def teeth_weights(teeth: Mesh):
    """Tändernas leder: varje tand hel till huvudet (överkäken) eller käken (underkäken), inte genom munnens
    skiljelinje (31/12: nästan alla tänder följde käken och toppen satt kvar: de sträcktes till plankor när den
    gapade). Tänderna parvis (över/under på samma plats): den högre är överkäkens. Tandköttet (en del för båda
    raderna) per hörn efter bettlinjen mellan paren."""
    P = teeth.P
    W = weights(P)
    par = np.arange(len(teeth.V))

    def find(a):
        while par[a] != a:
            par[a] = par[par[a]]
            a = par[a]
        return a
    for tri in teeth.vi[teeth.tris]:
        for u, v in ((tri[0], tri[1]), (tri[1], tri[2])):
            ru, rv = find(u), find(v)
            if ru != rv:
                par[ru] = rv
    _, first = np.unique(np.round(teeth.V, 6), axis=0, return_inverse=True)
    seen = {}
    for i, k in enumerate(first.ravel()):
        if k in seen:
            ru, rv = find(i), find(seen[k])
            if ru != rv:
                par[ru] = rv
        else:
            seen[k] = i
    root = np.array([find(i) for i in range(len(teeth.V))])
    comps = {r: np.where(root == r)[0] for r in np.unique(root)}
    big = max(comps, key=lambda r: len(comps[r]))
    teeth_c = {r: teeth.V[ix].mean(axis=0) for r, ix in comps.items() if r != big}
    upper, mids = set(), []
    for r, c in teeth_c.items():
        o = min((q for q in teeth_c if q != r), key=lambda q: np.hypot(*(teeth_c[q][[0, 2]] - c[[0, 2]])))
        if c[1] > teeth_c[o][1]:
            upper.add(r)
        mids.append(((c[1] + teeth_c[o][1]) * 0.5, c[2]))
    mids = np.array(mids)
    b, a = np.polyfit(mids[:, 1], mids[:, 0], 1)  # bettlinjen y = a + b z
    jaw_v = np.zeros(len(teeth.V))
    for r, ix in comps.items():
        if r == big:
            jaw_v[ix] = (teeth.V[ix, 1] < a + b * teeth.V[ix, 2]).astype(float)
        else:
            jaw_v[ix] = 0.0 if r in upper else 1.0
    jw = jaw_v[teeth.vi]
    hj, jj = J["head"], J["jaw"]
    W[:] = 0.0
    W[:, hj] = 1.0 - jw
    W[:, jj] = jw
    return W


def mouth_slit(body: Mesh):
    """Trianglarna som korsar munspringan (läpparnas insidor sitter ihop i proxymeshen): de tas bort så att läpparna
    går isär när käken gapar, i stället för att sträckas till ett hudskynke. Ger en mask över trianglarna (True =
    behåll)."""
    W = weights(body.P)[:, J["jaw"]]
    t = body.tris
    w = W[t]
    c = body.P[t].mean(axis=1)
    seam = MOUTH_Y + (MOUTH_Z - c[:, 2]) * (MH["jaw"][1] - MOUTH_Y) / (MOUTH_Z - MH["jaw"][2])
    cross = (w.max(axis=1) > 0.5) & (w.min(axis=1) < 0.5)
    near = (np.abs(c[:, 0]) < 0.032) & (c[:, 2] > 0.1) & (np.abs(c[:, 1] - seam) < 0.02)
    return ~(cross & near)


def covered(body: Mesh, cloth_meshes, thr=0.035, erode=2):
    """Kroppens trianglar som ligger helt under kläderna (göms, annars sticker huden igenom)."""
    BP, BN = body.V, body.VN
    cov = np.zeros(len(BP), dtype=bool)
    for cm in cloth_meshes:
        C = cm.V
        for i in range(0, len(BP), 1500):
            p = BP[i:i + 1500]
            d2 = ((p[:, None, :] - C[None, :, :]) ** 2).sum(axis=2)
            j = d2.argmin(axis=1)
            near = np.sqrt(d2[np.arange(len(p)), j]) < thr
            out = ((C[j] - p) * BN[i:i + 1500]).sum(axis=1) > -0.004
            cov[i:i + 1500] |= near & out
    # halsen och bröstets översta del syns i öppna kragar: göms aldrig
    cov &= ~((BP[:, 1] > 1.3) & (np.abs(BP[:, 0]) < 0.13) & (BP[:, 2] > -0.02))
    # krymp täckningen vid kanterna (ärmslut, krage) så att inga hål syns
    t = body.tris
    vt = body.vi[t]
    for _ in range(erode):
        bad = ~cov[vt].all(axis=1) & cov[vt].any(axis=1)
        for c in range(3):
            cov[vt[bad, c]] = False
    keep = ~cov[vt].all(axis=1)
    return keep


def use_profile(key):
    """Byter kropp: proxymesh, hud, storlek (globalerna som Mesh, målningen och lederna läser)."""
    global BODY, SKIN, K, SCALE
    pr = PROFILES[key]
    BODY, SKIN, K, SCALE = pr["body"], pr["skin"], pr["k"], pr["scale"]


def build(zpath, check_only=False):
    z = zipfile.ZipFile(zpath)
    if check_only:
        use_profile("m")
        rest, rot = rest_pose()
        return Mesh(z.read(BODY).decode()), rest, rot
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        if f.endswith((".bin", ".jpg", ".png")):
            os.remove(os.path.join(OUT, f))
    with open(os.path.join(OUT, ".gdignore"), "w") as f:
        f.write("")
    save_png(paint_hair(z, f"eyebrows/{BROWS}/{BROWS}.png", 256), os.path.join(OUT, "brows.png"))
    teeth_done = False
    for key in sorted({m[0] for m in MODELS.values()}):
        use_profile(key)
        bfile = PROFILES[key]["file"]
        rest, rot = rest_pose()
        body = Mesh(z.read(BODY).decode())
        header_joints = {n: [round(float(c), 5) for c in rest[n]] for n in JOINTS}
        pk = Pack()
        add_surface(pk, "", body, rest, rot)
        pk.write(os.path.join(OUT, bfile + ".bin"), {"version": 1, "joints": header_joints, "joint_order": JOINTS,
                                                    "source": BODY + " (MakeHuman, CC0)"})
        raw_body = np.array([[float(x) for x in ln.split()[1:4]] for ln in z.read(BODY).decode().splitlines() if ln.startswith("v ")])
        base = shaped_base(load_base(BASE), z.read(BODY.replace(".obj", ".proxy")).decode(), raw_body)

        def fitted(path):
            return Mesh(z.read(path + ".obj").decode(), body.floor, fit_mhclo(z.read(path + ".mhclo").decode(), base))

        slit = mouth_slit(body)
        teeth = fitted(f"teeth/{TEETH}/{TEETH}")
        teeth.V[:, 1] += TEETH_LIFT
        teeth_w = teeth_weights(teeth)
        if not teeth_done:
            save_jpg(paint_teeth(z, teeth), os.path.join(OUT, "teeth.jpg"))
            teeth_done = True
        bm = fitted(f"eyebrows/{BROWS}/{BROWS}")
        for name, (sex, cl, sh, lift, hn, dmg, doc) in MODELS.items():
            if sex != key:
                continue
            cm = fitted(f"clothes/{cl}/{cl}")
            sm = fitted(f"clothes/{sh}/{sh}")
            hm = fitted(f"hair/{hn}/{hn}")
            keep = covered(body, [cm, sm]) & slit
            pk = Pack()
            pk.add("skin_idx", body.tris[keep][:, [0, 2, 1]], "u16")
            add_surface(pk, "cloth_", cm, rest, rot, push=0.002)
            add_surface(pk, "shoes_", sm, rest, rot, push=0.001)
            add_surface(pk, "hair_", hm, rest, rot)
            add_surface(pk, "brows_", bm, rest, rot)
            add_surface(pk, "teeth_", teeth, rest, rot, W=teeth_w)

            def surf(nm, pre, tex, alpha=False):
                d = {"name": nm, "pos": pre + "pos", "nrm": pre + "nrm", "uv": pre + "uv", "bones": pre + "bones",
                     "weights": pre + "weights", "idx": pre + "idx", "tex": tex}
                if alpha:
                    d["alpha"] = True
                return d
            surfaces = [dict(surf("skin", "body:", "skin_" + name + ".jpg"), idx="skin_idx"),
                        surf("cloth", "cloth_", name + ".jpg"), surf("shoes", "shoes_", name + "_shoes.jpg"),
                        surf("hair", "hair_", "hair_" + hn + ".png", True), surf("brows", "brows_", "brows.png", True),
                        surf("teeth", "teeth_", "teeth.jpg")]
            hp = os.path.join(OUT, "hair_" + hn + ".png")
            if not os.path.exists(hp):
                save_png(paint_hair(z, f"hair/{hn}/{hn}_diffuse.png", 512), hp)
            pk.write(os.path.join(OUT, name + ".bin"), {"version": 1, "outfit": name, "body": bfile, "doc": doc,
                                                       "surfaces": surfaces,
                                                       "source": f"{BODY}, clothes/{cl}, clothes/{sh}, hair/{hn} (MakeHuman, CC0)"})
            save_jpg(paint_skin(z, body, dmg, hash_seed(name)), os.path.join(OUT, "skin_" + name + ".jpg"), 82)
            save_jpg(paint_cloth(z, cm, f"clothes/{cl}/{cl}_diffuse.png", lift, TEX, hash_seed(name)), os.path.join(OUT, name + ".jpg"))
            save_jpg(paint_cloth(z, sm, f"clothes/{sh}/{sh}_diffuse.png", 0.0, 512, hash_seed(name) + 1, shoes=True),
                     os.path.join(OUT, name + "_shoes.jpg"))
            print(f"{name} ({key}, {dmg}): kroppens trianglar {int(keep.sum())}/{len(keep)}, kläder {len(cm.uv)} hörn")
    with open(os.path.join(OUT, "LICENS.md"), "w") as f:
        f.write("# Zombiens kroppar\n\nGenererade av `tools/mk_body.py` ur MakeHumans systemtillgångar "
                "(makehuman_system_assets_cc0.zip), släppta som CC0 i september 2020 av Data Collection AB, "
                "Joel Palmius och Jonas Hauquier. Se ADR 0008.\n\n"
                + "".join(f"- kropp {k}: `{v['body']}`, hud `{v['skin']}` (målad om som zombie)\n" for k, v in PROFILES.items())
                + f"- basmesh (kläderna passas mot den): MPFB `data/3dobjs/base.obj` (hm08, CC0)\n"
                f"- ögonbryn: `eyebrows/{BROWS}`; tänder: `teeth/{TEETH}`\n"
                + "".join(f"- {n}: `clothes/{c}`, `clothes/{sh}`, `hair/{h}` ({d})\n"
                          for n, (_s, c, sh, _l, h, _d, d) in MODELS.items()))
    total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT))
    print(f"skrev {OUT}: {total / 1e6:.2f} MB")


def hash_seed(s):
    return sum((i + 1) * ord(c) for i, c in enumerate(s))


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--zip", default=ZIP)
    ap.add_argument("--check", action="store_true", help="bara vikterna: varje hörn har vikt 1, lederna stämmer")
    a = ap.parse_args()
    if not os.path.exists(a.zip):
        print(f"hittar inte {a.zip}", file=sys.stderr)
        return 1
    if a.check:
        body, rest, rot = build(a.zip, True)
        W = weights(body.V)
        dom = W.argmax(axis=1)
        for n in JOINTS:
            print(f"{n:11s} {int((dom == J[n]).sum()):5d} hörn, viloläge {np.round(rest[n], 3)}")
        return 0
    build(a.zip)
    return 0


if __name__ == "__main__":
    sys.exit(main())
