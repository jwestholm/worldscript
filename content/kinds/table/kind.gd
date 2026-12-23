extends RefCounted
## Bord: 0 stående, 1 vält.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("table", e, style, _build)


static func _build(st: SurfaceTool, v: int, _rs: Rng.Stream) -> void:
	var xf := Transform3D.IDENTITY
	if v == 1:
		xf = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(0.36, 0.6, 0))
	var wood := Color(0.48, 0.38, 0.26)
	Geo.box(st, xf * Vector3(0, 0.74, 0), Vector3(0.6, 0.025, 0.35), wood, xf.basis)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Geo.box(st, xf * Vector3(sx * 0.55, 0.36, sz * 0.3), Vector3(0.025, 0.36, 0.025), wood.darkened(0.15), xf.basis)
