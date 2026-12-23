# WorldScript 4.0 – från vision till spelbar skog

**Beslutsunderlag • version 4.0 • 22 december 2026**

Bygger vidare på [förstudie 1.0](https://chatgpt.com/space/page_8d3d64bffac08191b1e94a4e10618bdd), [fördjupning 2.0](https://chatgpt.com/space/page_ff239b5165288191989fda5af2fce87a) och [arkitektur 3.0](https://chatgpt.com/space/page_1e594f142edc8191a19aef3957654810). Detta är en ny bedömning, inte en instruktion att genomföra alla tidigare idéer. Forskningsarbetet omfattar fristående virtuella spel och miljöer med vanliga, generella kontroller. Fysisk vapenträning och träffdetektering ingår inte. Inga produktionsrepon har ändrats.

## Beslut i korthet

**Bygg inte WorldScript som en plattform ännu. Bygg först en vacker skog.**

Den ursprungliga visionen är helt rimlig som långsiktig produkt: beskriv ett spel, provspela, säg vad som ska ändras, spara och spela igen. Men v3 riskerar att prioritera en självutvecklande infrastruktur framför den upplevelsen. Det stora misstaget vore att bygga en generell regelspråksmotor, en pluginmarknadsplats och en AI-regissör innan vi ens vet hur en proceduralt genererad miljö upplevs på Jimmys dator.

Min reviderade rekommendation är:

1. **Experiment 0 – The Forest:** ett enda nytt Godot-projekt, ren GDScript, matematik och inbyggda resurstyper. Ingen AI i runtime, inga externa modeller eller assetpaket, ingen egen renderingsmotor. En skog ska synas direkt, kunna utforskas med handkontroll, byta seed och färgprofil. Mät den.
2. **Experiment 1 – ett roligt virtuellt minispel:** samma grundprojekt, exempelvis ett färgmatchningsspel med ballonger eller ett skogspussel. Justerbara parametrar, poäng, återkoppling och omstart. Bevisa att det är roligt, inte bara att det renderas.
3. **Experiment 2 – skapandeloopen:** text eller röst → förslag till ändringar → provspela → behåll/ångra → spara → ladda offline. LLM endast som frivillig tolk; testa hela arbetsflödet med knappar och förval först.
4. **Därefter:** separera Creator och Player i distributionen, bygg ett växande bibliotek av godkända recept och utöka genrebredden. Avancerade kapabiliteter införs när verkliga spelidéer kräver dem.

Behåll stora visionen: en portabel, växande datadriven miljö- och spelplattform. Men **en liten spelbar leverans är nu viktigare än ett komplett arkitekturdiagram**.

**Bevisstatus genom rapporten:** D = dokumenterat i primärkälla eller direkt verifierat i repositorymetadata/fil, B = beräknat, H = hypotes eller föreslagen design, M = egna uppmätta körresultat. I denna rapport finns D, B och H, men inga M från HP-datorn. Konkreta FPS-, VRAM- och laddningsmål är acceptanskriterier, inte påstådda mätningar. Källor kontrollerade i samband med förstudien; versions- och licensvillkor ska kontrolleras på nytt vid faktiskt beroendeval.

## 1. Kritisk omprövning av v1–3

Det bästa från tidigare rapporter är åtskillnaden mellan **världens avsikt och presentation**, återanvändbara recept, en offline-spelare och begränsning av AI:ns handlingsutrymme. Dessa är användarnytta, inte bara teknik. En användare ska aldrig behöva se en generatorversion för att byta årstid i en skog.

Däremot ska vi inte börja med en generell representation för allt. Varje abstraktion måste förtjäna sin plats genom minst två olika användningsfall. Behåll riktningen men inför kontrakt efter behov. En spelmotor är redan en omfattande plattform med rendering, input, fysik, animation, ljud, UI, filer och export. Att återskapa dessa funktioner skulle fördubbla både kod och testbörda.

### Beslutsmatris: behåll, förenkla eller vänta

| V1–3 komponent | Första version | Enklare väg / värde och risk | Senare byte |
|---|---|---|---|
| Godot som runtime | Ja | Inbyggd rendering, GUI, input, ljud, fysik, exporter; hög användarnytta | Medel; speldata ska inte bero på nodsökvägar |
| Python/ModernGL som egen huvudmotor | Nej | Bevara användbar kunskap; ingen extra renderare | Låg om bara fristående verktyg |
| Unreal/Bevy som alternativ | Nej | Bevisbörda: konkret bättre resultat på samma dator | Hög om hela spelet migreras |
| En generell World IR | Begränsad | En liten versionsmärkt JSON för skog/recept + spelparametrar; inga universella entitetsgrafer nu | Medel; stabila IDs och enheter redan nu |
| Markdown-prefabs | Inte nödvändigt | JSON/Resources för data, Markdown som dokumentation | Låg |
| Mångmotor-adapter | Nej | Godot bär portabiliteten; gör inga egna API-backends | Hög kostnad att bygga för tidigt |
| Material-/fysikontologi | Nej, enkla materialtaggar | Godot StandardMaterial3D/PhysicsMaterial och fasta spelkolliderare | Låg–medel om data separeras |
| Procedurala modellfamiljer | Ja, bara växtfamilj | Parametrar ger verklig återanvändning; inga universella generatorgrammatiker | Låg |
| AI Council / leverantörsabstraktion | Nej | Manuell redigering och senare en tolk med ett litet gränssnitt | Låg |
| Röst, ASR/TTS | Senare i Creator | Text/testmeny först, push-to-talk för svenska när loopen fungerar | Låg |
| ECA eller egen generell regelmotor | Inte E0 | Enkla signaler + GDScript-konfiguration; en liten regeluppsättning först när två spel delar behov | Medel |
| AI Director/live NPC-modell | Nej | Förval och vanliga state machines | Låg |
| Självutvecklande Capability Factory | Nej | Generatorscript i samma privata utvecklingsrepo; granskade commits, fasta tester | Låg fram till externa plugins |
| WASM/Extism/pluggy | Nej | Ingen okänd kod att ladda; godkänd kod byggs in som vanlig release | Medel; först motiverad av verklig tilläggsmarknad |
| Visuell VLM-QA | Nej | Kontaktkartor, reproducerbara vyer, mänsklig visuell bedömning, kodtester | Låg |
| Oändliga chunks och världssimulering | Nej | Fast liten värld med spatiala celler för culling | Medel; lokala koordinater och seed tidigt |
| Distribuerade jobs/LAN-gateway | Nej | En process/ett avbrytbart jobb; CPU före GPU-inferens | Låg |
| CAS, SQLite, event store | Nej | Vanliga filer, snapshot och enkel cache vid upplevt behov | Låg–medel |
| Avancerad versionshistorik | Nej | Max ett antal sparade JSON-snapshots med föregående revision | Medel; migration först när v2 behöver läsa v1 |
| Fysisk simulering av allt | Nej | Virtuella spelregler och enkla kollisionsformer; trovärdig visuell imitation | Medel |
| Avancerad audio / neural musik | Nej | Godots inbyggda audio, ett enkelt recept om ljud behövs | Låg |
| Dynamisk profilregulator | Enkel | Manuell Low/Medium/High och mätlogg; automatisering efter mätning | Låg |
| Delad 2D/3D | Datatänk, inte automatisk konvertering | Samma regler och objekt-ID där det passar; olika presentation/kollision | Medel |
| Creator/Player | På sikt två distributionslägen | Samma kodbas; en offline Player utan verktyg/inferens | Medel |
| Licensmetadata | Ja, minimalt | Käll- och licensmanifest för allt som importeras; egen kod/recept dokumenteras | Hög skuld om det skjuts upp |
| Import av foton, NeRF/3DGS, text-to-motion | Nej | Inget sådant behövs för skogen eller första spelet | Låg |

Den nya arkitekturen är avsiktligt mindre än v3. Några beslut måste däremot överleva: en seed plus versionsmärkt generator eller sparade resultat, tydliga enheter (meter, sekunder), stabila ID:n när det finns beständiga objekt, kontrollerade filer och oberoende spelregler/presentation. Att lägga till ett bibliotek är lättare än att reparera 200 sparade spel som refererar till Godot-noder som flyttats.

**Målbilden:** samma sparade spelpaket är data och godkända tillgångar, inte en sessionshistorik hos en AI-tjänst. Den körs utan AI. Om vi aldrig anlitar en språkmodell under själva spelsessionen är det inte en begränsning, utan en viktig produktfördel.

## 2. Grafik och hårdvaruoberoende

### 2.1 En motor, flera backends

Öppen standard innebär inte automatiskt att en avancerad shader fungerar överallt. Utgå från ett **minsta visuellt kontrakt** (mesh, kamera, material, textur, instans, enkel belysning, 2D/UI) och låt Godot välja backend. Godot 4 erbjuder tre renderingsmetoder, inte tre helt olika spelmotorer. [Renderingmetoder och funktionstabell](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) och [systemkrav](https://docs.godotengine.org/en/stable/about/system_requirements.html) är primärkällor.

| API/abstraktion | Plattform | Funktion och begränsning |
|---|---|---|
| OpenGL 3.3/4.6 | Linux, Windows, äldre Mac-stöd med begränsad version | Bred desktopbas. Godot Compatibility. Godot använder inte RenderingDevice-compute i denna profil. |
| OpenGL ES 3 / WebGL2 | Mobil, webbläsare | Nedskalad, bred profil; WebGL2 inte samma som OpenGL 4.6. Ingen generell compute. |
| Vulkan | Linux, Windows, Android; Apple via översättningslager när stacken kräver det | Explicit GPU-API, compute, modern pipeline. Kräver faktisk drivrutins- och featurekontroll. [Khronos](https://www.khronos.org/vulkan/) |
| Direct3D 12 | Windows | RenderingDevice-backend i Godot där version/drivrutin stöder den. D3D11 förekommer som GL via ANGLE, inte egen spelprofil. [Microsoft D3D12](https://learn.microsoft.com/en-us/windows/win32/direct3d12/direct3d-12-graphics) |
| Metal | macOS/iOS | Native Apple-API; aktuella Godot docs anger Metal-backend. Verifiera den pinnade motorversionen. [Apple](https://developer.apple.com/metal/) |
| WebGPU | Moderna webbläsare och native via implementationer | Compute och modern pipeline, men inte Godots aktuella webbrenderare. [W3C WebGPU](https://www.w3.org/TR/webgpu/) |
| Godot Compatibility | Desktop/mobil/web | Minsta kompatibilitetsmål, stor spridning, enklare 3D och 2D. |
| Godot Mobile | Native med RenderingDevice | Mindre avancerad miljö-/ljusmodell än Forward+, ofta rimlig för iGPU och äldre GPU. Ska provas även på GTX 1070. |
| Godot Forward+ | Native med RenderingDevice | Bredare moderna effekter, compute, högre grundkostnad och featurekrav. Frivillig High/Ultra. |

Godots dokumentation anger som minimum OpenGL 3.3 för Compatibility på desktop och Vulkan 1.0 för RD; rekommenderat OpenGL 4.6/Vulkan 1.2 respektive GPU-klass som GTX 1050 för Mobile/Forward+. Detta är **inte ett löfte om viss FPS**. MoltenVK, ANGLE och drivrutiner kan ge andra featuregränser. Godot-webbexporten i aktuell dokumentation är WebAssembly + WebGL2 + Compatibility, se [Web export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html). WebGPU är alltså ett alternativt framtidsspår, inte något vi behöver implementera.

### 2.2 Varför inte bgfx, SDL GPU eller wgpu?

| Projekt | Licens/status | Styrka | Varför inte nu? |
|---|---|---|---|
| [bgfx](https://github.com/bkaradzic/bgfx) | BSD-2, etablerat aktivt | Renderabstraktion över flera API:er; bl.a. OpenGL, GLES, Vulkan, D3D11/12, Metal, Dawn Native WebGPU. [Backendöversikt](https://bkaradzic.github.io/bgfx/overview.html) | Vi måste själv bygga scener, materialpipeline, streaming, UI, fysikintegration och editor. |
| [SDL3](https://github.com/libsdl-org/SDL) / [GPU](https://wiki.libsdl.org/SDL3/CategoryGPU) | Zlib, aktivt | Vulkan/D3D12/Metal och versionsberoende nya backends; fönster, input och multimedia. | SDL GPU är inte en OpenGL-backend. Separat GL-context går, men skapar extra underhåll. |
| [SDL_shadercross](https://github.com/libsdl-org/SDL_shadercross) | Zlib, aktivt | Översätter shaderformat mellan t.ex. SPIR-V, MSL och DXIL. | Löser inte automatiskt olika GPU-featuregränser eller spelmotorfunktioner. |
| [wgpu](https://github.com/gfx-rs/wgpu) | MIT/Apache-2.0, aktivt | Rust, Vulkan/Metal/DX12/GL och web med WebGPU/WebGL2-fallback där funktioner stöds. | Lågnivåabstraktion; kräver separat runtime. Mest intressant om framtida browser-first-produkt. |

Dessa är bra teknik och värda att känna till, men ett extra lager under Godot utan påvisat problem är ren kostnad. Om Godot misslyckas i E0 har vi ett konkret kriterium för att återöppna motorvalet. Ett neutralt JSON-recept kan då användas i en separat rendererprototyp utan att skriva om själva världens avsikt.

### 2.3 Kompatibilitetsmatris: förväntad väg, inte verifierad på varje dator

| Hårdvara / OS | Bas | Förhöjd kvalitet | AI/generering |
|---|---|---|---|
| GTX 1070 Pascal 8GB, Ubuntu | Compatibility GL | Mobile/Forward+ Vulkan, mät | CPU för geometri; äldre CUDA-stack frivilligt, ingen Tensor Core |
| Äldre NVIDIA (pre-Pascal) desktop | GL 3.3 om drivrutin medger | Vulkan endast efter featuretest | CPU; gamla/unsupported GPU-byggen ska inte vara krav |
| Moderna NVIDIA Windows/Linux | Compatibility | Vulkan/D3D12 där tillgängligt; Forward+ | CUDA nyttigt för vissa separata modeller, ej runtime |
| AMD separat GPU | GL/Vulkan | Mobile/Forward+ beroende GPU/driver | CPU eller stödda ROCm/Vulkan-byggen; ROCm-stöd beror på modell/OS |
| Intel integrerad grafik | GL om stödd | Mobile efter mätning; delat RAM | CPU; eventuell GPU-accelererad inferens separat |
| AMD integrerad grafik | GL/Vulkan beroende Mesa/Windows | Mobile efter mätning | Delat systemminne; CPU/kompatibel backend |
| ARM64 Linux | GLES/GL där stödd, separata ARM64-byggen | Vulkan Mobile om drivrutin tillåter | CPU ARM64, native binär och modellkompatibilitet testas |
| Apple Silicon macOS | Compatibility där stödd | Metal/RD enligt motorversion | CPU/Metal acceleration separat; unified memory |
| Intel Mac | Compatibility om systemkrav uppfylls | Metal/RD på kompatibla GPU:er | CPU, ingen generell CUDA |
| Windows x86-64 | Compatibility | Vulkan eller D3D12 | Separat Creator-installation |
| Android ARM64 | Compatibility GLES3 | Mobile Vulkan om kapabel | Player först, mobil Creator ej MVP |
| Webbläsare | WebGL2/Compatibility | Ingen Forward+ i aktuell Godot-webbexport | Ingen lokal desktop-LLM som obligatorisk del |

Linux/Windows är första stödmål. Apple/ARM/mobil/web är en roadmap, inte en utfästelse. Godots webexport kan bland annat behöva rätt HTTP-headers för trådar; lokal dubbelklickning är inte samma sak som en tillförlitligt offline webbapp. Nativa Godot-exporter förutsätter installerad eller inkluderad körbinär för respektive plattform.

### 2.4 Tre helt olika hårdvarukrav

| Steg | Nödvändigt | Valfritt |
|---|---|---|
| Spelkörning | Standardmotor, CPU, minnesbudget, GL-bas, inbyggd input/ljud | RD-effekter; compute endast för avancerad grafik |
| Tillgångsgenerering | CPU/GDScript kan skapa mesh, noise, färger, kollisionsproxy; lokal cache | GPU-compute, Blender offline, rendering till textur, avancerad bake |
| AI-inferens | Ingenting i Player; Creator kan använda manuell input | CPU- eller GPU-baserad LLM/VLM, molnleverantör endast när vald |

Compute shaders tillhör ett grafik-API och behöver inte CUDA. CUDA tillhör NVIDIA; Tensor Cores är en särskild hårdvarufunktion. GTX 1070 saknar moderna Tensor Cores/RT Cores, men kan rendera vanlig geometri och köra Vulkan/GL. Godots basrendering behöver varken CUDA, Tensor Cores, ett språkmodellpaket eller proprietärt neuralt bakgrundssystem. Lokala AI-bibliotek ska vara utbytbara och valfria, gärna separat process med avgränsad resursanvändning. Samma spel måste kunna startas med alla sådana processer avstängda.

**Portabilitetskontrakt (H):** ett virtuellt spelpaket beskriver logik och data, erbjuder presentationer i minst ett gemensamt format, och har manifest med erforderliga funktioner. En motor kan inte automatiskt översätta godtycklig Forward+-shader till GL, så fallback-material och LOD-bakning måste vara en del av receptets visuella kontrakt. Fysiska motorer ger inte nödvändigtvis bitidentiska flyttal på alla CPU-arkitekturer; jämför semantiskt tillstånd och observerbara resultat, inte alla flyttal. Spara kritiska genererade resultat om exakt utseende krävs efter generatorbyte.


## 3. Jimmys dator: realistiska möjligheter och supporthorisont

**Utgångspunkt (D, användaruppgift/specifikation):** HP 870-000no, Intel Core i5-6600K (Skylake, 4 kärnor/4 trådar, 3,50 GHz bas, upp till 3,90 GHz turbo), NVIDIA GTX 1070 med 8 GB VRAM, 32 GB RAM, Ubuntu, 128 GB system-SSD och 500 GB data-SSD, 1024 × 768 projektor, separat monitor och normala handkontroller/ljudutgångar. [Intel CPU-spec](https://www.intel.com/content/www/us/en/products/sku/88191/intel-core-i56600k-processor-6m-cache-up-to-3-90-ghz/specifications.html). Exakt installerad Ubuntu- och drivrutinsversion, faktisk diskfriyta och grafiskt API måste mätas på maskinen; ingen fjärrkörning eller OS-ändring ingår.

Processorn stöder SSE4.1/4.2 och AVX2, vilket uppfyller Godots dokumenterade x86-64 SSE4.2-basnivå; en extern AI-binär som kräver AVX-512 fungerar däremot inte här. Godot, CPU-generatorer och en liten scen är rimliga. Fyra trådar är en tydligare risk för samtidiga arbeten än RAM-mängden. Lägg större cache och genererade tillgångar på data-SSD, med synlig storlek och rensning, inte obegränsat på systemdisken. Spelrendering ska kunna prioriteras över Creator-jobb.

### Exakt pixelbelastning (B, inte FPS)

| Upplösning | Pixlar | Relativt 1024×768 | En RGBA8-bild |
|---|---:|---:|---:|
| 1024×768 (4:3) | 786 432 | 1,00× | 3,00 MiB |
| 1280×720 | 921 600 | 1,17× | 3,52 MiB |
| 1920×1080 | 2 073 600 | 2,64× | 7,91 MiB |
| 2560×1440 | 3 686 400 | 4,69× | 14,06 MiB |
| 3840×2160 | 8 294 400 | 10,55× | 31,64 MiB |

Det låga projektorformatet är en fördel: 4K har över tio gånger fler pixlar. I ett fragment-/pixelbegränsat scenario kan arbetet ungefär följa pixelantalet, men antalet draw calls, vertexarbete, CPU, skuggkartor, fysik och minnesbandbredd skalar på annat sätt. Siffrorna för RGBA8 avser en enda obuffrad bild, inte total VRAM. Transparens kan göra att samma pixel beräknas flera gånger. Vid 75 % linjär 3D-skala på projektorn blir den interna upplösningen 768×576 vilket är 56,25 % av pixelantalet; UI bör fortfarande ritas i full upplösning.

### Pascal och framtida drivrutiner (D)

NVIDIA listar GTX 1070 som compute capability 6.1 i [Legacy CUDA GPUs](https://developer.nvidia.com/cuda/gpus/legacy). NVIDIA:s [CUDA-arkitekturstöd](https://developer.nvidia.com/blog/navigating-gpu-architecture-support-a-guide-for-nvidia-cuda-developers/) anger att CUDA 13 tar bort offline-kompilering med nvcc för compute capability under 7.5. Det är viktigt: att kunna köra ett gammalt, kompatibelt CUDA 12.9-bygge är inte detsamma som att ett nytt AI-bibliotek kommer distribuera Pascal-binärer. NVIDIA anger 580 som sista legacy-gren för berörda arkitekturer; [GeForce-supportplanen](https://nvidia.custhelp.com/app/answers/detail/a_id/5676/) beskriver kritiska säkerhetsuppdateringar till oktober 2028 för Maxwell, Pascal och Volta efter stopp för reguljära Game Ready-uppdateringar, och [Unix/Linux legacy-policy](https://nvidia.custhelp.com/app/answers/detail/a_id/3142/) beskriver Linux-supportgrenarna. CUDA-planen och GeForce-planen är två separata supportåtaganden. Datum är inte en garanti för alla framtida OS-kärnor eller spel.

Det betyder inte att Vulkan eller OpenGL omedelbart slutar fungera. Ett versionslåst, fungerande desktopbygge kan vara användbart länge. Men framtida distributioner, kärnor, X/Wayland, motorversioner och förkompilerade AI-bibliotek kan ge nya kompatibilitetsproblem. Vulkan-versionen på Jimmys faktiska driver ska inte gissas från GPU-modellen. Läs den och de faktiska features motorversionen använder. Ändra inte en fungerande drivrutin som del av experimentet. Bygg på en kompatibel bas, håll separat testmiljö för uppgraderingar, spara motorversion och driverinformation i mätloggen.

**Bedömning (H):** en välbyggd, låg-/medeldetaljerad skog vid 1024×768 är ett realistiskt mål att prova med GTX 1070 och fyra CPU-trådar. Fotorealism i modern AAA-mening, dynamisk global illumination, stora skuggade bladmassor, massiv samtidig lokal inferens och 4K/60 bör inte lovas. Det finns ingen anledning att köpa ny dator inför E0. Först om mätning visar en återkommande flaskhals som inte kan lösas med rimliga profiler bör uppgradering diskuteras.

### CPU/GPU-budget och runtimeprincip

- Starta med inga bakgrundsjobb. Därefter högst en lågprioriterad CPU-generator i taget, mät störning och sätt en rimlig cachegräns.
- Geometri från CPU kan förberedas som data utanför huvudtråden när den aktuella Godot-API:n tillåter det; scen-/renderresurser får läggas in enligt motorns trådsäkerhetsregler. Lägg inte allt i samma frame.
- Lokala AI-jobb körs i Creator när spelaren inte behöver den resursen. Om de används samtidigt, verifiera faktisk GPU/CPU/RAM-topp separat.
- Vid låg grafikkapacitet ska motorn kunna falla tillbaka till billigare presentation, inte ändra regler eller föremålslogik. En användare måste kunna låsa profilen och stänga av automatiken.


## 4. Experiment 0 – The Forest 🌲

**Första leveransens enda huvudsyfte:** när Jimmy startar ett nytt fristående projekt ska en övertygande proceduralt genererad skog synas på projektorn. Det är inte ett skjutspel, ingen simulator för fysisk utrustning och ingen plattform med en AI påslagen. Det är en virtuell skog som man kan titta på och utforska med vanlig handkontroll eller tangentbord.

### 4.1 Vad gör skogen övertygande?

Mitt estetiska val: en nordisk blandskog i sen eftermiddag. Svagt böljande mark, mörkare granar, ljusa björkstammar, en gles naturlig stig, mossiga stenar, små grupper av undervegetation och ljus som filtreras genom kronorna. En enhetlig, vacker palett är viktigare än tusen unika högupplösta träd. Användaren ska se något som känns som en plats, inte en rad geometriska koner på ett rutnät.

De vanligaste visuella felen är jämnt utspridda träd, upprepade identiska silhuetter, för låg eller för jämn krona, slumpmässiga färger utan ekologisk logik, träd som svävar ovanför marken, en helt slät golvyta och hårt repetitiva texturer. Motsatsen kan åstadkommas matematiskt:
- Markens grova form och små detaljer skapas på olika frekvenser.
- Trädens täthet bildar kluster, gläntor och kanter.
- Höjd, stamradie, grenvinklar, färg och kronform varierar inom artens intervall.
- Underväxt följer ljusförhållanden, fukt och marktyp i förenklad form.
- En sammanhängande palett och en riktad ljuskälla ger sammanhållning.
- Vind är visuell rörelse, inte en fysiksimulering av varje barr.

**Ingen nedladdad 3D-modell, textur eller bild behövs i E0.** Även om hybridassets i framtiden sannolikt ger bättre kvalitet till lägre utvecklingskostnad, är det viktiga här att visa vad recepten kan göra på egen hand. Det är även ett bra sätt att avgöra om en generatorfamilj är värd att fortsätta använda.

### 4.2 Matematiskt recept: liten pipeline

| Del | Första metod | Senare förbättring |
|---|---|---|
| Terräng | FastNoiseLite/fraktalt brus, höjdfält och rutnätsmesh | Erosion, större chunks, Terrain3D |
| Stigar/gläntor | En enkel kurva/mask som styr växttäthet | Semantiska landskapszoner, sammanhängande kartor |
| Träd | Begränsad rekursiv förgrening, 2 arter | L-system, space colonization, fler växtfamiljer |
| Löv/barr | Procedural mesh/kluster, opakt eller alpha-test, färgvariation | Egna bakade lövatlaser och mer avancerade kronor |
| Bark/jord | Få nivåer noise, UV-/världskoordinater, färg/roughness | Bakade normal/AO, triplanar-material där kostnaden tillåter |
| Placering | Seedad cellhash, mask + minimiavstånd | Poisson-disk, ekologiska regler, succession |
| Vind | Vertex-shader med TIME och fas per instans | Gustfält och plausibel grenrespons |
| Synlighet | MultiMesh per spatial grupp | HLOD, bättre culling, streaming och impostors |
| LOD | Generatorn skapar enkel och detaljerad representation | Automatisk meshförenkling och per-view impostors |

Den första implementationen bör begränsa ytan till ca **128×128 meter**, uppdelad i 16 visuella celler à 32×32 m. Det är tillräckligt för att ge upplevelsen av en skog, men lätt att benchmarka från samma kameratur. 65×65 eller 129×129 höjdfältsgrid är föreslagna startvärden, inte en fysisk naturmodell. Samma höjdfält ska ligga till grund för markens visuella mesh och för virtuell gång på terrängen. Brus utvärderas utifrån gemensamma världskoordinater så att chunkkanter möts. Ett välavgränsat första projekt kan även generera hela ytan en gång; ingen streaming behövs.

**Trädgeneratorn:** L-system är ett sätt att omskriva en symbolsträng enligt grammatik (Prusinkiewicz/Lindenmayer). En "sköldpadda" tolkar symbolerna som riktning, längd och förgrening. Det ger fraktalliknande växtstruktur ur mycket liten parameteruppsättning. [The Algorithmic Beauty of Plants](https://www.algorithmicbotany.org/papers/abop/abop.pdf) är grundläggande primärkälla. E0 behöver inte ens ett fullständigt string-rewrite-system: parametriskt rekursiva stam-/grenförlopp med begränsat djup kan vara enklare. L-system förklarar hur en familj av varianter byggs. [Runions, Lane & Prusinkiewicz – Modeling Trees with a Space Colonization Algorithm](https://www.algorithmicbotany.org/papers/colonization.egwnp2007.pdf) visar en annan forskningsmetod där grenar växer mot attraktionspunkter i en kronvolym; lämpar sig senare för träd med naturligt differentierade kronor.

Skapa en granfamilj och en björk-/lövträdsfamilj. Generera ett litet antal variantmeshar (exempelvis fyra till åtta per art, experimentparameter). Återanvänd dessa istället för att skapa en separat högpolygonmesh för varje träd. Stammens radie avtar, grenar varierar, blad/barrkluster bygger kronans siluett. Välj art och variant utifrån seed, mark och täthetsmask, inte slump beroende av vilken cell som laddas först. Trädets virtuella position och art ska vara stabila när grafikprofilen ändras.

**GPU-instancing:** Godots [MultiMesh](https://docs.godotengine.org/en/stable/classes/class_multimesh.html) gör det möjligt att rita många exemplar av samma mesh effektivt. Det är inte samma sak som compute shaders. Om alla 2048 träd är i en enda gigantisk batch kan hela batchen bli synlig även om bara ett fåtal träd ligger i synfältet. MultiMesh-instansers culling är gruppvis. Dela därför visuellt per cell, art/variant/material och LOD där det ger rimlig balans mellan batchar och synlighet. Mät draw calls; alltför många pyttesmå batchar kan också bli dyra. Använd konservativ grupp-AABB som rymmer den visuella vinden.

**Vind:** gemensam långsam rörelse i VERTEX-shader, med mjuk höjdviktning och en varierad fas/amplitud per instans via INSTANCE_CUSTOM där backend stöder beteendet. Stammens bas står still. Inga CPU-uppdateringar per löv eller barr. [Godot spatial shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html). Opaka kluster är enklast. Om blad är transparenta använd först alpha-scissor/hash där visuellt acceptabelt; stora lager alpha blend kan bli fill-rate-flaskhals. För exakt shaderfunktion, testa både GL- och RD-profiler. Ingen GPU compute är obligatorisk.

### 4.3 Detaljnivåer och impostors

LOD0: detaljerad nära modell. LOD1: förenklad stam och krona. LOD2: mycket enkel geometrimodell; nästa steg är en lokalt renderad billboard/impostor med en eller flera vinklar. En billboard kan aldrig visa full parallax nära, så håll den långt bort och överväg mjuk övergång endast om det lönar sig. Börja med två LOD och enkla kluster; impostor är ett separat försök, inte kritisk väg. Bildatlas kan bli dyr i minne och alpha-överlagring trots låg geometri. Mät faktisk kostnad före beslut.

En impostor ska skapas av **samma egna trädrecept**, renderad med virtuell kamera, inte hämtad från ett bibliotek. Rendering via Godot SubViewport/nativ rendering eller offlineverktyg kan ske efter att skogen redan är synlig. Dummy/headless renderar inte nödvändigtvis bild. [Godot HLOD](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html) och [performance MultiMesh](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html).

### 4.4 Projekt vi faktiskt kan studera och återanvända

| Projekt | Licens/status | Nyttan för E0 och senare |
|---|---|---|
| [Godot FastNoiseLite](https://docs.godotengine.org/en/stable/classes/class_fastnoiselite.html), [originalbibliotek](https://github.com/Auburn/FastNoiseLite) | MIT, etablerat/inbyggt | Terräng, täthet, materialvariation; inget extra motorberoende. |
| [Cosmo Tree Gen](https://github.com/FrogCosmonaut/cosmo_tree_gen) | MIT, WIP, Godot 4.4+ enligt repo | Direkt relevant parametrisk trädgenerator, profiler, foliage och billboard/LOD. Studera implementation; uteslut medföljande modeller/texturer ur E0, verifiera licenser/versioner innan inkorporering. |
| [EZ-Tree](https://github.com/dgreenheck/ez-tree) | MIT, JS/Three.js, dokumenterat package | Seed, artparametrar, GLB-export. Bra referens eller framtida offlineverktyg; inget JS-beroende i E0. |
| [Terrain3D](https://github.com/TokisanGames/Terrain3D) | MIT, aktiv C++ GDExtension | Avancerad höjdterräng, flera LOD, instansering och shadow impostor. [Plattformsmatris](https://github.com/TokisanGames/Terrain3D/blob/main/doc/docs/platforms.md) beskriver Compatibility från Terrain3D 1.0/Godot 4.4. Bra vid större terräng, överdimensionerat för första 128 m. |
| [ProtonScatter](https://github.com/HungryProton/scatter) | MIT, GitHub-spegel; kontrollera aktiv Codeberg-källa | Editorplacering av vegetation/rekvisita, idéer för placering. Inte runtimekrav. |
| [meshoptimizer](https://github.com/zeux/meshoptimizer) | MIT, etablerat | Meshförenkling/bearbetning och gltfpack, redan använd i Godots importprocess. |
| [godot-imposter](https://github.com/zhangjt93/godot-imposter) | MIT, Godot 4.x-plugin | Prova om egna billboardrepresentationer räcker inte. |
| [Godot-Octahedral-Impostors](https://github.com/wojtekpil/Godot-Octahedral-Impostors) | MIT, referensimplementation | Flervinkel-/djupbaserad representation; kompatibilitetstest krävs. |
| [Arbaro](https://github.com/wdiestel/arbaro) | GPL-2, äldre Java | Historiskt relevant trädgenerator; inte MVP-beroende. |
| [tree-gen](https://github.com/friggog/tree-gen) | GPL-3, Blender, forskningsnära | Referens för tillväxt; README innehåller villkor kring direkt assetförsäljning. Inte lämplig bas utan separat rättighetskontroll. |

Licens i en repo betyder inte alltid samma licens för alla exempeltexturer, modeller, AI-vikter och dataset. E0 undviker det problemet genom matematiskt skapade tillgångar. Återanvänd i första hand Godots inbyggda implementationer, och jämför existerande generatorer innan ni skriver mycket specialkod.

### 4.5 Receptfamiljen, inte fem separata spel

| Biotop | Samma generatorer | Ändrade receptparametrar |
|---|---|---|
| Nordisk skog | Terräng, träd, ströobjekt, markmaterial | Gran/björk, gles stubbvegetation, mosspalett |
| Park | Detsamma | Plattare terräng, gångvägskurvor, lägre täthet, ordnad placering |
| Djungel | Detsamma | Fuktmask, breda kronor, flera lager, stark grön variation |
| Vinterlandskap | Detsamma | Lövandel, snötäcke/material, ljus, vind och färgpalett |
| Trädgård | Detsamma | Kontrollerade planteringszoner, mindre växtfamiljer, grus/sten |

Det krävs nya parametriska artfamiljer för verklig botanisk variation, men inte en ny grafikmotor eller världsgenerator per miljö. Börja gärna med en enkel JSON-typ med seed, grid, artmix, täthetsparametrar, markpalett och ljus/vind. Användarens framtida instruktion "Gör det till vinter" ska bli en begriplig förändring av receptets årstid, inte en total kodomskrivning. Exakt version av generatorn bör sparas när receptet börjar arkiveras.

### 4.6 Minsta leverans till Codex

Ett nytt fristående projekt, exempelvis `worldscript-forest`. Inga ändringar eller integrationer i befintliga projekt. Förslag på absolut minsta struktur (H):

```text
worldscript-forest/
  project.godot
  main.tscn
  forest.gd          # samordnar skapande av scen och virtuella celler
  terrain.gd         # seedat höjdfält och mesh
  trees.gd           # återanvändbara artfamiljer och variation
  forest.json        # en testbar recipe, ingen generell DSL
  materials/         # egna Godot-resurser och max få shaders
  README.md
  tests/             # data- och determinismprov
  benchmarks/        # körinstruktion, resultat och bilder
```

Håll det gärna ännu mindre om en enda scen och ett fåtal script räcker. Börja med en Godot 4.6.x pinned release (välj exakt patch efter kompatibilitetsprov), GDScript, Compatibility, och inga Python-, Blender-, npm-, SDK-, AI- eller GDExtensionkrav. Skapa först höjdfält, en kamera, ett träd, en stam/krona. Därefter 128 träd, en stig, variation, skuggor och vind. Lägg till flera kvalitetslägen och mätning först när scenen syns. Ändra ett led i taget, spara bilder före/efter.

**Klart när:** skogen visas offline från en ren export, utan externa assets, AI eller det gamla projektet; tre seeds skapar olika sammanhängande skogar och samma seed ger samma kanoniska layout i samma generatorversion. Enkel kamera/utforskning, valbar seed, Low/Medium och fullskärm ska fungera med vanliga kontroller. Minst tre fasta kameravyer, logg på HP, dokumenterad kontroll av att inga beroenden kräver nät. 30 FPS är första föreslagna målet vid 1024×768, 60 FPS stretch. Inga krav på 4K. Resultaten ska visas även om de är sämre än förväntat.


## 5. Grafik som automatiskt anpassar sig

**En värld, flera visuella tolkningar** är fortfarande ett centralt beslut. Låt recepten definiera föremålens avsikt (art, dimensioner, placering och logiska identitet), och rendererprofilen bestämma representationen. En björk på Low är fortfarande samma björk som på High. Om den har en betydelse i ett virtuellt pussel får den inte försvinna ur spelreglerna när grafiken sänks.

| Egenskap | Low | Medium | High | Ultra |
|---|---|---|---|---|
| Basrenderare | Compatibility | Compatibility/Mobile | Mobile/Forward+ | Forward+ om testad |
| Render scale | 0,75–1,0 | 1,0 som start | 1,0 | 1,0/högre efter mätning |
| Geometri | LOD tidigt, enkla kronor | Mellan-LOD, chunk MultiMesh | Fler närdetaljer | Detaljer vid hög kapacitet |
| Ljus/skugga | En sol, kort skuggavstånd; bakad där statiskt | Dynamiska solskuggor, occlusion | Fler relevanta ljus/prober | Avancerad GI, SSR/volymdimma när möjligt |
| Material | Enkla färger/normal, bakad AO | Procedurala detaljer/PBR | Mer detalj, bättre reflektion | Komplexa shaderdelar där det ger skillnad |
| Distanstextur | Enkel lågpoly eller billboard | Impostor på långt avstånd | Geometri längre ut | Fler vinklar/detaljer |
| Animation | Reducerad dekorativ uppdatering | Normal | Fler kosmetiska animationer | Hög detalj |
| Ljud | Grundläggande stereo/spatialt | Fler atmosfärlager | Rumsprofiler/fler cosmetic voices | Frivillig geometrisk akustik |
| Logik och sparning | Identisk | Identisk | Identisk | Identisk |

Skala aldrig ned verksamhetskritisk visuell återkoppling, tillgänglighet, instruktioner, viktiga ljud eller logiska kollisioner för att vinna FPS. Low betyder inte att ett spel måste se oavsiktligt mörkt eller fult ut. Samma atmosfär bör eftersträvas med enklare medel.

### Vad kan bakas i förväg?

| Funktion | Förberäknat alternativ | Begränsning |
|---|---|---|
| Belysning | Godot LightmapGI med andra UV-kanaler; offline-/rumsmodulbake | Statisk; baking kräver RenderingDevice, själva kompatibilitetsrenderingen kan läsa lightmaps. Kräver tid och disk. |
| Skuggor | Bakade AO-/ljuskartor, enkla blob-skuggor | Flyttade objekt behöver annan, dynamisk approximation. |
| AO | Vertexfärger, AO-textur, gemensamma material | Är inte full global illumination; lokala ändringar speglas inte automatiskt. |
| Material | Baker från noise, normal, packed ORM, mipmaps, atlas | Byt shaderberäkning mot minne/cache. Kontrollera komprimering och övergångar. |
| Reflektioner | Sky/probe-cubemaps | Reflektioner representerar inte perfekt aktuell scen; uppdateringskostnad. |
| Geometri | Generatorn skapar LOD-varianter, meshoptimizer/glTF-import | LOD minskar trianglar men inte nödvändigtvis draw calls. |
| Animation | Förbered animation clips, loopar och spriteatlaser; skelettblend runtime | Spelhändelser får inte vara beroende av bildvisningsfrekvens. |
| Ljud | Syntetisera lokala wav/ogg-loops, reverbprofiler | Avancerad akustik kräver dynamisk approximering. |
| Sprites | Virtuell ortografisk kamera renderar egna 3D-recept till 2D-atlas med pivot | Separat logisk interaktion och kollisionsrepresentation behövs. |
| Impostors | Flera kameravinklar per genererad modell | Dyr atlas/overdraw ibland; fel nära kameran. |

Källor: [LightmapGI](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_lightmap_gi.html), [ReflectionProbes](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_reflection_probes.html), [Standard/ORM-material](https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html), [mesh-LOD](https://docs.godotengine.org/en/stable/tutorials/3d/mesh_lod.html), [texture import](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_images.html), [occlusion culling](https://docs.godotengine.org/en/stable/tutorials/3d/occlusion_culling.html), [AnimationMixer](https://docs.godotengine.org/en/stable/classes/class_animationmixer.html), [AudioStreamPlayer3D](https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer3d.html).

För en äldre dator med gott om diskyta kan en bakad miljö bli visuellt övertygande utan realtidseffekt för varje detalj. För E0 utomhus med dagsljus och vind är en dynamisk enkel sol, materialvariation och lågpolygeometri ändå en bättre start än ett bakningssystem. Den senare Creator kan generera bakade rum medan Player läser dem, men användaren måste kunna spela ett rum även innan bakningen är färdig.

### Enkel men robust automatisk kvalitetsstyrning

Godot har [resolution scaling](https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html) och [performance monitors](https://docs.godotengine.org/en/stable/classes/class_performance.html), men vissa monitorer är debug-only och metoder som FSR2 kräver specifik renderer. Guldkornen är de redan befintliga verktygen: sänk intern upplösning, justera visuella LOD, skuggavstånd och kosmetiska partiklar. Gör det bara när en mätserie visar en GPU-/CPU-/minnesflaskhals. Byt renderer vid omstart, inte genom ett osäkert runtimebyte av backend. Hysteresis (nedväxling först efter flera dåliga mätfönster, uppväxling först efter längre stabilt utrymme) undviker att bildkvaliteten pendlar.

Förslag efter E0: om GPU är begränsningen prova skuggbudget och render scale; om CPU är begränsningen undersök draw calls, scriptkostnad och kosmetisk animation; vid VRAM-brist minska texture residency/visuella LOD. Om samtliga är låga men användaren ändå upplever hack, granska synkrona laddningar/shaderkompilering. Logga varje automatiskt profilbyte med orsak. Mät om A/B/A med samma kameratur. Första versionen behöver en profilmeny, inte en AI som beslutar om grafik.

Nya datorer ska kunna återskapa en finare presentation från ursprungsreceptet. Behåll samtidigt minst en spelbar bakad fallback och den generatorversion som faktiskt skapade det sparade spelet. Att uppgradera grafiken är ett nytt visuellt revisionsval, inte ett automatiskt byte av den gamla världens seed.



## 6. Projektorn, generella kontroller och befintlig programvara

### 6.1 Gör projektorn till en presentationsyta, inte en begränsning

I Jimmys praktiska miljö är 1024×768 en 4:3-yta, och den separata monitorn kan användas för Creator/UI. Det ska gå att spela utan att använda mus/tangentbord på skrivbordet. Valbar målskärm, helskärm/borderless, responsiva menyer, återgång till första skärmen och controllerbaserad navigering är viktigare än en egen hårdvaruabstraktion.

Godot [Window](https://docs.godotengine.org/en/4.6/classes/class_window.html), [DisplayServer](https://docs.godotengine.org/en/4.6/classes/class_displayserver.html) och [kommandorad](https://docs.godotengine.org/en/4.6/tutorials/editor/command_line_tutorial.html) dokumenterar val av screen, fullscreen och fönster. På X11/Windows/macOS kan fönsterplacering fungera programmässigt; Godot 4.6 anger begränsning för att flytta fönster till vald skärm på Wayland, och exklusivt läge kan hanteras annorlunda. Erbjud därför både en valmeny och manuell fallback. Lagra användarens val som preferens, inte en hårdkodad skärmsiffra. Rendera som default endast en tung 3D-vy, inte två parallellt. Fixa aspect ratio med responsiv UI, expand/keep eller letterbox; sträck aldrig 16:9-spel till 4:3 utan avsikt. [Multiple resolutions](https://docs.godotengine.org/en/4.6/tutorials/rendering/multiple_resolutions.html).

Använd [InputMap](https://docs.godotengine.org/en/stable/classes/class_inputmap.html) och [Godot controller support](https://docs.godotengine.org/en/stable/tutorials/inputs/controllers_gamepads_joysticks.html). Definiera neutrala namngivna spelarhandlingar, exempelvis meny navigera, välj, tillbaka, förflytta, interagera, pausa; mappa Xbox/PlayStation/tangentbord separat. Controllerdata kan följa SDL:s mappningsdatabas ([SDL_GameControllerDB](https://github.com/mdqinc/SDL_GameControllerDB), Zlib). Godot erbjuder även GUI-tillgänglighet via AccessKit i senare 4.x; textstorlek, svenska undertexter, hög kontrast, tydliga val, möjlig ommappning och manuell fallback ska vara konkreta krav. [Godot UI](https://docs.godotengine.org/en/4.6/tutorials/ui/creating_applications.html). Fristående virtuella spel enbart.

### 6.2 Read-only verifiering av befintliga repos

Jag har nått båda repos via GitHubs läsgränssnitt. Metadata bekräftar att de är publika och har main som default branch. Kontrollerna nedan är avgränsade till övergripande generisk appstruktur, skärm och dokumenterade dependencies. Ingen specialfunktion för fysiska vapen eller fysisk detektion har granskats. Ingen kod skickad, modifierad, klonad eller körd.

| Repository | Direkt verifierat | Slutsats för separat WorldScript |
|---|---|---|
| [skjutbana, dev README](https://github.com/jwestholm/skjutbana/blob/dev/README.md) | README anger Python 3.10+, Pygame och generella beroenden. Dokumenterar bl.a. projektion med fallback-fönster och skrivbordsvy. `config.py` beskrivs som skärm, FPS och sökvägar. Repo-main visar app/scen-, content- och assets-mappar. | Ta med generella erfarenheter kring fönsterbeteende, projektorbortfall och tydliga användarinställningar till den **fristående** prototypen. Ingen import av den gamla appen eller dess interna specialfunktioner. |
| [skyttegrav repo](https://github.com/jwestholm/skyttegrav), [dev requirements.txt](https://github.com/jwestholm/skyttegrav/blob/dev/requirements.txt) | dev anger Pygame ≥2.6,<3 och ModernGL ≥5.13,<6. Main har assets, tests samt generella textur- och GLSL-relaterade filer. README.md på dev/main gick inte att läsa som sådan. | Bekräftar att Jimmy redan arbetat med Python/GL. Godot har mycket av den generella renderingsfunktionaliteten. Reflektera över generella procedurala material och prestandalärdomar, inte portning av det specifika spelet. |

Kodens interna generella input, ljuduppspelning, spelhantering och diagnostik har inte fullständigt granskats. Vi kan konstatera att dokumenterad struktur finns; vi har inte verifierat vilka generiska moduler som är tillräckligt fristående för att återanvändas. Inga påståenden om ABI-, protokoll- eller kodkompatibilitet utan en separat behörig, avgränsad granskning av isolerade generella bibliotek. Publikt GitHub-repo betyder inte automatiskt att allt innehåll har en återanvändningslicens; egen kod av upphovsmannen kan självklart hanteras av honom. **Första skogen ska inte bero på något av dessa repos.**

### 6.3 Externa applikationer – håll första gränssnittet enkelt

| Alternativ | Fördel | Nackdel och när det behövs |
|---|---|---|
| Processargument + lokala filer | Minsta möjliga coupling, fungerar offline och cross-platform | Ingen interaktiv svarskanal. Räcker för att starta en fristående virtuell värld från Creator/launcher. |
| JSON-RPC 2.0 över WebSocket loopback | Standardformat, request/response, events kan definieras separat, cross-platform | Behöver lokal autentisering, storleksgränser och timeout. Först när levande, benign innehållshantering behövs. |
| Raw TCP + JSON | Enkel transport, Godot har TCPServer | Egen meddelanderam/framing och felhantering krävs, bindning måste vara explicit. |
| Unix domain socket | Lokal åtkomstkontroll, Linux-fokus | Mindre portabel; extra integrationskod, Python asyncio Unix-metoder saknar Windows-stöd. |
| Meddelandekö (lokal/extern) | Varaktiga distribuerade jobb | Driftbörda, överdimensionerat före flera processer och växande jobbvolym. |
| In-process native plugin | Hög prestanda för nödvändiga motornära funktioner | Binärer per OS/CPU/motorversion, risk för krasch och versionslås. |

[JSON-RPC 2.0](https://www.jsonrpc.org/specification), [Godot WebSocketPeer](https://docs.godotengine.org/en/4.6/classes/class_websocketpeer.html), [Godot WebSocket](https://docs.godotengine.org/en/stable/tutorials/networking/websocket.html), [Python asyncio platform support](https://docs.python.org/3.12/library/asyncio-platforms.html) beskriver respektive teknik. Rekommendationen är **ingen server alls i E0**. Senare kan fristående Creator/Player kommunicera via en minimal gränsyta för vanlig innehållshantering, exempelvis lista virtuella världar, öppna vald spelvärld, pausa eller ställa presentation/undertexter. Inga godtyckliga filvägar, shellkommandon, kod eller fysisk funktionskoppling. Begränsade, validerade meddelanden, loopback och lokal sessionstoken först om ett livegränssnitt faktiskt införs.



## 7. Spelglädje och en katalog med 44 återanvändbara förmågor

En värld är inte ett spel bara för att den är snygg. WorldScript måste hitta den korta loopen mellan användarens beslut, respons och belöning. [MDA, originalartikeln (AAAI 2004)](https://aaai.org/papers/ws04-04-001-mda-a-formal-approach-to-game-design-and-game-research/) skiljer regler/mekanik, de dynamiska mönster som uppstår och spelarens upplevelse. Steve Swinks [Game Feel](https://shop.elsevier.com/books/game-feel/swink/978-0-12-374328-2) fokuserar på kontroll, upplevd rumslighet och polish. Det är inte mängden proceduralt innehåll som avgör spelglädjen, utan hur bra interaktionen känns.

Exempel: ett ballongfärgmatchningsspel med handkontroll, tydlig vald ballong, snabb liten uppskalning när spelaren väljer rätt, behagligt ljud, stigande poängvisning och en enkel omstart kan vara roligare än en helt fotorealistisk cirkus utan återkoppling. Spelmekaniken får inte vara beroende av den kosmetiska animationen. Händelsen som ger poäng ska vara korrekt även om partiklar är avstängda.

### Katalog, prioriterad efter återanvändning

**P0 (27 prioriterade förmågor, börja med den del som demonstrationen behöver):**
1. Starta runda.
2. Pausa.
3. Fortsätta.
4. Starta om.
5. Avsluta.
6. Timer.
7. Poäng.
8. Räknare.
9. Flaggor/tillstånd.
10. Mål/slutvillkor.
11. Låsa upp.
12. Förflytta.
13. Fokusera/markera.
14. Interagera.
15. Samla.
16. Släppa.
17. Aktivera.
18. Öppna/stänga.
19. Placera.
20. Highlight.
21. Visa instruktion.
22. Visa resultat.
23. Visuell progressindikator.
24. Spela ljud.
25. Animera.
26. Virtuell kollisions-/kontaktregel (motorns normala spelkollision).
27. Enkel sammanhängande rundprogression.

**P1 (17 utökningar först efter bevisad återanvändning):**
28. Inventarium.
29. Inspektera.
30. Sortera/matcha.
31. Kombinera.
32. Sekvens/mönster.
33. Aktivitetszon/utlösare.
34. Dialog och val.
35. Scenbyte.
36. Slumpordning.
37. Viktad variation.
38. Fördröjning/debounce.
39. Kameratransition.
40. Partiklar.
41. Valfri controllervibration.
42. Sparpunkt/återställning.
43. Combo och poängmultiplikator.
44. Svårighetsprofil/progressionsbelöning.

Dessa är användarorienterade förmågor, inte en lista med 44 API-kommandon som måste kodas separat. En combo kan exempelvis byggas av timer, räknare och en poängregel. En låst dörr kan byggas av tillstånd, villkor och aktivera. Många finns redan genom Godot-signaler, AnimationPlayer, Tween, InputMap, UI, ljudbussar och fysik. [Tween](https://docs.godotengine.org/en/stable/classes/class_tween.html), [input examples](https://docs.godotengine.org/en/stable/tutorials/inputs/input_examples.html) och [audio buses](https://docs.godotengine.org/en/stable/tutorials/audio/audio_buses.html) dokumenterar konkreta komponenter.

### Ett mekanikbibliotek, många neutrala spel

| Speltyp | Kärnkombination | Variation med parametrar |
|---|---|---|
| Tivoli/färgmatchning | Välj, matcha, timer, poäng, återkoppling | Färgkontrast, rörelsehastighet, storlek, varaktighet |
| Pussel | Samla, kombinera, öppna, flagga | Ordning, antal ledtrådar, lösningsstruktur |
| Utforskning | Förflytta, inspektera, samlingsmål | Seed, karta, gläntor och upptäckter |
| Skräck/mystik | Utforskning, dialog, ljus/ljud, händelse | Tempo, atmosfär, osäkerhet, pussel utan krav på fysisk realism |
| Fysikbaserat spel | Flytta, placera, kollidera, rätt tillstånd | Massa, lutning, studs, balans och nivålayout |
| Rytm/mönster | Timingfönster, sekvens, score, combo | BPM, mönster, tydliga visuella alternativ |

**Experiment 1:** ett enkelt virtuellt ballongfärgspel (markerings-/valspel) med 30–120 s rundor och poäng för rätt val. Justera hastighet utifrån parametrar, inte oinskränkt AI. En annan spelidé är en skog med tre upptäckbara föremål som ska placeras i en glänta. Båda använder samma grundläggande runda, mål, feedback och state transitions. Bevisa återanvändning med två olika speltyper innan ett eget större regelspråk införs.

### Testa upplevelsen systematiskt

- Onboarding: kan en ny spelare förstå målet på ungefär 15 s (föreslaget mål)?
- Spela 3–5 pilotspelare i ett A/B-test med samma seed och regler men olika feedback. Variera ordningen och observera vilka som vill spela igen, var de tvekar och om de kan förklara målet.
- Fråga i enkel svensk enkät om kontroll, tydlighet, återkoppling, utmaning och nyfikenhet. [Player Experience Inventory (PXI)](https://playerexperienceinventory.org/instrument) kan inspirera frågorna; kalla inte ett eget kort formulär den validerade fullständiga PXI-skalan.
- Mät tid till första lyckade handling, tid att starta om, slutföranden, frivilliga omspelningar, eventuell input→synlig återkoppling inom själva virtuella applikationen, och frame time. Statistik betyder inte automatiskt kul; en hög slutförandeandel kan också betyda att spelet är för lätt.
- Erbjud remapping, reducerad rörelse, separat ljudnivå, form/text utöver färg och inställbar svårighetsnivå där relevant. [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/basic/).

Regeltester: samma händelse ger poäng exakt en gång, paus fryser logisk timer rätt, felaktig regel avvisas, omstart återställer, vinst/förlust har entydigt sluttillstånd, offline play med annan visuell profil ger samma logiska resultat. Godots [officiella demo-projekt](https://github.com/godotengine/godot-demo-projects) (kontrollera per demos licens), [GUT](https://github.com/bitwes/Gut) MIT Godot 4/9.x, och [gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) MIT är bra referenser när testsviten börjar växa. För E0 räcker några små egna dataassertioner; importera inte två kompletta testframeworks.

Dynamic difficulty är senare ett kontrollerat designverktyg, inte dold självlärande manipulation. Låt spelaren välja svårighetsprofil och be Creator föreslå tydliga ändringar ("långsammare och större föremål"; "fler gläntor och tydligare ledtrådar"). Bevara regler under ett pågående benchmark eller en jämförbar runda. Variera seed och ordning för replayability när mekaniken redan är rolig.


## 8. Användarupplevelsen: från tanke till färdigt spel

Det här är egentligen produkten. Att spelmotorn kan generera en fri värld är värdelöst om Jimmy måste förstå GDScript, YAML, objekt-ID och generatorversion för att be om en förändring.

### 8.1 Förslag till Creator-skärm

- **Första menyn:** Skapa nytt, Spela senast, Mitt spelbibliotek, Inställningar.
- **Skapa:** en enkel chatt med textinmatning och framtida mikrofonknapp; bredvid en spelbar förhandsvisning. På separat skärm visas bara spelvärlden och eventuellt en liten kontrollmeny om användaren öppnar den.
- **Under preview:** en tydlig rad med Spela, Pausa, Ångra, Gör om, Jämför, Spara och Spara som nytt.
- **Vid ändring:** erbjud små tydliga förslag i naturligt språk. Visa skillnad just där den märks: "Hastigheten sänks från normal till lugn. Musik och poäng är oförändrade."
- **Vid misslyckande:** visa begripligt problem och behåll senaste spelbara version. Ingen stacktrace på projektorn; diagnostik i separat Creator-logg.
- **Spelbibliotek:** titel, omslagsbild från spelet, kort beskrivning, kategori, senast spelat, spelbar status och favoriter. Sök på "tivoli", "skog", "förra veckan" oavsett vad interna filnamnet heter.

**Konversationsexempel:**

> Jimmy: Skapa ett tivolispel med ballonger.

> Creator: Klart att provspela. Matcha de färgade ballongerna med kontrollerna. Rundan är två minuter.

> Jimmy: Det är för svårt.

> Creator: Jag har gjort rörelserna lugnare och förbättrat färgmarkeringarna. Provspela den nya versionen.

> Jimmy: Byt till en gammaldags cirkusmiljö.

> Creator: Spelreglerna är oförändrade. Cirkusmiljön är enkel än så länge; dekor och material förfinas i bakgrunden.

> Jimmy: Ångra den senaste ändringen.

> Creator: Den tidigare miljön är tillbaka. Dina spelregler är kvar.

> Jimmy: Spara som ett nytt spel.

> Creator: Sparat i ditt spelbibliotek. Vilket namn vill du ge det?

Här är dialogen en designmålbild, inte en implementerad AI-funktion. "Gör det roligare" är ett otydligt önskemål. Creator kan föreslå två konkreta förbättringar (mer responsiv återkoppling eller mer variation), eller tillämpa ett lätt ångerbart, transparent standardförslag. Det behöver inte be användaren välja ett tekniskt parameternamn. Först när tolkningen är tillräckligt säker får en ändring ske.

### 8.2 Ändringar som tål omstart

Börja med ett vanligt filbaserat snapshotflöde, inte en distribuerad databasmotor:
1. Sparad och validerad aktiv revision.
2. En föreslagen ändring med basrevision och dokumenterad avsikt.
3. Validator för kända förmågor, typer, gränsvärden och referenser. Om det saknas förmåga: förklara begränsningen, erbjud en närliggande lösning eller skapa ett separat utvecklingsuppdrag, inget godtyckligt kodhotpatch.
4. Redigeringspreview använder en kopia av spelvärlden.
5. Vid godkänd ändring skriv ett nytt komplett manifest/snapshot till tempfil och byt revision genom ett verifierat atomiskt filbytesflöde. Spelbar gammal revision sparas. Håll t.ex. senaste tio ändringar, antal är en designparameter.
6. Ångra och gör om väljer tidigare snapshot; nytt spel får eget ID och hänvisning eller kopia av relevant innehåll. Gamla revisioner skrivs inte tyst över.
7. Om bakgrundsgenerering avbryts eller en ny instruktion kommer emellan märks jobbet med basrevision. Ett sent resultat får inte ändra den nyare versionen automatiskt.

Godots [UndoRedo](https://docs.godotengine.org/en/stable/classes/class_undoredo.html) lämpar sig för den lokala UI-sessionen men är inte ensam ett beständigt versionssystem. [JSON Patch RFC 6902](https://www.rfc-editor.org/rfc/rfc6902) är en möjlig intern inspiration för jämförda och validerade ändringar; ge inte språkmodellen obegränsade fil-/JSON-sökvägar. När biblioteket blir stort och fler samtidiga jobb behövs kan [SQLite atomic commit](https://www.sqlite.org/atomiccommit.html) ge bättre beständig transaktionsgaranti. Bygg inte SQLite/CAS/event sourcing i E0 bara för att v3 beskrev det.

Ändringshistorik gäller själva skapade spelet, medan Player har separata sparade spelomgångar. Ångra en texturändring ska inte godtyckligt återställa spelarens inventarium. Logiskt inkompatibla regeländringar ska erbjuda ny spelversion eller tydlig omstart.

### 8.3 Språkmodell utan låsning

I en första skapandeloop ska samma validerade funktion kunna anropas från ett manuellt formulär, en enkel svensk kommandotolk eller en valfri LLM. Ett kontrollerat kommando som "byt miljö till vinter" behöver kanske bara matchas i en katalog. Prova detta helt utan LLM. För fri text kan språkmodellen mappa avsikt till kända parametrar/operationer; den får inte skriva eller exekvera godtyckliga instruktioner i spelmotorn. En enkel lokal textmodell eller en frivillig molnagent används i Creator, aldrig nödvändig i Player.

Tidigare v2:s integrationer med Codex/Claude och andra valfria verktyg är fortfarande relevanta för utvecklingsarbete. Håll isär personlig utvecklarprenumeration, API-betalning och distribution till andra. Ingen påstådd rätt att bädda in privat prenumeration som produkttjänst. Ingen obligatorisk API-debitering för färdigt spel eller E0. Svenska talfunktioner kan senare införas som push-to-talk och valbar textfallback; verifiera svenska kommandon och att användaren kan upptäcka/motsäga felaktig transkribering före commit.

## 9. Tid till första spelbara resultat

WorldScript ska optimera **time to first playable**, inte enbart tid till vackert slutresultat. Traditionella projekt har redan gråboxning/blockout: testa flödet med primitiver och förbättra grafiken efterhand. Överför principen till den konversationella världen.

| Fas | Vad användaren ser | Vad motorn gör |
|---|---|---|
| 0. Tolkning | "Skapar en enkel miljö" | Väljer befintlig mall/förval och kända parametrar |
| 1. Första spelbara | Primitiver, enkel ljussättning, fungerande regler | Genererar minimalt skelett, binder spelregler och kontroller |
| 2. Förfining | Den enkla versionen kan fortfarande spelas | Bygger/laddar tyngre visuella tillgångar asynkront |
| 3. Validering | "En ny visuell version är färdig" | Testar budget, format, referenser, bilder och att regler inte ändrats |
| 4. Byte | Ny godkänd grafik visas vid lämplig brytpunkt | Aktiverar visuell revision atomärt, sparar föregående |
| Fel | "Förfining misslyckades; du kan fortfarande spela" | Kassera eller lägg resultat åt sidan, behåll stabil revision |

Godot [background loading](https://docs.godotengine.org/en/stable/tutorials/io/background_loading.html) gör att resurser kan laddas med tråd; kontrollera status innan get, annars kan det fortfarande blockera. CPU-generatorer kan i avancerad implementation förbereda bufferdata asynkront, men scenresursinstallation och GPU-upload behöver budget och motorns trådregler. Lägg inga tunga jobb under varje frame. Börja synkront om E0 är liten och mät startup först. Asynkronitet är ett verktyg för en uppmätt väntan, inte ett självändamål.

Väsentlig skillnad mot progressiv rendering i bildsyntes: här måste **spelet som spelas fortsätta gälla**. Att ersätta en placeholder med en fin modell får inte ändra ett logiskt mål, placering, navigerbarhet, poäng eller viktiga kollisionsgränser. Om en ny geometri behöver ändra sådant är det en ny logisk revision som spelaren väljer.

Mät två separata tider: request→first playable och request→full quality. Förslag: cached enkel värld ska kunna vara spelbar på <5 s, en större ny förfining får ta längre tid så länge användaren kan spela och förstår status. Detta är inte ett uppmätt värde från GTX 1070. Följ upp p95-frametime under bakgrundsarbete och om det går att avbryta/ångra utan tillståndsförlust. På fyrtrådig CPU kan ett enda väntande jobb vara bättre än en massiv agentpool.


## 10. Creator, Player och distribution

### 10.1 Samma kodbas, två olika produkter

| WorldScript Creator | WorldScript Player |
|---|---|
| Skapa spel, konversation, edit/preview, bibliotek | Spela, pausa, spara omgång, välj spelpaket |
| Tillval: Codex/Claude/lokal AI som auktoriserat verktyg | Ingen språkmodell eller API |
| Bygger procedurala assets, validerar recept, testar, exporterar | Läser kända data och lokala tillgångar |
| Behåller redigeringshistorik och källrecept | Särskilda player-saves, grafik- och kontrollerpreferenser |
| Kan ha utvecklingsverktyg i separat installation | Kräver inte Python, Blender, Ollama eller agentlicens |

Inför två lägen i samma Godot-kodbas när Creator faktiskt behövs. Separata exportpresets/produktbundlar kan då exkludera utvecklingsverktyg, promptloggar, credentials och privata assets från Player. Flera kodbaser är inte nödvändiga. Godot stöder [Linux export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_linux.html), [Windows export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_windows.html) och [kommandorad/headless export](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html). Testa exporterna på faktiska respektive OS med rätt arkitektur. En exporterad självständig spelbinär är senare ett alternativ till biblioteksspelaren; båda kan bära samma datapaket.

### 10.2 WorldScript-paket (förslag, inte formatstandard ännu)

E0 behöver bara en JSON-receptfil och Godots normala export. När två olika spel behöver kunna delas, lägg till ett enkelt `.wsp` (ZIP-baserat dataformat) med:

- manifest: formatversion, game ID, namn, genre, minsta Player-version, visuella profiler och förekommande kapabiliteter;
- validerade recept/spelparametrar, stabila referenser och seed/generatorrevision;
- genererade tillgångar i tillåtna format, exempelvis PNG, GLB och ljud; varje fil med hash och storleksbudget;
- licensmanifest om källor, upphovsperson, version, tillstånd och attribution; inga medföljande privata data, AI-nycklar eller promptloggar;
- separat player-save i lokal användarmapp. Spelpaketet ändras inte vid sparning av en runda.

Okända paket måste valideras. Skydda mot ZIP path traversal, symlinks, resurs-/dekompressionsbomber, okända dataformat och oönskad exekverbar kod. Tillåt storleksgränser och kända operationer. [Godot runtime file loading](https://docs.godotengine.org/en/stable/tutorials/io/runtime_file_loading_and_saving.html). Godots [PCK/ZIP pack](https://docs.godotengine.org/en/stable/tutorials/export/exporting_pcks.html) är lämpligt för **betrodda** egna exportpaket och uppdateringar; load_resource_pack kan ersätta egna resurser. Det är därför inte i sig en säker sandbox för osignerat tredjepartsinnehåll. PCK-export är inte nödvändigtvis bitdeterministisk; byggda artefakter och manifest sparas när reproducerbarheten kräver det.

Skapa inte ett stort versionsprotokoll före första paketet. Start med schema 1, låt läsaren avvisa okänd inkompatibel major version och inkludera en enkel migrerare när version 2 faktiskt finns. Spara alltid ospecificerade ursprungsfiler som backup vid migration. Uppdatera Player separat från sparade spel. Testa gammalt paket i ny Player, nyare oanpassat paket i gammal Player (tydligt avvisat), samt offlineinstallation på en ren dator.

### 10.3 Framtida distribution

Linux och Windows x86-64 först. Det är fullt möjligt att distributera ett Godot-spel som fristående applikation med tillgångspaket. Som produkt kan man senare välja en gratis WorldScript Player med valbara spelpaket, och separat Creator, eller exportera varje spel fristående. För itch.io finns [officiell butler-publicering](https://itch.io/docs/butler/), för Steam [Steamworks – onboarding](https://partner.steamgames.com/doc/gettingstarted/onboarding) och [SteamPipe](https://partner.steamgames.com/doc/sdk/uploading). Det är distribution, inte ett obligatoriskt runtimeberoende. Kontrollera gällande avgifter, licenser, plattformskrav och kontoavtal när en release närmar sig; det görs ingen publicering eller betalning nu.

En offlineinstallation måste innefatta den faktiska motor/exportbinären, nödvändiga bibliotek och tillgångar och eventuellt en dokumenterad OS-prerequisite, inte bara ett recept som kräver nedladdning för att starta. Först när E0 och E1 har testats på flera datorer kan vi säga vilka plattformar som verkligen stöds.


## 11. Benchmark- och verifieringsplan – WorldScript Bench 0

Den här specifikationen kan Codex senare implementera i det nya fristående testprojektet och köra på HP:n. Det innebär ingen installation, inget drivrutinsbyte och inga mätningar nu. Testet avser endast den virtuella skogen, vanliga kontroller och neutrala spelregler.

### 11.1 Mät vad som faktiskt körs

Inventera separat, innan själva benchmarken: CPU-flaggor/antal trådar, RAM och swap, diskfriyta, OS/kärna, GPU och driver, GL-reported renderer/version, Vulkan device/API-version/featurestöd, bildskärmsläge och Godot-release/build. Verktyg om redan installerade: `lscpu`, `free`, `df`, `nvidia-smi`, `vulkaninfo --summary` ([Khronos Vulkan-Tools](https://github.com/KhronosGroup/Vulkan-Tools), Apache-2.0) och `glxinfo -B`. Rapportera saknade verktyg i stället för att ändra systemet utan anledning. Verifiera att motorn faktiskt kör på GTX 1070 och inte llvmpipe/software fallback.

Godots [CLI docs](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html) anger `--rendering-method gl_compatibility|mobile|forward_plus` och `--rendering-driver`. Logga verkligt vald method/driver med [RenderingServer](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html) `get_current_rendering_method()` och `get_current_rendering_driver_name()`; fallback kan annars dölja en verklig inkompatibilitet. Rapportera version/profil/seed och hash av data, exakt vad som kördes.

### 11.2 Prioriterad matris, inte en kartesisk explosion

| Pass | Scenario | Varför |
|---|---|---|
| A0 | Minimal scen, tom terräng och kamera, GL, 1024×768 | Baslinje; motorkostnad och faktiskt API |
| A1 | 128 träd + enkel mark, GL, 1024×768 | Första nyttiga skog, visuell kontroll |
| A2 | 512 träd, två artfamiljer, varianter/LOD, GL | Ett ambitiöst men mätbart föreslaget baseline-dataset |
| A3 | 2048 träd, samma 128×128 m eller separat dokumenterad större yta | Skalningstest, inte påstående om 2048 träd med bra FPS |
| A4 | A2 med 0/2500/10000 dekorativa marktäckeskluster, vind av/på, skuggor av/på | Isolera overdraw, vertexarbete, skugga och drawcallkostnad; en förändring i taget |
| B0 | A2 samma seed, Low/Medium/High/Ultra på kompatibla renderare | Verifiera att identitet och layout inte ändras, jämför profilkvalitet |
| B1 | A2 same profile, 1024×768/720p/1080p/4K offscreen eller fönster där möjligt | Pixelberoende, separat från UI-format och faktisk projektorupplösning |
| B2 | A2 GL/Mobile/Forward+ native med verklig driver verifierad | Backendval. Hoppa över osupporterade, dokumentera felet. |
| C0 | A/B med respektive LOD, valfri impostor och batchstorlek | Mät faktisk förbättring, inte bara trianglar |
| C1 | Identisk scen med 0 vs en bakgrunds-CPU-generator; separat frivilligt AI-prov efter E2 | Undersök resurskonflikt utan att göra AI obligatorisk |
| D0 | Tillgänglig annan Windows/Linux-dator, samma paket | Smoke test, visuell och logisk jämförelse |
| D1 | Senare iGPU/ARM/Mac/Android/web | Endast om plattform är relevant och faktiskt testbar |

A2 är ett dataset med 512 logiska träd, inte ett krav på 512 unika högpoly-modeller. A1/A3 är olika benchmarkscener. När A2 körs i Low och Ultra får inte träden försvinna ur den logiska layouten, även om något renderas med enklare modell eller dekorativa blad reduceras. Välj cirka 4–8 varianter per art för E0. Logga faktiskt antal träd, grupper, meshprimitiv, material och skuggade objekt. Antalet dekorativa marktäckeskluster är en lastparameter och inte obligatorisk för slutligt utseende.

### 11.3 Mätprotokoll

1. Exportera release/standalone (inte bara Godot-editorns debugvy). Samma scriptad neutral virtuell kameratur för varje körning. Bestäm kamera och seed innan A/B.
2. Separera kall start och varm cache. Kall start: från processstart till första korrekt visade, navigerbara bild; även GPU-upload och ev shaderstutter. Varm: efter kort uppvärmning. Om cache rensas ska det endast gälla egna genererade experimentfiler, aldrig globala systemcachar.
3. Tre upprepningar per valt scenario på 1–3 minuter. Slutlig normal scen: 10 min kamera/utforskning för termik och minnesstabilitet. Stäng onödiga CPU/GPU-jobb i första provet, sedan dokumenterad konkurrenslast.
4. Rapportera p50/p95/p99-frame time i ms, antal frame hitches över 2× frame budget, FPS, draw calls, rendering primitives/trianglar, GPU render time och CPU-script/render time där pålitligt mätbart, VRAM/RSS high-water, GPU/CPU-belastning, generationstid, RAM/swap, cache/diskstorlek och visuell kvalitet. Vsync 30/60 normal, uncapped separat för flaskhals. Hårdvarutemperatur och klockfrekvens när tillgängliga.
5. [Godot Performance](https://docs.godotengine.org/en/stable/classes/class_performance.html) och OS/drivertelemetri som källor. Debug-only monitorer märks; profilerings-/captureoverhead separeras från release benchmark. [RenderDoc](https://github.com/baldurk/renderdoc) MIT är valfritt verktyg för GPU-frame capture på stödda API:er. Ingen extern GPU-capture i normal FPS-körning.
6. Skapa kontaktark från tre fasta vyer (marknivå, glänta och överblick) och när-/fjärr-LOD. Gör både teknisk kontroll och visuell A/B-bedömning. En snyggare skog med 30 stabila FPS kan vara bättre än en uppenbart konstgjord skog med 200 FPS.

**Acceptansgränser (H):** p95 ≤33,3 ms och p99 ≤66,7 ms i stabil normal last på projektorns native 1024×768; mål 30 FPS, 60 FPS stretch (p95 ≤16,7 ms). Inga upprepade flera hundra ms-pauser under rundan och inga oväntade out-of-memory/krascher; exakt gräns för tillåten enstaka shaderstutter bestäms efter basmätning. Krav på "snygg" avgörs genom mänsklig jämförelse av bilderna, inte en automatisk poäng. Börja med det minsta scenario som passerar, förbättra ett område i taget.

### 11.4 Loggformat som Codex kan implementera

Föreslagen körningsrad i CSV (en rad per run) plus separata raw frame samples:

```text
timestamp,build,git_sha,os,kernel,cpu,gpu,driver,actual_backend,
world_seed,generator_version,recipe_hash,renderer,profile,
width,height,render_scale,trees,variants,visual_clusters,batches,
warm_or_cold,vsync,run_seconds,generation_ms,first_playable_ms,
p50_ms,p95_ms,p99_ms,hitch_count,avg_fps,draw_calls,primitives,
cpu_ms,gpu_ms,rss_peak_mb,vram_peak_mb,cache_mb,notes,result
```

Saknade värden ska vara `NA`, inte 0. Ange enhet för loggen, särskilt MB/MiB. Om GPU-ms är opålitlig eller saknas i releaseprofilen ska det framgå. Inkludera versionsinfo, kontaktark och en kort README som skiljer faktisk mätning från uppskattning. Spara loggfil per profil och en lättläst summering, inte bara bästa FPS-siffra.

### 11.5 Funktionell/visuell verifiering

| Kontroll | Godkänt kriterium |
|---|---|
| Seed | 3 seeds, upprepa varje. Samma version/hash av logisk layout, olika seeds ger varierad layout. |
| Chunkgränser | Inga glapp i terräng; placering oberoende av cellernas genereringsordning. |
| Mark | Virtuella träd och stenar vilar på ytan; stigmask och minimiavstånd fungerar. |
| Kvalitet | Samma world ID och kanoniska trädlayout över profiler; eventuell variation endast visuell. |
| Offline | Export i isolerad miljö fungerar utan internet och utan externa AI/assetprogram. |
| Kontroller | Neutral navigation, pausa, tillbaka, meny, helskärm med den valda standardkontrollen. |
| Display | Rätt skärm när ansluten; begriplig fallback om projektorn saknas; 4:3 utan förvrängning. |
| Återställ | Ogiltig receptparameter avvisas tydligt; tidigare spelbar version förblir tillgänglig. |
| Skogskvalitet | 3 kontaktvyer, tydliga silhuetter, sammanhängande palett, inga groteska repetitioner. |
| Framtida E1 | Samma logiska poäng/timer/virtuella val i varje profil, även med kosmetik avstängd. |

Jämför determinism på semantisk data, inte exakt pixelhash på olika GPU-backends. Om Godots RNG-algoritm förändras med motorversion eller flyttal skiljer mellan datorer, verifiera att sparad layout eller version kan läsas. Exakt visuell reproducerbarhet över motoruppgraderingar kan kräva sparade assets, inte bara seed.



## 12. Vad är egentligen unikt?

Vi behöver vara hårda mot tesen att idén är ny. "AI som skapar spel genom en prompt" är ett område där flera etablerade eller nya verktyg redan finns. Världsrecept och portabel rendering är också beprövade idéer var för sig.

| Projekt | Dokumenterade funktioner / mognad | WorldScripts lärdom |
|---|---|---|
| [GDevelop](https://github.com/4ian/GDevelop) | Motor/editor/core under MIT, kommersiella onlinetjänster separat. [AI-creator docs](https://wiki.gdevelop.io/gdevelop5/interface/ai/) beskriver no-code agent och egna agenter/MCP. | Mycket nära no-code-arbetsflödet, framför allt 2D. Benchmarka UX, undvik att bygga egen visuell editor i onödan. |
| [GenieEngine/GamifyDesktop](https://github.com/GamifyEngine/GamifyDesktop) | GPL-3.0, README beskriver paketerad Godot + Codex-agent, MCP och spelgranskning. README anger API-nyckel; egen testning/villkorskontroll saknas. | Vår tidigare idé om Godot + agent finns redan i konkret form. Studera arbetsflödet; inte gratis runtimeantagande och inte kopiera utan licensprövning. |
| [Rosebud](https://rosebud.ai/ai-game-creator) | Kommersiellt webbproduktspår, prompt till spel; [publiceringsguide](https://rosebud.ai/docs/guides/publish-a-game). | Snabb första playable och enkel delning är redan konkurrenskrav; ingen verifierad offlinegaranti. |
| [Yume](https://github.com/kamwoh/yume) | MIT, experimentellt pre-1.0, deklarativ spel-/världsbeskrivning | Jämför faktisk liten regelrepresentation innan vi låser en egen DSL. |
| Godot / Unreal PCG / befintliga generatorverktyg | Mogna spelmotorer och stora bibliotek, varierande licenser | WorldScript ska inte konkurrera genom att duplicera deras rendering/editorfunktioner. |

Det som kan särskilja WorldScript är **kombinationen**, inte en ensam uppfinning:
- En användare skapar världen i naturligt språk, men den färdiga spelaren kräver ingen modell eller tjänst.
- Ett växande lokalt receptbibliotek av godkända, versionsbara föremålsfamiljer och miljöer kan återanvändas utan nytt AI-anrop. Samma förmåga skapar en familj av varianter i stället för en dyr engångsmodell.
- En enda skapandeloop där utvecklingen av presentation inte blockerar provspel och inte ändrar de logiska reglerna.
- Portabla lokala spelpaket med tydliga rättigheter och låg hårdvarutröskel.
- Projektion, handkontroll, vanligt desktopspel och fler visuella speltyper i en sammanhängande användarupplevelse.
- **Permanens och tillit:** användaren kan öppna det spel som skapades förra veckan och spela exakt den godkända versionen utan att fråga AI:n igen.

Det är en hypotes om differentiering, inte bevis att ingen konkurrent kan göra motsvarande. Bevisa i en kort produktdemo och med faktiska användartest.

## 13. Förenklad MVP och utvecklingsplan

```text
E0: GODOT + RECEPT + VIRTUELL SKOG
      │
      ▼
E1: GODOT + TVÅ VIRTUELLA MINISPEL
      │
      ▼
E2: CREATOR (text, validera, preview, undo, spara)
      │
      ▼
E3: PLAYER (offlinepaket, Linux/Windows)
      │
      ▼
E4: VÄXANDE RECEPTBIBLIOTEK + VALFRI AI
      │
      ▼
FUTURE: fler genrer, NPC, beständiga världar, avancerad generering
```

### Ny arkitektur i tre rutor

- **Creator:** normal användarupplevelse; skickar små validerade ändringar och kan generera tillgångar. LLM frivillig. Börjar som enkel meny i E0; ingen separat service.
- **World data:** ett litet versionsmärkt recept och vid behov spelmanifest/byggda assets. Stabil identitet och logiska regler, inte rendererintern nodgraf. Börjar med en fil.
- **Player:** Godot kör den godkända virtuella världen, väljer grafikprofil och hanterar standardkontroller. Offline, ingen exekvering av AI-genererad kod.

E0 behöver faktiskt bara Player-rutan och en minimal datafil. E1 lägger till ett litet spelrecept. Creator kan först vara några handskrivna knappar och textrader. Spara beslut som korta designanteckningar, inte tunga RFC-processer.

| Milstolpe | Leverans, bevis | Grind innan nästa |
|---|---|---|
| E0 – The Forest | Skog med matematisk geometri/material, genererade arter och seeds, GTX 1070-profilprov, bilder/loggar | Jimmy ser den och kan utforska; acceptans enligt §4 och §11 |
| E1 – First Fun | Två neutrala virtuella minispel, återanvändbara mekaniker, speltest | Minst samma enkla förmågor används i båda, förståeligt mål/omstart |
| E2 – First Creator | Enkelt text-/manuellt ändringsflöde, preview, undo/redo, save/reopen, AI frivillig | Fem typiska instruktioner fungerar, ingen metadata exponeras för spelaren |
| E3 – Portable Player | Fristående Linux- och Windows-export, exporterat världspaket, licensmanifest | Ren dator kör offline; ingen infrastruktur/AI för spelande |
| E4 – Compounding | Ny godkänd generatorfamilj, testning och katalogsökning | En ny familj skapar flera faktiska varianter, ny kod granskas och versionslåses |

Rekommenderad repo-struktur: **ett nytt repo först** (`worldscript` eller fristående `worldscript-forest` experiment beroende på hur Jimmy vill organisera). WorldScript-native Godot-projekt, recept, tests och docs. Ingen monorepo-orchestrering, inga fem GitHub-repon. Om E3 visar att Creator och Player levereras oberoende kan exportpresets/underkataloger räcka. Först när en kataloggenerator eller benchmarkharness faktiskt används av flera projekt, extrahera ett eget återanvändbart bibliotek.

### Uttrycklig väntelista

Vänta med avancerad pluginarkitektur, WASM-sandbox, distribuerade render-/AI-jobb, LAN-grupp, egen graph editor, stort universellt regelspråk, AI Council, automatiska repositoryskapare, NeRF/3DGS, fotorealistiska NPC, motion diffusion, avancerad realtidsakustik, neural materialgenerering, oändliga beständiga världar, generisk ECS, universella fysikmaterial, fullständig 2D↔3D-översättning, inbyggd AI-regissör, automatisk leverantörsrouting, fullständig versionsgraf, paketsignering och modmarknad (tills externa paket verkligen blir aktuella), distributionsbutik och Steam-integration. Behåll idéerna som forskningsbacklog, men kräv ett konkret användningsfall och mätbart problem innan införande.

### De svåraste besluten att ändra senare

1. Världs- och sparformatets betydelse, stabila IDs, meter/sekunder, schema och regler. Spara små klara kontrakt tidigt; inte varje framtida fält.
2. Åtskillnaden mellan spelregler och grafikprofil. Om förstört krävs om design av alla spel när kvalitet ska skalas.
3. Skillnaden mellan reproducerbart recept, skapad tillgång, cacheresultat och sparat spel. Ska inte blandas ihop.
4. Rättigheter och tillit: inga okända scripts i världspaket, ursprung och licenser på tillgångar. Fel här växer med katalogen.
5. Kravet att Player kan spela offline utan Creator/AI. Om det införs senare blir alla genereringsberoenden svåra att ta bort.
6. Användarens språk, kontroll- och presentationsflöde. Målet är enkel redigering och robust ånger, inte ett tekniskt editorinterface som senare kläs om.

### Kvarvarande risker och åtgärder

| Risk | Konkret konsekvens | Så minskar vi risken |
|---|---|---|
| För mycket plattformskod i v1 | Ingen skog, bara abstraherade system | E0-grind, förbud mot nya tjänster före demonstrerat behov |
| Procedural vegetation ser generisk ut | Fult även om tekniken fungerar | Se på skärmbilder från tre kameror, artprofil/form och komposition innan hyperdetalj |
| GPU-overdraw eller CPU draw-callkostnad | Hack vid vegetation | Mät separata komponenter, chunkbatchar, opaka kluster, visuell LOD |
| Pascal-stöd försvagas | Nya motor-/AI-byggen kan sluta fungera | Pinna fungerande versioner, Compatibility, testuppgradering separat |
| 4c/4t konkurrerande arbete | Fryser vid bakgrundsgenerering | CPU-budget, max ett jobb, mät först utan AI |
| Profilbyte ändrar värld | Samma seed upplevs som annat spel | Stabil logisk layout, kosmetiska variationer separat |
| LLM feltolkar användaren | Fel spel eller förstörda ändringar | Tillåtna operationer, basrevision, preview/undo, inga råa scripts |
| Recept ändras över tid | Äldre spel genereras om felaktigt | Spara version/manifest, vid behov faktiska tillgångar |
| Licenser i assetbibliotek | Distribution hindras | Egna assets i E0, rättighetsmanifest och granskning senare |
| Komplex paketering | Andra måste installera utvecklingsverktyg | Linux-export först, Players rena installprov |
| Spelmekanik är tråkig | Snygga demos men låg återspelning | E1-test med återkoppling, tydligt mål och några spelare |
| Obevisad portabilitet | Plattformslöften blir falska | Matris över faktiskt testad OS/GPU/backend; tydlig fallback |

### Färdigt uppdrag till Codex (kan användas senare)

> Skapa ett nytt isolerat Godot 4.6.x-experiment för WorldScript: Experiment 0 – The Forest. Ändra inte andra projekt. Målet är en visuellt övertygande proceduralt genererad virtuell nordisk skog, inte en ny generell spelmotor. Använd endast Godot, GDScript och matematiskt skapad geometri/material. Ingen AI i runtime, inga nedladdade 3D-modeller/texturer, inga obligatoriska plugins eller externa verktyg. Starta med Compatibility på Ubuntu, 1024×768, vanlig tangentbords-/handkontrollnavigation. Skapa mark med FastNoiseLite, en enkel stig och två återanvändbara trädarter med några seedade meshvarianter. Visa scenen tidigt. Mät sedan 128/512/2048 träd, testa MultiMesh spatiala grupper, två detaljnivåer och valfri vind. Behåll logisk trädplacering mellan grafikprofiler; ingen fysisk utrustningsintegration. Implementera benchmark enligt §11 med faktisk renderer/driver, tre seeds, tre fasta vyer, p95/p99, generationstid, VRAM/RSS och draw calls. Ange uppmätt vs uppskattat. Exportera en fristående offlineversion och dokumentera exakt Godot-version och beroenden. Använd befintlig installerad miljö utan att ändra drivrutiner. Rapportera även misslyckanden. Ingen ny generell ECA-, plugin-, databas-, AI- eller distributionsarkitektur. Leverera en fungerande skog och mätning innan du utökar scope.

Quality gate för Claude eller annan granskare efter E0: jämför källkodens faktiska beroenden med kraven, verifiera att samma seed ger samma kanoniska layout inom versionen, kontrollera profilernas presentation och reproducerbar benchmark, bedöm stil/variation i kontaktbilderna, och föreslå endast förändringar som har tydlig visuell effekt eller mätbart värde. Inga nya funktioner utan att resultatet från E0 motiverar dem.

**Slutligt beslut:** Tänk stort kring produkten, men börja med ett träd, sedan en skog, sedan ett spel. Bevisa återanvändbara recept genom att använda dem. WorldScript 4.0 är en plan för en generell världsplattform där den första användbara leveransen är radikalt liten. Det finns ingen motsättning i det.


