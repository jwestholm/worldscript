# ADR 0003 – Motor, bibliotek, värld och demo är skilda lager

- **Status:** beslutad 2026-12-23 (Jimmy och Claude; Pricken informeras)
- **Problem:** E0 var en skogsgenerator med hårdkodade stugor, väg och torn. Målet är en motor där världar (skog, stad, industrilokal, människor, djur) kan beskrivas, och på sikt genereras ur text, som "en sliten övergiven tysk industrilokal med en gisslan på en stol och fiender bakom bråten". Det kräver att innehåll kan väljas, kombineras och tas bort utan att motorn ändras.
- **Beslut:** Fyra lager med enkelriktat beroende:

  | Lager | Mapp | Innehåll | Känner till |
  |---|---|---|---|
  | Motor | `engine/` | katalog, schema, rng, pipeline, världskontext, presentation, aktörer, regler, spelare | bara typerna (generator, kind, decorator, behavior, season, environment) |
  | Bibliotek | `content/` | manifest + skript per sak: generatorer, kinds (gran, stuga, kombi, jägare ...), dekoratörer, beteenden, årstider, miljöer | motorns API |
  | Värld | `demos/*/worlds/*.json` | lager (vilka generatorer, i vilken ordning, med vilka parametrar), årstid, miljö, regler | katalog-ID:n |
  | Demo | `demos/*/demo.json` | vyer, tur, startvärld, spelarparametrar | namn i världen (rutter, ankare, entitets-ID) |

- **Världsdokumentet är en lista av lager.** Varje lager får en egen slumpström härledd ur sitt ID, så ett nytt lager ändrar inte de andras resultat. Lager kommunicerar bara via världskontexten: reserverade ytor (som senare lager undviker), ankare (namngivna platser), rutter, ytor och fält. Entitets-ID är `<lager>/<lokalt>`.
- **Manifest är maskinläsbara** (`summary`, `tags`, `params` med typ, gränser, standardvärden och `doc`, `ref` till andra katalogtyper). `--catalog fil.json` skriver hela biblioteket plus världsschemat och regelvokabulären. Det är underlaget för ett framtida skaparverktyg som gör text till världsdokument; verktyget skriver *dokument*, aldrig kod, och dokumentet valideras som vilket som helst.
- **Regler är deklarativa** (`when` / `if` / `do`). Händelser och handlingar är motorns vokabulär och utökas i `engine/script/rules.gd`; beteenden exponerar metoder (`methods` i manifestet) som regler kan anropa.
- **Följd:** Nytt innehåll = ny mapp i `content/` med manifest, ingen motorändring. En ny sorts händelse eller handling = motorändring med test. Layouten är generisk (`entities` + `anchors`); motorns version (`ENGINE_VERSION`) höjs när layouten ändras medvetet, och facit uppdateras i samma commit.
- **Jägaren** är en procedurell rigg i kod (`content/kinds/hunter/rig.gd`) bakom samma gränssnitt (`set_anim`, `look_at_point`). Byte till MPFB/MakeHuman-modell med CC0-animationer (Quaternius) kräver en egen ADR (licens, filformat, storlek) men ingen ändring i beteenden eller regler.
- **Prövning:** `tests/run_tests.gd`: katalogen är giltig, alla kinds har rätt metod, att ta bort aktörslagret tar bara bort jägaren, reserverade ytor respekteras, presentation (årstid, atmosfär, vind) ändrar inte layout-hashen, alla årstider bygger, felaktiga världar och regler avvisas.
