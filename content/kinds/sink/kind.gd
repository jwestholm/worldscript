extends RefCounted
## Handfat på väggen med rör (lokalt -z = väggen). 1 = krossat.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("sink", e, style, _build)


static func _build(st: SurfaceTool, v: int, _rs: Rng.Stream) -> void:
	var por := Color(0.86, 0.86, 0.82)
	var z0 := -0.2
	Geo.box(st, Vector3(0, 0.82, z0 + 0.2), Vector3(0.27, 0.04, 0.2), por)
	Geo.box(st, Vector3(0, 0.76, z0 + 0.2), Vector3(0.22, 0.06, 0.16), por.darkened(0.1))
	if v == 1:
		Geo.box(st, Vector3(0.12, 0.02, 0.2), Vector3(0.1, 0.02, 0.07), por, Basis(Vector3.UP, 0.7))
	Geo.cylinder(st, Vector3(0, 0.7, z0 + 0.15), Vector3(0, 0.3, z0 + 0.05), 0.02, 6, Color(0.5, 0.45, 0.35), false)
	Geo.cylinder(st, Vector3(0, 0.3, z0 + 0.05), Vector3(0, 0.3, z0), 0.02, 6, Color(0.5, 0.45, 0.35), false)
	Geo.cylinder(st, Vector3(0.08, 0.86, z0 + 0.04), Vector3(0.08, 0.95, z0 + 0.1), 0.012, 6, Color(0.7, 0.7, 0.7), false)
	Geo.box(st, Vector3(0, 1.35, z0 + 0.015), Vector3(0.22, 0.28, 0.008), Color(0.25, 0.27, 0.27))
