# Värdprotokollet: när ett annat program kör WorldScript

WorldScript är en fristående produkt: världar och spel ur text och tal. Ett annat program kan använda WorldScript
som världsmotor och visa det i sin egen yta, till exempel skjutbanan (som annars har en egen 2D-motor i Python och en
3D-motor för skyttegraven). WorldScript vet inget om värden. Värden startar Godot med några flaggor och pratar med
processen över stdin/stdout. Inget nätverk används (kontraktet: inget nätverk i spelaren).

## Starta

    godot4 --path /väg/till/worldscript -- --demo res://demos/pang/demo.json \
        --window X,Y,B,H --stdin-shots [--colorsafe mild|medium|strong] [--debug]

| flagga | vad |
|---|---|
| `--window X,Y,B,H` | ramlöst fönster med klientytan exakt där (skrivbordets bildpunkter), t.ex. värdens kalibrerade spelyta |
| `--stdin-shots` | läser skott och kommandon på stdin (`engine/player/remote_shots.gd`) |
| `--colorsafe <val>` | färglager över hela bilden så att en kamera ser kulhål (`engine/presentation/colorsafe.gd`), samma formel som skjutbanans colorsafe |
| `--debug` | visar debugtexten (annars dold i demon med `player.hud = false`) |
| `--bana N` | PANG2!: börja på bana N (1 = första) |

## stdin (en rad per meddelande, ASCII)

| rad | betydelse |
|---|---|
| `SHOT <t>` | ett skott hördes. Bilden fryses i `FREEZE` sekunder (hela scenträdet pausas), så att inget rör sig i duken medan värdens kamera jämför före och efter. `t` loggas bara. |
| `HIT <x> <y> <b> <h> [id] [sim]` | träff i punkten (x, y) på en yta b × h (värdens spelyta, t.ex. 760 × 580). Läggs i kö medan bilden är fryst eller banan laddar, och skjuts sedan genom samma punkt i bilden. `sim` = 1 för simulerade träffar. Inget skottljud spelas (det har redan smällt på riktigt). |
| `FREEZE <s>` | frysningens längd i sekunder (standard 1,4; 0 = ingen frysning) |
| `QUIT` | avslutar |

## stdout

Rader som börjar med `[WS] ` är svar; allt annat är vanlig logg.

| rad | betydelse |
|---|---|
| `[WS] READY` | processen lyssnar på stdin |
| `[WS] PLAYABLE` | banan är byggd och går att skjuta på (skrivs igen efter varje ombyggnad) |
| `[WS] FROZEN <t> at <ms>` / `[WS] THAWED` | bilden står still / rör sig igen |
| `[WS] HIT <id> <kind>/<material> <u>,<v>` | träffen skjuten; vad kulan träffade först och var (andelar av ytan) |

## Färger för en kamera som letar hål

Skjutbanans mätningar (skjutbana/docs/COLOR_GUIDE.md): kameran ser nästan bara grönt,
nivå = 16·R^2.2 + 115·G^2.2 + 35·B^2.2 + 37 (R, G, B 0–1). ≥ 120 där skott landar är bra, under 80 svårt.
Undvik bakom mål: svart och mörka färger, mörkrött, rent rött, blått, magenta, lila, mörkt trä, mörkgrönt, fina
mönster. Använd ljust: vitt, ljusgrått, gult, grönt, cyan, pastell; röda saker med G ≥ 120.
Banorna byggs med de färgerna (demos/pang/tools/banlib.py kontrollerar dem); `tools/range_color_check.py` mäter
färdiga bilder. Färglagret är en extra säkerhet för mörka världar, inte ersättning för rätt färger.

## Skjutbanan

Skjutbanans sida (adaptern) ligger i skjutbanan som `content/games/worldscript_game.py` med raden `pang2` i
`content/menu.json`; källan finns här i `integrations/skjutbana/worldscript_game.py`. Prova utan hårdvara:

    PYTHONDONTWRITEBYTECODE=1 SKJUTBANA_DESKTOP_PREVIEW=1 python3 integrations/skjutbana/try_adapter.py

## Rörelse under skottet

Värdens kamera hittar hålet genom att jämföra bilder före och efter skottet. Allt som rör sig i bilden då kan se ut
som ett hål. Frysningen stoppar allt från det att skottljudet kommer fram. Det som rörde sig strax före skottet
(fallande skärvor, en gungande lampa, rök, vattenstråle) syns fortfarande i jämförelsen; PANG2! håller därför
efterförloppet kort. Detta måste provas med riktiga skott.
