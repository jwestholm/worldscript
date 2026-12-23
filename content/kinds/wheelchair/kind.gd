extends RefCounted
## Gammal rullstol: stålrör, sits av duk, stora hjul. 1 = vält.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("wheelchair", e, style, _build)


static func _build(st: SurfaceTool, v: int, _rs: Rng.Stream) -> void:
	var xf := Transform3D.IDENTITY
	if v == 1:
		xf = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(0.3, 0.32, 0))
	var steel := Color(0.65, 0.66, 0.64)
	for sx in [-1.0, 1.0]:
		var c := Vector3(sx * 0.3, 0.3, -0.05)
		var seg := 16
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			Geo.cylinder(st, xf * (c + Vector3(0, sin(a0) * 0.3, cos(a0) * 0.3)), xf * (c + Vector3(0, sin(a1) * 0.3, cos(a1) * 0.3)), 0.015, 5, Color(0.12, 0.12, 0.12), false)
		Geo.cylinder(st, xf * (c - Vector3(0, 0, 0.0)), xf * Vector3(sx * 0.22, 0.3, -0.05), 0.012, 5, steel, false)
		Geo.cylinder(st, xf * Vector3(sx * 0.22, 0.0, 0.3), xf * Vector3(sx * 0.22, 0.95, -0.25), 0.012, 5, steel, false)
		Geo.cylinder(st, xf * Vector3(sx * 0.22, 0.5, -0.25), xf * Vector3(sx * 0.22, 0.95, -0.28), 0.012, 5, steel, false)
		Geo.cylinder(st, xf * Vector3(sx * 0.2, 0.06, 0.32), xf * Vector3(sx * 0.2, 0.0, 0.32), 0.05, 6, Color(0.1, 0.1, 0.1))
	Geo.box(st, xf * Vector3(0, 0.5, 0.0), Vector3(0.21, 0.01, 0.21), Color(0.18, 0.2, 0.22), xf.basis)
	Geo.box(st, xf * Vector3(0, 0.75, -0.24), Vector3(0.21, 0.2, 0.01), Color(0.18, 0.2, 0.22), xf.basis)
