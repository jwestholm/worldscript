# PRYLJAKT

Mål dyker upp: samma bord och prylar som [SKJUTPRYLAR](../skjutprylar/README.md), men en orange pil pekar ut en pryl
i taget. Den ska träffas innan tiden går ut.

- Poäng: prylens poäng plus fartbonus, upp till +100 för en träff direkt. Alla prylar träffade ger +500.
- Tiden börjar på 5 s och krymper 0,3 s per träff, ned till 3 s.
- Fel pryl, bom eller för sent ger inget, och nästa pryl pekas ut. En pryl som träffas faller ändå.
- Skott innan pilen syns: FÖR TIDIGT. Det kostar ingen utpekning.
- Två spelare, sju utpekningar var, var sin station. Stationerna roterar mellan matcherna, och rotationen delas med
  SKJUTPRYLAR.

Pilen står still och blinkar inte. Skjutbanans kamera jämför bilderna före och efter skottet, och en rörelse vid
målen kunde se ut som ett hål. Pilen sitter ovanför prylen; skulle den hamna under poängraden sitter den under
bordsskivan och pekar uppåt. Klockan står medan bilden är fryst efter ett skott.

    python3 demos/pryljakt/tools/mk_pryljakt.py        # skriver demo.json och worlds/garden.json
    godot4 --audio-driver Dummy --path . -- --demo res://demos/pryljakt/demo.json

Spelreglerna finns i `content/games/pryljakt/game.gd`, som ärver SKJUTPRYLAR:s stationer, kantregel och mål för
skjutbanans objektläge (`regions()`).

Ljusrapporten (`tools/range_report.py`, färglager mild): 51-96 % bra, 1-2 % mörkt, ingen vy markerad.
