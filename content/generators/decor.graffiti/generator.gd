extends RefCounted
## decor.graffiti: väljer väggbitar ur byggnaden och sätter texter på dem.

const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")


func run(ctx: Object, p: Dictionary, rng: Rng, lid: String) -> Array:
	var spec: Dictionary = ctx.structure.buildings.get(p["building"], {})
	if spec.is_empty():
		return []
	var types: Array = p["room_types"]
	var room_type := {}
	for r in spec["rooms"]:
		room_type[String(r["id"]).get_file()] = r["type"]
	var inner: Array = []
	var outer: Array = []
	for pc in spec["pieces"]:
		if pc["kind"] != "wall" or (pc["a"] as Vector2).distance_to(pc["b"]) < 1.3:
			continue
		for side in ["a", "b"]:
			var sch: String = pc["scheme_" + side]
			var rid: String = pc["room_" + side]
			if sch == "exterior":
				if absf(float(pc["fy"]) - float(spec["g"])) < 0.1:
					outer.append([pc, side])
			elif types.is_empty() or room_type.get(rid, "") in types:
				inner.append([pc, side])
	var out: Array = []
	var used: Array = [] # [Vector3, halvbredd]
	var wins: Array = spec["windows"]
	var texts: Array = p["texts"]
	var tags: Array = p["tags"]
	var cols: Array = p["colors"]
	for set_i in 2:
		var pool: Array = inner if set_i == 0 else outer
		var n: int = int(p["count"]) if set_i == 0 else int(p["exterior_count"])
		if pool.is_empty():
			continue
		for i in n:
			var pick: Array = pool[rng.pick(1 + set_i * 7, pool.size(), i)]
			var pc: Dictionary = pick[0]
			var side: String = pick[1]
			var a: Vector2 = pc["a"]
			var b: Vector2 = pc["b"]
			var hz: bool = pc["horizontal"]
			var t := rng.range_f(2 + set_i * 7, 0.15, 0.85, i)
			var along := a.lerp(b, t)
			var nrm := (Vector2(0, -1) if side == "a" else Vector2(0, 1)) if hz else (Vector2(-1, 0) if side == "a" else Vector2(1, 0))
			var pos := along + nrm * (float(pc["t"]) * 0.5 + 0.012)
			var is_tag := rng.f(3 + set_i * 7, i) < 0.45
			var txt: String = tags[rng.pick(4 + set_i * 7, tags.size(), i)] if is_tag else texts[rng.pick(5 + set_i * 7, texts.size(), i)]
			var fy: float = float(pc["fy"]) if set_i == 0 else float(spec["g"]) - 0.3
			var y := fy + rng.range_f(6 + set_i * 7, 0.8, 1.9, i)
			var size := rng.range_f(8 + set_i * 7, 0.18, 0.32, i) * (1.6 if is_tag else 1.0) * (1.5 if set_i == 1 else 1.0)
			var half := size * 0.36 * txt.length() + 0.15
			var p3 := Vector3(pos.x, y, pos.y)
			var clash := false
			for u in used:
				var d3: Vector3 = (u[0] as Vector3) - p3
				if absf(d3.y) < size * 1.4 and Vector2(d3.x, d3.z).length() < half + float(u[1]):
					clash = true
			for wn in wins:
				var wc: Vector2 = wn["c"]
				if wc.distance_to(pos) < float(wn["w"]) * 0.5 + half + 0.3 and y > float(wn["y0"]) - size and y < float(wn["y1"]) + size:
					clash = true
			if half * 2.0 > a.distance_to(b) * 0.9 or clash:
				continue
			used.append([p3, half])
			var col: Array = cols[rng.pick(9 + set_i * 7, cols.size(), i)]
			var data := {"text": txt, "color": col, "size": snappedf(size, 0.01), "slant": snappedf(rng.range_f(10 + set_i * 7, -0.12, 0.12, i), 0.001),
				"style": rng.pick(11 + set_i * 7, 3, i)}
			# höjden: absolut y för fasad (ytterväggen går ner till marken), annars golv + y
			out.append(Layout.entity("g%d_%d" % [set_i, i], p["kind"], 0, pos.x, y, pos.y, atan2(nrm.x, nrm.y), 1.0, data))
	return out
