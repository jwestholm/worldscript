extends RefCounted
## Parkbänk: tre sitsribbor, två ryggribbor, gjutjärnsgavlar.

const Geo = preload("res://engine/presentation/geo.gd")
const WOOD := {"green": Color(0.16, 0.32, 0.2), "brown": Color(0.42, 0.28, 0.16), "grey": Color(0.5, 0.5, 0.48)}
const IRON := Color(0.07, 0.07, 0.07)


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var st := Geo.begin()
	var wood: Color = WOOD.get(p["color"], WOOD["green"])
	for i in 3:
		Geo.box(st, Vector3(0, 0.45, 0.12 - i * 0.13), Vector3(0.88, 0.02, 0.055), wood.darkened(0.05 * i))
	var back := Basis(Vector3.RIGHT, deg_to_rad(-12.0))
	for i in 2:
		Geo.box(st, Vector3(0, 0.62 + i * 0.16, -0.25 - i * 0.035), Vector3(0.88, 0.055, 0.02), wood, back)
	for sx in [-0.75, 0.75]:
		Geo.box(st, Vector3(sx, 0.22, 0.12), Vector3(0.03, 0.22, 0.03), IRON)
		Geo.box(st, Vector3(sx, 0.45, -0.25), Vector3(0.03, 0.45, 0.03), IRON, back)
		Geo.box(st, Vector3(sx, 0.43, -0.05), Vector3(0.03, 0.02, 0.22), IRON)
		Geo.box(st, Vector3(sx, 0.62, 0.0), Vector3(0.025, 0.02, 0.2), IRON)
	if style.snow_ground > 0.5:
		Geo.box(st, Vector3(0, 0.48, -0.01), Vector3(0.86, 0.025, 0.2), style.c("snow"))
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("bench", 0.75))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var root := Node3D.new()
	root.add_child(mi)
	root.set_meta("blocks", {"hw": 0.9, "hd": 0.35})
	return root
