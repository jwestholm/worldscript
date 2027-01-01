# NATTRONDENs repliker

## I spelet (`*.wav` här): ElevenLabs (ADR 0011)

Talet är genererat med ElevenLabs (elevenlabs.io), modellen `eleven_v3`, svenska. Manuset med röst-id, text och
taggar finns i `demos/nattronden/tools/el_manus2.json`. Verktyget `demos/nattronden/tools/mk_el_audio.py` lägger på
radio, avstånd, dörr och högtalarklang lokalt.

- **Lena** (`lena_*.wav`), **mannen** (`man_*.wav`) och **kvinnan** (`kv_*.wav`) har egna röster, designade med
  ElevenLabs Voice Design (`eleven_ttv_v3`) efter en beskrivning: vanliga, otränade och rädda människor.
- **Högtalarna** (`upprop_*.wav`) har rösten "Elin - Neutral and Clear" ur ElevenLabs röstbibliotek.
- **Piloten** (`pilot_*.wav`) har rösten "Peter - Natural and Engaging" ur ElevenLabs röstbibliotek.
- **Emma** (`emma_*.wav`) har rösten "Olivia - Bright, Youthful and Engaging" ur ElevenLabs röstbibliotek.
- **Helikoptern och repet** (`heli.wav`, `rope.wav`) är syntetiserade lokalt av `demos/nattronden/tools/mk_heli.py`,
  utan inspelningar.
- **Licens:** gratisplanen. Den ger ingen kommersiell licens och kräver namnangivelse: "Röster: ElevenLabs
  (elevenlabs.io)". Före kommersiell användning krävs en betald plan eller andra röster.

## Bana 4–6 (`b4_*`, `b5_*`, `b6_*`, `kv_radio_mamma`, `lena_kan_inte_henne`, `lena_trappan`): Chatterbox, lokalt (1/1 2027)

Talet är genererat lokalt med Chatterbox Multilingual (Resemble AI, MIT; ljudet får ett omärkligt vattenmärke, Perth).
Radio, avstånd och avbrott läggs på med `mk_radio.radio` och `tools/audio_fx.py`. Röstklang (`ref/`):

- **Lena:** `ref/cb_lena.wav`, klippt ur det rena ElevenLabs-talet för hennes egen designade röst (`lena_g1`, `lena_val`).
- **Mamman/kvinnan:** `ref/cb_kvinna.wav`, klippt ur den designade kvinnans rena tal (`kv_telefon`).
- **Piloten:** `ref/hogtalarna.wav` (Piper sv_SE-nst-medium, NST-data, CC0). Inte samma röst som ElevenLabs-piloten:
  biblioteksröster klonas inte.
- **Emma:** `ref/lena.wav` (Piper sv_SE-alma-medium, CC BY 4.0, NST-data), tonhöjden höjd 16 %. Inte samma röst som
  ElevenLabs-Emma.

Lena och kvinnan har röstklang härledd från ElevenLabs gratisplan: ingen kommersiell användning, namnange
"Röster: ElevenLabs (elevenlabs.io)".

## Förut (`chatterbox/`): Chatterbox och Piper (ADR 0009)

De här filerna är kvar för att kunna byta tillbaka en replik: kopiera filen hit. De genererades av
`demos/nattronden/tools/mk_radio.py`. Talet kommer från Chatterbox Multilingual (Resemble AI, MIT) med röstklang från
Piper-röster (`ref/`) och görs sedan om till kommunikationsradio (bandpass, mättning, brus, squelch).

- **Lena:** rösten sv_SE-alma-medium (yeagersthlm/piper-voice-sv-alma), CC BY 4.0, tränad på NST Swedish TTS Dataset
  (Språkbanken, Nasjonalbiblioteket).
- **Högtalarna:** rösten sv_SE-nst-medium (KBLab, Kungliga biblioteket), tränad på NST-data (CC0).
