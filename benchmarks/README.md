# Benchmarks

`godot4 --path . -- --bench <sekunder> [--quality 0|1|2] [--seed 0x..]` låter kameran gå längs stigen och skriver ut p50/p95/p99 för frame time.

Rapportera alltid: datum, GPU och drivrutin, renderare, upplösning, vsync, kvalitet, seed, antal objekt och byggtid. Skilj mätt från uppskattat. Andra processer på maskinen (till exempel skjutbanans röstprocesser) påverkar resultatet och ska noteras.

Resultat: [results/](results/).
