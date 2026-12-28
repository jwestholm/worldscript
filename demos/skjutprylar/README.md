# SKJUTPRYLAR 3D

Skjutbanans Skjutprylar (`content/games/can_shootout_game.py` i skjutbaneprojektet) med riktiga prylar i WorldScript.
Två spelare skjuter fem skott var mot sju mål på ett bord 20 m bort, och den med mest poäng vinner.

| mål | poäng |
|---|---|
| MINIBURK | 225 |
| LÄSKBURK | 125 |
| GLASFLASKA | 175 |
| GULDBURK | 300 |
| NALLEBJÖRN | 250 |
| BÖNBURK XXL | 100 |
| SARDINER | 275 |

- **Bonus:** träff i följd ger svitbonus (+25 per träff i rad, högst +100), och fem av fem ger +500.
- **Kantregeln:** når kulhålets kant (4,5 mm) målet räknas det.
- **Fysiken:** burkar bucklas och flyger, flaskan krossas och vattnet rinner ut på bordet.
- **Stationer:** varje spelare skjuter vid en egen station med eget bord i egen höjd och sidled. Nästa match tar nästa två
  stationer, så att nerskjutna prylar och lagade hål inte hamnar under nya mål. Det finns sex stationer, en vy per station.
- **Ny match:** skjut när slutskärmen stått i fyra sekunder, eller tryck R.

| sak | var |
|---|---|
| Spelet | `content/games/skjutprylar/game.gd` |
| Målen | `tin_can`, `home_vessel` (karaff) och `home_decor` (nalle) |
| Bordet | `target_stand` |
| Världen och demot | `tools/mk_skjutprylar.py`, deterministiskt; kör det igen efter ändringar |
| I skjutbanan | menyn `skjutprylar3d` (`assets/games/skjutprylar3d/worldscript.json`) |

Världen har ingen dekor (`decor: false`). Det ger en klippt gräsmatta, eftersom grästuvor framför bordet annars skymde målen.

Prova med mus:

    godot4 --audio-driver Dummy --path . -- --demo res://demos/skjutprylar/demo.json

## I skjutbanan

Menyraden heter `skjutprylar3d` och använder samma adapter som PANG2!.

Spelet talar om var målen syns (`regions()`, skrivs som `[WS] REGIONS`). Det används i adapterns objektläge
(`WORLDSCRIPT_OBJECT_REGIONS=1`). Där avgör skjutbanans objektfråga varje skott mot målens rektanglar, som i
skjutbanans eget Skjutprylar: ett bekräftat mål ger träff, annars bom. Utan objektläget söker skjutbanan hålet
över hela spelytan.

Mer i `integrations/skjutbana/README.md`.
