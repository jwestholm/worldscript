extends RefCounted
## Rasmassor på golvet: putsbitar, tegel, brädor och flagor i en hög.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("debris", e, style, _build)


static func _build(st: SurfaceTool, v: int, rs: Rng.Stream) -> void:
	var n := 26 + v * 8
	for i in n:
		var r := pow(rs.rng(0.0, 1.0), 0.7) * 0.8
		var a := rs.rng(0.0, TAU)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var s := rs.rng(0.03, 0.11) * (1.0 - r * 0.5)
		var b := Basis(Vector3(rs.rng(-1, 1), rs.rng(0.2, 1), rs.rng(-1, 1)).normalized(), rs.rng(0, TAU))
		var col := Color(0.78, 0.75, 0.68).darkened(rs.rng(0.0, 0.3))
		if rs.rng(0.0, 1.0) < 0.25:
			col = Color(0.55, 0.27, 0.18).darkened(rs.rng(0.0, 0.2))
		p.y = s * 0.5 + (0.8 - r) * 0.12 * rs.rng(0.3, 1.0)
		Geo.box(st, p, Vector3(s, s * 0.6, s * rs.rng(0.6, 1.4)), col, b)
	for i in 2 + v:
		var a2 := rs.rng(0.0, TAU)
		var c := Vector3(rs.rng(-0.6, 0.6), 0.04, rs.rng(-0.6, 0.6))
		Geo.box(st, c, Vector3(rs.rng(0.4, 0.9), 0.012, 0.05), Color(0.38, 0.3, 0.22).darkened(rs.rng(0, 0.4)), Basis(Vector3.UP, a2).rotated(Vector3(1, 0, 0), rs.rng(-0.2, 0.2)))
	for i in 18:
		var c2 := Vector3(rs.rng(-1.0, 1.0), 0.005, rs.rng(-1.0, 1.0))
		Geo.box(st, c2, Vector3(rs.rng(0.02, 0.07), 0.002, rs.rng(0.02, 0.06)), Color(0.82, 0.8, 0.74), Basis(Vector3.UP, rs.rng(0, TAU)))
