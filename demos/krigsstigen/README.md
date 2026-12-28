# KRIGSSTIGEN (första stoppet)

FRAMRYCKNING framför Säters fasta paviljong i dagsljus: fiender kommer runt husets hörn och ut genom entrén och
springer mellan bilar, bänkar och stenblock mot skytten. Första steget mot krigsstigen i Säter (en stig med flera
stopp, se docs/plan/skjutbana-worldscript.md).

    python3 demos/krigsstigen/tools/mk_krigsstigen.py          skriver demo.json och worlds/sater_strid.json
    godot4 --audio-driver Dummy --path . -- --demo res://demos/krigsstigen/demo.json
    python3 integrations/skjutbana/live_check_dryrun.py --game krigsstigen --targets --n 6

Världen ärver `demos/sater/worlds/sater_dag.json` (som ärver `sater.json`) utan spökhändelser: `add_layers` lägger
till skydden och `layer_params` gör taket ljusare. Solen står bakom skytten och gräset är ljust halmgult, så att
skjutbanans kamera ser kulhålen: `tools/range_report.py` godkänner vyn (66 % bra, 17 % mörkt). Stenblocken
närmast är `structure.place` med `scale` 1,5. Inte i skjutbanans
meny än.
