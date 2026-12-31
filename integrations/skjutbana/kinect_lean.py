#!/usr/bin/env python3
"""Skyttens lutning från en Kinect (Xbox 360, libfreenect): -1 (vänster) till 1 (höger), för värdprotokollets LEAN.

Djupbilden jämförs med en tom bana (bakgrunden, sparad med --calibrate): det som är närmare än bakgrunden är
skytten. Huvudets och axlarnas sidoläge (översta delen av skytten) mäts i meter mot där det var när skytten
ställde sig (de första ~1,5 s); +-0,22 m är full lutning. Att kliva åt sidan räknas också (huvudet flyttar sig).
Ställningsläget (mode="position"): var man står mot en fast mittlinje (center_m, meter i sidled från Kinectens
mittlinje), t.ex. till höger eller vänster i en dörröppning: +-0,12 m ingenting, 0,35 m fullt.
En arm rakt ut åt sidan (handen minst 0,55 m från huvudets sidoläge) väljer alltid det hållet, i båda lägena.
.hand_up: en hand uppsträckt över huvudet (skyttens översta punkt minst 0,18 m över sin vanliga höjd i 0,4 s).

    python3 kinect_lean.py --calibrate      banan tom: spara bakgrunden (~/.cache/worldscript/kinect_bg.npy)
    python3 kinect_lean.py --print          skriv lutningen löpande (prova att luta dig)
    python3 kinect_lean.py --png fil.png    spara djupbilden med skytten markerad
    --mirror                                Kinect står framför skytten och tittar mot den (spegelvänt)
    --position                              ställningsläget (var man står, inte hur man lutar)

I adaptern: KinectLean(mirror=...).start(); .value är senaste lutningen eller None (ingen skytt, ingen Kinect).
Kräver libfreenect (libfreenect_sync.so) och numpy; utan dem är .value alltid None.
"""
from __future__ import annotations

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


class KinectLean:
    def __init__(self, mirror: bool = False, bg_path: str = BG_PATH, mode: str = "lean", center_m: float = 0.0):
        self.mirror = mirror
        self.mode = mode
        self.center_m = center_m
        self.hand_up = False
        self._top_base = None
        self._up_since = None
        self.value = None
        self.at = 0.0
        self._bg = np.load(bg_path) if np is not None and os.path.exists(bg_path) else None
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

    def step(self, d) -> float | None:
        mask, dd = person_mask(d, self._bg)
        x = head_x(mask, dd)
        now = time.monotonic()
        if x is None:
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
    if np is None:
        print("numpy saknas")
        return 1
    lib = _lib()
    if lib is None:
        print("libfreenect_sync saknas")
        return 1
    mirror = "--mirror" in sys.argv
    mode = "position" if "--position" in sys.argv else "lean"
    try:
        if "--calibrate" in sys.argv:
            frames = [f for f in (grab(lib) for _ in range(30)) if f is not None]
            if not frames:
                print("ingen djupbild")
                return 1
            st = np.stack(frames).astype(np.float32)
            st[st == 0] = np.nan
            bg = np.nan_to_num(np.nanmedian(st, axis=0), nan=0).astype(np.uint16)
            os.makedirs(os.path.dirname(BG_PATH), exist_ok=True)
            np.save(BG_PATH, bg)
            print(f"bakgrunden sparad: {BG_PATH} (giltig andel {np.mean(bg > 0):.2f})")
            return 0
        if "--png" in sys.argv:
            from PIL import Image
            out = sys.argv[sys.argv.index("--png") + 1]
            d = grab(lib)
            bg = np.load(BG_PATH) if os.path.exists(BG_PATH) else None
            mask, dd = person_mask(d, bg)
            v = np.clip((d[::STEP, ::STEP].astype(float) - 500) / 4000, 0, 1)
            rgb = np.stack([255 * (1 - v)] * 3, axis=-1).astype(np.uint8)
            rgb[mask] = [255, 60, 60]
            Image.fromarray(rgb).resize((640, 480), Image.NEAREST).save(out)
            print(f"sparad {out}: skytten {int(mask.sum())} punkter, huvud x {head_x(mask, dd)}")
            return 0
        k = KinectLean(mirror=mirror, mode=mode)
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
    finally:
        lib.freenect_sync_stop()
    return 0


if __name__ == "__main__":
    sys.exit(main())
