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
| `--window X,Y,B,H` | ramlöst fönster med klientytan exakt där (skrivbordets bildpunkter), t.ex. värdens kalibrerade spelyta; med `--stdin-shots` även alltid överst (ett klick i värdens fönster under döljer inte spelet) |
| `--stdin-shots` | läser skott och kommandon på stdin (`engine/player/remote_shots.gd`) |
| `--still` | stillbild: inga ständiga animationer (om värdens kamera ser rörelse som hål) |
| `--colorsafe <val>` | färglager över hela bilden så att en kamera ser kulhål (`engine/presentation/colorsafe.gd`), samma formel som skjutbanans colorsafe |
| `--debug` | visar debugtexten (annars dold i demon med `player.hud = false`) |
| `--bana N` | PANG2!: börja på bana N (1 = första) |

## stdin (en rad per meddelande, ASCII)

| rad | betydelse |
|---|---|
| `SHOT <t> [ålder]` | ett skott hördes för `ålder` sekunder sedan (högst 0,5; längre räknas som 0,5). Bilden fryses i `FREEZE` sekunder (hela scenträdet pausas) och visar bilden som syntes `REWIND` sekunder före skottet, så att värdens kamera ser samma bild före och efter skottet och bara hålet skiljer. `t` loggas bara. |
| `HIT <x> <y> <b> <h> [id] [sim]` | träff i punkten (x, y) på en yta b × h (värdens spelyta, t.ex. 760 × 580). Läggs i kö medan bilden är fryst eller banan laddar, och skjuts sedan genom samma punkt i bilden. `sim` = 1 för simulerade träffar. Inget skottljud spelas (det har redan smällt på riktigt). |
| `FREEZE <s>` | frysningens längd i sekunder (standard 1,4; 0 = ingen frysning) |
| `REWIND <s>` | hur långt före skottet den frysta bilden är (standard 0,28 som skjutbanans skyttegrav; 0 = bilden när skottet kom fram) |
| `BLEND <s>` | frysbilden som medelvärdet av de sparade bilderna inom ±s/2 kring REWIND (0 = en bild). Värdens kamera jämför med flera bilder före skottet; ett medelvärde ligger alltid mellan dem, så rörelse blir inget mörkt "hål" |
| `KEY <namn>` | en tangent från värdens fönster (LEFT, RIGHT, UP, DOWN, ENTER, SPACE, ...) |
| `LEAN <v>` | skyttens lutning, -1 (vänster) till 1 (höger), t.ex. från en Kinect. Spel som läser den (NATTRONDEN: vägval och kika runt hörn) tar den som färsk i 1 s; annars styr muspekaren |
| `DOT <x> <y> <b> <h> [r] [d]` | ett mörkt testhål (värdens projicerade provskott) överst i bilden, över frysbilden, som ett hål i duken; d = hur mörkt (0–1, andel svart över bilden), utan d helmörkt |
| `DOTS CLEAR` | tar bort testhålen |
| `MISS [id]` | ett skott som inte träffade något av spelets mål (värden avgjorde det mot `REGIONS`, t.ex. skjutbanans objektfråga): spelet räknar en bom, världen skjuts inte; köas som `HIT` under frysningen |
| `MARK <x> <y> <b> <h>` / `MARKS CLEAR` | hårkors på en punkt (värdens hålkontroll: där kameran ser ett hål i duken) / bort med dem |
| `SCAN 1 <frö>` / `SCAN 0` | värden söker hålen (skjutbanans grå skanningsrand ovanpå fönstret): den frysta bilden blir ett pausat VHS-band (olika för varje frö), en paussymbol och ett lågt knaster; bara utseende |
| `HOLD <s>` | frysningen står kvar minst så här länge till (medan värden söker), högst 3 s per rad; ignoreras om bilden inte är fryst (en sen HOLD fryser inte igen) |
| `HIT ... near=<mål-id>` | (efter koordinaterna, med eller utan id och sim) hålet ligger inne i det målets `REGIONS`-ruta: spelet med `set_near_target()` tar det målet om strålen går nära det (NATTRONDEN: kapslarna 0,3 m tjockare) |
| `LAG <s>` | projektorns visningsfördröjning (standard 0,05): en träff efter `SHOT` prövas mot spelets läge när skottet gick (SHOT:s ålder + LAG), för spel med rörliga mål |
| `QUIT` | avslutar. Stängs stdin (värden dog, kraschade eller avbröts) avslutar Godot på samma sätt, så att det ramlösa fönstret inte blir kvar överst |

## stdout

Rader som börjar med `[WS] ` är svar; allt annat är vanlig logg.

| rad | betydelse |
|---|---|
| `[WS] READY` | processen lyssnar på stdin |
| `[WS] PLAYABLE` | banan är byggd och går att skjuta på (skrivs igen efter varje ombyggnad) |
| `[WS] FROZEN <t> at <ms> rewind <ms> ms` / `[WS] THAWED` | bilden står still (och hur gammal den visade bilden är) / rör sig igen |
| `[WS] HIT <id> <kind>/<material> <u>,<v>` | träffen skjuten; vad kulan träffade först och var (andelar av ytan) |
| `[WS] MISS <id>` | en `MISS` räknad som bom |
| `[WS] DOTS <n>` | antal testhål som visas |
| `[WS] PAUSE board` | spelet pausar mellan två banor (NATTRONDEN): tavlan kan lappas. Värden räknar inga skott och skannar inte; Enter (`KEY ENTER`) eller en uppsträckt hand (Kinect) går vidare; efter 3 min (`brief_timeout_s`) går den vidare av sig själv. Värden skickar `SCAN 0` och `MARKS CLEAR` vid både PAUSE och RESUME |
| `[WS] PATCH light` | i pausen, när radion sagt sitt: värden kan lysa upp duken och visa hålen som ska lappas (skjutbanan: vit duk, röda ringar, en hand-ikon) |
| `[WS] VICTORY` | spelet är vunnet och slutkortet visas (NATTRONDEN: "DU ÖVERLEVDE!", omgångens siffror, "Grattis, du vann!"); inga fler skott räknas. Ett skott när kortet stått 9 s startar om spelet (kortet stängs) |
| `[WS] RESUME board` | spelet går vidare; tavlan kan ha ändrats, så värden tar en ny jämförelsebild innan nästa skott mäts |
| `[WS] REGIONS <w> <h> <n> [<id> <x> <y> <bredd> <höjd>]...` | spelets mål som syns och kan träffas nu, i fönstrets bildpunkter (spel med `regions()`: skjutprylar; pryljakt, som lägger den utpekade prylen först; framryckning, som lägger fienderna som siktar först); skrivs när de ändras, `n` = 0 utanför skjuttiden. En värd kan låta sin hålsökning leta där först (skjutbanans objektfråga); träffen skickas ändå som `HIT` |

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

Värdens kamera hittar hålet genom att jämföra bilder före och efter skottet. Allt som rör sig i bilden kan se ut som ett
hål. Därför sparar WorldScript de visade bilderna de senaste 0,9 sekunderna (var 30:e ms, en ring av texturer på
grafikkortet, kopierade där utan tillbakaläsning: ingen väntan i bildrutan) och visar under frysningen den bild som syntes `REWIND` före skottet: samma
bild som kamerans bilder före skottet såg (mätt: den frysta bilden är bildpunkt för bildpunkt lika den levande).
Skjutbanans skyttegrav gör likadant (assets/games/infinite_trench/3d/skjutbana_bridge.py). `WS_REWIND_PNG=fil` sparar den
frysta bilden för felsökning. Bilden lever som vanligt (tv-program, moln, linsreflexer): frysningen med bakåtspolning
gör att kameran ser samma bild före och efter skottet. Om provet visar falska hål där något rör sig: `--still`
(adaptern: `"still": true` i worldscript.json) sätter den globala shaderparametern `ws_still` = 1 och stänger av de
ständiga animationerna (tv:n står på sjön, inga moln, beloppen står still). Mätt i PANG2! med `--still`: ingen
bildpunkt ändras mellan två bilder när ingen skjuter. Efter en träff (mätt i PANG2!): stilla efter 1 s
(tv:n) till 2 s (väggen: puts och damm faller); spelet låter kronbeloppen stå still i värdläge (rörlig text med
mörk kontur liknar hål). Hur väl det fungerar med riktiga skott och kamerans fördröjning ska provas på banan.
Kamerans läge sparas med varje bild. Träffen räknas från där kameran stod när skottet gick (smällens ålder plus
LAG, samma tid som spelets fiender prövas mot), inte där den står när träffen kommer. Det gäller när kameran rör sig
(rälsspel, lutning).

**Rörliga mål (LAG):** en `HIT` efter `SHOT` bär skottets ålder (SHOT:s ålder + `LAG`, projektorns fördröjning,
standard 0,05 s) till `main.shoot_at(..., age_s)` och spelets `intercept(origin, riktning, age_s)`. FRAMRYCKNING
prövar då träffen mot där fienderna var när skottet gick (de sparar sina lägen en sekund bakåt); utan det hinner en
springande fiende (2 m/s) flytta sig 0,2-0,3 m, ungefär ett huvud.

