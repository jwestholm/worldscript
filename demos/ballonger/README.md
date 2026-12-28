# POP THE BALLOON (WorldScript)

Skjutbanans eget tvåspelarspel (`content/games/pop_the_balloon_game.py` i skjutbanan) med samma regler, men med
riktiga ballonger (kinden `party_balloon`) som svävar över en ljus sommarpark. Steg i motorbytet: ett av
skjutbanans 2D-spel som WorldScript-spel.

- Spelare 1 blå, spelare 2 rosa, gula powerups. Ett skott var per nivå: SPELARE X, 3, 2, 1, NU!, 20 sekunder.
- Egen ballong 100 poäng plus 5 per sekund kvar; bara motståndarens: FEL FÄRG och en miss; inget: MISS.
- Tre missar slår ut (nivån spelas klart). Först att poppa alla sina vinner, annars poäng efter 30 nivåer.
- Ballongerna lever i spelytans bildpunkter (1280 bred, som originalet) och visas på ett plan strax bakom duken.
  Träffen prövas där ballongerna var när det small (age_s), inte där de flugit sedan.
- Missade skott går vidare in i parken (hål i marken, trädet).
- Inga människor i världen. Parken är ljusad för skjutbanans kamera (värld: palette, atmosphere).

Kör: `godot4 --audio-driver Dummy --path . -- --demo res://demos/ballonger/demo.json`

Kontroller: `python3 tools/range_report.py res://demos/ballonger/demo.json` (67 % bra, 9 % mörkt, median 134),
`tools/range_cuts.gd` (0), testerna i `tests/run_tests.gd` (_test_ballonger).
