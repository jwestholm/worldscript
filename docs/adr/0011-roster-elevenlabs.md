# ADR 0011 – Röster från ElevenLabs (förslag)

- **Status:** förslag 2026-12-31. Jimmy skaffade ett gratiskonto och bad om svenska, rädda och uppjagade röster. Prov
  ligger utanför repot, i `~/ljudprov/nattronden/`. Inget förs in i spelet förrän Jimmy har lyssnat och valt.
- **Förslag:**
  - Röster och mänskliga reaktioner genereras i förväg med `tools/el_voice.py`. Exempel är Lenas repliker,
    skrik, gråt, viskningar och främmande radioanrop.
  - Underlaget är ett manus i json (`demos/nattronden/tools/el_manus.json`) som anger röst-id, modell, text
    med taggar och inställningar.
  - Spelaren gör aldrig nätanrop. Filerna checkas in som wav, som i ADR 0009.
  - Talet hämtas rent. Radio, rum, avstånd, dörr och avbrott läggs på lokalt (`tools/audio_fx.py`, numpy och
    ffmpeg). Det som går att syntetisera lokalt syntetiseras lokalt, till exempel brus, knaster, larm, klang och
    tystnad. Krediterna går bara till mänskliga röster.
  - Modellen är `eleven_v4`, med språkkod `sv`. Svenska röster ur röstbiblioteket (infödda talare,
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
- **Följd:** Om Jimmy väljer rösterna ersätter de Chatterbox/Piper (ADR 0009) fil för fil. Spelet byter inte kod,
  eftersom samma `voice`-id pekar på samma wav. Den lokala talsyntesen finns kvar som reserv.
