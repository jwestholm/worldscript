extends RefCounted

const Rng = preload("res://engine/core/rng.gd")

const Polyline = preload("res://engine/world/polyline.gd")
const Layout = preload("res://engine/core/layout.gd")


class Dip:
	var line: Polyline
	var w := 2.5
	var depth := 0.12

	func modify(_ctx: Object, x: float, z: float, h: float) -> float:
		var d := line.distance(x, z)
		return h - (1.0 - smoothstep(0.0, w, d)) * depth if d < w else h


func run(ctx: Object, p: Dictionary, rng: Rng, lid: String) -> Array:
	var w := float(p["width_m"])
	var s: float = ctx.size
	var phase: float = rng.f(1) * TAU + float(p["phase_deg"]) * PI / 180.0
	var across: bool = p["direction"] == "z"
	var pts := PackedVector2Array()
	var x: float = -ctx.margin
	while x <= s + ctx.margin + 0.01:
		var off := s * float(p["offset"]) + s * float(p["wiggle"]) * sin(x * 0.03 + phase) + s * float(p["wiggle_fine"]) * sin(x * 0.083 + phase * 1.9)
		pts.append(Vector2(off, x) if across else Vector2(x, off))
		x += 2.0
	var line := Polyline.new(pts, maxf(12.0, w * 4.0))
	ctx.add_route(lid, line)
	ctx.add_surface(p["surface"], line, w, lid)
	ctx.reserve({"owner": lid, "tags": ["trail"], "shape": "line", "line": line, "inner": w * 1.4, "outer": w * 3.2,
		"block": {"objects": w * 0.9, "cover": w * 0.45}})
	var dip := Dip.new()
	dip.line = line
	dip.w = w
	dip.depth = float(p["depth_m"])
	ctx.height_mods.append(dip)
	var a := line.point_at(line.length * 0.5)
	return [Layout.entity("0", p["surface_kind"], 0, a.x, 0.0, a.y, 0.0, 1.0, {"width_m": w, "points": line.to_array()})]
