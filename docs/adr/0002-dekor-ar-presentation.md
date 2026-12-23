# ADR 0002 – Dekor är presentation, interaktivt är layout

- **Status:** beslutad 2026-12-23 (Jimmy, Pricken och Claude)
- **Problem:** Markvegetationen (cirka 18 000 gräs, ormbunkar och kvistar på High) är för dyr att lägga i layouten och behöver kunna glesas ut på svagare maskiner. Samtidigt får kvalitetsprofiler aldrig ändra världens layout.
- **Beslut:** Ren dekor (gräs, mossa, ormbunkar, kvistar) placeras seedat i `presentation/` (`_ground_cover`). Den ingår inte i layout-hashen, och tätheten följer `profiles.json` (`cover_density`). Allt som går att interagera med eller som påverkar spelregler (plockbart, skymmer spelaren, blockerar) hör till generatorns layout och har stabila ID:n.
- **Följd:** Om en dekortyp blir interaktiv flyttas den typen till layouten, och generatorns version höjs.
- **Prövning:** Testet "presentation påverkar inte layouten" i `tests/run_tests.gd`.
