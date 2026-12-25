# ADR 0005 – Riktiga platser ur kartdata (OpenStreetMap)

- **Status:** beslutad 2026-12-25 (Claude, på Jimmys uppdrag: ett Västerås-demo med rätt hus på rätt ställe)
- **Problem:** Ett demo genom en verklig stad behöver verkliga gator, hus och ytor. Utvecklingskontraktet förbjuder nya externa tillgångar utan ADR och nätverk i spelaren.
- **Beslut:**
  1. **Källan är OpenStreetMap** (ODbL). Rådatan hämtas en gång med Overpass och OSRM (en körväg). Den sparas komprimerad i demot (`demos/<demo>/data/src/*.xz`), så att den kan byggas om utan nätverk.
  2. **`tools/osm_city.py` (verktyg, inte spelaren)** gör om rådatan till en kompakt JSON i meter (x öster, z söder). Den innehåller hus (grundplan, höjd, våningar, typ, namn, material, tak), vägar (klass, bredd, bro, lager), ytor, punkter (träd, lyktor, butiker) och körvägen. Spelaren läser bara den filen.
  3. **Generatorn `city.osm` (bibliotek)** delar upp datan i rutor. Kinderna `osm_buildings`, `osm_roads` och `osm_areas` bygger en mesh per ruta. Specialhus (landmärken) byts mot egna kinds via OSM-id. Allt utseende (fasader, tak, asfalt) är procedurellt i shaders, så inga bildfiler behövs.
  4. **Attribution:** demot visar "© OpenStreetMap-bidragsgivare", och datafilen bär `source`.
  5. **Verktygen får använda numpy** (Python, bara på utvecklarens dator: rastrering av grönytor och höjdkartor i `tools/osm_city.py` och demots hjälpskript i `demos/<demo>/tools/`). Spelaren och testerna behöver det inte.
  6. **Stora världar:** världen kan ha `ground_step_m` (markens rutnät) och `decor: false` (inga grästuvor över flera km²). `size_m` får vara upp till 6000.
- **Följder:** Datan är en ögonblicksbild. Om man bygger om den med ny rådata ändras layouten, och då ändras världens hash som vanligt. Inga hus i verkligheten har fönsterritningar i OSM: fasaderna är gissade efter typ och våningar, och landmärken görs för hand som egna kinds.
