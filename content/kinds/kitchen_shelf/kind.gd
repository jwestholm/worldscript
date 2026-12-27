extends RefCounted

const F = preload("res://content/kinds/_shared/furn.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var h := float(p.get("hang_y", 1.59))
	var s := F.surfaces()
	var wood := Color(0.53, 0.38, 0.23)
	Geo.box(s["wood"], Vector3(0, h - 0.015, 0), Vector3(0.69, 0.015, 0.14), wood)
	Geo.box(s["wood"], Vector3(0, h + 0.031, -0.124), Vector3(0.69, 0.034, 0.016), wood.darkened(0.12))
	for side: float in [-1.0, 1.0]:
		var x := side * 0.54
		Geo.box(s["wood"], Vector3(x, h - 0.122, -0.122), Vector3(0.033, 0.112, 0.016), wood)
		var lower := Vector3(x, h - 0.21, -0.107)
		var upper := Vector3(x, h - 0.026, 0.095)
		var along := (upper - lower).normalized()
		var basis := Basis(Vector3.RIGHT, along, Vector3.RIGHT.cross(along))
		Geo.box(s["wood"], (lower + upper) * 0.5, Vector3(0.022, lower.distance_to(upper) * 0.5, 0.018), wood)
	var copper := Geo.begin()
	if p.get("stocked", true):
		_jar(s, Vector3(-0.575, h, -0.005), 0.071, 0.217, Color(0.60, 0.49, 0.31))
		_jar(s, Vector3(-0.399, h, 0.022), 0.070, 0.164, Color(0.47, 0.32, 0.18))
		_pan(copper, s["iron"], Vector3(-0.22, h, 0.005), 0.082, 0.075, 0.038)
		_pan(copper, s["iron"], Vector3(0.015, h, 0.0), 0.102, 0.092, 0.053)
		_coffee(copper, s["iron"], Vector3(0.44, h, -0.006))
	var mesh := F.commit(s, style, 0.54)
	Geo.commit(copper, mesh, Wear.material(style, "copper", [0.75, 0.42, 0.27], 0.36), "copper")
	var result := MeshInstance3D.new()
	result.mesh = mesh
	Wear.seed_node(result, String(e["id"]))
	return result


static func _jar(s: Dictionary, p: Vector3, r: float, h: float, col: Color) -> void:
	var profile := [Vector2(0, r * 0.88), Vector2(0.08, r), Vector2(0.72, r),
		Vector2(0.88, r * 0.73), Vector2(0.98, r * 0.73)]
	F.lathe(s["gloss"], p, p + Vector3.UP * h, profile, col, 14)
	var label := p + Vector3(0, h * 0.44, r * 0.9)
	Geo.box(s["cloth"], label, Vector3(r * 0.49, h * 0.13, 0.009), Color(0.79, 0.70, 0.53))
	Geo.box(s["cloth"], label + Vector3(0, -0.009, 0.01), Vector3(r * 0.31, 0.0015, 0.001), Color(0.25, 0.17, 0.12))
	Geo.cylinder(s["wood"], p + Vector3.UP * (h * 0.94), p + Vector3.UP * (h * 1.03), r * 0.81, 14, Color(0.39, 0.30, 0.19))


static func _pan(copper: SurfaceTool, iron: SurfaceTool, p: Vector3, r: float, h: float, handle: float) -> void:
	var end := p + Vector3.UP * h
	F.lathe(copper, p, end, [Vector2(0, r * 0.8), Vector2(0.15, r), Vector2(1, r)], Color.WHITE, 16, false)
	F.lathe(copper, p + Vector3.UP * 0.009, end,
		[Vector2(0, r * 0.75), Vector2(0.15, r - 0.004), Vector2(1, r - 0.004)], Color.WHITE, 16, false, true)
	Geo.cylinder(copper, p, p + Vector3.UP * 0.011, r * 0.78, 16, Color.WHITE)
	for i: int in 16:
		var a := TAU * float(i) / 16.0
		var b := TAU * float(i + 1) / 16.0
		Geo.cylinder(copper, end + Vector3(cos(a), 0, sin(a)) * r,
			end + Vector3(cos(b), 0, sin(b)) * r, 0.004, 5, Color.WHITE, false)
	var grip := p + Vector3(r, h * 0.76, 0.018)
	Geo.cylinder(iron, grip, grip + Vector3(handle, 0.018, 0.018), 0.01, 7, Color.WHITE)


static func _coffee(copper: SurfaceTool, iron: SurfaceTool, p: Vector3) -> void:
	F.lathe(copper, p, p + Vector3.UP * 0.237,
		[Vector2(0, 0.088), Vector2(0.14, 0.108), Vector2(0.57, 0.098), Vector2(0.85, 0.074), Vector2(1, 0.076)],
		Color.WHITE, 16)
	F.lathe(copper, p + Vector3.UP * 0.231, p + Vector3.UP * 0.268,
		[Vector2(0, 0.08), Vector2(0.35, 0.081), Vector2(1, 0.022)], Color.WHITE, 16)
	F.ball(iron, p + Vector3.UP * 0.279, 0.018, Color.WHITE, 8)
	var tip := p + Vector3(0.218, 0.222, 0)
	var joint := p + Vector3(0.143, 0.128, 0)
	F.lathe(copper, p + Vector3(0.074, 0.085, 0), joint,
		[Vector2(0, 0.037), Vector2(1, 0.021)], Color.WHITE, 12, false)
	F.lathe(copper, joint, tip, [Vector2(0, 0.021), Vector2(1, 0.012)], Color.WHITE, 12, false)
	Geo.cylinder(iron, tip, tip + Vector3(-0.002, -0.004, 0), 0.009, 12, Color.WHITE)
	var prev := p + Vector3(-0.072, 0.215, 0)
	for i: int in range(1, 9):
		var a := PI * float(i) / 8.0
		var next := p + Vector3(-0.072 - 0.088 * sin(a), 0.146 + 0.069 * cos(a), 0)
		Geo.cylinder(iron, prev, next, 0.009, 7, Color.WHITE)
		prev = next
