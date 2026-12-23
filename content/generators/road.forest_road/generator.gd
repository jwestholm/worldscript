extends RefCounted

const Rng = preload("res://engine/core/rng.gd")

const Polyline = preload("res://engine/world/polyline.gd")
const Layout = preload("res://engine/core/layout.gd")


class Smooth:
	var line: Polyline
	var hw := 1.8

	func modify(ctx: Object, x: float, z: float, h: float) -> float:
		var d := line.distance(x, z)
		if d > hw + 1.5:
			return h
		var on := 1.0 - smoothstep(hw, hw + 1.5, d)
		var detail: float = 0.0
		if ctx.terrain != null:
			detail = ctx.terrain.height_base(x, z) - ctx.terrain.height_smooth(x, z)
		return h - on * (0.9 * detail + 0.05)


func run(ctx: Object, p: Dictionary, rng: Rng, lid: String) -> Array:
	var a: Dictionary = ctx.anchor(p["from"])
	if a.is_empty():
		return []
	var w := float(p["width_m"])
	var start: Vector2 = a["pos"]
	var away: Vector2 = -(a.get("facing", Vector2(0, 1)) as Vector2)
	# gå bort tills vi är en bit ut i terrängen utanför kanten
	var end := start
	var target: float = ctx.margin * 0.85
	for i in 400:
		end += away * 2.0
		if ctx.outside(end.x, end.y) >= target:
			break
	end += Vector2(-away.y, away.x) * rng.range_f(1, -0.25, 0.25) * start.distance_to(end)
	var perp := Vector2(-(end - start).normalized().y, (end - start).normalized().x)
	var amp: float = rng.range_f(2, -1.0, 1.0) * float(p["bend_m"])
	var amp2: float = rng.range_f(3, -1.0, 1.0) * float(p["bend_m"]) * 0.35
	var pts := PackedVector2Array()
	var n := 24
	for i in n + 1:
		var t := float(i) / float(n)
		pts.append(start.lerp(end, t) + perp * (sin(t * PI) * amp + sin(t * TAU * 1.5) * amp2 * t))
	var line := Polyline.new(pts, maxf(12.0, w * 2.0 + 6.0))
	var hw := w * 0.5
	ctx.add_route(lid, line)
	ctx.add_surface("road", line, w, lid)
	ctx.reserve({"owner": lid, "tags": ["road"], "shape": "line", "line": line, "inner": hw + 0.8, "outer": hw + 3.0,
		"block": {"objects": hw + 1.0}})
	var sm := Smooth.new()
	sm.line = line
	sm.hw = hw
	ctx.height_mods.append(sm)
	return [Layout.entity("0", "forest_road", 0, start.x, 0.0, start.y, 0.0, 1.0, {"width_m": w, "points": line.to_array()})]
