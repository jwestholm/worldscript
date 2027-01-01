# WorldScript

**Game as document:** världar beskrivs som läsbara recept (JSON). Deterministiska generatorer gör om recepten till en logisk layout, och Godot presenterar och spelar den. Ingen AI behövs när spelet körs.

Nu: **E0.2 – motor och bibliotek.** Demot *Skogen vid stugan*: nordisk skog med stig och glänta, en gård med två stugor (falurött med vita knutar, rök ur skorstenen och ljus i fönstren) och en mörkblå kombi med svensk skylt, en skogsväg, ett jakttorn och en jägare som går omkring och vinkar när du kommer nära. Det finns åtta årstider. Se [docs/plan/WorldScript-masterplan-5.md](docs/plan/WorldScript-masterplan-5.md) och [ADR 0003](docs/adr/0003-motor-bibliotek-varld-demo.md).

### Demo: Säters fasta paviljong (interiörer och ljud)

En gång genom ett övergivet mentalsjukhus: Säters sjukhus fasta paviljong (Ture Stenberg, 1912, stängd 1989, brandskadad 2002, riven 2023). Exteriören är gjord efter foton. Planlösningen är en rekonstruktion, se [ADR 0004](docs/adr/0004-byggnader-interiorer-ljud.md). Turen går från entrén genom hallen och korridorerna, in i celler, salen, badrummen och dagrummet, uppför trappan till övervåningen med brandskadan och isoleringscellerna, och ner i kulverten och pannrummet (cirka 9 minuter). Ljudet syntetiseras i motorn: fotsteg per golv, vind, drön, efterklang efter rummets storlek, och händelser i andra rum (smällar, knarr, steg, knackningar, en speldosa, viskningar bakom dig).

```bash
godot4 --path . -- --demo res://demos/sater/demo.json          # gå själv (ficklampa: L, ljud av/på: M)
godot4 --path . -- --demo res://demos/sater/demo.json --tour   # guidad promenad genom huset
godot4 --path . -- --demo res://demos/sater/demo.json --tour --audio-log --audio-record /tmp/sater.wav
```

Huset spökar ur en bank med 141 händelser (`content/haunts/asylum.json`): kranar som börjar rinna, en spegel som immar igen inifrån medan ett ansikte och två händer trycks mot glaset från andra sidan, någon som står alldeles bakom en i den höga väggspegeln, ens egen spegelbild som inte vänder sig bort när man tittar åt sidan utan står kvar och stirrar, lampor som gungar, böcker som faller, stolar som skrapar, dörrar som går igen, skuggor förbi fönstren och ner för källartrappan, och ljud bakom en som får kameran att snurra runt och söka med lampan. Mannen står en bit bort och tittar, kommer närmare för varje gång och rör sig bara när man inte ser honom; i källaren rusar han. Dörrar man har gått förbi kan ha bytt läge när man kommer tillbaka. Våta fotspår av bara fötter kommer gående mot en och stannar framför en; en stol står närmare varje gång man tittar bort; något kravlar inuti väggen; någon skriver i imman på rutan från utsidan, och bakom en står det plötsligt skrivet i blod. Under en stängd dörr tänds ett ljus och två fötters skuggor stannar bakom den; taklamporna längst bort i korridoren tänds en i taget och kommer närmare; en gammal väggtelefon ringer, tystnar när man kommer fram och ringer sedan i rummet man nyss gick förbi. Under ett lakan ligger någon som sitter upp när man tittar bort; en blek hand vid sängkanten rycks in under sängen när ljuset träffar den; när något är nära blir det kallt och andedräkten syns; något går genom lampans ljus och bara skuggan syns på väggen; handavtryck kryper över taket mot en och stannar rakt ovanför; längre fram i korridoren hänger någon upp och ner i taket, och när lampan tänds igen är taket tomt; i pannrummet knackar det inifrån den kalla pannan, luckan glider upp, det glöder därinne och sotiga fingrar kryper ut över kanten; trycket på en stängd dörr går sakta ner, som om någon på andra sidan provar den. Runt kanten på en dörr som står på glänt kryper fingrar fram i huvudhöjd, från andra sidan, och håller tag. Det andas i ett plåtskåp, och dörren glider sakta upp; där hänger bara en gammal rock. I källaren slocknar lampan, och varje gång den tänds igen står någon närmare i kulverten. Längst bort i en mörk korridor kastar två ögon tillbaka lampans ljus, i huvudhöjd och lite på sned; de blinkar, och när man lyser rakt på dem är de borta och något springer barfota därifrån. En bit fram kryper något fort tvärs över golvet på alla fyra, med för långa armar och huvudet upplyft. Längst bort i korridoren studsar en gammal röd gummiboll fram ur mörkret, allt lägre och tätare, och rullar fram till ens fötter; långt borta fnissar ett barn (eller studsar bakom en och rullar förbi, ut i mörkret). Ficklampan glider ur handen, slår i golvet och blir liggande och lyser längs golvet; man tittar ner på den, och genom ljuskäglan går ett par ben förbi. Ett steg som inte kan göras där man står (ingen vägg, inget golv) avbryter händelsen. En låst dörr med sprejat titthål (TITTA INTE IN) bjuder in en att lysa in. Det slumpas, så ingen tur blir den andra lik. Ibland är det tyst länge, ibland händer mycket på en gång. `--haunt-log` skriver ut vad som händer, och `--haunt-storm` gör det tätt (för att testa). `--haunt-verify <katalog>` går igenom alla händelser en och en och sparar bilder och en rapport. `--clip-log` (med `--tour`) skriver ut var turen går igenom väggar, föremål eller dörrblad, och `--time-scale 2` kör fortare. `--shot bild.png` sparar en bild och skriver kamerans läge som `--cam x,y,z,yaw,pitch` (så att bilden kan tas om); med `--tour-at T --shot-tour-t T2` tas den när turen nått T2 sekunder, så att samma bild blir samma varje gång, med turens egna händelser. Turen står still medan kameran reagerar på något; `--then-s W` väntar W sekunder till efter T2 och fångar reaktionen. `--tour-list` skriver turens segment och tider, `--list-kind <kind>` var föremålen av en sort står (med en `--cam` att titta på dem); båda avslutar själva. `--react` låter kameran vända sig mot händelserna även vid `--cam` (som på turen), för provbilder med `--haunt-fire`. `--geo-stats` skriver var trianglarna finns (per sort, multimesh: exemplar × mesh). `--quit-after N` avslutar efter N sekunder.

Rädslan (`engine/player/dread.gd`, demons `player.dread`) stiger av händelser, mörker, källaren och närheten till en gestalt: hjärtslag och andning, smalare och pulserande synfält, skakigare lampa, bildfel nära en närvaro (lampan fladdrar eller gröna ränder, tangent B växlar), och i källaren ringningar i öronen och huvudvärk. Andningen hörs alltid svagt; hjärtat först när det är farligt. Turen stannar ibland och lyssnar, tittar bakåt eller vänder sig om, och stegen följer gången och underlaget.

Verktyg: `tools/kind_sheet.gd` visar valfri kind med olika parametrar bredvid varandra (till exempel handfat och badkar från 1912, 1950, 1970 och 2026 i olika skick; `_yaw` vrider, femte argumentet är kamerahöjden), och `tools/graffiti_sheet.gd` visar graffitistilarna. Se även `docs/graffiti.md` och `docs/var-hor-det-hemma.md`.

Turen går runt möbler och lådor och genom dörrar, aldrig genom väggar. På vägen öppnar den en celldörr, tittar in och stänger den. Finalen är i kulverten: lampan dör, någon springer mot en, och man flyr ut ur huset.

Väder: `--weather rain` eller `--weather storm` (eller menyn) ger regn som taket stoppar, och blixtar som lyser in genom fönstren med åska efter. Världen `sater_natt.json` (menyn: Värld) är Säter på natten i åska.

Hörlurar rekommenderas. `--mute` stänger av ljudet. Första starten syntetiserar ljuden på några sekunder, och sedan ligger de i cachen.

## Kör

Kräver Godot **4.6.3** (`godot4`), se [ADR 0001](docs/adr/0001-godot-4.6.3-forward-plus.md).

```bash
godot4 --path .                                  # spela demot (1024×768)
godot4 --path . --screen 1                       # på projektorn
godot4 --path . -- --tour                        # guidad tur, årstiden byts varje varv
godot4 --path . -- --season season.winter_slush  # starta i en viss årstid
godot4 --path . -- --world res://demos/skogen/worlds/skogen-vinter.json
```

**Ändra världsdokumentet och spara medan spelet kör, så byggs världen om** i bakgrunden. Den gamla världen ligger kvar tills den nya är klar. Om dokumentet är felaktigt visas felet, och den senaste fungerande versionen ligger kvar.

Styrning:
- WASD/pilar för att gå, klicka och använd musen för att titta, Shift för att springa.
- F för att flyga (Space/C för upp och ner), T för guidad tur, G för flygtur (`-- --tour flyg`).
- Y byter årstid, K byter tid på dygnet (gryning, dag, skymning, natt; `-- --time night`), N/Shift+N byter seed, Q byter kvalitet, 1–9 ger demots vyer.
- **Esc eller Start** öppnar menyn: värld, årstid, kvalitet, seed, vy, tur, helskärm, skärm, 3D, text och avsluta.
- F11 helskärm, F12 skärmdump (`shots/`), H döljer texten.
- V växlar 3D-läge (av som standard): röd/grön pappersglasögon (grön lins vänster), röd/cyan, eller radvis för passiva polariserade 3D-skärmar. Världen ritas en gång och ögonens bilder byggs ur djupbufferten (`engine/presentation/stereo.gd`); demots `stereo` {mode, disp_px, zero_m} och `--stereo <läge>` ställer det.

## Arkitektur

```text
demos/skogen/worlds/*.json ──► engine/pipeline ──► layout ──► engine/presentation ──► engine/player
   (världsdokument:             kör lagren med      (entiteter,   (stil = miljö + årstid,   (kamera, meny,
    lager, årstid, regler)      content/generators   ankare)       kinds ritar sig själva)  aktörer, regler)
```

| Lager | Mapp | Innehåll |
|---|---|---|
| Motor | `engine/core` | katalog (läser alla manifest i `content/`), schema, `hash32-v1`, layout |
| | `engine/world`, `engine/pipeline` | världskontext (höjd, reserverade ytor, ankare, rutter, ytor, fält) och världsbyggaren |
| | `engine/presentation` | stil, terräng, scenbyggare, atmosfär, geometrihjälpare, shaders, kvalitetsprofiler |
| | `engine/actors`, `engine/script` | aktörssystem och deklarativa regler |
| | `engine/world/structure.gd`, `engine/audio` | byggnaders väggar, golv, trappor och rum; procedurell ljudsyntes och ljudregissör |
| | `engine/player` | generisk spelare, läser ett demo-dokument |
| Bibliotek | `content/generators` | terräng, stig, glänta, gård, skogsväg, utplacering, skog, spridning, aktörer |
| | `content/kinds` | gran, björk, sten, buske, gräs, ormbunke, kvist, stig, skogsväg, stuga, kombi, jakttorn, jägare |
| | `content/generators/building.plan`, `interior.furnish`, `decor.graffiti`, `wall.perimeter` | byggnad ur planlösning, inredning per rumstyp, klotter, murar och rastgårdar |
| | `content/sounds`, `content/soundscapes` | 26 ljud, ljudlandskapen övergivet sjukhus och skog (fåglar på dagen, uggla på natten) |
| | `content/decorators`, `behaviors`, `seasons`, `daytimes`, `environments` | markvegetation, patrullera och hälsa, 8 årstider, 4 tider på dygnet (`time_of_day`), nordisk skog och park |
| Värld/demo | `demos/skogen` | `demo.json` (vyer, tur) och `worlds/*.json` |

Nytt innehåll är en ny mapp med `manifest.json` (id, typ, sammanfattning, taggar, parametrar med standardvärden) och ett skript, och motorn behöver inte ändras. Hela biblioteket kan skrivas ut maskinläsbart, som underlag för att framöver generera världar ur text:

```bash
godot4 --headless --path . -- --catalog /tmp/catalog.json
```

### Ett världsdokument i korthet

```json
{"schema_version": 3, "world_id": "skogen", "seed": "0x17", "size_m": 128,
 "environment": "nordic_forest", "season": "summer",
 "layers": [
   {"use": "terrain.heightfield", "id": "terrain"},
   {"use": "path.trail", "id": "trail"},
   {"use": "settlement.yard", "id": "yard", "params": {"beside": "trail"}},
   {"use": "vegetation.forest", "id": "forest", "params": {"tree_count": 600}},
   {"use": "actor.spawn", "id": "hunter", "params": {"kind": "hunter", "route": "trail", "behavior": "behavior.patrol_greet"}}],
 "rules": [{"id": "hunter_greets", "when": {"event": "player_near", "target": "hunter/0", "distance_m": 9},
            "do": [{"action": "call", "target": "hunter/0", "method": "greet"}], "cooldown_s": 25}]}
```

Senare lager undviker tidigare lagers reserverade ytor: skogen växer inte på stigen, på gården eller runt tornet. Om du tar bort ett lager påverkas inte de andra lagrens slump.

### Automatiska skjutdörrar

Lägg till exempel `{"floor":"g","at":[58,8],"w":1.6,"type":"sliding","state":"shut"}` i
`building.plan` under `doors`. Varje blad behöver plats längs väggen motsvarande halva
öppningens bredd. Dörren känner av kameran och synliga aktörer inom 2,5 m på samma
våning och börjar stängas efter två sekunder utan någon i närheten. Spel som skapar
egna figurer kan lägga deras `Node3D` i gruppen `sliding_door_activators`.

`state: "dead"` håller dörren strömlös och tyst vid `state_open` (0 är stängt, 1
helt öppet). `state: "stuck_half"` håller dörren halvöppen.

Spelskript kan anropa `main.audio.play_door_chime(at)` med en världsposition
(`Vector3`). För ett pling två meter bakom spelaren kan spelet exempelvis använda
`main.cam.global_position + main.cam.global_transform.basis.z * 2.0`.
Metoden tar även en valfri volym i dB och fungerar i världar utan ljudlandskap.

## Exportera (fristående, offline)

Kräver exportmallarna för 4.6.3 i `~/.local/share/godot/export_templates/4.6.3.stable/`.

```bash
godot4 --headless --path . --export-release "Linux" export/linux/worldscript.x86_64
export/linux/worldscript.x86_64              # samma flaggor som ovan, t.ex. -- --tour
```

Programmet är en enda fil på cirka 71 MB. Vid första start läggs alla världar ut i `worlds/` bredvid programmet, och de filerna är dokumenten: redigera och spara en, så byggs världen om. Skärmdumpar hamnar i `shots/` bredvid programmet.

## Redigera föremål

Starta spelaren med `--edit`, gärna tillsammans med `--world <fil>` för att välja vilket dokument som ska sparas.
Klicka för att markera ett föremål. En turkos låda visar markeringen och redigeringspanelen visar id, kind,
läge och vinkel. Tab växlar mellan synliga föremål nära pekaren.
Dra med vänster musknapp för att flytta markeringen vågrätt på samma höjd. Håll höger musknapp för att titta runt.
Använd WASD för att gå. Pilarna flyttar det markerade föremålet i världens x/z-led och Page Up/Down i höjdled
med 5 cm per tryck, eller 50 cm med Shift. Q/E vrider 15°, eller 90° med Shift.
Ctrl+Z ångrar den senaste ändringen och Ctrl+Y gör om den. Ctrl+S sparar och visar ”Sparat” i redigeringspanelen.

Världsdokumentets fält `edits` innehåller relativa ändringar per stabilt entitets-id, exempelvis
`"edits": {"inredning/bord": {"move": [0.05, 0, 0], "rot_deg": 15}}`.
Ändringarna appliceras efter generatorerna. Föremål med egna entiteter kan flyttas.
Byggnadsskal, dörrblad och markytor redigeras via sina generatorparametrar.

## Testa

```bash
godot4 --headless --path . --script res://tests/run_tests.gd
godot4 --headless --path . -- --dump-layout /tmp/layout.json [--seed 0x2a] [--world ...]
```

Facit ligger i `tests/fixtures/layout_hashes.json`. Det skrivs om bara när layouten ändras medvetet (`-- --update-fixtures`), och då ska `ENGINE_VERSION` höjas.

## Mät

```bash
godot4 --path . -- --bench 15 --quality 2   # vsync av; lägg till --vsync för att låsa
```

Resultat finns i [benchmarks/](benchmarks/).

Byggtiden per generator, kind och steg: `--build-profile`. Laddningszoner: demots `player.stream_radius_m` gör att
en tur bara bygger det som ligger inom radien från turens första kamerapunkt innan världen visas. Resten byggs i
bakgrunden medan filmen går (`--no-stream` stänger av det; bilder och `--frames` bygger alltid allt).
