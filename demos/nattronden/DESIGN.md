# NATTRONDEN – zombiespel för skjutbanan (arbetsnamn)

Ett eget skräckspel på räls för skjutbanan, i WorldScript. Spelaren förflyttas genom övergivna byggnader, rum för rum.
Det kommer få zombier, en i taget, och man ska hinna ladda om. Grafik och ljud förfinas senare. Det här är grunden:
story, spelupplägg, regler och tre banor.

Idéerna är vägda mot svar från Grok, Codex och Antigravity (30 december). Alla tre var eniga om att tvingande
huvudskott blir för svårt på en riktig skjutbana.

## Storyn

**Stenvik, tre veckor efter Kulvertläckan.**
- En läcka i det gamla fjärrvärmekulvertsystemet tömde stadsdelen på en natt. Kulverten går under Norrbacka skola,
  Gallerian och gamla sjukhuset.
- Alla räknades ut vid evakueringen, utom 31 personer.
- Byggnaderna ska plomberas i gryningen.

**Du** är nattväktare och går den sista ronden. Kontakten i radion är Lena på larmcentralen. Larmtavlan tänds:
Norrbacka skola, sektion B.

1. **Skolan (lätt).**
   - Mitt i natten startar skolans högtalare ett upprop och läser namnen på dem som aldrig räknades ut. Den som
     ropas upp rör sig.
   - Du hittar källan i aulan: en bandspelare i ljudbåset, som någon har satt på.
   - Under scenen leder en lucka ner i kulverten.
2. **Gallerian (mellan).**
   - Stängningsjingeln spelas fast centret har varit stängt i tre veckor. Rulltrappan går igång av sig själv.
   - Lenas röst börjar svara på saker du inte har sagt.
   - **Vändningen:** i Gallerians vaktrum står en radio på samma kanal. Lenas röst är en inspelning från
     evakueringsnatten. Hon var här inne.
3. **Kulverten och sjukhuset (svår).**
   - Ångan stiger. I pumprummet under sjukhuset sitter ventilen som aldrig stängdes.
   - Den sista som ropas upp står vid ventilen i larmcentralens jacka.
   - **Slut:** du skjuter sönder ventilen och går ut i gryningen.
   - **Efter eftertexterna:** högtalaren i skolan läser ett nytt namn, ditt.

Zombierna är vuxna: vaktmästaren, lärare, personal, kunder, vakter, sjukhuspersonal. Inga barn.

## Ett pass, cirka 5 minuter

| Tid | Vad som händer |
|---|---|
| 0:00–0:45 | Ankomst i nödbelysning. Inga zombier. Lådor, glas och prydnader lär ut att allt går att skjuta sönder. |
| 0:45–1:30 | Förvarningar: ett skrap, en skugga, en dörr som glider upp. En falsk skrämsel (en stol välter) så att man laddar om i onödan. |
| 1:30–2:15 | Första mötet. Zombien står i ljus och går långsamt. Gott om tid för två skott. |
| 2:15–3:15 | Lugnt rum och vägval. Bonusföremål. Man laddar ifred. |
| 3:15–4:10 | Två möten, ett i taget. Det andra kan vara en krypare som redan ligger lågt. |
| 4:10–5:00 | Mörkare slutscen, sista gestalten, utgång och poäng. |

## Regler

- **En zombie i taget.** På den svåra banan kan högst en till ligga och krypa långt bort.
- **Frysningen:** under bildfrysningen efter ett skott (1,4 s) står allt still: zombier, tidtagning och skrämslar.
- **Förvarning före varje riktig zombie:** ljus som fladdrar, ett ljud eller en dörr som rör sig, cirka 2 s innan den
  syns. Ingen zombie dyker upp nära under frysningen eller i sekunden efter den.
- **Tid att skjuta:** varje zombie behöver cirka 10 s aktiv tid för att nå spelaren (12 s lätt, 10 mellan, 8 svår).
  Tiden står still under frysningen.
- **Träffzoner** (huvudskott belönas men krävs inte):

  | Zon | Verkan | Poäng |
  |---|---|---|
  | Huvud | dör direkt | 500, plus 250 om det var första skottet mot den |
  | Kropp | 2 träffar fäller (3 på "tunga" zombier, svår bana). Varje träff ger en tydlig knuff bakåt. | 100 per träff |
  | Ben | faller och kryper i en fjärdedel av farten. Räknas som en träff. Nästa träff fäller. | 150 |
  | Arm | armen lossnar, zombien går vidare. Räknas som en kroppsträff. | 100 |

- **När zombien når fram:** den greppar dig, bilden blir röd och skakar, och du förlorar ett liv. Ett skott slår den
  bakåt. Den gör det högst en gång per zombie. Du har 3 liv.
- **Förstörbart:** lådor, glas, porslin, lampor, skyltar och mannekänger. Poäng per sak. Kedjor som välter ger
  mer.
- **Bonusföremål:** 2–3 tydliga föremål per väg (gula "räknelappar" från evakueringen), som ger en engångsbonus.
  De ligger i lugna rum, så att man hinner välja om de är värda ett skott.
- **Mötesbonus:** zombien fälld utan att den nådde fram ger +200.
- **Skjuta ut ljus:** lampor går sönder och rummet blir mörkare. Det är spännande, men svårare.

## Vägval och Kinect

- **Vid vägvalen** stannar kameran i cirka 6 s och visar två dörrar med skyltar.
  - Luta överkroppen åt vänster eller höger och håll kvar 1 s. En mätare fylls på duken.
  - Eller skjut på skylten.
  - Utan val går spelet den förvalda vägen.
- **Vid kikpunkter** kan man luta sig och glimta runt ett hörn: kameran flyttas cirka 30 cm.
- **Kinect är av under möten och frysningar,** så att rekylen eller ett skott aldrig väljer väg av misstag.
- Allt fungerar utan Kinect.

## Banorna

Ritningar: `python3 demos/nattronden/tools/banor.py <ut-mapp>` ritar varje bana som en planritning med rutten,
vägvalen, zombierna (Z1, Z2 …), skrämslarna (!), det förstörbara och bonusföremålen.

| Bana | Rum i ordning | Vägval | Zombier | Minnesvärt |
|---|---|---|---|---|
| 1 Skolan (lätt) | Entré → kapprum → expedition → **lärarrum / skåpkorridor** → klassrum → korridor → aula → scenluckan | lärarrummet (porslin, falsk skrämsel, ingen zombie) eller skåpkorridoren (vaktmästaren) | 3–4 | Uppropet i högtalarna. En skolbänk skrapar själv över golvet, och sedan reser sig läraren bakom katedern. |
| 2 Gallerian (mellan) | Lastkaj → släckt rulltrappa → torget → **klädbutik / upplyst gång** → food court → vaktrum → nödutgång | klädbutiken (mannekänger, en av dem är en zombie) eller gången (en krypare under en bänk) | 5–6 | Rulltrappan startar av sig själv, och en gestalt åker ned mot dig. |
| 3 Kulverten (svår) | Kulvertlucka → kulvert → pannrum → **arkivet / vinterträdgården** → sjukhuskorridor → pumprummet → trappan upp | arkivet (trångt, nära och snabba möten) eller vinterträdgården (glas överallt, långa siktlinjer) | 8–10 | Lamporna slocknar en efter en längs kulverten. I pumprummet står den sista i larmcentralens jacka. |

Svårare nivåer: fler möten, kortare tid att skjuta, tunga zombier som tål 3 kroppsträffar, mörkare rum och glas
som skymmer.

## Grunden att bygga först

- **Bana 1** som riktig WorldScript-värld:
  - Rum med `building_shell` och `interior.furnish`, som i Säter men mindre.
  - Rutten som en tur i segment ("rooms"), med stopp vid mötena.
- **Spelet** `game.nattronden`:
  - Utgår från FRAMRYCKNINGS fiender: kapselträff per kroppsdel, frysning med tillbakaspolning och `regions()` för
    skjutbanan.
  - Har en zombie-rigg (gång, fall, krypa, greppa) och turen som pausar vid mötena.
- **Enkla skrämslar** ur Säters `haunt`: dörr, stol, ljus som slocknar.
- Därefter skolan i skjutbanans meny, och provet med kameran som för de andra spelen.
