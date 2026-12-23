extends RefCounted
## Gjutjärnselement (lokalt -z = väggen), rostigt och målat.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("radiator", e, style, _build)


static func _build(st: SurfaceTool, v: int, rs: Rng.Stream) -> void:
	var paint := Color(0.78, 0.78, 0.74) if v == 0 else Color(0.55, 0.62, 0.56)
	var n := 14
	for i in n:
		var x := -0.48 + 0.96 * (i + 0.5) / n
		Geo.box(st, Vector3(x, 0.42, -0.01), Vector3(0.028, 0.3, 0.07), paint.lerp(Color(0.42, 0.25, 0.15), rs.rng(0.0, 0.35)))
	Geo.box(st, Vector3(0, 0.12, -0.01), Vector3(0.5, 0.025, 0.065), paint.darkened(0.2))
	Geo.box(st, Vector3(0, 0.72, -0.01), Vector3(0.5, 0.025, 0.065), paint.darkened(0.1))
	Geo.cylinder(st, Vector3(-0.52, 0.12, -0.03), Vector3(-0.52, 0.0, -0.03), 0.015, 6, Color(0.4, 0.3, 0.2), false)
	Geo.box(st, Vector3(0, 0.06, -0.01), Vector3(0.04, 0.06, 0.04), Color(0.35, 0.3, 0.25))
