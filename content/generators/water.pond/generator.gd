extends RefCounted

const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")


class Dig:
	var c := Vector2.ZERO
	var r := 9.0
	var level := 0.0
	var depth := 1.0

	func modify(_ctx: Object, x: float, z: float, h: float) -> float:
		var d := Vector2(x, z).distance_to(c)
		if d > r * 1.6:
			return h
		var bank := lerpf(h, level + 0.1, 1.0 - smoothstep(r * 1.15, r * 1.7, d))
		return lerpf(bank, level - depth, 1.0 - smoothstep(r * 0.5, r * 1.12, d))


func run(ctx: Object, p: Dictionary, rng: Rng, lid: String) -> Array:
	var r := float(p["radius_m"])
	var c := Vector2(ctx.size * rng.range_f(1, 0.3, 0.7), ctx.size * rng.range_f(2, 0.3, 0.7))
	var line: Object = ctx.route(p["near"]) if p["near"] != "" else null
	if line != null:
		var span := 0.0
		var dist: float = line.length * rng.range_f(3, 0.4, 0.6)
		var at: Vector2 = line.point_at(dist)
		var tan: Vector2 = line.tangent_at(dist)
		for s in ctx.surfaces:
			if s["owner"] == p["near"]:
				span = s["width_m"]
		var side := 1.0 if rng.f(4) < 0.5 else -1.0
		c = at + Vector2(-tan.y, tan.x) * side * (span * 0.5 + float(p["gap_m"]) + r * 1.15)
	c = Vector2(clampf(c.x, r + 4.0, ctx.size - r - 4.0), clampf(c.y, r + 4.0, ctx.size - r - 4.0))
	var dig := Dig.new()
	dig.c = c
	dig.r = r
	dig.depth = float(p["depth_m"])
	dig.level = ctx.height(c.x, c.y)
	ctx.height_mods.append(dig)
	var wob := [snappedf(rng.range_f(5, 0.04, 0.1), 0.001), snappedf(rng.f(6) * TAU, 0.001), 0.03, snappedf(rng.f(7) * TAU, 0.001)]
	ctx.add_area_surface("water", c, r, lid, wob)
	ctx.add_anchor(lid, {"pos": c, "radius": r, "type": "pond"})
	ctx.reserve({"owner": lid, "tags": ["water"], "shape": "circle", "center": c, "inner": r * 1.05, "outer": r * 1.5,
		"block": {"objects": r * 1.15, "cover": r * 1.0}})
	return [Layout.entity("0", p["pool_kind"], 0, c.x, dig.level - 0.22, c.y, 0.0, 1.0, {"radius_m": snappedf(r, 0.01), "wobble": wob})]
