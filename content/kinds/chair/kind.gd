extends RefCounted
## Stol: 0 stående trästol, 1 vält, 2 stålrörsstol med trasig sits.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("chair", e, style, _build)


static func _build(st: SurfaceTool, v: int, _rs: Rng.Stream) -> void:
	var xf := Transform3D.IDENTITY
	if v == 1:
		xf = Transform3D(Basis(Vector3(1, 0, 0), -PI * 0.5), Vector3(0, 0.2, 0.25))
	var wood := Color(0.42, 0.30, 0.2) if v != 2 else Color(0.6, 0.6, 0.58)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Geo.box(st, xf * Vector3(sx * 0.19, 0.22, sz * 0.19), Vector3(0.02, 0.22, 0.02), wood, xf.basis)
		Geo.box(st, xf * Vector3(sx * 0.19, 0.68, -0.19), Vector3(0.02, 0.24, 0.02), wood, xf.basis)
	if v != 2:
		Geo.box(st, xf * Vector3(0, 0.45, 0), Vector3(0.22, 0.02, 0.22), wood.darkened(0.1), xf.basis)
	else:
		Geo.box(st, xf * Vector3(0, 0.45, 0.1), Vector3(0.22, 0.015, 0.1), Color(0.3, 0.2, 0.15), xf.basis)
	Geo.box(st, xf * Vector3(0, 0.8, -0.19), Vector3(0.2, 0.07, 0.015), wood, xf.basis)
