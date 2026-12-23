# Var hör det hemma?

En snabb guide när man ska lägga till något. Grundregeln står i ADR 0003: motorn känner bara till *typer*,
biblioteket har *sakerna*, världen *väljer och ställer in*, och demon *visar*. Allt är text (JSON, GDScript och
shaders) och byggs när programmet körs, på grafikkortet där det går. Det finns inga bild- eller ljudfiler.

| Det här ... | ... hör hemma i | Exempel |
|---|---|---|
| Något varje spel behöver, oavsett innehåll | `engine/` (motor) | speglar (`presentation/reflections.gd`), väder, målaren, bokstäver, vägplanering, ljudsyntes, spelaren, händelsemotorn |
| En *sorts* sak som kan stå i många världar | `content/kinds/<sak>/` (manifest + skript) | handfat, säng, graffiti, dörr, gran |
| Ett sätt att fylla en värld | `content/generators/<namn>/` | byggnadsplan, möblering, graffiti på väggar, skog |
| Inställningar som är data: varianter, stilar, banker | `content/<typ>/*.json` | graffitistilar, väder, tider på dygnet, ljud (recept), ljudlandskap, händelsebanker |
| En plats: vad som finns var, och hur det ser ut | `demos/<demo>/worlds/*.json` | Säters paviljong, vilka texter som står på väggarna, var lusthuset står |
| Hur en demo visas: turen, vyer, spelarens lampa | `demos/<demo>/demo.json` | Säter-turen, finalen |
| Ett *spel* (regler, mål, poäng, fiender) | (senare) `games/<spel>/` | skjutbanans uppdrag |
| Verktyg för utvecklare | `tools/` och flaggor i `main.gd` | provark för graffiti, `--haunt-verify`, `--look-decal` |
| Beslut och kunskap | `docs/` | ADR:er, graffitistilar, Säter-känslan |

## Tumregler

- **Står det ett namn på en plats, en text eller ett årtal i koden, är det fel lager.** Sådant hör hemma i världen
  eller i innehållet.
- **En egenskap som varierar mellan föremål av samma sort** (årtionde, färg, skick, slitage) är en parameter i
  kindens manifest, och världen eller generatorn sätter den. Ingen ny kind behövs.
- **Ett nytt beteende som många sorters saker kan ha** (spegla, spöka, rinna, skaka) ligger i motorn eller i
  `content/kinds/_shared/`. Kinden säger i sitt manifest att den kan det (`reflect`, `haunt`).
- **Demons speciella trick** (spöket som bara syns i spegeln) använder motorns allmänna funktioner
  (spegellagret), med innehållets händelser som text.
