extends RefCounted
## decor.graffiti: väljer väggbitar ur byggnaden och målar graffiti på dem, så som väggar i övergivna hus ser ut:
## mest tags (lager på lager, gamla och bleka under nya), några throwups, få pieces på fasaden, och mellan dem
## budskapen (texts) som ska läsas: hastigt skrivna, i blod eller med roller, på ställen där de syns.
## Kategorier och stilar: content/graffiti_styles (se docs/graffiti.md).

const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")
const Graffiti = preload("res://content/kinds/graffiti/kind.gd")
const Lettering = preload("res://engine/presentation/lettering.gd")
const Catalog = preload("res://engine/core/catalog.gd")

## bokstavshöjd per kategori [min, max] i meter
const SIZES := {"tag": [0.2, 0.46], "throwup": [0.34, 0.62], "piece": [0.5, 0.9], "message": [0.2, 0.38], "stencil": [0.12, 0.22], "scratch": [0.06, 0.12]}


func run(ctx: Object, p: Dictionary, rng: Rng, _lid: String) -> Array:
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
		if pc["kind"] != "wall" or (pc["a"] as Vector2).distance_to(pc["b"]) < 1.0:
			continue
		for side in ["a", "b"]:
			var sch: String = pc["scheme_" + side]
			var rid: String = pc["room_" + side]
			if sch == "exterior":
				if absf(float(pc["fy"]) - float(spec["g"])) < 0.1:
					outer.append([pc, side])
			elif types.is_empty() or room_type.get(rid, "") in types:
				# vikt per rumstyp: där folk har gått (korridorer, hallar) är det mest klotter
				var wgt := int(round(float((p.get("room_weights", {}) as Dictionary).get(room_type.get(rid, ""), 1.0))))
				for k in maxi(wgt, 0):
					inner.append([pc, side])
	# stilar per kategori (världen kan välja; annars alla i katalogen)
	var cat: Object = Catalog.shared()
	var by_cat := {}
	for st in cat.of_type("graffiti_style"):
		var c: String = st.get("category", "tag")
		if not by_cat.has(c):
			by_cat[c] = []
		by_cat[c].append(st["id"])
	var chosen: Dictionary = p.get("styles", {})
	for c in chosen:
		by_cat[c] = chosen[c]
	# tagnamn: världens egna plus påhittade
	var names: Array = (p["tags"] as Array).duplicate()
	var nrng := RandomNumberGenerator.new()
	nrng.seed = rng.noise_seed(991)
	for k in int(p.get("auto_tags", 12)):
		names.append(Lettering.tag_name(nrng))
	var out: Array = []
	var used: Array = [] # [Vector3, halvbredd, halvhöjd, kategori]
	var wins: Array = spec["windows"]
	var sets := [
		["in", inner, int(p["count"]), p.get("mix", {})],
		["ut", outer, int(p["exterior_count"]), p.get("exterior_mix", {})],
		["rist", inner, int(p.get("scratch_count", 0)), {"scratch": 1.0}],
	]
	for si in sets.size():
		var set_name: String = sets[si][0]
		var pool: Array = sets[si][1]
		var n: int = sets[si][2]
		var mix: Dictionary = sets[si][3]
		if pool.is_empty() or n <= 0 or mix.is_empty():
			continue
		var s0 := si * 17
		var placed := 0
		for i in n * 4:
			if placed >= n:
				break
			var kind := _pick_mix(mix, rng.f(s0 + 1, i))
			var txt := ""
			var style_cat := kind
			match kind:
				"tag", "throwup", "piece":
					txt = names[rng.pick(s0 + 2, names.size(), i)]
				"blood":
					var bl: Array = p.get("blood_texts", [])
					if bl.is_empty():
						continue
					txt = bl[rng.pick(s0 + 2, bl.size(), i)]
					style_cat = "message"
				"scratch":
					var sc: Array = p.get("scratch_texts", [])
					if sc.is_empty():
						continue
					txt = sc[rng.pick(s0 + 2, sc.size(), i)]
				_:
					var tx: Array = p["texts"]
					txt = tx[rng.pick(s0 + 2, tx.size(), i)]
			var styles: Array = by_cat.get(style_cat, [])
			if kind == "blood":
				styles = ["graffiti_style.blood"]
			elif kind == "message":
				styles = styles.filter(func(x): return x != "graffiti_style.blood")
			if styles.is_empty():
				continue
			var style_id: String = styles[rng.pick(s0 + 3, styles.size(), i)]
			var sz_r: Array = SIZES.get(style_cat, [0.2, 0.35])
			var size := rng.range_f(s0 + 4, float(sz_r[0]), float(sz_r[1]), i) * (1.35 if set_name == "ut" else 1.0)
			if style_id.ends_with("roller"):
				size *= 1.6
			var faded := rng.f(s0 + 8, i) < 0.3 and kind != "message" and kind != "blood"
			var data := {"text": txt, "style_id": style_id, "palette": int(rng.f(s0 + 6, i) * 8.0), "size": snappedf(size, 0.01),
				"seed": int(rng.f(s0 + 5, i) * 1000000.0),
				"slant": snappedf(rng.range_f(s0 + 7, -0.1, 0.1, i) * (0.4 if style_cat == "piece" else 1.0), 0.001),
				"opacity": snappedf(rng.range_f(s0 + 9, 0.35, 0.7, i) if faded else 0.92, 0.01)}
			var dim := Graffiti.size_of(data)
			var half := dim.x * 0.5
			var pick: Array = pool[rng.pick(s0 + 10, pool.size(), i)]
			var pc: Dictionary = pick[0]
			var side: String = pick[1]
			var a: Vector2 = pc["a"]
			var b: Vector2 = pc["b"]
			var hz: bool = pc["horizontal"]
			var wl := a.distance_to(b)
			if half * 2.0 > wl - 0.2:
				continue
			var m := (half + 0.1) / wl
			var t := lerpf(m, 1.0 - m, rng.f(s0 + 11, i))
			var along := a.lerp(b, t)
			var nrm := (Vector2(0, -1) if side == "a" else Vector2(0, 1)) if hz else (Vector2(-1, 0) if side == "a" else Vector2(1, 0))
			var pos := along + nrm * (float(pc["t"]) * 0.5 + 0.012)
			var fy: float = float(pc["fy"]) if set_name != "ut" else float(spec["g"]) - 0.3
			var lo := 0.7 if kind == "scratch" else (0.5 if kind == "tag" else 0.95)
			var hi := 1.5 if kind == "scratch" else (2.1 if kind == "tag" else 1.8)
			if set_name == "ut":
				lo += 0.5
				hi += 0.6
			var y := fy + rng.range_f(s0 + 12, lo, hi, i)
			var p3 := Vector3(pos.x, y, pos.y)
			# budskap, pieces och throwups får inte täckas; tags får hamna över gamla tags (så ser väggar ut)
			var clash := false
			for u in used:
				var d3: Vector3 = (u[0] as Vector3) - p3
				var near := absf(d3.y) < dim.y * 0.5 + float(u[2]) and Vector2(d3.x, d3.z).length() < half + float(u[1])
				if near and not (kind == "tag" and u[3] == "tag" and rng.f(s0 + 13, i) < 0.4):
					clash = true
					break
			for wn in wins:
				var wc: Vector2 = wn["c"]
				if wc.distance_to(pos) < float(wn["w"]) * 0.5 + half + 0.2 and y > float(wn["y0"]) - dim.y * 0.5 and y < float(wn["y1"]) + dim.y * 0.5:
					clash = true
			if clash:
				continue
			used.append([p3, half, dim.y * 0.5, kind])
			placed += 1
			# variant = ordning för decal-sorteringen: senare målat ligger överst
			out.append(Layout.entity("g%d_%d" % [si, i], p["kind"], out.size() % 100, pos.x, y, pos.y, atan2(nrm.x, nrm.y), 1.0, data))
	return out


static func _pick_mix(mix: Dictionary, f: float) -> String:
	var tot := 0.0
	for k in mix:
		tot += float(mix[k])
	var acc := 0.0
	for k in mix:
		acc += float(mix[k]) / maxf(tot, 0.0001)
		if f <= acc:
			return k
	return mix.keys()[-1] if not mix.is_empty() else "tag"
