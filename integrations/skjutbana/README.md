# PANG2! och FRAMRYCKNING i skjutbanan

Två menyrader, samma adapter: `pang2` (assets/games/pang2) och `framryckning` (assets/games/framryckning). Ett nytt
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
  (`--menu pang2` eller `--menu framryckning` bygger spelet via menyn som startGame gör)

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
