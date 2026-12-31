#!/usr/bin/env python3
"""NATTRONDEN: radiomeddelandena som ljud (ADR 0009).

Sedan 31/12 kommer rösterna i spelet från ElevenLabs (ADR 0011, mk_el_audio.py). Det här verktyget och dess gamla filer
(audio/chatterbox/) är reserven: det skriver bara repliker som saknas i audio/ (eller --only/--force).

Varje steg i banan med "voice" (mk_skolan.py) läses upp på svenska och görs om till en sprakande
kommunikationsradio: bandpass 300-3400 Hz, lätt mättad förstärkare, brus och knaster, brus före och klick efter (squelch).
Skriver demos/nattronden/audio/<voice>.wav (16 bit mono, 11025 Hz).

Talet: Chatterbox Multilingual (tts_chatterbox.py, egen venv) säger en mening i taget med rollens röstklang
(audio/ref/<roll>.wav, en Piper-mening), och meningarna sätts ihop med pauser: längre efter frågor. Utan
Chatterbox-venv, eller med --engine piper, läser Piper direkt.

Talsyntesen ger inte samma ljud bit för bit två gånger, så befintliga filer skrivs inte om (--force gör om alla,
--only <id> en): filerna checkas in, och verktyget behövs bara när en replik ändras.

Röstklang: LENA = sv_SE-alma-medium (CC BY 4.0, NST-data), HÖGTALARNA = sv_SE-nst-medium (NST-data, CC0).
Kör: python3 demos/nattronden/tools/mk_radio.py [--force] [--only lena_02] [--engine chatterbox|piper]
"""
from __future__ import annotations

import argparse
import io
import json
import os
import re
import subprocess
import sys
import tempfile
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "audio")
PIPER = os.path.expanduser("~/claude/ai-council/.venv/bin/piper")
VOICES = os.path.expanduser("~/.aicouncil/voices")
SPEAKER = {"LENA": "sv_SE-alma-medium", "HÖGTALARNA": "sv_SE-nst-medium"}
REF_TEXT = {"LENA": "Det är en kall natt i skolan, och lamporna i korridoren blinkar. Jag sitter i bilen utanför och "
                    "väntar på att du ska höra av dig.",
            "HÖGTALARNA": "Uppropet börjar nu. Alla elever samlas i aulan, klass för klass, och väntar på sitt namn."}
CB_PY = os.path.expanduser(os.environ.get("CHATTERBOX_PY", "~/.local/share/worldscript/tts-venv/bin/python"))
RATE = 16000
PAUSE = {"?": 0.75, "!": 0.6, ".": 0.5, "…": 0.8, "": 0.4}   # paus efter meningen (s), efter sista tecknet


def sentences(text: str) -> list[tuple[str, float]]:
    """Meningarna med paus efter var och en: "Hör du mig? Det brusar." -> [("Hör du mig?", 0.75), ("Det brusar.", 0.5)]."""
    text = text.replace("...", "…").strip(" …")
    out = []
    for m in re.finditer(r"[^.!?…]+[.!?…]*", text):
        t = m.group(0).strip()
        if t.strip(".!?… "):
            t = t.replace("…", ".")
            out.append((t[0].upper() + t[1:], PAUSE.get(m.group(0).strip()[-1], PAUSE[""])))
    return out


def trim(a: np.ndarray, sr: int) -> np.ndarray:
    env = np.convolve(np.abs(a), np.ones(int(sr * 0.02)) / (sr * 0.02), "same")
    on = np.nonzero(env > env.max() * 0.04)[0]
    if len(on) == 0:
        return a
    m = int(sr * 0.04)
    return a[max(0, on[0] - m): on[-1] + m]


def read_wav(path: str) -> tuple[np.ndarray, int]:
    with wave.open(path) as w:
        sr, sw = w.getframerate(), w.getsampwidth()
        raw = w.readframes(w.getnframes())
    a = np.frombuffer(raw, dtype="<i2" if sw == 2 else "<i4").astype(np.float64) / (32768.0 if sw == 2 else 2.0 ** 31)
    return a, sr


def write_wav(path: str, a: np.ndarray, sr: int) -> None:
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((np.clip(a, -1, 1) * 32767).astype("<i2").tobytes())


def ref_voice(who: str) -> str:
    """Rollens röstklang för Chatterbox: en Piper-mening, sparad (audio/ref/) så att rösten är densamma över tid."""
    path = os.path.join(OUT, "ref", who.lower().replace("ö", "o").replace("å", "a").replace("ä", "a") + ".wav")
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        a, sr = speak(REF_TEXT[who], SPEAKER[who])
        write_wav(path, a / max(np.abs(a).max(), 1e-6) * 0.7, sr)
    return path


def chatterbox(jobs: list[dict]) -> None:
    r = subprocess.run([CB_PY, os.path.join(HERE, "tts_chatterbox.py")], input="\n".join(json.dumps(j) for j in jobs),
                       capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit("tts_chatterbox.py: " + r.stderr[-2000:])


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
    # tydlig först: radioklangen ska höras men orden måste gå fram i en högtalare med zombieljud runt omkring
    a = band(a, RATE, 300.0, 3400.0)
    a /= max(np.abs(a).max(), 1e-6)
    a = np.tanh(a * 1.6) / np.tanh(1.6)            # lätt mättad förstärkare (komprimerar, jämnar ut)
    a *= 1.0 - 0.18 * (rng.random(len(a) // 900 + 2).repeat(900)[:len(a)] < 0.025)  # sällsynta korta svackor
    hiss = band(rng.normal(0, 1, len(a)), RATE, 700.0, 4500.0)
    hiss *= 0.025 / max(np.abs(hiss).max(), 1e-6)
    crack = np.zeros(len(a))
    for i in rng.integers(0, len(a), max(2, len(a) // 4000)):
        n = int(rng.integers(8, 50))
        crack[i:i + n] += rng.normal(0, 0.18, len(crack[i:i + n])) * np.exp(-np.arange(len(crack[i:i + n])) / (n * 0.3))
    a = a * 0.85 + hiss + crack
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
    import mk_kulvert
    import mk_gallerian
    for seq in ([mk_skolan.steps()] + list(mk_skolan.branches().values()) + [[mk_skolan.demo()["game_data"]["lost"]]]
                + [mk_kulvert.steps()] + list(mk_kulvert.branches().values())
                + [mk_gallerian.steps()] + list(mk_gallerian.branches().values())):
        for st in seq:
            sub = st.get("choose", st.get("hush", st))
            for x in [sub] + list(sub.get("alt", [])):   # alt: repliken när banan är i ett annat läge (strömmen gick)
                if "voice" in x and "text" in x:
                    if out.get(x["voice"], x["text"]) != x["text"]:
                        sys.exit("röst-id %s har två olika repliker" % x["voice"])   # 31/12: viskningen fick fel text
                    out[x["voice"]] = x["text"]
    for m in (mk_skolan, mk_kulvert, mk_gallerian):   # händelserna (on_break): proppskåpen
        for ev in getattr(m, "ON_BREAK", []):
            d = ev.get("do", {})
            if "voice" in d and "text" in d:
                out[d["voice"]] = d["text"]
    for b in getattr(mk_skolan, "BRIEF", {}).values():   # pauserna mellan banorna
        out[b["voice"]] = b["text"]
    for b in getattr(mk_skolan, "CUES", {}).values():    # Lenas reaktioner
        out[b["voice"]] = b["text"]
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--only", default="", help="bara den repliken (id), skrivs om")
    ap.add_argument("--engine", choices=["chatterbox", "piper"], default="chatterbox")
    ap.add_argument("--clean", default="", help="mapp att också spara talet utan radio i (för att lyssna)")
    a = ap.parse_args()
    if a.engine == "chatterbox" and not os.path.exists(CB_PY):
        print(f"ingen Chatterbox-venv ({CB_PY}), läser med Piper", file=sys.stderr)
        a.engine = "piper"
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, ".gdignore"), "w").close()
    todo = []
    for i, (vid, text) in enumerate(sorted(lines().items())):
        path = os.path.join(OUT, vid + ".wav")
        if a.only and vid != a.only or not a.only and os.path.exists(path) and not a.force:
            continue
        who, _, said = text.partition(":")
        who = who.split("(")[0].strip()
        todo.append((i, vid, SPEAKER.get(who) and who or "LENA", sentences(said)))
    with tempfile.TemporaryDirectory() as tmp:
        if a.engine == "chatterbox":
            jobs = [{"text": t, "ref": ref_voice(who), "out": os.path.join(tmp, f"{vid}_{k}.wav"), "seed": 7 + k}
                    for _i, vid, who, sents in todo for k, (t, _p) in enumerate(sents)]
            if jobs:
                chatterbox(jobs)
        for i, vid, who, sents in todo:
            parts, sr = [], RATE
            for k, (t, pause) in enumerate(sents):
                if a.engine == "chatterbox":
                    snd, sr = read_wav(os.path.join(tmp, f"{vid}_{k}.wav"))
                else:
                    snd, sr = speak(t, SPEAKER[who])
                snd = trim(snd, sr)
                parts += [snd / max(np.abs(snd).max(), 1e-6), np.zeros(int(sr * pause) if k < len(sents) - 1 else 0)]
            snd = np.concatenate(parts)
            if a.clean:
                os.makedirs(a.clean, exist_ok=True)
                write_wav(os.path.join(a.clean, vid + ".wav"), snd * 0.7, sr)
            out = radio(snd, sr, 1000 + i)
            write_wav(os.path.join(OUT, vid + ".wav"), out, RATE)
            print(f"{vid}: {who} ({a.engine}) {len(sents)} meningar, {len(out) / RATE:.1f} s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
