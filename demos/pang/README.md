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
- Fakturan: det som går sönder ersätts, det som skadas lagas (en andel), tyg med hål lagas; en
  utbytbar del (`break.part_share`, t.ex. ugnsluckans glas) kostar sin andel. Ett skott kostar ett
  föremål en gång (det dyraste, om kulan går genom glaset och in i ugnen); det som välts eller krossas
  av något annat är kedjereaktion och ersätts.
- Det som vilar på något som krossas faller (frukten när skålen går, böckerna när hyllplanet går,
  skärmen när bordslampans fot går); lossnar glödlampan slocknar lampan och rummet blir mörkare.

## Granska

    demos/pang/tools/shot.sh UT.png x,y,z,yaw,pitch lagenhet.json --fire "0.5:0.4;0.3:0.6" --wait-s 2 --break-log
    demos/pang/tools/shot.sh UT.png - lagenhet.json     # spelets egen vy

`--break-log` skriver tider per träff och varje bildruta över 22 ms (SLOW FRAME). Målet är inga.

Prova ett rum direkt: `--view N` börjar spelet i det rum som har vy N (1 vardagsrum, 2 kök,
3 soffhörnan, 4 arbetsrum, 5 sovrum), t.ex. `demos/pang/tools/shot.sh /tmp/s.png - lagenhet.json --view 5`.

## Skjutbanans mått och känslan av att stå i rummet

Kameran är skytten och bilden är duken (`engine/player/range_view.gd`, `demo.json` → `range`). Dukens mått
kommer från skjutbanans `content/settings.json` (`range_projection`): 90 × 70 cm, 6,3 m från skytten,
nederkanten 105 cm över golvet. Skyttarna står upp: ögat 165 cm (`eye_cm`).

Två lägen:
- **1:1** (`scale` 1, utan `view_m`): en meter i dukens plan är en meter på duken och skytten ser med sina
  riktiga vinklar. Då blir varje vy ett smalt utsnitt (~1–1,5 m brett), som att titta genom ett fönster.
- **Hela rummet** (som PANG! använder): `screen_on_floor` gör duken till rummets tvärsnitt från golvet,
  `scale` hur stort det tvärsnittet är (3,5 = 3,15 × 2,45 m) och `view_m` hur långt bakom duken kameran står
  (3–4 m ger ~45–50° synvinkel, som ett arkitektfoto). Ögat sitter på 165 cm i rummet och tittar rakt fram:
  horisonten i ögonhöjd, lodräta linjer raka. Det ska kännas som att stå i rummet.

Allt närmare kameran än dukens plan syns inte och skotten börjar i dukens plan. Lägg dukens plan 0,3 m
innanför väggen (0,5 m vid fönsterväggar: gardiner och element sticker ut), annars skär planet karmar och
gardiner. Smala rum med liten skala kan lyfta duken med `screen_bottom_m` (arbetsrummet: 0,45 m, så att
fönstret syns). En vy: `{"name": "Köket", "screen": [15.75, 11.45], "toward": [19.4, 11.45], "scale": 2.7}`;
golvhöjden mäts på några ställen in i rummet. Testet `skjutbanevy` kontrollerar skalan och att skottet går
dit man siktar (Camera3D.project_ray_normal tar inte med frustum_offset, därför RangeView.ray).
