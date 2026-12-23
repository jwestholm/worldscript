extends RefCounted
## Elcentral på väggen (lokalt -z = väggen): plåtskåp med säkringar och mätare.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("fuse_box", e, style, _build)


static func _build(st: SurfaceTool, _v: int, rs: Rng.Stream) -> void:
	var g := Color(0.6, 0.6, 0.58)
	Geo.box(st, Vector3(0, 1.4, -0.08), Vector3(0.48, 0.5, 0.06), Color(0.28, 0.26, 0.22))
	for row in 3:
		var y := 1.0 + row * 0.32
		Geo.box(st, Vector3(0, y + 0.12, -0.02), Vector3(0.42, 0.12, 0.01), g.darkened(rs.rng(0.0, 0.2)))
		for i in 8:
			Geo.cylinder(st, Vector3(-0.36 + i * 0.1, y + 0.12, -0.01), Vector3(-0.36 + i * 0.1, y + 0.12, 0.01), 0.025, 8, Color(0.85, 0.84, 0.8) if rs.rng(0, 1) < 0.7 else Color(0.25, 0.25, 0.25))
	for i in 3:
		Geo.cylinder(st, Vector3(-0.2 + i * 0.12, 0.6, -0.05), Vector3(-0.2 + i * 0.12, -0.4, -0.05), 0.01, 5, Color(0.15, 0.15, 0.15), false)
