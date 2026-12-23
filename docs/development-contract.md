# Utvecklingskontrakt (för människor och agenter)

Kortversion av principerna i masterplanen (avsnitt 2 och 8.5). AGENTS.md och CLAUDE.md pekar hit.

0. **Lagren** ([ADR 0003](adr/0003-motor-bibliotek-varld-demo.md)): `engine/` innehåller inget specifikt innehåll, `content/` innehåller allt specifikt (med manifest), världar och demos är bara JSON. Motorn får aldrig nämna en gran, stuga eller jägare.
1. **Världsdokument och logiskt tillstånd är data.** Presentationen kan bytas ut utan att spelet ändras. Spara stabila ID:n, aldrig NodePaths.
2. **Generatorer är deterministiska.** Samma världsdokument, seed och motorversion ger samma layout-hash. Varje lager använder sin egen härledda ström (`rng.derive(lager-id)`). Använd `hash32-v1` och aldrig `randf()` eller en global RNG.
3. **Ändras layouten medvetet höjs `ENGINE_VERSION` (`engine/pipeline/world_builder.gd`), och facit uppdateras i samma commit.** Ändras den omedvetet är det en bugg.
4. **Dekor eller layout?** Det som går att interagera med eller som påverkar regler hör till layouten. Ren dekor hör till presentationen och får variera med kvaliteten ([ADR 0002](adr/0002-dekor-ar-presentation.md)).
5. **Kvalitetsprofiler** (`engine/presentation/profiles.json`) och årstider (`content/seasons/`) ändrar bara hur saker ritas, aldrig vad som finns.
6. **Använd Godots inbyggda delar först.** Inga nya beroenden, plugins eller externa assets utan en ADR.
7. **Ingen AI, inget moln och inga nätanrop i spelaren.**
8. **Mät samma scen och seed före och efter en prestandaändring,** och ändra en faktor i taget. Skilj mätt från uppskattat.
9. **Börja smått.** Gör en abstraktion först när två verkliga användningar finns.
10. **Rör inte andra projekt.** Skjutbanan (`/home/jw/skjutbana`) får läsas men inte ändras.
11. **Innan commit:** `godot4 --headless --path . --script res://tests/run_tests.gd` ska ge 0 fel.
12. **Fönster:** säg till användaren innan något startas som öppnar ett fönster.
