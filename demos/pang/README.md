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
