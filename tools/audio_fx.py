#!/usr/bin/env python3
"""Ljudeffekter som läggs lokalt på inspelat eller genererat tal (utvecklingsverktyg, numpy + ffmpeg).

Talet hålls rent; rummet, avståndet och radion läggs på här, så att samma replik kan låta som en radio, som ett rop
från ett annat rum eller som en viskning bakom en dörr. Allt är deterministiskt (seed), ingen effekt slumpas om.

  radio      kommunikationsradio: bandpass 300-3400 Hz, mättad förstärkare, kompression, brus, knaster, squelch
  radio_tal  bara den filtrerade rösten (bruset kan då läggas på i spelet, olika varje gång)
  cut        radion bryts: ett brusstöt och sedan tyst (repliken slutar mitt i)
  far        ett rop från ett annat rum: dovt (lågpass), mycket rumsklang, svagare, tystnad efteråt
  door       bakom en stängd dörr: mycket dovt, kort klang från ett litet rum
  room       samma rum som en, lite klang (en sal, en korridor)
  pa         högtalarutrop i en stor hall (galleria, aula): smal högtalare, lång klang
  glitch     utropet hackar: korta bitar upprepas och tappas (strömmen svajar)

Kör fristående: python3 tools/audio_fx.py in.mp3 ut.wav radio far ...
"""
from __future__ import annotations

import subprocess
import sys
import wave

import numpy as np

SR = 44100


def load(path: str, sr: int = SR) -> np.ndarray:
    """Valfri ljudfil (mp3, wav, ...) som mono float32 via ffmpeg."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(sr), "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def save(path: str, a: np.ndarray, sr: int = SR) -> None:
    a = np.clip(a, -1.0, 1.0)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((a * 32767.0).astype("<i2").tobytes())


def normalize(a: np.ndarray, peak: float = 0.89) -> np.ndarray:
    m = float(np.max(np.abs(a))) if len(a) else 0.0
    return a * (peak / m) if m > 1e-9 else a


def _spectral(a: np.ndarray, sr: int, gain) -> np.ndarray:
    """Filtrerar i frekvensplanet (nollfas): gain(f) -> förstärkning per frekvens."""
    n = 1 << int(np.ceil(np.log2(len(a) + 1)))
    sp = np.fft.rfft(a, n)
    f = np.fft.rfftfreq(n, 1.0 / sr)
    return np.fft.irfft(sp * gain(f), n)[:len(a)]


def lowpass(a: np.ndarray, sr: int, fc: float, order: int = 4) -> np.ndarray:
    return _spectral(a, sr, lambda f: 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order)))


def highpass(a: np.ndarray, sr: int, fc: float, order: int = 4) -> np.ndarray:
    return _spectral(a, sr, lambda f: 1.0 / np.sqrt(1.0 + (fc / np.maximum(f, 1e-3)) ** (2 * order)))


def band(a: np.ndarray, sr: int, lo: float, hi: float, order: int = 4) -> np.ndarray:
    return lowpass(highpass(a, sr, lo, order), sr, hi, order)


def reverb(a: np.ndarray, sr: int, t60: float, wet: float, seed: int, predelay: float = 0.02,
           damp_hz: float = 4000.0) -> np.ndarray:
    """Rumsklang: faltning med ett syntetiskt impulssvar (brus som klingar av, mörkare mot slutet)."""
    rng = np.random.default_rng(seed)
    n = int(sr * (t60 * 1.2 + predelay))
    t = np.arange(n) / sr
    ir = rng.standard_normal(n) * np.exp(-6.9 * np.maximum(t - predelay, 0.0) / t60)
    ir[: int(sr * predelay)] = 0.0
    ir = lowpass(ir, sr, damp_hz, 2)
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    m = len(a) + n
    k = 1 << int(np.ceil(np.log2(m)))
    tail = np.fft.irfft(np.fft.rfft(np.pad(a, (0, n)), k) * np.fft.rfft(ir, k), k)[:m]
    dry = np.pad(a, (0, n))
    return dry * (1.0 - wet) + tail * wet * 0.6


def compress(a: np.ndarray, sr: int, thresh: float = 0.25, ratio: float = 4.0, ms: float = 15.0) -> np.ndarray:
    """Enkel kompressor (ett svep framåt med följare), så att radion låter jämnt pressad."""
    k = np.exp(-1.0 / (sr * ms / 1000.0))
    env = np.empty_like(a)
    e = 0.0
    for i, x in enumerate(np.abs(a)):
        e = max(x, e * k)
        env[i] = e
    over = np.maximum(env / thresh, 1.0)
    return a / over ** (1.0 - 1.0 / ratio)


def silence(sec: float, sr: int = SR) -> np.ndarray:
    return np.zeros(int(sr * sec))


def _noise(n: int, rng: np.random.Generator, sr: int) -> np.ndarray:
    return band(rng.standard_normal(n), sr, 250.0, 4200.0, 2)


def radio_tal(a: np.ndarray, sr: int, seed: int = 0) -> np.ndarray:
    v = band(normalize(a), sr, 300.0, 3400.0)
    v = np.tanh(v * 2.6) / np.tanh(2.6)   # mättad förstärkare
    return normalize(compress(v, sr), 0.8)


def radio(a: np.ndarray, sr: int, seed: int = 0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    v = radio_tal(a, sr, seed)
    pre, post = int(sr * 0.22), int(sr * 0.16)
    out = np.concatenate([np.zeros(pre), v, np.zeros(post)])
    hiss = _noise(len(out), rng, sr)
    hiss = hiss / (np.max(np.abs(hiss)) + 1e-9)
    # bruset: starkt när sändaren öppnar (squelch), sedan svagt under talet, en sista stöt när den släpper
    lvl = np.full(len(out), 0.045)
    lvl[:pre] = np.linspace(0.32, 0.12, pre)
    lvl[-post:] = np.linspace(0.12, 0.3, post)
    out = out + hiss * lvl
    # knaster: korta klickar här och där, fler i början
    for _ in range(int(len(out) / sr * 9)):
        i = int(rng.integers(0, len(out) - 60))
        out[i:i + 40] += rng.uniform(-0.35, 0.35) * np.exp(-np.arange(40) / 8.0)
    # klicket när knappen släpps
    out[-int(sr * 0.012):] += np.sign(rng.standard_normal(int(sr * 0.012))) * 0.25
    return normalize(out, 0.85)


def cut(a: np.ndarray, sr: int, seed: int = 0) -> np.ndarray:
    """Radion bryts: repliken (redan radio) följs av en kraftig brusstöt och sedan död tystnad."""
    rng = np.random.default_rng(seed + 7)
    burst = _noise(int(sr * 0.35), rng, sr)
    burst = burst / (np.max(np.abs(burst)) + 1e-9) * np.linspace(0.9, 0.0, len(burst)) ** 0.5
    return np.concatenate([a, burst * 0.8, silence(2.0, sr)])


def far(a: np.ndarray, sr: int, seed: int = 0) -> np.ndarray:
    """Ett rop från ett annat rum längre bort: dovt, mest klang, svagt; sedan tystnad (den är halva skräcken)."""
    v = lowpass(normalize(a), sr, 1500.0, 3)
    v = reverb(v, sr, 1.6, 0.7, seed, predelay=0.045, damp_hz=2500.0)
    return np.concatenate([silence(0.8, sr), normalize(v, 0.32), silence(3.0, sr)])


def door(a: np.ndarray, sr: int, seed: int = 0) -> np.ndarray:
    """Bakom en stängd dörr: allt över ca 600 Hz borta, en kort klang från rummet därinne."""
    v = lowpass(normalize(a), sr, 650.0, 4)
    v = reverb(v, sr, 0.35, 0.35, seed, predelay=0.008, damp_hz=1200.0)
    return np.concatenate([silence(0.4, sr), normalize(v, 0.5), silence(1.0, sr)])


def room(a: np.ndarray, sr: int, seed: int = 0) -> np.ndarray:
    v = reverb(normalize(a), sr, 0.9, 0.3, seed, predelay=0.015)
    return normalize(v, 0.85)


def pa(a: np.ndarray, sr: int, seed: int = 0) -> np.ndarray:
    v = band(normalize(a), sr, 220.0, 5200.0, 3)
    v = np.tanh(v * 1.6) / np.tanh(1.6)
    v = reverb(v, sr, 2.4, 0.5, seed, predelay=0.06, damp_hz=3500.0)
    return normalize(np.concatenate([silence(0.3, sr), v]), 0.8)


def glitch(a: np.ndarray, sr: int, seed: int = 0) -> np.ndarray:
    """Hackar: bitar om 60-180 ms upprepas, tystnar eller faller i tonhöjd, oftare mot slutet."""
    rng = np.random.default_rng(seed + 31)
    out = []
    i = 0
    while i < len(a):
        n = int(sr * rng.uniform(0.06, 0.18))
        seg = a[i:i + n]
        r = rng.random() * (0.5 + 0.5 * i / len(a))
        if r > 0.82:
            out += [seg, seg, seg[: len(seg) // 2]]   # fastnar
        elif r > 0.7:
            out.append(np.zeros(len(seg)))           # tappar
        elif r > 0.62:
            out.append(np.interp(np.arange(0, len(seg), 0.8), np.arange(len(seg)), seg))  # sjunker (strömmen)
        else:
            out.append(seg)
        i += n
    return normalize(np.concatenate(out), 0.8)


FX = {"pa": pa, "glitch": glitch, "radio": radio, "radio_tal": radio_tal, "cut": cut, "far": far, "door": door, "room": room}


def apply(a: np.ndarray, chain: list[str], sr: int = SR, seed: int = 0) -> np.ndarray:
    for name in chain:
        a = FX[name](a, sr, seed)
    return a


if __name__ == "__main__":
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    save(sys.argv[2], apply(load(sys.argv[1]), sys.argv[3:]))
