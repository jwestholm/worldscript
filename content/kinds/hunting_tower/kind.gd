extends RefCounted
## Jakttorn: fyra lutande ben, kryssförband, plattform, skjul med skjutglugg mot +Z, stege bak.

const Geo = preload("res://engine/presentation/geo.gd")
const WOOD := Color(0.45, 0.37, 0.27)
const WOOD_OLD := Color(0.38, 0.34, 0.29)
const FELT := Color(0.12, 0.12, 0.12)


func node(_e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var st := Geo.begin()
	var r := Geo.stream(0x70E3)
	var H := 3.3
	var foot := 1.2
	var top := 0.75
	var snow: float = style.snow_ground
	var legs: Array = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var a := Vector3(sx * foot, -0.3, sz * foot)
			var b := Vector3(sx * top, H, sz * top)
			Geo.cylinder(st, a, b + Vector3(0, 1.45, 0) * 0.0, 0.07, 6, WOOD_OLD)
			legs.append([a, b])
	# kryssförband på tre sidor (stegen sitter bak)
	for side in [[0, 1], [2, 3], [0, 2]]:
		var l0: Array = legs[side[0]]
		var l1: Array = legs[side[1]]
		for t in [[0.08, 0.55], [0.55, 0.08]]:
			var p0 := (l0[0] as Vector3).lerp(l0[1], t[0])
			var p1 := (l1[0] as Vector3).lerp(l1[1], t[1])
			Geo.cylinder(st, p0, p1, 0.035, 5, WOOD)
		var q0 := (l0[0] as Vector3).lerp(l0[1], 0.55)
		var q1 := (l1[0] as Vector3).lerp(l1[1], 0.55)
		Geo.cylinder(st, q0, q1, 0.04, 5, WOOD)
	# plattform och golv
	Geo.box(st, Vector3(0, H + 0.05, 0), Vector3(0.95, 0.05, 0.95), WOOD)
	# skjul: väggar med glugg mot +Z
	var wh := 1.05
	var y0 := H + 0.1
	for sx in [-1.0, 1.0]:
		Geo.box(st, Vector3(sx * 0.9, y0 + wh * 0.5, 0), Vector3(0.03, wh * 0.5, 0.9), WOOD.darkened(r.rng(0.0, 0.1)))
	Geo.box(st, Vector3(0, y0 + wh * 0.5, -0.9), Vector3(0.9, wh * 0.5, 0.03), WOOD.darkened(0.05))
	# framsida: bröstning + överstycke, glugg emellan
	Geo.box(st, Vector3(0, y0 + 0.4, 0.9), Vector3(0.9, 0.4, 0.03), WOOD)
	Geo.box(st, Vector3(0, y0 + wh - 0.08, 0.9), Vector3(0.9, 0.08, 0.03), WOOD)
	Geo.box(st, Vector3(0, y0 + 0.82, 0.92), Vector3(0.92, 0.025, 0.08), WOOD.lightened(0.05))
	# pulpettak lutar bakåt
	var roof_b := Basis(Vector3.RIGHT, deg_to_rad(-12.0))
	Geo.box(st, Vector3(0, y0 + wh + 0.1, 0.0), Vector3(1.08, 0.04, 1.12), FELT, roof_b)
	if snow > 0.05:
		Geo.box(st, Vector3(0, y0 + wh + 0.16 + 0.04 * snow, 0.0), Vector3(1.05, 0.03 + 0.05 * snow, 1.08), style.c("snow"), roof_b)
		Geo.box(st, Vector3(0, H + 0.11 + 0.02 * snow, 0), Vector3(0.9, 0.01 + 0.02 * snow, 0.9), style.c("snow"))
	# stege bak, lutad mot plattformen
	var lb := Vector3(0, -0.1, -2.0)
	var lt := Vector3(0, H + 0.1, -0.95)
	for sx in [-1.0, 1.0]:
		Geo.cylinder(st, lb + Vector3(sx * 0.25, 0, 0), lt + Vector3(sx * 0.25, 0, 0), 0.035, 5, WOOD_OLD)
	for k in 11:
		var p := lb.lerp(lt, (float(k) + 0.5) / 11.0)
		Geo.cylinder(st, p - Vector3(0.25, 0, 0), p + Vector3(0.25, 0, 0), 0.025, 4, WOOD)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("wood", 0.9))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var root := Node3D.new()
	root.add_child(mi)
	root.set_meta("blocks", {"hw": 1.25, "hd": 1.25})
	return root
