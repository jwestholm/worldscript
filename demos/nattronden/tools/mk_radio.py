#!/usr/bin/env python3
"""NATTRONDEN: radiomeddelandena som ljud (ADR 0009).

Varje steg i banan med "voice" (mk_skolan.py) läses upp av en svensk Piper-röst och görs om till en sprakande
kommunikationsradio: bandpass 300-3000 Hz, mättad förstärkare, brus och knaster, brus före och klick efter (squelch).
Skriver demos/nattronden/audio/<voice>.wav (16 bit mono, 11025 Hz).

Piper ger inte samma ljud bit för bit två gånger, så befintliga filer skrivs inte om (--force gör om alla): filerna
checkas in, och verktyget behövs bara när en replik ändras.

Röster: LENA = sv_SE-alma-medium (CC BY 4.0, NST-data), HÖGTALARNA = sv_SE-nst-medium (NST-data, CC0).
Kör: python3 demos/nattronden/tools/mk_radio.py [--force]
"""
from __future__ import annotations

import argparse
import io
import os
import subprocess
import sys
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "audio")
PIPER = os.path.expanduser("~/claude/ai-council/.venv/bin/piper")
VOICES = os.path.expanduser("~/.aicouncil/voices")
SPEAKER = {"LENA": "sv_SE-alma-medium", "HÖGTALARNA": "sv_SE-nst-medium"}
RATE = 11025


def speak(text: str, voice: str) -> tuple[np.ndarray, int]:
    model = os.path.join(VOICES, voice + ".onnx")
    wav = subprocess.run([PIPER, "-m", model, "-f", "-", "--length-scale", "1.05"], input=text.encode(),
                         capture_output=True, check=True).stdout
    with wave.open(io.BytesIO(wav)) as w:
        sr = w.getframerate()
        a = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float64) / 32768.0
    return a, sr


def band(a: np.ndarray, sr: int, lo: float, hi: float) -> np.ndarray:
    n = len(a)
    f = np.fft.rfftfreq(n, 1.0 / sr)
    s = np.fft.rfft(a)
    g = 1.0 / (1.0 + (lo / np.maximum(f, 1.0)) ** 4) / (1.0 + (f / hi) ** 4)
    return np.fft.irfft(s * g, n)


def resample(a: np.ndarray, sr: int, to: int) -> np.ndarray:
    a = band(a, sr, 1.0, to * 0.45)
    t = np.arange(int(len(a) * to / sr)) * (sr / to)
    return np.interp(t, np.arange(len(a)), a)


def radio(a: np.ndarray, sr: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    a = resample(a, sr, RATE)
    a = band(a, RATE, 320.0, 2900.0)
    a /= max(np.abs(a).max(), 1e-6)
    a = np.tanh(a * 3.2) / np.tanh(3.2)            # mättad förstärkare
    a *= 1.0 - 0.35 * (rng.random(len(a) // 600 + 2).repeat(600)[:len(a)] < 0.06)  # korta avbrott i signalen
    hiss = band(rng.normal(0, 1, len(a)), RATE, 500.0, 4000.0)
    hiss *= 0.06 / max(np.abs(hiss).max(), 1e-6)
    crack = np.zeros(len(a))
    for i in rng.integers(0, len(a), max(3, len(a) // 900)):
        n = int(rng.integers(8, 60))
        crack[i:i + n] += rng.normal(0, 0.35, len(crack[i:i + n])) * np.exp(-np.arange(len(crack[i:i + n])) / (n * 0.3))
    a = a * 0.8 + hiss + crack
    # squelch: brus innan rösten, klick och brus efter
    pre = band(rng.normal(0, 1, int(RATE * 0.16)), RATE, 600.0, 4500.0)
    pre *= 0.45 / max(np.abs(pre).max(), 1e-6) * np.linspace(1.0, 0.4, len(pre))
    post = band(rng.normal(0, 1, int(RATE * 0.22)), RATE, 600.0, 4500.0)
    post *= 0.5 / max(np.abs(post).max(), 1e-6) * np.exp(-np.linspace(0, 5, len(post)))
    click = np.zeros(int(RATE * 0.01))
    click[:20] = np.linspace(0.8, 0, 20)
    out = np.concatenate([pre, a, click, post])
    return out / max(np.abs(out).max(), 1e-6) * 0.7


def lines():
    sys.path.insert(0, HERE)
    import mk_skolan
    out = {}
    for seq in [mk_skolan.steps()] + list(mk_skolan.branches().values()):
        for st in seq:
            if "voice" in st:
                out[st["voice"]] = st["text"]
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, ".gdignore"), "w").close()
    for i, (vid, text) in enumerate(sorted(lines().items())):
        path = os.path.join(OUT, vid + ".wav")
        if os.path.exists(path) and not a.force:
            continue
        who, _, said = text.partition(":")
        who = who.split("(")[0].strip()
        voice = SPEAKER.get(who, SPEAKER["LENA"])
        said = said.strip().replace("...", ", ")
        snd, sr = speak(said, voice)
        out = radio(snd, sr, 1000 + i)
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes((np.clip(out, -1, 1) * 32767).astype("<i2").tobytes())
        print(f"{vid}: {who} ({voice}) {len(out) / RATE:.1f} s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
