# Generator `test.forest`

Recept → logisk layout (ren data). Kontraktet finns i [generator.json](generator.json): parametrar, gränser, utdata och garantier. Valideringen läser kontraktet direkt, så parametrarna beskrivs bara på ett ställe.

- **Slump:** `hash32-v1` (lowbias32). Varje värde är en funktion av (seed, salt, rutnätskoordinat), så det finns ingen gemensam RNG-ström som kan rubbas av byggordningen.
- **ID:n:** `t:gx:gz` (träd), `r:` (sten) och `b:` (buske), alltså rutnätskoordinater.
- **Layout-hash:** sha256 över sorterade rader (ID, art, variant, position, skala, rotation).
- **Höj `version`** vid varje medveten ändring av layouten, och kör testerna med `-- --update-fixtures`.
