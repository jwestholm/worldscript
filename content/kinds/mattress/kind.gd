extends RefCounted
## Smutsig madrass på golvet, lite snett.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("mattress", e, style, _build)


static func _build(st: SurfaceTool, v: int, rs: Rng.Stream) -> void:
	var col := Color(0.58, 0.54, 0.44).darkened(0.1 * v)
	var b := Basis(Vector3(0, 0, 1), 0.04 * v)
	Geo.box(st, Vector3(0, 0.07, 0), Vector3(0.42, 0.07, 0.94), col, b)
	for i in 3:
		Geo.box(st, Vector3(rs.rng(-0.3, 0.3), 0.142, rs.rng(-0.7, 0.7)), Vector3(rs.rng(0.08, 0.2), 0.002, rs.rng(0.08, 0.25)), col.darkened(0.5).lerp(Color(0.3, 0.22, 0.12), 0.4), b)
