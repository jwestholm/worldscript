# Skjutbanan + WorldScript: plan framåt (2026-12-28)

Två produkter som kan användas tillsammans men inte beror på varandra:

- **WorldScript** gör världar och spel ur text och tal (Godot, deterministiska generatorer, inget nätverk i spelaren).
- **Skjutbanan** hanterar skjutbanan: projektor, kamera, mikrofon, kalibrering, hålsökning, menyn, spelen. Den kan använda
  WorldScript som världsmotor i stället för sina egna motorer (pygame 2D/2½D och skyttegravens ModernGL-3D).

Gränssnittet är [värdprotokollet](../host-protocol.md): skjutbanan startar `godot4 ... --window <spelytan> --stdin-shots`
och skickar `SHOT`/`HIT`/`KEY` på stdin; WorldScript svarar `[WS] ...` på stdout. Samma mönster som skyttegraven redan
använder, så skjutbanans kalibrering, kamera och detektor är orörda.

## Provet mot skjutbanan 30 december (projektorn på, utan vapen)

- **Kalibreringen** vid start: 24 markeringar, alla 192 prickar hittade, sparad.
- **Dagstestet** (`integrations/skjutbana/day_test.py`), som nu också har KRIGSSTIGEN:
  - Alla skott som kameran hittade fick sin träff i WorldScript inom 1 px (median 0–0,8 px per spel).
  - Alla 20 provskott mot spelens mål blev träffar i spelet (Skjutprylar 7/7, Pryljakt 7/7, Framryckning 6/6).
- **Mätfel i live_check, rättat:** skjutbanans inställningar läses relativt arbetskatalogen, så från WorldScripts
  katalog blev bildytan 800×600 i stället för den kalibrerade 760×580. Rutnätet visade därför 25 px fel, och målens
  punkter räknades om snett. live_check byter nu till skjutbanans katalog.
- **Vind och svalor stör kameran:** i KRIGSSTIGEN hittade kameran bara 3–5 av 15 skott. Den såg många förändringar
  lika starka som skottpricken: Säters vind 0,6 fick förgrundsgräset att vaja, och svalorna flög framför fasaden.
  Med vinden 0,1 och utan svalor blev det 9/9. FRAMRYCKNINGS gata har fått samma svaga vind.
  **Regel för skjutbanans banor:** inga små rörelser över hela bilden (vind högst cirka 0,15, inga fåglar framför
  målen).
- **Kvar: provskott på rörliga fiender.** Efter rättelserna träffar FRAMRYCKNING 5/6 och KRIGSSTIGEN 4/6. Missarna har
  en svag topp (17–18 mot 24–27): hålet hamnar på en soldat som rör sig. Utan tillbakaspolning (rewind_s 0) blev det
  sämre (1/5 två gånger), så 0,28 s behålls. Det som återstår sitter i skjutbanans skottsökning för rörligt innehåll.

### Frysbildens tidsläge (rewind 0,28 -> 0,38 s), 30 december förmiddag

- Skjutbane-Claudes prov (08:37–08:52): 2 falska träffar på 96 tysta kontroller (POP, FRAMRYCKNING) och 45/48
  prickar. Skjutbanans egna spel hade 0 falska.
- **Förklaringen är fördröjningen:**
  - Kameran jämför bilderna efter skottet med sina PRE-bilder, tagna 0,12–0,20 s före smällen.
  - Skjutbanans egna spel når kameran på cirka 0,11 s (latencyCheck, november). Därför visar PRE-bilderna det som
    ritades 0,23–0,31 s före, och 0,28 hamnar mitt i.
  - Godot-fönstret når kameran först efter cirka 0,22 s: frysbilden syns vid +0,23–0,28 s och SHOT kommer fram efter
    cirka 0,02 s.
  - Frysbilden ska därför vara cirka 0,28 + 0,11 ≈ 0,38 s gammal för att stämma med PRE-bilderna.
- **Jämförelse** med 16 prickar och 32 tysta kontroller per omgång:

  | | Prickar hittade | Falska träffar |
  |---|---|---|
  | POP, 0,38 | 16/16 | 0/32 |
  | POP, 0,28 | 14/16 | 0/32 |
  | FRAMRYCKNING, 0,38 | 16/16 | 1/32 |
  | FRAMRYCKNING, 0,28 | 16/16 | 1/32 |

  0,38 gäller nu i alla sex `worldscript.json` och som adapterns standard. Skjutbane-Claudes hela kontroll (`queue.sh`,
  09:25–09:40) med 0,38 gav 46/48 prickar och 1/96 falska träffar. Med 0,28 i morse blev det 45/48 och 2/96.
- **Kvar:** FRAMRYCKNINGS falska träff ligger på en fiende som rör sig, i båda lägena. Under de 0,22 s innan
  frysbilden når kameran är spelet levande, och den rörelsen ser kameran efter skottet. Det som hjälper är en kortare
  väg från Godot till kameran (bildkö, vsync), eller mindre rörelse kring skottet.
- **Rörelsespärren** (skjutbane-Claudes fynd): skjutbanans `render_motion` fångar pygame-ytan, som under
  WorldScript-fönstret står still. Spärren svarar därför "stilla" i stället för "vet inte". Jag provade att låta
  adaptern rita målens konturer där, 0,11 s fördröjda (`motion_regions`):

  | FRAMRYCKNING | Provskott på fiender (träffar) | Falska träffar |
  |---|---|---|
  | Konturer av | 12/12 | (1/32 sedan förut) |
  | Konturer på | 5/11 | 1/32 |

  En gående fiende flyttar sig så långt under spärrens fönster att även kroppens mitt räknas som rörd, så riktiga
  träffar ströks. **Av som standard**; kvar som tillval för en smartare spärr. Med 0,38 träffade provskotten på fiender
  12/12 (med 0,28: 5/6, 5/6, 6/6).
- **Frysbilden som medelvärde och 0,35 s (eftermiddagen):** skjutbane-Claude visade att täthetssökningen bara
  använder POST-bilder som är minst 0,35 s gamla, och då syns redan frysbilden. Det är alltså inte rörelse efter
  smällen som ger de falska träffarna. Det är att PRE består av tre bilder över cirka 80 ms medan frysbilden är en
  enda bild, och att 0,38 var något för tidigt: bildmatchningen gav −0,19 s mot PRE-snittet −0,15.
  - `BLEND <s>`: frysbilden blir medelvärdet av de sparade bilderna inom ±s/2. Ett medelvärde ligger mellan bilderna,
    så en kant som rör sig blir inte mörkare än PRE.
  - FRAMRYCKNING, 16 prickar och 32 kontroller per omgång:

    | Tillbakaspolning | Medelvärde | Falska träffar | Prickar hittade |
    |---|---|---|---|
    | 0,38 | 0,09 | 2/64 | 32/32 |
    | 0,38 | 0 | 3/64 | 31/32 |
    | 0,35 | 0,09 | 0/64 | 31/32 |

    Alla dagens körningar med 0,38 utan medelvärde: 7/176 falska träffar. Bildmatchningen med 0,35 och medelvärde:
    −0,145 och −0,139 s mot PRE −0,147 och −0,155, alltså mitt i.
  - **Ny standard: 0,35 s och medelvärde 0,09 s** (alla sex `worldscript.json` och adapterns standard). Hela kontrollen
    på alla sex spelen (10:46–11:01): 47/48 prickar, 0/96 falska träffar. Jämför med 0,28 (45/48, 2/96) och 0,38
    (46/48, 1/96). Fyra omgångar till av FRAMRYCKNING (11:02–11:19): 0/128 falska träffar och 64/64 prickar. Totalt i
    FRAMRYCKNING med det nya läget: 0/208 falska och 103/104 prickar, mot 6/160 med 0,38 utan medelvärde
    (Fishers exakta test, ensidigt, p ≈ 0,006).
- **Godots bildkö (`--present mailbox`) gav ingen mätbar vinst.** Bildmatchningen flyttade sig cirka 10 ms. I POP
  syntes frysbilden 0,2 s senare, med en falsk träff och två missade prickar, troligen för att grafikkortet ritar så
  fort det kan. Av som standard.
- **DOT bär nu mörkheten** (`DOT x y b h r d`, svart med andelen d över bilden, som skjutbanans graderade provhål).
  Graderade känslighetsprov går alltså att göra på WorldScript-spelen.

## Förmiddagen 28 december

- **KRIGSSTIGEN ligger i skjutbanans meny** (skjutbanan `0cdb77b7`). Provat genom adaptern: spelbart efter ca 16 s
  (Säter är stor), fyra provträffar exakt där de skickades.
- **Röst: "skapa spel <mening>"** i menyn gör ett WorldScript-spel av meningen (skjutbanan `60f4db79`, WorldScript
  `9e923be`). Säg "Spelet", sedan till exempel "skapa spel tre fiender som gömmer sig vid sjukhuset i Säter".
  - Det frågar alltid Ja/Nej och visar vad som hördes.
  - Det gäller bara i menyn: spelen är döva medan man skjuter, som förut.
  - Röstens självtest: 16 ok, varav två nya för detta. Provat hela vägen genom adaptern med en mening (inte med
    mikrofonen än).
- **Provet med kameran:** skjutbanan startades 09:20, men kalibreringen hittade inga markeringar och kamerabilden är
  helt svart (25 bilder/s, alla pixlar 0). Projektorn verkar inte vara tänd. En vakt tar en kamerabild var 30:e
  sekund; när bilden blir ljus startar den om skjutbanan för kalibrering och kör `day_test.py`.

## NATTRONDEN, zombiespelet (30 december)

Skräck på räls i WorldScript. Story, regler och banor: [demos/nattronden/DESIGN.md](../../demos/nattronden/DESIGN.md).

- **Bana 1 (Norrbacka skola)** är byggd: `demos/nattronden/tools/mk_skolan.py` skriver världen och demot.
  - Spelet heter `game.nattronden` och zombien är kind `zombie`.
  - Skjutbanans meny har raden NATTRONDEN (`assets/games/nattronden/worldscript.json`, Kinect på, färglager mild).
- **Kinect:** värdprotokollet har `LEAN v`. Adaptern läser lutningen med `integrations/skjutbana/kinect_lean.py`
  (djupbild mot tom bana; bakgrunden sparad 30/12).
  - Riktningen (spegelvänd eller inte) är inte provad med en skytt i banan än.
- **Kameran vid träffen:** remote_shots sparar kamerans läge med varje bild. Träffen räknas från kamerans läge när
  skottet gick, eftersom kameran rör sig i ett rälsspel.
- **Prov på banan 30/12:**
  - I det första mörka klockslaget såg kameran inga testhål (nivå under 50 på det mesta). Zombierna blev ljusa och
    fick eget ljus, och rummen blev ljusare.
  - Testhål på stående zombier gav 3 av 6 hittade, alla inom 1 bildpunkt. Missarna låg på de mörkröda såren mitt
    på bröstet, som nu är ljusa och flyttade åt sidan.
  - Slumpvisa hål i mörka partier hittas inte. Det som ska skjutas måste vara ljust (färgguiden).
- **Speltest utan bana:** `demos/nattronden/tools/speltest.py` (`--aim head|body|leg|mix`, `--lean left|right`,
  `--from-step N`). Hela banan klaras med båda vägvalen.

## Morgonrapport (28 december, skrivet under natten)

**Kort:** fem WorldScript-spel ligger i skjutbanans meny och går genom skjutbanans riktiga moduler i testriggen:
PANG2! (`pang2`), POP THE BALLOON 3D (`pop3d`), SKJUTPRYLAR 3D (`skjutprylar3d`), det nya PRYLJAKT 3D
(`pryljakt3d`) och FRAMRYCKNING (`framryckning`, fienderna hukar nu bakom skydden). Det som återstår är provet med
projektor, kamera och riktiga skott.

**När projektorn är på (ca 08:00):**

Allt utan vapen i ett svep (ca 6 minuter, åtta steg, tabell på slutet):
`cd /home/jw/skjutbana/skjutbana && python3 /home/jw/worldscript/integrations/skjutbana/day_test.py`. Torrkört i
natt med `--dry`: alla åtta stegen OK. Stegen var för sig:

1. `python3 integrations/skjutbana/live_check.py` (PANG2!). Kontrollera först att `[WS] WINDOW` i loggen visar
   spelytans läge och storlek utan `FEL`. Nio provskott utan vapen: skjutbanans träff mot
   WorldScripts `[WS] HIT`.
2. Samma sak med `--game pop3d`, `--game skjutprylar3d`, `--game pryljakt3d` och `--game framryckning`.
3. `--game skjutprylar3d --targets --n 7`: provskotten hamnar mitt på burkarna i stället för i rutnätet. Med
   `--game pryljakt3d --targets --n 7` väntar provet på pilen och skjuter på den utpekade prylen (en hel omgång).
4. Objektläget: lägg till `"object_regions": true` i skjutbanans `assets/games/skjutprylar3d/worldscript.json`
   (eller `pryljakt3d`) och kör punkt 3 igen. Jämför `game` i raderna; skjutbanans terminal visar
   `[WORLDSCRIPT] objektfrågan: ...`. Torrkör gärna först: `python3 integrations/skjutbana/live_check_dryrun.py
   --game pryljakt3d --targets --n 7`.
5. Sedan riktiga skott, i ordningen under "Dagens prov".

**Torrkört:** `integrations/skjutbana/live_check_dryrun.py` kör samma prov mot en låtsasskjutbana (samma API, kameran
svarar alltid rätt). Det hittade två fel i `live_check` som hade fällt provet i morse, och båda är rättade: loggen
skrivs om när ett spel startar (provet väntade förgäves på `PLAYABLE`), och medianen kraschade. Nu går pang2, pop3d,
skjutprylar3d, pryljakt3d och framryckning igenom torrkörningen (`day_test.py --dry`: åtta steg, alla OK).

**Nytt i natt:**

- **POP THE BALLOON 3D:** skjutbanans ballongspel med samma regler. Ballongerna är riktiga och spricker i bitar med
  en smäll (ljudreceptet `pop`). Träffen prövas där ballongen var när skottet gick. Mätt i bilden: ballongen ligger
  2 px från träffytan på 19 px radie.
- **SKJUTPRYLAR 3D:** sju prylar i verklig storlek på ett bord 20 m bort. Burkarna bucklas och flyger, flaskan
  krossas och vattnet rinner ut på bordet. Kantregeln som originalet: kulhålets kant (4,5 mm på duken) räcker.
  Provat i motorn: 2 px utanför burken räknas, 6 px utanför gör det inte.
- **PRYLJAKT 3D (nytt, mål dyker upp):** samma bord och prylar som SKJUTPRYLAR, men en orange pil pekar ut en pryl i
  taget, och den ska träffas innan tiden går ut. Fartbonus, tiden krymper 0,3 s per träff, två spelare.
  - Pilen står still och blinkar inte, så att kameran inte ser rörelse vid målen. Klockan står medan bilden är fryst.
  - Provat i motorn genom värdprotokollet: en hel match med träff, fel pryl, bom och för sent gav rätt poäng och text.
  - Ljusrapporten: 51-96 % bra, ingen vy markerad. Målen går till objektläget som i SKJUTPRYLAR.
  - Granskad av en fristående agent, och allt den hittade är rättat. Det viktigaste fyndet: skjutbanan säger till om
    skottet upp till en halv sekund efter smällen. Nu bedöms skottet vid sin verkliga tid, så ett skott strax före
    tiden räknas och ett skott före pilen blir FÖR TIDIGT.
- **FRAMRYCKNING:** fienderna hukar en stund bakom varje skydd innan de reser sig, siktar och skjuter. Det är ett
  steg mot krigsstigen i Säter. Riggen har fått ett huk-läge: huvudet går från 1,85 till 1,14 m, fötterna står kvar.
  Bakåtspolningen sparar nu kroppens kapslar, inte bara läget, så att träffen prövas mot den form fienden hade vid
  smällen. Spelet berättar sina fiender för skjutbanan (`[WS] REGIONS`), så att objektläget och
  `live_check.py --targets` fungerar här också. Torrkört: 6 av 6 träffar i kroppen. Träffzonerna syns: armträff
  och geväret faller till marken, benträff och knäet viker sig innan fienden faller, huvudträff och den faller direkt.
  I text till spel styr "gömmer sig" och "står öppet" hukandet.
- **KRIGSSTIGEN:** första stoppet på krigsstigen i Säter, se avsnittet längre ner. Inte i skjutbanans meny än.
- **Grafik:** lövträdens stammar har tolv sidor i stället för sex (kanterna syntes i skjutbanans vyer), och barken har
  ett mönster: tvärstreck på björken, sprickor på mörk bark. Samma träd på samma plats i alla världar. Bänken i skogen:
  110,9 -> 108,8 bilder/s.
- **Träffsäkerhet:** Godots `project_position` tar inte med skjutbanevyns förskjutning; felet var 371 px i testets
  geometri. Det rättas med `RangeView.point`, som förvärmningen och PANG:s spårljus också använder nu.
- **Förstörelsen:**
  - Pölen ur en krossad flaska svävade i luften, eftersom den landade på flaskans egen form. Det gällde också PANG2!.
  - Skott i marken ger miljöns material (`ground_material`): jord i parken och skogen, sten i staden. Förut blev det puts.
  - Trägolv får plankor; grenen var tom sedan den skrevs. Det syns i alla världar med trägolv, Borgvattnet också.
- **Text till spel:** `tools/text_to_game.py` gör nu fem sorters spel ur en mening:
  - fiender
  - allt-går-sönder-rum
  - ballonger ("Ballongspel för två i en snöig park ...")
  - burkar ("Skjuta burkar på ett bord 30 meter bort, tre skott var, på vintern")
  - mål som dyker upp ("Prylar som dyker upp en i taget på ett bord 25 meter bort, fem sekunder, på hösten")
  - fiender vid Säters paviljong ("Tre fiender som gömmer sig och kommer ut ur sjukhuset i Säter")
  - `--selftest` prövar 18 meningar (exemplen och sådana som gått fel förut) plus antal, tider och hukande;
    körs i testsviten
  - Höst och vår var för mörka för kameran (16-27 % bra). Nu har hösten ljust halmgult gräs och våren sommarens ljusa
    gräs, både för burkarna och ballongerna (38-86 % bra, ingen vy markerad).
- **PANG2!:**
  - inga människor eller fiender någonstans, inte ens i tavlorna (banlib vägrar)
  - bilden lever (moln, linsreflexer, tv:n), med stillbild som reserv (`WORLDSCRIPT_STILL=1`)
  - vita golvhögtalare (de svarta syntes inte i kameran)
  - ljusare där kameran såg sämst
- **Kontroller:**
  - `tools/range_report.py` (kamerans syn per vy): inga vyer för mörka i något spel (sista körningen 07:03:
    44 vyer i menyns fem spel, 0 markerade; KRIGSSTIGEN också godkänd).
  - `tools/range_cuts.gd` (dukens plan skär inga föremål): 0 överallt.
  - Bänk PANG2! (vardagsrummet): 171 bilder/s i skjutbanans 760×580 (95 % av bildrutorna under 9 ms), 114 bilder/s
    i 1024×768. (En första mätning gav hälften, men då körde två kvarglömda Godot-fönster från en torrkörning i
    bakgrunden; det felet i torrkörningen är rättat. Jämförelsen med före nattens ändringar gjordes under samma
    förhållanden och visade ingen skillnad.)
  - Testerna: 435 ok, 0 fel (nu också text till spel: meningarna blir rätt spel).
- **Granskning:** en fristående agent granskade POP THE BALLOON 3D och SKJUTPRYLAR 3D. Allt den hittade är rättat:
  - fast frö
  - omstart från slutskärmen
  - sena skott
  - en kantregel som aldrig slog till
  - R som byggde två gånger, i SKJUTPRYLAR och POP THE BALLOON

  Två granskningar till under morgonnatten, av hukandet, bakåtspolningen och KRIGSSTIGEN. Allt de hittade är rättat:
  - fiender gick rakt genom en bil (nu kontrollerat i testsviten)
  - "krossa flaskor" blev burkspel i stället för PANG2!
  - "gömmer sig inte" gav långt hukande
  - provets sammanfattning räknade bom som träffar
  - en fiende som inte dykt upp kunde skjutas
- **Fönstret:** när WorldScript-fönstret blev ramlöst behöll fönsterhanteraren ibland fönstrets yttre mått. Då
  blev spelytan en fönsterlist (37 px) högre än den yta skjutbanan bad om, och bilden sträcktes lodrätt mot
  kalibreringen. Sett i 1024×768 på skrivbordet, inte provat på projektorn; skjutbanans 760×580 såg rätt ut i
  testriggen.
  - Godot ritade dessutom kvar i den gamla storleken när X-fönstret väl krympt. Därför sätts storleken nu genom
    rotfönstret, som ritytan följer.
  - Storlek och läge kontrolleras de första sekunderna och sätts om vid behov.
  - Till sist skrivs `[WS] WINDOW x,y bxh`. Står det `FEL` vägrar fönsterhanteraren, till exempel en docka där
    fönstret skulle ligga.
  - **Titta på den raden i `/data/skjutbana/worldscript_game.log` i morse.**
- **Objektläge för spel med mål** (av som standard, inte provat med kamera):
  - WorldScript skriver målens rektanglar (`[WS] REGIONS`), och adaptern ger dem till skjutbanan som träffytor
    med objektfrågan.
  - En bekräftad punkt i något mål ger `HIT` där; WorldScript avgör vilket mål, även där två måls rektanglar
    överlappar. Hade objektfrågan ingen bild av målen före skottet gäller den vanliga träffen. Annars `MISS`
    (nytt kommando).
  - Ett eko av samma skott (två ljudtoppar) får inget eget svar. Har WorldScripts yta inte spelytans form stängs
    objektläget av.
  - Det är samma väg som skjutbanans eget Skjutprylar, som enligt dess kod har 0 fel på 28 brädverifierade skott.
  - Utan objektläget söker skjutbanan hålet med täthetsmetoden över hela spelytan. Enligt koden ger den ofta inget
    svar, och då räknas skottet inte alls.
  - Självtest mot skjutbanans riktiga register: 22 kontroller, 0 fel. En andra granskning har gått igenom
    objektläget och fönstret, och allt den hittade är rättat. Skjutbanan `bd0bce4e`, `861a0109`, `66326211`.
- **Text till spel i skjutbanan:** adaptern kan få en mening i stället för ett demo (`WORLDSCRIPT_TEXT`) och bygger
  spelet själv. Provat: "Prylar som dyker upp en i taget på ett bord, fyra sekunder, på våren" blev PRYLJAKT på våren.
  **Beslut behövs:** röststyrningen tar i dag ingen fritext, med flit. Se "Tal" under "Text/tal -> nytt spel".
- **Todo:** spegeln kan visa personen framför duken (Xbox Kinect), valfritt per demo eller spegel.

**Frågor till dig:**

1. ~~KRIGSSTIGEN i skjutbanans meny?~~ Ja, inlagd.
2. ~~Fritext i röststyrningen?~~ Ja: "skapa spel <mening>" i menyn, med Ja/Nej.
3. Ska `dev` till `main` (och HTC)? Inget är pushat.

**Commits och grenar:**

- Skjutbanan `dev`, bland annat:
  - 12a25c2b, c511000b, 290609b6
  - 223be660 (pop3d), 96a3a881 (skjutprylar3d), 76e9b38e (pryljakt3d)
  - bd0bce4e, 861a0109 och 66326211 (objektläget i adaptern), 179d3fd8 (mening i stället för demo)

  Ändringarna gäller bara menyn, `assets/games/*` och `content/games/worldscript_game.py`. Andras ändringar i
  arbetskatalogen är orörda, och inget är pushat.
- WorldScript `dev`: adaptern pekar på `/home/jw/worldscript`, alltså `dev`. `main` är inte pushad.

Översiktsbild över alla banor och spel (20 rutor, PRYLJAKT, årstiderna och KRIGSSTIGEN med):
`/tmp/claude-1000/s/465484569513/scratchpad/oversikt.png`. Den ligger i en tillfällig mapp och kan försvinna vid
omstart.

## Läget (natten 27-28 december)

Klart och incheckat (worldscript `dev`, skjutbanan `dev`):

| del | var |
|---|---|
| PANG2! i skjutbanans meny | skjutbanan `content/menu.json` (`pang2`), `content/games/worldscript_game.py` |
| värdprotokollet: SHOT (frys), HIT (skott genom punkten), KEY, FREEZE, REWIND, QUIT | `engine/player/remote_shots.gd`, `docs/host-protocol.md` |
| frys med bakåtspolning: bilden från 0,28 s före skottet visas i 1,4 s (som skjutbanans `hit_freeze` och skyttegraven) | samma; mätt bildpunktsidentisk med den levande bilden, ~0 ms per bildruta |
| färglager (skjutbanans colorsafe-formel som skärmshader) | `engine/presentation/colorsafe.gd` |
| färgregel för banor (skjutbanans kameramodell, COLOR_GUIDE.md) | `demos/pang/tools/banlib.py`, `tools/range_color_check.py` |
| banor, vänster/höger pil byter | `content/games/pang/game.gd`, `demos/pang/demo.json` |
| testrigg mot skjutbanans riktiga moduler (menyn -> GameScene -> adaptern -> WorldScript -> träff) | `integrations/skjutbana/try_adapter.py --menu pang2` |
| tio banor (lägenhet, studentetta, familjekök, villa, kontor, sommarstuga, hotell, kafé, festvåning, butik), alla genom färgregeln | `demos/pang/tools/banor_*.py`, `demos/pang/worlds/` |
| skjutbanans provskott (testShot) syns över WorldScript-fönstret (`DOT`) | adaptern, `remote_shots.gd` |
| kontroll utan vapen på riktiga banan: nio provskott, jämför skjutbanans träff med `[WS] HIT` | `integrations/skjutbana/live_check.py` |
| bilden lever (användaren: "små rörelser ... ljus shadings, glensflare, något visas på tvn"): moln som drar förbi, linsreflexer från lampor och fönster, tv:n med sjön, väderkartan och havet; stillbild bara med `"still": true` (`--still`) | `engine/presentation/light_life.gd`, `home_tv/screen.gdshader`, `remote_shots.gd` |
| dukens plan skär inga möbler (ett avskuret kylskåpshandtag syntes som en ljus strimma): `tools/range_cuts.gd`, 0 i alla banor | `tools/range_cuts.gd` |
| PANG2! utan människor och fiender: tavlorna landskap, huset 1912, abstrakt och botanisk affisch i nya smala ramar; banlib vägrar annat | `demos/pang/tools/banlib.py`, `picture` |
| fönstret alltid överst i värdläge | `engine/player/main.gd` |
| start till spelbar 20,6 s -> 10,6 s (väggkontrollen läste hörnpunkter från grafikkortet) | `engine/presentation/wall_check.gd` |
| **FRAMRYCKNING**, första fiendespelet: fiender rycker fram mellan skydd längs en bakgata, siktar (gult "!") och skjuter; tre vågor, tre liv; i skjutbanans meny | `demos/framryckning/`, `content/games/framryckning/game.gd`, skjutbanan `assets/games/framryckning/` |
| spelets krok `intercept`: spelet tar skottet före världen; fienden (`soldier`) har kroppen som kapslar | `engine/player/main.gd`, `content/kinds/hunter/rig.gd` |
| **POP THE BALLOON 3D**: skjutbanans eget ballongspel med samma regler (två spelare, blått/rosa, nedräkning, tre missar, powerups) men riktiga ballonger som spricker över en ljus sommarpark; träffen prövas där ballongerna var när det small; i skjutbanans meny (`pop3d`). Första 2D-spelet flyttat (steg 5 nedan) | `demos/ballonger/`, `content/games/ballonger/`, `content/kinds/party_balloon/`, skjutbanan `assets/games/pop3d/` |
| träffsäkerhet: Godots `project_position` tar inte med skjutbanevyns snedställda frustum; det ett spel ställer på en skärmpunkt hamnade fel när ögat inte är dukens mitt (371 px i testets geometri). `RangeView.point` rättar det; ballongerna mätta i bilden mot träffellipserna: 2 px fel på 19 px radie | `engine/player/range_view.gd`, test i `_test_range_view` |
| **SKJUTPRYLAR 3D**: skjutbanans Skjutprylar med riktiga prylar på ett bord 20 m bort (miniburk, läskburk, glasflaska, guldburk, nallebjörn, bönburk XXL, sardinburk; i verklig storlek, skala 1). Samma regler: fem skott var, poäng per mål, svitbonus, 5/5 +500, kantregeln (kulhålets kant räcker). Burkarna bucklas och flyger, flaskan krossas och vattnet rinner ut på bordet. Varje spelare skjuter vid en egen station (sex stationer som roterar mellan matcher). I menyn (`skjutprylar3d`). Andra 2D-spelet flyttat | `demos/skjutprylar/`, `content/games/skjutprylar/`, `content/kinds/tin_can/`, `content/kinds/target_stand/`, skjutbanan `assets/games/skjutprylar3d/` |
| förstörelsen: pölen ur en krossad flaska landade på flaskans egen form, som tas bort i slutet av bildrutan, och svävade i luften (gällde också PANG2!); skott i gräsmattan gav grått putsmärke (nu jord) | `engine/damage/breakables.gd` |
| `tools/range_report.py`: alla skjutbanevyer genom kameramodellen (PANG 30 vyer, 0 för mörka; ballongparken 67 % bra, 9 % mörkt) | `tools/range_report.py` |

Inte provat ännu: riktiga skott med projektor, kamera och mikrofon. Det är dagens första prov
(steg i `integrations/skjutbana/README.md`).

## Dagens prov (28 december), i ordning

0. Utan vapen: skjutbanan igång på projektorn, sen `python3 integrations/skjutbana/live_check.py` (startar PANG2!,
   nio provskott över spelytan, jämför skjutbanans träff med WorldScripts, ESC tillbaka). Visar att fönstret ligger
   rätt och att kedjan skott -> frys -> träff håller, innan någon skjuter.
1. Starta skjutbanan, välj PANG2!. Kontrollera att WorldScript-fönstret ligger exakt över spelytan (kalibreringens
   hörn): ett skott i tv:ns mitt ska ge `[WS] HIT ... home_tv/screen ~0.5,0.5`.
2. Tio skott på olika ställen (tv, lampor, glas, vägg, soffa). För varje: syns `FROZEN`, kommer `HIT`, stämmer u,v med
   hålet? Skjutbanans egen träffsäkerhetslogg + `/data/skjutbana/worldscript_game.log`.
3. Falska träffar? Om kameran hittar "hål" där inget skott gick: titta på `rewind` i FROZEN-raden och prova
   `WORLDSCRIPT_REWIND_S` 0,2-0,4. Hittar den hål där något rör sig (tv:n, en reflex, molnljuset): stillbild med
   `WORLDSCRIPT_STILL=1` (eller `"still": true` i skjutbanans `assets/games/pang2/worldscript.json`).
   Om hål missas på mörka ställen: `WORLDSCRIPT_COLORSAFE=mild`.
4. Byt bana med piltangenterna; ESC tillbaka till menyn.
5. POP THE BALLOON 3D (`live_check.py --game pop3d` först): två skyttar turas om. Skott under nedräkningen räknas inte (som originalet), `[POP]`-raden i
   loggen visar varje skott (resultat, punkt, ålder). Jämför med originalet (`pop_the_balloon`) sida vid sida.
6. SKJUTPRYLAR 3D (`live_check.py --game skjutprylar3d`): stilla mål på 20 m, alltså rent träffsäkerhetsprov.
   Små mål (miniburken är 5 cm bred: ~1,6 cm på duken, ~20 px; kulhålet 4,5 mm): `[PRYL]`-raden visar träff eller miss och vad skottet tog.
   `[PRYL] kantträff` betyder att kantregeln avgjorde. Jämför sedan med objektläget
   (`WORLDSCRIPT_OBJECT_REGIONS=1`). Där avgör skjutbanans objektfråga mot målens rektanglar varje skott, som i
   skjutbanans eget Skjutprylar. Utan objektläget söker skjutbanan hålet över hela spelytan.
7. PRYLJAKT 3D (`live_check.py --game pryljakt3d --targets --n 7`): provet väntar på pilen och skjuter på den
   utpekade prylen; sammanfattningen visar spelets utfall (träff, bom, fel pryl, för sent). Skarpt: snabbhet räknas,
   och skottets tid bedöms vid smällen (SHOT-raden har åldern), inte när skjutbanan säger till.
8. FRAMRYCKNING: `live_check.py --game framryckning`, sedan `--targets --n 6` (provskott på fienderna; de som
   siktar först, målet läses om precis före skottet), sedan skarpt. Rörliga mål: här gör frysningen med
   bakåtspolning verklig nytta (fienderna rör sig mellan skotten). Träffen prövas mot kroppens form för skottets
   ålder sedan, även när fienden reser sig ur huk. Objektläget passar inte här (bildjämförelsen ser fiender som
   rör sig) och är av för `framryckning`; låt det vara så. Om kameran ser falska hål där fienderna gick:
   bakåtspolningen stämmer inte med kamerans fördröjning (prova `WORLDSCRIPT_REWIND_S`).

Risker att se efter i provet:

- **Kamerans fördröjning mot bakåtspolningen** (0,28 s, skjutbanans värde): stämmer den inte ser kameran skillnaden
  mellan den levande bilden och den frysta som hål. Bilden lever nu (tv, moln, reflexer), så felet kan synas även
  mellan skotten; då `WORLDSCRIPT_STILL=1` (stillbild, mätt: ingen bildpunkt ändras när ingen skjuter).
- **Starttiden** ~11 s till spelbar (bygget ~3 s, resten Godot och förstörelsen). Bytet av bana med pilarna tar ~4 s.
- **Sommarstugan** är tyngst (400 000 trianglar, enstaka bildrutor 30-50 ms). Påverkar inte träffen (frysningen
  visar bilden från ringbufferten) men syns som ryck.

## Motorbytet: 2D, 2½D och 3D -> WorldScript

Steg för steg, varje steg ett spel som går att skjuta på innan nästa börjar:

1. **PANG2!** (nu): hela hem som går sönder; `PHYSICAL_COORDINATE` (skjutbanans detektor ger punkten).
2. **Generisk WorldScript-adapter** (klar i natt): samma `worldscript_game.py` för vilket WorldScript-demo som helst;
   menyradens `path` pekar på en mapp med `worldscript.json` (demo, colorsafe, freeze_s, rewind_s). Ett nytt spel =
   en mapp + en rad i menu.json + ett demo i WorldScript.
3. **Träffytor från WorldScript** (klart i natt som tillval, objektläget):
   - WorldScript skickar skärmrektanglar för mål (`[WS] REGIONS ...`), och adaptern ger dem skjutbanan via
     `get_hit_regions()` med objektfrågan, som skjutbanans Skjutprylar.
   - Ett bekräftat mål ger `HIT`, annars `MISS`.
   - Provas mot kameran med SKJUTPRYLAR 3D (`WORLDSCRIPT_OBJECT_REGIONS=1`).
   - Hjälper spel med tydliga, stillastående mål, inte PANG där allt är mål. Rörliga mål (ballonger, fiender)
     behöver ytor som täcker var de var under kamerans bilder före skottet; det är nästa steg.
4. **Skyttegraven i WorldScript**: fiender, skyttegrav och mynningsljus i WorldScript; läget `SHOT_ONLY` med
   skyttegravens hålsökare under mynningsljuset (infinite_trench_holes.py) eller skjutbanans vanliga detektor.
5. **2D-spelen** (klart i natt: POP THE BALLOON 3D, SKJUTPRYLAR 3D och PRYLJAKT 3D, mål som dyker upp; sedan dart och tavlor) som WorldScript-scener; skjutbanans
   pygame-motor finns kvar så länge något spel behöver den.

Det som stannar i skjutbanan: kalibrering, kamera, hålsökning, ljud, menyn, LED, poäng och statistik. Det som flyttar
till WorldScript: bild, värld, fysik, förstörelse, fiender, spelregler som hör till världen.

## Krigsstigen i Säter (senare)

Ett spel i skjutbanan, inte ett spökdemo: man går (eller förs) längs en stig genom Säter-världen, fiender dyker upp,
rycker fram och skjuter tillbaka. FRAMRYCKNING (natten 28/12) är första steget: fiender, skydd, sikta-skjuta, liv,
vågor, träffzoner (huvud, kropp, arm, ben, var och en med egen reaktion) och fiender som hukar bakom skydden
(natten 28/12). **KRIGSSTIGEN, första stoppet** (`demos/krigsstigen/`, natten 28/12): FRAMRYCKNING framför
paviljongen i dagsljus, med fiender ur entrén och skydd på gården. Färgkontrollen godkänner vyn (66 % bra) efter att
solen flyttats bakom skytten, gräset blivit ljust och taket ljusare. Världen ärver Säter med två nya fält i motorn:
`add_layers` och `layer_params`. Torrkört: 6 av 6 skott frysta och träffpunkten exakt (0,2 px). Text till spel
känner igen Säter ("Tre fiender som gömmer sig och kommer ut ur sjukhuset i Säter" -> `demos/genererat/sater_fiender`). Saknas: stigen
(flera stopp efter varandra), en menyrad i skjutbanan och fiender som överlever en träff (haltar vidare). Närmast
skytten står stora stenblock (`structure.place` har fått `scale`); på bakgatan är vedlåren fortfarande bara 0,54 m
hög, så en hukande fiende syns över den. Behövs i WorldScript:

- fiender som kind/agent: gestalt, rörelse längs stig och skydd, "hinner skjuta" (en tid per fiende, synlig
  mynningsflamma innan, så spelaren hinner reagera), träffzoner (huvud/kropp), fall och skada
- stigen som kamerabana i steg: stå still vid varje stopp så kameran kan jämföra bilder (frysningen gör resten)
- regler: liv, tid, poäng; skjutbanan sköter träffarna som i PANG2!

## Text/tal -> nytt spel (största målet)

"Jag vill ha två fiender som rycker fram i en skitig stadsmiljö, vi ska bekämpa dem innan de hinner skjuta oss."
WorldScript gör redan världar ur text (dokument -> generatorer -> värld). Det som saknas för spel:

1. **Spelmallar** i WorldScript: "fiender rycker fram" (FRAMRYCKNING finns: game_data med vågor och vägar),
   "allt går sönder" (PANG2!), "ballonger" (POP THE BALLOON 3D, klar), "burkar" (SKJUTPRYLAR 3D, klar), "mål dyker
   upp" (PRYLJAKT 3D, klar).
   En mall har parametrar (antal fiender, tempo, tid innan de skjuter, miljö) och regler i `game.gd`.
2. **Från mening till parametrar**: tolka meningen till ett speldokument (mall + parametrar + värld), deterministiskt
   när dokumentet väl finns. Prototyp utan AI: `tools/text_to_game.py` gör båda mallarna. Fiender: bakgatan med
   antal, vågor, liv och tempo (`demos/genererat/tva_fiender`). Allt går sönder: rummen ur
   `demos/pang/tools/rumsmallar.py` i den ordning de nämns, storlek, väggfärg, köksluckor, tv, lampor, växter
   (`demos/genererat/min_lagenhet`: "En stor lägenhet med vardagsrum, kök och sovrum där allt går sönder, gröna väggar
   och mycket lampor" gav tre möblerade rum som går att spela). Ballonger: antal, färger (ljusa nyanser kameran ser,
   röd blir korallrosa), tid, missar, fart, storlek och årstid i parken (`demos/genererat/vinterballonger`:
   "Ballongspel för två i en snöig park med gröna och gula ballonger, 15 var, snabba, fem missar"; 90 % bra för
   kameran). Miljön ("skitig stadsmiljö") väljer värld och åldring (smuts, grafitti finns redan).
3. **Färgregeln och skjutbanans krav i varje genererad värld** (banlib-regeln flyttas in i världsbyggaren som en kontroll).
   Första steget klart: `tools/text_to_game.py --check` kör ljusrapporten på det nya demot och ger slutkod 1 om en vy
   är för mörk för kameran. Alla genererade demon klarar den nu.
4. **Tal**: skjutbanan har redan röststyrning (kb-whisper); den skickar texten till WorldScript, som bygger demot;
   adaptern startar det. Adapterns del är klar: `"text"` i `worldscript.json` eller `WORLDSCRIPT_TEXT` bygger spelet
   ur meningen och startar det (provat i testriggen). Kvar: att röststyrningen skickar texten. Det kräver ett
   beslut: skjutbanans röstpolicy (`voice/policy.py`) är medvetet "default-deny", med kommandon ur en vitlista och
   ingen fritext, och den lyssnar inte alls under skjutning. Förslag: ett eget menyval "Säg ett spel" som bara tar
   emot en mening (efter "spelet ..."), visar vad WorldScript förstod ("PRYLJAKT, 7 prylar, våren") och startar
   först efter "ja".

## Prioritet

1. Träffsäkerheten i skjutbanan (dagens prov, frysningen, färgerna).
2. Att WorldScript kan skapa sådana spel (mallar, fiender).
3. Fler världar och snyggare grafik.

## Källor för banornas inredning och priser (webbsökning 27 december)

Kök och vardagsrum: byggahus.se (köksstrender), boio.se/guide/koksinredning-stilval-2026, boconcept.com (nordiskt ljus),
houzz.se (skandinaviska vardagsrum). Priser: ikea.se (SÖDERHAMN 7 295 kr, FRIHETEN 6 495 kr, DYVLINGE 1 795 kr, LACK 249 kr),
pricerunner.se och elgiganten.se (55-tums tv 4 400-9 000 kr), konsumenternas.se (värdera saker), byggahus.se (glasbyte),
försäkringsbolagens pressmeddelanden och KTH (vattenskador).
