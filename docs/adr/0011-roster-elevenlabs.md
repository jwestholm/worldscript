# ADR 0011 – Röster från ElevenLabs

- **Status:** beslutad 2026-12-31. Föreslogs samma dag.
  - Jimmy lyssnade på omgång 1. Biblioteksrösterna lät som berättare, med en mjuk och sensuell viskning, och v3 lät
    bättre än v4.
  - Därför designades tre egna röster med Voice Design (`eleven_ttv_v3`): vanliga, otränade och rädda människor.
    Jimmy valde förslag 3 för alla tre roller.
  - Hela manuset (`demos/nattronden/tools/el_manus2.json`, `eleven_v3`) gjordes samma kväll och finns i spelet
    (`demos/nattronden/audio/`). De gamla rösterna ligger kvar i `audio/chatterbox/`.
- **Skrivsätt:**
  - Svensk text och engelska taggar före orden, till exempel `[gasps]`, `[scared]`, `[hushed, terrified]`,
    `[panicked]`, `[voice breaking]` och `[shaky breath]`.
  - Stakningar, upprepningar och "..." ger en människa som är rädd och inte läser innantill.
  - `[whispers]` används inte, eftersom den låter som ASMR.
  - v3 gör pauser till sekunder av tyst luft. `mk_el_audio.py` kortar dem till högst 0,9 s på radion.
- **Introt (31/12 kväll):**
  - Piloten (biblioteksrösten "Peter") gör genomgången. Emma, mammans dotter, har biblioteksrösten "Olivia".
  - Kontot har plats för tre egna röster, och alla tre används redan.
  - Helikoptern och repet är syntetiserade lokalt (`mk_heli.py`) och kostar inga krediter.
- **Röster i världen:**
  - Steget `{"cry": id, "at": [x, z]}` i banorna (`game.gd` `_cry`) spelar en röst på en plats. Exempel är ett rop långt
    bort, ett skrik som tystnar, en viskning bakom en dörr och någon som bankar på en låst dörr.
  - Avståndet och dörren finns redan i ljudet, och platsen ger bara riktningen.
  - Främmande anrop på radion är vanliga radiosteg som bryts av.
- **Beslut:**
  - Röster och mänskliga reaktioner genereras i förväg med `tools/el_voice.py`. Exempel är Lenas repliker,
    skrik, gråt, viskningar och främmande radioanrop.
  - Underlaget är ett manus i json (`demos/nattronden/tools/el_manus.json`) som anger röst-id, modell, text
    med taggar och inställningar.
  - Spelaren gör aldrig nätanrop. Filerna checkas in som wav, som i ADR 0009.
  - Talet hämtas rent. Radio, rum, avstånd, dörr och avbrott läggs på lokalt (`tools/audio_fx.py`, numpy och
    ffmpeg). Det som går att syntetisera lokalt syntetiseras lokalt, till exempel brus, knaster, larm, klang och
    tystnad. Krediterna går bara till mänskliga röster.
  - Modellen är `eleven_v3` (v4 lät mer som uppläsning), med språkkod `sv`. Svenska röster ur röstbiblioteket (infödda talare,
    `free_users_allowed`) används direkt med röst-id. De behöver inte läggas till i kontot.
- **Budget och skydd:**
  - Gratiskontot har 10 000 tecken i månaden, och taggarna räknas med.
  - Verktyget gör följande:
    - räknar kostnaden och frågar kontot före varje omgång
    - stoppar över `--max`
    - kör ett anrop i taget, utan automatiska omförsök
    - skriver aldrig om en fil som finns (`--redo <id>` gör om en enda)
    - loggar varje generering i `logg.jsonl`
- **Determinism:** v3 och v4 tar inte emot `seed`, och samma text ger inte samma ljud två gånger. Därför
  checkas filerna in, och manus plus logg räcker för att göra om en replik med samma röst och text.
- **Licens:**
  - Gratisplanen ger enligt ElevenLabs villkor ingen kommersiell licens och kräver namnangivelse.
  - Det räcker för demot.
  - Före kommersiell användning krävs en betald plan eller andra röster.
  - Rösterna i biblioteket tillhör sina skapare, och villkoren finns hos ElevenLabs.
- **Följd:**
  - Rösterna har ersatt Chatterbox/Piper (ADR 0009) fil för fil, eftersom samma `voice`-id pekar på samma wav.
  - `mk_radio.py` och de gamla filerna i `audio/chatterbox/` finns kvar som reserv.
  - Röstbiblioteket och de designade rösterna stannar på kontot, så att en enskild replik kan göras om eller bytas.
