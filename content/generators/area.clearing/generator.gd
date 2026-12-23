extends RefCounted

const Rng = preload("res://engine/core/rng.gd")


func run(ctx: Object, p: Dictionary, rng: Rng, lid: String) -> Array:
	var r := float(p["radius_m"])
	var line: Object = ctx.route(p["beside"])
	var c: Vector2
	var side := 1.0
	if line == null:
		c = Vector2(rng.range_f(1, r, ctx.size - r), rng.range_f(2, r, ctx.size - r))
	else:
		var dist: float = line.length * rng.range_f(3, float(p["at_min"]), float(p["at_max"]))
		var at: Vector2 = line.point_at(dist)
		var tan: Vector2 = line.tangent_at(dist)
		var n := Vector2(-tan.y, tan.x)
		match p["side"]:
			"left":
				side = 1.0
			"right":
				side = -1.0
			_:
				side = 1.0 if rng.f(4) < 0.5 else -1.0
		var w: float = 2.5
		for s in ctx.surfaces:
			if s["owner"] == p["beside"]:
				w = s["width_m"]
		c = at + n * side * (r + w * 2.0 + 4.0)
		c = Vector2(clampf(c.x, r, ctx.size - r), clampf(c.y, r, ctx.size - r))
	ctx.add_anchor(lid, {"pos": c, "radius": r, "side": side, "type": "clearing"})
	ctx.reserve({"owner": lid, "tags": ["clearing"], "shape": "circle", "center": c, "inner": r * 0.75, "outer": r * 1.25})
	return []
