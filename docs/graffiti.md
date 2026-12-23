# Graffiti: stilar och moduler

Graffitin i WorldScript är text som blir penseldrag. Inga bilder eller typsnittsfiler behövs.

1. `engine/presentation/lettering.gd` (motor) gör text och stil till en vektorbeskrivning: linjer, prickar och ytor.
2. `engine/presentation/painter.gd` (motor) målar beskrivningen på grafikkortet, med Line2D och en shader för
   spraykant, korn och avsmalning. Bilden läses tillbaka en gång och cachas.
3. `content/graffiti_styles/styles.json` (innehåll) innehåller stilarna. En stil är en modul med parametrar, se
   fältlistan i `lettering.gd`.
4. `content/kinds/graffiti` (innehåll) projicerar bilden på väggen som en Decal, så att färgen följer flagor och ljus.
5. `content/generators/decor.graffiti` (innehåll) väljer väggar, kategorier, stilar och texter för en byggnad.

Provark över alla stilar: `godot4 --audio-driver Dummy --path . --script res://tools/graffiti_sheet.gd -- ut.png`

## Kategorier, så som graffitikulturen delar in det

| Kategori | Vad det är | Hur det ser ut | Var |
|---|---|---|---|
| **tag** | Signaturen (handstyle). Den vanligaste, och snabbaste, formen. | Ett svep, monolinje, sammanbundna och lutande bokstäver, svans, ofta en understrykning. Svår att läsa för den som inte kan. Lager på lager. | Överallt, mest där folk går: korridorer, trapphus, entréer. |
| **throwup** | Snabb "bubbla": namnet med två färger på någon minut. | Runda överlappande bokstäver, fyllning och kontur, en glans. Silver med svart kontur är klassiskt (chrome eller dub). | Fasader, stora korridorväggar. |
| **piece** | "Masterpiece": tar timmar, minst tre färger. | Blockbokstäver eller wildstyle, tvåfärgad fyllning, 3D-djup, glanser. Blockbuster: enorma enkla block med roller. | Fasaden och stora rum. Få. |
| **message** | Budskap: text som ska läsas. | Läsbart, hastigt, rinner. Det är **innehållet** som skiljer det från klottret: GÅ HEM, DÖ, VÄND DIG OM. Kan vara målat med roller eller pensel, eller i blod. | Där spelaren ser det: vid dörrar, i trappor, ner mot källaren. |
| **stencil** | Mall och spray. | Skarpt och planerat, med spraydimma runt. Kallt. | Sällsynt: budskap som ser planerade ut ("VI SER DIG"). |
| **scratch** | Ristat (scratchiti). | Tunna repor genom färgen: rumsnummer, streck, årtal, namn. | Celler, vid sängar, i dörrkarmar. |
| **piece med text** (gatukonst) | En bild med en text, ofta poetisk eller politisk. | Exempel som användaren mindes från Kodak-fabriken i Järfälla: en målning med texten "Hellre äter jag gröt tillsammans än oxfilé själv." | Stora väggar i övergivna fabriker. Inga porträtt av verkliga personer. |

## Stilarna i `styles.json`

| Stil | Kategori | Kännetecken |
|---|---|---|
| `tag` | tag | Spraytag, smal, sträckta uppstaplar, svans, lite slöja och rinningar. |
| `tag_marker` | tag | Tuschpenna: tunn, skarp, inga slöjor. |
| `tag_fat` | tag | Fat cap: tjock, rinner mycket. |
| `throwup` | throwup | Bubbelbokstäver, fyllning och kontur, glans. |
| `chrome` | throwup | Silver, svart kontur, skugga och glansstjärnor. |
| `piece` | piece | Blockbokstäver, tvåfärgad fyllning, 3D, glanser. |
| `blockbuster` | piece | Enorma rollerblock, rinner. |
| `message` | message | Hastigt sprayat budskap, läsbart, darr och rinningar. |
| `message_roller` | message | Roller eller pensel, tunga bokstäver, långa rinningar. |
| `blood` | message | Tjockt och ojämnt, rinner långt. |
| `stencil` | stencil | Mall: skarpt, med spraydimma. |
| `scratch` | scratch | Ristat. |

En ny stil är en ny rad i banken, inte ny kod. En ny *form*, till exempel wildstyle med pilar och korsade
bokstäver, kräver kod i `lettering.gd`.

## Världen bestämmer innehållet

I `decor.graffiti`:
- `texts`: budskapen.
- `tags`: tagnamnen, som blandas med `auto_tags` påhittade namn.
- `blood_texts` och `scratch_texts`.
- `mix` och `exterior_mix`: andelen per kategori, inne och på fasaden.
- `room_weights`: var det klottras mest.
- `styles`: begränsar vilka stilar som får användas per kategori.

Bleka, äldre lager blir det av sig självt. En del av bitarna får lägre opacitet, och tags får målas över andra tags.

## Att bygga vidare på

- Wildstyle: pilar, korsade och flätade bokstäver.
- Buff: övermålade fläckar i väggfärg över gamla tags.
- Klistermärken och affischer (paste-ups) som egna kinds, målade av samma painter.
- Bilder, så kallade characters (ögon, en figur, ett kranium), som vektorbeskrivningar.
