# Västerås – drönarflygning en sommarkväll

Ungefär 3½ minuter. Flygningen går från Brandthovda längs E18 in till Stora torget. Därifrån runt Domkyrkan, förbi
Skrapan, längs Svartån och ut över Mälaren. Den slutar i solnedgång, när staden tänder lamporna.

Kartan är © OpenStreetMap-bidragsgivare (ODbL), se [ADR 0005](../../docs/adr/0005-kartdata-osm.md).

## Köra

    godot4 --path . -- --demo res://demos/vasteras/demo.json --tour --quality 2

Ordinarie flagga för en film utan text i hörnet: `--no-hud`. Bygget tar ungefär 30–40 s.

## Filer

- `data/vasteras.json`: staden i meter, gjord av `tools/osm_city.py` ur rådatan i `data/src/`.
- `worlds/kvallen.json`: världen innehåller
  - generatorn `city.osm` med patchar för landmärken, stadsdelar, omland och rekvisita (fåglar, skyltar, kaféer,
    båtar, ballonger, tåg, torn, skyltportaler)
  - trafik: bilar, bussar, gående med hund och cyklister
  - gatumöbler ur OSM
- `demo.json`: turen (skrivs av `tools/tour.py`) och laddningsskärmen. Turens `sky` tonar ljuset från kvällssol
  (`golden`) till efterglöd (`afterglow`) under den sista minuten.
- `REFERENS.md`: vad som är verifierat om husen och vad som är gissat.

## Hjälpskript (`tools/`, Python med numpy, körs från repots rot)

1. `clear.py` gör en höjdkarta över hus och träd (`tools/out/hmap.npy`). Den används för kamerans fria höjd.
2. `tour.py` skriver turen i `demo.json` och kontrollerar varje bana mot höjdkartan ("<<< FÖR LÅGT").
3. `place_bb.py ads.json ut.json` placerar reklamskyltar vid vägarna.
4. `boats.py` lägger båtarnas banor på vatten.
