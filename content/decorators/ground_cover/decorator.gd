extends RefCounted
## Markvegetation (dekor, ADR 0002). Täthet = profilens cover_density * årstidens cover.

const Rng = preload("res://engine/core/rng.gd")


func decorate(ctx: Object, style: Object, p: Dictionary) -> Array:
	var out: Array = []
	var rng := Rng.new(Rng.hash32(style.seed ^ Rng.hash_str("ground_cover")))
	var s := float(p["spacing_m"])
	var n := int(ceil(ctx.size / s))
	var q: float = float(style.profile["cover_density"])
	var cm: Dictionary = style.cover
	var kg := float(p["grass"]) * float(cm.get("grass", 1.0)) * q
	var kf := float(p["fern"]) * float(cm.get("fern", 1.0)) * q
	var kt := float(p["twig"]) * float(cm.get("twig", 1.0)) * q
	var road_grass: bool = style.road_mode == "gravel"
	var rows: Array = []
	rows.resize(n)
	var row_fn := func(gx: int) -> void:
		var row: Array = []
		for gz in n:
			var x := (gx + 0.5) * s + (rng.f(61, gx, gz) - 0.5) * 0.9 * s
			var z := (gz + 0.5) * s + (rng.f(62, gx, gz) - 0.5) * 0.9 * s
			if not ctx.inside(x, z) or ctx.blocked(x, z, "cover"):
				continue
			var g: Object = style.ground
			var surf: Array = g.surface(x, z) if g else ctx.nearest_surface(x, z)
			var edge := 0.0
			var mid_strip := false
			var sw: float = surf[2]
			var sd := absf(float(surf[1]))
			if surf[0] != "road" and surf[0] != "" and not surf[3]:
				if sd < sw * 0.45:
					continue
				edge = 1.0 - smoothstep(sw * 0.6, sw * 2.2, sd)
			elif surf[0] == "road":
				if sd < sw * 0.14 and road_grass:
					mid_strip = true
				elif sd < sw * 0.62:
					continue
				else:
					edge = 1.0 - smoothstep(sw * 0.65, sw * 1.4, sd)
			var bog := false
			var shore := false
			if surf[0] == "water" and float(surf[1]) < 0.15:
				continue
			elif surf[0] == "water" and float(surf[1]) < 1.6:
				shore = true
			elif surf[0] == "bog" and float(surf[1]) < 1.0:
				bog = true
			var w: float = g.canopy_at(x, z) if g else ctx.field("canopy", x, z, 0.3)
			var open := (1.0 - w) * (1.0 - w)
			var pg := (0.06 + 0.55 * open + 0.45 * edge) * kg
			var patch := smoothstep(0.38, 0.6, ctx.field("ground_variation", x * 1.9 + 31.0, z * 1.9 - 17.0, 0.5))
			var pf := 0.5 * smoothstep(0.15, 0.45, w) * patch * kf
			var pt := 0.06 * w * kt
			if shore:
				pg = 1.3 * kg + 0.4
				pf = 0.0
				pt = 0.0
			if bog:
				pg = 0.55 * kg
				pf = 0.0
				pt = 0.0
			if mid_strip:
				pg = 0.7 * kg
				pf = 0.0
				pt = 0.0
			var r := rng.f(63, gx, gz)
			var kind := ""
			if r < pg:
				kind = p["grass_kind"]
			elif r < pg + pf:
				kind = p["fern_kind"]
			elif r < pg + pf + pt:
				kind = p["twig_kind"]
			else:
				continue
			var sc := 0.75 + 0.5 * rng.f(65, gx, gz)
			if shore:
				sc *= 1.6
			if mid_strip:
				sc *= 0.6
			row.append({"id": "decor:%d:%d" % [gx, gz], "kind": kind, "variant": rng.pick(64, 4, gx, gz),
				"x": x, "y": g.height(x, z) if g else ctx.height(x, z), "z": z, "scale": sc, "rot": rng.f(66, gx, gz) * TAU})

		rows[gx] = row
	var task := WorkerThreadPool.add_group_task(row_fn, n, -1, true, "ground_cover")
	WorkerThreadPool.wait_for_group_task_completion(task)
	for r in rows:
		out.append_array(r)
	return out
