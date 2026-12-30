# ADR 0008 – Människokroppar ur MakeHuman (CC0)

- **Status:** beslutad 2026-12-30 (Claude, på Jimmys uppdrag: "gör zombien mer verklighetstrogen"). ADR 0003 krävde
  en egen ADR för MakeHuman-modeller.
- **Problem:** Jägarens rigg är kapslar och lådor. Som zombie i NATTRONDEN såg den ut som en krockdocka, och ingen
  målning eller animation räcker för att göra kapslar verklighetstrogna.
- **Beslut:**
  1. **Källa:** MakeHumans systemtillgångar (`makehuman_system_assets_cc0.zip`): proxymeshen `male_generic`, hud,
     kläder, skor, hår och ögonbryn, plus basmeshen `base.obj` (hm08) ur MPFB. Allt är släppt som CC0 (september
     2020; varje fil säger det, och paketets katalog listar bara CC0).
  2. **Generator:** `tools/mk_body.py` (numpy och PIL, som skjutbanans verktyg; bara i verktyget, inte i spelaren):
     - Kläderna passas mot basmeshen via sina `.mhclo`, som i MakeHuman. Basmeshen formas först efter proxykroppen.
     - Vikter mot riggens 16 leder beräknas efter läge längs bål och lemmar, med mjuka övergångar.
     - Armarna rätas ur A-posen så att de hänger.
     - Huden och kläderna målas om i rummet (3D-brus, blod, smuts, revor).
     - Generatorn är deterministisk.
  3. **Format:** egna `.bin` (rubrik i json och zlib-packade arrayer) och jpg/png i
     `content/kinds/zombie/body/` med `.gdignore`, så att editorn inte importerar dem. Godot läser dem med `FileAccess`
     (`body_mesh.gd`) och bygger en skinnad `ArrayMesh`. Riggens leder driver ett `Skeleton3D`. Gränssnittet är
     detsamma som förut (`set_anim`, `hit_segments`), så inga beteenden eller spel behöver ändras.
  4. **Storlek:** högst 10 MB för en kind (i dag 8,3 MB: två kroppar och sju modeller).
     - Kropparna är en man och en kvinna. Kvinnan skalas till mannens mått, så att leder, vikter och målning delar
       tabeller.
     - Modellerna har egna kläder, hår och skador: förruttnad, skållad av ångan, blek och utmärglad.
     - Höjt från 4 MB den 30 december på Jimmys begäran om flera skrämmande zombiemodeller.
  4b. **Monster, inte dockor:**
     - Käken är en egen led (den 17:e), så munnen gapar när zombien vrålar.
     - Trianglarna som korsar munspringan tas bort, så att läpparna går isär. Tänderna kommer ur MakeHuman (CC0).
     - Armarna hänger slappt och olika. De sträcks fram bara i rusningen och i greppet.
  5. **Kamerans krav:** de ljusa ytorna (bröst, huvud) hålls ljusa enligt skjutbanans färgguide. Blodet ligger vid
     sidan av bröstets mitt.
- **Följd:**
  - Kapslarna finns kvar när `outfit_mesh` är tom.
  - En ny dräkt kräver en rad i `OUTFITS` och en ny körning.
  - Kvinnor, barn och äldre går att göra på samma sätt med andra proxymeshar och MPFB:s targets.
- **Prövning:** `tests/run_tests.gd`: alla dräkter laddas, har ytor och vikter, och en zombie med kropp bygger utan
  fel.
