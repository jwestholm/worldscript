extends RefCounted
## Badkar av gjutjärn på fötter.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("bathtub", e, style, _build)


static func _build(st: SurfaceTool, _v: int, _rs: Rng.Stream) -> void:
	var en := Color(0.86, 0.86, 0.82)
	var rim := 0.58
	Geo.box(st, Vector3(0, 0.33, 0), Vector3(0.38, 0.22, 0.82), en.darkened(0.05))
	Geo.box(st, Vector3(-0.36, rim, 0), Vector3(0.04, 0.05, 0.85), en)
	Geo.box(st, Vector3(0.36, rim, 0), Vector3(0.04, 0.05, 0.85), en)
	Geo.box(st, Vector3(0, rim, -0.82), Vector3(0.4, 0.05, 0.04), en)
	Geo.box(st, Vector3(0, rim, 0.82), Vector3(0.4, 0.05, 0.04), en)
	Geo.box(st, Vector3(0, 0.56, 0), Vector3(0.32, 0.01, 0.78), Color(0.28, 0.24, 0.18))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Geo.box(st, Vector3(sx * 0.3, 0.05, sz * 0.7), Vector3(0.04, 0.06, 0.04), Color(0.3, 0.3, 0.3))
