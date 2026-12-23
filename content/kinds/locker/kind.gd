extends RefCounted
## Plåtskåp (lokalt -z = väggen). Dörren på glänt (0) eller borta (1).
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("locker", e, style, _build)


static func _build(st: SurfaceTool, v: int, _rs: Rng.Stream) -> void:
	var g := Color(0.48, 0.52, 0.48)
	Geo.box(st, Vector3(0, 0.9, -0.2), Vector3(0.3, 0.9, 0.01), g.darkened(0.2))
	Geo.box(st, Vector3(-0.29, 0.9, 0), Vector3(0.01, 0.9, 0.21), g)
	Geo.box(st, Vector3(0.29, 0.9, 0), Vector3(0.01, 0.9, 0.21), g)
	Geo.box(st, Vector3(0, 1.79, 0), Vector3(0.3, 0.01, 0.21), g)
	Geo.box(st, Vector3(0, 0.02, 0), Vector3(0.3, 0.02, 0.21), g)
	Geo.box(st, Vector3(0, 1.2, 0), Vector3(0.28, 0.008, 0.19), g.darkened(0.1))
	Geo.box(st, Vector3(0, 0.9, -0.1), Vector3(0.25, 0.3, 0.08), Color(0.18, 0.16, 0.14))
	if v == 0:
		var b := Basis(Vector3.UP, -1.1)
		Geo.box(st, Vector3(0.29, 0.9, 0.21) + b * Vector3(-0.29, 0, 0), Vector3(0.29, 0.88, 0.008), g.darkened(0.05), b)
