# Västerås – drönarflygning en sommarkväll

Ungefär 3½ minuter. Flygningen går från Brandthovda längs E18 in till Stora torget. Därifrån runt Domkyrkan, förbi
Skrapan, längs Svartån och ut över Mälaren. Den slutar i solnedgång, när staden tänder lamporna.

Kartan är © OpenStreetMap-bidragsgivare (ODbL), se [ADR 0005](../../docs/adr/0005-kartdata-osm.md).

## Köra

    godot4 --path . -- --demo res://demos/vasteras/demo.json --tour --quality 2

Utan statustext i hörnet: `--no-hud`. Bygget tar ungefär 30–40 s.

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

1. `tour.py` skriver turen i `demo.json` och kontrollerar varje bana mot husens och trädens höjder ("<<< FÖR LÅGT").
2. `boats.py` lägger båtarnas banor på vatten (`tools/out/boats_out.json`).

Båda använder det generella verktyget `tools/osm_tour.py`, som också går att köra direkt på vilket OSM-demo som helst:

    python3 tools/osm_tour.py check demos/vasteras/demo.json demos/vasteras/data/vasteras.json --tall 590,1365,95
    python3 tools/osm_tour.py place demos/vasteras/tools/ads.json ut.json demos/vasteras/data/vasteras.json   # reklamskyltar längs vägen

Bygget: `--build-profile` skriver ut tiden per generator och kind.

## Bygga om stadsdatan

    xz -dk demos/vasteras/data/src/*.xz
    python3 tools/osm_city.py demos/vasteras/data/src/overpass.json demos/vasteras/data/src/osrm_route.json \
        demos/vasteras/data/vasteras.json --bbox 59.5985,16.5330,59.6235,16.6160 --center 59.6114,16.5440 \
        --street-trees 1500

(Ta bort de uppackade .json-filerna efteråt.) Ny data ger ny layout och därmed en ny världshash.
