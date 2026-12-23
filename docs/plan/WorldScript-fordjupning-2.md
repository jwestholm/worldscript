# WorldScript – fördjupad forskning och arkitektur 2.0

## Forskningsrapport 2 | 22 december 2026

Fortsättning på [WorldScript – teknisk förstudie](https://chatgpt.com/space/page_8d3d64bffac08191b1e94a4e10618bdd).

**Jag ändrar min tidigare rekommendation på en viktig punkt.** WorldScript bör inte vara enbart en AI som väljer mellan redan existerande modeller och rum. Bygg det som en **receptbaserad världsmotor**, där kod, matematik och parametrar kan framställa nya tillgångar. Spara sedan de kompilerade resultaten när de har kvalitetsgranskats. Det ger nästan hela fördelen med "Everything is Code" utan att kräva att alla beräkningar körs i realtid.

Den mest lovande arkitekturen är fortfarande Godot + en separat innehållskompilator och lokal AI. Men **Unreal har blivit ett starkare jämförelsealternativ** efter granskningen av Vogel och dess PCG-system. Jag skulle avgöra motorvalet genom jämförbar verklig mätning, inte utifrån vilken motor som ger bäst demobild.

Nya huvudfynd:

- Daniel Vogels uppvisning är mycket närliggande visionen. En stor miljö kan representeras som kod i stället för en enorm samling individuella meshfiler. Det finns däremot ingen verifierad reproduktionskod eller prestandamätning från experimentet.
- En AI Director bör välja bland författade berättelsefragment (storylets), hålla en världsbok och beställa innehåll i bakgrunden. Den behöver inte en LLM för varje spelhändelse.
- Grok Build har nu ett officiellt terminalverktyg för Linux; det är relevant för din privata AI Council som alternativ utvecklingsagent.
- OpenUSD har redan en modell som förenar visuella material med fysikmaterial. Studera den i stället för att hitta på hela semantiken från grunden.
- MakeHuman/MPFB och VitruvianGodot ger konkreta friare alternativ till MetaHuman. Just modern NVIDIA Audio2Face-3D är däremot inte ett bra val på din Pascal-GPU.

**Underlag och gräns:** sex separata forskningsspår har granskats. Källorna är i första hand originalprojekt, dokumentation och forskning. De angivna projekten har inte installerats eller körts på din Ubuntu-dator. Siffrorna nedan är verifierade specifikationer, självrapporterade demoresultat, illustrativa kalkyler eller föreslagna mätmål, inte WorldScript-benchmarks. Förstudien avser fristående virtuella spelvärldar, karaktärer, pussel och allmän spelinput. Ingen fysisk vapenteknik, fysisk detektion eller vapenträningsfunktion ingår i denna fördjupning. Befintliga produktionsprojekt har inte ändrats.

# 1. Everything is Code – den stora designförändringen

## 1.1 Daniel Vogel: vad experimentet faktiskt visar

Daniel Vogel publicerade den 21 december en [uppvisning på sitt konto EpicVogel](https://x.com/EpicVogel/status/2135074158677557334). Han uppgav att miljön i Unreal Engine 5.9 innehöll:

- 881 842 instansierade föremål.
- 11 198 byggnader.
- 3 670 material-/formvarianter.
- 1 454 unika former.
- 24,36 MB kod för miljön inklusive skybox.

Enligt Vogels egen beskrivning framställs miljöns geometri, textur och material vid laddning. Karaktärerna är uttryckligen undantagna; han använder MetaHumans. Han beskriver hur kodrepresentationen underlättat stora förändringar med GPT-Ada.

**Detta är självrapporterade resultat.** Jag hittade inte ett publikt reproduktionsrepo, benchmark, laddningstid eller uppgift om VRAM/CPU/GPU för uppvisningen. Det är därför inte belagt att en GTX 1070 kan rendera just den staden, att 24,36 MB är hela appens storlek eller att all geometri genererades direkt på GPU.

Ändå är principen oerhört intressant. I stället för att flytta och byta hundratusentals separata filer ändrar man ett litet antal byggnadsrecept, materialklasser och variationsregler. Därmed kan en AI göra en stor förändring med en liten textmängd: exempelvis ny färgpalett, fasadvariation eller byggnadsstil. Projektet blir lättare att versionshantera.

Men lokalkännedom och trovärdig detaljering behöver regler och referenser. Att en stad har rätt gatunät betyder inte att den ser ut som rätt stad. Låt användaren ange visuell stil, tidsperiod och referensmotiv, och bedöm resultatet visuellt.

## 1.2 Liten källkod är inte samma sak som liten spelvärld

Det finns minst fyra olika storleksbegrepp:

| Mått | Vad det mäter |
|---|---|
| Källkod/recept | Parameterdefinitioner, generatorer och regler |
| Färdig artefakt | Kompilerade meshes, materialkartor, animationsdata |
| CPU-arbetsminne | Scen-/objektdata, buildbuffers, modell- och jobbcache |
| GPU-arbetsminne | Vertex/indexbuffer, instansdata, texturer, render targets, AI-buffertar |

Ett rent räkneexempel: 881 842 instanser × 48 byte för en 3×4-matris av 32-bitars floats motsvarar cirka 42,3 MB bara för transformdata. Färg, egna attribut, meshdata, renderbuffers, texturer och motoroverhead tillkommer. Detta är inte Vogels uppmätta minne.

**Slutsats:** optimera för liten beskrivning, snabb kallbyggnad, snabb varmstart, begränsat runtime-minne och bra bildfrekvens. Optimera inte bara antalet MB i Git.

## 1.3 Fem sätt att skapa geometri och detaljer

| Metod | Styrka | Begränsning |
|---|---|---|
| CPU-genererade meshes | Enkla parametrar, direkt meshresultat, lätt att validera | Kan bli tung vid mycket komplex geometri |
| GPU-compute | Stor parallell databehandling, brus/fält och instansdata | Synk, minne och överföringar; inte gratis |
| SDF/meshkonvertering | Komplexa mjuka former via avståndsfält | Meshing, topologi, UV och cache behöver lösas |
| Raymarching i shader | Detaljer utan mesh, visuella specialeffekter | Kostnad per pixel och steg; fysik är separat |
| Hybrid/instancing | Recept + återanvändbar geometri + varierad yta | Kräver bra katalog, LOD och disciplin |

### Procedural GPU-kod

GPU-compute är inte magi. Bra kandidater är jobb där många element behandlas likadant och resultaten helst kan stanna på GPU:n: brusfält, texturbakning, en stor uppsättning visuella instanspositioner och utvalda genereringsberäkningar.

I [Godots compute-dokumentation](https://docs.godotengine.org/en/stable/tutorials/shaders/compute_shaders.html) krävs RenderingDevice-baserad renderer, alltså Mobile eller Forward+. Compatibility har inte detta gränssnitt.

[Unreals PCG GPU Processing](https://dev.epicgames.com/documentation/unreal-engine/using-pcg-with-gpu-processing-in-unreal-engine) är mer färdigförpackat: specialnoder för punktdata, statisk mesh-instansiering och egen HLSL. Epic beskriver dock GPU-stödet som beta och varnar särskilt för kostnaden när data flyttas mellan CPU och GPU. Det är ett väsentligt skäl att testa Unreal om stor GPU-driven miljögenerering blir centralt.

En GPU-genererad visuell mesh måste inte automatiskt läsas tillbaka till CPU. Om spelvärlden behöver navigering eller vanlig virtuell objektinteraktion bör den logiska planlösningen och enkla kollisionsformer skapas från samma recept på CPU. Den visuella representationen får ha mycket mer detalj. En shader som flyttar vertexyta ändrar inte i sig motorns kollisionsform.

### SDF – Signed Distance Fields

Ett SDF beskriver avstånd till en yta som funktion av en position. Det är en mycket kompakt representationsform för regelbundna former, mjuka övergångar och procedurala former. För möbler och arkitektoniska detaljer kan detta kombineras med robusta meshverktyg. Låt ett recept framställa en cachad vanlig mesh när den behöver renderas upprepade gånger.

Raymarching samplar ett fält längs en virtuell kameras synstråle. Det kan ge övertygande former, dimma och annat visuellt innehåll, men många SDF-utvärderingar per pixel kan bli dyra. Vid 1024×768 finns 786 432 pixlar. Med ett illustrativt tak på 64 steg blir det drygt 50 miljoner evalueringar per bild före skuggor och andra kostnader. Det är ett räkneexempel, inte mätning. Lämpar sig bättre för en avgränsad effekt än en hel detaljerad stad på GTX 1070.

Godots [SDFGI](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_sdfgi.html) är en funktion för global belysning i Forward+, inte en generell SDF-modellmotor. Godot har också [SDF för partikelkollision](https://docs.godotengine.org/en/stable/tutorials/3d/particles/collision.html). Dessa funktioner är olika och ska inte förväxlas.

### GPU-instancing och dynamisk detaljnivå

Använd [MultiMesh](https://docs.godotengine.org/en/stable/classes/class_multimesh.html) för större mängder upprepade fönster, väggmoduler, stolar, träd och liknande. Variera färg och andra begränsade visuella parametrar per instans. En enda jättelik MultiMesh kan vara dålig eftersom den cullas som en enhet; gruppera i rum eller områdesbitar.

Detaljnivåer bör finnas för proceduralt genererade former, inte bara importerade GLB-modeller. [ArrayMesh](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html) stöder LOD-indexdata; [Godots mesh-LOD](https://docs.godotengine.org/en/stable/tutorials/3d/mesh_lod.html) och [visibility ranges/HLOD](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html) är två kompletterande tekniker. Stora närliggande objekt kan använda detaljmesh, fjärrgrupper förenklade modeller eller impostors.

**Välj grafikprofil före varje byggjobb:** en fast kvalitetsbudget är mer förutsägbar än att en LLM själv väljer polygonantal, texturstorlekar och shaders fria från begränsningar.

## 1.4 Procedurala byggnader, möbler och vegetation

Det jag skulle utveckla är ett **begränsat formspråk** snarare än en generaliserad 3D-kodgenerator.

- Byggnader: parametriserade moduler för fasad, våning, vägg, golv, tak, fönster, stam och dekor. Rumsgraf för logisk struktur; formgrammatik för visuellt uttryck. Openings, dimensioner och modulanslutningar valideras. Separera utseende från logisk plan.
- Möbler: lådor, skivor, profiler, cylindrar och sammansatta primitives. Exempel: ett industribord definieras av mått, skivtyp, stomtyp, färg, material och detaljnivå. Lägg till fler typer när ett spel verkligen behöver dem.
- Vegetation: L-system och grenparametrar kan ge trädform; frö, terräng, densitet och växttyp bestämmer spridning. Mesh eller billboard med vald detaljnivå. Närmodeller och komplex lövstruktur kan vara förbyggda.
- Procedurala PBR-material: definiera visuella recept för sliten betong, rost, träådring, damm och målad metall. Baka upprepade beräkningar till PBR-kartor om en komplex shader blir dyr. Använd billiga parametrar i shader för små nyansvariationer.
- Fotorealism: bra normaler/tangenter, konsekvent ljus, realistiska proportioner, materialrespons, skuggor, visuella slitagevariationer, bra animation och stark art direction betyder ofta mer än exakt mängd geometri. "Inga stora externa bibliotek" är ett bra mål, men förbud mot alla färdiga assets skulle skapa onödigt arbete. T.ex. ansikten, detaljerade trasor, vissa träd och komplexa maskinformer tjänar på kvalitetssäkrade basmodeller.

### Repon och verktyg – vad som bör återanvändas

Status: "etablerat" betyder dokumenterat och användbart projekt, inte att dess aktuella build testats på din dator. "Experiment" betyder prototyp/versionsrisk. Licens gäller kod om inget annat anges.

| Projekt | Licens/status | Nytta |
|---|---|---|
| [Material Maker](https://github.com/RodZill4/material-maker) | MIT, aktivt verktyg, assetundantag | PBR-recept och bakade material |
| [FastNoiseLite](https://github.com/Auburn/FastNoiseLite) | MIT, etablerat | Deterministiska visuella brusfält, även Godot-resource |
| [Manifold](https://github.com/elalish/manifold) | Apache-2.0, bibliotek | Robust mesh-boolean för offline-recept; native/WASM/Python |
| [meshoptimizer](https://github.com/zeux/meshoptimizer) | MIT, etablerat | Meshoptimering och LOD-kandidater |
| [Godot Voxel](https://github.com/Zylann/godot_voxel) | MIT, aktivt addon/modulprojekt | Procedural terräng och mjuk LOD, inte generell byggnadsmotor |
| [Cosmo Tree Gen](https://github.com/FrogCosmonaut/cosmo_tree_gen) | MIT, Godot 4-addon, kompatibilitetstest | Parametriska lågpolyträd, GLB-export och LOD/billboard |
| [ProtonScatter](https://github.com/HungryProton/scatter) | MIT, addon | Regler för spridning av rekvisita och vegetation |
| [Gaea](https://github.com/gaea-godot/gaea) | MIT, grafbaserat Godot-addon | Återanvändbara 2D/3D-generatorer, exakt version måste låsas |
| [Blender Geometry Nodes](https://docs.blender.org/manual/en/latest/modeling/geometry_nodes/index.html) | GPL-verktyg, etablerat | Avancerad parametrisk assetproduktion; bakade utdata |
| [Sculta](https://github.com/devutilities/sculta-3d) | GPL-3.0-or-later, ungt headlessverktyg | Agentvänlig geometribyggnad offline |
| [Procedural City Generation](https://github.com/josauder/procedural_city_generation) | MPL-2.0, äldre Python/Blender-projekt | Referens för stadsgenerering, inte modern Godot-adapter |
| [SDF Rendering Experiments](https://github.com/PastMoments/SDF-Rendering-Experiments) | Experiment; licens ej verifierad | Studera möjligheter, kopiera inte koden innan licens klarlagts |
| [Dons](https://github.com/jpost85/Dons) | README anger MIT; mycket tidigt | Godot 4.3+ exempel, verifiera licens och kvalitet före återbruk |

Relevanta Unreal-källor: [City Sample PCG](https://dev.epicgames.com/documentation/unreal-engine/city-sample-pcg-for-unreal-engine?lang=en-US) och dess [GPU-pipeline](https://dev.epicgames.com/documentation/unreal-engine/using-pcg-with-gpu-processing-in-unreal-engine). De är lärorika även om man stannar i Godot. Unreal är inte en MIT-motor; [licens](https://www.unrealengine.com/license) gäller.

### Mitt val: "Everything is Recipes", inte "Everything runs every frame"

Dela upp tillgångar i tre produktionskategorier:

1. **Kodgenererade:** modulär arkitektur, möbler, materialvariationer, sky, enkla växter och visuella strukturer.
2. **Hybrid:** proceduralt anpassade basmodeller, organiska föremål, komplicerade maskiner och dekor. Mönster och möbler genereras från recept men cachad geometri laddas.
3. **Förbyggda specialisttillgångar:** karaktärstopologi, animationer, särskilda skulpturala former, ljud och unika högkvalitetsdetaljer.

Alla tre ska gå genom samma katalog, manifest, licensgranskning och renderingsadapter. Varje modell kan få ett alternativt recept senare utan att ändra spelets övriga innehåll.

# 2. AI Director under pågående spel

## 2.1 En ny komponent: dramaturgisk regissör

I första rapporten var AI i första hand författare. Nu vill vi även ha en regissör.

Jag rekommenderar tre separata system med olika frekvens:

- **Runtime:** motorhändelser, fysik, rörelser, speltillstånd. Fast renderer och deterministiska regler, aldrig LLM vid varje bild.
- **Game Director:** händelsebaserad regissör i spelloopen. Reagerar på områdesbyten, framsteg och virtuell interaktion. Väljer giltiga berättelsefragment, hanterar tempo och begär kommande område från en worker.
- **Creative Director:** valfri AI som föreslår nya rum, repliker, variationer och berättelsefragment utifrån en kort relevant sammanfattning. Arbetar asynkront och får inte blockera spelandet.

Ett spel kan handla om att utforska ett märkligt museum. Spelaren ankommer till ett rum, talar med en karaktär, får höra något om en gammal nyckel och väljer vilken utställning att besöka. Regissören väljer då bland berättelsefragment med kompatibla villkor. Ingen ständigt genererande chatbot behöver styra varje karaktär.

### Storylets: den mest lovande idén

Ett storylet är en liten berättelsehändelse med villkor, effekt och variationsgrupp. Den kan vara författad, proceduralt parametriserad eller AI-föreslagen. Exempel:

```yaml
id: museum.echo_of_a_clock
requires:
  location_tag: exhibition
  flag.clock_seen: true
  flag.curator_met: true
effects:
  set_flag: curator_story_heard
once_per_visit: true
variation_group: curator_memory
fallback_dialogue: dialogue.curator.clock
```

Detta är rent virtuell narrativa data. Regissören filtrerar bort händelser med ouppfyllda förutsättningar, redan spelade engångshändelser, budgetöverskridelser och olämpliga teman. En viktad deterministisk väljare väljer mellan återstående. LLM kan formulera en ny replik, men spelreglerna bestämmer vilka faktiska tillståndsförändringar som är giltiga.

Undvik upprepning genom historik och "inte förrän"-regler; om nya storylets behövs ska de föreslås, valideras och sparas för senare användning. Inget måste nygenereras bara för att samma spel spelas igen.

## 2.2 Kontinuitet: en världsbok, inte en lång chatt

| Lager | Exempel | Ägare |
|---|---|---|
| World facts | Världens namn, rum, fasta fakta, objekt-ID | Godkänd världsversion |
| Game state | Upplåsta dörrar, inventarier, aktiva mål, tid | Runtime |
| Story ledger | Händelser som hänt, beslut, löften, referenser | Regissörens händelselogg |
| NPC state | Personlighet, relationer, mål, rutin, uppfattade fakta | Karaktärsmodell |
| Memory retrieval | Kort urval relevanta episoder | Index/sökning |
| Narration | Föreslagen text och uttryck | LLM, inte auktoritativ |

Först bekräftar motorn att händelsen verkligen hände. Därefter kan systemet omvandla den till ett litet faktapaket med stabila ID:n. Ett rått AI-svar får inte uppdatera världen bara för att texten säger att något har hänt.

Karaktärer behöver inte veta allt. En NPC:s uppfattning och världens sanning är olika tillstånd, särskilt i mysterier och berättelsespel. Personen kan ha en definierad svensk språkstil, ett temperament och några relationer. Små objektiva värden kan räcka för förutsägbara beteenden. Modellen får endast de minnen som en karaktär rimligen känner till i scenen.

## 2.3 Asynkron utveckling under spelets gång

```mermaid
flowchart LR
  A["Spelhändelse: virtuellt område"] --> B["Regelstyrd Director"]
  C["Världsbok och historik"] --> B
  B --> D["Giltigt storylet / förslag"]
  D --> E["Katalog och scenjobb"]
  E --> F["Förberett rum / data"]
  G["Lokal AI, valfri"] --> E
  F --> H["Validera och spara revision"]
  H --> I["Godot presenterar vid områdesbyte"]
  J["Färdig fallback"] --> I
```

Begränsa jobbkö och antalet områden som hålls färdigladdade. När nästa virtuella område behövs ska systemet helst återanvända katalogen. Om ett nytt recept måste framställas kan det ske parallellt med spelandet. Den befintliga scenen ska alltid kunna fortsätta medan jobbet kör.

Godot [bekräftar att det aktiva scenträdet inte är trådsäkert](https://docs.godotengine.org/en/stable/tutorials/performance/thread_safe_apis.html), och GPU-synkronisering kan stoppa huvudtråden. Därför ska workerprocessen i första hand producera immutable data eller byggoutput, inte mutera en aktiv scen. Använd [ResourceLoader för bakgrundsladdning](https://docs.godotengine.org/en/stable/tutorials/io/background_loading.html), kontrollera status och ladda när färdigt. Visa nästa scen enligt fast resursbudget. En timeout eller föråldrad revision ska leda till ett redan känt fungerande alternativ.

## 2.4 Relevanta forskningsprojekt och bibliotek

| Repo | Licens och mognad | Vad vi lånar |
|---|---|---|
| [Storyboard](https://github.com/lazerwalker/storyboard) | MIT, akademisk TypeScript-prototyp | Storylets, tillstånd, salience och effekter |
| [Ink](https://github.com/inkle/ink) | MIT, etablerat | Författad interaktiv berättelse |
| [Yarn Spinner](https://github.com/YarnSpinnerTool/YarnSpinner) | MIT, etablerat | Dialog, variabler och val |
| [Godot Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) | MIT, v4 för Godot 4.6+ enligt dokumentation | Förgrenad dialog, Godot-runtime |
| [LimboAI](https://github.com/limbonaut/limboai) | MIT kod; demoassets bl.a. CC BY 4.0 | Tillståndsmaskiner och civila NPC-rutiner |
| [AI Town](https://github.com/a16z-infra/ai-town) | MIT, körbart starter-projekt, separat JS/backendstack | Bestående tillstånd, episodminne, lokalt Ollama-stöd |
| [Generative Agents](https://github.com/StanfordHCI/genagents) | MIT, forskningsbibliotek | Minneshämtning, reflektion/planering |
| [FAtiMA Toolkit](https://github.com/GAIPS/FAtiMA-Toolkit) | Apache-2.0, akademisk C#-verktygslåda | Relations- och emotionstillstånd, inte Godot plug-in |
| [Local Agents](https://github.com/adammikulis/local-agents) | MIT, nytt Godot 4.5-addon | GGUF, röst och lokalt karaktärsminne; native builds krävs |
| [NobodyWho](https://github.com/nobodywho-ooo/nobodywho) | EUPL-1.2 enligt repo; experimentellt lokalt inference-nära | Alternativ Godot-LLM-integration; granska licens och Pascal |
| [Holodeck](https://github.com/allenai/Holodeck) | Apache-2.0 kod; forskning, beroende av extern AI och AI2-THOR/Unity | Constraints för logiska 3D-rum |
| [ProcTHOR](https://github.com/allenai/procthor) | Apache-2.0 kod, forskning | Procedurgenererade virtuella hus |
| [Yume](https://github.com/kamwoh/yume) | MIT, experimentellt pre-1.0 | Deklarativa generella regler |

[Stanfordartikeln Generative Agents](https://arxiv.org/abs/2304.03442) visar värdet av observation, minne, syntes och planering för trovärdiga virtuella figurer. Vi behöver inte kopiera deras ständiga inferensflöde. På din dator vore en fast tillståndsmaskin plus selektiv skapande-AI mer realistiskt.

**Välj:** Dialogue Manager + en mycket liten egen storylet-regissör som första implementation. Importera inte hela AI Towns servermiljö eller Stanfordforskningens stack om deras idéer kan omsättas i en enklare runtime.

# 3. Abonnemang – från utvecklingsagent till lokal regissör

**Ny slutsats:** vi behöver inte ens välja en LLM-leverantör för spelet. Det är mer intressant att stödja flera vägar som kan producera exakt samma validerade WorldPatch.

| Väg | Roll | Kostnadskontroll |
|---|---|---|
| Vanliga menyer/kommandotolk | Förutsägbar användarstyrning och offlinefallback | Ingen molnmodell |
| Lokal liten modell | Förstå friare svenskt tal/text, formulera dialog | Ingen separat API-debitering |
| Codex/Claude/Grok CLI | Privat utveckling, större innehållsproduktion och granskning | Respektive native kvot och villkor |
| SDK/app-server | Rikare utvecklingsklient där officiell användning medges | Autentisering och tillåten användning behöver verifieras |
| Betald API-provider | Valfri framtida extern väg | Endast uttryckligt val och budget |

Inställningen "offline" ska betyda att inga automatiska fjärranrop görs, inte att programmet försöker hitta en annan modell. En färdig värld och dess storylets, repliker och tillgångar ska fungera helt utan agent eller nätverk.

## 3.1 Codex – konkret och officiell väg

[Codex-koden](https://github.com/openai/codex) är Apache-2.0. [Autentisering](https://developers.openai.com/codex/auth) skiljer ChatGPT-inloggning från API-nyckel. Använd ditt befintliga Codex-arbetsflöde i egen avgränsad utvecklingskatalog. Status för autentiseringssätt kan kontrolleras med den officiella CLI:ns inloggningsstatus; leta aldrig upp eller kopiera hemliga tokens.

[Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode) dokumenterar att Codex exec normalt använder CLI:ns lagrade autentisering. JSON-händelser och output-schema stöds. Officiell kontobunden körning finns, medan API-nyckel normalt rekommenderas för programmatisk automation. För den privata verkstaden kan Codex framställa en ändringsfil och sedan importerar användaren den. Arbetsytan ska vara begränsad till WorldScript och inte tillåtas ändra andra projekt.

[Officiellt SDK](https://developers.openai.com/codex/sdk) dokumenterar lokal agentautomation via TypeScript och Python. [App-server](https://developers.openai.com/codex/app-server) använder JSON-RPC för sessioner, turer, godkännanden och händelser. Den gamla separata Codex MCP-serverkommandovägen har tagits bort i aktuell SDK-dokumentation. Om en klient verkligen behöver app-server, välj lokal stdio/Unixsocket och använd schema som genererats av den installerade versionen. Ingen öppen betrodd LAN-port.

Villkor: dokumentationen säger uttryckligen att befintliga lokala/open-source-appar som använder äldre app-server-auth kan fortsätta, medan officiell Sign in with ChatGPT rekommenderas för framtida integration. Äldre app-server-auth har aldrig varit tillåten för kommersiella eller hostade tjänster. Därför är vår säkra v1 inte en proxy för din prenumeration utan ett verktyg som importerar resultat från din privata utvecklingsagent. Ingen utfästelse om att ett framtida distributionsbygge får använda samma autentiseringsväg.

## 3.2 Claude Code

[Claude Code headless/dokumentation](https://code.claude.com/docs/en/headless) beskriver icke-interaktivt läge, strukturerad utdata och Agent SDK. Din vanliga oförändrade Claude Code med abonnemangsinloggning kan vara utvecklingsverktyg i sin egen miljö. Då är arbetet ett vanligt agentjobb: föreslå ny prefab eller modifiera vårt privata WorldScript-innehållsförslag.

[Anthropics användnings- och autentiseringsvillkor](https://code.claude.com/docs/en/legal-and-compliance) skiljer detta från byggande av produkt eller tjänst som använder Claude-tjänsten genom SDK. I det senare fallet ska utvecklaren utgå från API-autentisering via officiellt stödd leverantör. OAuth ska hanteras av dess egna flöde; inga egna Claude.ai-proxyer, kopierade tokens eller delade logins. Särskilda villkor gäller om man erbjuder native Claude Code i en annan produkt. Vi har inte kontrollerat rättigheterna för din individuella plan eller kört någon sådan integration.

## 3.3 Grok Build är ett nytt konkret alternativ

[Officiell Grok Build CLI](https://docs.grok.com/build/overview) finns för bl.a. Linux/WSL. Dokumentationen anger interaktiv agent, headless-läge och Agent Client Protocol (ACP). Se [headless scripting](https://docs.grok.com/build/cli/headless-scripting) och [enterprise](https://docs.grok.com/build/enterprise). Egen användare på egen maskin kan använda dokumenterade konto-/device-code-flöden. API-nyckel är den dokumenterade vägen för CI/script-sammanhang; lova inte att varje headless-scenario ingår i en prenumeration.

[Grok FAQ](https://docs.grok.com/grok/faq) beskriver veckopool för betalplaner inklusive flera produkter. Den säger inte att Jimmy har en viss plan eller fri/obegränsad API-användning.

**Slutsats:** Grok kan bli en tredje officiell agent i din Council utan att vi bygger vår egen webbinloggningsproxy. Ingen installation, aktivering, API-test eller debitering har gjorts. Kontrollera aktuellt planstöd innan riktig användning och lämna automatisk betal-fallback avstängd.

## 3.4 Räcker en kommandotolk eller mycket liten modell?

Ja, i första hand. En vanlig kommandotolk kan slå upp ord och synonymer i förväg definierade kataloger. "Gör ljuset varmare" kan kopplas till en tillåten atmosfärsegenskap utan extern AI. "Lägg en blå stol nära fönstret" kan bli ett begränsat världsförslag som visas först. Vid flera möjliga referenser ska användaren få välja.

[Lark](https://github.com/lark-parser/lark), MIT, är ett etablerat Pythonbibliotek för grammatik. Börja ännu enklare med typade kommandon och en liten lista svenska alias. Använd naturligt språk först för att ersätta besvärlig syntax, inte för att göra de vanliga verktygen funktionella.

| Modellkandidat | Nedladdad fil, Ollamas katalog | Utvärdering |
|---|---:|---|
| Ingen LLM / grammatisk parser | Nästan inget extra modellminne | Alla standardhandlingar |
| Qwen3 0.6B | 523 MB | Avsiktsklassificering, mycket korta kommandon |
| Qwen3 1.7B | 1,4 GB | Första kandidat för strukturerade patchar |
| Qwen3 4B | 2,5 GB | Mer språkvariation, bättre dialogförslag om tester stödjer det |
| Qwen3 8B | 5,2 GB | Offlinegranskning, inte permanent samtidig spelmodell |

Källor: [modellkatalog](https://ollama.com/library/qwen3), [modellkort](https://huggingface.co/Qwen/Qwen3-1.7B), [Ollamas schemautdata](https://docs.ollama.com/capabilities/structured-outputs) och [llama.cpp grammar](https://github.com/ggml-org/llama.cpp/tree/master/grammars). Qwen3 är Apache-2.0 enligt modellkort; kontrollera kvantiseringens kort. Minne för hela modellen och dess runtime är större än filstorleken.

Målet är inte att 0.6B ska ersätta Codex. Den behöver bara välja en av ett fåtal dokumenterade operationer och fylla i egenskaper. Starta med en parser som referens och testa 50 svenska instruktioner: korrekt operation, rätt entitet, rätt parametrar, avsedd betydelse, felavvisning och p95-latens. Välj minsta fungerande kombination. Testa huvudmotorn utan AI samtidigt så att AI-prestanda och spelprestanda inte blandas ihop.

Ett robust, leverantörsoberoende kontrakt: DirectorRequest innehåller versions-ID, avgränsade världsfakta och instruktion; WorldPatch är validerat schemaoutput (eller ett avvisat förslag). Cloud CLI, app-server, lokal modell och vanlig kommandotolk får alla producera samma format. Inget rått SDK-svar får köras direkt i spelmotorn.

# 4. Gemensamt material- och fysikbibliotek

## 4.1 Gemensamt material-ID, inte universell fysikmodell

En materiell värld måste ha sammanhang: en träyta får rätt PBR-utseende, fotsteg och ljud, men trä är inte en enda uppsättning universella egenskaper.

I [OpenUSD:s fysikschema](https://openusd.org/release/api/usd_physics_page_front.html) finns fysikmaterial som kan kopplas till visuella materialdefinitioner. Det stöder egenskaper som densitet, dynamisk/statisk friktion och restitution. OpenUSD har dessutom lager, referenser, varianter och komposition. Det är den närmaste existerande semantiska modellen för vår idé. Men det täcker inte WorldScripts fulla ljud-, spelregel- och kosmetiska beteende.

[MaterialX](https://github.com/AcademySoftwareFoundation/MaterialX) och [OpenPBR](https://github.com/AcademySoftwareFoundation/OpenPBR) (båda Apache-2.0) ger användbara etablerade system för visuell materialbeskrivning. PBR är inte fysisk simulering av föremålets mekanik. Motorns [BaseMaterial3D](https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html) hanterar optiska egenskaper, medan [PhysicsMaterial](https://docs.godotengine.org/en/stable/classes/class_physicsmaterial.html) och [RigidBody3D](https://docs.godotengine.org/en/stable/classes/class_rigidbody3d.html) har separata virtuella spelfysikegenskaper.

En viktig distinktion: **optisk roughness är inte samma sak som mekanisk friction**. En blank yta behöver inte ha låg friktion i spelreglerna. Ett ihåligt skåp och ett massivt bord kan båda vara av trä, men bör ha separata objektprofiler. Använd definierade virtuella massklasser och interaktionsregler snarare än att försöka härleda all fysik automatiskt ur ytans shader.

### Föreslagen profil

```yaml
id: material.wood.aged
revision: 2
visual:
  pbr_profile: pbr.woodgrain_weathered
  shader_variant: surface_wood
gameplay_physics:
  interaction_profile: furniture_standard
  mass_class: object_defined
audio:
  footsteps: audio.wood_floor
  contact: audio.wood_knock
visual_variants:
  - normal
  - dusty
  - worn
```

Skilj materialets karaktär från objektets storlek, visuella tillstånd och virtuella spelinteraktion. Schemat kan föreslå fysiska egenskaper för allmän spelfysik som objektets designer justerar; inga verkliga brottgränser eller materialvetenskapliga projektilmodeller ingår här.

## 4.2 Virtuella materialklasser och trovärdighet

| Material | Visuell teknik | Virtuellt ljud/interaktion |
|---|---|---|
| Trä | Ådring, matt/glansig PBR, texturvariationer | Fotsteg, knarr, knackningar |
| Glas | Transparens, förberäknad reflektion, enkla visuella varianter | Klirr; virtuell vas kan välta och visuellt byta form |
| Metall | Metallisk PBR, patina och reflektion | Skrammel från rekvisita |
| Betong | Materiallager, normalmap, damm och färgskiftning | Hårda fotsteg och dammpartiklar |
| Jord | Brus, färglager och markvegetation | Dämpade virtuella fotsteg, miljöljud |
| Tyg | Textur, vertexanimation och förenklad tygmodell | Gardin, prassel och mjuk rörelse |
| Plast | Formbar visuell profil, färg och glans | Lätta virtuella föremål |
| Vatten | Animerade normalmappar, spegelyta, shader | Ringsvall, skvalp och stänk |

För en virtuell vas som välter behöver vi inte lösa generell materialvetenskap; förenklad rigid-body-fysik, ett förberedett visuellt tillstånd och ett ljud kan ge rätt upplevelse. För tyg räcker ofta animerad vertexrörelse; enstaka tydliga interaktiva gardiner kan använda [SoftBody3D](https://docs.godotengine.org/en/stable/tutorials/physics/soft_body.html). För en vattenyta är shader, ljud och individuella visuella stänk bättre första lösning än att hela världen beräknar en vätskesimulering.

Återanvänd motorfysiken: [Jolt](https://github.com/jrouwe/JoltPhysics), MIT, integrerad i Godot och standard för nya 4.6-projekt enligt [motorns guide](https://docs.godotengine.org/en/4.6/tutorials/physics/using_jolt_physics.html). För mer avancerad visuell fysik, studera men integrera inte allt direkt.

| Bibliotek | Licens/status | Rekommendation |
|---|---|---|
| [MaterialX](https://github.com/AcademySoftwareFoundation/MaterialX) | Apache-2.0, etablerad ASWF-standard | Utbytesmodell för visuella recept |
| [OpenPBR](https://github.com/AcademySoftwareFoundation/OpenPBR) | Apache-2.0, specifikation/refimpl | Gemensam optisk terminologi |
| [OpenUSD](https://github.com/PixarAnimationStudios/OpenUSD) | Etablerat; [aktuell licensfil](https://github.com/PixarAnimationStudios/OpenUSD/blob/dev/LICENSE.txt) innehåller flera villkor, inkl. Tomorrow Open Source Technology License | Studera sammansatt materialmodell och komposition; pin och granska licens |
| [Jolt](https://github.com/jrouwe/JoltPhysics) | MIT, etablerat | Native Godot för allmän 3D-spelfysik |
| [Godot Destruction Plugin](https://github.com/Jummit/godot-destruction-plugin) | MIT, Godot 4-utgåva | Förberedda visuella rekvisitavarianter |
| [SPlisHSPlasH](https://github.com/InteractiveComputerGraphics/SPlisHSPlasH) | MIT, forsknings-/simverktyg | Bevaka fluidteknik, inte v1 |
| [Steam Audio](https://github.com/ValveSoftware/steam-audio) | Apache-2.0, etablerat SDK | Möjlig avancerad virtuell akustik; direkt Godot-stöd inte verifierat |
| [Godot AudioStreamRandomizer](https://docs.godotengine.org/en/stable/classes/class_audiostreamrandomizer.html) | Motorfunktion | Förstaval för små ljudvariationer |

I praktiken renderas de flesta material i Godot via en mindre översatt PBR-profil. [Godots formatguide](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html) rekommenderar glTF/GLB för utbyte. MaterialX och OpenUSD är bra förebilder för semantik och export till andra verktyg; att göra en full USD-runtime till nytt krav bara för att återanvända material vore överarbete.

**Egenutveckling som faktiskt behövs:** material-ID, profilens schema, kopplingen till rendering/fysik/ljud, varianter, validator och versionslås. Själva fysikmotorn, materialrenderaren och ljudmotorn bör inte skrivas om.

# 5. Självväxande prefab-bibliotek

## 5.1 Varje AI-session ska lämna något bestående

Det mest lovande med WorldScript är att bibliotekets värde kan öka medan kostnaden för framtida världar sjunker.

Återbrukspipeline:

1. Tolka behov: typ, stil, dimensioner, passande anslutningar och kvalitetskrav.
2. Sök befintliga godkända recept. Om det redan finns en rimlig variant ändras parametrarna i stället för att generera nytt.
3. Om ingen passar, beställ ett nytt strukturerat recept eller en ny variant från en utvecklingsagent/lokal modell.
4. Lägg förslaget i staging. Det får inte bli en globalt aktiv prefab automatiskt.
5. Validera syntax, typade referenser, semantiska begränsningar, geometri, tillgångslicens och resursbudget.
6. Kompilera till neutralt format och motorpaket; skapa bildförhandsvisning och testresultat.
7. Godkänn eller avvisa immutabel revision. Spara ursprung, beroenden, versions-ID och hash.
8. Återanvänd samma byggresultat utan AI så länge de låsta beroendena stämmer.

### Tre nivåer av "nytt"

- Ny instans: samma prefab, annan plats eller seed (ingen modellgenerering).
- Ny variant: samma generator, annan materialvariant och andra validerade parametrar (ingen eller liten AI).
- Ny receptfamilj: ny verklig form eller regeltyp som saknas i katalogen (utvecklingsarbete, validering och godkännande).

Det är en viktig kostnadsskillnad. En AI som ser ett gammalt fönster behöver normalt inte modellera ett nytt fönster; registrera ett nytt stilpreset med redan dokumenterat generatorstöd.

## 5.2 Arv, komposition, versionshantering och självtest

Tillåt en parent per prefab och flera definierade komponentreferenser. Tydliga merge-regler: skalärer ersätts, kartor sammanfogas enligt typer, listor ändras via explicita element-ID:n. Avvisa cykliska beroenden och dolda implicit ändringar. För mycket arv blir svåröverskådligt; komposition är normalt bättre för gemensamma detaljer.

Studera [OpenUSD:s begrepp för referenser, lager och variants](https://openusd.org/release/glossary.html). Det är ett kraftfullt existerande scenformat, men en smal deklarativ IR är lättare att köra och validera på befintlig dator.

Reproducerbar byggning: Godots [RandomNumberGenerator-dokumentation](https://docs.godotengine.org/en/stable/classes/class_randomnumbergenerator.html) varnar för att den interna algoritmen är implementationsdetalj. En seed är därför inte ett universellt löfte om likadana resultat från en framtida motor. Använd stabilt entitets-ID, separata seeds, generatorversion, versionslåsta beroenden, kanoniserade parametrar och vald renderprofil.

Cachen bör ha två nycklar:
- **Logiskt ID + revision:** vilket recept användaren valde.
- **Innehållshash:** de godkända artefaktbytes som faktiskt ska laddas.

Samma värld med samma låsfil ska hitta samma artefakter. En ny materialrevision får inte tyst ändra en värld som pekar på en äldre. När en revision är klar kan den exporteras och spelas oberoende av föråldrad generator. Fria användartexten ska bevaras som förklarande metadata, inte som exekverbar kod.

### Automatisera katalogisering och kvalitetskontroll

Katalogisera kind, ID, tags, stil, dimensioner, godkännandestatus, kompatibla generatorer, licens, versionslås, parameterintervall, resurser, käll-URI, AI-modell/promptdigest (där det är lämpligt) och testresultat. Källfiler och deklarativ kanonisk metadata i Git, stora cacheartefakter lokalt på data-SSD. SQLite är ett ombyggbart index för taggsökning och synonymmatchning; embeddings först om FTS faktiskt inte räcker.

Deduplicera identiska filer genom hash. För semantisk närhet föreslå en variant eller återanvänd existerande prefab. Automatisk sammanslagning av två olika objekt kan radera avsikt; gör det inte utan explicit regler.

QA för helt virtuell innehållsproduktion:
- Schema, referenser, versionskontrakt, saknade assets och cikler.
- Tillgångar med okänd licens, nätadress eller otillåtna sökvägar avvisas.
- GLB-kontroll, enhetsskala, bounds, normals, tangentdata, UV och materialreferenser.
- Layout och vanlig virtuell interaktion enligt definierade constraints; felaktig import ska rullas tillbaka atomärt.
- Bildförhandsvisning, headless schema-/regellogik, faktisk grafisk smoke test och resursbudget.
- Ingen fri GDScript-/shaderkod, generator-plugin eller shellåtkomst installeras via AI-förslag. Ny generatorfunktion är en separat utvecklingsuppgift.

| Projekt | Licens/status | Roll |
|---|---|---|
| [Godot PackedScene](https://docs.godotengine.org/en/4.5/classes/class_packedscene.html), [Resources](https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html) | MIT-motorfunktioner, etablerade | Godot-specifik output (.tscn/.tres) och återanvänd instansiering |
| [Python jsonschema](https://github.com/python-jsonschema/jsonschema) | MIT, etablerat | Valideringskontrakt |
| [Pydantic](https://github.com/pydantic/pydantic) | MIT, etablerat | Typning och semantisk kontroll |
| [CUE](https://github.com/cue-lang/cue) | Apache-2.0, aktivt verktyg | Constraints/unification som alternativ till avancerat arv senare |
| [Khronos glTF Validator](https://github.com/KhronosGroup/glTF-Validator) | Apache-2.0, etablerat | Automatiserad kontroll av GLB |
| [glTF-Transform](https://github.com/donmccurdy/glTF-Transform) | MIT, underhållet SDK | Dedup och assetoptimering |
| [GUT](https://github.com/bitwes/Gut) | MIT, version 9.x för Godot 4 | Enhets- och integrationstester |
| [DVC](https://github.com/iterative/dvc) | Apache-2.0, etablerat | Stora assets och versioner när det behövs |
| [SQLite FTS5](https://www.sqlite.org/fts5.html) | Public domain, etablerat | Katalogindex och sökfrågor |
| [JSON canonicalization](https://github.com/cyberphone/json-canonicalization) | Apache-2.0, referensimplementationer | Reproducerbara nycklar enligt [RFC 8785](https://www.rfc-editor.org/rfc/rfc8785) |

### Föreslagen acceptans för växande bibliotek

30 godkända prefabs, 5 olika virtuella rum och minst 20 återanvändningar utan AI/nät. Samma godkända låsfil ska ladda samma sparade innehåll; 10 oacceptabla fixtures ska avvisas utan ändring av aktiv revision. Ett nytt material v2 får inte ändra en sparad miljö som använder v1.

Mät två affärsvärden: godkända prefab-cacheträffar / efterfrågade instanser, samt nya AI-genereringar / spelbara rum. Ett växande bibliotek ska visa förbättring över tid. Det ska också gå att mäta kalla byggtider, varma starttider och faktisk diskförbrukning, i stället för att bara rapportera hur stort katalogen blivit.

# 6. Virtuella karaktärer – realistiska utan MetaHuman

## 6.1 Här vinner hybriden tydligast

Det är ett spännande forskningsmål att generera människor matematiskt från noll, men mänsklig topologi, ansiktsuttryck, kläder, hud och animation är exceptionellt svårt att få konsekvent. En egen generell mänsklig mesher är dålig arbetsfördelning för WorldScript.

Använd en återanvändbar standardtopologi eller licensgranskad basmodell som kan varieras med kroppsparametrar och morph targets. AI väljer utseende, kläder, persona och röst inom tillåtna kombinationer. En Blender-worker framställer och validerar modellen offline. Det är receptbaserad generering även när receptet använder en basmesh.

| Projekt | Licens, status, kompatibilitet | Rekommendation |
|---|---|---|
| [MPFB2](https://github.com/makehumancommunity/mpfb2) | GPLv3-verktyg, CC0 kärnassets; v2.0.18/Blender 4.2+ i releaseunderlaget | Förstaval för parametriska riggade kroppar/kläder |
| [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) | MIT, 115 riggade avatarer, arkiverat oktober 2026 | Statisk modellbank och testreferens, inte nytt levande beroende |
| [VitruvianGodot](https://github.com/ibrews/VitruvianGodot) | MIT-kod, angivna CC0-karaktärsassets; experimentellt Godot 4.6 Forward+ | Direkt realistiskt alternativ att jämföra med MetaHuman |
| [CharMorph](https://github.com/Upliner/CharMorph) | GPLv3 + individuella assetlicenser | Alternativ Blender-pipeline; kontrollera licenser |
| [CharMorph-Vitruvian](https://github.com/Upliner/CharMorph-Vitruvian/blob/main/config.yaml) | Angiven CC0-modell | Bas för ansikten och uttryck |
| [MB-Lab](https://github.com/animate1978/MB-Lab) | Arkiverat; olika kod/assetvillkor | Inte nytt produktionsberoende |
| [Quaternius Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html) | CC0 enligt paket; en fria delmängd, hela paketet kan kosta | Gemensamma neutrala animationer |
| [VRM 1.0-spec](https://github.com/vrm-c/vrm-specification/tree/master/specification/VRMC_vrm-1.0) och [Godot-VRM](https://github.com/V-Sekai/godot-vrm) | Specifikation + MIT-addon för Godot 4.1+ | Valfritt för avataruttryck, annars vanlig GLB |
| [Rhubarb Lip Sync](https://github.com/DanielSWolf/rhubarb-lip-sync) | MIT, lokal CLI | Tidsatta visemes från ljud; fonetiskt läge för icke-engelska |
| [Piper](https://github.com/OHF-Voice/piper1-gpl) | GPL-3.0-or-later lokal TTS | Svenskt tal utan API |
| [NVIDIA Audio2Face-3D](https://github.com/NVIDIA/Audio2Face-3D-SDK) | MIT-kod, separata modellviktsvillkor, modern GPU-stack | **Inte GTX 1070-baslinje** |

Läs [MPFB2:s licensdokument](https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.md). GPL-verktyg, kärnassets och genererade resultat är olika saker. Tredjepartskläder/texturer kan ha separata villkor. Läs även [VitruvianGodots NOTICE](https://github.com/ibrews/VitruvianGodot/blob/main/NOTICE.md); CC0 för vissa ansiktsmodeller och texturer får inte automatiskt spridas som antagande till varje ny animation.

VitruvianGodot är särskilt intressant eftersom det är en realistisk ansikts-/utseendereferens direkt i Godot. Det är dock ett litet experiment, inte en verifierat komplett, generell MetaHuman-ersättare. Dess [Blender-pipeline](https://github.com/ibrews/VitruvianGodot/blob/main/blender_prep/README.md) uppger drygt en GB källdata; det vi levererar bör vara kompakta optimerade varianter.

## 6.2 Karaktärsarkitektur

En CharacterDefinition har body_preset, seed, utseendevariation, klädkatalog, hudmaterial, rigg-ID, röst, dialogstil och personlighetsprofil. Kroppens visuella form, skelett, karaktärslogik och dialog är separata komponenter.

- **Rigg:** använd [Godots SkeletonProfileHumanoid och retargeting](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html) med kontrollerad BoneMap. En gemensam animation ska fungera på många varianter.
- **Animation:** AnimationTree, författade övergångar och en liten neutral gestkatalog (gå, sitta, vinka, peka på en utställning, lyssna), inte genererade skelettkommandon från språkmodellen.
- **Ansikte:** blendshapes eller morph targets för blinkning, leenden, neutralt uttryck och visemes. Uttrycksparametrar får inte påverka karaktärens kanoniska identitetsseed.
- **Kläder:** modulära uppsättningar som testas på valda kroppsvarianter. Korrigera genomstick med offline-assetarbete. Ingen full dynamisk tygsimulering som krav för varje NPC.
- **Röst/personlighet:** separat persona med namn, språk, stil och enkla relationer. Språkmodellen väljer text och eventuellt en tillåten emotionell ton, inte enskilda ben eller ansiktsgeometri.
- **Läppsynk:** svensk talsyntes med Piper, [NST-medium-modellkort](https://huggingface.co/rhasspy/piper-voices/blob/main/sv/sv_SE/nst/medium/MODEL_CARD) anger CC0. Kör TTS och Rhubarb i separata jobb, cacha ljudfil och tidsatta munformer. Rhubarbs fonetiska läge är ett alternativ för icke-engelskt språk, inte en garanti om svensk fonemprecision. Bedöm svenska ljud med egna neutrala repliker. Textfallback finns alltid.

## 6.3 GTX 1070: viktigt hinder för Audio2Face

[NVIDIA Audio2Face-3D:s CMake-konfiguration](https://github.com/NVIDIA/Audio2Face-3D-SDK/blob/main/CMakeLists.txt) börjar vid CUDA-arkitektur sm75. [TensorRT 10.x stödmatris](https://docs.nvidia.com/deeplearning/tensorrt/10.x.x/getting-started/support-matrix.html) anger 7.5+. GTX 1070 är Pascal sm61. Det innebär att den granskade nuvarande stacken inte är kompatibel med din GPU trots 8 GB VRAM. Framtida versioner eller helt annan inferenslösning är möjliga, men inte bevisade.

[Godots renderaröversikt](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) anger subsurface scattering för Forward+. För hudrealism på äldre hårdvara bör första versionen utgå från bakad hud-PBR, normals, hårkort och begränsat antal ansikten med hög detalj. Variera kläder och kroppar via basmodeller först. Följ GLB-importens krav på deform bones/morph targets och använd mätbara kvalitetsnivåer.

Första karaktärsprototyp: tre tydligt olika virtuella civila figurer med samma gemensamma skelett. De ska kunna gå, sitta, gestikulera och samtala med svensk TTS/läppsynk. Mät en, tre och åtta synliga figurer i 1024×768 med olika LOD. Kontrollera identitetsreproducerbarhet, synligt klädgenomstick, retargeting och ansiktsuttryck. Det här är testnivåer, inte uppmätt kapacitet.

**Min rekommendation:** MPFB2 + GLB + Godot humanoidretargeting + Piper/Rhubarb som bas, pröva VitruvianGodot på en separat Forward+-kvalitetsprofil, inte som obligatorisk stack för alla karaktärer.

# 7. Samlad bedömning – uppdaterad WorldScript-arkitektur

## 7.1 Ny princip: världsrecept → logisk värld → kompilat → runtime

I stället för att se prefab-biblioteket som en lista med färdiga assets bör varje värld byggas från en ändlig **receptgraf**.

```mermaid
flowchart TD
  A["Jimmy: text, röst, vanliga kommandon"] --> B["Avsiktstolkare / privat utvecklingsagent"]
  B --> C["WorldPatch"]
  D["Godkänd receptkatalog"] --> E["Kompilator, regler och validation"]
  C --> E
  E --> F["Logisk värld + versionslås"]
  F --> G["CPU/GPU asset workers"]
  G --> H["Godkänt innehållscache: GLB, material, LOD"]
  F --> I["Motoradapter"]
  H --> I
  I --> J["Virtuell Godot- eller UE-runtime"]
  J --> K["World state och story ledger"]
  K --> L["Regelstyrd Director"]
  L --> M["Reserverad storylet / nästa rum"]
  M --> E
  L --> N["Valfri liten LLM"]
  N --> C
  I --> O["Save/reload och manuell UI"]
```

Tre sorters data med tydliga ansvar:

- **Recept:** geometri, material och visuella variationsregler, alltid deklarativa eller genererade av versionssatta verktyg.
- **Logisk värld:** rumsstruktur, identiteter, virtuellt spel-/dialoginnehåll och regler; stabilt format oberoende av renderer.
- **Presentation:** cachebara tillgångar och motoranpassad scen. Godot Resources eller motsvarande Unreal-assets är byggresultat, inte primär källa till dina idéer.

Game Director föreslår nästa berättelsebit eller återanvändbar miljö. Creative Director kan föreslå ny data. Validatorn är gränsen mellan dessa två. Allt i den kreativa delen kan krascha, få slut på abonnemang eller vara avstängt utan att aktiva speldata försvinner.

**En vision för längre fram:** samma virtuella världsrecept kan få stilpaket för t.ex. industri, museum, natur, science fiction eller en tecknad värld. En grundläggande rumsmodell kan återges både som kartvy i 2D och som 3D-miljö. Regelkontraktet kan delas, rendererecepten behöver inte vara identiska. AI väljer stil och världens logiska innehåll; generatorerna sköter detaljerna. Det skapar en spelplattform, inte en rad enstaka handbyggda demos.

## 7.2 Motorval efter fördjupningen

| Kriterium | Godot 4 | Unreal 5.9 | Bevy | Python/ModernGL |
|---|---|---|---|---|
| GPU-baserad PCG | Compute API, mer egen kod | Specialiserad PCG, GPU-del beta | WGPU och kodcentrerad ECS | Låg nivå, egen pipeline |
| Verktyg 2D + 3D | Integrerat | Främst stark 3D, andra verktyg | Båda, mer kodintegration | Egen utveckling |
| Material & visuella miljöer | PBR, shaders, pluginval | Mycket mogen miljö-/materialeditor | Renderingssystem under utveckling | Flexibelt men egen editor |
| Humanoider & dialog | Egen avatar-pipeline/plug-ins, Godot VRM | MetaHuman och animationsekosystem | Fler externa komponenter | Nästan helt eget |
| 8 GB GTX 1070-maskin | Rimlig baseline; renderprofil måste väljas | Betydande risk för tung Linux-editor | Möjligt men inte mätt | Flexibelt men tidskostnad |
| Licens | MIT | Egen EULA | MIT/Apache-2.0 | ModernGL bibliotek, egen kod |
| Rekommendation | **Primär prototyp** | **Seriös jämförelsemotor för PCG** | Bevaka | Behåll erfarenhet och tidigare spel separat |

Epic har dokumenterad [Linux-utvecklingshårdvara](https://dev.epicgames.com/documentation/en-us/unreal-engine/linux-development-requirements-for-unreal-engine) som rekommenderar RTX 3080 10 GB och andra relativt höga resurser. Det står emot din nuvarande GPU och fyrkärniga CPU. UE 5.9-PCG har riktiga GPU-specialnoder, vilket gör det ett starkt alternativ för en framtida kraftfullare maskin. Men Vogel-resultatet är inte en hårdvarujämförelse, och dess självrapporterade miljö är inte en verifierad WorldScript-benchmark.

Godot erbjuder mängder av fungerande byggstenar. Nackdelen är att en större GPU-baserad assetcompiler i Godot skulle behöva mer eget arbete än Unreals PCG-graf. Jag skulle därför inte välja enbart Godot för all framtid. Välj ett **litet gemensamt dataformat**, Godot som första renderer och jämför ett enda Unreal-experiment om GPU-byggarens resultat är avgörande. Bygg inte två kompletta runtimeadaptrar nu.

## 7.3 Hårdvarurealism

Din verifierade historiska maskinprofil (från egen terminalutskrift i första rapporten): Intel Core i5-6600K 4 kärnor/4 trådar, GTX 1070 8 GB, 32 GB RAM, 128 GB system-SSD och 500 GB data-SSD. 1024×768 projektor innebär cirka 0,79 miljoner pixlar. Den lägre renderupplösningen är en stor fördel för experiment, men påverkar inte hur många världsgenereringsjobb CPU eller GPU klarar.

[NVIDIA:s Pascal-lista](https://developer.nvidia.com/cuda/gpus/legacy) anger compute capability 6.1 för GTX 1070. Vulkan och normala raster-/compute-metoder går att pröva med kompatibel drivrutin; kortet saknar moderna Tensor- och RT-kärnor. CUDA 13 Toolkit har [tagit bort offlinekompilering för arkitekturer före sm75](https://developer.nvidia.com/blog/navigating-gpu-architecture-support-a-guide-for-nvidia-cuda-developers). Vulkan compute för Godot och CUDA-backend för lokal AI är emellertid två skilda teknikvägar. En inkompatibel CUDA-binär betyder inte att Godot Vulkan fungerar dåligt, och tvärtom.

| Renderarval | Passar | Begränsning |
|---|---|---|
| Compatibility | CPU/cachade meshes, enkelt PBR, äldre GPU | Inte RenderingDevice-compute; flera avancerade effekter saknas |
| Mobile | Jämför verklig Vulkan-compute och enklare PBR/rendering | Begränsade effekter, måste testas på Pascal |
| Forward+ | Avancerad material-/ljusprofil, exempelvis hud-SSS, SSR och SDFGI | Betydligt högre potentiell GPU-kostnad |

Om LLM, avatarer, compute-bakning, partiklar och avancerad rendering alla kör på samma 8 GB GPU kan de konkurrera om samma minne och arbetstid. Därför: cache före realtidsinferens, en workeruppgift i taget och mät resultaten. Forska i compute, men gör inte GPU-generering obligatorisk innan den faktiskt slår CPU-generering för de former du behöver.

Ingen ny dator behöver köpas för att besvara de första frågorna. Om den lilla modellen fungerar men renderingen blir långsam, prioritera grafikoptimering. Om själva genereringen är flaskhalsen, separera den till utvecklingstid eller en annan maskin på sikt. Inga prestandatal eller kostnadskalkyler för ny utrustning ska betraktas som beslutade utan mätning.

## 7.4 Mognadsmatris – vad kan användas direkt?

| Nivå | Teknik |
|---|---|
| Fungerar idag och dokumenterat | Godot noder, GLB-import, PBR-material, MultiMesh, Jolt, 2D/3D-regler, bakgrundsladdning, vanlig kommandotolk, Markdown → JSON |
| Etablerat men behöver vårt innehåll | Material Maker, Blender Geometry Nodes, OpenPBR/MaterialX, meshoptimizer, MPFB2, humanoidanimation, Piper, Rhubarb, dialogbibliotek |
| Experimentellt för vår plattform | GPU-bakad komplex geometri, SDF-raymarching, Local Agents, NobodyWho, avancerad Godot-hud, dynamisk miljögenerering under spel, Unreal PCG GPU |
| Forskningsprojekt | Holodeck, ProcTHOR, Infinigen avancerade världar, Generative Agents, FAtiMA, generell realtidssimulering av vätskor och mjuka material |
| Utveckla själva | WorldScript IR, material-/prefabkontrakt, storylet-Director, revisonslogg, katalog/cachen, validator, byggjobb, neutral preview/UI, paketering och kvalitetsgrindar |

Skillnaden mellan "etablerat projekt" och "testat kompatibelt på Jimmy's dator" är viktig. En MIT-licens och ett bra README betyder inte att aktuell binär fungerar i din motorversion.

## 7.5 Beslut som förblir från förstudie 1

- Separat nytt repo, inte ändringar i befintliga produktionsprojekt.
- Låt motorn vara en motor; språkmodellen ansvarar för innehållsförslag, inte grafik-, animations- eller fysiksteg.
- Använd få tillåtna funktioner och versionssatta immutabla byggpaket.
- Första prestandamål avser neutral fristående spelprototyp med vanliga kontroller. Ingen fysisk detektion eller vapenträningskoppling.
- Hela basprodukten fungerar offline utan API-debitering.
- Godot är första motor att testa, inte en dogm.

## 7.6 Det som faktiskt ändras jämfört med rapport 1

1. **Prefab blir receptfamilj:** en generator med parametrar, version och cached output, inte bara en assetref.
2. **Runtime får en Director:** separat storylet-väljare och världsbok, inte bara en editor-AI.
3. **Virtuell karaktär kan skapas parametriskt:** standardiserad humanoidtopologi, kläder, mood och tal, inte genererad från noll.
4. **Material blir semantiska:** gemensamma ID:n för visuellt uttryck, virtuell fysik, tillstånd och ljud.
5. **GPU/CPU går att välja för samma recept:** välj byggstrategi efter kompatibilitet och mätning, inte efter visionens mest spektakulära demo.
6. **Katalogen ska minska behovet av agentarbete:** cachehit, AI-jobb per rum och kvalitetsgrindar är primära mätvärden; inte antal skapade filer.
7. **Council får fler integrationsmöjligheter:** officiell Grok CLI som frivillig tredje utvecklingsagent, men exakt plan verifieras och offlineexport fungerar utan någon av tjänsterna.

# 8. Prioriterad forskningsprototyp – fyra små experiment före större bygge

Jag skulle inte be ett AI-rådslag bygga hela visionen på en gång. Fyra separata, välavgränsade experiment ger snabbare besked.

## Experiment A: "Code City Mini" (högsta nya prioritet)

Framställ ett stiliserat men trovärdigt område med 100 virtuella rums-/byggnadsvarianter från parametriska recept: fasader, fönster, möbler, material och vegetation. Jämför tre implementationer av samma visuella mål:

- CPU-generering → vanlig mesh och cachade PBR-material.
- GPU-generering i begränsad worker för lämpliga grafiska data → kompilerat/cachat resultat.
- Mer shaderstyrd realtidsvariation för lokala optiska detaljer.

Mät kalltid, cache­storlek, varm laddtid, p50/p95 frametime, VRAM/RSS, synliga instanser, visuell kvalitet och stabilitet efter upprepade världsladdningar. Koppla bara vanligt virtuellt interaktionsstöd och enkla kollisionsproxies till den nya scenen. Målet är återanvändning och grafikjämförelse, inte att reproducera Vogels siffror.

**Grind:** CPU-hybrid är normalbaseline. GPU-metoden måste ge mätbar relevant vinst eller tydlig kvalitetsförbättring utan sämre stabilitet för att gå vidare. Om GPU-arbetet dominerar och Godot kräver stor egen kod, prova en liten separat Unreal-PCG-demo med samma receptmål. Inga krav på att installera Unreal i befintlig systemmiljö utan godkännande.

## Experiment B: "The Living Museum"

Skapa fem virtuella rum som besöks i valfri ordning. Tre civila karaktärer, återanvändbara storylets, ett fredligt pusselmål. Använd en regelstyrd Director som håller faktalog, planerar nästa område och väntar på asynkrona datajobb. LLM endast för valfria text-/receptförslag. Testa nät av, worker-timeout, omstart, 20 seeds, dialogvariation, kontinuitet, upprepningar och sparning.

**Grind:** om spelvärlden inte fortsätter utan LLM, är arkitekturen fel. Om samma fakta motsäger sig själva vid omstart, är världsboken fel. Regissören ska kunna använda redan färdig innehållsrevision när ett nytt jobb försenas.

## Experiment C: "One Body, Three People"

Framställ tre virtuella civila figurer med MPFB2 eller godkända basmodeller, gemensamt skelett, tre klädstilar och korta svenska författade repliker. Läppsynk via Piper/Rhubarb eller reserv med textdialog. Prova normal Godot-profil och separat Vitruvian-liknande Forward+-profil; välj inte full realtidsskin/strandhår förrän mätningar stödjer det.

**Grind:** samma neutrala animation fungerar på alla tre kroppsvarianter, sparad identitet förblir stabil, ljud och munformer är acceptabla vid mänsklig granskning, FPS och VRAM mäts vid 1/3/8 synliga figurer.

## Experiment D: "Prefab Compounding"

Sök, skapa, granska, godkänn och återinstansiera 30 recept; minst 5 neutrala världar. Låt 1.7B/4B-modell och parser få samma 50 svenska instruktioner. Mät korrekt WorldPatch-semantik, cacheträffar, andel nygenerering och felcommit. Testa negativa fall: trasig referens, saknad version, okänd assetlicens, överskriden resursbudget, föråldrad revision.

**Grind:** minst 20 återbruk utan ny AI, aktivt spel förblir intakt vid alla ogiltiga förslag och en sparad gammal värld förändras inte vid ny prefab-revision. Resultaten ska visa om katalogen faktiskt blir bättre ju mer den används.

### Föreslagna uppdragsbeskrivningar för nästa agentpass

**Codex – grafikspår:** Bygg Experiment A i en ny, isolerad WorldScript-arbetsyta när genomförande godkänts. Jämför dokumenterade Godot-API:er för CPU- och compute-genererad grafik. Skriv en verifierbar resultattabell för tre renderingsvarianter; leverera källrecept, fasta motorversioner, frametime, minne och förhandsbilder. Bevara befintliga produktionsrepon.

**Claude – regissörspår:** Granska och specificera Experiment B med storylets, världsbok, validerade patchar och offlinefallback. Välj en helt fristående narrativ miljö med civila karaktärer. Granska även Experiment D:s schemakontrakt. Skapa ett litet testpaket och opponera på alla förslag som kräver LLM per bildruta eller bindning till en abonnemangsleverantör.

**Grok/Codex/Claude – oberoende granskare:** Jämför mot dokumenterade repon och källor innan ni genererar ny kod. Fokusera på återanvändning, licenser, kompatibilitet och skillnaden mellan uppmätt och uppskattat. Ingen uppgift ska kontakta betald API-tjänst, ändra systemdrivrutiner eller produktionsprojekt utan separat godkännande.

**Ingen implementering beställs av denna rapport.** Detta är nästa verifieringsförslag i din privata utvecklingsprocess.

# Min slutliga rekommendation

WorldScript bör sikta på en **hybrid som producerar sig själv över tid**: parametriska former, procedurala material, stabila seeds, logisk rumsgraf, godkända prefab-revisioner, förberedda karaktärstillgångar och storylets för runtime. Ett nytt godkänt recept ska göra framtida spel billigare att skapa och snabbare att starta.

Vogel visar en tänkbar riktning för kodgenererade miljöer; han visar inte att GPU-instancing, SDF, compute eller Unreal ensamt löser hela visionen. Det viktiga är att mäta på din maskin med ett jämförbart och litet virtuellt experiment.

Jag skulle börja med **Experiment A** direkt efter en minimal spelbar Godot-baslinje, samtidigt som ett oberoende regissörskontrakt definieras. Det besvarar den mest avgörande frågan: kan vi få bra visuellt resultat från mycket lite kod och parametrar, i en motor som kan köra stabilt på din faktiska dator?

Om svaret blir ja behöver vi inte generera varje föremål på nytt. Vi kan bygga ett växande bibliotek av regler som skapar tusentals föremål, många stilar och långt fler färdiga världar, utan att motsvarande antal AI-anrop behövs. Det är den verkligt nya idén.
