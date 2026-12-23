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
- **Avgränsningar:**
  - Rummen är rektanglar i ett rutnät. Sneda väggar och runda rum stöds inte än.
  - Ljudet är syntes i GDScript, inte samples. Kvaliteten räcker för stämning, men inte för röster eller musik.
  - Nexus Resonance och Steam Audio (geometrisk akustik) är inte testade. Efterklang per zon är MVP.
- **Säter:** byggnaden är revs 2023, och planlösningen är inte publicerad. Exteriören är gjord efter foton (Wikimedia Commons), interiören efter urbex-foton: korridorer med grön nederdel och valv, celldörrar med titthål, ett dagrum med undertak, kakelbad, blå isoleringsceller, betongtrappor och brandskadan från 2002. Planlösningen i `demos/sater/worlds/sater.json` är en **rekonstruktion**, inte en ritning. Graffitin är påhittad, med vanliga urbex-fraser och taggar. Inga namn på verkliga personer förekommer.
- **Prövning:** `tests/run_tests.gd`:
  - Struktur: väggar stoppar, öppna dörrar går att passera, trappan leder upp till rätt höjd, källaren gör hål i terrängen, byggnaden är deterministisk.
  - Ljud: alla `sound`-manifest renderas utan NaN och med rimlig topp, syntesen är deterministisk, soundscapes pekar på ljud som finns, akustiken stämmer (cell mindre än korridor, ute är ute), `player_enters` på rum och `play` fungerar, okänd soundscape avvisas.
  - Skogens layout-facit är oförändrat.
