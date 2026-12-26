extends RefCounted
## ResolvedLayout: allmän lista över entiteter + ankare. Ren data, hashbar, sparbar.
## Entitet: {"id", "kind", "variant", "x", "y", "z", "rot", "scale", "data"?}
## ID = "<lager-id>/<lokalt id>", stabilt oberoende av byggordning.


static func entity(id: String, kind: String, variant: int, x: float, y: float, z: float, rot: float = 0.0, scale: float = 1.0, data: Dictionary = {}) -> Dictionary:
	var e := {"id": id, "kind": kind, "variant": variant, "x": x, "y": y, "z": z, "rot": rot, "scale": scale}
	if not data.is_empty():
		e["data"] = data
	return e


static func layout_hash(layout: Dictionary) -> String:
	var lines := PackedStringArray()
	for e in layout["entities"]:
		var data := ""
		if e.has("data"):
			data = JSON.stringify(e["data"], "", true)
		lines.append("%s|%s|%d|%.2f|%.2f|%.2f|%.3f|%.3f|%s" % [e["id"], e["kind"], e["variant"], e["x"], e["y"], e["z"], e["rot"], e["scale"], data])
	lines.sort()
	lines.append("anchors:" + JSON.stringify(layout.get("anchors", {}), "", true))
	return "\n".join(lines).sha256_text()


static func count_by_kind(layout: Dictionary) -> Dictionary:
	var out := {}
	for e in layout["entities"]:
		out[e["kind"]] = int(out.get(e["kind"], 0)) + 1
	return out


static func find(layout: Dictionary, id: String) -> Dictionary:
	for e in layout["entities"]:
		if e["id"] == id:
			return e
	return {}


## Punkt (u, v) i ett rum som ritades ovridet, i rummets (u, v) när rummet vridits turn x 90 grader
## (building.plan turn_deg: +x mot +z). Används av möbleraren och turerna så att de följer med när huset vänds.
static func turn_uv(u: float, v: float, turn: int) -> Vector2:
	var w := Vector2(u - 0.5, v - 0.5)
	for i in posmod(turn, 4):
		w = Vector2(-w.y, w.x)
	return w + Vector2(0.5, 0.5)
