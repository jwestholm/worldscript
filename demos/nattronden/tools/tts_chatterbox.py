#!/usr/bin/env python3
"""Talsyntes med Chatterbox Multilingual (MIT) för mk_radio.py (ADR 0009).

Körs i en egen venv med chatterbox-tts (torch), inte i spelet:
    uv venv -p 3.11 ~/.local/share/worldscript/tts-venv
    VIRTUAL_ENV=~/.local/share/worldscript/tts-venv uv pip install chatterbox-tts "setuptools<81"

Läser jobb som json-rader på stdin: {"text": "...", "ref": "röst.wav", "out": "ut.wav", "seed": 7}
och skriver en wav (24 kHz) per jobb. Varje jobb är en mening; mk_radio sätter ihop dem med pauser.
"""
import json
import sys
import warnings

warnings.filterwarnings("ignore")

import torch  # noqa: E402
import torchaudio as ta  # noqa: E402
from chatterbox.mtl_tts import ChatterboxMultilingualTTS  # noqa: E402

dev = "cuda" if torch.cuda.is_available() else "cpu"
m = ChatterboxMultilingualTTS.from_pretrained(device=dev)
for ln in sys.stdin:
    if not ln.strip():
        continue
    job = json.loads(ln)
    torch.manual_seed(int(job.get("seed", 7)))
    w = m.generate(job["text"], language_id="sv", audio_prompt_path=job["ref"],
                   exaggeration=float(job.get("exaggeration", 0.45)), cfg_weight=float(job.get("cfg", 0.4)))
    ta.save(job["out"], w, m.sr)
    print("OK", job["out"], flush=True)
