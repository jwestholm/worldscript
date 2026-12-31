#!/usr/bin/env python3
"""NATTRONDEN: helikoptern i introt som ljud, syntetiserat (inga inspelningar): demos/nattronden/audio/heli.wav.

Också repets surr när man firar ner sig (rope.wav): repets flätning genom handskarna och firningsdonet, brus som
fladdrar. Spelet följer farten med styrkan och tonhöjden.

En slinga på 4 s som går runt utan skarv. Alla filter görs med FFT och är därför cirkulära, och rotorslagen läggs
runt slingans slut. Ljudet byggs av fem delar:

- huvudrotorns dova slag, 11 per sekund (två blad), med ett lågt dunk under
- stjärtrotorns surr
- turbinens tjut
- växellådans ton
- vind och avgaser som brus

Samma seed ger samma fil. Kör: python3 demos/nattronden/tools/mk_heli.py
"""
from __future__ import annotations

import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mk_radio  # noqa: E402

SR = 22050
LEN_S = 4.0
BLADE_HZ = 11.0      # 44 slag på 4 s: slingan går jämnt ut
TAIL_HZ = 58.0


def spectral(a: np.ndarray, gain) -> np.ndarray:
    f = np.fft.rfftfreq(len(a), 1.0 / SR)
    return np.fft.irfft(np.fft.rfft(a) * gain(f), len(a))


def lp(a, fc, order=2):
    return spectral(a, lambda f: 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order)))


def bp(a, lo, hi, order=2):
    return spectral(a, lambda f: 1.0 / np.sqrt(1.0 + (lo / np.maximum(f, 1.0)) ** (2 * order)) / np.sqrt(1.0 + (f / hi) ** (2 * order)))


def build(seed: int = 7) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(SR * LEN_S)
    t = np.arange(n) / SR
    out = np.zeros(n)
    # huvudrotorn: varje slag en brusstöt (bladets virvel) och ett dunk, med lite olika styrka
    slap = np.zeros(n)
    k = np.arange(int(SR * 0.12))
    for i in range(int(BLADE_HZ * LEN_S)):
        at = int(i * SR / BLADE_HZ + rng.integers(-40, 40))
        amp = 1.0 + 0.12 * rng.standard_normal()
        burst = rng.standard_normal(len(k)) * np.exp(-k / (SR * 0.028)) * (1 - np.exp(-k / (SR * 0.002)))
        thump = np.sin(2 * np.pi * 68.0 * k / SR) * np.exp(-k / (SR * 0.04)) * 1.4
        idx = (at + k) % n
        slap[idx] += amp * (burst * 0.8 + thump)
    out += lp(slap, 420.0, 3) * 1.0
    # stjärtrotorn: snabbt surr, mellanregistret
    tail = np.zeros(n)
    kk = np.arange(int(SR * 0.012))
    for i in range(int(TAIL_HZ * LEN_S)):
        idx = (int(i * SR / TAIL_HZ) + kk) % n
        tail[idx] += rng.standard_normal(len(kk)) * np.exp(-kk / (SR * 0.004))
    out += bp(tail, 250.0, 1600.0) * 0.18
    # turbinen och växellådan: toner som svajar lite (en hel period var på slingan)
    wob = np.sin(2 * np.pi * t / LEN_S)
    out += np.sin(2 * np.pi * (5240.0 * t + 6.0 * LEN_S / (2 * np.pi) * wob / LEN_S)) * 0.012
    out += np.sin(2 * np.pi * 1310.0 * t) * 0.02 + np.sin(2 * np.pi * 437.0 * t) * 0.025
    # vind och avgaser
    out += lp(rng.standard_normal(n), 900.0, 1) * 0.22 + bp(rng.standard_normal(n), 900.0, 4000.0) * 0.05
    return out / max(np.abs(out).max(), 1e-6) * 0.85


def rope(seed: int = 11) -> np.ndarray:
    """Slinga på 2 s: friktionsbrus (1,2-6 kHz) som fladdrar i flätningens takt, ett lågt vinande under."""
    rng = np.random.default_rng(seed)
    n = int(SR * 2.0)
    t = np.arange(n) / SR
    hiss = bp(rng.standard_normal(n), 1200.0, 6000.0, 2)
    flutter = 0.55 + 0.45 * np.abs(np.sin(2 * np.pi * 36.0 * t + 0.6 * np.sin(2 * np.pi * 1.5 * t)))
    grain = lp(np.abs(rng.standard_normal(n)), 120.0, 1)
    grain = 0.7 + 0.6 * grain / max(grain.max(), 1e-6)
    whir = bp(rng.standard_normal(n), 180.0, 700.0, 2) * 0.5
    a = hiss * flutter * grain + whir
    return a / max(np.abs(a).max(), 1e-6) * 0.8


def main() -> int:
    for name, a in (("heli", build()), ("rope", rope())):
        path = os.path.join(mk_radio.OUT, name + ".wav")
        mk_radio.write_wav(path, a, SR)
        print(f"{path}: {len(a) / SR:.1f} s ({SR} Hz)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
