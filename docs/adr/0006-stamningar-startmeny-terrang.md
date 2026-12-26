# ADR 0006 – Stämningar, startmeny och verklig terräng

- **Status:** beslutad 2026-12-26 (Claude, på Jimmys uppdrag: Borgvattnets prästgård i flera versioner, dag, minne och natt, med en startmeny; huset ligger på ett berg)
- **Problem:**
  - Samma hus ska visas i helt olika stämningar (en vacker sommardag, ett blekt minne, en mörk natt) som går att byta i spelet. Varje föremål och material ska beskrivas en gång, inte en gång per version.
  - Ett demo med flera berättelser behöver en startmeny.
  - Prästgården ligger på en platå 80 m över byn och 125 m över sjön. Brusterräng kan inte ge det, och stadsgeneratorn antog platt mark.
- **Beslut:**
  1. **Katalogtypen `mood` (motor, `engine/presentation/mood.gd`).** En stämning är ett filter ovanpå en värld:
     - `world`: fält i världsdokumentet som skrivs över (tid, väder, händelsebank, ljudlandskap, atmosfär)
     - `shader`: globala shaderparametrar `ws_age`, `ws_decay`, `ws_dark`, `ws_memory`, `ws_fear`, `ws_wet`, `ws_ghost`, `ws_tint`
     - `grade`: färgkorrigering över bilden (`grade.gd`: mättnad, kontrast, ton, sepia, korn, vinjett, aberration, flimmer)
     - `player`: demots spelarinställningar som skrivs över (ficklampa, rädsla, händelsetakt)
     
     Världen väljer med `"mood"`, demot listar sina med `"moods"`. Tangenten O, menyn och `--mood` byter. Det är bara presentation, så layouten och hashen påverkas inte.
  2. **`shaders/ws_mood.gdshaderinc`.** `mood_surface()` (ålder, fukt, skräck, minne, väta) och `mood_ghost()` (uppenbarelser) är gemensamma för alla kinds shaders. En tapet eller ett golv skrivs en gång och reagerar på varje stämning.
  3. **Startmeny (motor, `engine/player/start_menu.gd`, demots `"start_menu"`).** Varje val har titel, undertext, stämning och tur, eller fri gång. Esc-menyn har "Till startmenyn".
  4. **Verklig terräng:**
     - `tools/dem.py` (verktyg) gör om Copernicus DEM GLO-30 (fri med källangivelse, öppen AWS-spegel utan inloggning) till ett höjdrutnät i JSON. Det har samma koordinater som `tools/osm_city.py`.
     - Generatorn `terrain.dem` (bibliotek) läser rutnätet med interpolation, brus ovanpå och plana platser för hus.
     - Lantmäteriets 1 m-modell kan användas med samma format när ett konto finns.
  5. **`city.osm` i läget `drape`:**
     - vägarna förtätas och följer marken (`hy` per punkt)
     - varje hus står på markens lägsta punkt under sig
     - markytorna målas på terrängen (`area_tint.gd` via motorns nya `ctx.ground_tints`)
     - sjöarna ligger i sin lägsta punkt
     
     En tom sträng i en katalogreferens betyder "ingen" (t.ex. inga gatlyktor i en by).
- **Följder:**
  - Copernicus är en ytmodell med 30 m upplösning: trädkronor ingår, och små former saknas. Verktyget jämnar ut.
  - Byte av stämning bygger om världen (några sekunder). Byte utan ombyggnad (ljus och ljud direkt) kan komma senare.
  - Rådatan ligger i `demos/borgvattnet/data/src/`.
