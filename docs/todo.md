# Todo

## NATTRONDEN: prata med Lena över radion (tvåvägs), senare
- Beslut 30 december: radion är envägs tills vidare (Lenas repliker med brus, ADR 0009).
- Önskemålet: spelaren frågar via radion och en "faktisk person" svarar med brus. Exempelfrågor: hur många är det,
  var är fienden, vad letar jag efter, var är jag, hur kommer jag ut.
- Förslag:
  - **Taligenkänning:** KB-Whisper (finns lokalt, under 1 s per fråga på GTX 1070) körs i en hjälpprocess bredvid
    spelaren, som skjutbanan gör med Kinecten. Hjälpprocessen skickar bara `RADIO <avsikt>` till spelet via
    värdprotokollet, så spelaren förblir utan AI och nät.
  - **Mikrofon:** Kinectens mikrofon, eller en annan. Startord: "Lena" eller "radio".
  - **Svaren:** byggs av spelets läge (antal kvar, zombiens rum, nästa mål) och sätts ihop av bitar som spelats in i
    förväg i Lenas röst (siffror, rumsnamn, fraser). Då svarar hon direkt. Chatterbox live tar 4–6 s per svar,
    vilket är för segt.
  - **Fyllnad:** "Vänta... jag kollar" och "Va? Upprepa, det brusar" när hon inte förstår.
  - Fria AI-svar (språkmodell) kräver ett eget beslut, eftersom kontraktet förbjuder AI i spelaren.
- Kräver en ADR: mikrofon, integritet (ljudet sparas aldrig), avsikter, protokoll.
- Före det: gå igenom radiotexterna. "Sektion B" ska bli en plats man känner igen utan karta, t.ex. köket vid
  matsalen.

## Speglar som visar den som står framför (Xbox Kinect), när vi vill
- Generellt, inte bara Säter: en spegel i en värld (wall_mirror, home_decor-skrinets spegel, badrumsspeglar ...)
  kan visa en levande bild av personen framför duken/skärmen, tagen med en Xbox Kinect (färg + djup).
- Valfritt, inte alltid: på per demo eller per spegel (t.ex. `"live_mirror": true` i demot eller spegelns data),
  annars ritar spegeln som idag. Exempel: Säter, där den man ser i spegeln är en själv, i rummet.
- Djupbilden gör att bara personen klipps ut (inte rummet bakom på riktigt) och sätts in i spegelns reflektion,
  spegelvänd och i rätt storlek efter avståndet; en lätt förvrängning/fläckig spegel passar Säter-känslan.
- Kinect läses av en hjälpprocess (som skjutbanans kamera) som skickar bilder till spelaren lokalt; inget nätverk
  utåt, inget moln. Kräver en ADR: drivrutin (libfreenect/libfreenect2), format, latens, integritet (bilden sparas
  aldrig).

## Terräng från riktiga höjddata
- Stöd för heightmaps som terräng: en generell terrängkind som läser ett höjdraster (text/JSON eller
  PGM-liknande textformat, inga binära texturfiler) och bygger mark, vatten och vägar som följer höjden.
- Hämta riktiga höjddata, t.ex. Lantmäteriets höjdmodell (GSD-Höjddata / Markhöjdmodell), med ett verktyg
  under tools/ på samma sätt som tools/osm_city.py hämtar OSM. Hämtningen sker offline när datan byggs,
  aldrig i spelaren (kontraktet: inget nätverk i spelaren).
- Kräver en ADR: datakälla, licens (Lantmäteriets öppna data är CC0), format och upplösning.
- Första användning: Västerås, så att Mälarstranden, Djäkneberget och åsen får rätt höjder och broarna
  får verkliga höjdskillnader.

## Godot låser sig ibland vid avslut
- Efter `--shot` med `--wait` (även i dagsläge, även före december 2026) blir processen ibland kvar efter
  `get_tree().quit()`: main.gd:s `_exit_tree` hinner klart, sedan väntar alla trådar på en futex och
  ingen rör sig (dödläge i motorns nedstängning). Slumpmässigt: tre körningar i rad gick bra direkt efter.
- Ljudsyntesen (cachen växer inte) och laddningszonerna (inga deferred) är uteslutna.
- Nästa steg: starta under gdb (attach nekas av ptrace_scope) och ta `thread apply all bt` när det hänger.
