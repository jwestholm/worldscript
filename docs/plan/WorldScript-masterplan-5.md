# WorldScript 5.0 – långsiktig masterplan

**WorldScript 5.0 • Masterplan • 23 december 2026**

Detta dokument är projektets övergripande produkt- och utvecklingsplan, baserad på [v1 – teknisk förstudie](https://chatgpt.com/space/page_8d3d64bffac08191b1e94a4e10618bdd), [v2 – fördjupning](https://chatgpt.com/space/page_ff239b5165288191989fda5af2fce87a), [v3 – självväxande världsplattform](https://chatgpt.com/space/page_1e594f142edc8191a19aef3957654810) och [v4 – den spelbara skogen](https://chatgpt.com/space/page_a688d0e07fe48191adea2a4e21c8c042). V5 ersätter tidigare arkitekturbeslut där de står i konflikt, men inte forskningsreferenser eller tidigare resultat.

**Huvudbeslut:** Experiment 0 är fortfarande en enda vacker proceduralt genererad virtuell skog i ett fristående Godot-projekt. Den får inte försenas av en framtida plattformsarkitektur. Samtidigt anges ett mycket litet kontrakt för data, generatorer och resultat som gör det möjligt att växa vidare utan att göra skogen till ett återvändsgränd.

Arbetet avser fristående virtuella spel och miljöer med vanliga, generella spelkontroller och presentation på valbar skärm/projektor. Fysisk vapenträning och träffdetektering ligger utanför forskningen. Inga befintliga produktionsprojekt har ändrats eller körts. Inga mätningar har utförts på Jimmys dator.

**Läsordning:** Jimmy kan börja med produktvision och beslut (§1–2), första experimentets framtidssäkring (§8–9) och Codex-uppdraget (§11). Tekniska utvecklare läser kontrakten i §3–7. Claude får det oberoende granskningsuppdraget i §12.

### Vad som är verifierat och vad som inte är det

- **D – dokumenterat:** befintliga standarder, motorns funktioner, aktuella projektdokument och licenser.
- **H – hypotes/design:** föreslagna WorldScript-kontrakt, acceptansmål, framtida produktbeteenden och arkitekturval som inte implementerats.
- **M – mätt:** ännu inga nya benchmarkresultat, ingen egen körning av E0, ingen verklig prestandaverifikation på GTX 1070. V4:s pixelmatematik är beräknad, inte GPU-mätning.

Rapporterna är beslutsunderlag och en roadmap, inte en utfästelse om att autonoma AI-system redan kan skapa valfri produktionsklar värld. Villkor och versionsstöd i externa projekt ska verifieras när de väl blir beroenden.

## 1. Visionen 2031: WorldScript som en generativ spelstudio och världsspelare

Föreställ dig en användare som med en handkontroll, en textchatt eller på svenska berättar:

"Jag vill gå omkring i en övergiven gammal nöjespark på kvällen. Det ska vara dimmigt, lite kusligt men inte otäckt. Låt mig leta efter fem försvunna föremål. När jag hittar dem startar det gamla pariserhjulet."

WorldScript visar en enkel spelbar värld snabbt. Den frågar bara om det som faktiskt är avgörande och inte går att anta. Under provspel säger användaren "gör det större", "ta bort dimman", "gör det till vinter", "lägg till en märklig karaktär som hjälper mig", "spara som ett nytt spel". Varje ändring är validerad, synlig och kan ångras. Regeln om fem föremål förblir identisk när det visuella uttrycket byts. Användaren kan spela från en projektor eller vanlig bildskärm, med konventionella spelkontroller, även utan nät. En kompis kan få ett portabelt spelpaket utan egen AI-prenumeration.

När en ny miljö krävs kan redan godkända generatorer för natur, byggnader, möbler, material, karaktärer, dialog, ljud och spelmekanik kombineras. En generator kan exempelvis skapa en familj av träbänkar med varierande dimension och stil, inte en enda modell. Saknas en verklig förmåga får skaparen omedelbart en användbar reservlösning, medan ett separat utvecklingsuppdrag kan föreslås. Ingen produktionskod förändras under pågående spel.

### Tre produktlägen i den mogna visionen

| Läge | Användarnytta | Vad användaren aldrig behöver se |
|---|---|---|
| Creator | Beskriva, prova, redigera, skapa världar, ångra, spara, exportera | Interna scheman, git, kod, generatorers filvägar |
| Player | Spelbibliotek, offline, vald display och kontroll, pausa/spara/fortsätt | Codex, Claude, Python, Blender, licensnycklar |
| Workshop (senare, utvecklare) | Skapa och granska nya generatorfamiljer och förmågor, katalogisera dem | Workshop är inte normal Player-funktion och är inte automatiskt godkänd kodexekvering |

För Jimmy: projektorn och separat skärm fungerar som presentation/Creator när så önskas. För andra: standarddesktop, med framtida exporter till ytterligare plattformar där faktiskt stöd bevisas. Den logiska världen är inte upplösning, rendering eller gränssnitt.

### Realistisk mognad på fem års sikt (H, inte tidslöfte)

| Förmåga | Dokumenterad teknik idag | Realistisk produktmålbild | Vad WorldScript måste lösa |
|---|---|---|---|
| Procedurala virtuella miljöer | Noise, meshes, LOD, instansering, shaders | Stora tematiska miljöfamiljer med stabil layout | Stil, kontroll, budget och reproducerbar receptkomposition |
| Text → spel | LLM structured outputs och no-code-system | Snabba spelbara spel i kända genrefamiljer | Exakt domänspråk, feedback, semantisk validering |
| Iterativ redigering | UI, snapshot, versionskontroll | Naturliga kommandon med preview/undo | Bevara avsikt och undvika destruktiva ändringar |
| Personlig dialog | TTS/ASR, dialogsystem, lokala modeller | Repliker och enkel personlighet i kontrollerade roller | Kontinuitet, svenska kvalitet, latency, avgränsning |
| Dynamiska berättelser | Tillståndsmaskiner, storylets, LLM | Händelser och variation ur godkänd katalog | Spelbarhet, konsistens och minne över tid |
| Beständiga världar | Chunk streaming och sparning av delta | Återbesök med sparade förändringar | Stabil koordinat/ID/seed och migrering |
| Fotorealistiska miljöer | PBR, bakning, fotoreferenser, hybridassets | Mycket visuellt övertygande miljöer på lämplig hårdvara | Automatiserad kvalitetskontroll och stilkomposition |
| Ny funktion utvecklad av AI | Coding agents, test/CI | AI föreslår och utvecklar granskade generatorfamiljer | Isolering, testkvalitet, schema och promotion |
| Alla typer av spel från fri text | Inget sådant generellt, pålitligt system verifierat | Stor, växande men ändlig täckning av spelmekanik | Öppen forskningsfråga; aldrig lova obegränsad täckning |

Fem år ger möjlighet till en större plattform om tid, mätning, intresse och resurser finns. Det är inte en anledning att bygga fem års infrastruktur idag. Den viktigaste egenskapen är inte att en AI kan skriva kod. Det är att ett spel kan **leva vidare som data när AI:n är borta**.


## 2. Slutlig rekommenderad arkitektur: ett växande innehållssystem, inte en ny spelmotor

Den centrala strukturen från v4 behålls och görs explicit. Vi standardiserar utbytet med **speldata**, inte renderings-API:er. Godot är första motor och långtidsval så länge den bevisar kvalitet och prestanda; det är inte ett krav att den ska vara den enda motorn för all framtid.

```text
Creator (text, röst, enkla manuella kontroller)
    │ validerat ändringsförslag
    ▼
Recept / WorldIR (avsikt, relationer, speldata)
    │ resolve godkänd version av förmåga
    ▼
Generatorer (deterministiska eller sparade resultat)
    │ materialiserad semantisk layout + visuella/ljudtillgångar
    ▼
Kompilerat världspaket ─────────► Player (Godot)
    │                                │
    │                                └► separat sparat speltillstånd
    └► historik / kontrollerade varianter

Workshop (isolerad utveckling) ─► granskad generatorrelease
                 aldrig direkt till en pågående Player
```

**E0 behöver faktiskt bara receptet, ett par generatorfunktioner, en liten layout och en Godot-scen.** Creator börjar som knappar och en meny. Ingen separat backend, registerserver, egen renderare, pluginruntime eller databas. När två och tre spel har visat samma behov kan de andra rutorna växa fram.

### De långsiktiga separationsgränserna

| Skikt | Äger | Äger inte |
|---|---|---|
| Authoring | Användaravsikt, ändringsomgångar, preview | Pågående logisk spelsimulering |
| Recept | Parametrar, stabila referenser, deklarerade relationer | Motorintern nodgraf, meshbuffer, API-nyckel |
| Generator | Beräknade resultat från kända inputs + seed | Rätt att välja spelregler eller ändra andra generatorer |
| Presentation | Mesher, material, ljud, LOD, sprites, rendererprofil | Kanonisk poäng/timer/objektidentitet |
| Player | Godkänd värld, regler, vanlig input, ljud/bild | Kodgenerering eller obligatorisk AI-tjänst |
| Save | Beständigt speltillstånd, ID, förändringar | Temporär cache, rå prompt, hemliga data |
| Workshop | Utvecklingsuppdrag, granskningsprov, version och licens | Automatisk aktivering av godtycklig ny kod |

I praktiken kan alla förutom Workshop i början vara GDScript-funktioner i samma projekt. Ett diagram med sju delar betyder inte sju tjänster. Fysiska spelmotorer, animation, ljud och GUI återanvänds i Godot. Recepten ska inte redefiniera allt som motorn redan gör.

### De fem arkitekturkontrakten som ger framtidssäkring

1. **WorldSpec** – en datafil för användarens avsikt och seed, liten i E0.
2. **GeneratorContract** – namn, version, kända parametrar/utdata och begränsningar; först README + en minimal maskinläsbar beskrivning.
3. **ResolvedLayout** – det genererade resultatets logiska identiteter och placering (växtslag, position etc.), separerat från Godot-mesh och material. E0 kan vara en array av dictionaries.
4. **PresentationProfile** – lokala visualiseringsval (LOD, ljuskvalitet, detalj), inga förändringar i logiska regler.
5. **Save/Package** – senare data, versioner, tillgångshashar och spelsparning. E0 skyddar recept och eventuell layout i vanlig fil; inget fullständigt share-format krävs.

**Framtida styrprincip:** lägg bara till en abstraktion när minst två verkliga funktioner eller användningsfall visar varför den behövs. Bevara enkla dataformat så att en ny motor eller Rust/C++-generator kan läsa dem utan att behöva tolka GDScript-noder.

### Principer som alla utvecklingsagenter ska följa

- **Tänk stort. Börja smått. Bygg återanvändbart.** Framsteg är synlig, spelbar funktion, inte antal införda ramverk.
- Bevisa en familj med flera konkreta varianter innan generell arkitektur.
- Ändra inte andra produktionsprojekt. Ingen fysisk vapenträning, fysisk träffdetektering eller motsvarande specialintegration i WorldScript.
- Recept och logiskt tillstånd är data; presentation kan bytas utan att spelet ändras; spara stabila referenser.
- Inget obligatoriskt moln, API-anrop eller utvecklarverktyg i Player.
- Använd motorns inbyggda komponenter först. Inga nya beroenden utan konkret problem, alternativ, licens och verifieringsplan.
- All ny exekverbar kod tillkommer genom separat utveckling och kontrollerad promotion. Ingen okänd kod från chatt/paket körs i Player.
- Ge tydliga begränsningar i stället för påhittad funktionalitet. Dokumentera mätt, beräknat och antaget separat.
- Mät samma scen/seed före och efter prestandaförändring; ändra en faktor i taget.
- Förslag ska vara reversibla. Bevara senaste spelbara revision och gammalt paket vid migration.
- Spara licens- och ursprungsinformation på externa beroenden/tillgångar. Låna idéer öppet men kontrollera återanvändningsrätt.
- Prioritera tillgängliga vanliga kontroller, begriplig skärmvisning och spelkänsla framför tekniskt spektakel.
- Agentsamarbete är ett sätt att göra arbete bättre, inte en egen produktfunktion. En liten välformulerad uppgift med oberoende granskning är bättre än många otestade förändringar.


## 3. Ett gemensamt språk för virtuella världar

### 3.1 Standarderna lär oss att skilja avsikt från utdata

| Källa/projekt | Funktion och mognad (D) | Vad vi lånar | Vad vi inte måste implementera |
|---|---|---|---|
| [OpenUSD](https://openusd.org/release/intro.html), [repo/licens](https://github.com/PixarAnimationStudios/OpenUSD/blob/dev/LICENSE.txt) | Etablerad scenrepresentation, komposition, lager, varianter, referenser, överskrivningar. Aktuell dokumentation anger TOST-licens; licensfil har tredjepartsdelar. | En värld kan bestå av återanvändbara komponenter och icke-destruktiva overrides. | USD-runtime, kompositionsmotor, DCC-plugins eller alla dess regler. Inte ett komplett spelspråk. |
| [glTF 2.0](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html), [repo/licens](https://github.com/KhronosGroup/glTF/blob/main/LICENSE.adoc) | Etablerat Khronos-format för effektiv leverans av mesh, material, animation, noder; licenser per fil, bl.a. CC BY 4.0/Apache 2.0. | Portabla genererade grafiktillgångar i GLB, väldefinierade material och extensions. | Inte kanonisk spellogik/seed eller universellt kompilerade shaders. |
| [MaterialX](https://github.com/AcademySoftwareFoundation/MaterialX) / [Overview](https://materialx.org/docs/api/) | Apache-2.0, rik materialgraf för utbyte mellan renderer/DCC, etablerad men backendstöd varierar. | Deklarativa materialinputs, noder, graf och texturnivåer. | En full materialgraphcompiler eller direkt MaterialX-import i Godot. |
| [JSON Schema 2020-12](https://json-schema.org/draft/2020-12) | Etablerad deklarativ schemavalidering. | Typade data, dokumenterade defaults/enums, schema-ID, max/min, definitionsreferenser. | Ny generell parser eller regelmotor. Schema säger inte att ett virtuellt rum är spelbart. |
| [Flecs](https://github.com/SanderMertens/flecs), [EnTT](https://github.com/skypjack/entt) | MIT, C/C++ ECS; etablerade projekt, olika API. | Entitet ID + komponentdata + betrodda system. | Komplett ECS-bibliotek ovanpå Godot innan det behövs. |
| [RFC 6902](https://www.rfc-editor.org/rfc/rfc6902) | JSON Patch | Ändringsförslag kan jämföras, valideras och återställas. | Fri JSON-path-exekvering från LLM; en begränsad domänlista räcker. |
| [RFC 9562](https://www.rfc-editor.org/rfc/rfc9562), [RFC 8785](https://www.rfc-editor.org/rfc/rfc8785) | UUID respektive kanonisk JSON | Stabila IDs och verifierbara hashes när data serialiseras konsekvent. | Universell determinism för flyttal, fysik och pixelutdata. |

OpenUSD stödjer verkliga sammanslagna scenbeskrivningar, lager med styrkeordning, references, variants och extensible schemas; det är relevant för en framtida tillgångspipeline men skapar också komplexitet. WorldScript behöver i början bara composition (använd en känd prefab/generator plus parametrar), en uttrycklig override och stabil referens. Undvik flera djupa arvskedjor, implicita overrides, delvis överlappande viktordningar och dynamisk kod i recept. Fråga "vad betyder världen?" snarare än "hur sparar Godot detta som en nod?". Godot [rekommenderar glTF för 3D-import](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html); därför blir GLB bra som **deriverad** portabel mesh. MaterialX är framtida offline-materialutbyte, inte runtimekrav.

### 3.2 Domäner och ägarskap

En framtida WorldSpec ska kunna uttrycka nedanstående. Tabellen är en önskad modell, inte en instruktion att implementera allt i första versionen.

| Domän | Kanonisk beskrivning | Motor-/generatorutfall |
|---|---|---|
| Objektfamilj | ID, parametrar, mått, taggar, semantiska ankare | Mesh, sprite, ljud, kollisionsproxy |
| Objektinstans | Stabilt entity ID, familjereferens, transform, variant, relationer | Godot-nod/instans, annan backend senare |
| Material | ID, fysisk/visuell avsikt, base color/roughness/metall, ev. egenskaper för virtuell kontakt | Shader/texturnät/ljudrecept; inte en godtycklig kodsträng |
| Geometri | Recept/artifact-ID, dimensioner, referensversion | Mesh, glTF, ett höjdfält, LOD-varianter |
| Miljö/biom | Region, stil, klimatzon, innehållsstruktur | Terräng, objektplacering, materialmasker |
| Ljus/atmosfär | Solriktning/tid, ljusfärg, dimtyp, konstnärlig avsikt | Renderarprofilens ljus och bakning |
| Väder/årstid | Tidsberoende tillstånd, exempelvis regn och snötäcke | Visuella transformeringar och ljud; regler får reagera uttryckligen |
| Fysik | Spelrelevanta virtuella kroppar, ytor, massa/friktion om behövt, kollisionsgränser | Godot-fysik eller annan backend; approximation tillåten |
| Animation | Clip-/receptreferens, rigg, avsikt, semantisk pose och tid | Animationsblend, visuella IK-korrigeringar |
| Karaktär | ID, utseendefamilj, egenskaper, dialog och virtuella mål | Rigg, dialog, animation; lokal/bakad TTS där relevant |
| Ljud | Recept/klipp, miljöprofil, buss, spatial placering | AudioStream, loopar, reverb, mixning |
| Relation | Inuti, innehåller, ansluten till, använder material, sitter vid | Validerad referens/constraint |
| Spelregel | När händelse, om villkor, gör tillåten effekt | Betrodd interpreter/motorkomponent |
| Händelse | Unikt ID, typ, source, tick/tid, typad payload | Betrodd passage i motorns eventkö |
| WorldState | Poäng, progression, virtuella föremålstillstånd och beständiga ändringar | Sparad snapshot/delta oberoende av grafikprofil |

Arv bör vara begränsat och tydligt. Exempel: natur/skog → barrblandskog, med style/season overrides. Det betyder inte att alla generatorer ska ärva samma basklass för allt. Komponentkomposition och parametrar är normalt lättare än vilja att representera varje tänkbar betydelse på en gång. Vid motstridiga constraints, avvisa eller fråga, inte slumpmässigt välja en vinnare.

### 3.3 E0-filformat: föreslagen liten, läsbar JSON

Detta är en illustrativ schemaidé, inte en redan implementerad WorldScript-standard. Anpassa fälten endast så att de verkligen behövs för skogen. En seed lagrad som sträng undviker att ett 64-bitars heltal tappar precision i ett språk vars JSON-tal använder IEEE 754. Frys dokumenterad koordinatkonvention (meter, Y upp, högerhänt; Godots kameraframåt -Z), generatorversion och algoritmrevision för reproducerbarhet.

```json
{
  "schema_version": 1,
  "world_id": "forest-demo",
  "generator": {
    "id": "world.forest",
    "version": "0.1.0",
    "rng_version": "forest-seed-v1"
  },
  "seed": "0x0000000000000017",
  "units": "m",
  "coordinates": "right-handed-y-up",
  "size_m": {
    "x": 128,
    "z": 128
  },
  "cell_size_m": 32,
  "terrain": {
    "profile": "gentle_hills"
  },
  "vegetation": {
    "tree_count": 512,
    "species": ["spruce", "birch"],
    "layout": "clustered"
  },
  "style": {
    "palette": "nordic",
    "season": "summer",
    "time_of_day": "afternoon"
  }
}
```

Skilj visual quality från style: lagra **Low/Medium/High** som lokal preferens i Player, inte ett fält som ändrar skogens logiska antal. Det finns ingen brådska att implementera allt ovan (exempelvis en årstidsswitch). En enkel, dokumenterad, strikt JSON med validering i GDScript räcker. Full JSON Schema-fil först när Creator eller extern generator delar kontraktet; E0 kan använda ett dokumenterat litet subformat eller en schemafil som används i separat test, ingen Python-runtime. [JSON Schema spec](https://json-schema.org/draft/2020-12). Validera dessutom beroenden, namngivna arter, rimliga maxvärden, referenser och koordinatsystem i vanlig kod; att JSON har rätt typ är inte tillräckligt.

**ResolvedLayout** är en separat struktur eller fil: en lista med stabilt ID, familj/variant, position, eventuell skalning och logiskt nödvändig virtuell kollisionsproxy. Godots renderer får skapa MultiMeshes och resurser från layouten. Definiera ID oberoende av arrayposition, nodnamn och genereringsordning. I E0 kan deterministiskt ID vara en dokumenterad kombination av world_id, cell och plant_slot. I en större katalog kan UUID v5 från stabilt namn/namespace passa för genererade objekt, UUID v4/v7 för användarobjekt. RFC 9562 UUID v5 använder SHA-1 enligt standard, inte som säkerhetskontroll; SHA-256 används separat för innehållsintegritet. Stoppa ID-kollisioner. Om en ny layoutversion verkligen gör om placeringarna är det en ny världsrevision, inte en automatisk mutation av tidigare sparning.

### 3.4 Det framtida spelspråket: lite deklarativ logik istället för fri exekvering

Börja i E1 med en Godot-runda, vanlig signalhantering och parametrar. Följande principer blir aktuella när två olika spel behöver samma regelrepresentation:

- Entities har ID, komponenter och referenser. Systems är betrodd motorkod, inte opålitliga AI-genererade scripts.
- Regeln beskriver en händelse och validerade villkor/effekter (ECA). Händelse-envelope har id, kind, tick, source, schema/version och payload.
- En reducer/säker dispatcher ändrar tillstånd med dokumenterad ordning, idempotens och budget, så att duplicerat event inte ändrar poäng två gånger.
- Eventcykler och obegränsat rekursiva konsekvenser avvisas eller bryts av fast budget. Godot-fysik interagerar där det är relevant, men sparformatet behöver en egen betydelse för viktiga virtuella resultat.
- Alla presentationer observerar samma logiska tillstånd. InputMap översätter standardkontroller till generella spelarhandlingar.
- Vid en sparning fångas själva state, inte alla rendernoder, animation frames eller AI-promptar.

Neutral virtuell regelidé: vid valt färgobjekt och pågående runda, om färgen matchar målet, lägg till poäng och markera objektet samlat; responsanimation är kosmetisk. Deadline/timer stänger rundan. Detta blir en testbar kombination av kända mekaniker från v4, utan behov av ny produktionskod för varje variant.

### 3.5 Format som överlever förändring

Tre saker har olika livscykler:
- **WorldSpec** är ett redigerbart recept.
- **Build/lock-manifest** pinnar exakt generatorrevision och tillgångar, seed, beroenden, genererad layout.
- **WorldState** sparar speltillstånd och beständiga ändringar. Gamla filer laddas i gamla semantiken eller migreras uttryckligt till ny version, aldrig genom att köra senaste generator automatiskt.

Spara generatorversion även om den idag alltid är 0.1.0. Godots [RandomNumberGenerator](https://docs.godotengine.org/en/4.6/classes/class_randomnumbergenerator.html) anger att den underliggande algoritmen är en implementationsdetalj. En seed är inte ett långtidslöfte. Om algoritmen ändras, behåll gammal implementation eller spara det faktiska resultatet; om determinism mellan språk senare blir viktig, använd en liten definierad PRNG med testvektorer (exempelvis [PCG minimal C](https://github.com/imneme/pcg-c-basic), Apache-2.0; inte ett E0-beroende). Kvantisera positions-/dimensionsdata vid semantisk jämförelse när lämpligt; dokumentera tolerans. Kanonisk JSON (RFC 8785) eller en liten explicit serialiseringskonvention med sorterade nycklar och fast talrepresentation kan ligga till grund för hash. Hasha aldrig Godots råa objektminne.

Migrationsprincip: läs gammal version, validera, föreslå ny kopia, kör tester, visa preview, behåll originalet och godkänn innan en ny revision aktiveras. Rendererbyte får inte göra om gammal världsdata.


## 4. Självbeskrivande generatorer och ett bibliotek utan kontextproblem

Den största långsiktiga möjligheten är att **AI:n aldrig behöver läsa hela motorbiblioteket för att skapa ett nytt spel**. Varje generator annonserar vad den kan göra, genom en maskinläsbar kontraktsbeskrivning som även människor kan förstå. Tänk en katalog, inte en enorm prompt.

### 4.1 Vad en generator ska beskriva

Målet är att exempelvis WorldScript i framtiden ska kunna svara på "Vilka träd kan du skapa? Har du något som passar en nordisk vinterpark?". Katalogen bör då erbjuda stabila ID:n, taggar, kort beskrivning, kompatibla indata, utdata och resursbegränsning, inte källkod på 2000 rader.

| Fält | E0 | Moget bibliotek |
|---|---|---|
| ID/version | Ja: `world.forest@0.1.0` | Stabil family ID, semver, exact hash |
| Beskrivning/tags | Kort text och artlista i README eller liten JSON | Svenska/engelska, kategorier, alias och synonymer |
| Parametrar | Några kända typer och gränsvärden | JSON Schema 2020-12 med lokala versionslåsta refs |
| Utdata | Känd layout/mesh/materialreferens | Typed ports, units/bounds, output schemas |
| Implementation | Betrodd GDScript-funktion | Referens till godkänd kodrelease, språk/backend och digest |
| Determinism | Seed + generation/RNG-version | Testvektorer, cachad output, dokumenterade begränsningar |
| Kostnad | Konkreta maxvärden för experimentet | Estimerad och uppmätt tids-/minnesbudget, timeout, resource class |
| Kompatibilitet | Godot-version och GL-bas | Renderer-/plattformskrav, fallback |
| Exempel/preview | Två–tre seeds, bilder | Visual contact sheets, exempelrecept, capabilities i andra miljöer |
| Test/ursprung | README, testresultat, licens | Godkännandestatus, verifierad release, SPDX/assetprovenance |

E0 behöver inte en separat service. En liten `generator.json` eller kort dokumenterat manifest i projektmappen räcker när den första self-description demonstreras. Den måste stämma med implementationen. Om man skapar ett schema automatiskt från kodannotationer, använd schema- och testsamstämmighet som kontroll. Manuell minimal beskrivning är annars helt godtagbart.

Exempel på **framtida** manifest, reducerat E0-utkast, inte ett nytt obligatoriskt API:

```json
{
  "id": "world.forest",
  "version": "0.1.0",
  "description_sv": "Genererar en liten seedad virtuell skog.",
  "tags": ["nature", "forest", "spruce", "birch"],
  "input_kind": "ForestRecipeV1",
  "output_kind": "ResolvedForestLayoutV1",
  "seed_policy": "forest-seed-v1",
  "renderer_baseline": "godot-compatibility",
  "limits": {"max_tree_count": 2048},
  "status": "experimental",
  "examples": ["recipes/forest-default.json"]
}
```

Max 2048 är en föreslagen **testgräns** från v4, inte ett uppmätt kapacitetstak. Manifestet ska börja med status experimental och bli approved först efter kvalitetsgrind. Implementera inte statusserver eller signering i E0; godkännande kan vara en granskad Git-revision med tydlig testlogg.

### 4.2 Maskinläsbar funktionsbeskrivning

[JSON Schema 2020-12](https://json-schema.org/draft/2020-12) ger `$id`, lokala `$ref` och `$defs`, typer, enum, minimum/maximum och `additionalProperties:false` för enkla objekt; `unevaluatedProperties:false` kan behövas vid sammansatta scheman. Inga nätbaserade schema-refs i Player. [python-jsonschema](https://github.com/python-jsonschema/jsonschema) MIT är en etablerad verktygslösning för eventuell Creator/CI; [JSON Schema Test Suite](https://github.com/json-schema-org/JSON-Schema-Test-Suite) MIT kan verifiera validatorn. De är inte E0-beroenden. Godot E0 validerar kända detaljer med GDScript och fixtures; en schemafil för framtiden får inte vara ett extra arbete som hindrar skogen från att synas.

MCP är **gränssnitt till katalogen**, inte katalog eller intern motor. En [MCP tools-spec](https://modelcontextprotocol.io/specification/2025-11-25/server/tools) beskriver name/description/inputSchema, valfritt outputSchema, paginering och list-change. [MCP Python SDK](https://github.com/modelcontextprotocol/python-sdk) MIT är ett framtida utvecklingsverktyg. MCP-annotations är beskrivningar, inte säkerhetsgaranti. Världens lock-manifest måste peka på godkänd version oberoende av om ett MCP-verktyg är tillgängligt idag. En framtida Creator kan erbjuda begränsade funktioner såsom sök katalog, beskriv generator, skapa verifierbart utkast och validera. Ingen godtycklig shell-/filåtkomst via katalogen; inga okända scripts från ett världspaket. Pinna protokoll- och toolversion, kontrollera behörigheten innan exekvering.

### 4.3 Från tio till tusen förmågor

**Tio förmågor:** en mapp med JSON/MD och en enkel listfunktion. Filtrera art, kategori, outputtyp. Inga embeddings.

**Femtio–hundra förmågor:** indexera korta beskrivningar, synonymer och taggar. [SQLite FTS5](https://www.sqlite.org/fts5.html) (SQLite public domain) ger offline fulltextsökning och BM25-ranking. Sök på "gran", "vinterträd", "park", "lågpoly". Filtrera på kompatibilitet först. Svenska synonymordlistor kan vara effektivare än stor språkmodell.

**Tusentals förmågor:** först kategori/typed constraints (kan generatorn faktiskt producera önskad typ och stil?), sedan fulltext och eventuell lokal embedding-rerank, hämta topp 3–8 relevanta kontrakt. Visa bara fulla schemas/exempel för den lilla mängd som faktiskt väljs. Sammanfatta katalogtäthet, inte hela historiken. Målet är att kontextstorleken växer med en uppgifts komplexitet, inte med totala bibliotekets objektantal. Modellens osäkra rangordning är ett förslag; host validerar resultat och resursgränser.

Exempel: användaren ber om en gammaldags parkskog med björkar och låga buskar. Sök bland naturgenerators, material och atmosfär. Befintlig skogsgenerator används med stilparametrar; om buskfamilj saknas, föreslå avgränsad ny kapabilitet. AI behöver aldrig se koden för samtliga möbler, ljud och karaktärer. Den använder ett eller ett fåtal tydliga kontrakt.

### 4.4 Hur varje nytt spel gör biblioteket mer användbart

1. **Sök först:** identifiera vad användaren verkligen kräver (funktion, dimension, stil, constraints).
2. **Parametrisk variation:** använd en befintlig familj och variation om det räcker.
3. **Komposition:** kombinera redan godkända enkelkomponenter med registrerade inputs/outputs.
4. **Gap report:** lista saknade förmågor med exempel, nyttovärde och bevis att befintlig generator inte räcker.
5. **Ny familj:** beställ separat utveckling enligt Workshop-processen. Ny kod ska inte vara första svaret på varje mening.
6. **Granskning:** testschema, genererade varianter, enkel kontaktkarta, licens/provenance, budget och verifierad release.
7. **Promotion:** lägg den godkända familjen i katalogen, uppgradera inte gamla spel automatiskt.

En mekanisk väggursfamilj i en virtuell miljö kan till exempel variera form, diameter, färg, visare och stil utifrån parametrar. Det är en rent dekorativ modell/tidsvisning. Dess funktion som virtuellt föremål återanvänds i museum, hem, cirkus och mysterium. En ny generator baserad på den gamla ska skapa variationer, inte ersätta och förvanska alla tidigare sparade väggur.

### 4.5 Mäta ackumulerande nytta, inte antal filer

Mät ett fast representativt testset, exempelvis 50–100 önskemål när plattformen är mogen nog (första set är mindre). Benchmarkfrågor fryses före ny release. Räkna även svårigheter och avvisade uppgifter, inte bara lyckade.

| Mått | Definition |
|---|---|
| Täckning | Antal testönskemål som uppfylls godkänt av befintliga kapabiliteter / alla testönskemål |
| Återbruk | Antal materialiserade instanser eller funktioner som använder en tidigare godkänd kapabilitet / alla materialiserade instanser eller funktioner (rapportera båda måtten separat) |
| Parametrisk återanvändning | Antal accepterade variationer inom befintlig familj / antal önskade familjevariationer |
| Gap andel | Antal önskemål med en verklig saknad förmåga / hela testmängden |
| Nyttig promotion | Godkända nya familjer som används i ≥2 skilda spelidéer / alla föreslagna familjer före release |
| Time to playable | p50/p95 tid från giltig avsikt till första spelbara resultat |
| Utvecklingstid | Manuell/agent-tid per ny godkänd familj och per nytt färdigt spel |
| Offlinegrad | Antal kompatibla, förvaliderade uppgifter som kan utföras offline / alla berättigade uppgifter |
| AI-call count | Antal anrop till fri-texttolk eller utvecklingsagent per färdig värld; separat faktisk fakturerad API-kostnad där relevant |
| Regression | Antal gamla paket/fixtures som fortfarande passerar utan ny generator / alla frysta regressionsfall |

Räkna inte en simpel trädinstans som "ny förmåga". Antal 1000 träd kan blåsa upp återbruksgraden; redovisa familje- och instansnivån separat. Avvisningar är inte återbruk. Mät om de nya generatorerna minskar tiden till nytt spel med oförändrad kvalitet. E0:s mätning är liten: två arter, tre seeds, genrer/biomvarianter som kan uppnås med samma kod, verifierad visuell variation.

### 4.6 Förbättra utan att ändra äldre spel

Generatorrevisioner är immutabla efter godkännande. Större förbättring blir ny version och ny cache-/assetnyckel. Semantic versioning är ett kommunikationsverktyg, inte bevis på identisk output. Även en patch kan ändra landskapet. Ett äldre paket behåller exakt ID/version/hash, beroenden, seed och tillgångar eller fryst layout. Om ny version ska användas skapas en ny revision med preview, tester och explicit migration. Med `world.lock` först när flera generatorer kombineras.

Att söka efter en ny generatorversion och att faktiskt uppgradera ett sparat spel är två olika operationer. Detta är ett av få arkitekturbeslut som får stor framtida konsekvens.


## 5. Samverkan mellan generatorer: en gemensam verklighetsbeskrivning

Det finns en viktig risk i idéen om tusentals generatorer: 1000 isolerade specialprogram kan göra plattformen sämre. En byggnadsgenerator som hittar på sina egna material, terräng och ljus kommer inte samarbeta med en möbelgenerator. Generatorer bör därför dela små semantiska kontrakt och **gemensamma fält**.

### 5.1 Två slags grafer, inte en universalgraf

1. **Generering (DAG):** en riktad acyklisk beroendegraf. Varje generator får kända, versionslåsta inputs och lämnar data/artefakter. När en input ändras markeras berörda utdata för omberäkning. Under E0 är grafen bara fyra/fem anrop i fast ordning; behövs inte en grafmotor.
2. **Runtime-state:** väder, tid, årstider, animationer och spelregler ändras över tid. Återkopplingar hanteras med uttryckliga state transitions eller diskreta uppdateringssteg, inte en osynlig cirkel i genereringsgrafen. Världens layout ska inte genereras om vid varje väderhändelse.

```text
seed + forest recipe
  ├─ terrain ───────────────────┐
  ├─ moisture/biome ────────────┼──► surface/material mask
  │                             │            │
  └─────────────────────────────┴────────────┴──► vegetation layout
                                                   │
                                                   └─► scene
season + weather + light time ───────────────────────► presentation/audio
```

Skapa terräng och lutningsdata en gång. Markmaterial och träd läser samma höjd-/fuktmask. Om torr mark ändras till våt i vädret, uppdateras roughness, atmosfär och virtuella ljudprofiler utan att träden flyttas. Ändras däremot den *statiska* biome-/fuktdefinitionen genom redigering kan det påverka växtlayout, men det blir en ny logisk revision. Den gamla världen är fortfarande spelbar. **Säsong som visuell variant** och **säsong som verklig spelfunktion** måste deklareras skilt. Om vinter medför ny virtuell isfysik är det en spelregel/explicit ändring, inte följd av en grafikprofil.

Källor: [Houdini PDG/TOPs](https://www.sidefx.com/docs/houdini/tops/intro.html) visar granulära uppgifter med beroenden, [Unreal PCG](https://dev.epicgames.com/documentation/en-us/unreal-engine/procedural-content-generation-framework-node-reference-in-unreal-engine) förebild för spatial punktdata, attribut och subgrafer, [Blender Geometry Nodes fields](https://docs.blender.org/manual/en/latest/modeling/geometry_nodes/fields.html) demonstrerar fältbaserad återanvändning. [Red Blob Games – Making maps with noise functions](https://www.redblobgames.com/maps/terrain-from-noise/) är ett praktiskt förstahandsexempel på höjd + fukt → biome. [FastNoiseLite](https://github.com/Auburn/FastNoiseLite) MIT finns inbyggt i Godot. [Gaea](https://github.com/gaea-godot/gaea) MIT är en framtida Godot-addon att jämföra. [Python graphlib.TopologicalSorter](https://docs.python.org/3/library/graphlib.html) kan senare ordna datajobb och upptäcka cykler utan ett separat beroende om Python redan används i Workshop; E0 behöver inte Python.

### 5.2 Typer måste ha semantik

Ett höjdfält är inte bara "en array float". Det ska veta om höjderna är meter eller normaliserade värden, vilket område de täcker, upplösning, origo, axlar, generatorrevision och relevanta seeds. En generator kan annars ta ett schema-korrekt fält och ändå använda det fel. Överenskommelsen är en förutsättning för återanvändning mellan språk och generatorfamiljer.

| Porttyp (framtida) | Väsentlig semantik |
|---|---|
| FloatField | Enhet, bounds, origo, grid dimensions, sampling rule, koordinater, version |
| MaterialMask | Samma spatiala konvention, material-/marktaggar och version |
| InstanceSet | Stabilt entity ID, position/orientering, familj/variant, semantiska mått och materialref |
| AssetRef | Tillgångstyp, exakt hash/version, bounds, licens och fallback |
| RoomPlan | Rum, anslutningar, öppningar, geometriska gränser och constraints |
| ObjectAffordance | Semantiska förmågor/ankare (sitta, placera, öppna), dimensioner och ref |
| AtmosphereProfile | Stil, ljus, väder/årstid, presentation/ljudparametrar |
| RuleSet | Playable state, legitima händelser och avgränsade effekter |

Föreslagen cacheidentifiering senare: hash av kanoniska inputs, generator-ID/version, seed, tile/cell och upstream-artifact hashes. Samma färgpalettändring ska inte invalidera terrängen. Gemensam terränghöjdändring ska invalidera det som faktiskt beror på höjdfältet. Cache innehåller derivat, kan rensas, och är aldrig ensam beständig världsdata. Skriv endast validerad komplett output; atomisk fil-/revisionscommit med gammalt resultat kvar. Ingen cache/CAS-tjänst i E0, en minneslista motiveras av enkelhet.

### 5.3 Formgrammatik och constraints

Procedural geometri kan definieras som familjer: en byggnad → våningar → väggar/öppningar → tak. En möbel → stomme → ytor → ben/handtag. Välj mellan grammatik, direkt parametrisk matematik eller komposition beroende problem. [CityEngine CGA](https://doc.arcgis.com/en/cityengine/latest/cga/cityengine-cga-introduction.htm) visar regelbaserad byggnadsgenerering, men är kommersiellt och inte E0-beroende. [WaveFunctionCollapse](https://github.com/mxgmn/WaveFunctionCollapse) MIT hjälper lokala mönster; global sammanhängande värld kräver högre nivå av rumsgraf/constraints. [OR-Tools](https://github.com/google/or-tools) Apache-2.0 kan senare lösa layoutrestriktioner där en enkel direkt metod inte räcker. Inför ingen generell solver innan en konkret rumslayout behöver den.

Exempel på senare samverkan:
- Byggnad använder MaterialRef från gemensam virtuell katalog, med dimensioner/öppningsankare för möbler.
- Möbler läser RoomPlan, style och maxdimensioner; samma bordsfamilj kan skapa rätt uttryck för ett bibliotek eller kafé.
- Terräng lämnar elevation/slope/biome; parkens vägar, växter och rekvisita läser samordnade masker.
- En dag/natt-cykel ändrar ljus och ambience; visuellt väder och ljud har gemensam tid, men ingen AI väntar mellan frames.

### 5.4 E0-principen

Gör den minsta konkreta samverkan: en skogsreceptfil → höjdfält → trädplacering som läser höjdfält och stig-/täthetsmask → presentation. En färgpalett kan ändras utan att layouten ändras. Om det finns tid kan en fukt-/biommask från enkelt noise användas för färg/vegetationskluster. Det krävs **ingen** separat Climate-fysik, runtime-väder, graph editor, JSON-graph interpreter eller kartdatabas i E0. Få anrop, tydliga parametrar och kontrollerbar data.

Tester: samma seed/version ger samma logiska layout; annan seed skapar meningsfull variation; ändrad visuell färg påverkar inte placering; ett hypotetiskt förändrat höjdfält valideras som ny layout; cellordning ändrar inte layout. Använd inte processberoende hash eller ett enda globalt RNG som konsumeras i beroendeordning om detta ger inkonsistens. Ett kommande test för årstid ska visa att layoutens ID-/positionshash är stabil mellan visuell sommar/vinter.


## 6. Grafisk ambition: från skog med matematik till konstnärliga världar

Version 4:s E0 är ett bevis på att vi kan skapa matematiskt styrbar geometri och material. Det är inte ett beslut att WorldScript för alltid ska se lågpoly ut eller förbjuda alla externa tillgångar.

### 6.1 De sju metoderna kompletterar varandra

| Teknik | Styrka | Begränsning | Mogen rekommendation |
|---|---|---|---|
| Ren matematik | Liten source, reproducerbar, oändliga strukturella variationer | Natur/byggnader kan se artificiella ut; detaljer kräver kunskap | Bas för familjer, layout, terräng och variation |
| Procedurala shaders | Material varierar utan stora bildbibliotek | Beräkning per pixel, shaderportabilitet | Enkla mönster live, komplexa bakas |
| Parametrisk geometri | Exakta dimensioner, återanvändbara familjer | God kvalitet kräver modelleringsexpertis | Välj för träd, möbler, byggnader, former |
| Genererade texturer | Visuell detalj till rimlig runtimekostnad | Cache/lagring och genereringstid | Materialrecept → texturatlas, normal, AO/ORM |
| Bakade tillgångar | Rik bild på äldre GPU | Statiskt resultat, revisionsberoende | Offlinebake av ljus, sprites, impostors, material och ljud |
| Hybrid | Bäst visuell kvalitet per utvecklingstid | Licenser och variation från standardassets | Procedural struktur, valfria granskade specialobjekt/ytor; aldrig obligatoriskt stort paket |
| AI-genererade assets | Kan ge unik stil/illustration/sällsynta motiv | Modell-, licens-, kvalitets- och resursbegränsningar | Frivilligt offline- eller auktoriserat Creator-jobb, validera och spara utfallet |

[Infinigen](https://github.com/princeton-vl/infinigen), BSD-3-Clause, [projektets forskningssida](https://infinigen.org/) är ett starkt bevis för proceduralt genererade visuellt komplexa fotorealistiska miljöer med matematisk geometri/material. Dess forskning har fokus på korrekt 3D-data, inte krav på realtidsspel på GTX 1070. Studera metoder och generatorfamiljer offline. Det är inte en genväg till att påstå att dess scener körs i 60 FPS på Jimmys dator.

**Hybridstrategi:** använd naturgeneratorn för höjd, trädstruktur och placering, men låt en godkänd materialfamilj eller en handgranskad textur höja detaljkvalitet i ett senare spel. Ett särskilt museum kan använda några licensklara specialobjekt; samma generatorer skapar resten. Källreceptet förblir huvuddata och materialiserade resultat är kompatibla, versionspinnade artefakter.

### 6.2 Material och assets som kan resa mellan motorer

- glTF core är PBR metallic-roughness (bl.a. sRGB base color, linjära ORM-kanaler, R occlusion/G roughness/B metallic, normal och emission, alpha modes). [KHR glTF spec](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html), [KHR_materials_unlit](https://github.com/KhronosGroup/glTF/tree/main/extensions/2.0/Khronos/KHR_materials_unlit) gör platta stiliserade material möjliga. Clearcoat/transmission/extensions bara om varje renderer verifierats.
- Godots [exporting 3D scenes](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/exporting_3d_scenes.html) anger att egna ShaderMaterials och partikelsystem inte automatiskt exporteras som fullständiga glTF-funktioner. **Semantiskt materialrecept måste vara separat från engine shader.** Baka en kompatibel fallback och bygg den avancerade shadern för aktuell renderer om det behövs.
- [MaterialX ShaderGeneration](https://github.com/AcademySoftwareFoundation/MaterialX/blob/main/documents/DeveloperGuide/ShaderGeneration.md) är en realistisk framtida brygga mellan DCC-verktyg och renderare. Mer avancerade materialnoder behöver approximation/bakning till glTF. Inget belägg för att alla sådana grafer är native Godot-material.
- [Material Maker](https://github.com/RodZill4/material-maker), MIT kod, separata assetvillkor; intressant offline-procedural materialverktyg. [KTX-Software](https://github.com/KhronosGroup/KTX-Software) Apache-2.0 för egna källor plus tredjepartslicenser; [KHR_texture_basisu](https://github.com/KhronosGroup/glTF/tree/main/extensions/2.0/Khronos/KHR_texture_basisu) för GPU-komprimerade texturer. Testa importer och faktisk VRAM/kvalitet före adoption.
- [glTF-Validator](https://github.com/KhronosGroup/glTF-Validator), Apache-2.0, specvalidering för portable artifacts; [glTF Sample Viewer](https://github.com/KhronosGroup/glTF-Sample-Viewer), Apache-2.0, alternativ WebGL2-viewer för eget neutraltest av GLB. Validering är inte ett visuellt kvalitetsbetyg, och olika renderer kan ge olika pixlar.
- [Slang](https://github.com/shader-slang/slang), Apache-2.0 med LLVM Exception, kan generera flera shaderformat; forskningsspår när ett konkret behov av shader-portabilitet finns. Ingen drop-in översättning av alla Godot-shaders.

Materialens semantiska avsikt kommer från ett litet antal värden (materialfamilj, glans, färg, fukt, barkmönster) snarare än ett krav på identisk shading på alla backend. Visuella och virtuella fysiska egenskaper kan dela samma material-ID men ändras inte nödvändigtvis tillsammans. Grafikkvalitet får aldrig råka ändra friktion för ett spelobjekt.

### 6.3 Samma miljö i fem stilar

| Stil | Presentation | Vad som förblir oförändrat |
|---|---|---|
| Retro 3D | Låg intern upplösning, nearest, enkla material, dither/färgpalett | Layout, referenser, mål |
| Pixelgrafik 2D/2,5D | Egna bakade sprites eller ortografisk 3D, pixelgrid; 256×192 → 4× på 1024×768 eller 512×384 → 2× | Objekt-ID och spelregler; 2D-fysiska representationer separata |
| Tecknat | Toon-ljus, stiliserade proportioner visuellt inom logisk bounding proxy, palett | Semantiska objekt och interaktion |
| Stiliserad realistisk | Få visuella detaljer, silhouette/form, PBR-material, enkla skuggor | Samma världens logik |
| Hög visuell realism | Detaljerad mesh, bakade material, granskade hybridassets och avancerad lighting där möjligt | Samma layout och regler inom vald presentationsform |

Pixelgrafik kräver inget äldre grafikkortsspecial-API. Motor kan rita låg intern grafikupplösning och skala heltalsmultipel; UI kan förbli full native. [Godot multiple resolutions](https://docs.godotengine.org/en/4.6/tutorials/rendering/multiple_resolutions.html), [StandardMaterial3D/ORM](https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html), [godot-3d-pixel-art](https://github.com/Robert-K/godot-3d-pixel-art) MIT demo/referens; testa aktuellt stöd. Håll isär **stilprofil** (hur det ska kännas) och **kvalitetsprofil** (hur mycket arbete hårdvaran har råd med). En tecknad skog kan vara hög kvalitet. En Low-fotorealistiskt avsedd skog kan vara förbakad. Samma 3D-spel kan inte nödvändigtvis magiskt översättas till ett 2D-spel utan en extra projektion och semantisk design av interaktion; kartvy eller spritepresentation är enklare första steg.

### 6.4 Jimmys hårdvara nu, framtida maskiner sedan

i5-6600K 4c/4t, GTX 1070 8 GB Pascal, 32 GB RAM, 128/500 GB SSD, Ubuntu och 1024×768-projektor är v4:s bas. [Godot renderer matrix](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) och [systemkrav](https://docs.godotengine.org/en/stable/about/system_requirements.html) stöder slutsatsen att konventionell raster, instansering och enkla shaders är rimliga att prova. GTX 1070 har inte modern Tensor-/RT-hårdvara. CUDA 13 tar bort offline-kompilering för CC under 7.5; GTX 1070 CC 6.1. V4 anger dokumenterad NVIDIA-supporthorisont med separat driver/CUDA-villkor. Detta är inte en tidpunkt då GL/Vulkan automatiskt slutar fungera. Renderer och model inference hålls skilda.

Ingen hårdvaruuppgradering inför E0. 1024×768 är endast 0,786 Mpx; 4K har 10,55× pixelantal. V4:s benchmarkplan gäller oförändrat. Mät Compatibility först, sedan Mobile/Forward+ där den faktisk installerade drivern stöder det. Avancerade volumetriska effekter/SDFGI hör till valfria Forward+-profiler; alternativ visuell approximation i basprofil. Utvärdera på svagare/kraftfullare GPU när en sådan finns. Det långsiktiga produktmålet behöver ha en kvalitetstrappa, inte en förutbestämd lägsta GPU som utesluter allt annat.

Ett konkret framtidstest: samma ForestRecipe och seed, två stilprofiler (stiliserad/retro eller realistisk), jämför logiska layout-ID/hash och virtuella interaktioner, exportera ett fåtal egna meshresurser till GLB och provvisa i en annan renderer. Visuell kontaktkarta i tre fasta vyer, p95/p99, CPU/GPU, VRAM/RSS och cache. Övertygande bild är delvis mänsklig estetik; den är inte bevis på kompatibilitet eller fungerande spel. Ingen sådan export behövs för att E0 ska bli godkänt.


## 7. AI som utvecklingspartner, inte produktionsmotor

Visionen med AI är starkast när den tar bort skapandetrösklar, förstärker utvecklarnas arbete och gör generatorkatalogen rikare. Den svagaste idén är att förutsätta att en språkmodell kan hålla alla aktuella spelregler, geometriska koordinater och runtimehändelser i sitt kontextfönster.

### 7.1 Arbetsfördelning

| Roll | Förslag |
|---|---|
| Codex | Implementerar avgränsad generator utifrån brief, låst schema och fixtures i separat ny utvecklingsrepo/branch. Dokumenterar resultat. |
| Claude Code | Oberoende granskning av kod, design, testkrav, beroenden, prestandametod och regressioner. Inte automatiskt acceptans bara för att modellen håller med. |
| Andra utvecklingsagenter | Alternativ design, en kritiker eller en fokuserad forskningsuppgift med tydlig fråga. Stora councils endast när de faktiskt ger nya verifierbara resultat. |
| Lokal textmodell eller vanlig parser | Tolkning av användarens text till kända operationer/parametrar i Creator. Parser först när kommandot är enkelt, modeller frivilliga. |
| Lokal multimodal modell | Subjektiv bedömning av **egna renderade virtuella scener** i separat QA-jobb, t.ex. att palett eller stil är fel. Inte mätinstrument eller facit. |
| Vanlig kod | Exakta constraints, layout, RNG, virtuell fysik, regelvalidering, budgets, spar/hämtning, deterministiska tester. |
| Player | Kör den godkända världen. Ingen av agent-/modellprenumerationerna behöver finnas. |

För v5 är Codex och Claude **utvecklarverktyg** bakom Godot-arbetet. Creator och Player ska inte förutsätta sådan tillgång. Jimmy kan utnyttja sina befintliga privata abonnemang i deras officiella verktyg inom aktuella villkor, men inte behandla sessionstokens som ett generellt produkt-API. [Codex non-interactive](https://developers.openai.com/codex/noninteractive) och [Codex AGENTS.md](https://developers.openai.com/codex/guides/agents-md); [Claude Code headless](https://code.claude.com/docs/en/headless), [Claude permissions](https://code.claude.com/docs/en/permissions), [Claude memory](https://code.claude.com/docs/en/memory). V2:s abonnemangs-/API-distinktion gäller. Inga konton har testats, inga betalningar eller nya API-åtgärder är initierade. Ingen automatisk betald fallback eller custom subscription proxy.

MCP/projektserverkonfigurationer är exekverbara gränsytor och kan ligga utanför en vanlig sandbox. Läs och verifiera upstream och tillstånd, använd inte okända MCP-servrar eller setupskript från en README bara för att en agent föreslog dem. Gränssnittet mellan Creator och Workshop behöver bara skapa ett tydligt utvecklingsförslag, inte ge prompten generell shellaccess.

### 7.2 Capability Factory – långtidsprocess, inte runtimefunktion

```text
önskemål
  → katalogsökning
  → befintlig parameter / kombination
  → om verkligt gap: separat proposal (ej kod)
  → fryst brief + oberoende tester
  → isolerad utvecklingsbranch
  → validering + kontaktbilder + benchmark + licens
  → oberoende granskning
  → uttryckligt godkänd release
  → katalogindex och version
```

**Förslag till gap record:** vad användaren vill uppleva, exakt förmåga som saknas, varför matchande befintliga generatorer inte uppfyller kravet, tänkbara alternativ, förväntad familj av varianter, inputs/outputs, existerande bibliotek att undersöka, frysta testfall, tids-/resursbudget och vilka gamla spel som kan beröras. Användaren får använda närliggande godkänd version eller placeholder medan detta är ett utvecklingsprojekt. Agenten får inte själv gömma en misslyckad generator bakom en godkänd status.

**Promotiongrind:** nya funktioner granskas som projektkod. Ingen kod i en AI-genererad zip laddas direkt i Player. Codex A implementerar, en separat granskare får acceptansspecifikiteten fryst innan kod granskas, och en läsande testgranskare verifierar resultaten. Behåll versionslås och rollback. Agent A ska inte skriva om själva benchmarkkraven efter dåliga resultat för att göra alla tester gröna. Avsiktliga kravändringar kan godkännas separat och dokumenteras.

### 7.3 Visuell kvalitetskontroll

[Qwen3-VL-2B-Instruct](https://huggingface.co/Qwen/Qwen3-VL-2B-Instruct) Apache-2.0 och [Ollama qwen3-vl](https://ollama.com/library/qwen3-vl) är framtida alternativ. Ollamas modellkatalog anger 2B ungefär 1,9 GB modellfil och minst Ollama 0.12.7; Jimmys tidigare dokumenterade 0.6.8 behöver bedömas separat, och installerad version kan ha ändrats. Modellfilstorlek är **inte** total VRAM. GPU-stöd för Pascal och faktisk minnesförbrukning måste mätas. [Godot CLI/headless](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html) lämpar sig för datatester; headless/dummy mode är inte bevis på verklig GPU-rendering.

E0: tre fasta virtuella kameraposer, riktiga screenshots, mänsklig granskning och frysta datatester. E2+ kan lägga till VLM endast för kvalitativa jämförelser av egna virtuella scener (ser det ut som nordisk skog? finns konsekvent palett?); vanlig kod mäter proportioner/placering/bounds, FPS och resursdata. AI:s bildbedömning kan inte berätta exakt FPS, verifiera licensvillkor eller ersätta objektiva tester. Modellen får föreslå visuella förändringar, host validerar och användaren kan välja.

### 7.4 Supply-chain, tester och licenser

- [GUT](https://github.com/bitwes/Gut) MIT och [gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) MIT kan införas när E0:s enkla fixtures inte räcker. Håll **testkod och krav oberoende av implementatören**. Licenser måste även omfatta exempelassets och modeller.
- Dokumentera exakta versionspinnar för Godot, eventuella native extensions, externa generatorer, data- och assetlicenser. Dataresultat hash-verifieras men hash är inte en säkerhets- eller rättighetsprövning.
- I större Workshop kan [uv](https://github.com/astral-sh/uv) MIT/Apache-2.0 med låsfil och [pip hash-pinning](https://pip.pypa.io/en/stable/topics/secure-installs/) hjälpa om Python införs. Ingen Python i E0.
- [Syft](https://github.com/anchore/syft) Apache-2.0/SBOM, [CycloneDX Python](https://github.com/CycloneDX/cyclonedx-python) Apache-2.0, [OSV-Scanner](https://github.com/google/osv-scanner) Apache-2.0 och [OpenSSF Scorecard](https://github.com/ossf/scorecard) Apache-2.0 är senare verktyg när det finns transitiva beroenden. En offline vulnerability-scan använder tidigare synkad databas och ska ange datum. SBOM för bibliotek ersätter inte assetprovenance eller juridisk bedömning av licens.
- Paketimport senare avvisar okända exekverbara filer, farliga paths, resurs-/dekompressionsbomber och ogiltiga/olösta referenser; frys godkända versioner.
- Inget av dessa externa utvecklingsverktyg är ett krav i fristående offline Player.

**Slutsats:** den säkra graden av självgående AI i WorldScript är att ta fram föreslagna förändringar, producera data och utveckla nya versioner med entydiga tester, inte att ändra produktionen oövervakat. Mänsklig korrigering, reproducerbara mätningar och separerade gränser är viktigare än antalet agentanrop.


## 8. Arkitekturens framtidssäkring: vad är dyrt att ändra?

### 8.1 Börja i GDScript, men isolera data

[Godot](https://github.com/godotengine/godot) MIT erbjuder rendering, fysik, input, UI, ljud, import/export och ett stort ecosystem. [Godot statisk typning](https://docs.godotengine.org/en/4.4/tutorials/scripting/gdscript/static_typing.html) dokumenterar att typad GDScript kan använda optimerade instruktioner. Använd typen på tydliga data och funktioner där det är enkelt. Motorn renderar genom optimerad native C++; det är inte GDScript som ritar varje pixel. Följ [CPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/cpu_optimization.html): profilera rätt flaskhals. En GPU-begränsad MultiMesh-scen blir inte nödvändigtvis snabbare av att byta genereringsspråk.

Den minimala gränsytan är:

- **Generator:** deterministiska inputs (recept/seed/gemensamma fält) → data. Generatorn får ha egna matematiska helpers men ska inte läsa pågående Godot-scen som implicit input.
- **Presentation:** data → Godot-resurser, instanser, material och kamera. Det här får vara helt Godot-specifikt. Inga motornoder i kanonisk sparfil.
- **Storage:** läser och validerar datafil, skriver frisk version/layout. En liten klass/funktion, ingen ny databas.
- **Spelregler:** när E1 kräver det, separat state/regeldata och vanlig Godot input/signals; ingen fristående motor innan behov.

Den första implementationen får gärna lägga native Godot `Vector3` i intern beräkning om det är praktiskt. Utbytesformatet serialiseras som dokumenterade fält/array i meter. Man behöver inte konstruera ett abstrakt vektorbibliotek att ersätta det. Det som måste vara motoroberoende är det som sparas och delas, inte varenda intern rad.

### 8.2 Flytt av beräkningstunga delar (senare)

| Väg | Mognad/licens | Trigger och kostnad |
|---|---|---|
| Typad GDScript | Inbyggt, MIT-motor | E0 först; låg bygg- och exportkomplexitet |
| [godot-cpp / GDExtension](https://github.com/godotengine/godot-cpp) | MIT, officiell native väg, bindings har egen versionsserie | För verifierad CPU-tung generator; bygg och testa .so/.dll för OS/CPU/motorversion, överför batchar |
| [Godot Rust gdext](https://github.com/godot-rust/gdext) | MPL-2.0, community, ännu 0.x-format/versionsberoende API | Om Rust-kompetens eller ren separat kärna ger konkret vinst; extra toolchain och binärmatris |
| Ren C++/Rust offline-CLI | Valfri separat kärna | Om generatorn huvudsakligen arbetar offline och ska kunna användas av flera motorer; klart input/outputformat och launcher |
| GPU-compute | Motor-/backendberoende | Endast om CPU-/rasterstrategi inte räcker och output går att generera med fallback |

[Godot Godot-cpp version info](https://docs.godotengine.org/en/stable/tutorials/scripting/cpp/about_godot_cpp.html) förklarar kompatibilitet: binding- och målversion måste matchas, äldre bygg kan i rätt fall fungera i senare versioner men inte omvänt. Pinna och verifiera exportplattformar. [Thread-safe APIs](https://docs.godotengine.org/en/4.6/tutorials/performance/thread_safe_apis.html) förklarar att aktivt scen-träd inte är allmänt trådsäkert. Håll bakgrundsarbete på data och bygg/montera resurser med motorns trådregler. Native kod eller asynkronitet löser inte GPU-synkroniseringsstopp automatiskt. Skicka större datapaket över FFI, inte 512 separata anrop per löv.

**Beslutströskel H:** innan native port krävs upprepad profilerad CPU-flaskhals där just generatorn står för en stor del av tid eller stutter; en liten isolerad A/B-port av exakt samma data/recept ska ge påtaglig förbättring utan semantiska regressioner. Välj native bara om förbättringen motiverar bygg-/portabilitetskostnaden. Ingen native extension i E0.

### 8.3 Om Godot behöver bytas

Godots [release policy](https://docs.godotengine.org/en/stable/about/release_policy.html) ger rimliga minor-/patchprinciper men ingen garanti mot alla brytningar. Pinna exakt fungerande version. Kör testad uppgraderingsgren med frysta fixtures innan ändring. Äldre Pascal-support och GPU-drivrutiner är riskscenarier från v4.

| Alternativ | När det är värt att ompröva | Pris |
|---|---|---|
| Unreal | Långsiktigt avancerad visuell 3D blir definierad produktprioritet, ny hårdvara och motiverad kvalitets-/produktivitetsvinst | Tyngre installation, annan licens, stor portering av UI/gameplay/export |
| [Bevy](https://github.com/bevyengine/bevy) | Rust/ECS blir kärnbehov och en A/B visar konkret bättre rätt funktion | MIT/Apache-2.0, snabb API-takt och mindre komplett editorpipeline |
| Unity eller annan mogen motor | Verifierat stöd för prioriterad plattform eller utvecklingsekonomi | Nya licenser, motorprojekt och exportförutsättningar |
| Python/ModernGL eller annan låg nivå | Endast om en avgränsad specialpresentation kräver unik kontroll | Hela render/scene/UI/fysik/assetbördan växer |
| wgpu/bgfx/SDL GPU | Konkreta browser-/backendkrav där ingen rimlig spelmotor räcker | Renderabstraktion, ingen komplett spelmotor |

Ingen planerad multi-engine adapter i E0. Ett framtida motorbyte är möjligt genom att använda samma WorldSpec/layout + portabla assets och implementera en **ny** presentation/Player. UI, shaders, virtual physics, animation och spelregelkörning kan behöva göras om; sparad data kan däremot överleva. Lova aldrig "drop-in motorbyte". Bevis att en viss motor inte uppfyller ett viktigt krav trots profilering och prototypalternativ är villkor för att ens starta migreringen.

### 8.4 Låsningar kontra reversibla beslut

| Beslut | Svårighet att byta senare | V5 beslut |
|---|---|---|
| Exakt GDScript-filnamn, mappering | Låg | Välj behaglig repo-layout, ändra vid behov |
| Renderarprofil/materialparameter | Låg–medel | Lokala presenteringspreferenser och tydliga fallbacks |
| Visual style | Låg om separerad; hög om inbyggd i regler | Separera stil, kvalitet, logik |
| CLI/Speech/MCP-provider | Låg | Hostkontrakt, frivilligt, ingen provider i save |
| Seed-/RNG-algoritm och ID-format | Hög om gamla världar sparas | Dokumentera version, stable IDs, layout snapshot/import |
| Enheter och koordinater | Hög när många generatorer samverkar | Lås meter/Y upp i E0 och översätt andra system |
| WorldSpec version | Medel–hög | Schemakontrakt, tydliga migrationsvägar |
| Semantisk regel-/eventbetydelse | Hög efter många spel | Frys små appregler och invariants, expandera försiktigt |
| Kodexekvering i sparfiler | Mycket hög risk | Endast validerbar data, godkänd motor/generatorrelease |
| Licens/provenance | Hög skuld när bibliotek skalar | Börja med egna assets, ursprung dokumenterat |
| Player beroende av abonnemang | Hög skada | Runtime offline från dag ett |
| Val av Godot | Medel/hög | Undvik motornoder i data. Prototyp först, inte multi-engine |
| En enda repo kontra flera | Låg | Ett repo tills faktisk delad modul kräver separation |
| Event store/distribuerad queue/CAS | Låg just nu, egen stor komplexitet | Vänta |
| Avancerad WASM/pluginruntime | Hög utvecklingskostnad | Ingen okänd kod att ladda; implementera inte nu |

### 8.5 Minsta nödvändiga framtidssäkring i Experiment 0

Den här listan är **hela** obligatoriska future-proofing. Övriga kontrakt i denna rapport är ambitioner.

1. Ett litet recept med schema_version, world_id, seed (hexsträng), fasta enheter/axlar och generatorversion/rng_version. Mänskligt läsbar.
2. En generatorfamilj (skog) med minst två parametriska trädarter, några varianter och dokumenterade param/gränser. En enkel maskinläsbar kontraktsrad/fil eller README + validering räcker. Ingen registry-server.
3. Separera logisk lista över instanser/terrängdata från scenens visuella mesh, skuggor och Low/Medium-val. Ingen NodePath i sparade identiteter.
4. Tillåt samma seed, layout till olika kvalitetsprofiler. Dokumentera hur stable IDs och sub-seeds avleds; samma data ska inte bero på cellordning.
5. Spara åtminstone receptet, generatorversion och en serialiserbar layout-/hashfixture för verifiering. E0 behöver inte spara alla polygoner eller införa komplett world.lock.
6. Några oberoende determinism- och giltighetsprov, benchmark enligt v4 (faktiska mätningar separata), dokumenterad pinned motorversion, ursprung/egna assets.
7. Offline export och minimalistisk normal input-/displaymeny; ingen extern AI. En spelbar första skog innan mer infrastruktur.

Inget annat får bli en E0-grind. Om det tar längre att skapa JSON-schema än att bygga det första trädet, bygg trädet. Om en ny abstraherad klass behövs före en andra faktisk användning, håll det en enkel funktion.


## 9. Repositorystruktur och utvecklingsstyrning

### E0: en repo, en motor, ett experiment

Skapa det nya projekt som Jimmy senare väljer att initiera. Filerna nedan är ett *förslag*, inte filer som skapats i produktionsrepo under förstudien.

```text
worldscript/
  README.md
  AGENTS.md
  CLAUDE.md
  project.godot
  main.tscn
  forest.gd
  terrain.gd
  trees.gd
  recipes/
    forest-default.json
    generator.json           # kort kontrakt, alternativt README i E0
  materials/                # helt egna
  tests/
    fixtures/                 # 3 seeds, validerade layout/determinism
    ...
  benchmarks/
    README.md                 # v4 Bench 0
    results/                  # små verifierade rapporter/bilder
  docs/
    development-contract.md  # gemensamma agentprinciper
    masterplan.md             # v5, inga runtime dependency
  .gitignore                 # .godot/, caches, godkända stora artefakter separat
```

Håll det gärna mindre, men se till att kod för generatorer kan testas utan tung scen. Receptmappen är inte en universell katalog än. Agentinstruktionsfiler kan peka till en gemensam kort development-contract; undvik att duplicera samma policy många gånger. Ingen ny kod i befintliga projekt. Inga automatiska GitHub-push-/publiceringsåtgärder i förstudien.

### Väg mot mogen repo-layout

När E1–E3 faktiskt skapar andra miljöer och spel kan man stegvis göra denna struktur:

```text
worldscript/
  player/         # Godot runtime och exportpresets
  creator/        # UI och authoring adapters; samma projekt när rimligt
  world_data/     # versionsschema, migration, fixtures
  generators/     # godkända familjer/portar
  catalogs/       # läsbara manifests och exempel
  examples/       # E0 forest, E1 carnival/puzzle, andra neutrala världar
  tests/          # contract, integration, regression
  benchmarks/     # dokumenterad harness, små reports, kontaktark
  workshop/       # först när separat utvecklingsfunktion behövs
  docs/           # ADRs, masterplan, development contract
```

Då och endast då kan en ren generator som återanvänds i flera projekt få eget bibliotek/repo. Ett separat Player-repo är ett distributionsbeslut, inte en nödvändig arkitektonisk princip. Stora cache/GLB/avbildningar ska inte automatiskt läggas i Git-trädet; separat auktoriserad lokal lagring/data-SSD och dokumenterad versionsmatchning. E0 bör kunna byggas från ren repo utan hämtade konstassets.

### Lätt beslutslogg (ADR)

Varje större beroende behöver en kort 5-punktsanteckning:
- vilket problem faktiskt uppstod;
- enkel befintlig lösning och varför den inte räckte;
- valt alternativ och avgränsad licens/versionsrisk;
- mätbar provning och rollback;
- status och vad som uttryckligen inte görs.

AGENTS.md/CLAUDE.md i det nya projektet anger samma förutsättningar och skillnad mellan förstudie och implementation. Ett separat masterplandokument får ändras genom granskning när verklig data motsäger det. Det är en plan, inte en ursäkt att bygga oanvända komponenter.

## 10. Prioriterad utvecklingsplan: från E0 till mogen plattform

Milstolparna är **grindar**, inte kalenderlöften. Varje fas slutar med en konkret användbar sak: visuell demo, spel, naturligt språk, distribution, bibliotek, karaktärer eller beständig miljö. Flytta ordningen om verklig användarnytta kräver det. Om ett steg misslyckas behåll tidigare fungerande version och isolera vad som behöver ändras.

### E0 – The Forest (nuvarande enda implementation)

| | |
|---|---|
| Användarnytta | Jimmy får se och navigera i en matematiskt skapad skog på sin skärm/projektor. Byta seed och två visuella kvalitetslägen. |
| Beroenden | Godot 4.6.x pinned, GDScript, FastNoiseLite/MultiMesh/inbyggda standardresurser; inga externa 3D-assets, AI, Python, Blender, plugin eller databas. |
| Acceptans | 3 seeds, samma version ger layout oförändrad vid upprepning/cellordning; 2 artfamiljer och meningsfull variant; 3 fasta kameravyer; offline export och standardkontroll; v4 Bench 0 med p95/p99 och resursvärden. Föreslaget normalmål 1024×768, p95 ≤33,3 ms, p99 ≤66,7 ms; 60 FPS stretch. |
| Återanvändning | Höjdfält, scatter/placering, trädgenerator, materialrecept, layoutinterface, kvalitetsprofiler och benchmarkharness. |
| Risk | Fula silhuetter, overdraw, batchculling, CPU-lagg, schema som blir för stort. |
| Inte ännu | Naturligt språk, AI Director, full world IR, fysikbaserat spel, nät, plugin, build server, distribuerad render, oändliga chunks. |

### E0.1 – samma verktyg, flera miljöer

| | |
|---|---|
| Användarnytta | Användaren växlar mellan nordisk skog, park och inspirerad vintermiljö; sparar recept. |
| Beroenden | Godkänd E0, delade fält, befintliga generatorfamiljer/stil. |
| Acceptans | Minst 3 tydligt olika visuella miljövarianter från samma familjer/parametrar; ändrad visuell stil påverkar inte layout-ID/hash; spara/öppna 3 recept och visa offline. |
| Återanvändning | Första självbeskrivande generator, art-/materialprofiler, säsongs-/stilparametrar. |
| Risk | Försöka representera alla biomer, artificiell variation och oavsiktlig layoutändring. |
| Inte ännu | Full ekologisk simulering; ny avancerad materialgraf, generell byggnadsgenerator. |

### E1 – First Fun: neutrala arkad- och utforskningsspel

| | |
|---|---|
| Användarnytta | Första två roliga, självständiga virtuella spel med snabb återkoppling och omstart. |
| Beroenden | E0 miljö/presentation; Godot InputMap, UI, signals, AudioStream; litet parameterformat för rundor. |
| Acceptans | Färgmatchning/valspel och enkel skogsupptäcktsuppgift använder samma mål, timer, poäng/flagga, interaktion och visuell feedback. Testa 10–20 fixtures: dubbla event, paus, restart, regelnoggrannhet, slutvillkor; 3–5 pilotspelare för feedback; inga nya scripts per enkel parametervariant. |
| Återanvändning | P0-mekanik från v4:s katalog, spel-state och enkel Common UI. |
| Risk | Snygga spel utan tydliga mål, bygga generell regelspråksmotor innan två spel. |
| Inte ännu | 44 mekaniker på en gång; fri text till valfritt spel; avancerade agentpersonligheter/AI. |

### E2 – First Creator: skapa med ord, prova, ångra

| | |
|---|---|
| Användarnytta | Skapa/välja en befintlig spelmall, ändra miljö/svårighet, preview, undo, spara nytt och ladda igen. |
| Beroenden | E1 data och spelbara mallar; enkel svensk kommandotolk/manuell UI; frivillig textmodell som endast föreslår validerade operationer. |
| Acceptans | Minst 10 fixerade svenska kommandon från text och klara manuella alternativ; typad validering; gammal revision kvar vid fel/sent jobb; 5 vanliga end-to-end användarflöden utan förståelse för JSON; offline manuell kontroll; benchmark time to first playable, föreslaget cachemål <5 s. |
| Återanvändning | Liten editor-/sessionmodell, revisionssnapshots, sökbar spelkatalog, kommandokatalog och UI. |
| Risk | Oklara instruktioner, felaktiga edits, modellberoenden, bakgrundsblockering. |
| Inte ännu | Programmera godtycklig kod via text; live Director; stora embeddings/databaser; dyr API-fallback. |

### E3 – Portable Player: färdiga världar som går att ge bort

| | |
|---|---|
| Användarnytta | En vän kan öppna ett färdigt spel offline på en ren Linux-/Windowsdator. |
| Beroenden | E1/2, låst schema, resurspaket, exporter; minimal version/manifest/assetlicenser. |
| Acceptans | Minst två exporter, native Windows och Linux på faktiskt testade installationer; två granskade spelpaket öppnas utan AI/devtools; gamla paket fortfarande spelbara; ogiltiga/inkompatibla paket avvisas tydligt; täck tillgängliga normala kontroller/display. |
| Återanvändning | Player exportpreset, WorldPackage v1, separata saves, schema migrationsfixture. |
| Risk | Native plattformsberoenden och asseträttigheter, osäkra okända paket. |
| Inte ännu | Steam/itch-publicering, modmarknad, egen DRM, flerplattformslöfte utan test. |

### E4 – Compounding Library och Workshop

| | |
|---|---|
| Användarnytta | Fler miljöer/föremålsfamiljer och spelidéer kan skapas utan ny produktionskod per instans. |
| Beroenden | E2 Creator, E3 snapshot och versionslås; sökbar lokal katalog, typade kontrakt, Workshop-branch/testgates. |
| Acceptans | Minst 2 nya generatorfamiljer med ≥3 meningsfulla varianter vardera, användning i minst två spelidéer; 20+ frysta önskemål som mäter coverage/reuse; regression på alla äldre paket; content hashes, provenance och review. |
| Återanvändning | Generatormanifest, katalogsökning, valideringsportar, första dokumenterade promotionprocessen. |
| Risk | Biblioteket blir en kodkyrkogård, dubblering, automerge utan verklig kvalitet. |
| Inte ännu | Tusentals capabilities, självmodifierande Player, remote agent farm, WASM eller generaliserad plugin runtime. |

### E5 – Levande världar: ljud, karaktärer och berättelser

| | |
|---|---|
| Användarnytta | Två olika virtuella miljöer känns levande genom karaktärer, röst, dialog, atmosfär, musik och enkla händelser. |
| Beroenden | E4 katalog, v2/v3 referenser: Godot animation/IK, rimliga animationstillgångslicenser, svenska Piper/ASR där valfria, audio buses och storylets. |
| Acceptans | 3 karaktärer med olika uttryck delar kompatibel rigg/rörelsebibliotek i en avgränsad virtuell scen. Testa 3 enkla dialoggreningsfall, minst en återanvändbar ambienceprofil i två miljöer, upprepad dialog får inte ändra orelaterat state; svensk förståelse/hörbarhet mänskligt bedömd. Offline fallback för färdigt spel. |
| Återanvändning | Semantiska karaktärs-/objektankare, dialog-/rörelseprofiler, ljudrecept och virtuella händelsemallar. |
| Risk | Rättigheter för dataset/kläder/modeller; stora lokala modeller tar GPU, dialoghallucination, animation uncanny valley. |
| Inte ännu | Generera varje rörelse med AI, obegränsat agentstyrd story, fotorealistiska människor som obligatorisk profil. |

### E6 – Beständiga världar och asynkron expansion

| | |
|---|---|
| Användarnytta | Utforska flera rum/regioner, återvänd efter sparning och se samma platser och förändringar. |
| Beroenden | Stabil världsgraf/chunk ID, versionslåsta generatorer, separat state, kö för avbrytbara bakgrundsjobb, Voxel Tools eller annan verifierad teknik vid behov från v3. |
| Acceptans | 100 små chunks/rum i olika åtkomstordning, semantiska hash-/passagekontroller; minst 10 dokumenterade ändringar bevarade efter evict/reload/omstart; köbelastning testad, sena jobb får inte skriva över nya revisioner; fungerande offline. |
| Återanvändning | Room/region plan, sparse state deltas, cachepolicy, streamingtest. |
| Risk | Felaktiga gränser eller seed, minne/latens, semantiska kollisioner, ofrivillig regenerering. |
| Inte ännu | Obegränsad global världssimulering, distribuerad databas, LAN-rendering, fullständigt generiskt constraint-system. |

### E7 – Presentation, avancerad generering och plattformsbredd

| | |
|---|---|
| Användarnytta | Samma spelvärld kan presenteras som flera stilar och på fler datorer, eventuellt som kart-/2D-/3D-vy. |
| Beroenden | E3 Player/WorldPackage, E4 generatorfamiljer, grafikkvalitetsbudget, glTF/artifact pipeline där mätbart nyttig. |
| Acceptans | 2 eller 3 avsiktligt distinkta visuella profiler med samma logiska tillstånd, minst 1 egen portabel GLB validerad i två viewers, actual target tests för ytterligare vald plattform; offline spelad variant samma regelresultat. |
| Återanvändning | Material- och presentationprofiler, bakade assets, sprites/LOD, portable manifest och testdecks. |
| Risk | Motor-/shaderlock, optimering som förstör visuellt uttryck eller gameplay, cross-platform-datafel. |
| Inte ännu | Lovad pixelidentiskhet på alla GPU, fullt universellt motorbyte, 4K-fotorealism på GTX 1070, generell webb-/mobilprodukt utan bevis. |

### E8 – Mogen WorldScript

| | |
|---|---|
| Användarnytta | Beskriv många slags virtuella spel, provspela, modifiera, dela, återöppna gamla skapelser; växande lokalt bibliotek. |
| Beroenden | Tidigare grindar, stabil dokumentation och release-/testprocess, rättigheter, verklig användarefterfrågan. |
| Acceptans | Överenskommet representativt testset med 50–100 önskemål; rapporterad coverage/reuse/first playable/offlinegrad; stadigt fungerande äldre paket och tydlig migration; verkligt användartest som visar att även icke-programmerare kan skapa och spara några omtyckta spel; licens- och säkerhetsgranskad distributionsprocess. |
| Återanvändning | Generell skapandeloop, tusentals kapabiliteter endast om användningen motiverar dem, robust Creator/Player. |
| Risk | Visionen överexpanderar, kostnader/modellvillkor ändras, underhållsproblem, biblioteket blir svåröverblickbart. |
| Inte ännu/inte automatiskt | Full frihet för godtycklig kod, lovad universell spelgenerering, produkttjänst baserad på privata kodagentabonnemang, publicering utan tillstånd. |

Faserna bygger inte på att alla teknikområden växer parallellt. Exempelvis kan en bättre skogsfamilj från E0.1 återanvändas redan i ett E1-pussel, långt innan E6. En ny artfamilj växer biblioteket mer än en extra mikrotjänst.


## 11. Färdigt utvecklingsuppdrag till Codex

**Detta är en brief för nästa steg när Jimmy väljer att genomföra det. Förstudien har inte exekverat uppdraget.**

Kopiera följande, gärna med v4:s benchmarkavsnitt (§11) som referens och denna masterplan. Det räcker med en Codex-instans och en avgränsad granskare. Be om ett synligt delresultat tidigt.

> # WorldScript – E0: The Forest
>
> Du ska implementera ett första minimalt fristående Godot-experiment, inte en full spelplattform. Ändra inga befintliga produktionsprojekt; skapa/arbeta endast i ett nytt uttryckligen avgränsat WorldScript-projekt. Målet är en visuellt övertygande proceduralt genererad **virtuell nordisk skog** med vanliga kontroller. Ingen fysisk vapenträning, fysisk träffdetektering eller motsvarande integrationsfunktion. Inga nedladdade 3D-modeller, texturer eller obligatoriska plugins/external assets. Ingen AI-modell, API-debitering, Python eller Blender i den fristående exporten. Använd Godot 4.6.x pinned (välj verifierad minor/patch på maskinen), typad GDScript där relevant, Compatibility som första renderingsprofil.
>
> Hårdvara: Intel Core i5-6600K 4c/4t, GTX 1070 8 GB, 32 GB RAM, Ubuntu, system-SSD 128 GB, data-SSD 500 GB, projektor 1024×768 och separat bildskärm. Kör inga drivrutins-/OS-ändringar för experimentet. Om vald profil inte stöds, dokumentera verklig renderer och fallback.
>
> **Byggordning:**
> 1. Visa en liten virtuell terräng och kamera så snabbt som möjligt. Första visuella delresultatet före arkitektur.
> 2. Skapa matematisk, seedad mark (FastNoiseLite eller motsvarande inbyggt), mjuk terräng, neutral stig/glänta och en enkel trädgenerator. Två artfamiljer: gran och björkliknande lövträd, flera variationer av höjd, radie, krona och färg. Inga externa modeller/texturer. Använd MultiMesh, en liten spatial indelning och enkla egna material; lägg till enkel vind först när basen fungerar.
> 3. Separera den kanoniska layouten från rendering: generator tar ett litet recept och lämnar data (stabila ID:n, familj/variant, position, mått), Godot-presentation skapar mesher/material/instanser från resultatet. Använd 128×128 m och dokumenterade 32 m celler som teststart. Inget avancerat graph framework. Ändra inte logiska trädpositioner eller virtuella interaktioner när visuell kvalitet ändras.
> 4. Spara en liten JSON med schema_version, world_id, seed som sträng, generator/rng-version, meter/Y-up, område, art-/täthetsparametrar och stil. Validera indata med fasta gränser. Dokumentera den lilla generatorn (ID, version, kända inputs/output, begränsning, exempelrecept). Det räcker med fil/README; ingen MCP-/registry-server, databas, eget DSL eller GDExtension. JSON-kontraktet ska inte innehålla NodePath eller motorobjekt. Spara en enkel layoutfixture/hash för reproducerbar testning.
> 5. Gör kamera-/navigations- och menyval med normala tangentbords-/handkontroller. Valbar målskärm, helskärm/borderless om möjligt, fallbackfönster, 4:3 utan förvrängning. Lägg till seed-/profilval. Ge skogen en sammanhängande palett och naturlig variation.
> 6. När första skogen syns, prova visuell LOD, skuggor och vindtillval en faktor i taget. Skapa kontaktark från tre fasta virtuella kameraposer. Utvärdera 128/512/2048 träd i separata skalningsscenarier; samma logiska layout över Low/Medium-skiften. Jämför faktisk renderer, 1024×768 som primär; ytterligare upplösningar/backend efter basmätning.
> 7. Implementera benchmark enligt v4 §11. Logga faktisk motor/driver, projektversion, seed, generatorrevision, profiler, upplösning, p50/p95/p99-frametime, draw calls, rapporterade CPU/GPU-värden på tillgänglig hårdvara, RSS/VRAM, generation och first-playable tid. Rapportera NA när ett mått saknas. p95 ≤33,3 ms/p99 ≤66,7 ms i stabil normal last är föreslaget första HP-mål, 60 FPS stretch. Inga påhittade resultat och ingen ny GPU före mätning.
> 8. Verifiera med tre seeds, samma seed/version/cellordning och layout-referenser, olika seeds ger varierad skog, ogiltiga värden avvisas, visuell profil ändrar inte layout, fristående offline export startar utan agentsession/externa assetfiler. Riktiga GPU-bilder och mätningar separat från headless datatest. Dokumentera exakta beroenden, versioner, licenser/ursprung, körinstruktion och alla misslyckanden.
>
> **Leverabler:** ny avgränsad Godot-kodbas, läsbart ForestRecipe, minimal generatorbeskrivning, seed/layout fixtures, vanliga kontroller, egna matematiskt genererade resurser, verifierad offline export, benchmarkloggar + kontaktbilder, kort README. Ett isolerat experimentrepo/branch. Lämna det tidigare oförändrat. Om du behöver prioritera mellan en generell infrastruktur och fungerande skog: leverera skogen först. Förslag till framtida funktioner hamnar i backlog, implementeras inte.
>
> **Stoppa vid E0.** Ingen AI Director, full Creator, generellt ECS, WASM, pluginmarknad, separat renderingsmotor, distribuerad beräkning, evig chunkvärld, oändliga generatorer eller publikation. Ändra inte acceptanskraven i smyg om benchmark underpresterar. Ge ett tydligt underlag till oberoende granskning och Jimmy innan nästa fas.

### Förslag till första återrapport från Codex

| Punkt | Rapportera |
|---|---|
| Vad är faktiskt byggt? | Release/commit, markerad projektstruktur, vad användaren ser/kan göra |
| Bilder | Tre verifierade fasta virtuella vyer |
| Reproducerbarhet | Recept + seed/version + logisk hash, vilka fixtures kördes? |
| Prestanda | Faktiska värden per scenario, ej uppskattningar; ange maskin/driver/backend |
| Beroenden | Godot-version, andra om några, egna assets och ursprung |
| Fel och avgränsning | Vad misslyckades, vad hoppades över, varför |
| Nästa steg | Den enda bästa förbättringen efter mätning; inga automatiska större utökningar |



## 12. Oberoende granskningsuppdrag till Claude

Låt en annan agent bedöma E0 **mot frysta krav**, inte bara sammanfatta Codex slutrapport. Den första granskningen ska ske läsande och rapportera avvikelser före eventuell kodändring. Granskaren får föreslå ny testning i det isolerade experimentet, men ska inte ändra några andra projekt.

> # WorldScript – oberoende granskning av Experiment 0
>
> Läs v5 masterplan, v4 avsnitt 4 och 11, den frysta E0-briefen och endast det nya fristående WorldScript-repot/resultaten. Granska kod och testharness separat från Codex sammanfattning. Målet är att verifiera en liten procedural virtuell skog och minsta framtidssäkring, inte att hitta anledningar att bygga stor generell infrastruktur. Fysisk vapenträning, fysisk träffdetektering och specialintegrationer hör inte till detta projekt. Inga ändringar av befintliga produktionsprojekt. Ingen automatisk publicering, API-fallback eller installation.
>
> 1. Verifiera scope: en egen Godot-scen, matematiskt genererade virtuella modeller/material, inga okända externa beroenden eller obligatorisk AI. Kontrollera licenser, källor och exakta versioner.
> 2. Kontrollera data: en liten versionssatt recipe, seedformat, dokumenterade enheter/axlar, generator/rng-version, stabila IDs, layout separerad från rendering. Finns oavsiktliga motorobjekt i sparade data, duplicering, dold globala tillstånd eller schema som är för stort?
> 3. Kontrollera generator och samverkan: terrängdata används av vegetation, inga olåsta slumpordningar, inga uppenbara dubbletter/virtuellt flytande träd, meningsfull art-/seedvariation. Bekräfta att visuellt kvalitetsbyte inte förändrar den logiska planens ID/positioner.
> 4. Kör frysta, avgränsade tester när den riktiga miljön är tillgänglig. Om dataheadless, redovisa det som datatest, inte GPU-bevis. Samma seed/version, olika seeds, cellordning, ogiltig parameter, gammal recipe, offline export. Om mätningen inte kan göras på Jimmys maskin, märk det uttryckligen. Inga drivrutins-/OS-ändringar.
> 5. Granska benchmarkmetod: release build, faktiska backend och GPU, samma seed/kameratur, minst tre repetitioner av relevanta scenarier, cold/warm, p95/p99 och hitches, loggade budgeter, scope och reproducerbarhet. Jämför visuell A/B och kontaktbilderna, bedöm naturlighet och artistisk helhet separat från FPS. Är högprestandapåståenden faktiskt underbyggda?
> 6. Granska användarnyttan: kan Jimmy starta, se, navigera, byta seed och profil med vanlig kontroll, 4:3 och riktig offlineexport? Är det enkelt?
> 7. Kontrollera om Codex infört abstraktioner utan användarvärde. För varje, säg behåll/förenkla/ta bort i ny rekommendation; ändra inget i denna läsande granskning. Identifiera bara framtida risker som kräver åtgärd i E0 respektive kan vänta.
> 8. Rapportera självständigt: PASS, PARTIAL, FAIL eller NOT TESTED per krav och länk/filreferens till bevis; allvarlighetsgrad, minsta lösning, återstående tester och slutsats. Föreslå nästa enda experiment baserat på observerad data, inte modellmajoritet.
>
> Se till att inte reparera tester genom att sänka gränser i efterhand. Kodförändringar efter granskning blir ett separat, avgränsat uppdrag. Det är bättre att öppet rapportera en svag skog eller låg FPS än att "godkänna" en overifierad leverans.

### Vad en oberoende granskning bör kunna utesluta

| Fråga | Krav på bevis |
|---|---|
| Medförde V5 mer kod än nytta? | Faktisk diff/filstruktur, datakontraktens ringa omfattning |
| Fungerar seed och version? | Upprepade layoutfixtures, inte bara likartade skärmbilder |
| Klarar GPU:n det? | Uppmätta native frame-tider/renderer på användarens specifika maskin, annars NOT TESTED |
| Är exporten fristående? | Testad process med lokala godkända assets, utan AI/nät/devtools |
| Är bilden bra? | Identiska kameravyer, jämförda varianter och mänskligt subjektivt omdöme |
| Kan vi återanvända? | Minst två artfamiljer/varianter och rent format; nya biomevarianter demonstreras i E0.1 |
| Finns risker som inte behöver åtgärdas nu? | Skilj blockerande regressionsrisk från framtida backlog |

## 13. Kvarvarande forskningsfrågor och beslut som ska omprövas först med data

| Fråga | Experiment som ger kunskap | När |
|---|---|---|
| Kan skogen bli genuint övertygande från ren matematik? | E0:s bilder, jämför olika gren-/kronfamiljer, material och placement | Nu |
| Vilken backend ger bäst balans på GTX 1070? | V4 Bench 0, samma seed GL/Mobile/Forward+ native om stödda | Nu |
| Behövs native kod? | Profilerad CPU-generator bottleneck, isolerad data-identisk A/B-port | När E0/E0.1 visar det |
| Hur långt räcker återanvändning av enkla förmågor? | E1 två olika spel och fasta varierade önskemål | Efter skog |
| Kan svensk fri text ge rätt validerade ändringar? | E2 mindre testset, clarification/undo, parser vs valfri modell | Efter två spel |
| Kan en data-only Player öppna gammalt skapande offline? | E3 verifierad package/export/migrationsfixture | Före delning |
| Hur mäts verklig bibliotekstillväxt? | E4 coverage/reuse/utvecklingstid med fryst testset | När ny generator krävs |
| Hur undviker vi konflikter mellan generatorer? | Två generationer med gemensamt fält och en ändring som bara invaliderar rätt utdata | E0.1+ |
| Hur bra blir svenska NPC/animationer/ljud? | E5 avgränsad dialog/rigg/ambience och human review | Senare |
| Kan vi återbesöka stora oförändrade världar? | E6 chunk + delta + versionslås under avbrott och omstart | Senare |
| Vilken stil-/assetpipeline är värd investering? | E7 tre style/profiles, egna GLB testade i två viewers, rättigheter och frame-time | Efter Player |
| Behövs en annan spelmotor? | Dokumenterad oförmåga på faktisk målplattform trots verifierad Godotoptimering; jämför separat port | Endast vid blockerare |

**Störst kunskapsvärde imorgon:** starta ett nytt Godot-projekt, visa ett virtuellt träd och sedan skogen. Spara bilder och verkliga mätningar. Ta beslut efter dem. Inför ingen annan forskningsfas ovanpå detta förrän resultatet tål att visas för Jimmy.

## Slutligt ställningstagande

WorldScript är inte tänkt att vara "en AI som kodar nya spel varje gång". Det ska bli en plattform där varje nytt spel kan bidra med en godkänd återanvändbar förmåga, och där nästa användare kan välja den förmågan utan att känna till hur den implementerades. Ett sparat spel är ett permanent resultat, inte en tillfällig chatt.

Det som särskiljer masterplanen från v1–3 är att den stora visionen har en **minimal första byggpunkt**, och från v4 att den explicita data-/generatorgränsen anger hur en liten skog kan växa till katalog, regelsystem, Creator och offline Player. Ingen av de avancerade delarna får vara ett beroende till den första skärmen.

**Tänk stort. Börja smått. Bygg återanvändbart.**

V5 är beslutsunderlag och en förteckning över verifierbara hypoteser. Första implementationen, benchmarkkörning, licensgranskning av eventuella framtida externa tillgångar och användartester återstår. Alla befintliga produktionsprojekt är orörda.


