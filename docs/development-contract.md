# Utvecklingskontrakt (för människor och agenter)

Kortversion av principerna i masterplanen (avsnitt 2 och 8.5). AGENTS.md och CLAUDE.md pekar hit.

1. **Recept och logiskt tillstånd är data.** Presentationen kan bytas ut utan att spelet ändras. Spara stabila ID:n, aldrig NodePaths.
2. **Generatorer är deterministiska.** Samma recept, seed och version ger samma layout-hash. Använd `hash32-v1` och aldrig `randf()` eller en global RNG.
3. **Ändras layouten medvetet höjs generatorns `version`, och facit uppdateras i samma commit.** Ändras den omedvetet är det en bugg.
4. **Dekor eller layout?** Det som går att interagera med eller som påverkar regler hör till layouten. Ren dekor hör till presentationen och får variera med kvaliteten ([ADR 0002](adr/0002-dekor-ar-presentation.md)).
5. **Kvalitetsprofiler** (`presentation/profiles.json`) ändrar bara hur saker ritas, aldrig vad som finns.
6. **Använd Godots inbyggda delar först.** Inga nya beroenden, plugins eller externa assets utan en ADR.
7. **Ingen AI, inget moln och inga nätanrop i spelaren.**
8. **Mät samma scen och seed före och efter en prestandaändring,** och ändra en faktor i taget. Skilj mätt från uppskattat.
9. **Börja smått.** Gör en abstraktion först när två verkliga användningar finns.
10. **Rör inte andra projekt.** Skjutbanan (`/home/jw/skjutbana`) får läsas men inte ändras.
11. **Innan commit:** `godot4 --headless --path . --script res://tests/run_tests.gd` ska ge 0 fel.
12. **Fönster:** säg till användaren innan något startas som öppnar ett fönster.
