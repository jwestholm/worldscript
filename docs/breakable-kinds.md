# Kinds som går sönder: konventioner

Se [ADR 0007](adr/0007-fysik-och-sonderslag.md) och [planen](breakables-plan.md).
Motorn (`engine/damage/`) kan slå sönder vilken kind som helst. Den blir bättre ju
mer kinden berättar om sig själv.

## Det motorn läser

1. **Ytnamn = material.**
   - Varje yta i en kinds mesh har ett namn: `Geo.commit(..., name)`,
     `PG.Parts.get_st(name)` eller `F.surfaces()`.
   - Namnet översätts till ett brottmaterial via
     `engine/damage/break_materials.json`. Först letas det bland `materials`, sedan
     bland `aliases`.
   - Använd därför namn som `glass`, `porcelain`, `ceramic`, `screen`, `bulb`,
     `mirror`, `plastic`, `wood`, `board`, `metal`, `fabric`, `paper`, `plant`,
     `soil` eller `stone`, eller ett alias som `chrome`, `cloth` eller `oak`.
   - En yta per material och mesh. Glas och porslin ska **aldrig** slås ihop med trä
     i samma yta.
2. **Komponenter = delar.**
   - En komponent är en sammanhängande bit geometri inom en yta, svetsad på läge.
   - Motorn bryter komponenten som träffas. Resten av ytan sitter kvar.
   - Bygg därför ben, skivor, böcker, prismor och liknande som **separata slutna
     kroppar**: en `Geo.box` per bräda, inte en enda sammanhängande hud.
   - Komponenter som ska kunna lossna en och en (böcker i en hylla, tallrikar i en
     trave) listas i `break.loose`.
3. **Tunnväggigt eller solitt** bestäms av materialet. Glas och porslin är skal och
   får tjocklek när de krossas.
   - En vas eller ett glas byggs som en **dubbel lathe**, med insida och utsida och
     en avrundad kant. Då ser bitarna rätt ut.
   - Ett platt glas (tavelglas, ruta) är en tunn låda eller en quad med namnet
     `glass`.
4. **Noder.**
   - Ett mesh per MeshInstance3D går bra, liksom flera.
   - Ljus (OmniLight3D, SpotLight3D) som är barn till kindens nod släcks när en yta
     av materialet `bulb` (eller det som `break.light_requires` säger) går sönder.
   - En hängande del ligger under en egen Node3D vars origo är upphängningspunkten,
     till exempel `Hang` för en tavla eller `Pendant` för en taklampa.

## Manifestets block `break` (valfritt)

```json
"break": {
  "material": "wood",                 // ytor utan känt namn
  "surfaces": {"face": "screen"},     // ytnamn -> material (före aliases)
  "loose": ["books"],                 // ytor vars komponenter lossnar en och en
  "anchor": "rest",                   // rest (står fritt, kan välta/knuffas) | fixed (fast, rör sig aldrig) | wall | ceiling
  "hang": {"node": "Hang", "strength": 2, "torn": ["cord"]},  // del som hänger i en punkt: gungar och släpper efter 'strength' skott (ett skott räknas en gång); 'torn' = ytor som slits av och försvinner när den släpper
  "mass_kg": 12,                      // annars uppskattat ur volym och densitet
  "light_requires": ["bulb"],
  "value_sek": 899,                   // (spel) vad saken kostar, används av PANG!
  "part_share": {"smoked": 0.15},     // (spel) ytor som är en utbytbar del: andel av priset när de går sönder
  "liquid": {"color": [0.72, 0.78, 0.8], "litres": 0.8, "jet": false, "seconds": 25, "sound": "water_spray"}
                                      // det som rinner ut när saken går sönder (jet: under tryck, sprutar vid
                                      // första träffen i 'seconds' s); liquid_by_variant: en per variant eller null
}
```

Genomslag: varje material har `stop_j_cm` i engine/damage/break_materials.json, energin kulan förlorar per cm
(kalibrerat för 5,56x45 NATO, ca 1750 J: papper ca 28 cm, furu ca 30 cm, gips ca 20 cm). Skal räknas på
väggtjockleken (en vägg i tallrikar och rutor, två i koppar och vaser), massiva delar på sträckan genom delen.
Kulan fortsätter med det som är kvar; föremålet får den del av rörelsemängden som motsvarar energin det tog upp.
Bara byggnaden stoppar allt. Spröda lösa delar (tallrikar i ett diskställ) krossas av ett skott.

Det som vilar på en del som krossas (frukten i skålen, blommorna i vasen, skärmen på bordslampans fot)
lossnar och faller av sig självt; lossnar ytan i `light_requires` slocknar lampan. Inget att
deklarera, utom i taklampor (`anchor: ceiling`) där inget faller den vägen.

En kula som stannar i en del lämnar mycket energi där: var 600 J räknas som en träff till (en hyllbräda
knäcks av ett skott som går på längden). Lösa saker som faller (skålen från hyllan) bär sitt föremål med
sig och säger `broke` med `loose: true` när de krossas. Fönsterglas i byggnadens skal (spegelytor av sorten
glass) går sönder som glas: ett hål, resten sitter kvar sprucket.

Spelet bestämmer studsar: `breakables.deflect` (Callable) får varje träff och svarar `{}` eller
`{dir, keep, sound, sparks}`. Signalen `flew` säger varje sträcka kulan for; `near_path()` och `nudge()`
låter spelet knuffa det som var nära (lufttryck).

## Utseende

- **Vertexfärg i sRGB, lagrad linjärt** (`Color.srgb_to_linear()`), som i övriga kinds.
- **Inga texturer.** Mönster, skärmbilder och etiketter skrivs i shaders eller som
  geometri.
- **Modernt hem:**
  - rena former med avrundade kanter (avfasning med `Geo.hull`/`loft` eller extra
    lådor)
  - riktiga mått i meter
  - lätt glans på lack och plast, matt textil

## Granska

- **Provark för en kind** (snabbast, ett fönster öppnas en kort stund):
  `godot4 --audio-driver Dummy --path . --script res://tools/kind_sheet.gd -- <kind> <ut.png> '[{"variant":0},{"variant":1}]' 0.9 1.2`
- **I demot:** lägg kinden i `demos/pang/worlds/prylar*.json` med `structure.place`
  och ta en bild med `demos/pang/tools/shot.sh` (se skriptet).
- Kör testerna: `godot4 --headless --audio-driver Dummy --path . --script res://tests/run_tests.gd`.
  Det ska bli 0 fel.
