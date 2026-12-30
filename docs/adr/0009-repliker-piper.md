# ADR 0009 – Repliker med svensk talsyntes (Piper)

- **Status:** beslutad 2026-12-30 (Claude, på Jimmys fråga om en sprakande radio med radiomeddelandena).
- **Beslut:**
  - Replikerna genereras i förväg av `demos/nattronden/tools/mk_radio.py` med Piper och svenska röster som finns
    lokalt. Ingen talsyntes körs i spelaren (inget nät och ingen AI där).
  - Verktyget gör om ljudet till kommunikationsradio och skriver wav (11025 Hz mono) i `demos/nattronden/audio/`.
  - Spelet spelar dem med `AudioStreamWAV.load_from_buffer` (stegets `voice`, `game_data.voice_dir`).
- **Röster och licenser:**
  - `sv_SE-alma-medium` (CC BY 4.0, kräver namnangivelse, se `audio/LICENS.md`).
  - `sv_SE-nst-medium` (NST-data, CC0).
  - `sv_SE-lisa-medium` används inte, eftersom dess modellkort saknar licens.
- **Determinism:** Piper ger inte samma ljud bit för bit. Därför checkas filerna in, och verktyget skriver bara de
  som saknas (`--force` gör om alla).
- **Följd:** Bättre röster (inspelade skådespelare eller en annan syntes) kan bytas in fil för fil utan
  kodändring.
