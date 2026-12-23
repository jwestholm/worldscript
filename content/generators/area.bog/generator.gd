extends RefCounted

const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")


class Sink:
	var ctx: Object
	var surf: Dictionary
	var level := 0.0
	var depth := 0.5
	var pools: Array = [] # [Vector2, radius]
	var n: FastNoiseLite

	func modify(_c: Object, x: float, z: float, h: float) -> float:
		var sd: float = ctx.surface_signed(surf, x, z)
		if sd > 6.0:
			return h
		var inside := 1.0 - smoothstep(-4.0, 6.0, sd)
		var flat := level + 0.12 * n.get_noise_2d(x * 3.0, z * 3.0)
		for p in pools:
			var d := Vector2(x, z).distance_to(p[0])
			if d < float(p[1]) * 1.6:
				flat -= 0.45 * (1.0 - smoothstep(float(p[1]) * 0.55, float(p[1]) * 1.5, d))
		return lerpf(h, flat, inside)


func run(ctx: Object, p: Dictionary, rng: Rng, lid: String) -> Array:
	var r := float(p["radius_m"])
	var c := Vector2.ZERO
	var best := -1e9
	for i in 40:
		var cand := Vector2(rng.range_f(1, r + 6.0, ctx.size - r - 6.0, i), rng.range_f(2, r + 6.0, ctx.size - r - 6.0, i))
		var score := 0.0
		if p["near"] != "":
			var line: Object = ctx.route(p["near"])
			if line != null:
				score -= absf(line.distance(cand.x, cand.y) - r - 8.0) if line.distance(cand.x, cand.y) < 1e5 else 60.0
			var an: Dictionary = ctx.anchor(p["near"])
			if not an.is_empty():
				score -= absf(cand.distance_to(an["pos"]) - r - float(an["radius"]) - 6.0)
		for a in p["avoid"]:
			var av: Dictionary = ctx.anchor(a)
			if not av.is_empty():
				score += minf(cand.distance_to(av["pos"]) - float(av["radius"]) - r, 0.0) * 4.0
		for s in ctx.surfaces:
			if ctx.surface_gap(s, cand.x, cand.y) < r + 2.0:
				score -= 40.0
		if score > best:
			best = score
			c = cand
	var wob := [rng.range_f(3, 0.08, 0.18), rng.f(4) * TAU, rng.range_f(5, 0.04, 0.1), rng.f(6) * TAU]
	ctx.add_area_surface("bog", c, r, lid, wob)
	var surf: Dictionary = ctx.surfaces[ctx.surfaces.size() - 1]
	ctx.add_anchor(lid, {"pos": c, "radius": r, "type": "bog"})
	ctx.reserve({"owner": lid, "tags": ["bog"], "shape": "circle", "center": c, "inner": r * 0.9, "outer": r * 1.35,
		"block": {"objects": r * 0.95}})
	var sink := Sink.new()
	sink.ctx = ctx
	sink.surf = surf
	sink.depth = float(p["depth_m"])
	sink.level = ctx.height(c.x, c.y) - sink.depth
	sink.n = FastNoiseLite.new()
	sink.n.seed = rng.noise_seed(7)
	sink.n.frequency = 0.05
	var out: Array = []
	for i in int(p["pools"]):
		for attempt in 12:
			var ang := rng.f(10, i, attempt) * TAU
			var pr := rng.range_f(11, 1.4, 3.8, i, attempt)
			var pc := c + Vector2(cos(ang), sin(ang)) * rng.range_f(12, 0.0, r * 0.6, i, attempt)
			var ok := true
			for q in sink.pools:
				if pc.distance_to(q[0]) < pr + float(q[1]) + 1.5:
					ok = false
			if ok:
				sink.pools.append([pc, pr])
				break
	ctx.height_mods.append(sink)
	for i in sink.pools.size():
		var q: Array = sink.pools[i]
		var pc: Vector2 = q[0]
		var pw := [0.12, snappedf(rng.f(14, i) * TAU, 0.001), 0.06, snappedf(rng.f(15, i) * TAU, 0.001)]
		q.append(pw)
		ctx.add_area_surface("water", pc, float(q[1]), lid, pw)
		out.append(Layout.entity("pool%d" % i, p["pool_kind"], 0, pc.x, sink.level - 0.12, pc.y, 0.0, 1.0, {"radius_m": snappedf(q[1], 0.01), "wobble": q[2]}))
	for i in int(p["pine_count"]):
		for attempt in 10:
			var ang := rng.f(20, i, attempt) * TAU
			var pc := c + Vector2(cos(ang), sin(ang)) * r * sqrt(rng.f(21, i, attempt)) * 0.95
			if ctx.surface_signed(surf, pc.x, pc.y) > -1.0:
				continue
			var wet := false
			for q in sink.pools:
				if pc.distance_to(q[0]) < float(q[1]) + 0.8:
					wet = true
			if wet:
				continue
			out.append(Layout.entity("pine%d" % i, p["tree_kind"], int(p["tree_variant_base"]) + rng.pick(22, 4, i), pc.x, ctx.height(pc.x, pc.y), pc.y,
				rng.f(23, i) * TAU, rng.range_f(24, 0.3, 0.55, i)))
			break
	return out
