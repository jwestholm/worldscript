# Todo

## Terräng från riktiga höjddata
- Stöd för heightmaps som terräng: en generell terrängkind som läser ett höjdraster (text/JSON eller
  PGM-liknande textformat, inga binära texturfiler) och bygger mark, vatten och vägar som följer höjden.
- Hämta riktiga höjddata, t.ex. Lantmäteriets höjdmodell (GSD-Höjddata / Markhöjdmodell), med ett verktyg
  under tools/ på samma sätt som tools/osm_city.py hämtar OSM. Hämtningen sker offline när datan byggs,
  aldrig i spelaren (kontraktet: inget nätverk i spelaren).
- Kräver en ADR: datakälla, licens (Lantmäteriets öppna data är CC0), format och upplösning.
- Första användning: Västerås, så att Mälarstranden, Djäkneberget och åsen får rätt höjder och broarna
  får verkliga höjdskillnader.
