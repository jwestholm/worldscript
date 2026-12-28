# Genererade spel

Demon här är skrivna av `tools/text_to_game.py` ur en mening (prototyp utan AI, enkla nyckelord):

    python3 tools/text_to_game.py --name tva_fiender "Jag vill ha två fiender som rycker fram i en skitig stadsmiljö, vi ska bekämpa dem innan de hinner skjuta oss"
    godot4 --audio-driver Dummy --path . -- --demo res://demos/genererat/tva_fiender/demo.json

Kedjan: mening -> spel ur katalogen (`game.framryckning`, typen game) -> game_data efter spelets manifest (antal
fiender, tempo, vågor, liv, hur länge de hukar bakom skydden: "gömmer sig" längre, "står öppet" inte alls) -> värld (bakgatan, smuts, klotter och skräp efter "skitig"; nämns Säter, sjukhuset eller paviljongen blir det
krigsstigens första stopp framför Säters paviljong i dagsljus: `sater_fiender`). Motorn kontrollerar
game_data mot manifestet när demot laddas. Samma kedja kan en AI göra med katalogen (`-- --catalog fil.json`)
som kontrakt, utan att läsa motorn.

Allt-går-sönder (game.pang, som PANG2!) när meningen handlar om rum och att saker går sönder:

    python3 tools/text_to_game.py --name min_lagenhet "En stor lägenhet med vardagsrum, kök och sovrum där allt går sönder, gröna väggar och mycket lampor"

Rummen kommer ur `demos/pang/tools/rumsmallar.py` (vardagsrum, kök, sovrum, arbetsrum i den ordning de nämns;
liten/stor ger bredden, färgord före "väggar"/"kök" ger väggfärg och köksluckor, "ingen tv", "växter", "lampor").
Banan går genom banlibs färgregel och regeln om inga människor; `tools/range_cuts.gd` ger 0 för mallarna och
`python3 tools/range_report.py res://demos/genererat/min_lagenhet/demo.json` visar hur kameran ser varje rum
(51-65 % bra, högst 7 % mörkt med färglagret mild).

Ballongspel för två (game.ballonger, skjutbanans Pop the Balloon) när meningen nämner ballonger:

    python3 tools/text_to_game.py --name vinterballonger "Ballongspel för två i en snöig park med gröna och gula ballonger, 15 var, snabba, fem missar"

Antal per spelare ("15 var", "20 ballonger"), färgerna i den ordning de nämns (ljusa nyanser kameran ser; röd blir
korallrosa), powerups i en färg som skiljer sig, "N sekunder", "N missar", "N nivåer", snabba/lugna, stora/små,
årstiden i parken (vinter/snö, höst, vår, annars sommar). Vinterparken: 90 % bra för kameran, 5 % mörkt. Höst och
vår har ljusa färger (`season_look` i mk_skjutprylar.py): höstparken 68 % bra, vårparken 77 % (förut 27 och 41 %).

`tva_fiender` är användarens exempelmening; testerna kontrollerar att dess game_data följer manifestet.
På skjutbanan: en mapp med `worldscript.json` som pekar på demot (se `integrations/skjutbana/`).

Skjutprylar för två (game.skjutprylar, skjutbanans Skjutprylar) när meningen nämner burkar, flaskor på ett bord,
"skjutprylar" eller en nallebjörn:

    python3 tools/text_to_game.py --name vinterburkar "Skjuta burkar på ett bord 30 meter bort, tre skott var, på vintern"

Meningen kan ange avstånd ("30 meter", 10-45 m), "N skott" och årstid. Stationerna kommer ur
`demos/skjutprylar/tools/mk_skjutprylar.py`. Bordshöjd och sidled anpassas efter vad duken visar på avståndet, så att
marken syns under bordet och poängraden inte täcker prylarna. Vintern: 85-91 % bra för kameran, högst 7 % mörkt.

Mål som dyker upp (game.pryljakt, PRYLJAKT) när meningen säger "dyker upp", "pekas ut", "pil", "reaktion", "på tid"
eller "pryljakt":

    python3 tools/text_to_game.py --name burkjakt "Prylar som dyker upp en i taget på ett bord 25 meter bort, fem sekunder, på hösten"

Meningen kan ange avstånd, antal ("tio prylar", "5 mål"), sekunder för den första prylen ("fem sekunder", "2,5 sek",
1,5-15 s; "snabbt" ger 3,5 s) och årstid. Samma bord och prylar som Skjutprylar. Hösten har ljust halmgult gräs och våren sommarens ljusa gräs (våren: 44-82 % bra, högst 17 % mörkt):
höstens egna bruna färger var för mörka för kameran (16 % bra), nu 38-86 % bra och högst 3 % mörkt.
