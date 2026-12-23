extends RefCounted
## Skräp efter besökare: sprayburkar, ölburkar, flaskor.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("litter", e, style, _build)


static func _build(st: SurfaceTool, v: int, rs: Rng.Stream) -> void:
	var cols := [Color(0.8, 0.1, 0.1), Color(0.1, 0.4, 0.8), Color(0.1, 0.6, 0.2), Color(0.85, 0.85, 0.85), Color(0.9, 0.7, 0.1)]
	for i in 4 + v * 2:
		var c := Vector3(rs.rng(-0.4, 0.4), 0.035, rs.rng(-0.4, 0.4))
		var lying := rs.rng(0.0, 1.0) < 0.7
		var dirv := Vector3(cos(rs.rng(0, TAU)), 0, sin(rs.rng(0, TAU))) if lying else Vector3.UP
		var len := rs.rng(0.11, 0.2)
		var r := 0.033
		var col: Color = cols[int(rs.rng(0.0, 4.99))]
		if rs.rng(0.0, 1.0) < 0.3:
			col = Color(0.2, 0.35, 0.18)
			r = 0.035
			len = 0.24
		var a := c - dirv * len * 0.5 if lying else Vector3(c.x, 0, c.z)
		Geo.cylinder(st, a, a + dirv * len, r, 7, col)
