# ADR 0004 – Byggnader med interiörer och procedurellt ljud

- **Status:** beslutad 2026-12-23 (Claude, självständigt arbete medan Jimmy vilade; Jimmy granskar)
- **Problem:** Hittills var världarna utomhus: terräng, skog och vägar, plus byggnader som var skal utan insida. Jimmy ville ha en techdemo där man går genom ett övergivet mentalsjukhus: in genom entrén, genom korridorerna, in i rummen, uppför trapporna och ner i källaren. Det ska vara spöklikt, verklighetstroget och ha ljud. Det kräver gångbara våningsplan, väggar som stoppar, trappor, rum som regler och ljud känner till, och ett ljudsystem. Inget av det fick hårdkodas för just Säter.
- **Beslut:**
  1. **`ctx.structure` (motor, `engine/world/structure.gd`)** är byggnadernas logiska geometri. Den består av väggar (med höjdintervall), gångytor (plana eller lutande, till exempel trapplopp), hål i terrängen (källare) och rum (rektangel, våningshöjd, typ, namn). `ctx.ground(x, z, y_ref)` ger höjden man står på, och `structure.push_out` ger kollision. Spelaren, turerna, reglerna och ljudet använder samma data.
  2. **Generatorn `building.plan` (bibliotek)** gör om en planlösning till struktur och entiteter. Planlösningen är våningar, rum med rektanglar och typer, dörrar, trappor, entréer och tak. Väggar, fönster, öppningar och trösklar räknas fram av generatorn. Rummen blir ankare (`<lager>/<rum>` med `rect`, `y`, `h`). En planlösning är data, så den kan skrivas av en människa eller av ett framtida text→värld-verktyg.
  3. **Kinden `building_shell` (presentation)** ritar skalet: väggar med förfall i shadern (färglager, puts, tegel, mögel, sot), golv per material, valv och undertak, fönster med galler, trappor, tak med brandhål och gavel. Den sätter också reflektionsprober per grupp av rum. Proberna delas där taket är öppet, så att himmelsljus bara når dit det faller in.
  4. **Inredning och förfall är egna lager.** `interior.furnish` har regler per rumstyp: vilken kind, chans, antal och placering vid vägg, fönster, hörn eller golv. `decor.graffiti` skriver texter på väggbitar. Båda läser byggnaden ur `ctx.structure`, så de fungerar för vilken `building.plan` som helst.
  5. **Ljud (motor, `engine/audio/`)** följer arkitektur-3 §4 i förenklad form:
     - `synth.gd` har 17 procedurella recept: vind, drön, steg, droppe, smäll, knackning, knarr, metall, viskning, avlägsna steg, speldosa, andning, ylande, rasande puts, fågel, kråka och uggla. Recepten renderas deterministiskt i bakgrundstrådar och cachas i `user://synth_cache`. Det behövs inga ljudfiler och inga licenser.
     - Katalogtypen `sound` är ett recept med parametrar och varianter. Katalogtypen `soundscape` består av bäddar, fotsteg per golvmaterial och slumpade händelser med placering: `near`, `far_room`, `above`, `below`, `behind` eller `outside`.
     - `audio_director.gd` har två bussar: `WS_Amb` med lågpass, så att vinden dämpas inomhus, och `WS_World` med efterklang. Efterklangen följer rummets storlek och ytor (akustisk zon). Händelser bakom väggar lågpassas (`structure.blocked_line`).
     - Världen väljer sitt ljud med `"soundscape"`. Det är bara presentation, så layout-hashen påverkas inte.
  - Fler recept: fågel, kråka och uggla. Händelser kan begränsas till dag eller natt. Det finns ett slumpat glapp mellan händelserna (`event_gap_s`), och tystnaden är en del av stämningen. Fotstegen följer farten och tystnar i luften. Skogsvärldarna har ljudlandskapet `forest_calm`.
  6. **Murar:** `wall.perimeter` bygger en mur längs en linje (följer marken, har grindar och kollision). Den reserverar ytan innanför och kan plantera egna träd där. Säter har en rastgård med fruktträd bakom paviljongen.
  7. **Regler:** `player_enters` på ett rumsankare gäller rummets yta och våning. Den nya handlingen `play {sound, where, db}` spelar ett ljud.
  8. **Turer:** segmentet `rooms` tar en lista med rum. Motorn hittar själv dörrarna, och trappor via lopp och vilplan, mellan rummen. `look_around_deg` gör att kameran ser sig omkring under `hold`. Hela Säter-turen är skriven så, utan koordinater.
  9. **Dörrar som rör sig (motor):** `building.plan` lägger öppna och halvöppna dörrblad i `ctx.structure.doors` (gångjärn, bredd, vinkel, gränser). `push_doors` låter kroppen knuffa bladet, och i ändläget stoppar bladet kroppen. `step_doors` ger tröghet, dämpning och studs. Ljudlandskapets `door_creak` knarrar när bladet rör sig fort. Dörrarna slits: några ligger på golvet (`fallen`), några hänger i ett gångjärn (`hanging`, fasta), några är bortplockade (`gone`). Andelarna styrs av `door_wear`, och färgerna per dörrtyp av `door_paint`.
  10. **Händelsebank (motor `engine/script/haunt_director.gd`, innehåll `content/haunts/`):**
     - Katalogtypen `haunt` kan stå många i en fil (`"bank": [...]`). Säter har 91 händelser.
     - En händelse har krav: inne eller ute, rumstyp, mål (ett föremål med en viss effekt, en dörr, ett fönster, en trappa), avstånd, om målet ska synas eller vara bakom en, intensitetsband, cooldown och max antal per körning. Den har också en tidslinje av steg: `sound`, `effect`, `door`, `torch`, `figure` och `react`.
     - Intensiteten vandrar mellan lugnt, oroligt, aktivt och storm. Därför händer ibland ingenting på länge, och ibland händer mycket på kort tid.
     - Föremålen anger i sitt manifest vilka effekter de kan (`"haunt": ["water", "mirror", ...]` och `haunt_at`). Effekterna finns generiskt i `content/kinds/_shared/haunt_node.gd`: kranen rinner, ett ansikte i spegeln, spegeln spricker, lampan gungar eller blinkar, stolen skrapar eller välter, någon sätter sig, sängen rycker, rullstolen rullar, skåpet skakar, boken faller, papperen lyfter.
     - Skuggfiguren (`shadow_figure`) går eller springer längs en bana: förbi fönstren, ner för trappan, tvärs över korridoren, eller står still och försvinner när man har tittat på den en stund.
     - `react` vänder kameran blixtsnabbt mot händelsen (på turen) och söker av platsen med lampan. Världen väljer bank med `"haunts": ["tag:asylum"]`. Det är bara presentation.
  11. **Turen:** `hold` kan ha `sit_m` (man sätter sig), `look_at` (ett fast blickmål), `search: "auto"` (lampan går från föremål till föremål i rummet och lyser runt varje) och `haunt` (en eller flera händelser vid givna tider). Turpunkterna knuffas ut ur möbler. Kameran har en svag huvudgung (`player.head_bob`).
  12. **Inredning:** varje föremål får upp till 8 försök. Placeringen `ceiling` hänger taklampor jämnt längs rummet. `along_wall` ställer sängar med långsidan mot väggen. `keep_clear_m` håller mitten och stråken från dörrarna fria. `by_room` ger ett rum egna regler med fasta platser (`at`, `rot_deg`), som närvarorummet på övervåningen: säng, bord och två stolar, där turen sätter sig och tittar på den tomma stolen.
  13. **Graffiti målas:** `content/kinds/graffiti/paint.gd` har ett eget streckteckensnitt (A–Ö, siffror, tecken) som målas med penselstämplar i en bild: spray med slöja, blod med rinningar, hastiga taggar och ristade repor. Bilden läggs som en Decal på väggen och följer väggens flagor och ljus. Generatorn placerar texten så att den alltid ligger inom väggbiten. Den har också blodtexter och ristade nummer och streck.
  14. **Väggar och steg:** flagkanterna är tunna och taggiga. `style.wall_variety` gör en andel väggar hela och en andel till frilagt tegel. Trästeg är ett ihåligt dunk genom en golvresonans, med häl och tå som varierar och 7–8 varianter per underlag. `soundscape.creaky_floors` gör vissa ställen i trägolvet till lösa plankor som alltid knarrar.
  15. **Väder (motor `engine/presentation/weather.gd`, innehåll `content/weathers/`):** katalogtypen `weather` (uppehåll, regn, åska) väljs med världsfältet `"weather"`, `--weather` eller menyn.
     - Regnet är GPU-partiklar i en låda som följer kameran. En höjdfältskollision, som också följer kameran, gör att taket stoppar regnet, medan det regnar in under ett takhål. Nedslagen stänker.
     - Blixten är ett eget riktat ljus med skuggor. Det blinkar en till tre gånger och lyser in genom fönstren, och himlen och omgivningsljuset lyser upp. Åskan kommer efter en fördröjning som beror på avståndet: en knall nära, muller långt bort. Signalen `flashed` och händelsesteget `strike` gör blixtarna användbara för andra system.
     - Mulet väder gråar och mörkar himlen. Vädret lägger till ljudbäddar (smatter ute, trummande inne) och händelser (fler droppar) i ljudlandskapet. Syntesen har recepten `rain` och `thunder`.
  16. **Vägplanering (motor `structure.gd`):** `nav_free`, `nav_line` och `find_path` (A* på 0,2 m-rutor och snörning) letar väg runt väggar, möbler och fasta dörrblad på samma våning. `leaf_blocks` säger om ett dörrblad skymmer sikten. Cachen töms när väggar läggs till eller flyttas.
     - Turen planerar varje plan sträcka runt hinder och rundar hörnen.
     - Turkameran är en kropp som kolliderar mot väggar, möbler och dörrblad. Den knuffar upp dörrarna i rörelseriktningen.
     - `interior.furnish.min_passage_m` lämnar alltid en fri gång tvärs rummet.
  17. **Turens nya rörelser:**
     - `{"peek": rum}` i rutten ställer kameran framför rummets dörr. Segmentets `peek` öppnar dörren, kameran lutar sig in och tittar, och sedan stängs dörren. Dörrläget `shut` betyder stängd men går att öppna.
     - `glance` kastar blicken bakåt.
     - En `pos` efter ett rum leder ut genom närmaste ytterdörr.
     - Huvudgungen ökar när man springer.
  18. **Fler figurvägar och steg:**
     - `corner`: framför fönstret i rummet man tittar in i, svart mot ljuset.
     - `charge` med `chase`: springer mot en och följer kamerans spår, med egna fotsteg.
     - `door_ext`: i ytterdörren.
     - Steget `debris` får puts att falla från taket. Steget `clear` tar bort figurerna.
  19. **Världar ärver:** `"extends": "sater.json"` börjar från en annan värld och skriver över fälten som står i filen. `sater_natt.json` är Säter på natten i åska. `"add_layers": [...]` lägger lager efter grundvärldens och
     `"layer_params": {"<id>": {...}}` ändrar parametrar i ett lager (Säter i dagsljus med skydd för ett fiendespel och
     ljusare tak för skjutbanans kamera: `demos/krigsstigen/`).
  20. **Verifiering:** `--haunt-verify <katalog>` ställer kameran vid varje händelses mål, avfyrar händelsen, sparar fyra bilder och skriver en rapport med steg, figurer och ljud. `--frames <katalog> <s>` och `--tour-from <s>` används för att granska förlopp i efterhand.
- **Avgränsningar:**
  - Rummen är rektanglar i ett rutnät. Sneda väggar och runda rum stöds inte än.
  - Ljudet är syntes i GDScript, inte samples. Kvaliteten räcker för stämning, men inte för röster eller musik.
  - Nexus Resonance och Steam Audio (geometrisk akustik) är inte testade. Efterklang per zon är MVP.
- **Säter:** byggnaden är revs 2023, och planlösningen är inte publicerad. Exteriören är gjord efter foton (Wikimedia Commons), interiören efter urbex-foton: korridorer med grön nederdel och valv, celldörrar med titthål, ett dagrum med undertak, kakelbad, blå isoleringsceller, betongtrappor och brandskadan från 2002. Planlösningen i `demos/sater/worlds/sater.json` är en **rekonstruktion**, inte en ritning. Graffitin är påhittad, med vanliga urbex-fraser och taggar. Inga namn på verkliga personer förekommer.
- **Prövning:** `tests/run_tests.gd`:
  - Struktur: väggar stoppar, öppna dörrar går att passera, trappan leder upp till rätt höjd, källaren gör hål i terrängen, byggnaden är deterministisk.
  - Ljud: alla `sound`-manifest renderas utan NaN och med rimlig topp, syntesen är deterministisk, soundscapes pekar på ljud som finns, akustiken stämmer (cell mindre än korridor, ute är ute), `player_enters` på rum och `play` fungerar, okänd soundscape avvisas.
  - Skogens layout-facit är oförändrat.

## Redigera och kontrollera inredningen i spelaren

Med `--edit` markeras synliga föremål med klick. Pilarna flyttar i världens
x/z-led, Page Up/Down i höjdled och Q/E vrider. Shift ökar steget från 5 till
50 cm eller från 15 till 90 grader. Ctrl+S skriver `edits` i den aktiva
världsfilen. Varje post använder entitetens stabila id och anger `move` i
meter och `rot_deg` i grader. [Fler spelarflaggor](../../README.md).

Logga en turs position med `--tour <namn> --pos-log --no-hud`. `bas` är
kamerans utjämnade position i x/y/z, `mål` är turens position före utjämning
och `öga_y` är kamerans slutliga höjd. Det går att avgränsa loggen med
`--tour-from <sekunder>` och `--tour-until <sekunder>`.
