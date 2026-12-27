# FRAMRYCKNING

Fiender rycker fram längs en smutsig bakgata, från skydd till skydd. Vid varje skydd siktar de en stund (ett gult
utropstecken strax innan de skjuter) och skjuter; hinner de skjuta förlorar man ett liv. En träff fäller fienden:
huvud 150, kropp 100, arm och ben 60 poäng. Tre vågor (2, 3 och 4 fiender), tre liv.

    godot4 --audio-driver Dummy --path . -- --demo res://demos/framryckning/demo.json
    ... --wave 2          börja på våg 2

På skjutbanan: samma adapter som PANG2! (`integrations/skjutbana/`), en mapp med `worldscript.json` som pekar på
det här demot.

Delar som går att återanvända:

| del | var |
|---|---|
| spelets krok `intercept(origin, riktning)`: spelet tar skottet före världen | `engine/player/main.gd` |
| fienden: jägarens rigg med kläder (outfit), geväret i händerna (carry), sikta (aim), skjuta (fire), kroppen som kapslar (hit_segments) | `content/kinds/hunter/rig.gd`, `content/kinds/soldier/` |
| reglerna: vågor, vägar med skydd, sikta-skjuta, liv, poäng | `content/games/framryckning/game.gd` |
| världens egen palett och omgivningsljus (ljus asfalt, neutrala skuggor för skjutbanans kamera) | `engine/schema/world.json` (`palette`, `atmosphere.ambient_color`) |
| bakgatan (deterministisk) | `demos/framryckning/tools/mk_gatan.py` |

Kameranivå (skjutbanans färgguide, `tools/range_color_check.py`): median 118, 46 % bra, 26 % mörkt (innan
färglagret). Fienderna: blågrått kamouflage, nivå 86+ (syns mot de ljusa fasaderna, ljust nog för kulhål).
