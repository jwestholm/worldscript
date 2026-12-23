# WorldScript 3.0 – den självväxande världsplattformen

## Forskningsrapport 3.0 | 22 december 2026

Bygger vidare på [förstudie 1.0](https://chatgpt.com/space/page_8d3d64bffac08191b1e94a4e10618bdd) och [fördjupning 2.0](https://chatgpt.com/space/page_ff239b5165288191989fda5af2fce87a). Den här rapporten fokuserar på nya möjligheter och beslut, inte på att göra om motor- eller prenumerationsjämförelsen.

**Min nya huvudsakliga rekommendation är ett system där WorldScript utvecklar sitt bibliotek av förmågor, inte en motor som okontrollerat skriver om sig själv.** Motorn ska kunna uttrycka att en viss funktion saknas, hitta återbruk eller beställa en avgränsad ny generator, prova den isolerat och föreslå att den läggs till katalogen. Nästa gång räcker samma generatorfamilj, utan att AI skriver kod igen.

Det leder till fyra sammanhängande nivåer:

1. Ett stabilt, portabelt världsspråk och regel-IR.
2. En växande, versionslåst katalog av innehållsrecept och generatorförmågor.
3. En förutsägbar runtime som kan presentera världen i 2D eller 3D och hanterar regler, persistens, ljud och prestanda utan LLM.
4. En separat utvecklingsverkstad som använder AI till att skapa, testa och förbättra nya förmågor.

**Starka nya referenser:** py-VGDL, GDevelop och JsonLogic för deklarativa spel; Extism/Wasmtime för avgränsade pluginkontrakt; CadQuery/build123d för parametriska formfamiljer; visuella kvalitetstester med Godots virtuella kameror och små VLM:er; Godots 4.6 inbyggda IK-modifierare; och oberoende sprite-bakning från Blender.

Hårdvarukrav och kompatibilitet är genomgångar av primärkällor och en tidigare verifierad CPU-utskrift, inte uppmätta WorldScript-resultat. Förstudien handlar om fristående virtuella spel och miljöer med vanliga spelkontroller. Realistiska fotografiska referenser avser godkända, ospecifika miljöer som inspiration. Inga verkliga vapentekniska funktioner, fysisk träffdetektering eller fysisk vapenträning ingår. Ingen produktionskod eller befintligt repo har ändrats.

## Det viktigaste beslutet inför v3

Prata om tre olika sorters programmerbarhet:

- **Skapa innehåll:** uttryck en möbel, en miljö eller ett spel i en enkel och begränsad beskrivning.
- **Skapa en ny förmåga:** framställ en generatorfamilj som kan producera många olika möbler eller miljöer.
- **Ändra själva motorn:** mer riskfyllt, ska vara ett separat normalt utvecklingsbeslut.

Ambitionen är att huvuddelen av en spelidé ska kunna realiseras på nivå ett när biblioteket har vuxit. Nivå två ska vara kontrollerad och återanvändbar. Nivå tre ska vara ovanlig.

# 1. Självutvecklande världsmotor: Capability Factory

## 1.1 Om en förmåga saknas

Anta att användaren säger "ett gammalt mekaniskt väggur". Det kan betyda en dekorativ modell, en fungerande virtuell klocka eller en hel stilfamilj.

Identifiera först vad som saknas:
- Finns en version av en väggklocka i katalogen redan?
- Kan befintliga primitiver och en godkänd generator kombinera urtavla, ram, visare och pendeldekor?
- Finns en godkänd klockfamilj som bara behöver ett gammalt träpreset?
- Saknas en semantisk funktion (exempelvis en dekorativ klockas animerade visare) snarare än en mesh?
- Är önskemålet för vagt för kvalitetsgranskningen?

Kapabilitetsregistret ska skilja en specifik prefab från en producerande familj. Ett recept-ID pekar på en familj, ett dokumenterat parameterkontrakt, en generatorversion, materialreferenser och byggresultat. Om en ny förmåga verkligen saknas skapas ett separat CapabilityRequest (inte ett shellkommando).

Exempel, ren virtuell miljö:

```yaml
request_id: clock-family-v1
missing_capability: decorative_wall_clock
output_kind: virtual_object_family
allowed_variations:
  frame_style: [round, rectangular, ornate]
  dial_style: [roman, arabic, plain]
  color_profile: [wood, cream, brass]
  pendulum_visual: [visible, hidden]
required_outputs:
  - validated_mesh
  - material_manifest
  - thumbnails
  - test_report
```

Motorn behöver inte simulera verklig urverksmekanik. Ett visuellt ur kan ha författade visare och dekorativ animation knuten till spelets klocka. Samma godkända familj kan producera moderna, gamla, höga, låga och olika stilvarianter. Det är den återanvändbara förmågan som är värdet, inte ett enskilt objekt.

## 1.2 En utvecklingsverkstad med tydliga grindar

```mermaid
flowchart TD
  A["Önskemål: dekorativ väggklocka"] --> B["Sök befintliga prefab/förmågor"]
  B --> C{"Godkänd match?"}
  C -->|Ja| D["Återanvänd/ändra parametrar"]
  C -->|Nej| E["CapabilityRequest"]
  E --> F["Separat agentarbetsyta"]
  F --> G["Ny producentfamilj + test"]
  G --> H["Isolerad byggkörning"]
  H --> I["Validator + bilder + budget"]
  I --> J{"Explicit godkänd?"}
  J -->|Nej| K["Karantän/revidera"]
  J -->|Ja| L["Versionssatt katalog"]
  L --> D
  D --> M["Sparad virtuell värld"]
```

Implementera utveckling och promotion som olika behörigheter. En privat utvecklingsagent får skapa en generatorprototyp i en ny, isolerad arbetsyta. Den får inte hot-patcha den aktiva motorn, installera nya beroenden automatiskt, få åtkomst till övriga projekt eller exponera tjänster på nätet. Före körning granska förslaget och beroendena; före promotion kör generatortester, rendergranskning och licenskontroll. Ett explicit godkännande av en generatorrevision är något annat än att godkänna ett enskilt visuellt objekt.

Registret bör ha tillstånden proposed, quarantined, tested, approved, deprecated och revoked. En sparad värld pekar på exakt godkänd revision. En ny version ska inte köra i tidigare spel innan ett separat migrationsbeslut.

I runtime är reservlösningen en redan godkänd liknande modell, en markerad placeholder eller att skjuta upp ett valfritt nytt objekt. Aldrig en osynligt nyskriven plugin som laddas för att spelaren trycker "fortsätt".

### Generator-ABI och paket

Generatorns kontrakt bör minst innehålla:
- Capabilities, schema/input- och outputversion, semantiska taggar.
- Motor- eller formatneutrala tillgångsformat.
- Låsta beroenden och generatorbuild.
- Tillåtna parameterintervall, determinism och seedpolicy.
- CPU-/GPU-/diskbudget, tidsgräns, förväntade outputs.
- Licens, ursprung, testresultat och godkännanderevision.

En generator kan använda externa verktyg som Blender i en separerad buildprocess eller en förutbestämd WASM-modul, men en ny prefab ska bara referera till redan registrerade förmågor. För rena beräkningsmoduler kan en komponentmodell vara mycket intressant. För Blender/CAD som kräver native miljö är en separat process med strikt avgränsade filer mer realistisk.

## 1.3 Befintliga implementationer att återanvända

| Projekt | Licens/status | Nytta |
|---|---|---|
| [CadQuery](https://github.com/CadQuery/cadquery) | Apache-2.0, etablerad Python parametrisk CAD | Formfamiljer med mått och variation; offline export |
| [build123d](https://github.com/build123d/build123d) | Apache-2.0, Python BREP/OCCT | Kompakta konstruktionsrecept för visuella föremål |
| [Cookiecutter](https://github.com/cookiecutter/cookiecutter) | BSD-3-Clause, etablerat mallverktyg | Förslag till standardiserat generatorpaket och teststruktur |
| [pluggy](https://github.com/pytest-dev/pluggy) | MIT, mogen hook-manager | Förebild för registry; importerad native plugin är betrodd kod, inte en sandbox |
| [Hypothesis](https://github.com/HypothesisWorks/hypothesis) | MPL-2.0, etablerade property-based tester | Pröva många parametrar/seeds utan manuella testfall |
| [Extism](https://github.com/extism/extism) | BSD-3-Clause, WASM-pluginramverk | Experimentellt alternativ för avgränsade beräkningsgeneratorer |
| [Wasmtime](https://github.com/bytecodealliance/wasmtime) | Apache-2.0 med LLVM-exceptions, etablerad WASM-runtime | Komponenter med uttryckliga capability-gränser |
| [in-toto attestations](https://github.com/in-toto/attestation) | Dokumenterad byggproveniensstandard; granska specifik implementation | Inspiration för verifierad byggkedja |
| [Khronos glTF Validator](https://github.com/KhronosGroup/glTF-Validator) | Apache-2.0, etablerat | Maskinell kvalitetsgrind för exporterade meshes |

[WASI introduktion](https://github.com/bytecodealliance/wasi.dev/blob/main/docs/introduction.md) beskriver explicit tilldelade resurser i stället för att program automatiskt får all värdens åtkomst. [Extisms manifest](https://extism.org/docs/concepts/manifest/) har bland annat minnesgränser, fil-/nätverksbehörigheter och modulintegritet. Det är bra för en liten beräkningsgenerator. Sandbox är dock inte samma sak som garanterad säkerhet; hostfunktioner, beroendeversioner och resursbegränsning måste granskas, och farligt native-innehåll ska inte exponeras.

### Så får vi en växande förmågefamilj, utan instabilitet

- Generatorns API är smalt och har versionsnummer. Major = förändrat kontrakt; minor = utvidgning; patch = fix inom kontrakt. Även patchar ska få exakt låst byggrevision.
- Kör t.ex. 100 testseeds och giltiga parameterkombinationer per familj: exporterad geometri och metadata inom definierade gränser, inga saknade ID:n, inga crashes.
- Rendera automatiska avbildningar över en testmatris (olika stilpresets, storlekar, material). Jämför framför, snett, bakifrån och ikon-/spriteformat.
- En känd godkänd variant ska inte ändras när nästa familjeversion introduceras. Kontrollera återladdning av tidigare world-lock.
- Bygg om den nya förmågan för en separat testversion; efter godkännande blir den tillgänglig för fler spel. Rollback sker via tidigare versionslås.

**Egenutvecklingen är inte en ny CAD-motor:** den är CapabilityRequest, katalogmatchning, säker bygggräns, formatadapter, testgrind och promotion. Det finns ingen färdig universell komponent som binder ihop hela detta förlopp åt WorldScript.

# 2. Visuell QA – när AI:n tittar på sin egen virtuella värld

## 2.1 En renderad bild är ett nytt testartefaktformat

Det räcker inte att generatorn producerar giltig GLB. En stol kan ha rätt syntax men se ut som ett bord, eller ett rum kan ha korrekt geometri och ändå kännas alldeles för modernt. Vi behöver två sorters test:

| Objektivt kodtest | Visuellt granskningsförslag |
|---|---|
| Finns rätt antal deklarerade föremål? | Stämmer upplevelsen med avsedd stil? |
| Är geometri och bounds giltiga? | Är proportionerna trovärdiga? |
| Är möbeln förankrad i definierad yta? | Ser modellen naturlig ut? |
| Är referenser och material-ID:n giltiga? | Ser metall ut som metall och betong som betong? |
| Är bildfilen giltig, inte tom eller svart? | Är ljus, färg och komposition bra? |
| Håller cache, minne och frametime budget? | Är repetitiva mönster uppenbara? |

Vanlig kod kan kontrollera världens deklarerade mått, tillåtna affordanser, referenser, virtuella föremål som inte sitter på avsedda ytor, och oavsiktlig överlappning enligt definierade kollisions- och undantagsregler. AABB är ett snabbt första test, inte en garanti om verklig mesh-överlappning. En korrekt modellerad hylla ska kunna innehålla böcker och en stol ska tillåta en sittande virtuell figur. Undantag måste uttryckas i testkontraktet.

En bilderbaserad kontroll kan flagga "rummet är för ljust", "stolen ser för stor ut" eller "många identiska fläckar". Den ska inte ensam godkänna en objektiv egenskap. Allt detta avser bilder från vår virtuella spelrendering, inte någon fysisk kamerabildanalys.

## 2.2 Automatiska kontaktkartor och visuella regressionstester

[Godots viewportguide](https://docs.godotengine.org/en/stable/tutorials/rendering/viewports.html) och [SubViewport](https://docs.godotengine.org/en/stable/classes/class_subviewport.html) gör det möjligt att rendera separat från spelarens kamera. En riktig grafiksession eller kompatibel offscreen-rendering krävs för visuella tester; dummy-headless-läge demonstrerar inte en GPU-renderad bild.

Skapa per godkänd prefabrecept ett "visual fixture":

- Kända virtuella kameraposer (översikt, front, sida, detalj), upplösning, renderer, ljusprofil och generatorseed.
- Neutral bakgrund och bild-ID, materialmanifest och deklarerade mått.
- Förhandskarta med flera vyer för mänsklig jämförelse. För en VLM: separata bilder där detaljer inte försvinner i en liten mosaik.
- Baselinebilder för regression, inte en enda "sanning" om hur varje utgåva måste se ut.

När en ny revision byggs körs exakt samma fixtures. Ett versionssatt paket består av godkänd artefakt, bilder, maskinella mätningar och granskningsresultat. Om en ny renderer ändrar antialiasing och ljus måste baseline omvärderas; jämför inte okritiskt pixel för pixel mellan olika motorversioner.

## 2.3 En liten visuell AI som kritiker

Lokala kandidater:

| Projekt | Licens/status | Rekommendation på GTX 1070 |
|---|---|---|
| [SmolVLM2-256M](https://huggingface.co/HuggingFaceTB/SmolVLM2-256M-Video-Instruct) | Apache-2.0 modellkort; mycket liten, engelskspråkig | CPU-först, grov checklist; svensk UI kan översättas separat |
| [Qwen2.5-VL-3B GGUF](https://huggingface.co/ggml-org/Qwen2.5-VL-3B-Instruct-GGUF) | Apache-2.0 enligt modellkort, kvantiserad 3B | Starkare jämförelsekandidat; separat visuellt projektor-/runtime-minne |
| [llama.cpp multimodal](https://github.com/ggml-org/llama.cpp/blob/master/docs/multimodal.md) | MIT kod; dokumenterad multimodal väg | Lås den kompatibla CPU/GPU-backenden |
| [OpenAI CLIP](https://github.com/openai/CLIP) | MIT kod, etablerad forskningsreferens | Grov stil-/textlikhet, inte objekträkning |
| [LPIPS](https://github.com/richzhang/PerceptualSimilarity) | BSD-2-Clause, forskningsmått | Perceptuell bildregression, inte skönhetsbetyg |
| [GUT](https://github.com/bitwes/Gut) / [gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) | Godot-testverktyg; GUT MIT, kontrollera gdUnit4-version/licens | Automatisera objektiva kriterier |

Whisper används för tal, inte denna bildgranskning. För den visuella modellen ska en 8 GB-maskin inte belastas med stor spelrendering och stor VLM samtidigt. Börja med CPU eller ett sekventiellt GPU-jobb: rendera kontrollbilderna, frigör den tunga delen av renderingsjobbet, analysera vald bildstorlek och låt spelet fortsätta med den senast godkända versionen. Ingen faktisk modellbenchmark har gjorts här.

### Exempel: "Det ser för modernt ut"

En granskare visas samma virtuella industrirum i flera vyer samt stilkrav: äldre industri, matt patina, slitna ytor, mindre moderna färger. Modellen får svara med en föreslagen, strukturerad förbättring:

- Bild-ID och observerad detalj.
- Vilket stilkriterium som verkar avvika.
- Föreslagen ändring bland befintliga godkända material- och ljusprofiler.
- Osäkerhet och om mänsklig granskning krävs.

Inte "gör bättre" som fritt exekverbart script. Det här kan bli en utmärkt intern arbetsprocess: AI sprider eller förbättrar drag som användaren kan se, medan kodtest avgör om resultatet fortfarande är tekniskt giltigt.

### Testa kritikern som vilken modell som helst

Skapa 20–50 neutrala virtuella scenes med fördefinierade synliga fel (svart render, trasig materialreferens, oläslig komposition, avsiktligt fel proportion, för modern stil, oavsiktlig visuell överlappning). Dela upp utvärderingen i objektiva fel och subjektiv preferens. Mät precision/recall på definierade visuella fel samt blind mänsklig preferensbedömning mellan före/efter. Lägg undan testseeds och bilder som inte används för justering.

En iterativ förbättring får ha ett fast budgettak, exempelvis ett förslag och högst ett omförsök innan mänskligt beslut. Annars kan generator och kritiker optimera en dålig egen poängfunktion, förbruka AI-kvoter och göra bilder som är "godkända" av modellen men ser sämre ut för oss.

# 3. Naturligt språk som spelprogrammering

## 3.1 Ett generellt spelspråk är inte samma sak som en generell kodmodell

För WorldScript är det mer användbart med en begränsad, vältestad virtuell spelregelmodell än att varje värld kan köra godtycklig programmering. En LLM ska kunna författa data som konverteras till en strikt regel-IR (intermediärrepresentation).

[Video Game Description Language, py-VGDL 2](https://github.com/rubenvereecken/py-vgdl) (BSD-3-Clause) och [GVGAI](https://github.com/EssexUniversityMCTS/gvgai) (forskningsramverk) visar hur spel kan beskrivas i termer av entiteter, interaktioner, avslutningsvillkor och kartrepresentation. Detta är inte nödvändigtvis kod att använda direkt i Godot, men det är stark evidens för idén om en deklarativ regelmotor.

[GDevelop](https://github.com/4ian/GDevelop) är en konkret produkt med events, conditions och actions, baserad på öppen kod där kärnmotor/IDE/extensiondelar är MIT enligt [licensfilen](https://github.com/4ian/GDevelop/blob/master/LICENSE.md). Varumärken och eventuella hostade funktioner har egna villkor. Det är en mycket relevant förebild för en visuell redigerare. Jämför dess modell med Yumes experimentella JSON-interpreter från föregående rapport, inte hela deras motorstackar.

## 3.2 Event–Condition–Action + Statecharts

Använd:
- **Event:** någonting inträffar i den virtuella spelvärlden (start, klick/markering, pussel löst, dialog klar, timer, nytt rum).
- **Condition:** en begränsad predikatstruktur över typade värden, entitetens egenskaper och tillstånd.
- **Action:** en tillåten effekt som t.ex. ändrar poäng, uppdaterar flagga, placerar en godkänd virtuell prefab, spelar upp ett ljud eller går till nästa tillstånd.
- **Statechart:** tydliga tillstånd (Ready, Running, Paused, Finished) med giltiga övergångar.

LLM:n får skapa en regeldefinition genom samma formulär/IR som en användare kan använda. Den behöver inte skriva en enda ny rad produktionskod.

### Konceptuellt exempel: färgglatt tivolispel

Ett helt virtuellt 2D-spel för mus/handkontroll: färgade ballonger rör sig över skärmen. Välj en röd för 5 poäng, blå för 10. En match varar 120 sekunder och tempot ökas var 30:e sekund.

```yaml
schema: worldscript.rules.v1
game: carnival_colors
states: [ready, running, paused, finished]
variables:
  score: {type: int, default: 0}
  duration_s: {type: duration, default: 120}
  movement_speed: {type: scalar, default: 1.0}
entities:
  - prefab: balloon.color_variant
    variants: [red, blue]
rules:
  - on: game.start
    from: ready
    do:
      - set_state: running
      - start_timer: match
      - start_timer: pace
  - on: ui.select_entity
    when:
      all:
        - state: running
        - entity_kind: balloon
        - entity_active: true
    do:
      - award_by_property: {property: color, values: {red: 5, blue: 10}}
      - deactivate_selected: true
      - play_audio: sfx.ui_pop
  - on: timer.interval
    when:
      all:
        - state: running
        - timer: pace
    do:
      - increase_presentation_speed_step: true
  - on: timer.expired
    when: {timer: match, state: running}
    do:
      - set_state: finished
      - show_result: score
timers:
  match: {seconds: 120, repeat: false, pause_with_game: true}
  pace: {seconds: 30, repeat: true, pause_with_game: true}
```

Det här är illustrativ neutral UI-/matchlogik, inte verklig kod eller en färdig produktspecifikation. Motorn måste definiera om temponivån vid exakt 120 sekunder ska ignoreras (ja, matchslut har företräde), pausregler, hur inaktiva objekt hanteras och maximal virtuell objektmängd. Det är samma frågor oavsett om människan eller AI författar reglerna.

## 3.3 Hur mycket kan uttryckas med en liten DSL?

Det går att kombinera samma fundamentala verb i många typer av virtuella spel:

| Speltyp | Nya data, inte ny kod |
|---|---|
| Färg-/minnesspel | Egenskaper, matchningar, poäng, timer |
| Skattjakt | Rumsgraf, inventarier, flaggor, mål |
| Pusselrum | Virtuella knappar, tillstånd, villkor, upplåsning |
| Dialogäventyr | Storylets, val, relationer, händelser |
| Bygg-/dekorationsspel | Budget, prefabplacering, materialval och mål |
| Turbaserat brädspel | Aktörstillstånd, turregler, rutnät, poäng |

Bygg först 5–10 olika små spel och registrera vilken generell förmåga som faktiskt saknas. Om flera spel behöver samma nyttiga effektverb, lägg till det genom Capability Factory. Annars uttryck det genom redan befintliga regler.

En regelmotor är inte allmän programmering. Vi väljer medvetet att inte ha eval, godtyckliga funktioner, shellåtkomst, filesystemaccess, obundna loopar eller oförutsägbara eventkedjor i innehålls-IR. Det ger en kompromiss: vissa nya mekaniker kräver ett separat motorarbete men de vanligaste spelen blir enkla att författa.

## 3.4 Bibliotek och standarder

| Projekt | Licens/mognad | Användning |
|---|---|---|
| [py-VGDL 2](https://github.com/rubenvereecken/py-vgdl) | BSD-3-Clause, forskningsdemo | Regel-/spriteformat, inspirera IR |
| [GVGAI](https://github.com/EssexUniversityMCTS/gvgai) | Akademiskt Java-ramverk; kontrollera aktuell licens | Referens för regelgeneralisering |
| [GDevelop](https://github.com/4ian/GDevelop) | MIT för angivna kodkomponenter, etablerat | ECA och användarvänlig visuell programmering |
| [JsonLogic](https://github.com/jwadhams/json-logic-js) | MIT, referensimplementation | Serialiserbara begränsade predikat |
| [Godot StateCharts](https://github.com/derkork/godot-statecharts) | MIT, Godot 4 | Tillstånd, transition och guards |
| [SCXML](https://www.w3.org/TR/scxml/) | W3C-standard | Semantisk referens, full XML-runtime inte nödvändig |
| [Blockly](https://github.com/RaspberryPiFoundation/blockly) | Apache-2.0, etablerad | Blockeditor som genererar WorldScript IR, inte fri JS |
| [Godot Orchestrator](https://github.com/CraterCrash/godot-orchestrator) | Apache-2.0, versionsberoende visuell kodeditor | Betrodda skapare; inte oprivilegierad runtime |
| [Yume](https://github.com/kamwoh/yume) | MIT, pre-1.0 | Referens för ett litet fast regellager |

### Korrekthet och användarupplevelse

Textfält, YAML/JSON, enkla dialoger och eventuell blockeditor ska alla skapa exakt samma abstrakta syntaxträd. Det gör att användaren kan visa eller korrigera AI:ns spelregler utan att kunna GDScript. Validatorn kontrollerar schema, typ, okända referenser, tillåtna verb, nåbara tillstånd, konflikter, deterministisk ordning, tids-/entitetsbudget och eventcykler. En regeltransaktion ska inte genomföras till hälften.

Mät 30 virtuella matchningar med förväntat resultat, paus/återuppta, dubbelklick, exakt matchslut och återladdning av regeldata. Kör samma fixtures från tre authoringvägar (manuell IR, blockeditor, naturligt språk) och kontrollera att den giltiga slut-IR:n är semantiskt likadan.

**Motorbehov som ska utvecklas själva:** ett litet typat effektregister och en interpreter med testbar determinism. Börja inte med ett nytt komplett språk med generell exekvering.

# 4. Dynamiskt ljud och virtuell akustik

## 4.1 Ljudscenen bör genereras ur samma världsdata som bilden

En virtuell tom hall, en mjukt möblerad salong och en öppen trädgård låter olika. Det behöver inte innebära en dyr ljudfysikmodell för varje rum.

### Fyra nivåer där alla fungerar utan språkmodell

1. **SoundRecipe** väljer samplepool eller proceduralt ljudrecept baserat på material-ID, virtuell händelsetyp och stämning.
2. **Ambience Director** väljer loopar och variationer för t.ex. regn, fläktar, maskinbrum i en fiktiv hall, vatten och fåglar efter världens tillstånd.
3. **Acoustic zones** väljer bussen/reverbprofilen utifrån rumsstorlek som grov kategori, inomhus/utomhus och mjuka/hårda virtuella ytor. Dörrars virtuella tillstånd kan ändra hur tydlig musik eller dialog upplevs från intilliggande rum.
4. **Music Director** väljer författade musikloopar/lager vid neutrala händelser (utforskning, dialog, pussel löst, vila) och övergår utan att behöva generera ny musik varje gång.

Ett ljudrecept kan beskriva en repeterbar ljudfamilj:

```yaml
id: sound.wood.cabinet_open
event: object.open
material_tag: wood
source:
  kind: sample_pool
  ref: audio.wood_creaks
variant_seed: inherited
spatial: object
bus: props
room_profile: inherit
cache: reuse
```

För homogent material kan samma ljudfamilj kombineras med olika virtuella objekt: ett skåp knarrar, en trästol flyttas, ett bord får fotstegsljud i en närliggande scen. I första hand väljer vi licensgranskade samples och begränsade pitch-/volymvariationer, inte konstant AI-ljudgenerering.

## 4.2 Vad finns färdigt i Godot?

- [AudioStreamPlayer3D](https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer3d.html): normal spatial ljudplacering för virtuella objekt och karaktärer.
- [AudioServer](https://docs.godotengine.org/en/stable/classes/class_audioserver.html): ljudbussar, effekter, speaker mode. Kan detektera olika kanalprofiler.
- [Area3D](https://docs.godotengine.org/en/stable/classes/class_area3d.html): akustiska zoner och bussval; använd profilkategorier och övergång.
- [AudioEffectLowPassFilter](https://docs.godotengine.org/en/stable/classes/class_audioeffectlowpassfilter.html) och reverb: prisvärd optisk/ljudlig approximation av exempelvis virtuell bakgrundsmusik bakom stängd dörr.
- [AudioStreamRandomizer](https://docs.godotengine.org/en/stable/classes/class_audiostreamrandomizer.html): samplevariationer utan ny AI.
- [AudioStreamInteractive](https://docs.godotengine.org/en/stable/classes/class_audiostreaminteractive.html): musikklipp, transitioner och beatmöjligheter.
- [AudioStreamSynchronized](https://docs.godotengine.org/en/stable/classes/class_audiostreamsynchronized.html): parallella lager för adaptiv musik.
- [AudioStreamGenerator](https://docs.godotengine.org/en/stable/classes/class_audiostreamgenerator.html): enkel proceduralt genererad PCM; man måste hantera buffertar och undvika att dyr skriptgenerering hackar. Förgenerera hellre vanliga ljud.

### Avancerad geometrisk virtuell akustik

Ny konkret kandidat sedan tidigare rapport: [Nexus Resonance](https://github.com/undomick/godot-nexus-resonance) (MIT wrapper, Steam Audio Apache-2.0) är ett Godot 4.6+-projekt. [Godot Asset Store](https://store.godotengine.org/asset/movec/nexus-resonance/) beskriver geometriskt baserad ocklusion, transmission, reflektioner och rumsklang. En issuer har publicerat version 1.0. Linuxkompilering finns dokumenterad, men faktisk binär/ABI och 5.1-routing på Jimmy's dator är ej testad.

Det är intressant eftersom det minskar behovet av ett helt eget avancerat virtuellt akustiksystem. Men Godots enklare buss-/zonmodell bör vara MVP-bas. Testa Nexus i en fristående scen med tyst musik på andra sidan en virtuell dörr, rumsklang och NPC-dialog. Om kvalitetsskillnaden är viktig och CPU-budgeten tillåter det kan plugin bli en tillvalskvalitetsprofil. Äldre Godot Steam Audio-wrappers (t.ex. [stechyo](https://github.com/stechyo/godot-steam-audio)) är arkiverade och inte nya huvudberoenden.

## 4.3 Procedurala ljudverktyg och AI-ljud

| Projekt | Licens/status | Användning |
|---|---|---|
| [rfxgen](https://github.com/raysan5/rfxgen) | Zlib, litet etablerat verktyg | Små syntetiska 2D- och UI-ljud, export |
| [Faust](https://github.com/grame-cncm/faust) | Mogen DSP-kompilator, licenser varierar per komponent; granska outputvillkor | Funktionella ljudrecept och separat DSP-worker |
| [Nexus Resonance](https://github.com/undomick/godot-nexus-resonance) | MIT wrapper, ungt Godot 4.6+-addon | Experiment med virtuell geometrisk akustik |
| [Steam Audio](https://github.com/ValveSoftware/steam-audio) | Apache-2.0, etablerat SDK | Akustik/filtrering, kontrollera lämplig wrapper |
| [AudioCraft](https://github.com/facebookresearch/audiocraft) | MIT kod; MusicGen-vikter CC-BY-NC-4.0 | Valfri offlineforskningsmodell; inte standard för kommersiella outputs |
| [PipeWire](https://pipewire.pages.freedesktop.org/pipewire/page_man_pipewire-pulse_1.html) | Etablerad Linux-ljudinfrastruktur | Faktisk outputprofil på Ubuntu |

Ett särskilt intressant Everything-is-Code-fynd är [Shipwright Audio](https://github.com/dinger086/shipwright-audio), MIT, ett ungt Python 3.10–3.12-verktyg med kodbaserad ljudsyntes, seed, stems och export till WAV/OGG m.fl. Det kan passa den separata offline-workern efter test. Kör förgodkända syntesfunktioner från validerade recept, inte godtycklig genererad Python. [Fausts communitydokumentation](https://faust.grame.fr/community/powered-by-faust/) nämner faust2godot för Godot-projekt på bl.a. Linux. [Pure Data](https://github.com/pure-data/pure-data) och [libpd](https://github.com/libpd/libpd), BSD-typlicenser, är också mogna alternativ för lokal DSP; [godot-pd](https://github.com/fediazc/godot-pd) (MIT, dokumenterat för Godot 4.3) kräver separat ABI-test. [Stable Audio Tools](https://github.com/Stability-AI/stable-audio-tools) har MIT-kod men [Stable Audio Open 1.0-vikter](https://huggingface.co/stabilityai/stable-audio-open-1.0) har separata villkor. Ingen av de neurala modellerna krävs i basen.

MusicGen [dokumentation](https://github.com/facebookresearch/audiocraft/blob/main/docs/MUSICGEN.md) anger runt 16 GB GPU-minne för medium-nivån. Realistiskt på GTX 1070? Inte som samtidigt spelberoende. Avgränsade mindre modeller kan studeras separat med licens- och kompatibilitetsprov. En lokal syntes, fria samples och tidigare bakade musiklager räcker långt för WorldScript.

### Surround på Ubuntu

Godots motor kan be om relevant speaker mode (stereo och flerkanalsalternativ), men det är Ubuntu:s faktiskt exponerade ljudprofil och anslutningar som bestämmer vilka kanaler som kommer ut. HRTF/binaural är avsedd för stereo hörlurar och är inte automatiskt verklig 5.1. Första verifiering bör vara en fristående normal ljudtestscen med ett ord eller enkel testton per påstådd kanal, där användaren kan bekräfta att rätt högtalare används. Starta alltid med fungerande stereo. Säkerställ kanalriktning och ljudprofil innan vi lovar surround. Ändra inte din befintliga Ubuntu-ljudkonfiguration utan separat beslut.

### Mål för ett ljudexperiment

En virtuell korridor och två rum med olika atmosfär, en dörr, ett bord och en fiktiv musikspelare. Samma rum besöks igen med reproducibel ambience-variant. Stäng dörren i den virtuella scenen: författad musik dämpas gradvis. Förflytta normal spelkamera: virtuellt ljud ändrar spatial position. Ett löst pussel ändrar musiklager.

Mät CPU-tid, audio-underruns, subjektiv jämförelse och outputprofil. En trovärdig upplevelse som fungerar utan AI och utan externa licensberoenden vinner över perfekt fysisk akustik som kräver för mycket arbete.

# 5. Oändliga och beständiga världar

## 5.1 Generera topologin först, detaljer efteråt

Vi kan göra världar mycket stora utan att lagra all geometri. Grundprincipen: från ett globalt recept skapas lokala områden deterministiskt när de efterfrågas, och endast betydelsefulla ändringar plus godkända artefakter sparas. Man måste dock veta vad som är omgenererbart och vad som inte är det.

Här är en hierarki som skiljer rumspussel och generiska byggnader från stora naturmiljöer:

- **World/region:** övergripande förbindelser, tematik och världens logiska områden.
- **Room graph/chunk:** stabilt område-ID och tillåtna anslutningar till angränsande områden.
- **Content recipe:** rumstyp, mått i normaliserade enheter, materialprofil och dekorationsfamiljer.
- **Visual compile:** geometri, ljud- och render-cache.
- **Persisted delta:** objekt som flyttats, tagits bort eller lagts till samt regler, inventarier och dialoghistorik.

Wave Function Collapse är mycket bra på att välja lokalt kompatibla mönster. Det betyder inte att ett stort spel blir sammanhängande. Global rumsgraf med logisk syftesstruktur ska finnas före lokal WFC/dekorationsvariation.

### Vad finns redan?

| Projekt | Licens/status | Nytta |
|---|---|---|
| [Edgar-DotNet](https://github.com/OndrejNepozitek/Edgar-DotNet) | MIT, C# graph/layout-generator | Rumsgraf → spatial layout |
| [Edgar.Godot](https://github.com/RickyYCheng/Edgar.Godot) | MPL-2.0, nyare addon | Godot/Tiled och grafdefinitioner; verifiera kärnversion |
| [Dungeon Crawler 3D](https://github.com/p-lorenzo/dungeon-crawler-3d) | MIT, Godot 4-addon | Prefabmoduler med anslutningar i generiska virtuella miljöer |
| [WaveFunctionCollapse](https://github.com/mxgmn/WaveFunctionCollapse) | MIT, referensimplementation | Lokal procedurvariation |
| [DeBroglie](https://github.com/BorisTheBrave/DeBroglie) | MIT, C#, icke-lokala constraints | Krävs när lokal WFC inte räcker |
| [Godot FastNoiseLite](https://docs.godotengine.org/en/stable/classes/class_fastnoiselite.html) | Inbyggt MIT-motorstöd | Brusfält och naturvariation |
| [Terrain3D](https://github.com/TokisanGames/Terrain3D) | MIT, GDExtension | Stora höjdmappar och presentation |
| [Godot Voxel Tools](https://github.com/Zylann/godot_voxel) | MIT, etablerad Godot 4-extension/modul | Verkligt exempel på streaming och persistens för voxelterräng |

Särskilt viktigt nytt källfynd: [Voxel Tools stream-dokumentation](https://voxel-tools.readthedocs.io/en/latest/streams/) beskriver regionfiler/SQLite, trådad laddning och modifierade block. [Instancing-dokumentationen](https://voxel-tools.readthedocs.io/en/latest/instancing/) beskriver också sparande av ändrade instanser med kompatibel stream. Studera dessa som arkitekturprincip. Ett vanligt rumssystem behöver inte bli voxelbaserat enbart för att vi lånar idén om chunkströmning.

## 5.2 Hierarki av seeds och stabila gränser

Världsgeneratorn måste ge samma logiska område oavsett om användaren närmar sig från vänster eller höger. Låt det globala fröet, generatorversionen, chunkkoordinaten och delsystemets namn vara dokumenterad indata till en stabil härledning av ett separat områdesfrö. En gemensam gräns mellan två neutrala rumsområden har ett kanoniskt edge-ID, så att båda generatorerna ser samma avsedda anslutning.

Skapa materialvariation, möbler och naturvariation med separata seeds så att tillägg av en dekorationskategori inte förändrar alla tidigare slumpvärden. [Godots RandomNumberGenerator](https://docs.godotengine.org/en/stable/classes/class_randomnumbergenerator.html) varnar om att den underliggande PRNG-algoritmen är en implementationsdetalj. Lås därför en egen verifierbar algoritm/revision eller spara det kompilerade grundresultatet. Det här är mer robust än löfte om bitidentisk extern GPU- eller fysiksimulering.

[Godots dokumentation för stora koordinater](https://docs.godotengine.org/en/stable/tutorials/physics/large_world_coordinates.html) förklarar hur flyttal tappar precision långt från origo. För WorldScript räcker globala heltalsbaserade chunkkoordinater + lokala koordinater nära origo i aktiv virtuell region. Det är enklare än att direkt bygga hela Godot i dubbelprecision.

## 5.3 Beständiga förändringar: spara inte världen som en livestream

Lagringsförslag (koncept):

```text
WorldSave
  world.lock.json           # schema, seeds, generatorversioner, katalogversioner
  regions.db
    region/chunk ID
    base_recipe_hash
    revision
    entity_delta
    story/state event
  immutable_assets/
    hashed_approved_artifacts
  snapshots/
    compact_active_state
```

En genererad stol i ett virtuellt läsrum har ett stabilt ID. Om användaren flyttar den, spara en delta som överskriver positionen. Om stolen tas bort, spara explicit tombstone; annars skulle generatorn sätta tillbaka den vid återbesök. Om ett nytt objekt läggs till sparas dess ID och refererade revision. Tillstånd som stängda dörrar, lösta pussel och slutförda dialoger är data, inte visuella tillgångar.

En rumsbeskrivning som kommer från AI ska lagras när den godkänts. Det går inte att återställa det ursprungliga rummet genom ett nytt språkmodellsanrop som kanske levererar annan text och annan stil. Artefaktcache är en optimering; godkända saves och kanoniska recept har annan varaktighet. Staging och gamla derivat får rensas, inte sparade världars enda tillgångskopia.

Spara en basrevision plus sparsamma förändringar; komprimera långa händelseloggar till checkpoints med definierad semantik, utan att förlora viktiga beslut eller ändra världen. SQLite-transaktioner eller atomiskt filbyte skyddar mot halvskrivna tillstånd.

## 5.4 Chunk-livscykel och bakgrundsjobb

```mermaid
flowchart LR
    A["Requested"] --> B["Generated"]
    B --> C["Validated"]
    C --> D["Ready"]
    D --> E["Active"]
    E --> F["Dirty"]
    F --> G["Saved"]
    G --> H["Evicted"]
    H --> A
    B --> I["Cancelled / stale"]
    C --> I
```

Börja med få aktiva rum och ett begränsat antal förberedda grannar. Prioritera behovet av nästa virtuella område framför långvarig valfri assetbakning. Ett jobb som skapats mot en gammal world revision ska avvisas även om det blev färdigt senare. En ändrad chunk får inte evicteras förrän dess sparning är bekräftad. Vid avbrott finns en färdig fallback eller den gamla regionen kvar.

**Acceptanstest:** 100 chunkkoordinater i olika begäransordning, överensstämmande logiska hashvärden och anslutningar. Flytta eller ta bort ett antal neutrala rekvisitaobjekt, avlasta dem och återbesök: exakt tidigare tillstånd återfinns. Simulera skrivavbrott före/efter commit, stale job-resultat, offlinekörning och versionsmigration. Inga nya AI-anrop ska krävas för ett vanligt återbesök.

En verkligt "oändlig" värld kan naturligtvis inte existera i RAM; den logiska generatorns område kan vara stort medan aktiva resurser är ändliga. Målet är ett övertygande och beständigt virtuellt spel, inte oändlig samtidig rendering.

# 6. Automatisk prestandaanpassning – Performance Governor

Detta är en ny komponent som är viktigare än att välja dyr ny hårdvara. Den måste reagera på verklig mätning, vara stabil och aldrig ändra ett sparat spels regler bara för att grafikprofilen sänks.

Din verifierade historiska dator är i5-6600K (4c/4t), GTX 1070 (8 GB Pascal), 32 GB RAM, 128 GB system-SSD + 500 GB data-SSD, 1024×768 projektor. Ingen liveprofilering har genomförts i denna rapport.

## 6.1 Godotfunktioner som redan finns

| Funktion | Källa | Kommentar |
|---|---|---|
| Dynamisk 3D-upplösning | [Viewport scaling](https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html) | 2D-upplösning är separat. Bilinear bredast; FSR-varianter har renderarkrav och kostnad. |
| Mesh-LOD-bias | [Viewport](https://docs.godotengine.org/en/stable/classes/class_viewport.html) | Fungerar bara när LOD-varianter finns |
| Visibilitetsintervall/HLOD | [Godot HLOD](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html) | Fjärrvarianter och visningsgränser |
| Render CPU/GPU-tid | [RenderingServer](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html) | Per viewport; CPU-renderingstid exkluderar andra subsystem |
| FPS, draw calls, noder, minne | [Performance](https://docs.godotengine.org/en/stable/classes/class_performance.html) | Vissa mätvärden debug/rendererberoende |
| Bakgrundsresurser | [Background loading](https://docs.godotengine.org/en/stable/tutorials/io/background_loading.html) | Hämta ut färdigt resultat först, annars kan main blockeras |
| Worker-trådar | [WorkerThreadPool](https://docs.godotengine.org/en/stable/classes/class_workerthreadpool.html) | För tillåtna rena CPU-funktioner; aktiv scen trådosäker |

Godots mätvärden måste kombineras med OS/GPU-nivåns telemetri. [NVIDIA nvidia-smi](https://docs.nvidia.com/deploy/nvidia-smi/index.html) och [NVML](https://docs.nvidia.com/deploy/nvml-api/index.html) kan ge GPU/VRAM, utnyttjande och klockor, men GeForce exponerar inte varje metric. N/A får aldrig tolkas som noll. [psutil](https://github.com/giampaolo/psutil) (BSD-3-Clause) och [gpustat](https://github.com/wookayin/gpustat) (MIT) är relevanta lättviktsverktyg. Mät verklig Linux-RSS/CPU/disk-IO och tillgängligt minne för den fristående spelprocessen; Godots debugminne är inte total maskinens minne.

## 6.2 Quality governor: välj rätt åtgärd för rätt flaskhals

En stabil automatisk policy behöver hysteres:

| Symptom i den virtuella runtime | Första åtgärd |
|---|---|
| GPU håller inte bildtid | Lägre 3D-renderupplösning ett steg, enklare visuella effekter |
| CPU håller inte bildtid | Minskad visuell uppdateringstakt för fjärrobjekt och färre samtidiga bakgrundsjobb |
| VRAM-marginal liten | Avstå nytt GPU-genereringsjobb, välj mindre visuella tillgångar/LOD |
| Disk eller RAM pressas | Pausa valfria jobb, avlasta oanvänd derivatcache |
| Nästa område blir försenat | Använd redan godkänt område, prioritera uppbyggnad av nästa neutrala region |

Vid mål 60 FPS är bildbudget cirka 16,7 ms, vid 30 FPS 33,3 ms. Förslaget är att sänka en kvalitetströskel först efter ihållande belastning, t.ex. 2–3 sekunder, och höja först efter stabil marginal 10–20 sekunder. Detta är inte uppmätta optimala trösklar. Hysteres/cooldown hindrar fladdrande detaljnivåer och olustig upplösningspumpning.

Exempel på upplösningssteg: 1,0 → 0,875 → 0,75. Vid 0,75 i båda axlarna går pixelantalet till cirka 56 procent av basen, men FPS-vinst är inte garanterad. Om CPU:n är flaskhalsen hjälper det i princip inte att bara sänka pixelantalet.

Välj visuella effekter via godkända kvalitetsprofiler. Optimera genom cache, LOD och GPU-instancing. Förbjud kvalitetspolicyn att förändra logisk rumsgraf, regler, story state eller betydelsefull prefabidentitet. Det är grafiken som får förenklas, inte vad spelet gör.

## 6.3 Resursbudgetar och schemaläggning

Starta konservativt: en separat dyr assetworker, en lokal AI-kö med högst ett anrop åt gången och ingen av dem får tävla om GPU/resurser när spelet ligger över bildbudget. GPU-kö styr nya jobb, men är inte en hård global VRAM-kvot.

Möjliga initiala mät- och planeringshypoteser: 2–3 GB som grafikruntime-budget, minst 1–1,5 GB ledig VRAM-marginal före frivilliga GPU-jobb samt 6 GB RAM-reserv på en 32 GB-värd. Det här är startvärden för ett experiment, inte specifikationer eller uppmätt peak. Om drivrutin eller maskin visar att de är olämpliga ändras de.

Linux [cgroup v2](https://docs.kernel.org/admin-guide/cgroup-v2.html) och [systemd resource control](https://www.freedesktop.org/software/systemd/man/latest/systemd.resource-control.html) kan ge en separat process CPUWeight, CPUQuota, MemoryHigh, MemoryMax och IOWeight där stöd finns. MemoryMax kan leda till OOM och kräver en robust jobbpolicy. Använd separata begränsningar för experimentworkern, inte ändringar i produktionsprocesser eller hela Ubuntu OS. GPU-regler måste koordineras på appnivå. [Ollamas FAQ](https://docs.ollama.com/faq) beskriver kontroller för parallellism, kö, laddade modeller och keep_alive; testa en modell i taget och frigör när den inte används.

Världen prövar billigaste godkända cache-resultat före beställning av kraftig generering. Världspaket, licensmanifest och sparfiler ska skyddas mot cache-GC. Bara verifierat återskapbara derivat får rensas. För systemdisk/datadisk behövs separata kvoter, rapportering av bytes och manuellt godkännande av större förändringar.

### Föreslagna mätvärden

Frame time p50/p95/p99, GPU-/CPU-rendernatur, faktisk CPU/RSS/VRAM high-watermark, antal långa frames, cachehit, jobbväntetid och faktisk byggtid, sena/avbrutna jobb, kvalitetsförändringar per minut. Mät både utan AI och med en separat lokal skapandeuppgift, kall respektive varm cache. Tre likvärdiga körningar per profil är ett rimligt första jämförelseupplägg. Mät i den nya, oberoende virtuella pussel-/utforskningsmiljön.

## 6.4 En framtida andra dator på LAN

Den första versionen ska fungera på en maskin. Men vi kan designa jobbschemat så att en extra betrodd dator senare tar fram bilder, assetbakningar, generiska procedurrecept eller lokal språkmodelloutput.

```mermaid
flowchart LR
  A["Speldator: runtime + Governor"] --> B["Lokal kö + artefaktcache"]
  B --> C["Worker 1: lokalt"]
  B -. "valfritt privat LAN" .-> D["Worker 2: betrodd dator"]
  C --> E["Verifierat byggresultat"]
  D --> E
  E --> B
  B --> A
```

Använd en auktoritativ lokal broker med SQLite-kö och innehållsadresserade filer. Jobmanifest har jobbtags från tillåten lista, schema/seed, inputhashar, versioner, resurskrav, deadline och lease-ID. Workers hämtar godkända datajobb, inte godtycklig nätkod. De skriver till egen scratch. Verifiera resultatmanifest och bytehash, kontrollera även workeridentitet och licens; hash är integritet, inte autenticitet. Autentiserad privat kanal eller TLS/SSH, inga offentliga portar eller kontouppgifter i jobbet. Samma godkända output ska kunna hämtas ur lokal cache när den andra datorn är avstängd.

[SQLite WAL](https://sqlite.org/wal.html) ska ägas lokalt av en brokerprocess, inte vara en gemensam WAL-databas på nätverksfilsystem. Jobb avbryts via revision/lease-policy. En sen gammal worker får aldrig ersätta ny sparad värld.

| Repo | Licens/mognad | Val |
|---|---|---|
| [Huey](https://github.com/coleifer/huey) | MIT, lättviktskö, aktivt dokumenterat | Möjligt val för enmaskinsjobb; undvik opålitlig serialisering |
| [Dask Distributed](https://github.com/dask/distributed) | BSD-3-Clause, etablerad Pythonklusterkomponent | Senare jämförelse om flera betrodda workers behövs |
| [Ray](https://github.com/ray-project/ray) | Apache-2.0, etablerat större compute/ML-system | Överdimensionerat för en extra dator; logiska resurser är inte fysiska kvoter |
| [psutil](https://github.com/giampaolo/psutil), [gpustat](https://github.com/wookayin/gpustat) | BSD-3-Clause respektive MIT | Liten lokal statusinsamling |

Rekommendation: en vanlig kommandokö + SQLite tills mätning motiverar mer. Om nätverket dör, gå tillbaka till lokal cache och färdiga världar. LLM-server, renderare och buildworker ska inte vara beroende av en exakt nätverksdator för spelbarhet.

# 7. Gemensam värld för 2D, 2,5D, 3D, isometriskt och kartvyer

I tidigare rapporter diskuterade vi delad regelrepresentation. Nu går vi ett steg längre: samma logiska värld kan få flera visuella presentationer utan att duplicera sina data.

## 7.1 Skilj logik från fysisk och visuell representation

En värld beskriver stabila entitets-ID, rums-ID, logiska förbindelser, våning/koordinat och semantisk typ. Objekt refererar till samma prefabversion och persona. Quest, inventarier, dialog och eventlogg är gemensamma. Presentationstypen väljer en kompatibel adapter och vilka tillgångar som visas.

| Ordning | PresentationProfile |
|---|---|
| 3D | GLB, Node3D, perspektivkamera |
| 2,5D | 3D-scen med låst/ortografisk kamera eller särskild 2D-representation |
| Isometrisk 2D | Spriteatlas, TileSet, djupsortering/fasta visningsregler |
| Top-down | Spriteatlas och separat 2D-kollision |
| Karta | Symbol, färg, progress och förbindelsegraf |

Använd logiska spelhändelser (exempelvis en bok har samlats in) i stället för att UI-kontraktet beror på en viss dimension. En sprite är visuellt innehåll, inte en 3D-kollisionsform. Kartan härleds ur rumsgrafen, inte ur screenshot.

**Viktigt:** perspektiv, höjdvariation, occlusion och verklig 3D-topologi kan inte alltid översättas förlustfritt till strikt 2D. Fysik i 2D och 3D har olika representationer. En virtuell karta kan återge samma trivia, dialog och logik, men inte garantera samma fysiksimulering över formerna. Begränsa gemensamheten till semantik och de spelregler som är meningsfulla i båda.

## 7.2 Rendera procedurala 3D-objekt till 2D-sprites automatiskt

Detta kräver ingen multimodal AI. Det är en helt automatiserbar assetpipeline.

1. Generera eller ladda godkänd 3D-revision.
2. Sätt upp neutral bakgrund med transparens, ortografisk kamera och fast ljusprofil.
3. Rendera från ett antal riktningar för önskad vy (exempelvis 8 riktningar, separat isometrisk toppvinkel).
4. Framställ animerade bildrutor för fördefinierade neutrala rörelser från samma rigorösa animationsbibliotek.
5. Packa till spriteatlas med animation, riktning, frame rectangle, pivot, skalning, duration och bounds.
6. Kontrollera alfa, kantbeskärning, tydlig silhuett, atlasstorlek och återanvändbar registrering.

Kvalitet: en bra 3D-modell är inte alltid en läsbar sprite i små pixeldimensioner. Tillåt en handgjord eller förenklad variant. Räkna på atlasminne och overdraw; 2D är inte automatiskt gratis om stora mängder texturer laddas.

| Projekt | Licens/status | Roll |
|---|---|---|
| [Godot SubViewport](https://docs.godotengine.org/en/stable/classes/class_subviewport.html) | Native MIT-funktion | Rendera separat virtuell presentation |
| [TileMapLayer](https://docs.godotengine.org/en/stable/classes/class_tilemaplayer.html) och [TileSets](https://docs.godotengine.org/en/stable/tutorials/2d/using_tilesets.html) | Native MIT, aktuella Godot 4-funktioner | Isometriska/top-down tilekartor |
| [Godot-isometriskt exempel](https://github.com/godotengine/godot-demo-projects/tree/master/2d/isometric) | MIT demorepo | Referensimplementation |
| [Sprite Sheet Generator](https://github.com/GameSomeStudio/sprite-sheet-generator) | GPL-3.0, Blender 3.6+ enligt projekt, exakta versioner verifieras | Befintlig automatiserad 3D→2D-pipeline |
| [Blender kommandoradsrendering](https://docs.blender.org/manual/en/latest/advanced/command_line/render.html) | GPL-verktyg, etablerad funktion | Minimal separat bake-worker |
| [Tiled](https://github.com/mapeditor/tiled) | GPL editor, vissa komponenter BSD enligt COPYING | Import/export för 2D-redigering, inte kanoniskt världsformat |

## 7.3 En konkret teknisk demonstration

Bygg ett virtuellt 3-rumspussel med en bok, en konversation och en låst dörr. Samma world.json ska gå att presentera i 3D, isometriskt, 2D-top-down och som enkel kartvy. Spelreglerna ska bevara inventarium, dialogresultat och progression. Den visuella kollisionsrepresentationen får anpassas per dimension. Efter byte till en ny vy kan spelet fortsätta med den tidigare sparfilen.

Bygg sprites i förväg. Vid offline-spel krävs ingen Blender eller AI, bara färdig atlasreferens. Mät frame time, disk/VRAM och bildläsbarhet separat från tiden det tar att framställa modeller och sprites.

Den här demonstrationen är ett bra bevis på att WorldScript är mer än en 3D-editor. Minsta möjliga värld ska redan upplevas som en gemensam uppsättning data som kan leva i flera olika typer av virtuella spel.

# 8. Animationer och virtuella karaktärer – från klipp till semantisk handling

## 8.1 En ny nivå ovanpå gemensam humanoidrigg

I föregående rapport valde vi parametriska karaktärer, gemensamt skelett, ansikte och tal. Nu bör WorldScript utveckla ett lager av semantiska vardagliga handlingar för virtuella karaktärer, till exempel gå, stanna, sitta, läsa, vinka, betrakta ett konstverk, eller ta upp en kopp.

Pipeline:

```mermaid
flowchart TD
  A["Text / dialogval / regelhändelse"] --> B["Typad avsikt"]
  B --> C["Sök kompatibelt animationsklipp"]
  C --> D["AnimationTree / state machine"]
  E["Virtuella prop-ankare"] --> F["IK och blick"]
  D --> F
  F --> G["Renderad figur"]
  H["Godkänd röst och visemes"] --> G
```

AI bestämmer inte ledvinklar per bildruta. Den väljer en tillåten avsikt; animation, blendspace och procedurala korrigeringar sköts av motorn. Stolen kan exempelvis ha en semantisk sittpunkt och koppens virtuella identifierare en enkel interaktionsreferens. Samma handling ska kunna användas på flera kompatibla virtuella modeller och storlekar. Om en kompatibel animation inte finns, välj neutral reservanimation eller författad dialog, inte godtycklig rörelse.

## 8.2 Inverse Kinematics, procedural animation och motion matching

Godot 4.6 dokumenterar inbyggda:
- [IKModifier3D](https://docs.godotengine.org/en/4.6/classes/class_ikmodifier3d.html).
- [SkeletonModifier3D](https://docs.godotengine.org/en/4.6/classes/class_skeletonmodifier3d.html) för modifiering efter animation mixer.
- [LookAtModifier3D](https://docs.godotengine.org/en/4.6/classes/class_lookatmodifier3d.html).
- [AnimationTree](https://docs.godotengine.org/en/4.6/tutorials/animation/animation_tree.html), transitions och blends.
- [Humanoidretargeting](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html), BoneMap och SkeletonProfileHumanoid.

Konventionella animationer är ett mycket bra förstaval på äldre GPU. Procedural animation lägger till korrigeringar för visuellt stabila kontakter och blick. Välj ett fåtal tydliga, harmlösa vardagsrörelser och håll samma visuella regler över alla modeller.

**Motion matching** återanvänder matchande bildrutor ur en rörelsedatabas och optimerar visuellt naturliga övergångar. Det är inte en språkmodell eller nödvändigtvis en GPU-tung generativ modell. Den verkliga kostnaden ligger i täckande data, index, sökning, kontaktkvalitet och validering. Börja med AnimationTree + blendspace + IK, därefter en liten databank om användaren tycker att övergångarna ser mekaniska ut.

| Projekt | Licens/status | Användbarhet |
|---|---|---|
| [Godot motion matching (GuilhermeGSousa)](https://github.com/GuilhermeGSousa/godot-motion-matching) | MIT, GDExtension, dokumenterat Godot 4.4 | Integrerar AnimationTree; verifiera ABI på vald motorversion |
| [ItsAshn motion matching](https://github.com/ItsAshn/godot-motion-matching) | MIT, GDScript Godot 4.7, tidigt experiment | Alternativ utan native extension; projektets prestandatal ej vår mätning |
| [GodotIK](https://github.com/monxa/GodotIK) | MIT, Game addon Godot 4.3+ | Alternativ om native modifierarna inte räcker |
| [ozz-animation](https://github.com/guillaumeblanc/ozz-animation) | MIT, etablerad C++-runtime | Studera eller återanvänd offline; ingen färdig Godot-ersättare |
| [MDM](https://github.com/GuyTevet/motion-diffusion-model) | MIT kod; forskningsmodell | Text-till-rörelse offline; separata rättigheter för data/vikter |
| [MoMask](https://github.com/EricGuo5513/momask-codes) | MIT kod; SIGGRAPH-forskning, CPU-demo rapporterad | Frivilligt offline-test, inte uppmätt på i5/GTX 1070 |
| [HY-Motion 1.0](https://github.com/Tencent-Hunyuan/HY-Motion-1.0) | Separat [communitylicens](https://github.com/Tencent-Hunyuan/HY-Motion-1.0/blob/master/License.txt), GPU-krav 24/26 GB enligt projekt | Avstå på din maskin; licensen har även geografiska begränsningar för bl.a. EU |

En viktig forskningsfälla: MIT-kod är inte automatiskt MIT-dataset eller fria modellvikter. Lägg katalogmetadata för exakt källa och licens, räknat per animationsclip. 


## 8.3 Öppna rörelsedata – läs faktisk distributionslicens

- [Quaternius Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html): CC0 för de angivna tillgångarna, neutral rigg och GLB/FBX. Gratis delmängd, större paket kan kosta.
- [CMU Motion Capture Database](https://mocap.cs.cmu.edu/): villkoren tillåter användning i kommersiella produkter, men förbjuder direkt återförsäljning av rådata eller konverterade data. Källangivelse önskas. Inte identiskt med CC0, och exempelvis fingerrörelserna är inte uppmätta.
- [ACCAD Open Motion Project](https://accad.osu.edu/research/motion-lab/mocap-system-and-data): CC BY 3.0 enligt projektsidan; behåll attribution.
- [LaFAN1](https://github.com/ubisoft/ubisoft-laforge-animation-dataset): data CC BY-NC-ND 4.0, använd som forskningsreferens snarare än fritt distribuerbart spelinnehåll.
- [AMASS](https://amass.is.tue.mpg.de/license.html): begränsat till icke-kommersiell forskning, utbildning eller konst. [HumanML3D](https://github.com/EricGuo5513/HumanML3D) bygger delvis på AMASS; repo-kodens MIT-licens ger inte nya rättigheter till ursprungsdata.

Detta är en anledning att **semantisk animationssökning + konventionella klipp + IK** är bättre än text-to-motion i den första kommersiellt återanvändbara assetkatalogen. Om en ny AI-motionmodell är lovande, framställ klippen offline, kvalitetsgranska dem och spara de licensmässigt tillåtna resultaten. Håll forskningsdataset separat från distribuerbara paket.

Ansiktsanimation: använd de gemensamma blendshapes/visemes och lokal Piper/Rhubarb som rekommenderades i v2. Procedurala blickar, blinkningar, små emotionella variationer och författad samtalsrytm kan räcka långt. En generativ språkmodell får inte vara nödvändig för varje vardaglig gest.

**Acceptanstest:** tre civila virtuella figurer i två neutrala rum delar rigg och animationsbibliotek. De går, sitter och interagerar med vanlig möbelrekvisita, samt talar med blickkontakt. Kontrollera fotsläp, animationers övergångar, visuella kontaktskillnader, kropparnas olika proportioner och textdialogfallback. Mät 1/3/8 synliga NPC:er i 1024×768 med konsekvent kvalitetsprofil. Ingen antagen FPS, alla resultat faktiskt uppmätta.

# 9. Verkliga miljöer som inspiration – recept, inte statisk kopia

## 9.1 Tre olika uppgifter som kräver olika typer av teknik

Jag skulle skilja mellan A, B och C:

| Uppgift | Resultat | Vad uppgiften inte kan lova |
|---|---|---|
| A. Stilreferens | Stilord, färgpalett, materialfamiljer, prop-kategorier | Exakta verkliga dimensioner från en bild |
| B. Rumsbeskrivning | Fiktiv generisk plan/volym och mått som är kända eller godkända | Säker geometrisk rekonstruktion av dold yta |
| C. Geometrisk rekonstruktion | En mesh- eller radiance-representation av synlig, tillåten yta | Att resultatet automatiskt blir ett korrekt redigerbart spelrecept |

Vi vill återskapa **egenskaperna** hos en miljöstil, inte försöka skapa en perfekt kopia av en specifik verklig byggnad. Exempel: en licensierad bild på en neutral fiktiv industrimiljö visar gammalt tegel, metallprofiler, högt tak, smala fönsterrader och dämpad färgpalett. Katalogen bör lagra ett stilpreset som kan generera tre olika helt virtuella miljöer med den känslan. Bevara källreferens, rättigheter och osäkerhet. Undvik verkliga personliga eller säkerhetskänsliga platser, fysisk kameraintegration och privata bilddata.

## 9.2 Vad befintliga verktyg gör

| Projekt | Licens/status | Rekommendation och begränsning |
|---|---|---|
| [SAM2](https://github.com/facebookresearch/sam2) | Apache-2.0 kod/checkpoints med vissa delvillkor; forskning | Segmenteringsmasker för tillåtna generiska referenser, inte automatisk semantik |
| [Depth Anything V2](https://github.com/DepthAnything/Depth-Anything-V2) | Small Apache-2.0, övriga modellvikter har restriktivare villkor | Relativt djup, inte automatiskt metrisk verklig plan |
| [Plan2Scene](https://github.com/3dlg-hcvc/plan2scene) | MIT kod, 2021 forskning | Kombination av plan + fotoreferens till texturerad rumspresentation; dataset separat |
| [HorizonNet](https://github.com/sunset1995/HorizonNet) | MIT, 2019 forskningsprojekt | Panorama → rumslayout; inte godtycklig enkel foto |
| [RoomFormer](https://github.com/ywyue/RoomFormer) | MIT kod, CVPR 2023 | Layout från 3D-scanning, inte universell ritnings-OCR |
| [CubiCasa5k](https://github.com/CubiCasa/CubiCasa5k) | CC BY-NC 4.0 för dataset enligt repo | Planritningsforskning; inte kommersiellt fritt standardunderlag |
| [COLMAP](https://github.com/colmap/colmap) | BSD-3-Clause, etablerad SfM/MVS | Fotogrammetri av lämpliga objekt med flera vyer, CPU-vägar i delar av pipeline |
| [AliceVision](https://github.com/alicevision/AliceVision) / [Meshroom](https://github.com/alicevision/Meshroom) | MPL-2.0 för AliceVision; kontrollera Meshrooms exakta distributionsvillkor | Dokumenterad fotogrammetriverktygslåda, CUDA-version måste testas |
| [Nerfstudio](https://github.com/nerfstudio-project/nerfstudio) | Apache-2.0, forskning/verktyg | NeRF, återgivning av yta/utseende från flera vyer |
| [gsplat](https://github.com/nerfstudio-project/gsplat) | Apache-2.0, forskningsnära CUDA-bibliotek | Gaussian Splatting, inte semantisk rumsmodell |
| [Original 3D Gaussian Splatting](https://github.com/graphdeco-inria/gaussian-splatting) | Forsknings-/icke-kommersiella villkor, separat licens | Dokumenterat GPU-hinder för GTX 1070 |
| [TripoSR](https://github.com/VAST-AI-Research/TripoSR) | MIT, forsknings- och single-image meshprojekt | Valfri assetproduktion av fristående generiskt objekt; ej verifierat Pascal-stöd |
| [Hunyuan3D-2](https://github.com/Tencent-Hunyuan/Hunyuan3D-2) | Särskild communitylicens, varierande modellkrav | Avstå som basberoende; kontrollera territorium/licens och minne |
| [DUSt3R](https://github.com/naver/dust3r) | CC BY-NC-SA 4.0 forskningskod | Forskning om flerbildsgeometri, ej standardimplementation för release |
| [BlenderProc](https://github.com/DLR-RM/BlenderProc) | GPL-3.0, etablerat offlineforskningsverktyg | Skapa egna syntetiska referensbilder med kända mått och metadata |

Samtliga projekt är kandidater, inte verifierad kompatibilitet på Jimmy's dator. Följ modell-, data-, kod- och assetlicenser separat.

## 9.3 Gaussian Splatting och NeRF är inte automatiskt spelvärldar

Båda teknikerna är intressanta för att representera hur en miljö ser ut från olika vyer. Men ett radiance field eller en samling splats är inte automatiskt en namngiven, redigerbar mesh- och prefabstruktur med vanliga material, regler, navigation eller kollisionsformer. Fotorealism i en renderdemo betyder därför inte att man har en generellt modifierbar virtuell värld.

Originalets [3DGS-hårdvarukrav](https://github.com/graphdeco-inria/gaussian-splatting#hardware-requirements) anger compute capability 7.0 eller högre för optimeraren och 24 GB VRAM vid referenskvalitet. GTX 1070 har 6.1 och 8 GB. Det granskade originalflödet ligger alltså utanför dokumenterat stöd; en enklare scen eller annan fork är inte en garanti.

TripoSR anger ungefär 6 GB VRAM för enbildsgenerering av objekt i dokumentationen. Detta säger inte att Pascal stöds eller att modellen ger en spelklar maskinmodell. Hunyuan3D-2 har varianter med olika krav för form och textur, och tyngre pipelines kan överstiga 8 GB. Ingen sådan modell bör vara ett krav för WorldScript. Fotogrammetri kan vara användbar för en separat licensierad, generisk objektasset, men städad mesh, UV, skala, provenance och virtuell användbarhet kräver fortfarande arbete.

## 9.4 En lättviktsprocess för bild → procedurrecept

Vår rekommenderade v1 är mer användbar än att träna en tung scene reconstruction:
1. Använd en godkänd, neutral stilbild eller fiktiv ritning med rättigheter.
2. Extrahera stilord, ungefärliga visuella kategorier och färgpalett som ett förslag. En liten VLM kan hjälpa; användaren korrigerar.
3. Kod och användarens indata definierar kända förhållanden såsom mått och rumsroll. En ensam bild ger inte absolut skala, dolda ytor eller ett bevisat materialvärde. Osäkra fält kan lämnas tomma.
4. Matcha mot godkända visuella material- och formrecept.
5. Skapa ett nytt recept för en *fiktiv, generisk* miljö, inte en kopia av ett verkligt läge. Baka och rendera med samma virtuella QA-kameror som i avsnitt 2.
6. Granska stilen och återanvänd receptet till minst tre visuella varianter helt offline.

En stor fördel: vi kan skapa våra egna referensdataset. Godot eller BlenderProc kan rendera en känd syntetisk värld där mått, material och topologi följer med. Då kan vi testa om en modell faktiskt extraherar rätt stil på ett sätt som går att utvärdera utan att förväxla osäker verklig bildtolkning med facit.

**Mål:** ett godkänt stilrecept används för tre nya generella virtuella miljöer utan nya AI-anrop. Samma identifierade materialfamilj och godkända logiska dimensioner bevaras, variationen syns och stilen bedöms av en människa. Det är återanvändbar kunskap, inte en tung, skör direktkopieringspipeline.

# 10. Uppdaterad WorldScript-arkitektur v3.0

## 10.1 Fullständig komponentmodell

```mermaid
flowchart TD
  U["Text / tal / GUI / block"] --> A["Avsikt och typad regel-/världspatch"]
  A --> V["Validator"]
  C["Capability & prefab registry"] --> V
  V --> P["Godkänd logisk WorldIR"]
  P --> J["Jobbplanerare"]
  J --> W["Asset/sprite/audio workers"]
  W --> Q["Automatisk QA + visuell kritik"]
  Q --> K["Immutabla godkända artefakter"]
  J -->|Saknad förmåga| D["Isolerad Capability Factory"]
  D --> T["Tester och promotion"]
  T --> C
  P --> R["Regelruntime + WorldState"]
  K --> R
  R --> H["2D / 2.5D / 3D / karta"]
  R --> S["Ljud + synkroniserad animation"]
  R --> G["Performance Governor"]
  R --> M["State log, snapshots, chunk persistence"]
  M --> R
  R --> N["Game Director"]
  N --> J
  N --> A
```

Stabila kontrakt och tydliga lager:

1. **WorldIR:** logiska identiteter, världstopologi, regler, receptreferenser, deklarativ data och schema.
2. **Builder/Capability Factory:** registrerade generatorfamiljer, isolerade utvecklingsprojekt, automatiska tester, promotion.
3. **Compile/QA:** material, visuella modeller, sprite-atlaser, animation, ljudrecept, licenser, profiler och parametrar. Cacha immutabel output.
4. **Runtime:** ECA, state machine, spelloop, virtuella NPC-rutiner, berättelse, presentation, ljud, interaktion.
5. **Persistence:** regioner, sparse deltas, snapshots, tillgångslås, kompatibla migrationer.
6. **Resource governor:** CPU/GPU/minne, kvalitetsprofiler, jobbprioritering, cache, framtida frivilliga LAN-workers.
7. **Valfri AI:** lokal liten tolk, visuell kritiker, externa privata utvecklingsagenter. Dessa producerar förslag eller avgränsade utvecklingsresultat, aldrig förutsättning för basens funktion.

Motorernas viktigaste gemensamma gränssnitt ska vara WorldIR och godkända tillgångspaket. Att skapa en full motorneutral abstraktion för fysik, materialshaders och ljud API tidigt är fortfarande fel arbetsfördelning. Godot är lämpligt för första prototypen med 2D/3D, IK och ljud. Alternativa generatorverktyg ska kunna skapa data utan att Godot kör. Unreal kan prövas för sitt mer avancerade PCG-ekosystem om v2:s mätning motiverar det.

## 10.2 Det som bör låsas tidigt, eftersom det blir dyrt att ändra

| Beslut | Varför |
|---|---|
| Stabil identitet för entity, room, material, capability | Sparfiler och interaktionsreferenser är beroende av den |
| Världens koordinat-, enhets- och rumsmodell | Många motoradaptrar och presentationsprofiler måste kunna tolka samma logik |
| Kanonisk WorldIR och schemaversion | AI, kompilator, UI, test och runtime delar kontrakt |
| Typad event-/regel-IR och transaktionssemantik | Annars blir samma spel olika beroende på redigerare och replay |
| Referenser till immutable revisioner + content hashes | Återställning och distribuerade jobb måste förstå exakt version |
| Skillnad mellan sparat spel och regenererbar cache | Annars kan cache-GC eller AI-regenerering förstöra världen |
| Klara gränser för betrodd kod, content och worker | Självutveckling utan detta gör alla andra lager osäkra |
| Licensproveniens per tillgång och modell | Ett senare releasebeslut kräver att rättigheterna går att följa |
| Canonical state gemensam för 2D/3D; olika fysiska/visuella representationer | Annars uppstår två spelmotorer och två parallella sparformat |

Det här är avgörande att göra korrekt från början — men **lås inte varje parameter i receptet som ett publikt API**. Första schema får vara 0.x under prototypen. När en faktisk sparfil som användaren vill bevara distribueras måste migrering vara uttrycklig. Välja en mall för generatorarv nu betyder inte att den är evig. Det måste finnas möjlighet att byta modell, decoder, cachebackend och renderer utan att förlora godkända världar.

## 10.3 Vad hela plattformen kan göra utan en enda språkmodell

| Funktion | Utan LLM? |
|---|---|
| Starta och spela färdigt sparat spel | Ja |
| Regel-timers, poäng, ECA och state machine | Ja |
| Virtuell 2D/3D/iso/presentationsväxling | Ja |
| Välj parametriska objekt via GUI eller kommandotolk | Ja |
| Generera värld från förgodkända recept och seeds | Ja |
| Chunk-streaming, persistens och tidigare besök | Ja |
| Procedurala bilder/sprites, ljudrecept och musiklager | Ja |
| Virtuell NPC:s normala rörelser, IK, dialogträd | Ja |
| Prestandaanpassning och cache | Ja |
| Objektiva struktur-/renderregressionstester | Ja |
| Fri naturlig svenska och rik improviserad dialog | Kräver ofta språk-/talmodell eller författad fallback |
| Subjektiv automatisk visuell kritik | VLM kan hjälpa; människa/vanlig testlogik fungerar som reserv |
| Skapa ny exekverbar generatorfamilj | Utvecklingsagent eller mänsklig utvecklare, inte runtime |

Det här är en nyckel till produktens robusthet. WorldScript blir inte oanvändbar när en viss prenumeration upphör. Lokala modeller är frivilliga hjälpmedel och de externa utvecklingsagenterna förbättrar förmågekatalogen, inte spelets grundläggande funktion.

## 10.4 Status och prioritet

**Återanvänd direkt när verifierat på vald version:** Godot-regler/scene resources, native animation och ljud, GLB-validator, SQLite, enkel schema-/IR-validering, parametriska meshes och generatorverktyg, vanliga render fixtures. GDevelop/PyVGDL ger bra referens för regelspråk men inte obligatorisk ny motor.

**Egenutveckla:** WorldIR, kapabilitetsregister inklusive godkännandedata, liten ECA-interpreter med stabila event, revisionslås, resultatmetadata, adapter mellan world state och presentation, sparsamma chunk-deltas, Performance Governor och katalogens QA-policy.

**Experimentellt:** WASM-baserade isolerade generatorer, VLM-driven kvalitetssortering, motion matching plugins, Nexus Resonance avancerad virtuell akustik, LAN-worker, neural text-to-motion och procedurala ljudverktyg beroende på exakta versioner.

**Vänta:** generell radiance-field/splat-värld som spelbar mesh, tung realtids-AI för grafik och ljud, flerprocess GPU-automation, generativ fullkroppsrörelse i runtime, generell oförutsägbar självreparation av exekverbar kod. Ingen av dessa funktioner behöver bli blockerande för tidig proof of concept.

## 10.5 Experiment med störst kunskapsvärde

Bygg inte alla nio forskningsområden separat samtidigt. Jag skulle välja sex avgränsade tester, med tydliga stoppkriterier. Samtliga gäller fristående virtuella spel och använder godkänd separat arbetsyta när Jimmy bestämmer att genomförandet ska påbörjas.

| Ordning | Experiment | Varför |
|---|---|---|
| 1 | WorldIR + ECA: neutralt tivolispel i 2D | Bevisar språk till fungerande, sparbar spelregel |
| 2 | Capability Factory: dekorativ väggurfamilj | Provar självväxande bibliotek och isolering |
| 3 | Samma tre rum i 3D, 2D och kartvy | Validerar identiteter, delad logik och sprite-bake |
| 4 | Världspersistens: 100 virtuella chunks | Bevisar seeds, ändringar och återladdning oberoende av ordning |
| 5 | Governor + ljudscen | Bevisar att plattformen är praktisk på just din dator |
| 6 | Visuell QA + civila NPC:er + referensstil | Bevisar att världar kan se och låta bättre över tid |

### E1 – spelspråk före språkmodell

Bygg det virtuella färgballongspelet med tvåminuterstimer för mus/handkontroll först med manuell IR. Lägg till ändring av poäng och intervall genom redigeraren. Testa paus, exakt tidsgräns, dubbletthändelse, presentation och sparning. Därefter testas 50 svenska instruktioner mot strukturerade patchar; parser är baseline, liten modell är frivillig förbättring.

**Grind:** allt spelar korrekt utan ny produktionskod för varje regeluppsättning och utan språkmodell. Om regler ofta tvingar fram fri programmering ska effektlistan omprövas.

### E2 – väggur utan befintlig prefab

Sök i godkända primitiv- och möbelfamiljer först. Om saknad förmåga bekräftas, gör ett nytt isolerat generatorprojekt. En parametrisk dekorativ väggurfamilj ska skapa minst fem visuellt olika varianter från samma version. Validera 100 seeds, dokumentera alla åtgärder och skapa kontaktkartor. Kräv uttrycklig promotion.

**Grind:** en ny variant kan skapas offline utan agent och äldre värld påverkas inte. Inga opålitliga generatorförslag aktiveras direkt.

### E3 – presentation och beständig värld

Använd samma neutrala 3-rumspussel med vanligt UI och virtuella figurer i två dimensioner. Baka 3D-objekt som sprites i förväg. Bevara samma eventlogik och progression i båda lägen. Lägg därefter till kontrollerat chunkflöde i en upprepbar fiktiv värld.

**Grind:** sparat state och referenser fungerar efter byte av presentation. De framtida 100 chunks-proven visar samma logiska hash oberoende av laddordning och ändrade objekt återställs.

### E4–E6 – utför bara efter fungerande grund

E4: expandera persistensprovet med stale revisionsjobb, avbrutna writes och faktisk avlastning. E5: testa governor med samma neutrala scen/replay i kall/varm cache, med och utan valfritt lokalt skapandejobb; ljudzoner, normal stereo/5.1-verifiering och offline ljudrecept. E6: granska kontaktkartor med människa och liten VLM, och jämför tre civila virtuella avatarer med författad svensk dialog, blick och vardagsanimation. Identifiera språkmodellens förbättring över objektiva tester. Testa en generisk fri eller syntetisk stilbild och tre varianter av samma recepthierarki.

**Mätbara mål före genomförande:** deklarativa testfall måste ha faktiska förväntade resultat. Förslag på rendergrind på maskinen är 30 FPS motsvarande p95 ≤ 33,3 ms under representativ normal virtuell spelbelastning med dokumenterad profil; p99/hitchar och faktisk visuell kvalitet rapporteras också. Målen är förslag och inte uppmätta värden.

## 10.6 Uppdrag till dina utvecklingsagenter, när du vill börja

**Codex – kärnan:** Arbeta i en ny, separat WorldScript 0.x-prototyp efter användarens godkännande. Läs rapport 1–3. Implementera E1 med godkänd neutral WorldIR, ett typat ECA-regelkontrakt, enkel 2D-presentation och verifierade tester. Spelregler ska vara data, inte ny fri GDScript. Begränsa all utveckling till separat arbetsyta. Inga fysiska detektions- eller vapenträningsfunktioner, ingen ändring av produktionsprojekt, ingen debiterad fallback eller publicering utan tillåtelse. Dokumentera mätningar, negativa resultat och de minsta kvarvarande riskerna.

**Claude – oberoende arkitekturgranskare:** Utgå från E2. Definiera kontraktet för capability registry, generatorpaket, versionsmigration, godkännande och testgrindar. Granska beroenden och CadQuery/build123d/andra godkända formverktyg för en dekorativ mekanisk väggurfamilj. Föreslå ett minimalt reproducerbart test, inte en självreplikerande agentmiljö. Inspektera E1:s IR för att hitta förbisedda beslut, utan ändringar i samma filer.

**Grok eller annan utvecklingsagent – granskningsspår:** Jämför E3–E6 mot befintliga implementationer och dokumenterade faktiska versioner. Kritiserar våra antaganden om GPU/CPU, återbruk, en gemensam logisk värld, RAM och licenser. Leverera en kort lista på vilka verifieringar som skulle kunna ändra huvudbeslutet; inga implementationer i bevarade projekt.

Håll varje agentjobb kort, avgränsat och verifierbart. Quota ska inte förbrukas av oändlig granskning. En utvecklingssession som tillför en testad generell generatorfamilj och en korrekt regressionsfixture ger mer långsiktigt värde än hundra tillfälliga objekt som aldrig sparas som recept.

# Slutsats – från spelmotor till världssystem

WorldScript 3.0 kan bli ett system som samlar kunskap från varje skapandesession: språkmodeller föreslår innehåll, färdiga generatorfamiljer producerar tillgångar, objektiva och visuella tester granskar dem, och godkända resultat sparas under stabila identiteter. Spelmotorn presenterar världen och dess regel- och berättelselager i vald form.

**Börja där osäkerheten är störst men kostnaden är lägst:** ett faktiskt datauttryckt tivolispel med normal virtuell UI-interaktion, följt av en ny godkänd väggurfamilj. Den första visar att WorldScript kan skapa nya spel utan ny motorprogrammering. Den andra visar att systemet kan bli mer kapabelt över tid utan att skriva om sig självt i runtime.

Vi behöver inte nå fotorealistisk världsgenerering, neurala rörelser eller en distribuerad beräkningsplattform för att bevisa idén. De är attraktiva spår först när den lilla regelmotorn, registret, världens identiteter och versionslåsta artefakter fungerar stabilt.

Jag rekommenderar att du betraktar denna tredje rapport som **målarkitektur**, inte ett uppdrag att ändra något befintligt. Prototypen ska byggas separat och de första resultaten styra vidare forskningsordning.
