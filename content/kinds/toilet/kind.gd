extends RefCounted
## Toalettstol (lokalt -z = väggen). 1 = trasig, locket borta.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("toilet", e, style, _build)


static func _build(st: SurfaceTool, v: int, _rs: Rng.Stream) -> void:
	var por := Color(0.84, 0.84, 0.8)
	Geo.cylinder(st, Vector3(0, 0, 0.05), Vector3(0, 0.38, 0.1), 0.15, 10, por)
	Geo.cylinder(st, Vector3(0, 0.38, 0.1), Vector3(0, 0.42, 0.1), 0.19, 12, por.darkened(0.05))
	Geo.box(st, Vector3(0, 0.38, 0.1), Vector3(0.13, 0.03, 0.15), Color(0.2, 0.18, 0.12))
	Geo.box(st, Vector3(0, 0.7, -0.22), Vector3(0.2, 0.2, 0.09), por)
	if v == 0:
		Geo.box(st, Vector3(0, 0.43, 0.1), Vector3(0.18, 0.012, 0.21), Color(0.15, 0.14, 0.13))
	Geo.cylinder(st, Vector3(0.15, 0.9, -0.26), Vector3(0.15, 2.0, -0.26), 0.015, 6, Color(0.5, 0.45, 0.35), false)
