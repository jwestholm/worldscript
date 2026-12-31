#!/usr/bin/env python3
"""Skyttens lutning från en Kinect (Xbox 360, libfreenect): -1 (vänster) till 1 (höger), för värdprotokollets LEAN.

Djupbilden jämförs med en tom bana (bakgrunden, sparad med --calibrate): det som är närmare än bakgrunden är
skytten. Huvudets och axlarnas sidoläge (översta delen av skytten) mäts i meter mot där det var när skytten
ställde sig (de första ~1,5 s); +-0,22 m är full lutning. Att kliva åt sidan räknas också (huvudet flyttar sig).
Ställningsläget (mode="position"): var man står mot en fast mittlinje (center_m, meter i sidled från Kinectens
mittlinje), t.ex. till höger eller vänster i en dörröppning: +-0,12 m ingenting, 0,35 m fullt.
Dörrläget (mode="door") kräver en kalibrering med tom öppning och Kinect i sitt fasta läge.
Karmarna hittas som två djupsteg på minst 25 cm i bildens mittband. Vid behov anges door_edges_px=(vänster, höger),
i bildpunkter från vänster i den ospegelvända 640x480-bilden, med höger kant exkluderad.
Öppningen ger mittlinjen. Synlig kroppsmassa anger ställningen och överkroppens förskjutning
mot karmen förstärker lutningen. Karmkontakt håller kvar sidan vid delvis skymd kropp.
Vid helt skymd kropp hålls senaste värdet i högst 0,30 s efter karmkontakt.
En synlig arm rakt ut åt sidan (handen minst 0,55 m från huvudets sidoläge) väljer det hållet.
.hand_up: en hand uppsträckt över huvudet (skyttens översta punkt minst 0,18 m över sin vanliga höjd i 0,4 s).

    python3 kinect_lean.py --calibrate      banan tom: spara bakgrunden (~/.cache/worldscript/kinect_bg.npy)
    python3 kinect_lean.py --print          skriv lutningen löpande (prova att luta dig)
    python3 kinect_lean.py --png fil.png    spara djupbilden med skytten markerad
    --mirror                                Kinect står framför skytten och tittar mot den (spegelvänt)
    --position                              ställningsläget (var man står, inte hur man lutar)
    --door --calibrate                      spara tom dörr och visa karmarnas bildkolumner
    --door --print                          prova mitt, lutning och steg bakom båda karmarna
    --door-edges V H                        ange karmarna manuellt i dörrläget
    --bg fil.npy                            välj fil för både kalibrering och läsning

I adaptern: KinectLean(mirror=...).start(); .value är senaste lutningen eller None (ingen skytt, ingen Kinect).
Kräver libfreenect (libfreenect_sync.so) och numpy; utan dem är .value alltid None.
"""
from __future__ import annotations

import argparse
import ctypes
import os
import sys
import threading
import time

try:
    import numpy as np
except ImportError:  # pragma: no cover
    np = None

BG_PATH = os.path.expanduser("~/.cache/worldscript/kinect_bg.npy")
FX = 594.0  # djupkamerans brännvidd i bildpunkter (640x480)
STEP = 4    # var 4:e bildpunkt (160x120)
FULL_M = 0.22
DEAD_M = 0.03
POS_FULL_M = 0.35
POS_DEAD_M = 0.12
ARM_M = 0.55
HAND_UP_M = 0.18   # Kinecten ser sällan mer än ~0,2 m över huvudet på 2 m håll
HAND_UP_S = 0.4
DOOR_MIN_COLS = 12  # 48 bildpunkter i ursprungsbilden
DOOR_EDGE_MM = 250
DOOR_ENTER = 0.26   # andel av öppningens halva bredd
DOOR_RELEASE = 0.14
DOOR_FULL = 0.70
DOOR_OCCLUSION_S = 0.30


def top_y(mask, d):
    """Skyttens översta punkt i meter (uppåt positivt, mot djupkamerans mittlinje), None om ingen skytt syns."""
    rows = np.where(mask.any(axis=1))[0]
    if len(rows) < 25:
        return None
    top = rows[0]
    band = mask[top: top + 3]
    ys, xs = np.nonzero(band)
    z = float(np.median(d[top: top + 3][ys, xs])) / 1000.0
    return -((top + 1) * STEP - 239.5) * z / FX


def _lib():
    for name in ("libfreenect_sync.so.0.5", "libfreenect_sync.so"):
        try:
            lib = ctypes.CDLL(name)
            lib.freenect_sync_get_depth.argtypes = [ctypes.POINTER(ctypes.c_void_p), ctypes.POINTER(ctypes.c_uint32),
                                                    ctypes.c_int, ctypes.c_int]
            return lib
        except OSError:
            continue
    return None


def grab(lib):
    """En djupbild i millimeter (480x640 uint16), None om Kinect inte svarar."""
    ptr = ctypes.c_void_p()
    ts = ctypes.c_uint32()
    if lib.freenect_sync_get_depth(ctypes.byref(ptr), ctypes.byref(ts), 0, 5) != 0:  # 5 = FREENECT_DEPTH_MM
        return None
    return np.ctypeslib.as_array(ctypes.cast(ptr, ctypes.POINTER(ctypes.c_uint16)), shape=(480, 640)).copy()


def person_mask(d, bg):
    """Skytten: giltiga punkter 0,5-4,5 m som är minst 15 cm närmare än bakgrunden (eller där bakgrunden saknas)."""
    d = d[::STEP, ::STEP].astype(np.int32)
    ok = (d > 500) & (d < 4500)
    if bg is not None:
        b = bg[::STEP, ::STEP].astype(np.int32)
        ok &= (b == 0) | (b - d > 150)
    # brus bort: en punkt räknas om minst 3 av grannarna också är med
    n = np.zeros_like(d)
    m = ok.astype(np.int32)
    n[1:-1, 1:-1] = (m[:-2, 1:-1] + m[2:, 1:-1] + m[1:-1, :-2] + m[1:-1, 2:])
    return ok & (n >= 3), d


def head_x(mask, d):
    """Huvudets och axlarnas sidoläge i meter (översta femtedelen av skytten), None om ingen skytt syns."""
    if mask.sum() < 120:
        return None
    rows = np.where(mask.any(axis=1))[0]
    top, bottom = rows[0], rows[-1]
    if bottom - top < 25:  # för liten (inte en människa)
        return None
    band = mask[top: top + max(4, (bottom - top) // 5)]
    ys, xs = np.nonzero(band)
    z = d[top: top + band.shape[0]][ys, xs] / 1000.0
    cols = xs * STEP + STEP / 2
    return float(np.median((cols - 319.5) * z / FX))


def arm_side(mask, d, hx):
    """-1/1 när en arm sträcks rakt ut åt det hållet (axel- till midjehöjd), annars 0."""
    rows = np.where(mask.any(axis=1))[0]
    if hx is None or len(rows) < 25:
        return 0
    top, bottom = rows[0], rows[-1]
    a, b = top + (bottom - top) * 15 // 100, top + (bottom - top) * 55 // 100
    ys, xs = np.nonzero(mask[a:b])
    if len(xs) < 40:
        return 0
    z = d[a:b][ys, xs] / 1000.0
    xm = (xs * STEP + STEP / 2 - 319.5) * z / FX
    lo, hi = np.percentile(xm, 1), np.percentile(xm, 99)
    if hi - hx > ARM_M and hx - lo < ARM_M:
        return 1
    if hx - lo > ARM_M and hi - hx < ARM_M:
        return -1
    return 0


def door_bounds(bg, edges_px=None):
    """Öppningens kolumnintervall (vänster inklusive, höger exklusive) i den nedsamplade bilden."""
    if bg is None or bg.shape != (480, 640):
        raise ValueError('dörrläget kräver en kalibrerad tom dörr (480x640)')
    if edges_px is not None:
        left, right = edges_px
        if not (isinstance(left, int) and isinstance(right, int) and 0 <= left < right <= 640):
            raise ValueError('ange dörrkanterna som två heltal: 0 <= vänster < höger <= 640')
        left, right = (left + STEP - 1) // STEP, (right + STEP - 1) // STEP
        if right - left < DOOR_MIN_COLS:
            raise ValueError('dörröppningen är för smal i djupbilden')
        return left, right

    # Mittbandet undviker överstycke och golv. Medianen dämpar hål och enstaka reflexer.
    band = bg[96:336:STEP, ::STEP]
    profile = np.ma.median(np.ma.masked_where(band <= 500, band), axis=0).filled(np.nan)
    # Jämför två kolumner på vardera sidan av den tänkta kanten.
    jumps = np.minimum(profile[2:-1], profile[3:]) - np.maximum(profile[:-3], profile[1:-2])
    drops = np.minimum(profile[:-3], profile[1:-2]) - np.maximum(profile[2:-1], profile[3:])
    enters = np.flatnonzero(jumps >= DOOR_EDGE_MM)
    exits = np.flatnonzero(drops >= DOOR_EDGE_MM)
    pairs = [(left, right) for left in enters for right in exits if right - left >= DOOR_MIN_COLS]
    # De yttersta kanterna: karmarna närmast Kinecten är de som skymmer skytten. Det starkaste hoppet ligger ofta
    # längre in (en korridor bakom dörren, 31/12 på banan), och då blev öppningen för smal.
    best = (min(p[0] for p in pairs), max(p[1] for p in pairs)) if pairs else None
    if best is not None and best[1] - best[0] < DOOR_MIN_COLS:
        best = max(pairs, key=lambda pair: min(jumps[pair[0]], drops[pair[1]]))
    if best is None:
        raise ValueError('hittade inte två dörrkanter i kalibreringen; ange door_edges_px eller kalibrera om')
    return int(best[0] + 2), int(best[1] + 2)


class KinectLean:
    def __init__(self, mirror: bool = False, bg_path: str = BG_PATH, mode: str = "lean",
                 center_m: float = 0.0, door_edges_px: tuple[int, int] | None = None):
        self.mirror = mirror
        self.mode = mode
        self.center_m = center_m
        self.hand_up = False
        self._top_base = None
        self._up_since = None
        self.value = None
        self.at = 0.0
        bg_path = os.path.expanduser(bg_path)
        self._bg = np.load(bg_path) if np is not None and os.path.exists(bg_path) else None
        self._door = door_bounds(self._bg, door_edges_px) if mode == "door" and np is not None else None
        self._door_side = 0
        self._door_clipped = False
        self._door_value = None
        self._base = None
        self._base_samples = []
        self._lost_t = 0.0
        self._stop = False
        self._thread = None

    def start(self):
        if np is None or _lib() is None:
            return self
        self._thread = threading.Thread(target=self._run, name="kinect-lean", daemon=True)
        self._thread.start()
        return self

    def stop(self):
        self._stop = True

    def _mask(self, d):
        mask, dd = person_mask(d, self._bg)
        if self._door is not None:
            left, right = self._door
            mask[:, :left] = False
            mask[:, right:] = False
            mask &= self._bg[::STEP, ::STEP] > 500
        return mask, dd

    def _door_step(self, mask, hx, now):
        left, right = self._door
        visible = mask[:, left:right]
        ys, xs = np.nonzero(visible)
        # Flera rader vid samma karm krävs för att en skymd silhuett ska få hålla kvar sidan.
        # Efter etablerad kontakt får silhuetten glappa några bildpunkter från karmen.
        edge_cols = 5 if self._door_clipped else 3
        left_rows = np.count_nonzero(visible[:, :edge_cols].any(axis=1))
        right_rows = np.count_nonzero(visible[:, -edge_cols:].any(axis=1))
        edge = 0
        if max(left_rows, right_rows) >= 8 and left_rows != right_rows:
            edge = -1 if left_rows > right_rows else 1

        if hx is None and (len(xs) < 24 or edge == 0 or self._door_side not in (0, edge)):
            if self._door_clipped and now - self._lost_t <= DOOR_OCCLUSION_S:
                return self._door_value
            self._door_side = 0
            self._door_clipped = False
            return None

        half = visible.shape[1] / 2
        body = (float(np.median(xs)) + 0.5) / half - 1.0
        score = body
        if hx is not None:
            upper = ys < ys[0] + max(4, (ys[-1] - ys[0]) // 5)
            head = (float(np.median(xs[upper])) + 0.5) / half - 1.0
            # Huvudet visar lutning om det går längre mot karmen än kroppens mitt.
            if abs(head) > abs(body):
                score = head + 0.5 * (head - body)

        # Karmkontakt väger tyngre när silhuetten ligger på samma sida.
        edge_threshold = DOOR_RELEASE if self._door_clipped and edge == self._door_side else DOOR_ENTER
        self._door_clipped = edge != 0 and edge * score >= edge_threshold
        if self._door_clipped:
            score = edge * max(abs(score), DOOR_FULL)
        if abs(score) >= DOOR_ENTER:
            self._door_side = 1 if score > 0 else -1
        elif self._door_side * score <= DOOR_RELEASE:
            self._door_side = 0
        magnitude = min(1.0, max(0.0, (self._door_side * score - DOOR_RELEASE) / (DOOR_FULL - DOOR_RELEASE)))
        self._door_value = self._door_side * magnitude
        self._lost_t = now
        return self._door_value

    def step(self, d) -> float | None:
        mask, dd = self._mask(d)
        x = head_x(mask, dd)
        now = time.monotonic()
        if self._door is not None:
            door_value = self._door_step(mask, x, now)
        if x is None:
            if self._door is not None:
                self.hand_up = False
                self._up_since = None
                if now - self._lost_t > 2.0:
                    self._top_base = None
                self.value = None if door_value is None else (-door_value if self.mirror else door_value)
                if self.value is not None:
                    self.at = now
                return self.value
            if now - self._lost_t > 2.0:
                self._base = None  # skytten borta en stund: nästa som ställer sig får ett nytt mittläge
                self._base_samples = []
            self.value = None
            self.hand_up = False  # ingen syns: ingen hand uppe (annars skickas Enter om och om igen)
            return None
        self._lost_t = now
        ty = top_y(mask, dd)
        if ty is not None:
            if self._top_base is None:
                self._top_base = ty
            up = ty - self._top_base > HAND_UP_M
            if up:
                self._up_since = self._up_since or now
            else:
                self._up_since = None
                self._top_base += (ty - self._top_base) * 0.05   # vanliga höjden följer långsamt med
            self.hand_up = up and now - self._up_since >= HAND_UP_S
        arm = arm_side(mask, dd, x)
        if arm:
            self.value = float(-arm if self.mirror else arm)
            self.at = now
            return self.value
        if self._door is not None:
            self.value = -door_value if self.mirror else door_value
            self.at = now
            return self.value
        if self.mode == "position":
            dx = x - self.center_m
            if self.mirror:
                dx = -dx
            v = 0.0 if abs(dx) < POS_DEAD_M else max(-1.0, min(1.0, (dx - POS_DEAD_M * np.sign(dx)) / (POS_FULL_M - POS_DEAD_M)))
            self.value = float(v)
            self.at = now
            return self.value
        if self._base is None:
            self._base_samples.append(x)
            if len(self._base_samples) >= 40:
                self._base = float(np.median(self._base_samples))
            self.value = 0.0
            return 0.0
        dx = x - self._base
        if self.mirror:
            dx = -dx
        v = 0.0 if abs(dx) < DEAD_M else max(-1.0, min(1.0, (dx - DEAD_M * np.sign(dx)) / (FULL_M - DEAD_M)))
        self.value = float(v)
        self.at = now
        return self.value

    def _run(self):
        lib = _lib()
        try:
            while not self._stop:
                d = grab(lib)
                if d is None:
                    self.value = None
                    self.hand_up = False
                    time.sleep(0.5)
                    continue
                try:
                    self.step(d)
                except Exception as ex:  # en trasig bildruta ska inte döda tråden
                    self.value = None
                    self.hand_up = False
                    print("kinect: steg misslyckades:", ex)
                    time.sleep(0.2)
        finally:
            try:
                lib.freenect_sync_stop()
            except Exception:
                pass


def main():
    parser = argparse.ArgumentParser(description="Mät skyttens lutning med Kinect.")
    actions = parser.add_mutually_exclusive_group()
    actions.add_argument("--calibrate", action="store_true")
    actions.add_argument("--print", action="store_true")
    actions.add_argument("--png", metavar="FIL")
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--door", action="store_true")
    modes.add_argument("--position", action="store_true")
    parser.add_argument("--mirror", action="store_true")
    parser.add_argument("--bg", default=BG_PATH, metavar="FIL")
    parser.add_argument("--door-edges", nargs=2, type=int, metavar=("V", "H"))
    args = parser.parse_args()
    if args.door_edges is not None and not args.door:
        parser.error("--door-edges kräver --door")
    bg_path = os.path.expanduser(args.bg)
    mode = "door" if args.door else "position" if args.position else "lean"

    if np is None:
        print("numpy saknas")
        return 1
    lib = _lib()
    if lib is None:
        print("libfreenect_sync saknas")
        return 1
    try:
        if args.calibrate:
            frames = [f for f in (grab(lib) for _ in range(30)) if f is not None]
            if not frames:
                print("ingen djupbild")
                return 1
            st = np.stack(frames).astype(np.float32)
            valid = np.any(st != 0, axis=0)
            st[st == 0] = np.nan
            bg = np.zeros(st.shape[1:], dtype=np.uint16)
            bg[valid] = np.nanmedian(st[:, valid], axis=0).astype(np.uint16)
            bounds = door_bounds(bg, args.door_edges) if args.door else None
            os.makedirs(os.path.dirname(os.path.abspath(bg_path)), exist_ok=True)
            with open(bg_path, "wb") as out:
                np.save(out, bg)
            print(f"bakgrunden sparad: {bg_path} (giltig andel {np.mean(bg > 0):.2f})")
            if bounds is not None:
                print(f"dörrkanter: {bounds[0] * STEP} {bounds[1] * STEP} px")
            return 0
        k = KinectLean(mirror=args.mirror, bg_path=bg_path, mode=mode, door_edges_px=args.door_edges)
        if k._door is not None:
            print(f"dörrkanter: {k._door[0] * STEP} {k._door[1] * STEP} px")
        if args.png:
            from PIL import Image
            d = grab(lib)
            if d is None:
                print("ingen djupbild")
                return 1
            mask, dd = k._mask(d)
            v = np.clip((d[::STEP, ::STEP].astype(float) - 500) / 4000, 0, 1)
            rgb = np.stack([255 * (1 - v)] * 3, axis=-1).astype(np.uint8)
            rgb[mask] = [255, 60, 60]
            if k._door is not None:
                left, right = k._door
                rgb[:, [left, right - 1]] = [0, 200, 255]
            Image.fromarray(rgb).resize((640, 480), Image.NEAREST).save(args.png)
            print(f"sparad {args.png}: skytten {int(mask.sum())} punkter, huvud x {head_x(mask, dd)}")
            return 0
        t0 = time.monotonic()
        while time.monotonic() - t0 < float(os.environ.get("KINECT_PRINT_S", "60")):
            d = grab(lib)
            if d is None:
                continue
            v = k.step(d)
            if k.hand_up:
                print("HANDEN UPP", flush=True)
            if v is None:
                print("ingen skytt", flush=True)
            else:
                left, right = "#" * int(max(0.0, -v) * 20), "#" * int(max(0.0, v) * 20)
                print(f"{v:+.2f} {left:>20}|{right}", flush=True)
            time.sleep(0.1)
    except ValueError as ex:
        print(f"kinect: {ex}", file=sys.stderr)
        return 1
    finally:
        lib.freenect_sync_stop()
    return 0


if __name__ == "__main__":
    sys.exit(main())
