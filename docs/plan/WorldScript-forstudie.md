# WorldScript – teknisk förstudie

## Beslutsunderlag | 22 december 2026

**Rekommendation: bygg WorldScript som ett deklarativt innehålls- och regellager ovanpå Godot 4, inte som en ny komplett spelmotor och inte som en AI som skriver ny spelkod vid varje önskemål.** Låt Python sköta validering, katalog och AI-orkestrering. Låt Godot sköta rendering, ljud, fysik, animation och spelarinput. Låt offlineverktyg framställa och cacha tillgångar.

Det mest intressanta fyndet är [Yume](https://github.com/kamwoh/yume), som redan utforskar just idén om en fast Godot-motor och spel helt beskrivna i JSON. Det är experimentellt; det är därför ett utmärkt jämförelseobjekt, inte ett självklart produktionsberoende.

**Ingen ny dator krävs för första prototypen.** Jag hittade din egen lscpu-utskrift från 10 oktober: Intel Core i5-6600K, 4 kärnor/4 trådar. GTX 1070 räcker sannolikt till en avgränsad spelvärld i projektorns upplösning. Kombinationen av realtidsrendering och stora lokala AI-modeller är betydligt mer krävande.

**Avgränsning:** Den här rapporten gäller skapande och spelande av fristående virtuella världar med normala spelkontroller. Dina två befintliga projekt, kalibreringar, inspelningar, forskning och testdata ska lämnas orörda. Jag har kontrollerat att de angivna GitHub-projekten finns publikt, men inte verifierat din lokala arbetskopia eller dess aktuella dev-commit. Ingen migrering, ändring eller publicering har gjorts. Den fysiska träffdetekteringen behandlas som separat befintlig forskning; studien föreslår inte ändringar, tester eller integrationer som förbättrar verklig vapenträning eller vapensfunktion.

Källor: offentliga projektrepon, originaldokumentation, forskningspublikationer och din tidigare hårdvarurapport. Status avser dokumentationskontrollen den 22 december; inga prestandatester har körts på din dator.

# 1. Vad WorldScript egentligen bör vara

En **världskom­pilator** (språk → innehåll) kombinerad med en **världsspelare** (innehåll → interaktiv värld).

Tre separata flöden:

- Skapa: tal/text → AI tolkar avsikten → begränsad ändringslista → kontroll → förhandsvisning → spara.
- Bygga: validerade definitioner → deterministiska generatorer och befintliga modeller → cache → motor.
- Spela: kontroller → fast spelmotor → ljud, bild, animation, regelhändelser och sparade tillstånd. Inga AI-anrop behövs för att ett sparat spel ska fungera.

Det här skiljer WorldScript från en vanlig AI-kodassistent: användaren reviderar **data**, inte källkod. En ny prompt ska inte skapa en ny kodbas. En industriell hall kan t.ex. byggas av modulära väggar, fönster, takstolar och maskinmodeller, och få olika atmosfär genom material- och ljusprofiler.

**Viktiga invändningar mot visionen:**
1. Generera inte allt från noll. En bra modulär katalog ger bättre konsekvens och snabbare resultat än godtycklig text-till-3D.
2. En fil per objekt är inte en regel. Vid tusentals instanser behövs en katalog och referenser, inte tusentals duplicerade Markdown-filer.
3. En seed räcker inte för att reproducera alla förändringar. Spara versioner, tillgångshashar och den resulterande världen.
4. Kör inte en LLM vid varje bildruta, fysikhändelse eller dialogval.
5. Undvik att skapa motoroberoende abstraktioner för allt. Standardisera innehåll och kommandon, inte varje funktion i Godot. Bevisa behovet innan en andra motoradapter byggs.
6. 2D och 3D kan dela regler, katalog och sparformat, men behöver olika presentation och fysik. Tvinga inte 2D att bli 3D med låst kamera.

# 2. Motorval: fyra realistiska arkitekturer

| Alternativ | Styrka | Kostnad/risk | Bedömning |
|---|---|---|---|
| A. Godot + Python-kompilator | 2D och 3D, editor, import, fysik, ljud och Linux-export | IPC och två språk | **Välj** |
| B. Godot helt i GDScript | Enkel paketering, få komponenter, direkt integration | Pythonbaserade AI-/valideringsbibliotek blir mindre naturliga | Bra reserv |
| C. Python + ModernGL | Passar tidigare erfarenhet och kontroll över rendering | Fysik, verktyg, import, editor, ljud och animation kräver mer arbete | Bevara befintliga spel; inte ny huvudmotor |
| D. Unreal eller Bevy | Unreal: stor verktygslåda och Chaos. Bevy: mycket bra ECS och Rust | Unreal: tung utvecklingsmiljö och EULA. Bevy: mer integration och versionsarbete | Jämför senare vid bevisat behov |

### A: Godot + Python (rekommenderad)

Godot är MIT-licensierad och erbjuder både 2D/3D i samma motor, ett användbart scenformat, signaler, resurser, animering, navigering, ljud och export till Linux. Bygg prototypen på en fast, stabil version i 4.x-serien. 4.6 är en verifierad bas med [Jolt](https://docs.godotengine.org/en/4.6/tutorials/physics/using_jolt_physics.html) integrerat; jämför med aktuell stabil version och lås exakt versionskombination innan installation. Starta med Compatibility och prova Mobile-renderaren som jämförelse. Forward+ bör vara en senare kvalitetsprofil, inte ett krav.

Pythonprocessen kan byggas med Pydantic/JSON Schema, SQLite och en enkel lokal jobbtjänst. Godot har ingen anledning att blockera sin huvudtråd i väntan på textgenerering.

### B: Godot-only

Om Python-prototypen visar sig ha onödig komplexitet kan katalogen ligga i Godot Resources, JSON hanteras med GDScript och en lokal modell anropas via HTTP. Fördelen är enkel distribution. Nackdelen är att schemahantering, testverktyg och många procedurala Pythonprojekt inte passar lika naturligt. Behåll protokollformatet så att en sådan förenkling blir möjlig.

### C: Python/ModernGL

Ditt [skyttegrav-projekt](https://github.com/jwestholm/skyttegrav) visar värdet av att äga sin kod och kunna experimentera. [ModernGL](https://github.com/moderngl/moderngl) är ett renderingsbibliotek, inte en fullständig editor/spelmotor. En egen motor är motiverad om specialkrav inte kan lösas med Godot. För WorldScript skulle dock varje ny spelfunktion riskera att bli ett arbete med engine plumbing. Använd befintligt visuellt och kreativt kunnande där det kan decouplas, men bygg inte hela den nya plattformen runt en specialrenderare.

### D: Unreal respektive Bevy

[Unreal](https://www.unrealengine.com/license) har avancerade PCG-verktyg och Chaos för virtuella fysikmiljöer. Epic rekommenderar väsentligt nyare hårdvara för Linux-utveckling (bl.a. RTX 3080 i sin [Linux-guide](https://dev.epicgames.com/documentation/en-us/unreal-engine/linux-development-requirements-for-unreal-engine)). Unreal har källkod under egen licens, inte ett fritt MIT-repo. Licensvillkoren för eventuell försäljning måste kontrolleras; detta är en tung start för din maskin.

[Bevy](https://github.com/bevyengine/bevy) är ett intressant MIT/Apache-2.0 ECS-alternativ för Rust-baserade system. [Rapier](https://github.com/dimforge/rapier) (Apache-2.0) ger 2D/3D-fysik. Bevy passar en kodnära, datadriven runtime men kostar mer integrationsarbete för den visuella skapandemiljö du efterfrågar. Använd ECS-idéerna (entiteter, komponenter, system), inte nödvändigtvis Rustmotorn.

**Valideringsfråga:** kan Godot visa en sparad, redigerbar industrihall med kolliderande rekvisita och tre animerade virtuella karaktärer i stabil bildfrekvens utan moln-AI? Om ja finns inget skäl att börja om med en egen motor.

# 3. Arkitektur på komponentnivå

```mermaid
flowchart TD
    A["Text / svensk röst"] --> B["Avsiktstolkare: utbytbar AI"]
    B --> C["WorldPatch: strukturerad JSON"]
    D["Prefab-katalog: Markdown + metadata"] --> E["Kompilator och validering"]
    C --> E
    E --> F["Förhandsvisning och godkännande"]
    F --> G["Versionshanterat world.json"]
    G --> H["Godot: världsspelare"]
    I["Asset worker: GLB, PBR och cache"] --> H
    G --> I
    J["Handkontroll / tangentbord"] --> H
    H --> K["Sparat virtuellt tillstånd"]
    K --> E
```

**Kontrakt mellan delarna:** ett litet, versionssatt JSON-dokument för världens layout, en lista av validerade ändringar och en tillgångskatalog med stabila ID:n. Godot implementerar inte egna AI-prompter. Orkestreraren har inte tillåtelse att exekvera godtycklig genererad kod eller kringgå katalogens begränsningar.

- Motor: GDScript, vanliga Godot-noder, scenes/resources, navigation, InputMap, AudioServer, AnimationTree.
- Kompilator: Python, Pydantic (validering), JSON Schema (publikt kontrakt). Versionsmigrering av format.
- Asset worker: separat process; Blender/Material Maker, offline-cachning. Lägre prioritet när spelet kör.
- Lokal kommunikation: först filbaserade paket och en enkel jobbkatalog; vid verkligt behov loopback-HTTP med request-ID, status och tidsgräns. Ingen nätverksserver exponeras för omvärlden.
- Lagring: Markdown/JSON för kanoniskt innehåll, SQLite för index, jobb och sökning, GLB för geometri och PNG/WebP/KTX2 efter kompatibilitetsprov.
- AI: schemautdata från valfri lokal modell eller manuellt assisterad skapandefas. En frisk motor fungerar helt utan AI.

# 4. Prefabs: Markdown som mänskligt format, JSON som maskinkontrakt

Använd vanlig Markdown med YAML-frontmatter: beskrivning och designbeslut i texten, maskinläsbara värden i metadata. En kompilator översätter till strikt JSON. YAML-läsaren ska vara säker (ingen exekvering av taggar). Unknown fields, feltyper och dubbla ID:n ger fel i stället för att tolkas fritt.

### Föreslagna definitionstyper

| Typ | Innehåll |
|---|---|
| Material | PBR-referenser, färg, råhet, metalliskhet, UV-variation |
| Objekt | Mesh, dimensioner, kollisionsproxy, materialplatser, interaktion |
| Rum | Mått, stil, dekorationsgrupper, passageanslutningar, ljus |
| Byggnad | Rumsgraf, våningar, modulkit, miljöprofil |
| Natur | Höjddata, vegetationstyper, spridningsregler |
| Karaktär | Modell/rigg, animationer, namn, dialogreferens, civil rutin |
| Händelse | Insamlade föremål, knappar, sekvenser, visuell effekt |
| Atmosfär | Ljussättning, väderprofil, miljöljud, färgton |
| Spelregel | Fast uppsättning predikat och effekter, mål och återställning |
| Game | Startscen, regler, kontrollprofil, seed, beroenden |

### Exempel: industrihall som virtuell miljö

```yaml
---
schema_version: 1
id: room.industrial.dusty_hall
kind: room
extends: room.industry.base
dimensions_m: [12, 6, 8]
material_set: material.concrete_aged
atmosphere: mood.dusty_evening
props:
  - ref: object.wooden_chair
    placement: center
  - ref: kit.factory_machines
    count: 3
    placement: wall
characters:
  - ref: character.visitor
    count: 3
variation:
  seed: 701
  clutter_density: 0.3
---
# Dammig övergiven fabrik
Gammalt tegel, höga fönster, slitna maskiner,
dammig betong och varm kvällsbelysning.
```

Detta är en illustrativ specifikation, inte ett påstående om befintliga filer eller färdiga assets. Första gången får kompilatorn kräva uttryckligen registrerade referenser. Placeringar som center och wall är semantiska instruktioner för den **virtuella scenen**, inte fria beräkningsprogram.

### Arv och komposition

Börja med ett enda extends, kompositionsreferenser och explicita list-ID:n. Definiera exakt att skalärer ersätts, kartor sammanfogas och listor ersätts eller patchas via ID. Förbjud cirkulärt arv. Tillåt valda variabler med min/max för variation. Ett spel kan referera tio rum som alla delar samma materialprofil utan att kopiera profilen.

Kompilera en låsfil med schema-, generator- och assetversioner samt separata seeds per logisk del. Samma rum ska inte byta variant för att en annan del av kartan råkar genereras först.

**Markdown är inte körbar kod.** Använd aldrig eval, shellkommandon, godtyckliga sökvägar, inbäddade skript eller nätverks-URL:er som får köras för att de står i en genererad prefab.

# 5. Naturligt språk till säkra och förutsägbara världsinstruktioner

Låt en modell välja från en liten, dokumenterad uppsättning av operationer. I första versionen räcker åtta:

- list_prefabs och get_world_summary (endast läsa)
- instantiate_prefab, set_property, remove_entity
- apply_atmosphere, propose_rule, save_revision

Varje skrivande operation producerar ett förslag, inte ett direkt anrop till motorn. Kontrollera typ, tillåtna egenskaper, måttgränser, katalog-ID, referenser, placering och resursbudget. En ändring bygger en ny revision atomärt. Vid fel lämnas förra revisionen spelbar.

Exempel: "Nej, taket högre och mer dammigt" ska inte generera hela hallen på nytt.

```json
{
  "base_revision": 5,
  "changes": [
    {"op": "set_property", "entity": "hall",
     "property": "height_m", "value": 8},
    {"op": "apply_atmosphere",
     "profile": "mood.dusty_evening"}
  ]
}
```

Den exakta schemavalideringen kräver att egenskapen är tillåten på just den entiteten. Om revision 5 inte längre är aktuell, visa konflikten eller be om ny tolkning. Erbjud Undo/Redo, sidovy före/efter och en mänsklig sammanfattning. En enkel språkmodell måste inte förstå ritteknik, bara välja rätt dokumenterad funktion och fylla i vettiga argument.

Regelspråket ska också vara litet: när en virtuell knapp aktiveras, ett föremål samlas in, en timer tar slut eller en dialog avslutas, kan en validerad effekt ändra en flagga, ett antal, en scen eller ett mål. Inga godtyckliga GDScript-snuttar. Utöka biblioteket först när flera spel faktiskt behöver samma nya verb.

### Testbara målbilder

1. Ett sparat pussel kan spelas med modellen avstängd.
2. Femtio vardagliga instruktioner på svenska går genom samma schema; felaktiga kommandon får inte delvis modifiera världen.
3. En ny atmosfär ska inte flytta oförändrade objekt.
4. Spelskaparen kan gå tillbaka till en tidigare revision även om en AI försvinner eller nätet slutar fungera.

# 6. Närmast visionen: projekt att faktiskt prova

Status nedan är en kvalitativ bedömning utifrån projektens egna repon, README, dokumentation och där det fanns versionsinformation. Det betyder inte att jag byggt eller kört dem. Läs aktuell LICENSE, versionshistorik och assetvillkor innan kopiering.

| Repo | Licens/status | Vad kan återanvändas |
|---|---|---|
| [Yume](https://github.com/kamwoh/yume) | MIT; v0.1.0, pre-1.0 enligt README | Fast Godot-interpreter och JSON-världar, schema, exempel, testtänk. |
| [tomicz/llm-game-engine](https://github.com/tomicz/llm-game-engine) | Apache-2.0; tidigt community-projekt | Naturligt språk och terminalkommandon går till samma strukturerade API. |
| [Holodeck (Allen AI)](https://github.com/allenai/Holodeck) | Apache-2.0 kod; CVPR 2024 forskningsprojekt | Textstyrd rumsdesign och constraints för objektplacering. Utgå från idéerna. |
| [ProcTHOR](https://github.com/allenai/procthor) | Apache-2.0 kod; forskning | Procedurgenererade interaktiva hus. Inte en fristående spelmotor. |
| [Infinigen](https://github.com/princeton-vl/infinigen) | BSD-3-Clause; aktiv forsknings-/Blender-verktygslåda | Natur och procedurala assets offline. Inte primär realtidsmotor. |

**Yume är värt två timmar före nyutveckling.** README beskriver små återanvändbara primitiv, speldata i JSON och en 2D-demo som går att spela utan API-nycklar. Men projektets kontrakt är fortfarande under 1.0 och vissa avancerade assetflöden är beroende av externa tjänster. Prova den fria, färdiga neutrala pusseldemon i en separat katalog. Kontrollera om dess schema, licens och verktyg verkligen stödjer ändringar under körning före beslut om återanvändning. Om den fungerar bra: importera koncept eller avgränsad komponent. Om den inte gör det: en liten egen kompilator är bättre än en stor fork.

**Holodeck:** den dokumenterade pipelinen använder en extern GPT-4o-modell tillsammans med AI2-THOR/Unity. Det strider mot kravet på ett helt offline skapandeflöde om man använder den oförändrad. Läs forskningsresultaten och objektplaceringens constraints snarare än att integrera hela stacken. Ingående assetlicenser måste granskas separat.

Forskning att följa: [ProcTHOR (artikel)](https://arxiv.org/abs/2206.06994), [WorldGen: From Text to Traversable and Interactive 3D Worlds](https://arxiv.org/abs/2511.16825). Dessa visar hur textstyrd scenframställning utvecklas, men publikation eller imponerande förhandsbild är inte samma sak som en körbar offline-spelmotor. WorldGen är ett bevakningsspår, inte ett beroende i första prototypen.

# 7. Bibliotek, material, byggnader, vegetation och fysik

| Repo/verktyg | Licens och status | Roll i WorldScript |
|---|---|---|
| [Godot](https://github.com/godotengine/godot) | MIT, etablerad motor | Runtime, editor, import, rendering, 2D/3D |
| [Jolt](https://github.com/jrouwe/JoltPhysics) | MIT, etablerad fysikmotor | Inbyggt 3D-alternativ i Godot |
| [Bevy](https://github.com/bevyengine/bevy) | MIT/Apache-2.0, aktiv Rustmotor | Alternativsökning, inte v1 |
| [Rapier](https://github.com/dimforge/rapier) | Apache-2.0, etablerat bibliotek | Fysik om Bevy väljs |
| [Gaea](https://github.com/gaea-godot/gaea) | MIT, Godot 4-addon, kompatibilitetstest krävs | Grafbaserad 2D/3D-procedural generation |
| [Terrain3D](https://github.com/TokisanGames/Terrain3D) | MIT, releasebaserat Godot-addon | Höjdmappar och stora utomhusmiljöer |
| [Godot Voxel](https://github.com/Zylann/godot_voxel) | MIT, aktivt modul-/extensionprojekt | Terräng med överhäng och redigerbar geometri |
| [ProtonScatter](https://github.com/HungryProton/scatter) | MIT, Godot-addon | Spridning av vegetation och rekvisita |
| [WaveFunctionCollapse](https://github.com/mxgmn/WaveFunctionCollapse) | MIT, etablerad referensalgoritm | Lokalt kompatibla tilings och variation |
| [Cyclops Level Builder](https://github.com/blackears/cyclopsLevelBuilder) | MIT, editor-plugin med versionskrav | Snabb manuell rumsprototyp |
| [Material Maker](https://github.com/RodZill4/material-maker) | MIT med angivna undantag, aktivt verktyg | Procedurala PBR-material |
| [Blender](https://www.blender.org/) / [Cell Fracture](https://extensions.blender.org/add-ons/cell-fracture/) | GPL, etablerat verktyg/extension | Baka modeller, animationer och fragment |
| [Sculta](https://github.com/devutilities/sculta-3d) | GPL-3.0-or-later, ungt headlessverktyg | Separat offline-pipeline för enkla CAD-liknande modeller |
| [Godot Destruction Plugin](https://github.com/Jummit/godot-destruction-plugin) | MIT kod; Godot 4-version finns | Förfragmenterad virtuell rekvisita |
| [Destructibles C#](https://github.com/ZachAR3/Destructibles-CSharp) | MIT, experimentellt Godot 4.6+ addon | Runtime-fragmentering, senare jämförelse |
| [Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) | MIT, aktivt versionssatt addon | Grenad dialog som kan författas offline |
| [LimboAI](https://github.com/limbonaut/limboai) | MIT kod; demoassets har andra villkor | Karaktärers tillstånd och beteendeträd |
| [Godot MCP](https://github.com/Coding-Solo/godot-mcp) | MIT, communityverktyg | Hjälp för utvecklingsagenter i isolerad editor |

### Bygg inte större generatorer än du behöver

- För industrihallen: ett modulkit (väggar, tak, fönster, dörr, golv, maskiner) plus en parametriserad rektangulär rumsgenerator är snabbare än en godtycklig meshgenerator.
- För sammansatta byggnader: en graf där rummen har dokumenterade anslutningar. Generera globala förbindelser först, lokal variation sedan. WFC är bra för lokala mönster men garanterar inte global tillgänglighet. Gaea är intressant när behovet av flera generatornoder uppstår.
- Natur: Terrain3D för höjdmappar, Voxels endast om topologin kräver det, Scatter/MultiMesh för vegetation. Infinigen kan hjälpa när assets genereras i förväg.
- Material: använd återanvändbara PBR-profiler från Material Maker och fria källor som [Poly Haven](https://polyhaven.com/license) eller [Kenney](https://www.kenney.nl/assets). Deras CC0-material är goda startpunkter; kontrollera filens specifika licens. Använd glTF/GLB som normal mellanformat. Tunga bilder ska inte skapas vid spelstart.
- Sculta, som du tidigare experimenterat med, är intressant för agentvänlig geometriproduktion, men inte en ersättare för motor, organiska karaktärer eller hela Blender. GPL-villkor måste hanteras när verktyget distribueras; använd det separat om det passar.

### Virtuell fysik och förstörbar rekvisita

Börja med motorfysik och enkla kollisionsformer. I 2D använder du motorns vanliga 2D-fysik. I 3D jämför Godots standardfysik med integrerade Jolt vid behov. Använd i första prototypen redan fragmenterade visuella varianter på t.ex. en låda som faller från ett bord eller en vas som välter i ett rent virtuellt spel. De kan växla till ett begränsat antal fysiska delar med övergripande resursbudget. Blender Cell Fracture eller communityaddon kan göra innehållsproduktionen billigare.

Full runtime-CSG, fri deformering, finmaskig mjuk kropp och permanenta geometriska skador kan bli dyra och är helt olika problem. Prioritera visuella illusioner, färdigbakat innehåll och tillståndsbyten innan en sådan funktion läggs till. Använd aldrig AI för fysiksimulering. För väder och akustik räcker profiler för partiklar, bakgrundsljud, ljudbussar och rumsklang i de första världarna. Vulkan-renderare kan ge mer avancerad grafik senare.

Karaktärer: en gemensam rigg, AnimationTree, enkla civila rörelser och dialog från en lokal katalog. Dokumentera rigg- och licenskrav; en karaktärsmodell är inte automatiskt animeringsklar.

# 8. AI-integration och abonnemang

Håll isär två saker: **utvecklingsagenter som bygger eller författar speldata** och **AI i själva produkten**. Ditt nuvarande betalda Codex/Claude-arbetsflöde får vara ett stöd för utvecklingen utan att bli motorns obligatoriska inferensplattform.

| Alternativ | Roll | Separat API-kostnad? |
|---|---|---|
| Codex CLI | Skapa/revidera speldata och kod i utvecklingsfas | Kan nyttja ditt ChatGPT-abonnemang inom dess gränser |
| Codex SDK/app-server | Programmatisk utvecklingsklient i tillåtna fall | Beror på autentisering, användningsfall och plan |
| Claude Code | Skapa innehåll och granska design i sin egen verktygsmiljö | Native prenumerationsanvändning inom kvot |
| Claude Agent SDK | Inbyggt produktanrop | Utgå från API-nyckel/leverantörsdebitering |
| Grok | Alternativ AI för utvecklingsstöd | Verifiera aktuell plan och API-tillgång innan användning |
| Ollama/llama.cpp | Lokal modell för instruktioner och dialog | Ingen leverantörsavgift per anrop; dator/el krävs |
| Manuell UI / importerad WorldPatch | Skapa och ändra värld helt utan AI | Ingen |

### Codex

[Codex repo (Apache-2.0)](https://github.com/openai/codex), [abonnemang](https://chatgpt.com/codex/pricing/), [SDK](https://developers.openai.com/codex/sdk) och [app-server](https://developers.openai.com/codex/app-server) är officiellt dokumenterade. CLI är minsta friktion idag, SDK passar automatiserad utveckling och app-server passar rika klienter med sessioner, godkännanden och strömmade agenthändelser.

Viktigt: dokumentationen begränsar den äldre app-server-autentiseringen för kommersiella/hostade tjänster och rekommenderar officiella Sign in with ChatGPT-flödet för integrationer. Ett betalt ChatGPT-abonnemang är inte en generell gratis API-nyckel. Använd Codex på en privat utvecklings- och innehållsarbetsyta; låt användaren senare importera validerade resultat. Om en klient faktiskt ska distribueras, kontrollera den officiella integrationens tillgång och villkor då. Ingen automatisk fallback till en debiterad API-nyckel.

### Claude Code

[Anthropics aktuella autentiserings- och licensregler](https://code.claude.com/docs/en/legal-and-compliance) skiljer normal användning av oförändrad Claude Code (inklusive den officiella inloggningen) från att bygga en egen produkt som förmedlar Claude-anrop. Den senare bör använda leverantörsgodkänd API-autentisering. Dokumentationen har särskilda villkor för att erbjuda Claude Code i andra produkter. Kopiera aldrig sessionstokens, bygg inte in Claude.ai-inloggning i WorldScript och tolka inte ditt abonnemang som fri programmatisk inferens. Använd Claude Code som utvecklingsverktyg, inte som en osynlig server för spelets användare.

### Grok

[Grok FAQ](https://docs.grok.com/grok/faq) redovisar en gemensam veckokvot för betalplaner inklusive en fördelning mellan produkter, där API också nämns. Det kan alltså finnas planbundna möjligheter, men exakt tillgång, API-villkor, kostnad vid överskridande och din plan är inte verifierade. [Officiell utvecklardokumentation](https://docs.x.ai/docs/overview). Håll Grok som en frivillig adapter. Aktivera inte automatisk påfyllning eller fakturerbar fallback för v1.

### Council och MCP

Din Council har värde när olika modeller ska granska samma design från skilda håll. Det är däremot inte ett bra sätt att behandla varje enskilt rumsönskemål. Rekommenderat arbetsflöde: en modell föreslår en patch; en deterministisk validator kontrollerar den; en separat modell eller människa granskar mer kostsamma innehållsbeslut. Högst en eller två granskningsuppgifter i taget, inte 20 automatiska diskussionsagenter. Council-koden har inte inventerats här, så detta är ett kontraktsförslag, inte en utfästelse om kompatibilitet.

[MCP-specifikationen](https://modelcontextprotocol.io/specification/2025-11-25) och [Python SDK](https://github.com/modelcontextprotocol/python-sdk) (MIT) ger ett standardiserat verktygsgränssnitt när det behövs. Använd MCP för att exponera en liten världskatalog, förhandsvisning och validering till en extern skapandeagent. Det ersätter inte världsschemat, jobbhanteringen eller tillståndslagret. Verktyg ska inte implicit få tillgång till OS, kameror, andra projekt eller privata data.

**Kravet "ingen obligatorisk API-debitering" uppfylls bara robust om basprodukten fungerar med lokala modeller eller utan AI.** Tjänstevillkor är en ögonblicksbild den 22 december 2026; innan distribution krävs en ny kontroll.

# 9. Lokala modeller, svenska och begränsat minne

Föreslagen första baseline: [Ollama](https://github.com/ollama/ollama) (MIT) med Qwen3 1.7B och 4B eller [llama.cpp](https://github.com/ggml-org/llama.cpp) (MIT) med GGUF. Prova CPU-läge och GPU-offload i isolerade körningar; optimera enbart skapandets och den fristående spelvärldens respons. Qwen3-modellerna är Apache-2.0 enligt [modellkort](https://huggingface.co/Qwen/Qwen3-1.7B); kontrollera den valda kvantiseringens kort.

| Kandidat | Modellfil enligt Ollama | Tänkbar användning |
|---|---:|---|
| Qwen3 0.6B | 523 MB | Klassificera enkelt kommando, endast om test passerar |
| Qwen3 1.7B | 1,4 GB | Utgångspunkt för små strukturerade ändringar |
| Qwen3 4B | 2,5 GB | Starkare baseline för svenska och fler parametrar |
| Qwen3 8B | 5,2 GB | Offlinegranskning och svårare författande |
| Qwen3 14B | 9,3 GB | Inte lämplig som permanent GPU-modell på 8 GB |

Modellfil är inte den totala minnesförbrukningen. KV-cache, backendens arbetsbuffertar, batchstorlek, kontext och samtidiga processer tillkommer. Källa: [Ollamas Qwen3-katalog](https://ollama.com/library/qwen3). 40K/256K kontext på en modell i katalogen är inte en lämplig kontextbudget på din maskin.

Ollama har [JSON-schemautdata](https://docs.ollama.com/capabilities/structured-outputs); llama.cpp har stöd för grammatikstyrd utdata. Schemat hjälper formen men inte sanningshalten eller semantiken. Använd deterministisk validering efteråt. Testa först ett fast svenskt kommandoset (skapa rum, byt material, flytta möbel, ändra ljus, ta bort pryl, spara) med humanbedömda förväntade patchar. Mät korrekt avsikt, schemafel och tid. Välj minsta modell som klarar uppgiften, i stället för att börja med flest parametrar.

### Svenska rösten

- [whisper.cpp](https://github.com/ggml-org/whisper.cpp): MIT, lokal taligenkänning med flerspråkiga Whisper-modeller. Börja med multilingual base eller small (inte engelsk .en-modell), svenska som språk och push-to-talk medan användaren skapar världen. Ingen ljudström till molnet och ingen permanent inspelning som standard. Kontrollera kvalitet på egna korta kommandon.
- [Piper](https://github.com/OHF-Voice/piper1-gpl): aktiv lokal talsyntes under GPL-3.0; svenska [sv_SE/nst-modellkort](https://huggingface.co/rhasspy/piper-voices/tree/main/sv/sv_SE/nst/medium) finns. Röstmodellens egna villkor måste kontrolleras. Alternativ: enkel OS-talsyntes för första versionen, eller ingen TTS förrän funktionen är bevisad.
- Textläge finns alltid; ett talfel får leda till en redigerbar text och en förhandsvisning, inte en oförutsägbar ändring.

### Latens och kontext

AI kör en ändringsuppgift i taget och får aktuell revisions-ID, relevanta prefabrecept, ett kort katalogutdrag och användarens instruktion. Lagra beslut i filen, inte som en växande chatt. Minnessammanfattningar är navigationshjälp, aldrig kanoniskt världstillstånd. Kör längre skapandejobb asynkront, visa status, tillåt avbrott och återanvänd senaste giltiga värld. Avvisa föråldrade patchar.

Bygg inte ett avancerat vektordatabaslager innan det behövs. ID, taggar, SQLite FTS och ett kort relevant utdrag räcker långt. Cachea kompilering och genererade tillgångar efter versions- och innehållshash, inte ospecificerad textlikhet. Om modellen är slut på kvot fungerar färdiga spel, redigerare och de vanliga verktygen fortfarande.

# 10. Hårdvara: vad som faktiskt är känt

| Del | Underlag | Konsekvens |
|---|---|---|
| Dator | HP OMEN 870-000no, enligt Jimmy | Behåll maskinen |
| CPU | Intel Core i5-6600K, 3,50 GHz, 4 kärnor/4 trådar; faktisk lscpu 2026-10-10 | Begränsad samtidighet |
| RAM | 32 GB, tidigare 4×8 GB | Rimligt för prototyp |
| GPU | GTX 1070, 8 GB; Pascal | VRAM och modern CUDA-kompatibilitet blir viktiga |
| SSD | 128 GB system + 500 GB data | Separat assetcache med storleksgräns |
| Projektor | 1024×768 enligt din specifikation | Bra första prestandamål |
| Kontroller | Xbox/PlayStation | Vanligt InputMap, remapping |
| Mikrofoner | Finns | Svenskt push-to-talk |
| Kinect 360 | Finns | Valfri separat utvärdering för allmänna UI-gester; inte en förutsättning |
| Kamera | 4K/25 fps enligt dig | Ska inte krävas eller aktiveras av fristående prototyp |

CPU-källan är din [tidigare terminalutskrift i Kontrollera uppgraderingar Ubuntu](https://chatgpt.com/c/6aca784e-6ba4-83ed-87d0-172d3622b43c?messageId=e09168f1-9260-4eff-9804-90a88c372581). Jag har inte haft din Ubuntu-maskin ansluten för livekontroll, så eventuellt senare hårdvarubyte är inte verifierat.

### En avgörande Pascal-detalj

GTX 1070 har compute capability 6.1 enligt [NVIDIAs legacy GPU-lista](https://developer.nvidia.com/cuda/gpus/legacy). NVIDIA beskriver att [CUDA Toolkit 13 tog bort offlinekompilering för arkitekturer före 7.5](https://developer.nvidia.com/blog/navigating-gpu-architecture-support-a-guide-for-nvidia-cuda-developers). Ett nytt drivrutinsnummer och texten CUDA Version i nvidia-smi innebär inte att vilken ny AI-binär som helst stöder kortet. [Ollamas aktuella GPU-guide](https://docs.ollama.com/gpu) anger särskilda drivrutinskrav för compute capability 5.0–6.2. Lås en kompatibel binär, alternativt llama.cpp-byggnad med passande CUDA 12.x-toolkit eller CPU-backend. Verifiera backend i neutrala språk- och grafiktester. Ändra inte din fungerande systeminstallation för ett experiment.

### Föreslagna budgetar (mål, inte mätningar)

- 1024×768; börja med 60 FPS som ambition och 30 FPS som miniminivå för den avgränsade prototypen. 60 FPS ger ungefär 16,7 ms per frame; 30 FPS 33,3 ms. Redovisa även p95-frame time så att hack inte göms av medelvärdet.
- Reservera initialt 2–3 GB VRAM för grafik och arbetsbuffertar samt marginal för drivrutin/desktop. Det här är en budget, inte en verifierad minnesmodell. En 8B-fil på 5,2 GB lämnar i praktiken liten marginal för samtidig tung grafik.
- Högst en lokal LLM-jobbprocess och ett assetjobb åt gången. Whisper behöver inte använda GPU samtidigt som LLM. Generera modell-/materialassets i förväg.
- Använd katalogmodeller med rimliga texturstorlekar, återanvänd material, instanser, LOD och culling. Börja med ett rum, sedan flera sammanhängande rum.
- På datadisken: separat cache med kvot, tydlig loggrotation och säkerhetskopiering av kanoniskt innehåll. Börja exempelvis med 20–40 GB cache, justera efter faktiskt ledigt utrymme. Befintliga privata testdata ska aldrig rensas av projektet.

1024×768 har cirka 0,79 miljoner pixlar. Full HD har cirka 2,07 miljoner (2,64× fler); 4K UHD 8,29 miljoner (10,55× fler). Det säger inte hur många FPS du får, men det gör din befintliga projektor till ett fördelaktigt basmål.

**Hårdvaruköp: nej, inte nu.** Om det senare visar sig att skapandefasen är långsam medan spelet flyter, kan en separat AI-maskin eller starkare GPU vara relevant. Om frame time på fyra CPU-kärnor är problemet, utvärdera i stället CPU/plattform. 12–16 GB VRAM kan ge mer utrymme och 24 GB ännu mer, men ett sådant köp ska styras av verkliga profiler. Konsolidera inga data eller processer på ny maskin innan behovet är bevisat.

# 11. Asynkron världsgenerering, världstillstånd och offline

Världen har tre skikt:
1. Kanonisk beskrivning (layout, prefab-ID:n, seed, versionslås).
2. Byggcache (harmlösa renderingsassets, collision proxies för virtuella objekt, navdata).
3. Sparat speltillstånd (virtuella objektpositioner, inventarier, flaggor, dialogtillstånd, aktuell revision).

När nästa område efterfrågas kan en worker framställa en färdig databit. Godot validerar och presenterar den vid ett säkert byte mellan områden; ingen lång låsning inne i renderingsloopen. Första versionen behöver bara bygga ett väntande rum i bakgrunden och hålla ett förberett alternativ om jobbet misslyckas. Gör inte en oändlig sök- och AI-loop. Använd ett fast antal rum i minnet och en jobbkösgräns.

Seeds gör en procedurgenerator reproducerbar när dess version, indata och tillgångar är desamma. Fysik i flyttal är inte nödvändigtvis bitdeterministisk över alla maskiner. Spara avsedd geometri och faktiskt speltillstånd i stället för att lova exakt omspelning från seed. Om nya modellversioner förändrar AI-utdata, använd sparade patchar och inte ett nytt AI-anrop för att återskapa tidigare värld.

Spelpaketet ska rymma en manifestfil, world.json, materialreferenser, nödvändiga assets, regeldefinition och tillgångslicenser. Saknad tillgång upptäcks vid validering före laddning. Tillåt inte extern hämtning vid normal spelstart. Testa nätet avstängt för enbart den nya, oberoende spelprototypen.

# 12. Repositorystruktur: en monorepo först

Skapa ett nytt separat repo, worldscript, först när Jimmy godkänt att implementationen startar. Dagens arbete är endast förstudie. Låt [skjutbana](https://github.com/jwestholm/skjutbana) och [skyttegrav](https://github.com/jwestholm/skyttegrav) fortsätta som egna projekt. Befintlig data och forskning ska bevaras på sin nuvarande plats med dokumenterade ägare och backups; inga kopior av privata inspelningar i öppen kod, ingen ombyggnad av fysisk detektering.

```text
worldscript/
  README.md
  AGENTS.md
  docs/
    architecture.md
    decisions/
    performance.md
    roadmap.md
  schema/
    prefab.schema.json
    world.schema.json
    patch.schema.json
  compiler/
    catalog/
    validate/
    compile/
  runtime/
    godot/
      scenes/
      resources/
      systems/
      ui/
  assets/
    manifests/
    licenses/
    prefabs/
      materials/
      objects/
      rooms/
      moods/
      characters/
  providers/
    local/
    import_patch/
  tools/
    asset_worker/
    voice/
  examples/
    dusty_industry/
    archive_puzzle_2d/
  tests/
    fixtures/
    schema/
    integration/
  .gitignore
```

Stora binärer och lokal cache ligger utanför Git. Katalogen bör ange käll-URL, licens, attribution, innehållshash, importversion och tillgångens variant. Världspaket kan distribueras separat med kontrollerade tillgångar.

### När separata repon är motiverade

- worldscript-schema: när minst två riktiga klienter behöver oberoende versionssatt kontrakt.
- worldscript-content: när prefabs och spelpaket får annan ändringstakt eller andra licenser än motorn.
- worldscript-asset-tools: när headless assetpipeline kan återanvändas av flera oberoende projekt.
- worldscript-providers: först om flera program verkligen använder samma adapters.

För tidig uppdelning skapar versionskonflikter, CI-duplicering och fler samtidiga agentkontexter. Behåll repo-gränser mot de två befintliga produktionsprojekten. Alla förslag på senare återanvändning ska föregås av en ny separat granskning av rättigheter, syfte och teknik. För MVP stöds enbart vanligt virtuellt spelarinput och allmän skapandeinput; inga kopplingar till faktisk skjutning eller träffdata.

# 13. Riskregister

| Risk | Motåtgärd | Beslutspunkt |
|---|---|---|
| Omfattningen exploderar | Ett rum, ett spel, ett kontrakt | Inga nya motorer före MVP |
| AI hittar på objekt eller egenskaper | Katalog-ID, schema, runtimegränser | Avvisa okänd patch |
| GPU-minne tar slut | Små modeller, kort kontext, sekventiella jobb | Mät VRAM och p95 |
| CUDA 13/Pascal | Kompatibel build eller CPU, ingen OS-ändring | Kontrollera före lokal GPU-modell |
| Låsning vid en LLM-leverantör | Filformat, lokalt alternativ och manual UI | Offline måste fungera |
| Inkompatibla Godot-addons | Pin exakt motor+addon-version | Isolerat test, skjuta upp addon |
| Licensmix | SPDX, assetmanifest, separat GPL-process | Granska inför distribution |
| Dåliga genererade 3D-modeller | Standardiserad GLB, dimensioner, UV och preview | Validera importer |
| Reproducerbarhet | Versionslås, stabila seeds, sparade patchar | Samma world hash i test |
| Dataförlust | Atomiska saves, revisionshistorik, backup, kvoter | Ingen rensning i befintliga projekt |
| Oändliga AI-jobb | Timeout, avbrott, hård budget, begränsad samtidighet | Inget betalt fallback |
| Fysik blir för tung | Enkla colliderformer, begränsad virtuell rekvisita | Testa bildfrekvens utan AI |

Säkerhet: extern text, repon och genererade prefabs ska betraktas som data. Kör inte instruktioner inbäddade i innehåll. Sätt tillgångars maxstorlek, eventdjup och objektantal. Importera till en separat arbetsyta, kontrollera sökvägar och tillåt inget godtyckligt exekverbart innehåll. Lämna produktionsrepon och privata filer utom räckhåll för denna prototyp.

# 14. Konkret prototyp: sju arbetssteg

Estimat: cirka 1–2 veckors fokuserad utveckling för en liten vertikal slice, inte ett löfte om leveranstid. Det viktiga är pass/fail mellan stegen; om ett befintligt bibliotek underkänns ska nästa lösning vara enkel, inte en helt ny motor.

### Steg 0 – besluta baslinje (halv dag)

- Prova Yumes neutrala demo och en tom Godot-scen; läs licens, API-beroenden och schema. Välj en fast Godot-version.
- Kontrollera datorns faktiska OS, GPU-driver, ledigt utrymme och grafik-backend. Kör inget i befintliga projekt.
- Skapa först efter godkännande en separat WorldScript-arbetsyta. Dokumentera val och varför alternativen valdes bort.

Pass: Godot-demo och lämpligt val av innehållsarkitektur dokumenterade; inga befintliga filer förändrade.

### Steg 1 – den minsta världen (1–2 dagar)

Bygg en industrihall i Godot med modulära väggar, golv, stol, maskiner och tre virtuella civila figurer. Använd färdiga tillgångar med kontrollerade licenser eller enkla primitiv. Starta med tangentbord/handkontroll. Skapa ett fredligt virtuellt pussel: hitta en nyckel, tala med en figur, öppna en dörr. Använd 3D-motorn och en separat minimal 2D-motsvarighet med enbart samma abstrakta spelregler.

Pass: båda kan spelas utan AI och sparas/läsas in.

### Steg 2 – schema och kompilator (1–2 dagar)

Skapa minst material-, objekt-, rum-, atmosfär- och speldefinitioner med korrekta JSON-scheman. Implementera Markdown-frontmatter, referensvalidering och enkel arvshantering. Förbered 10 giltiga och 10 ogiltiga exempel. Ordna ett world.json och ett manifest för varje färdig värld.

Pass: samma låsta indata ger samma kompilat; felaktig referens eller cykel stoppar hela importen; originalet är fortsatt spelbart.

### Steg 3 – "Nej, inte riktigt så" (1–2 dagar)

Bygg textfält, patchkö, förhandsvisning och spara/ångra funktion. Anslut liten lokal språkmodell eller manuell patchimport. Föreslå endast befintliga katalogfunktioner. Förändra hallen tre gånger (tak, material/atmosfär, maskinantal), starta om och ladda exakt den sparade revisionen.

Pass: 50 svenska testönskemål i en fristående spellayout; mät semantisk korrekthet separat från schemafel. Sätt ett preliminärt mål på 45/50 korrekta utan manuell rättning och 0 partiella skrivningar från ogiltig patch. Det är ett utvecklingsmål, inte uppmätt resultat.

### Steg 4 – lokal talinput (halv till en dag)

Lägg till push-to-talk, svensk transkription, visa tolkad text och låt användaren bekräfta patchen. Testa korta svenska fraser. Lokal TTS är bonus.

Pass: talfel kan korrigeras i textläge, inget moln behövs.

### Steg 5 – återanvändning och bakgrundsjobb (1–2 dagar)

Gör en andra rumstyp med återanvändning av material och objekt. Bygg nästa område som ett separat jobb. Testa inställt jobb, saknat asset och nätavbrott. Lägg till enkel visuell brytbar rekvisita genom normalt virtuellt spel, om prestandan tillåter.

Pass: ingen ogiltig halv värld laddas, spelaren kan fortsätta i det redan färdiga området, sparat innehåll fungerar med AI och internet avstängda.

### Steg 6 – mätning och beslut (halv dag)

På GTX 1070-maskinen: mät 10 minuters normal fristående 3D-spelning i 1024×768 utan AI, med skapandejobb i bakgrunden och med olika lokala modellstorlekar. Mät frame time p50/p95, CPU, RSS, GPU/VRAM, tid till färdig patch, felutfall och cacheplats. Spara resultat med exakta motormodell- och versions-ID:n. Ingen hårdvaruuppgradering föreslås innan mätningen.

Pass: en körbar offline-prototyp i båda dimensionerna, minst två sparbara miljörevisioner, ingen dataförlust, inga obligatoriska molnkonton. Först därefter besluta om mer avancerad fysik, större världar, väder och fler karaktärer.

# 15. Färdiga uppdrag till Codex och Claude

De här instruktionerna är avsedda att kopieras in när Jimmy startar genomförandet. Uppgifterna rör enbart en oberoende virtuell spelmiljö. Inga ändringar i skjutbana eller skyttegrav ingår.

## Uppdrag A – Codex: avgränsad proof of concept

> Skapa en separat lokal proof of concept för WorldScript när jag godkänt arbetsytan. Rör inte mina nuvarande produktionsrepon eller testdata. Börja med att undersöka hur Yumes fria Godot-demo, JSON-baserade innehåll och schema fungerar i praktiken. Dokumentera licens, version och beroenden. Välj Godot 4 med en fast version, bygg en neutral virtuell industrihall med normal handkontroll/tangentbord, och ett fredligt nyckel- och dialogpussel. Skapa ett minimalt Markdown-frontmatter/JSON-kontrakt med material, objekt och rum; bygg en validerare och importerare. Lägg till en liten 2D-demo av samma abstrakta regler. Visa en fungerande revision med takhöjd/atmosfär ändrade och sparad återladdning utan internet. Använd endast licensgranskade tillgångar. Inga exekverbara AI-genererade skript, fysiska vapensystem eller integration med befintliga skjutdata.
>
> Leverans: README med körinstruktioner, versionslås, ADR om motorval, liten demo, testresultat och verifierad status. Ingen push utan godkännande. Avsluta med de tre största blockerarna och konkret nästa steg.

## Uppdrag B – Claude: oberoende kritik och datakontrakt

> Granska WorldScript-förstudien kritiskt. Arbeta i den separata prototypens dokumentation eller skriv ett fristående granskningsunderlag; ändra inte produktionsrepon. Jämför Yume med en smal Godot/Python-kompilator. Identifiera minsta gemensamma schema för rum, objekt, material, svensk beskrivning och miljöprofil inklusive arv, migration, revisionskonflikter och tillgångslicenser. Föreslå högst tio tillåtna innehållsoperationer för den neutrala virtuella industrimiljön och ett testpaket med 50 svenska skapandeinstruktioner. Tänk särskilt på offlinefunktionalitet och leverantörsoberoende. Granska Codex resultat när de finns, utan att förväxla krav med verifierade mätvärden. Ingen verklig vapenträning eller integration med fysisk detektering.
>
> Leverans: ADR med ett konkret val, maximalt 1–2 sidor arkitekturkritik, schema-/kontraktsändringar som går att testa, samt prioriterad lista över sakliga risker.

## Uppdrag C – nästa steg efter A/B: lokal AI och prestanda

> Testa endast den fristående spelprototypen i en arbetskopia. Kontrollera CUDA/Pascal-kompatibilitet och jämför en liten 1.7B-modell med 4B med samma svenska testfall. Följ officiella licens-/autentiseringsregler, använd inte debiterad API-fallback och ändra inte systemdrivrutiner. Mät minne, svarstid, p95 frame time och hur många patchar som är semantiskt korrekta. Välj den minsta lösning som når kriterierna.

**Mitt råd om arbetsfördelning:** A utförs av Codex. B utförs av Claude parallellt som datakontraktsgranskning, men ändrar inte samma filer. C startar först när A faktiskt kan spela ett sparat spel. Kort skriftlig status per klar milstolpe; undvik stora AI-rådslag som direkt förbrukar den nya veckokvoten.

# Slutsats

**WorldScripts unika värde är att göra spel redigerbara som innehåll, inte att uppfinna en ny 3D-motor.** Använd de mogna delarna där de redan finns: Godot, materialverktyg, procedurgeneratorer, lokala modeller och etablerade dataformat. Yume är den närmaste konkreta kontrollen av idén. Testa det innan ett större eget bygge.

Jag skulle börja med en liten industrihall som kan förändras i tre steg, sparas och sedan spelas helt offline. Fungerar det, visar det mer än en omfattande lista av framtida funktioner. Den verkliga framgången är när Jimmy kan säga vad han vill ändra, se exakt vad som förändras och sedan skapa nästa miljö med samma motor, prefab-katalog och kommandon.

Öppna frågor inför beslut: vilken Godot-version och vilken addon-kombination fungerar bäst på den befintliga datorn, vilken liten modell klarar svensk patchtolkning, och hur mycket av Yumes innehållslager är moget nog att återanvända? Dessa tre ska besvaras genom den separata miljöprototypen, inte genom ändringar i nuvarande produktionsrepon.
