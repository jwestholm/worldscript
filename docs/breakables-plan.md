# Plan: saker som går sönder i WorldScript

Status: förslag, 2026-12-27. Inget är byggt än.

## Mål

Alla våra objekt ska kunna gå sönder, och det ska se bra ut. Hur något går sönder
beror på vad som hände (skott, fall, något landar på det, någon stöter till det,
det kastas, tryck eller en explosion), var det träffades och vad det är gjort av.
Sätten kan kombineras och kedjas. Exempel: en tavla skjuts, glaset spricker och
duken får ett hål. Tavlan börjar gunga, spiken släpper och tavlan faller. Den
landar på ett hörn, ramen spricker i geringen och resten av glaset rasar ur.

WorldScript ska ersätta skjutbanans grafik på sikt. Därför tar vi från skjutbanan
bara **vad som går sönder och varför**: skademodellen, genomslag, stödgrafen,
kedjereaktioner, händelsenamnen och tidsregeln. Geometri, sönderdelning, fysik
och rendering byggs nytt här.

## Vad vi utgår från

**WorldScript i dag**
- Ingen fysik alls: inga stela kroppar, inga kolliderare och ingen
  `[physics]`-sektion. All rörelse är Tweens i `haunt_node.gd`, `picture_node.gd`
  och `clothes.gd`. Kollisioner är egen 2D-logik i `engine/world/structure.gd`.
- Kinds bygger procedurell geometri. Det mesta slås ihop till ett mesh per kind
  och variant:
  - `chair`: en enda SurfaceTool.
  - `old_*`: en yta per material via `F.surfaces()` / `PG.Parts`.
  - Bara några noder går att nå var för sig: `Hang`, `Pendant`, `Canvas` och
    `Book*`.
- Bra att bygga vidare på:
  - **`materials.json`** har redan `under`, alltså färgen under ytskiktet. Den kan
    bli färgen på brottytorna.
  - **Syntljud:** `glass_break`, `glass_crack`, `thud`, `metal_clang` och
    `plaster_fall` finns redan.
  - **`haunt_director._debris`** har fallande flisor och dammpuffar.
  - **Kapabiliteter i manifestet** (`haunt: [...]`). Motorn samlar noder per
    kapabilitet, så `engine/` behöver aldrig nämna content-id:n.

**Skjutbanan** (Python, pygame och moderngl). Det här tar vi med oss som regler:
- **`DamageModel`:** lager av hållbarhet med multiplikator per skadetyp och
  spillover till nästa lager.
- **Projektilprofil och genomslag:** `ProjectileProfile` (damage, damage_type,
  penetration_power, max_object_hits) och `BallisticBody` (resistance,
  penetration_mode). Kandidaterna sorteras på djup, och skottet går igenom eller
  stannar.
- **Delar per objekt:** material, integrity, detach[] och terminal_state. På
  objektnivå finns `fall_together`, `collapse_on`, `supports` och
  `light.requires`, där lampan slocknar när en nödvändig del går sönder.
- **Kedjor:**
  - Ett fallande objekt skadar det det träffar med
    `mass·fart·hårdhet·0,5`, högst 3 i skada.
  - Glas och porslin som landar i minst 1,2 m/s går sönder.
  - Rekursionen stoppas vid djup 8.
- **Händelser:** `shot.hit`, `damage.applied`, `object.broken`,
  `prop.knocked_down`, `prop.support_lost`, `prop.struck` och
  `effect.requested`.
- **Tidsregeln:** ingenting får synas förändras förrän skottets POST-fönster har
  stängt (`flush()` efter domen, cirka 0,4 s). Nästa skott väntar tills skräpet
  har lagt sig (`reaction_complete`). Spelets egna krossljud får aldrig upptäckas
  som ett skott (`play_feedback` med holdoff).

Skjutbanans svagheter, som vi inte ska upprepa:
- Glaset är förkrossat i Blender i fasta sektorer, oberoende av var skottet tog.
- Skräpet krockar inte med annat skräp eller med väggar.
- Skräpet tas aldrig bort.
- Hastigheterna är hårdkodade.
- Varje prop behöver både en GLB och 2D-vyer.
- Tavlor och speglar som faller när spiken träffas finns inte än.

## Grundidé

Det finns fem skikt. Varje skikt kan testas för sig.

```
Påverkan  →  Skademodell  →  Delgraf (delar + fästen)  →  Sönderdelning  →  Fysik/syn/ljud
(orsak)      (per material)  (per kind, i manifestet)    (procedurell)     (presentation)
```

1. **Påverkan.** Varje orsak räknas om till en och samma struktur:
   ```
   Impact { cause, point, dir, energy_j, impulse, contact, source_id, depth }
   ```
   - `cause` är ett av: `shot`, `fall`, `strike`, `knock`, `throw`, `crush` eller
     `blast`.
   - `contact` är ett av: `point` (kula), `edge` (hörn eller kant), `face` (platt
     sida) eller `blunt` (kastad boll eller knytnäve). Den bestämmer hur energin
     koncentreras: `stress = energy_j × contact_factor`.

   Så räknas varje orsak om:
   - `shot`: från vapenprofilen, med `energy`, `caliber` och `penetration`.
   - `fall`: ½mv² vid landning. Vilken kontakt det blir beror på hur objektet
     ligger när det slår i, så ett hörn ger `edge`.
   - `strike`: kontaktimpulsen från fysiken när något landar på eller slår i
     objektet.
   - `knock`: liten energi och stor impuls. Det ger oftast wobbel eller att
     objektet välter, inte att det går sönder. Om objektet välter blir det ett
     `fall` i nästa steg.
   - `throw`: objektet blir en projektil. När det träffar något får båda parter
     en påverkan.
   - `blast`: radiell impuls, där energin avtar med avståndet.

2. **Skademodell per material.** Materialen i `materials.json` får ett nytt block
   `break`:
   ```json
   "glass":   {"break": {"mode": "shatter", "threshold": 0.4, "fatigue": 0.0,
                "flaw": 0.5, "shard": [0.01, 0.06], "sound": "glass_break"}},
   "porcelain":{"break": {"mode": "shatter", "threshold": 1.5, "shard": [0.03, 0.12], ...}},
   "wood":    {"break": {"mode": "split", "threshold": 12, "fatigue": 0.6, "grain": true, ...}},
   "iron":    {"break": {"mode": "dent", "threshold": 200, "fatigue": 0.2, ...}},
   "fabric":  {"break": {"mode": "tear", "threshold": 3, ...}},
   "plaster": {"break": {"mode": "crumble", "threshold": 6, "dust": true, ...}}
   ```
   - **`threshold`:** delen går sönder direkt om stressen går över gränsen.
   - **`fatigue`:** hur stor andel av stöten under gränsen som ligger kvar.
     - Trä tröttas ut av upprepade stötar.
     - Glas tröttas inte ut. Det får i stället sprickor: `flaw` sänker gränsen
       för nästa stöt. Därför går en tavla vars glas redan har spruckit lättare
       sönder när den sedan faller.
   - **Skadesteg:** en del passerar *intakt → skadad (1–2 steg) → trasig*.
     - Skadad syns som en spricka, en flisa eller en buckla.
     - Trasig innebär att delen delas upp.
   - Lagren och spillover tas med från skjutbanans `DamageModel`. Ett skott genom
     glaset kan till exempel fortsätta in i duken.

3. **Delgraf per kind.** Delar och fästen deklareras i manifestet:
   ```json
   "break": {
     "parts": {
       "glass":  {"surface": "glass", "material": "glass"},
       "canvas": {"node": "Hang/Canvas", "material": "fabric"},
       "frame":  {"surface": "gilt", "material": "wood", "split_at": "corners"}
     },
     "joints": [
       {"a": "frame", "b": "@wall", "type": "nail", "at": [0, 1.55, 0], "strength": 8,
        "pivot": true},
       {"a": "glass", "b": "frame", "type": "rebate", "strength": 1},
       {"a": "canvas", "b": "frame", "type": "glue", "strength": 4}
     ],
     "light_requires": ["bulb"]
   }
   ```
   Det finns fem typer av fästen:

   | Fäste | Exempel | När det släpper |
   |---|---|---|
   | `nail` | spik eller krok | gungar om det har en pivot, annars faller det |
   | `hinge` | gångjärn | delen svänger runt gångjärnet |
   | `glue` | lim eller skruv | delen lossnar |
   | `rest` | vas på bord | ingen hållfasthet, bara tyngdkraft och friktion |
   | `chain` | ljuskronans kedja | gungar som en pendel och faller när kedjan brister |

   Ett objekt är i ett av fyra rörelsetillstånd:
   *fäst → pendlar → faller fritt → vilar*.

   Övergångarna skickar händelser:
   - `part.damaged`, `part.broken`, `joint.released`, `object.fell`
   - `object.landed{speed}`, som blir en ny `Impact(fall)`. Kedjan
     *skott → gung → fall → krasch igen* uppstår alltså av sig själv, med ett
     tak på rekursionsdjupet.

4. **Sönderdelning, procedurellt.** Vi genererar redan geometrin själva, så vi
   kan dela upp den kring den verkliga träffpunkten. Här kan vi bli tydligt
   bättre än skjutbanan.

   | Sätt | Metod | Typiska delar |
   |---|---|---|
   | `shatter` (tunn skiva) | Radiella sprickor från träffpunkten plus koncentriska ringar, ett 2D-Voronoi-mönster på skivans plan som får tjocklek. Kula ger täta och små flisor, ett trubbigt föremål stora. En del flisor sitter kvar i falsen. | fönster, tavelglas, spegel |
   | `shatter` (solid) | Rekursiva plansnitt med frö nära träffpunkten. Snittytorna fylls och får färgen från materialets `under` (porslin är vitt inuti). | vas, tallrik, kopp |
   | `split` | Plansnitt längs fiberriktningen (delens längsta axel) plus tunna stickor. Kopplade delar delas i fogen, till exempel i ett geringshörn. | ramlist, stolsben |
   | `dent` | Hörnpunkter nära träffen trycks in, så delen bucklas men sitter kvar. Ett skott ger dessutom ett hål. | lampskärm, plåt, kittel |
   | `tear` | Hål och reva i shadern, och en flik som hänger ner. Inga separata bitar. | duk, gardin, tapet |
   | `crumble` | Skuggning med kratrar, några flisor och en dammpuff (`_debris`). | puts, kakel, väggar |

   - **Allt deterministiskt.** Fröet byggs av `hash32(entity_id, del, impact_n)`.
     En repris eller ett test ger exakt samma brottbild.
   - **Lat uppdelning.** Ett helt objekt kostar inget extra och har samma
     cachade mesh som i dag. Delen byggs om i en arbetstråd först vid den första
     skadan. Skjutbanans väntetid på 0,4 s ger oss tid att räkna ut uppdelningen
     innan något får synas.
   - **Träffmärken:**
     - Vår regel är inga texturfiler, så Godots `Decal` passar inte.
     - Märkena sparas i stället som instansuniformer i de befintliga shadrarna
       (`worn`, `prop_aged`, `decor`, `glass`). En array med upp till 8
       träffpunkter, var och en med radie och typ, skuggar fram hål, sprickstjärna,
       brännmärke och flisor.
     - På väggar används samma teknik som i `mirror_crack.gdshader`.

5. **Fysik och presentation.**
   - **Rekommendation: Godots inbyggda Jolt** (`physics/3d/physics_engine`).
     - Jolt ingår i Godot 4.6, så det tillkommer inget externt beroende. Det ska
       ändå in i en ADR, ADR 0007.
     - Det ger det skjutbanan saknar: skräp som krockar med skräp, sovläge och
       stabil stapling.
   - **Kolliderare skapas lat** inom en radie från händelsen:
     - väggar och golv från datan i `structure.gd`
     - möbler som lådor från fotavtryck och höjd för kinds med `solid: true`
     - delar som ska ta emot saker som landar (bordsskiva, hylla) får en egen
       form
   - **Skräpet delas in i tre nivåer:**
     - stora bitar blir RigidBody3D med konvex form
     - mellanstora blir RigidBody3D med lådform
     - fint glas, damm och stickor blir GPU-partiklar
   - **Somnat skräp bakas in** i en statisk MultiMesh per rum. Glaset ligger kvar
     på golvet utan att kosta något, vilket löser skjutbanans problem med skräp
     som aldrig försvinner.
   - **Budget per kvalitetsprofil** för antal aktiva kroppar, till exempel
     64/128/256/512. Logiken (vad som gick sönder) är densamma i alla profiler.
     Bara mängden synligt fint skräp skiljer (kontraktet §5).
   - **Det som är lagt i rörelse i dag** (`pic_swing`, `pic_fall`, `_swing`,
     `_topple`) flyttas över. Tavlan blir en riktig pendel kring spiken, och
     ljuskronan pendlar kring kedjan. Spökeffekterna ger då samma fysik som när
     något skjuts.
   - **Ljud.** Varje material får ett eget syntrecept, där storleken och antalet
     bitar varierar ljudet.
     - Varje bit som slår i golvet ger ett litet klirr. Klirren gallras så att det
       inte blir för många.
     - Lager: krossat glas, sprickande trä och en duns.
     - I skjutbanan ska alla dessa ljud gå via skjutbanans feedback-holdoff.
   - **Utseende:**
     - Glasflisor får skarpa kanter som glimmar (fresnel) och snurrar när de
       faller.
     - Brottytorna får `under`-färgen.
     - Trä ger flisor och lite damm.
     - Allt följer `ws_mood`, så skräpet ser rätt ut både dag och natt.

## Så får alla objekt det, utan att alla kinds skrivs om

Det finns tre nivåer. Varje kind kan stå kvar på den nivå som räcker.

1. **Nivå 0, reserv för alla kinds direkt.** En kind utan `break`-block går sönder
   som ett helt objekt.
   - Det dominerande materialet väljs från kindens taggar eller ytor.
   - Hela meshen delas med solida plansnitt.
   - Det ser okej ut och kostar ingen insats per kind.
2. **Nivå 1, delar per material automatiskt.** Kinds som redan bygger en yta per
   material (alla `old_*` och de som använder `PG.Parts`) kan dela upp sig per
   material.
   - Exempel: ljuskronans `crystal`, `bulb` och `brass` blir egna delar.
   - Manifestet behöver bara peka ut ytorna och fästena. `F.commit` / `Parts.commit`
     får ett läge som även sparar vilka hörnpunkter som hör till vilken del.
3. **Nivå 2, hjältedelar.** Viktiga objekt märker sina delar uttryckligen i
   byggkoden.
   - Delarna markeras med `Parts.begin_part("leg_fl")`.
   - Ljuskronans prismor kan märkas `Parts.begin_part("drop_n")`, så att en
     enskild prisma kan skjutas ner.
   - Exempel: tavla och broderi, ljuskrona, fönster, spegel, vas, kakelugn, stol
     och fotogenlampa.

Gemensam kod hamnar i `content/kinds/_shared/breakable.gd`, som håller delgrafen,
tillstånden och fästena på noden. Den har samma mönster som `haunt_node.gd`.
Motorn samlar noder med `break` i manifestet och nämner aldrig content-id:n.

## Exemplen genomgångna

- **Skott mitt i tavelglaset.**
  1. `Impact(shot, point)`. Glaset spricker radiellt från träffpunkten. Ungefär
     60 % av flisorna faller och resten sitter kvar i falsen.
  2. Genomslag: duken får ett hål och en liten reva. Väggen bakom får ett
     putsmärke.
  3. Impulsen ger ett vridmoment kring spiken, så tavlan gungar.
- **Skott i kanten eller snöret.**
  1. Fästet släpper. Om tavlan har två snören hänger den kvar snett i det andra.
  2. När sista fästet går faller tavlan och landar på ett hörn: `Impact(fall,
     edge)`.
  3. Ramen spricker i geringen och resterande glas rasar ur, eftersom tidigare
     sprickor (`flaw`) har sänkt gränsen. Duken klarar sig.
- **Ljuskronan.**
  - En skjuten prisma lossnar och klirrar mot golvet.
  - En skjuten glödlampa poppar och lampan slocknar (`light_requires`).
  - En skjuten kedja får hela kronan att falla. Kristallerna splittras, mässingen
    bucklas och kronan träffar bordet under (`strike`), där vasen välter, faller
    och går sönder.
- **Någon stöter till ett bord.** `knock` gör att vasen gungar. Om den passerar
  tipppunkten välter den, rullar över kanten och faller (`fall`).
- **En poltergeist kastar en tallrik.** Det blir ett `throw` genom samma system,
  och tallriken går sönder på riktigt mot väggen.

## Koppling till skjutbanan senare

WorldScript kan ge skjutbanan det den förväntar sig av grafiken:
- **Fryst träffgeometri för skottets ögonblick.** Vi sparar en ring med kamera-
  och objekttransformer för de senaste cirka 0,9 s och kastar strålen mot
  tillståndet vid `peak_ts`.
- **Fråga från pixel till objekt** som tar hänsyn till skymning och glas. Det blir
  en stråle mot fysikformerna eller våra triangeltester.
- **`flush()` efter domen** och en signal när skräpet har lagt sig.
- **Lampornas tillstånd** och **händelser med skjutbanans namn**, så att PANG:s
  `DamageLedger` med reparera/ersätta och kedjereaktioner går att föra över.
- **Krossljud via feedback-holdoff.**

Själva bryggan skrivs först när skjutbanan ska bytas. Fram till dess håller vi
bara gränssnittet rent: `Impact` in, händelser ut.

## Faser

| # | Vad | Klart när |
|---|---|---|
| 0 | ADR 0007: Jolt och skadesystemet (lager, data, determinism) | ADR antagen |
| 1 | `engine/damage/`: `Impact`, skademodell med lager, fatigue och flaw, delgraf, fästen, händelser. Ren logik med tester utan rendering | tester gröna |
| 2 | Sönderdelning: tunn skiva, solida plansnitt med fyllda snittytor, trä som spricker, buckla och träffmärken i shadern. Tester för determinism (samma frö ger samma flisor) och vattentäta bitar | tester och bilder |
| 3 | Fysikbryggan: lata kolliderare från structure och möbler, skräpkroppar, bakning till MultiMesh, budget per profil | bilder och prestanda |
| 4 | Nivå 0 och 1 för alla kinds | varje kind går sönder |
| 5 | Hjältedelar: tavla, broderi, ljuskrona, vas, fönster, stol | granskat i bild |
| 6 | Orsaker: testvapen med musen (stråle), fall, stöt och kast. Nya steg i haunt_director: `damage` och `throw`. Tween-effekterna flyttas till fysiken | demot fungerar |
| 7 | **Nytt demo, "Krossrummet"**: ett rum fullt av saker där man skjuter med musen och ser kedjorna i slowmotion-repris. Det blir också provbänken för att byta skjutbanans grafik | demot granskat |
| 8 | (Senare) Bryggan till skjutbanan | när skjutbanan byts |

## Öppna frågor

1. Är det okej att slå på Jolt via ADR 0007, eller ska vi skriva en egen enkel
   integrator som den för dörrarna? Min rekommendation är Jolt.
2. Vilket tema ska det nya demot ha? Ett eget rum (kök eller salong), eller ett
   rum i Borgvattnet?
3. Ska trasiga saker ligga kvar när man laddar om eller kommer tillbaka? Det kräver
   att delarnas tillstånd sparas i den logiska staten. Skräpets exakta läge kan
   genereras om deterministiskt.
4. Hur exakt måste skjutbanans poängsättning och regler bli i WorldScript-versionen?
