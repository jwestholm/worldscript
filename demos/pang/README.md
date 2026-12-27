# PANG!

Ett vanligt svenskt hem där allt går sönder på riktigt. Fem skott per rum; skadan räknas i kronor
och fakturan kommer när rummet är slut. Reglerna (vad som ersätts, lagas eller räknas som
kedjereaktion) kommer från skjutbanans PANG!; grafiken och fysiken är WorldScripts egna
(ADR 0007, docs/breakables-plan.md).

    demos/pang/spela.sh          # i ett fönster

- Vänsterklick: skott (siktet är muspekaren). Höger musknapp + mus: titta runt.
- Klick eller Enter: vidare från fakturan.

## Delar

- `worlds/lagenhet.json`: lägenheten (vardagsrum, kök, arbetsrum, sovrum). Sovrummet möbleras från
  `worlds/prylar_d.json`, vänt ett halvt varv. Fönster bara på ytterväggarna
  (`window_sides`), inga möbler framför dem.
- `worlds/prylar*.json`, `worlds/provrum.json`: granskning av enskilda saker.
- `content/games/pang/game.gd`: spelreglerna (skott, rum, faktura). Motorn (`engine/damage/`)
  vet ingenting om kronor; spelet lyssnar på `struck`, `broke` och `fell`.
- Priser och namn: kindens `break` (`value_sek(_by_variant)`, `name(_by_variant)`); äldre kinder
  utan `break` får sina i demots `game_data.names` / `prices`.

## Granska

    demos/pang/tools/shot.sh UT.png x,y,z,yaw,pitch lagenhet.json --fire "0.5:0.4;0.3:0.6" --wait-s 2 --break-log
    demos/pang/tools/shot.sh UT.png - lagenhet.json     # spelets egen vy

`--break-log` skriver tider per träff och varje bildruta över 22 ms (SLOW FRAME). Målet är inga.

Prova ett rum direkt: `--view N` börjar spelet i det rum som har vy N (1 vardagsrum, 2 kök,
3 soffhörnan, 4 arbetsrum, 5 sovrum), t.ex. `demos/pang/tools/shot.sh /tmp/s.png - lagenhet.json --view 5`.

## Skjutbanans mått (en meter är en meter)

Kameran är skytten och bilden är duken (`engine/player/range_view.gd`, `demo.json` → `range`). Måtten
kommer från skjutbanans `content/settings.json` (`range_projection`): duken är 90 × 70 cm, sitter
6,3 m från skytten och dess nederkant är 105 cm över golvet (golvet = 0). Ögat sitter i dukens mitt,
140 cm, som i AK-skyttet (horisonten mitt i bilden). I dukens plan är skalan 1:1; längre in i rummet
krymper allt med 6,3 / avstånd. Allt närmare skytten än duken syns inte och skotten börjar i dukens plan,
som när man står i korridoren och skjuter. En vy anges med dukens mittpunkt på golvet och en riktning:
`{"name": "Köket", "screen": [16.0, 11.4], "toward": [19.4, 12.4]}`; golvhöjden mäts under duken.
Testet `skjutbanevy` i tests/run_tests.gd kontrollerar att dukens kanter hamnar i bildens kanter.
