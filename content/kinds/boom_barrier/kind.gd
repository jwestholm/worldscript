extends RefCounted
## Vägbom: arm och motorlåda längs lokal +x, origo mitt under armen.

const Geo = preload("res://engine/presentation/geo.gd")
const AXLE_Y := 0.96


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var length := clampf(float(p.get("length_m", 4.0)), 1.5, 5.5)
	var root := Node3D.new()
	var post_x := -length * 0.5
	var post := Geo.begin()
	Geo.box(post, Vector3(post_x, 0.026, 0), Vector3(0.21, 0.026, 0.19), Color(0.28, 0.3, 0.31))
	Geo.box(post, Vector3(post_x, 0.41, 0), Vector3(0.095, 0.39, 0.10), Color(0.4, 0.43, 0.43))
	Geo.box(post, Vector3(post_x - 0.084, 0.92, 0), Vector3(0.145, 0.24, 0.147), Color(0.84, 0.54, 0.12))
	Geo.box(post, Vector3(post_x - 0.084, 1.157, 0), Vector3(0.148, 0.022, 0.151), Color(0.25, 0.26, 0.26))
	Geo.box(post, Vector3(post_x - 0.09, 0.91, 0.149), Vector3(0.109, 0.171, 0.008), Color(0.69, 0.46, 0.13))
	for dx: float in [-0.16, 0.16]:
		for z: float in [-0.14, 0.14]:
			var bolt := Vector3(post_x + dx, 0.052, z)
			Geo.cylinder(post, bolt, bolt + Vector3.UP * 0.017, 0.019, 6, Color(0.62, 0.63, 0.61))
	var mat: Material = style.vc_mat("prop", 0.48)
	_mesh(root, post, mat, "metal")

	var arm := Node3D.new()
	arm.name = "Arm"
	arm.position = Vector3(post_x, AXLE_Y, 0.20)
	root.add_child(arm)
	var st := Geo.begin()
	var hub_color := Color(0.29, 0.31, 0.32)
	Geo.cylinder(st, Vector3(0, 0, -0.06), Vector3(0, 0, 0.075), 0.089, 16, hub_color)
	var stripes := maxi(3, roundi(length / 0.43))
	var red := Color(0.81, 0.11, 0.09)
	var white := Color(0.92, 0.92, 0.85)
	# Färgen växlar längs samma profil. Skarvarna är bara målning, armen faller som en hel del.
	for i: int in stripes:
		var lo := length * i / stripes
		var hi := length * (i + 1) / stripes
		var a := _profile(lo, length)
		var b := _profile(hi, length)
		var c := red if i % 2 == 0 else white
		var inside := Vector3((lo + hi) * 0.5, 0, 0)
		for k: int in a.size():
			var n := (k + 1) % a.size()
			Geo.face4(st, a[k], b[k], b[n], a[n], inside, c)
	for end: float in [0.0, length]:
		var edge := _profile(end, length)
		for i: int in edge.size():
			Geo.tri(st, Vector3.RIGHT * end, edge[i], edge[(i + 1) % edge.size()],
				Vector3.LEFT if end == 0.0 else Vector3.RIGHT, hub_color)
	_mesh(arm, st, mat, "alu")
	return root


static func _profile(x: float, length: float) -> PackedVector3Array:
	var h := lerpf(0.066, 0.045, x / length)
	var w := lerpf(0.039, 0.031, x / length)
	var b := 0.012
	return PackedVector3Array([
		Vector3(x, h, w - b), Vector3(x, h - b, w), Vector3(x, -h + b, w), Vector3(x, -h, w - b),
		Vector3(x, -h, -w + b), Vector3(x, -h + b, -w), Vector3(x, h - b, -w), Vector3(x, h, -w + b)])


static func _mesh(parent: Node3D, st: SurfaceTool, mat: Material, surface: String) -> void:
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, mat, surface)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)
