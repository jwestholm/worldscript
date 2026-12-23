extends RefCounted
## decor.graffiti: väljer väggbitar ur byggnaden och sätter texter på dem.

const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")
const Paint = preload("res://content/kinds/graffiti/kind.gd")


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
	var blood: Array = p.get("blood_texts", [])
	var scratches: Array = p.get("scratch_texts", [])
	for set_i in 3:
		# 0 inne, 1 fasad, 2 ristat i väggarna (små nummer, streck)
		var pool: Array = inner if set_i != 1 else outer
		var n: int = [int(p["count"]), int(p["exterior_count"]), int(p.get("scratch_count", 0))][set_i]
		if set_i == 2 and scratches.is_empty():
			continue
		if pool.is_empty():
			continue
		for i in n:
			var pick: Array = pool[rng.pick(1 + set_i * 7, pool.size(), i)]
			var pc: Dictionary = pick[0]
			var side: String = pick[1]
			var a: Vector2 = pc["a"]
			var b: Vector2 = pc["b"]
			var hz: bool = pc["horizontal"]
			var is_tag := rng.f(3 + set_i * 7, i) < 0.45 and set_i != 2
			var is_blood := false
			var txt: String
			if set_i == 2:
				txt = scratches[rng.pick(4 + set_i * 7, scratches.size(), i)]
			elif is_tag:
				txt = tags[rng.pick(4 + set_i * 7, tags.size(), i)]
			elif set_i == 0 and not blood.is_empty() and rng.f(12 + set_i * 7, i) < float(p.get("blood_share", 0.35)):
				txt = blood[rng.pick(13 + set_i * 7, blood.size(), i)]
				is_blood = true
			else:
				txt = texts[rng.pick(5 + set_i * 7, texts.size(), i)]
			var size := rng.range_f(8 + set_i * 7, 0.18, 0.32, i) * (1.6 if is_tag else 1.0) * (1.5 if set_i == 1 else 1.0)
			if set_i == 2:
				size = rng.range_f(8 + set_i * 7, 0.07, 0.13, i)
			if is_blood:
				size *= 1.25
			var half := Paint.width_of(txt, size) * 0.5
			var wl := a.distance_to(b)
			if half * 2.0 > wl - 0.3:
				continue
			# hela texten på väggbiten: mitten minst en halv bredd + 15 cm från ändarna
			var m := (half + 0.15) / wl
			var t := lerpf(m, 1.0 - m, rng.f(2 + set_i * 7, i))
			var along := a.lerp(b, t)
			var nrm := (Vector2(0, -1) if side == "a" else Vector2(0, 1)) if hz else (Vector2(-1, 0) if side == "a" else Vector2(1, 0))
			var pos := along + nrm * (float(pc["t"]) * 0.5 + 0.012)
			var fy: float = float(pc["fy"]) if set_i != 1 else float(spec["g"]) - 0.3
			var y := fy + rng.range_f(6 + set_i * 7, 1.05, 1.85, i)
			if set_i == 2:
				y = fy + rng.range_f(6 + set_i * 7, 0.7, 1.5, i)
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
			if clash:
				continue
			used.append([p3, half])
			var col: Array = cols[rng.pick(9 + set_i * 7, cols.size(), i)]
			var stl := 2 if is_tag and rng.f(11 + set_i * 7, i) < 0.5 else 0
			if is_blood:
				col = p.get("blood_color", [0.36, 0.03, 0.02])
				stl = 1
			elif set_i == 2:
				col = [0.82, 0.8, 0.74]
				stl = 3
			var data := {"text": txt, "color": col, "size": snappedf(size, 0.01), "slant": snappedf(rng.range_f(10 + set_i * 7, -0.12, 0.12, i) * (0.4 if is_blood else 1.0), 0.001),
				"style": stl}
			# höjden: absolut y för fasad (ytterväggen går ner till marken), annars golv + y
			out.append(Layout.entity("g%d_%d" % [set_i, i], p["kind"], 0, pos.x, y, pos.y, atan2(nrm.x, nrm.y), 1.0, data))
	return out
