# WorldScript-spelen i skjutbanan

Fem menyrader, samma adapter: `pang2`, `framryckning`, `pop3d`, `skjutprylar3d` och `pryljakt3d` (mappen `assets/games/<id>/`). Ett nytt
WorldScript-spel i skjutbanan = en mapp med `worldscript.json` (vilket demo) + en rad i `content/menu.json`.

Skjutbanan använder WorldScript som världsmotor. De är två produkter: WorldScript vet inget om skjutbanan, och
skjutbanan startar WorldScript som en egen process och pratar över stdin/stdout ([värdprotokollet](../../docs/host-protocol.md)),
som den redan gör med skyttegravens 3D-motor.

```
skjutbanan (Python/pygame)                          WorldScript (Godot)
  menyn: content/menu.json "pang2"
  GameScene -> content/games/worldscript_game.py
    kalibrering (som skyttegraven), sedan
    Popen godot4 ... --window <spelytan> --stdin-shots  ->  ramlöst fönster exakt över spelytan
    mikrofonens skott (audio_peak_detector)  -- SHOT t ålder -->  fryser, visar bilden 0,28 s före skottet
    kamerans hål (hit_input, spelytans px)   -- HIT x y b h -->  skjuter genom punkten när bilden släpper
    <-- [WS] READY / PLAYABLE / FROZEN / THAWED / HIT
    Godot avslutas (eller ESC)  -> tillbaka till menyn
```

Filer:

- `worldscript_game.py`: adaptern (källan; kopian i skjutbanan är `content/games/worldscript_game.py`, samma fil)
- `live_check.py`: provskott genom hela kedjan på den riktiga banan (kamera, kalibrering), utan gevär
- `try_adapter.py`: kör adaptern mot skjutbanans riktiga moduler utan projektor, kamera eller mikrofon
  (`--menu pang2`, `--menu skjutprylar3d` osv. bygger spelet via menyn som startGame gör)
- `object_mode_selftest.py`: adapterns objektläge mot skjutbanans riktiga register (se nedan)

## Prova utan hårdvara

    cd worldscript
    python3 integrations/skjutbana/try_adapter.py --menu pang2

Förväntat: fyra `[WORLDSCRIPT] HIT test<n> <kind>/<material>` (tv:n, bokhyllan, soffan).

## Prov utan gevär på den riktiga banan (projektorn och kameran på)

    cd /home/jw/skjutbana/skjutbana && python3 /home/jw/worldscript/integrations/skjutbana/live_check.py

Startar PANG2! via automations-API:t, skjuter nio projicerade provskott (`testShot`: skjutbanan ritar ett mörkt
hål, adaptern skickar det till WorldScript som `DOT` så att det syns överst, ett syntetiskt skottljud fryser bilden)
och skriver för varje: fryste WorldScript, hittade kameran hålet (`hit_ok` = inom 6 px), vad WorldScript sköt och
hur långt ifrån. Lappar tavlan och går tillbaka till menyn.

## Prov med riktiga skott (projektorn på)

1. Starta skjutbanan som vanligt och välj **PANG2!** i menyn (eller `send_command("startGame", {"id": "pang2"})`).
   Kalibreringen går först (högst 12 s), sedan öppnas WorldScript över spelytan. Banan är spelbar efter ca 20 s
   (`[WS] PLAYABLE` i `/data/skjutbana/worldscript_game.log`).
2. Skjut ett skott på något tydligt (tv:n, en lampa). Väntat i loggen:
   `[WS] FROZEN ... rewind ~300 ms`, sedan `[WS] THAWED`, sedan `[WS] HIT <id> home_tv/screen u,v`.
3. Jämför `u,v` med var hålet sitter i duken (andelar av spelytan från övre vänstra hörnet).
4. Vänster/höger pil byter bana (skjutbanans fönster skickar tangenterna vidare med `KEY`; har Godot-fönstret
   fokus fungerar de där direkt). ESC går tillbaka till menyn (i skjutbanans fönster via GameScene, i Godot-fönstret
   avslutar ESC WorldScript och adaptern återgår till menyn).

Om skott inte blir träffar: kontrollera att `[WS] FROZEN` kommer (mikrofonen) och att skjutbanans
hit_input ger träffar (kameran). Rörelse i bilden ska inte synas mellan bilderna före och efter skottet tack vare
frysningen med bakåtspolning; kvarvarande rörelse kan justeras med `WORLDSCRIPT_REWIND_S` och `WORLDSCRIPT_FREEZE_S`.

Inställningar: `assets/games/pang2/worldscript.json` i skjutbanan (menyradens `path`): `dir`, `godot`, `demo`,
`colorsafe`, `freeze_s`, `rewind_s`. Ett nytt WorldScript-spel = en sådan mapp + en rad i menu.json.
Miljövariabler går före: `WORLDSCRIPT_DIR`, `WORLDSCRIPT_GODOT`, `WORLDSCRIPT_DEMO`, `WORLDSCRIPT_COLORSAFE`
(off/mild/medium/strong), `WORLDSCRIPT_FREEZE_S` (1.4), `WORLDSCRIPT_REWIND_S` (0.28), `WORLDSCRIPT_GODOT_ARGS`.

## Objektläget (spel med mål: SKJUTPRYLAR 3D)

Utan objektläge ger adaptern skjutbanan inga träffytor. Skjutbanan söker då hålet med täthetsmetoden över hela
spelytan (standard sedan 2026-11-25) och skickar punkten. Ett spel med tydliga mål kan i stället göra som
skjutbanans eget Skjutprylar:

1. WorldScript skriver målen som rektanglar (`[WS] REGIONS`).
2. Adaptern ger dem till skjutbanan som träffytor med objektfrågan.
3. Objektfrågan avgör varje skott. Ett bekräftat mål ger `HIT` i dess punkt, allt annat ger `MISS` (en bom). Den
   vanliga träffen loggas bara som jämförelse.

Mellan skotten finns inga mål på skärmen. Då gäller den vanliga vägen.

På med `WORLDSCRIPT_OBJECT_REGIONS=1` eller `"object_regions": true` i spelets `worldscript.json`. Det är av som
standard och inte provat med kamera än. Jämför med och utan på samma bord: `[WORLDSCRIPT] objektfrågan: ...`
och `[PRYL] ...` i loggarna.

    cd /home/jw/skjutbana/skjutbana && SDL_VIDEODRIVER=dummy PYTHONPATH=. \
        python3 /home/jw/worldscript/integrations/skjutbana/object_mode_selftest.py

## En mening i stället för ett demo (steget mot tal till spel)

`"text": "..."` i `worldscript.json` (eller `WORLDSCRIPT_TEXT` i miljön) gör att adaptern bygger spelet ur meningen
med `tools/text_to_game.py` innan WorldScript startar. Samma mening ger samma spel. Demot hamnar i
`demos/genererat/_tal_<hash>/`, som git inte följer. Går det inte startar adapterns vanliga demo.

    WORLDSCRIPT_TEXT="Prylar som dyker upp en i taget på ett bord, fyra sekunder, på våren" \
        python3 integrations/skjutbana/try_adapter.py --menu skjutprylar3d

Skjutbanans röststyrning (kb-whisper) kan skicka sin text hit; det är nästa steg.

## Torrkörning av live_check

`live_check_dryrun.py` kör `live_check.py` mot en låtsasskjutbana med samma automations-API: den startar WorldScript
själv och gör `testShot` till `SHOT` + `HIT`. Kameran svarar alltid rätt, så provet prövar `live_check` och spelen,
inte kameran. Kör det innan provet på den riktiga skjutbanan:

    python3 integrations/skjutbana/live_check_dryrun.py --game pryljakt3d --targets --n 7
    python3 integrations/skjutbana/live_check_dryrun.py --game framryckning --targets --n 6

Hela dagens prov utan vapen i ett svep (alla spel, rutnät och mål, tabell på slutet): `day_test.py`, med `--dry`
mot låtsasskjutbanan och `--only <spel>` för ett spel.

