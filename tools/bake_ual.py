#!/usr/bin/env python3
"""Bakar rörelseklipp ur Quaternius Universal Animation Library (CC0, ADR 0010) till zombiens rigg.

Läser glb-filerna (UAL1 och UAL2, Standard) och skriver content/kinds/zombie/anim/clips.json: per klipp och bildruta
(30/s) bålens läge (skillnaden mot vilan, i bålhöjder), vridningen (skillnaden mot vilan, kvaternion i karaktärens rum)
för bål, bröst, nacke och huvud, och riktningarna (enhetsvektorer) för överarm, underarm, hand, lår, smalben och fot.
Karaktärens rum: y upp, framåt +z, vänster +x (som riggen). Riggen räknar fram sina leder ur detta, så klippen passar
alla kroppar. Deterministiskt.

Kör: python3 tools/bake_ual.py <UAL1.glb> <UAL2.glb>
     (UAL1: "Animation Library[Standard]/Godot/AnimationLibrary_Godot_Standard.glb",
      UAL2: "Universal Animation Library 2 [Standard]/Unreal-Godot/UAL2_Standard.glb")
"""
import json
import os
import struct
import sys

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "content", "kinds", "zombie", "anim", "clips.json")
FPS = 30

# källans ben för riggens delar (UAL2: Unreal-namn, UAL1: Rigify)
BONES = {
    "ual2": {"pelvis": "pelvis", "chest": "spine_03", "neck": "neck_01", "head": "Head",
             "l_upper": "upperarm_l", "l_fore": "lowerarm_l", "l_hand": "hand_l", "l_fing": "middle_01_l",
             "r_upper": "upperarm_r", "r_fore": "lowerarm_r", "r_hand": "hand_r", "r_fing": "middle_01_r",
             "l_thigh": "thigh_l", "l_calf": "calf_l", "l_foot": "foot_l", "l_ball": "ball_l",
             "r_thigh": "thigh_r", "r_calf": "calf_r", "r_foot": "foot_r", "r_ball": "ball_r"},
    "ual1": {"pelvis": "DEF-hips", "chest": "DEF-spine.003", "neck": "DEF-neck", "head": "DEF-head",
             "l_upper": "DEF-upper_arm.L", "l_fore": "DEF-forearm.L", "l_hand": "DEF-hand.L", "l_fing": "DEF-f_middle.01.L",
             "r_upper": "DEF-upper_arm.R", "r_fore": "DEF-forearm.R", "r_hand": "DEF-hand.R", "r_fing": "DEF-f_middle.01.R",
             "l_thigh": "DEF-thigh.L", "l_calf": "DEF-shin.L", "l_foot": "DEF-foot.L", "l_ball": "DEF-toe.L",
             "r_thigh": "DEF-thigh.R", "r_calf": "DEF-shin.R", "r_foot": "DEF-foot.R", "r_ball": "DEF-toe.R"},
}
# segmenten: namn -> (från, till)
SEGS = {"l_upper": ("l_upper", "l_fore"), "l_fore": ("l_fore", "l_hand"), "l_hand": ("l_hand", "l_fing"),
        "r_upper": ("r_upper", "r_fore"), "r_fore": ("r_fore", "r_hand"), "r_hand": ("r_hand", "r_fing"),
        "l_thigh": ("l_thigh", "l_calf"), "l_shin": ("l_calf", "l_foot"), "l_foot": ("l_foot", "l_ball"),
        "r_thigh": ("r_thigh", "r_calf"), "r_shin": ("r_calf", "r_foot"), "r_foot": ("r_foot", "r_ball")}
ROTS = ["pelvis", "chest", "neck", "head"]
# spelets klipp: namn -> (källa, källans klipp, slinga)
CLIPS = {
    "idle": ("ual2", "Zombie_Idle_Loop", True),
    "walk": ("ual2", "Zombie_Walk_Fwd_Loop", True),
    "scratch": ("ual2", "Zombie_Scratch", True),
    "rise": ("ual2", "LayToIdle", False),
    "knock": ("ual2", "Hit_Knockback", False),
    "run": ("ual1", "Sprint_Loop", True),
    "jog": ("ual1", "Jog_Fwd_Loop", True),
    "crouch": ("ual1", "Crouch_Idle_Loop", True),
    "hit_chest": ("ual1", "Hit_Chest", False),
    "hit_head": ("ual1", "Hit_Head", False),
}


# andelen av gångcykeln en fot står i marken (gång ~0,6, lopp ~0,35)
LOCO = {"walk", "run", "jog"} # klipp som går framåt (får en fart över marken)


def load_glb(path):
    b = open(path, "rb").read()
    assert b[:4] == b"glTF", path
    off = 12
    js, binc = None, None
    while off < len(b):
        ln, kind = struct.unpack("<II", b[off:off + 8])
        chunk = b[off + 8:off + 8 + ln]
        if kind == 0x4E4F534A:
            js = json.loads(chunk)
        elif kind == 0x004E4942:
            binc = chunk
        off += 8 + ln
    return js, binc


def accessor(g, binc, i):
    a = g["accessors"][i]
    bv = g["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    ct = {5126: np.float32, 5123: np.uint16, 5122: np.int16, 5121: np.uint8, 5120: np.int8}[a["componentType"]]
    size = np.dtype(ct).itemsize * n
    stride = bv.get("byteStride", size)
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    count = a["count"]
    raw = np.frombuffer(binc, dtype=np.uint8, count=stride * (count - 1) + size, offset=start)
    out = np.stack([np.frombuffer(raw[k * stride:k * stride + size].tobytes(), dtype=ct) for k in range(count)])
    out = out.astype(np.float64)
    if a.get("normalized"):
        out /= {np.int16: 32767.0, np.uint16: 65535.0, np.int8: 127.0, np.uint8: 255.0}[ct]
    return out.reshape(count, n)


def quat_mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def mat_quat(m):
    t = m[0, 0] + m[1, 1] + m[2, 2]
    if t > 0:
        s = np.sqrt(t + 1.0) * 2
        q = [(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, 0.25 * s]
    elif m[0, 0] > m[1, 1] and m[0, 0] > m[2, 2]:
        s = np.sqrt(1.0 + m[0, 0] - m[1, 1] - m[2, 2]) * 2
        q = [0.25 * s, (m[0, 1] + m[1, 0]) / s, (m[0, 2] + m[2, 0]) / s, (m[2, 1] - m[1, 2]) / s]
    elif m[1, 1] > m[2, 2]:
        s = np.sqrt(1.0 + m[1, 1] - m[0, 0] - m[2, 2]) * 2
        q = [(m[0, 1] + m[1, 0]) / s, 0.25 * s, (m[1, 2] + m[2, 1]) / s, (m[0, 2] - m[2, 0]) / s]
    else:
        s = np.sqrt(1.0 + m[2, 2] - m[0, 0] - m[1, 1]) * 2
        q = [(m[0, 2] + m[2, 0]) / s, (m[1, 2] + m[2, 1]) / s, 0.25 * s, (m[1, 0] - m[0, 1]) / s]
    q = np.array(q)
    q /= np.linalg.norm(q)
    return q if q[3] >= 0 else -q


def trs(t, r, s):
    m = np.eye(4)
    m[:3, :3] = quat_mat(r) * np.array(s)[None, :]
    m[:3, 3] = t
    return m


class Src:
    def __init__(self, path, names):
        self.g, self.bin = load_glb(path)
        g = self.g
        self.nodes = g["nodes"]
        self.parent = {}
        for i, n in enumerate(self.nodes):
            for c in n.get("children", []):
                self.parent[c] = i
        self.by_name = {n.get("name"): i for i, n in enumerate(self.nodes)}
        self.idx = {k: self.by_name[v] for k, v in names.items()}
        self.anims = {a["name"]: a for a in g["animations"]}

    def rest_local(self):
        out = []
        for n in self.nodes:
            if "matrix" in n:
                out.append(np.array(n["matrix"]).reshape(4, 4).T)
            else:
                out.append(trs(n.get("translation", [0, 0, 0]), n.get("rotation", [0, 0, 0, 1]), n.get("scale", [1, 1, 1])))
        return out

    def sample(self, name, fps):
        a = self.anims[name]
        ch = []
        dur = 0.0
        for c in a["channels"]:
            s = a["samplers"][c["sampler"]]
            t = accessor(self.g, self.bin, s["input"])[:, 0]
            v = accessor(self.g, self.bin, s["output"])
            ch.append((c["target"]["node"], c["target"]["path"], t, v, s.get("interpolation", "LINEAR")))
            dur = max(dur, float(t[-1]))
        n = max(2, int(round(dur * fps)))
        return ch, dur, n

    def globals_at(self, ch, time):
        loc = {}
        for i, n in enumerate(self.nodes):
            loc[i] = [list(n.get("translation", [0, 0, 0])), list(n.get("rotation", [0, 0, 0, 1])), list(n.get("scale", [1, 1, 1]))]
        for node, path, t, v, interp in ch:
            k = int(np.searchsorted(t, time, side="right") - 1)
            k = min(max(k, 0), len(t) - 1)
            if k + 1 < len(t) and interp != "STEP":
                f = (time - t[k]) / max(t[k + 1] - t[k], 1e-9)
                a, b = v[k], v[k + 1]
                if path == "rotation":
                    if np.dot(a, b) < 0:
                        b = -b
                    val = a * (1 - f) + b * f
                    val = val / np.linalg.norm(val)
                else:
                    val = a * (1 - f) + b * f
            else:
                val = v[k]
            j = {"translation": 0, "rotation": 1, "scale": 2}.get(path)
            if j is not None:
                loc[node][j] = list(val)
        return self._compose({i: trs(*loc[i]) for i in loc})

    def rest_globals(self):
        rl = self.rest_local()
        return self._compose({i: rl[i] for i in range(len(rl))})

    def _compose(self, loc):
        glob = {}

        def gx(i):
            if i in glob:
                return glob[i]
            m = loc[i] if i not in self.parent else gx(self.parent[i]) @ loc[i]
            glob[i] = m
            return m
        for i in range(len(self.nodes)):
            gx(i)
        return glob


def char_frame(src, glob):
    p = lambda k: glob[src.idx[k]][:3, 3]
    up = p("neck") - p("pelvis")
    up /= np.linalg.norm(up)
    left = p("l_upper") - p("r_upper")
    left -= up * np.dot(left, up)
    left /= np.linalg.norm(left)
    fwd = np.cross(left, up)
    R0 = np.stack([left, up, fwd])  # källans världsvektor -> karaktärens (x vänster, y upp, z fram)
    ground = min(p("l_foot")[1 if abs(up[1]) > 0.5 else 2], p("r_foot")[1 if abs(up[1]) > 0.5 else 2])
    hp = float(np.dot(p("pelvis"), up) - np.dot(min((p("l_foot"), p("r_foot")), key=lambda v: np.dot(v, up)), up))
    return R0, hp


def rot3(m):
    r = m[:3, :3].copy()
    for k in range(3):
        r[:, k] /= np.linalg.norm(r[:, k])
    return r


def bake(src, clip, loop, loco):
    rest = src.rest_globals()
    R0, hp = char_frame(src, rest)
    ch, dur, n = src.sample(clip, FPS)
    frames = []
    pel0 = rest[src.idx["pelvis"]][:3, 3]
    rrest = {k: rot3(rest[src.idx[k]]) for k in ROTS}
    pts = []
    for f in range(n if loop else n + 1):
        t = min(dur, f / FPS)
        g = src.globals_at(ch, t)
        P = lambda k: R0 @ g[src.idx[k]][:3, 3]
        fr = {"p": list((R0 @ (g[src.idx["pelvis"]][:3, 3] - pel0)) / hp)}
        for k in ROTS:
            d = rot3(g[src.idx[k]]) @ rrest[k].T
            fr[k] = list(mat_quat(R0 @ d @ R0.T))
        for s, (a, b) in SEGS.items():
            v = P(b) - P(a)
            fr[s] = list(v / max(np.linalg.norm(v), 1e-9))
        pts.append((P("l_foot"), P("r_foot")))
        frames.append(fr)
    if loop:
        # i stället för fart framåt: ingen drift i bålens läge (slingan börjar och slutar på samma ställe)
        p = np.array([fr["p"] for fr in frames])
        drift = (p[-1] - p[0]) * np.linspace(0, 1, len(frames))[:, None]
        drift[:, 1] = 0.0
        p = p - drift
        p[:, 0] -= p[:, 0].mean()
        p[:, 2] -= p[:, 2].mean()
        for fr, q in zip(frames, p):
            fr["p"] = list(q)
    # fart över marken: foten som står i marken glider bakåt med kroppens fart. Den farten mäts där foten står (inom
    # 3 % av bålhöjden från sin lägsta punkt, två bilder i rad), medianen av båda fötterna, i benlängder (lår och
    # smalben) per sekund: stegen är benens vinklar, och riggen har andra mått (dess bålhöjd räknas till golvet,
    # källans till fotleden). (1/1: förut stegets hela längd delat med en uppskattad andel av cykeln i marken, i
    # bålhöjder: loppet spelades för fort för farten och fötterna gled bakåt i rusningen)
    speed = 0.0
    if loop and loco and len(frames) > 2:
        vs = []
        for side in (0, 1):
            y = np.array([pp[side][1] for pp in pts])
            z = np.array([pp[side][2] for pp in pts])
            on = y <= y.min() + 0.03 * hp
            dz = -(np.roll(z, -1) - z) * FPS # (slingan: sista bilden följs av den första)
            vs.extend(dz[on & np.roll(on, -1)])
        leg = float(np.linalg.norm(rest[src.idx["l_calf"]][:3, 3] - rest[src.idx["l_thigh"]][:3, 3])
                    + np.linalg.norm(rest[src.idx["l_foot"]][:3, 3] - rest[src.idx["l_calf"]][:3, 3]))
        if vs and leg > 1e-6:
            speed = float(np.median(vs)) / leg
    rnd = lambda v: [round(float(x), 4) for x in v]
    # källans vila (händernas och fötternas riktning när riggen inte har någon egen led att mäta mot)
    rest_d = {}
    for sg in ("l_hand", "r_hand", "l_foot", "r_foot"):
        a, b = SEGS[sg]
        v = R0 @ (rest[src.idx[b]][:3, 3] - rest[src.idx[a]][:3, 3])
        rest_d[sg] = rnd(v / max(np.linalg.norm(v), 1e-9))
    return {"dur": round(dur, 4), "loop": loop, "speed_leg": round(speed, 4), "rest": rest_d,
            "frames": [{k: rnd(v) for k, v in fr.items()} for fr in frames]}


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    srcs = {"ual1": Src(sys.argv[1], BONES["ual1"]), "ual2": Src(sys.argv[2], BONES["ual2"])}
    out = {"source": "Quaternius Universal Animation Library 1+2 (CC0 1.0), tools/bake_ual.py", "fps": FPS,
           "segments": list(SEGS), "rotations": ROTS, "clips": {}}
    for name, (s, clip, loop) in CLIPS.items():
        out["clips"][name] = bake(srcs[s], clip, loop, name in LOCO)
        c = out["clips"][name]
        print(f"{name}: {clip} {c['dur']:.2f} s, {len(c['frames'])} bilder, fart {c['speed_leg']:.2f} benlängder/s")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        json.dump(out, f, separators=(",", ":"))
    print("skrev", OUT, os.path.getsize(OUT) // 1024, "kB")


if __name__ == "__main__":
    main()
