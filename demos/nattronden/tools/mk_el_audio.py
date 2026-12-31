#!/usr/bin/env python3
"""NATTRONDEN: ElevenLabs-rösterna (ADR 0011) in i spelet som demos/nattronden/audio/<id>.wav.

Källan är det rena talet som tools/el_voice.py hämtade efter demos/nattronden/tools/el_manus2.json (<src>/<id>.wav,
44,1 kHz; mp3:orna och loggen ligger utanför repot). Verktyget lägger på lokalt:

- Lenas repliker och de främmande anropen får samma kommunikationsradio som förut (mk_radio.radio, 16 kHz). Anropen
  bryts dessutom av (audio_fx.cut).
- Högtalarutropen i Gallerian får en stor hall (audio_fx.pa).
- Rösterna i världen (steget "cry": rop, skrik, viskningar bakom dörrar) får avstånd, rum eller dörr (audio_fx) och
  sparas i 22 kHz.

Samma källa ger samma filer. De gamla rösterna (Chatterbox/Piper, ADR 0009) ligger kvar i audio/chatterbox/, så en
replik kan bytas tillbaka genom att filen kopieras därifrån.

Kör: python3 demos/nattronden/tools/mk_el_audio.py [--src ~/ljudprov/nattronden/omgang2/manus] [--only id]
"""
from __future__ import annotations

import argparse
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, "tools"))
import audio_fx  # noqa: E402
import mk_radio  # noqa: E402

SRC = os.path.expanduser("~/ljudprov/nattronden/omgang2/manus")
WORLD_SR = 22050
# rösterna i världen: kedjan som läggs på (avstånd/rum/dörr), radioanropen: radio + avbrott
WORLD = {"kv_emma": ["far"], "kv_hjalp": ["far"], "kv_skrik": ["far"], "kv_grat": ["door"], "kv_telefon": ["door"],
         "man_dorr": ["door"], "emma_telefon": ["door"], "man_eko": ["far"], "man_ber": ["door"], "man_slapp": ["far"], "man_spring": ["far"]}
CALLS = ["man_radio", "kv_radio"]
# introts repliker (piloten i headsetet) står i introt, inte i stegens "voice": de räknas upp här
EXTRA = ["pilot_brief_1", "pilot_brief_2", "pilot_ner", "pilot_3", "pilot_slut", "pilot_spara", "pilot_arg", "pilot_traffad"]
PA = ["upprop_03"]


def trim(a: np.ndarray, sr: int) -> np.ndarray:
    """Tystnaden före och efter bort (ElevenLabs lägger en stund på båda sidor), andetagen kvar."""
    env = np.convolve(np.abs(a), np.ones(int(sr * 0.02)) / int(sr * 0.02), "same")
    on = np.nonzero(env > 0.012 * max(env.max(), 1e-6))[0]
    if len(on) == 0:
        return a
    lo, hi = max(0, on[0] - int(sr * 0.05)), min(len(a), on[-1] + int(sr * 0.12))
    return a[lo:hi]


def squeeze(a: np.ndarray, sr: int, most: float) -> np.ndarray:
    """Döda pauser (40 dB under toppen) kortas till högst most sekunder: v3 gör "..." och [pause] till sekunder av
    tyst luft, som på en radio låter som att den dött (och banan står och väntar)."""
    win = int(sr * 0.02)
    env = np.convolve(np.abs(a), np.ones(win) / win, "same")
    quiet = env < max(env.max(), 1e-6) * 0.01
    keep = np.ones(len(a), bool)
    i, n, m = 0, len(a), int(sr * most)
    while i < n:
        if not quiet[i]:
            i += 1
            continue
        j = i
        while j < n and quiet[j]:
            j += 1
        if j - i > m:
            keep[i + m // 2: j - m // 2] = False
        i = j
    return a[keep]


def build(vid: str, src: str, seed: int) -> tuple[np.ndarray, int] | None:
    path = os.path.join(src, vid + ".wav")
    if not os.path.exists(path):
        return None
    sr = audio_fx.SR
    snd = squeeze(trim(audio_fx.load(path), sr), sr, 2.0 if vid in WORLD else 0.9)
    if vid in WORLD:
        out = audio_fx.apply(snd, WORLD[vid], sr, seed)
        return mk_radio.resample(out, sr, WORLD_SR), WORLD_SR
    if vid in PA:
        return mk_radio.resample(audio_fx.pa(snd, sr, seed), sr, mk_radio.RATE), mk_radio.RATE
    out = mk_radio.radio(snd, sr, seed)
    if vid in CALLS:
        out = audio_fx.cut(out, mk_radio.RATE, seed) * 0.95
    return out, mk_radio.RATE


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--src", default=SRC)
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    ids = sorted(set(mk_radio.lines()) | set(WORLD) | set(CALLS) | set(EXTRA))
    missing = []
    for i, vid in enumerate(ids):
        if a.only and vid != a.only:
            continue
        got = build(vid, a.src, 1000 + i)
        if got is None:
            missing.append(vid)
            continue
        out, sr = got
        mk_radio.write_wav(os.path.join(mk_radio.OUT, vid + ".wav"), out, sr)
        print(f"{vid}: {len(out) / sr:.1f} s ({sr} Hz)")
    if missing:
        print("saknas i källan (gamla filen ligger kvar):", " ".join(missing), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
