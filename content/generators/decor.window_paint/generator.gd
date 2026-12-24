extends RefCounted
## decor.window_paint: något på insidan av fönstren i valda rum (målade rutor, eller med kind och inset_m
## föremål en bit in i rummet: window_thing).

const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")


func run(ctx: Object, p: Dictionary, rng: Rng, _lid: String) -> Array:
	var spec: Dictionary = ctx.structure.buildings.get(p["building"], {})
	if spec.is_empty():
		return []
	var only: Array = p["rooms"]
	var rt: Array = p["room_types"]
	var types := {}
	var floor_y := {}
	for r in ctx.structure.rooms:
		types[String(r["id"])] = String(r.get("type", ""))
		floor_y[String(r["id"]).get_file()] = float(r.get("y", 0.0))
	var out: Array = []
	var i := 0
	for w in spec.get("windows", []):
		var rid := String(w.get("room", ""))
		if not only.is_empty() and not (rid.get_file() in only):
			continue
		if String(p["room_prefix"]) != "" and not rid.get_file().begins_with(String(p["room_prefix"])):
			continue
		if not rt.is_empty() and not (String(types.get(rid, types.get(String(p["building"]) + "/" + rid, ""))) in rt):
			continue
		i += 1
		if rng.f(1, i) > float(p["share"]):
			continue
		var c: Vector2 = w["c"]
		var hz: bool = w["horizontal"]
		var outs := float(w["out"])
		var t := float(w["t"])
		# glaset sitter t*0.12 utåt från väggens mitt; färgen på insidan av det
		var off := t * 0.12 - 0.012 - float(p["inset_m"])
		var pos := c + (Vector2(0, outs) if hz else Vector2(outs, 0)) * off
		# framsidan (+z lokalt) inåt rummet
		var rot := (0.0 if outs < 0.0 else PI) if hz else (PI * 0.5 if outs < 0.0 else -PI * 0.5)
		var data: Dictionary = (p["data"] as Dictionary).duplicate(true)
		data["w"] = snappedf(float(w["w"]) - 0.1, 0.01)
		data["h"] = snappedf(float(w["y1"]) - float(w["y0"]) - 0.1, 0.01)
		data["seed"] = float(i * 37 % 997) + 1.0
		# fönstrets mitt över rummets golv (för föremål som står på golvet)
		data["above_floor"] = snappedf((float(w["y0"]) + float(w["y1"])) * 0.5 - float(floor_y.get(rid.get_file(), float(w["y0"]) - 0.9)), 0.01)
		out.append(Layout.entity("%s_%d" % [String(p["kind"]), i], p["kind"], int(rng.f(2, i) * float(p["variants"])) % maxi(1, int(p["variants"])), pos.x, (float(w["y0"]) + float(w["y1"])) * 0.5, pos.y, rot, 1.0, data))
	return out
