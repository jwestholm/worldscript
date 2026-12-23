# WorldScript

**Game as document:** världar beskrivs som läsbara recept (JSON). Deterministiska generatorer gör om recepten till en logisk layout, och Godot presenterar och spelar den. Ingen AI behövs när spelet körs.

Nu: **E0 – The Forest**, en seedad nordisk skog (gran och björk) som går att gå runt i. Se [docs/plan/WorldScript-masterplan-5.md](docs/plan/WorldScript-masterplan-5.md).

## Kör

Kräver Godot **4.6.3** (`godot4`), se [ADR 0001](docs/adr/0001-godot-4.6.3-forward-plus.md).

```bash
godot4 --path .                 # spela (1024×768)
godot4 --path . --screen 1      # på projektorn
godot4 --path . -- --tour       # guidad tur, årstiden byts varje varv
```

Recept: `recipes/forest.json` (sommar) och `recipes/forest-winter.json` (vinter, samma skog och samma layout, annan stil). Starta med ett visst recept med `-- --recipe res://recipes/forest-winter.json`.

**Ändra receptet och spara medan spelet kör, så byggs skogen om** i bakgrunden. Den gamla skogen ligger kvar tills den nya är klar, så bilden stannar inte. Om receptet är felaktigt visas felet, och den senaste fungerande versionen ligger kvar.

Styrning:
- WASD/pilar för att gå, klicka och använd musen för att titta, Shift för att springa.
- F för att flyga (Space/C för upp och ner), T för guidad tur.
- N/Shift+N byter seed, Q byter kvalitet, 1–4 ger fasta vyer.
- **Esc eller Start** öppnar menyn: recept (byter mellan alla dokument i `recipes/`), kvalitet, seed, årstid, vy, tur, helskärm, skärm (projektorn), text och avsluta. Menyn styrs med mus, piltangenter eller styrkors.
- F11 helskärm, F12 skärmdump (`shots/`), H döljer texten.

## Arkitektur

```text
recipes/*.json  ──►  generators/forest  ──►  ResolvedLayout  ──►  presentation/  ──►  player/
 (WorldSpec)        (GeneratorContract:      (ID, art, plats,    (meshar, shaders,     (scen, kamera,
                     generator.json)          hashbar data)       PresentationProfile)  HUD, omladdning)
```

| Mapp | Äger | Får inte |
|---|---|---|
| `recipes/` | Avsikt: seed, storlek, art-andelar, stil | Innehålla meshar eller nodvägar |
| `generators/forest/` | Recept → layout, validering, kontrakt | Skapa Godot-noder och bero på kvalitet eller stil |
| `presentation/` | Meshar, material, markdekor, kvalitetsprofiler (`profiles.json`) | Ändra layouten |
| `player/` | Laddning, omladdning, input, kamera, HUD, mätning | Generera innehåll själv |
| `tests/` | Determinism-facit och kontraktsprov | – |
| `benchmarks/` | Mätmetod och resultat | – |
| `docs/` | Plan, utvecklingskontrakt, beslutslogg (ADR) | – |

Godot kräver en projektrot, så delarna är mappar i ett och samma projekt med tydliga gränser, inte separata motorer.

## Exportera (fristående, offline)

Kräver exportmallarna för 4.6.3 i `~/.local/share/godot/export_templates/4.6.3.stable/`.

```bash
godot4 --headless --path . --export-release "Linux" export/linux/worldscript.x86_64
export/linux/worldscript.x86_64              # samma flaggor som ovan, t.ex. -- --tour
```

Programmet är en enda fil på cirka 71 MB. Vid första start läggs alla recept (`recipes/*.json`) ut bredvid programmet, och de filerna är dokumenten: redigera och spara den, så byggs skogen om. Skärmdumpar hamnar i `shots/` bredvid programmet.

## Testa

```bash
godot4 --headless --path . --script res://tests/run_tests.gd
godot4 --headless --path . -- --dump-layout /tmp/layout.json [--seed 0x2a]
```

Facit ligger i `tests/fixtures/layout_hashes.json`. Det skrivs om bara när generatorn ändras medvetet (`-- --update-fixtures`), och då ska generatorns version höjas.

## Mät

```bash
godot4 --path . -- --bench 15 --quality 2   # vsync av; lägg till --vsync för att låsa
```

Resultat finns i [benchmarks/](benchmarks/).
