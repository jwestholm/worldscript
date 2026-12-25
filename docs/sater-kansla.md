# Säter: känsla, berättelse och referenser

Underlag till Säter-demot (`demos/sater/`). Spelet hämtar sin känsla från genren, inte från ett annat spel:
klaustrofobi, utsatthet och elaka skräcktrick. Inga fiender än, men miljön ska förbereda strid
(trånga passager, saker man kan plocka upp, platser man inte vill bli trängd på).

## Känslan

- **Liten människa.** Höga, långa korridorer som försvinner i mörker; låga, trånga kulvertar där taket trycker.
  Lampan når inte fram. Man ser aldrig hela rummet.
- **Iakttagen.** Den vanligaste upplevelsen i berättelserna: "kändes som man var iakttagen". Saker ska ha
  flyttats när man vänder tillbaka. Ljud en våning upp.
- **Mannen.** En gestalt som är där hela tiden, lugn, aldrig hotfull i början. Han står och tittar, en bit
  bort. Man litar inte på honom. Han kommer närmare för varje gång. I källaren slår han om.
- **Källaren är värst.** Trångt, rör längs taket, någon som slår på rören så det ekar, huvudvärk (sus,
  tryck, synfältet drar ihop sig), skrik av ångest.
- **Elakt.** Jumpscares som kommer när man precis har lugnat sig. Tystnad före. Falska larm. Ljud bakom en.

## Ur referenserna (Facebook-inlägg och Wikimedia-foton)

Miljö:
- Exteriör: gult puts som flagnat så att rött tegel syns, rödbrunt tegeltak, mittgavel med runt fönster,
  igenvuxna buskar ända fram till fasaden, grusgång, mörk himmel.
- Rum med frilagt tegel, graffiti på väggarna, ett ensamt badkar på lejonfötter mitt i ett rum fullt av bråte.
- Spröjsade dubbelfönster med galler, rostiga, flagnande vit och blå färg.
- Portvaktens rum: oåtkomligt, ett rum med eltavlor och reläpaneler, bakom en tegelvalvsport med målade blommor.
- Celldörrar i grå plåt med en smal stående glipa.
- Källaren: tjocka isolerade rör på upphängningar, smulig betong, trångt.
- Entrén: fönsterrutor målade med färgglada bilder.
- Ett lusthus i skogen innanför muren (rastgården), äppelträd på rastgården, en mur sedan 1950-talet.
- I närheten: kyrkogården.

Berättelser (folktro, inget verifierat):
- Skrik av ångest från källaren; ansikten i fönstren.
- En cell som var stängd när man gick förbi var öppen när man kom tillbaka.
- Något rörde sig i ett fönster på översta våningen, sett från rastgården.
- En dörr stängdes en våning upp; småprat högst upp på den härjade våningen.
- Någon slog på rören i källaren, högt, det ekade. "Vi åkte då."
- Röster ute på gårdens baksida, som från ett dagis som inte finns.
- Huvudvärk direkt i källaren. Foton med gröna ränder; ett suddigt fönster i ett annars skarpt foto.
- En gestalt på det brandskadade taket.
- Sorg och ångest i väggarna, "väggarna kunde prata".

Historia (för stämning, texter och skyltar):
- Öppnade 29 maj 1912, tretton patienter från kriminalavdelningen i Växjö. "Fast" betydde rymningssäker.
- Trästaketet runt rastgården ersattes av en mur på 1950-talet. Stängd 1989, sedan tom och avspärrad.
  Rivningen började april 2023.

## Plan

1. **[gjort] Mannen** (motor: en "närvaro" som återkommer: figure presence/presence_d, creep, lean; händelserna
   haunt.mannen och haunt.mannen_kallare) — står still, tittar, rör sig bara när man inte ser
   honom, kommer närmare för varje gång, lutar huvudet. I källaren: rusar.
2. **[gjort, dörrar] Det som har ändrats när man kommer tillbaka** (minne av sedda dörrar, target seen_ago, door set flip; haunt.door_changed) (motor: tillstånd som ändras utom synhåll) — cellen som
   är öppen på vägen tillbaka, en stol som har flyttats, en dörr som var öppen är stängd.
3. **[delvis] Källaren** — rörgator i taket (content/kinds/pipe_run, decor.pipes, lagret "ror"), lägre tak, ekande slag på rören, "huvudvärk" (tryck, sus, synfältet drar ihop
   sig, puls), skrik ([gjort 24/12] sound.scream_far, haunt.scream_far/scream_below).
4. **[gjort] Puls och andning** (motor: engine/player/dread.gd, demons player.dread) — hjärtslag och andning som stiger med rädsla och
   mörker, smalare synfält, skakig lampa.
5. **[gjort] Bildfel** (motor: shaders/dread.gdshader, styrs av rädslan och närheten till en gestalt) — gröna ränder och suddiga fläckar nära närvaron, som på fotona.
   Valbart (player.dread.glitch_mode, tangent B): lampan fladdrar (standard i Säter), gröna ränder, båda eller av.
7. **[gjort] Den låsta dörren** (byggnadens dörr med "locked": text, spray; door-kinden ritar titthål med
   sprejat trådglas, hasp, hänglås och kedja; målet target locked; vägarna locked_rush/locked_cross; steget print)
   — isoleringsrummet 2_iso2 är igenspikat, TITTA INTE IN sprejat över dörren. Turen stannar och lyser in:
   något rusar mot glaset och slår, och ett handavtryck blir kvar på insidan.
8. **[gjort] Gången** (camera_rig: pauses i rooms-segment, walk_time; audio: gait_phase, echo_steps, scuff;
   soundscape.doors) — han stannar och lyssnar (håller andan), kastar en rädd blick bakåt eller vänder sig om.
   Stegen i takt med huvudgungningen, olika hårda, ibland ett skrap. När han stannar fortsätter ibland ett par
   steg bakom honom. Dörrarna knarrar olika (lätt trä, tung pardörr, rostig plåt), en del är tysta, knarret
   varar exakt så länge bladet rör sig och en tung dörr dånar när den slår igen.
9. **[gjort] Gestalten som ett moln** (shadow_figure: ytan böljar, hål fräts genom den i synriktningen, rök väller
   ur den och släpar efter) — ingen fast form.
6. **[delvis] Miljön efter fotona** (gjort: lejonfotsbadkar 1912, celldörrar i grå plåt med glipa, målade fönster i dagrummet: content/kinds/window_paint, decor.window_paint) — tegel under putset ute, lejonfotsbadkaret i tegelrummet, portvaktens eltavlor,
   målade fönster vid entrén, celldörrar med glipa, [gjort 24/12] översta våningens fönster med något i (kind window_thing via decor.window_paint:
   lakan i remsor, tidningar, läkarrock på galge som kan vrida sig mot en, madrass). [gjort 24/12] Radiatorer i gjutjärn och taklampor i emalj med slitage.

10. **[pågår] Realism i ytorna** (inga texturer: shaders och geometri): dörrarna i trä eller plåt med krackelerad färg, rost, repor och bucklor (content/kinds/door/door.gdshader). Det sprejade trådglaset i den låsta dörren (sprayed_glass.gdshader). Hänglås, hasp och kedja av rundad geometri. Handavtryck som riktiga avtryck. Marmortrappor nötta av ett sekel fötter (building_shell/marble.gdshader). Kvar: trapphusets väggar, smuts på fasaden även på håll, entrén, taket (sågtänder).
11. **[gjort, --wall-check 0 och --clip-log rent i turen 24/12] Inget genom väggar**: sneda och hängande dörrar, möbler (en säng stod i en vägg). Kontrolleras i bygget, inte bara visuellt.
12. **[gjort 24/12] Läkarrummet** (närvarorummet 2_cellb5, kind dossier, haunt.pen_writes, haunt.chair_flash, turens lean_m): man sitter i den andra stolen och tittar ner på pappren (ett foto, märklig text, varningar). Spökevent (inte alltid): en penna skriver medan man tittar. Eller: någon syns i den andra stolen i en enda bildruta och är borta.

## Plan för dygnet 2026-12-24/25

Ur källorna (Läkartidningen 1999 "Säters fasta paviljong – en skönhet i förfall", SVT 2021): Ture Stenberg,
öppnad 29 maj 1912 med 13 män, 27 platser, stängd 1989, riven efter 2021. Tjocka väggar. Ytterdörren igenspikad.
Portvakten satt i ett rum och styrde ytterporten inifrån. Svalor flyger in och ut genom de trasiga
cellfönstren. Rastgården hade först ett högt plank, sedan en mur från 50-talet, med äppelträd där patienterna
sådde och satte potatis. Celldörrarna byttes 1964–65 mot enklare trädörrar, och de fasta träsängarna mot stålsängar.
Fönsterluckor finns kvar i några celler. Dagrummen har sänkt tak och linoleum över trägolvet. En central
strömbrytare tände hela huset. Brunnit flera gånger. Staketen runt huset rivs ner gång på gång.

1. [gjort] Huset utifrån: smuts på hela fasaden (även på håll), rinnränder under fönster, sot efter bränderna, mossa
   nedtill, taket utan sågtänder, entrén igenspikad med plankor, staket som rivits ner.
2. [gjort, äppelträd] Rastgården: muren från 50-talet, äppelträd (kind apple, frukt kvar och nedfallen) (gamla, vildvuxna), spår av odlingar.
3. [gjort] Svalor som flyger in och ut genom trasiga fönster (skymning).
4. [gjort] Tavlor (ny kind picture, ram + målning i shader, damm): spökevent att tavlan glider snett, och att man dammar av
   en tavla och ser ett gammalt foto (shader: sepia, korn, en gruppbild utan ansikten).
5. [gjort] Läkarrummet: sitta i den andra stolen, titta ner på pappren (foto, märklig text, varningar), en penna som
   skriver (spökevent, inte alltid), och någon i den andra stolen i en enda bildruta.
6. [gjort] Celler (door wood_share, building style cell_shutters; sängarna är redan stålsängar): några trädörrar från 1964–65 bland plåtdörrarna, fönsterluckor i några celler, stålsängar.
7. [gjort] Dagrum (båda dagrummen ceiling dropped, linoleum): sänkt tak (skivor som hänger ner), linoleum som släpper över trägolv.
8. Allt som syns ska ha struktur: fortsätt gå igenom med närbilder (radiatorer, handfat, sängar, lampor).
9. [gjort] Huvudströmbrytaren (haunt.mains_on): alla lampor tänds på en gång efter trettio år utan ström, och slocknar.
10. [gjort] Dagrummet i turen: man går fram till tavlan och dammet torkas bort framför en.
11. [gjort] Ljuset inomhus: neutralt (inte skymningens lila), fönsterviktat per rum, SSAO, SSIL, SSR (vattenpölar
    som speglar dörrkarmar), färggradering. Normalkartorna rättade (de lutade alla ytor).
12. [gjort] Takflagor (kind ceiling_peel), gammalt kakel i baden, mjuka flagkanter på väggarna.
13. [gjort] Källarfinalen (haunt.cellar_dark): tystnad, lampan dör, steg bakom, ett ansikte i en bildruta, avtryck runt en.
14. [gjort] Nya skrämslar utan gestalt: imma på rutan med spegelvänd fingertext skriven från utsidan på andra
    våningen och en knackning (haunt.glass_written); kladdande bakom en, och när man vänder sig står det skrivet
    i färskt blod (haunt.written_behind, i turen efter cellb6).
15. [gjort] Fler skrämslar utan gestalt: våta fotspår som kommer gående (haunt.wet_steps, i turen i salen), en stol
    som kryper närmare när man inte ser (haunt.chair_creeps), alla stolar vända mot en (haunt.chairs_turned), något
    som kravlar i väggen mot huvudet (haunt.in_the_wall).
16. [gjort] Källaren är fuktig: mörk fuktzon med saltrand, vattenfläckar, rost, mögel, pölar, täta droppar och rör.
17. [gjort] Föremålen är åldrade (damm, fläckar, repor), golven smutsiga längs väggarna, fasaden väderbiten.
18. Prestanda: speglar/glas med lätt miljö och glas var tredje bildruta (turen 30 -> 52-60 fps); --fps-log
    [25/12] Det som kostade mest var sol-/månljusets skuggkarta (4096²), som töms och ritas om för varje vy, även
    varje spegels: inne nu ett lager, 16 m och 2048² (main.gd _indoor_shadows), speglarnas vyer med ocklusion och
    grövre detaljnivå. Turen i rum med speglar 36-45 -> 60 fps, utan synlig skillnad.
    visar tid per system (engine/core/prof.gd).
19. [gjort 24/12 kväll] Ännu fler skrämslar utan gestalt: ljus under en stängd dörr med fötternas skuggor
    (haunt.light_under_door), lamporna som tänds mot en (haunt.lights_coming, steget chain, i turen segment 6),
    telefonen som ringer (haunt.phone_rings, kind wall_phone, ljudreceptet bell, i turen segment 9).
20. [gjort 24/12 kväll] Ytorna: spindelväv i takhörnen (kind cobweb), hårfina porslinssprickor, hel färg som är
    fläckig med hårfina sprickor och penseldrag, målad smyg i öppningarna, dammkorn som bara syns i ljus,
    dammig luft inomhus (volymetrisk, hög kvalitet). Turens CPU-tid 5 -> 1 ms per bildruta.
21. [gjort 25/12 natt] Under lakanet (haunt.under_the_sheet): någon ligger under lakanet, sitter upp hopkrupen
    och vänd mot en när man tittat bort, och är borta nästa gång (i turen, cell b6). Handen under sängen
    (haunt.under_the_bed, steget reach): blek, långa fingrar, rycks in när ljuset träffar den (i turen, salen).
    Lamporna som tänds mot en även i kulverten.
22. [gjort 25/12 natt] Andedräkt i kylan: ångmoln framför ögonen vid varje utandning, bara i ljus; kallt i
    källaren, svalt ute, köldknäppar (steget cold) när något är nära. Rasmassor som puts, tegel och läkt i
    stället för klossar; fasadens regnränder glesa från takfoten. Speglarna 3-4 ms -> under 1 ms CPU.
23. [gjort 25/12 natt] Skuggan i lampans ljus (haunt.shadow_in_beam, steget shadow_pass): det blir tyst, och
    tätt framför en går något genom ficklampans ljus. Man ser ingen, bara en mans skugga i profil som sveper över
    väggen man lyser på; sedan andas något bakom en. Elkablar ur trasiga kopplingsdosor i taket (ceiling_wires) och
    utanpåliggande elrör med vridströmbrytare (wall_conduit). Ockluderare för väggar och bjälklag.
24. [gjort 25/12 natt] Något i taket (haunt.in_the_ceiling, steget ceiling_prints): tyst och kallt, ett blött
    klafs ovanför, och i taket dyker smutsiga handavtryck upp, vänster, höger, närmare, som om något kröp över taket
    mot en. De stannar rakt ovanför; det droppar, något andas där uppe. Avtrycken följer takets form (valv,
    undertak) genom structure.ceiling_at, som byggnadsskalet fyller med sina takformer.
25. [gjort 25/12 natt] Pannrummet har fått sin panna (kind boiler): sektionspanna av gjutjärn på tegelsockel,
    eldstadslucka på gångjärn, asklucka, manometer, säkerhetsventil, rökrör in i muren, framledning med trasig
    isolering, kolstybb på golvet. Pannan vaknar (haunt.boiler_wakes): tre slag inifrån, luckan glider upp
    (effekten hatch), och därinne glöder det fast den varit kall i femtio år. Blå celler i ljusare kritblått.
26. [gjort 25/12 morgon] Någon provar dörren (haunt.handle_tried, steget handle): trycket på den stängda dörren
    framför en går sakta ner, klick, upp igen, en gång till; sedan steg som går därifrån. Dörrens trycke är en egen
    nod (Lever). Smutsränder under fönsterblecken. Turbilder tas nu på turtid (--shot-tour-t) och blir likadana.
27. [gjort 25/12] Spegeln: det tecknade ansiktet är borta. Nu immar spegeln igen inifrån och ett ansikte och två
    händer trycks mot glaset från andra sidan (fläckiga tryckpunkter, inte ett ansikte man ser), händerna glider
    nedåt och lämnar fingerränder, allt torkar bort (mirror_press.gdshader). Figuren som bara syns i spegeln har ett
    svagt kallt ljus bakom sig och står som siluett. Turen stannar vid spegeln i badrummet.
28. [gjort 25/12] Höga väggspeglar (wall_mirror: träram på snöre som hänger snett, anstaltens stålram, orange
    plastram, en där halva glaset fallit ur) i dagrum, kontor, hallar och korridorer. Den som står bakom en syns
    nu med huvudet vid ens axel. Spelarens egen spegelbild bär huva (inget blekt klot till ansikte), och silvret
    flagnar från kanterna i flikiga fläckar med nålhål i stället för rutor.
29. [gjort 25/12] Källaren på riktigt: när lampan kommer tillbaka står någon längst bort i kulverten, mot fönstret.
    Lampan blinkar och den står närmare, och närmare, och sedan rakt framför en (figurvägen "ahead", ett svagt
    motljus bakom den så att den syns som siluett, no_glitch så att lampan inte dör av den). Rättat: figurer som
    står still stod i profil (vändes aldrig mot en); nu vänds alla mot sin bana när de dyker upp.
30. [gjort 25/12] Plåtskåpen byggda på nytt: bockad lackad plåt, lamellgaller, nummerbricka, handtag, en gammal
    rock på galge därinne, dörren som egen nod. Händelsen locker_opens: det andas i skåpet, dörren rycker till och
    glider sakta upp. Skåpet som skallrar rycker nu i dörren i stället för att hela skåpet hoppar.
31. [gjort 25/12] Spegeln som spricker: strålsprickor som knycker till, ringbitar mellan dem och krossat glas i
    slagpunkten, mörka skåror med en glimt i kanten; sprickan växer ut på en sekund (mirror_crack.gdshader).
    Förut var det vita streck.
32. [gjort 25/12] Sprickor i puts och betong som kantiga nät (motorns crack_edge, cellkanter, bara en del av
    kanterna öppna) i stället för slingrande maskar (isolinjer i brus). Räknas bara nära och där klungorna finns.
33. [gjort 25/12] Pannan: medan glöden andas kryper sotiga fingrar ut över kanten på eldstaden, i små ryck,
    ligger kvar i motljuset och rycks in med en smäll (hatch_hand på pannan, handen från motorns haunt_traces).
    Asfalten nära har grus, sprickor och tjärlagningar.
34. [gjort 25/12] Finalen ute: blixt, någon står i dörren. Mörkt. Nästa blixt: den står ute på gården, halvvägs
    fram. Sista blixten: tomt, och något andas alldeles bakom en. Slutskylten kommer först efter det.
35. [gjort 25/12] Spegelbilden som inte vänder sig bort (haunt.mirror_stare, motorsteget stare): man står
    framför väggspegeln i dagrummet, ett knarr åt sidan, kameran vrider sig (react turn_deg) men ens kropp i spegeln
    står kvar vänd mot glaset, lutar sakta huvudet och lutar sig fram; när den släpper rycker den tillbaka.
36. [gjort 25/12] I taket (haunt.ceiling_hang, figurens flagga ceiling): ett knarr, kameran tittar upp mot en
    gestalt som hänger upp och ner i korridorstaket med huvudet nedåt; lampan dör, taket är tomt, något tungt
    landar bakom en. I turen i övre korridoren på väg mot trappan.
37. [gjort 25/12] Fingrar runt dörrkanten (haunt.door_fingers, motorsteget door_fingers, målet door + ajar): på
    andra sidan en dörr som står på glänt kryper fyra fingrar och en tumme fram runt bladets kant i huvudhöjd,
    håller tag och dras undan; dörren knarrar. Ingen kropp syns.
38. [gjort 25/12] Hörnet i cellen (peek_corner): gestalten står med ansiktet mot väggen framför fönstret, tät
    siluett, och vänder sig om tvärt (figurens face_away + turn_s) innan dörren slår igen. Fingrarna runt
    dörrkanten skrapar med naglarna när de griper tag (sound.nail_scratch). Spegelbildens arm följer lampan.
39. [gjort 25/12] Spegeln som immar (mirror_press): imman är ett grått, flikigt dis i stället för en vit boll;
    ansiktsavtrycket är ett svagt helt tryck med fransiga tryckpunkter (panna, näsa, läppar, haka) i stället för
    tecknade ellipser, och fingerränderna vinglar, smalnar och bleknar uppåt, med en droppe som runnit vidare.
40. [gjort 25/12] Gestalten på nära håll: den såg ut som en skyltdocka (runda kapslar, ljuskant runt varje del).
    Nu framåtböjd med bred, sned skuldra och en tovig hårmassa över huvudet; inom ett par meter fräts kanten upp
    i fint brus och ljuskanten släcks, så att det bara blir ett svart, trasigt tomrum med en antydan om huvud.
41. [gjort 25/12] Ögon i mörkret (haunt.eyes_dark, steget eyes, engine eye_glint.gdshader): längst bort där lampan
    nätt och jämnt når lyser två ögon tillbaka (reflexen håller sig till ett par bildpunkter även på 10 m, så att
    de är två), på ett nästan osynligt, rykande mörkt huvud. De blinkar; lyser man rakt på dem en stund är de borta
    och något springer barfota bort, sedan andas något bakom en. Möbler i vägen flyttar dem närmare (objects_on_line).
    I turen i den långa korridoren på bottenvåningen (~350 s).
42. [gjort 25/12] Något som kryper (haunt.crawl_cross, figurflaggan crawl): skuggfiguren på alla fyra, lemmarna
    som leder (axel-armbåge-hand, höft-knä-fot; _seg), armbågarna bakåt och knäna ut som en grodas, diagonal gång,
    huvudet upplyft. Tvärs över en bit framför (cross_m), från kanten av det fria i stället för inne i väggen (gäller
    alla "cross"); yaw_deg vrider en figur. I turen i övervåningens korridor (~450 s), syns mellan dörrbladen.
43. [gjort 25/12] Bollen (haunt.ball_rolls, steget ball, ball.gdshader, sound.ball_bounce/ball_roll): en gammal
    blekt röd gummiboll med gulnat band, skavd och dammig, studsar fram ur mörkret i samma tidsschema som ljudet
    (knock-receptet fick gap_k/amp_k: tätare och svagare slag) och rullar fram och stannar vid ens fötter; ligger
    kvar. Väljer den längsta fria sikten nära blicken. I turen i bottenvåningens korridor direkt efter hallen (~40 s).
    Variant haunt.ball_behind (ball from behind): den studsar bakom en, rullar förbi fötterna och stannar ute i mörkret.

45. [gjort 25/12] Den tappade lampan (haunt.torch_dropped, torch mode drop, sound.torch_drop): ficklampan fladdrar
    och glider ur handen, faller snurrande, studsar och skramlar och blir liggande en knapp meter fram, lysande
    längs golvet (lampkroppen syns: plåt, krom, glaset lyser). Kameran tittar ner längs ljuset (react along_m);
    genom käglan går ett par ben förbi (figure cross from_spot: från platsen i lampans riktning). Lampan slocknar,
    andning bakom; sedan har man den i handen igen. I turen i övervåningens korridor (~560 s).
44. [gjort 25/12] Motor, geometri: föremålens multimesh delas i rutor (sidan efter siktavståndet, 16–64 m) så att
    synfältet och visibility_range skär bort det som inte syns, och tunga meshar i många exemplar (gran, björk)
    får detaljnivåer (ImporterMesh.generate_lods). Trianglar per bild utomhus 4,6 → 3,0 miljoner, samma bild.
    `--geo-stats` visar var trianglarna finns. (De låga FPS-värdena utomhus i helturen var start och slut.)

## Visningen 25/12 kväll (efter feedback på rundvandringen)
- **Alla gestalter är den "brinnande" skuggan:** inga cloud-värden under 1 i bankens figursteg (krypet 0.85).
  Lågt cloud gav täta kapslar som såg ut som legogubbar.
- **Händerna** (vid dörrkanten och under sängen) ritas med `shadow_limb.gdshader`: svarta, uppfrätta, med en svag
  kall kant. Man ska skymta dem, inte se en blek skeletthand.
- **Fotspår:** vänster fot hamnar nu till vänster i gångriktningen (sidan var omvänd). Fot- och handavtryck är
  hälften så tydliga: det man ser är mest glansen i ljuskäglan.
- **Färre händelser, och de trappas upp:** turen har 18 manusstyrda händelser i stället för 32. Först bara ljud
  (steg ovanför, viskningar, speldosa), sedan spår, sedan gestalter. Mannen kommer tillbaka och kommer närmare.
  De slumpvisa händelserna kommer mer sällan (`player.haunt_rate` 0.35) och glesare tidigt (`haunt.ramp` = turens
  förlopp: takt ×0.08 i början, lugnare lägen).
- **Bollen:** låga barnskratt från ett sidorum medan den studsar och när den stannat.
- **Fingrarna vid dörren** drar igen dörren från andra sidan (förut öppnades den mot en). Lakanet som reser sig
  ("för runt och tydligt") är sällsynt och inte med på turen.
- **Laddningsskärm** (demots `loading`): svart med "Säters mentalsjukhus – en rundvandring", tonas bort när världen
  är klar. Turen väntar på den. Den syns inte i skärmdumpar (`--no-loading` stänger av den).
- **Dörrarna man gick igenom:** tre fel samverkade. (1) Dörrar slog slumpvis åt någon sida; i en smal korridor tog
  bladet i väggen efter 46° och stod snett i vägen. Nu öppnar en dörr mellan korridor och rum alltid in i rummet
  (inte låsta dörrar eller ytterdörrar). (2) Turens förhandsknuff kunde knuffa *igen* en dörr som öppnas mot en,
  sedan drog dragkoden upp den igen, och kameran studsade framför bladet ("bryter sig in åt fel håll"). Nu öppnar
  förhandsknuffen bara. (3) En dörr som dras upp mot en öppnades bara 42°; nu ~80°. Dessutom öppnar turen dörrarna på
  sin väg helt i förväg (2,6 m före), utom när kameran står i bladets svep. `--clip-log` varnar nu också när kameran
  kommer nära ett blad, och `--door-log` skriver dörrvinklarna runt kameran.
- **Andra visningen (efter nästa genomtitt):**
  - Vid trappan upp fastnade kroppen bakom trapphusdörren (bladet tar i trappan vid 64°) medan rutten fortsatte
    uppåt, och kameran steg genom taket. Nu: släpar kroppen efter rutten (>0,6 m i 0,6 s) släpps dörrbladen tills den
    hunnit ikapp. Den fastnar aldrig i väggen med svart bild.
  - Isoleringscellerna (iso1, iso3) är smala, och bladet tar i väggen efter 46°. Turen går inte in där längre: den
    öppnar dörren, tittar in och stänger (som vid cell f1). Dörrar som manuset styr knuffas inte av kroppen (`held_ms`).
  - Damm: halva storleken, färre korn, genomskinligt. Element: 14-kantiga pelare. Krossade rutor: taggigt hål med
    skärvor i stället för en rätvinklig triangel. Ögonen i mörkret: små röda prickar.
  - Krypet: full rök, längre bort och fortare; lampan vänder sig först när det är borta (förut lyste den på det).
  - Fler händelser: `haunt_rate` 0.7, rampen från 0.15, 21 på turen.
  - Starten: turen väntar på jämn bildtakt efter laddningen, och ett hack bromsar turen i stället för att hoppa.
- **Finalens spurt:** 2,2 m/s i stället för 3,1, och huvudet gungar mindre när man springer. Förut såg det ut som
  snabbspolning.

## Motor-todo (inte bara Säter)

- **[gjort 25/12, första versionen] 3D-läge som inställning** (motorn, av som standard, per spel): (a) anaglyf för pappersglasögon röd/grön
  (och röd/cyan), (b) radvis rasterstereo (polariserat, som 3D-bion: varannan rad till varje öga, för passiva
  3D-skärmar). Två kameror med liten ögonavstånd (eller en kamera och djupbuffert), slås ihop i en
  efterbehandlingsshader. Förebild: skjutbanans motor (läs, rör inte) `skjutbana/docs/ENGINE_3D_EFFECTS.md` och
  `src/engine/three_d_effects/`: grön lins vänster, röd höger, nollparallax vid "väggen", blåkanalen
  kompenseras så att gråskalan håller; menyer/HUD ritas platt.
  Gjort: `engine/presentation/stereo.gd` + `shaders/stereo.gdshader`, en skärmtäckande yta vid kameran (bara
  huvudkameran ser den) som bygger vänster och höger öga ur bilden och djupbufferten (som skyttegravens snabba
  väg, en rendering): noll parallax vid zero_m, korsad närmare, okorsad längre bort, högst disp_px. Lägen
  anaglyph_rg (gråskala, grön vänster/röd höger), anaglyph_rc (halvfärg), rows (jämna rader vänster). Tangent V,
  menyn, demots `stereo`, `--stereo`. Kvar: prova med riktiga glasögon/skärm; genomskinligt (damm, rök) blir platt.

- **Surroundljud 5.1 och 7.1** (motorn): idag stereo. Varje ljud ska ha en plats i världen (koordinat eller
  "spelaren"/"bakom"/"ovanför" som räknas om till en punkt), så att det panoreras rätt i alla högtalaruppsättningar.
  Godot gör det åt AudioStreamPlayer3D (AudioServer: speaker_mode följer utgången). Kvar i audio_director: tre
  platta AudioStreamPlayer (bakgrundsslingor, andning/hjärta, enstaka ljud) ska bli 3D-ljud eller fördelade
  bäddar (t.ex. regn och vind som flera källor runt lyssnaren). Mixen ska provas i 7.1 (ljudlogg per kanal).
  Delvis gjort 25/12: bäddarna och de platslösa ljuden (åska, hjärta, andning) spelas med MIX_TARGET_SURROUND,
  alltså i alla högtalare i 5.1/7.1 (i stereo som förut); högtalarläget skrivs i loggen vid start. Kvar: fotstegen
  (4 platta spelare) och provlyssning i riktig 7.1.

## Lusthuset (content/kinds/gazebo, världens lager "lusthus")
Byggt efter referensbilden: öppen åttkant av trä, kryssat räcke, bänkar längs räcket, valmat tak och snaran i
takbjälken. Det står på rastgården bakom paviljongen, mellan lövträden, rakt utanför cellen i vyn "En cell", så att
det skymtar genom de bakre fönstren (i blixtljus). **Läget är uppskattat:** jag hittade inga källor till
vädersträcken eller till var lusthuset stod. Rätta `at` i `demos/sater/worlds/sater.json` om du vet bättre.
