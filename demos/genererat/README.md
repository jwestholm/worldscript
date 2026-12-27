# Genererade spel

Demon här är skrivna av `tools/text_to_game.py` ur en mening (prototyp utan AI, enkla nyckelord):

    python3 tools/text_to_game.py --name tva_fiender "Jag vill ha två fiender som rycker fram i en skitig stadsmiljö, vi ska bekämpa dem innan de hinner skjuta oss"
    godot4 --audio-driver Dummy --path . -- --demo res://demos/genererat/tva_fiender/demo.json

Kedjan: mening -> spel ur katalogen (`game.framryckning`, typen game) -> game_data efter spelets manifest (antal
fiender, tempo, vågor, liv) -> värld (bakgatan, smuts, klotter och skräp efter "skitig"). Motorn kontrollerar
game_data mot manifestet när demot laddas. Samma kedja kan en AI göra med katalogen (`-- --catalog fil.json`)
som kontrakt, utan att läsa motorn.

`tva_fiender` är användarens exempelmening; testerna kontrollerar att dess game_data följer manifestet.
På skjutbanan: en mapp med `worldscript.json` som pekar på demot (se `integrations/skjutbana/`).
