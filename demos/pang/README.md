# PANG2!

Vanliga svenska hem där allt går sönder på riktigt. Fem skott per rum; skadan räknas i kronor
och fakturan kommer när rummet är slut. Tio banor (lägenheter, kök, villa, kontor, stuga, hotell, kafé,
fest, prylbutik); vänster/höger pil byter bana, `--bana N` börjar på bana N. Debugtexten syns bara med `--debug`.
I skjutbanan är spelet PANG2! i menyn: riktiga skott, kameran hittar hålen (integrations/skjutbana/README.md). Reglerna (vad som ersätts, lagas eller räknas som
kedjereaktion) kommer från skjutbanans PANG!; grafiken och fysiken är WorldScripts egna
(ADR 0007, docs/breakables-plan.md).

    demos/pang/spela.sh          # i ett fönster

- Vänsterklick: skott (siktet är muspekaren). Höger musknapp + mus: titta runt.
- Klick eller Enter: vidare från fakturan. Vänster/höger pil: byt bana.

## Banorna

`demos/pang/tools/banlib.py` bygger en bana ur ett litet Python-recept (rum i meter, köksrader längs väggar, vyer
genom duken) och vägrar spara färger som skjutbanans kamera har svårt att se (skjutbana/docs/COLOR_GUIDE.md:
kameran ser nästan bara grönt; mörkt, mörkrött, rent rött, blått och mörkt trä bakom målen ger missade hål).
`python3 demos/pang/tools/mk_banor.py` bygger banorna och skriver dem i demo.json (`game_data.banor`,
`views_by_world`); bana 1 är `mk_lagenhet.py`. `python3 tools/range_color_check.py bild.png` mäter en färdig bild.

## Delar

- `worlds/lagenhet.json`: lägenheten (vardagsrum, kök, arbetsrum, sovrum). Sovrummet möbleras från
  `worlds/prylar_d.json`, vänt ett halvt varv. Fönster bara på ytterväggarna
  (`window_sides`), inga möbler framför dem.
- `worlds/prylar*.json`, `worlds/provrum.json`: granskning av enskilda saker.
- `content/games/pang/game.gd`: spelreglerna (skott, rum, faktura). Motorn (`engine/damage/`)
  vet ingenting om kronor; spelet lyssnar på `struck`, `broke`, `fell` och `flew`, och bestämmer
  studsar genom `breakables.deflect`.
- Priser och namn: kindens `break` (`value_sek(_by_variant)`, `name(_by_variant)`); äldre kinder
  utan `break` får sina i demots `game_data.names` / `prices`.
- Fakturan: det som går sönder ersätts, det som skadas lagas (en andel), tyg med hål lagas; en
  utbytbar del (`break.part_share`, t.ex. ugnsluckans glas) kostar sin andel. Ett skott kostar ett
  föremål en gång (det dyraste, om kulan går genom glaset och in i ugnen); det som välts eller krossas
  av något annat är kedjereaktion och ersätts.
- Det som vilar på något som krossas faller (frukten när skålen går, böckerna när hyllplanet går,
  skärmen när bordslampans fot går); lossnar glödlampan slocknar lampan och rummet blir mörkare.
- Vapnet är 5,56x45 mm NATO (ca 1750 J): kulan går igenom det den orkar (ett tiotal böcker, fyra
  tallrikar i diskstället, skärmen och glödlampan i samma skott) och stannar i väggarna. Ett bordsben
  som går av fäller bordet; en kula som stannar i en hyllbräda knäcker den och det som stod där rasar.
  Fönsterrutor får ett hål med sprickor (glasmästaren 2 200 kr per ruta). Ett element som träffas
  sprutar vatten och väser (vattenskada 35 000 kr); flaskor och vaser rinner ut på bordet eller golvet.
  Hyllplan knäcks där kulan tog; det som faller krossar glas och porslin det landar på (kombo).
  Träffar i metall ger gnistor; en skärm som slocknar kortsluter och ryker en stund; puts, trä och
  tyg ger ett dammoln.
- Rikoschetter (spelregel): kulan studsar ibland mot metall, kakel och golvet när den tar flackt; det
  den träffar efter studsen märks "rikoschett" på fakturan. Lufttryck: lätta saker nära kulbanan
  rubbas. KOMBO när ett skott kostar tre saker eller fler. Ungefär en gång per tio spel blir det en
  galen kula som studsar runt i rummet (prova med `--galen-kula`).
- Fakturan visar dyraste skottet, bästa kombo och antal rikoschetter. Spöken hör inte till PANG!
  (de kommer bara när en värld ber om dem med `"haunts"`).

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
golvhöjden mäts på några ställen in i rummet. Skär dukens plan genom en möbel syns snittet (en ljus strimma från
ett kylskåpshandtag, ett streck från en tv-bänk): `godot4 --headless --audio-driver Dummy --path . --script
res://tools/range_cuts.gd -- res://demos/pang/demo.json` letar efter sådana och ska svara `RANGE_CUTS 0`.
Hur kameran ser varje vy: `python3 tools/range_report.py res://demos/pang/demo.json` renderar alla dukvyer med
färglagret mild och mäter med skjutbanans modell (andel bra, mörkt, median; `--heat` ger värmekartor). Testet `skjutbanevy` kontrollerar skalan och att skottet går
dit man siktar (Camera3D.project_ray_normal tar inte med frustum_offset, därför RangeView.ray).

## Liv i bilden, inga människor

- `player.light_life` (`engine/presentation/light_life.gd`): moln som drar förbi (solen och fönsterljuset varierar
  några procent över en halv minut) och mjuka linsreflexer från lampor och fönster i bild, som skyms när något står
  framför. Tv:n visar sjön, väderkartan och havet med en segelbåt, och byter kanal ungefär var 24:e sekund.
- Med värdens `--still` står allt still (om kameran skulle se rörelse som hål).
- Inga människor, inte ens i tavlorna: motiven är landskap, huset 1912, abstrakt och botanisk affisch
  (`banlib.PEOPLE_FREE`), i smala nya ramar (picture-varianterna 8 och 9). `banlib` vägrar spara en bana med
  tavlor med människor eller figurer, och testet `PANG2!: inga människor` kontrollerar alla tio banor.
