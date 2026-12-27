# Benchmarks

`godot4 --path . -- --bench <sekunder> [--quality 0|1|2] [--seed 0x..]` låter kameran gå längs stigen och skriver ut p50/p95/p99 för frame time.

Med `--tour <namn>` mäter samma flagga en guidad tur i stället för första
vyns rutt. `--tour-from <sekunder>` väljer var i turen mätningen börjar.
Till exempel mäter detta 52 sekunder genom huset i Borgvattnet:

```bash
godot4 --audio-driver Dummy --path . -- --demo res://demos/borgvattnet/demo.json --tour titta --tour-from 58 --bench 52 --seed 0x1876 --haunt-seed 7 --no-hud
```

`--fps-log` ger även tidtagning per kodavsnitt och `--geo-stats` räknar
scenens registrerade trianglar. Med `--headless --fixed-fps 30` kan samma
positionsförlopp jämföras på CPU med fast simuleringssteg. Frame time mäts
mot väggklockan. GPU-tid, ritanrop och renderad FPS kräver ett renderande fönster.


Rapportera alltid: datum, GPU och drivrutin, renderare, upplösning, vsync, kvalitet, seed, antal objekt och byggtid. Skilj mätt från uppskattat. Andra processer på maskinen (till exempel skjutbanans röstprocesser) påverkar resultatet och ska noteras.

Resultat: [results/](results/).
