extends RefCounted
## Ventilationsgaller: lokal xy är gallrets plan, +z mot rummet. Origo mitt i gallret.

const Geo = preload("res://engine/presentation/geo.gd")
const STEEL := Color(0.57, 0.61, 0.63)
const CORNER := Vector3(0.27, 0.174, 0.0)


func node(_e: Dictionary, _p: Dictionary, _style: Object, _ctx: Object) -> Node3D:
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.metallic = 0.62
	metal.roughness = 0.48

	var root := Node3D.new()
	var grate := Node3D.new()
	grate.name = "Grate"
	grate.rotation.z = deg_to_rad(13.0)
	grate.position = grate.basis * CORNER
	root.add_child(grate)

	var st := Geo.begin()
	for x: float in [-0.28, 0.28]:
		Geo.box(st, Vector3(x, 0, 0), Vector3(0.02, 0.167, 0.023), STEEL.darkened(0.16))
	for y: float in [-0.183, 0.183]:
		Geo.box(st, Vector3(0, y, 0), Vector3(0.30, 0.017, 0.023), STEEL)
	# Lamellerna lutar ned mot rummet, med öppna springor mellan dem.
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(36.0))
	for i: int in 7:
		var y := 0.138 - i * 0.046
		Geo.box(st, Vector3(0, y, 0), Vector3(0.261, 0.019, 0.006), STEEL.darkened(0.06 + 0.02 * i), tilt)
	_mesh(grate, st, metal).position = -CORNER

	# Den ensamma skruven sitter kvar i karmen ovanför gallret.
	var screw := Geo.begin()
	Geo.cylinder(screw, Vector3(0, 0, -0.15), Vector3(0, 0, 0.027), 0.007, 8, STEEL.darkened(0.28))
	Geo.cylinder(screw, Vector3(0, 0, 0.026), Vector3(0, 0, 0.034), 0.013, 10, STEEL.lightened(0.12))
	Geo.box(screw, Vector3(0, 0, 0.034), Vector3(0.009, 0.0015, 0.0007), STEEL.darkened(0.65))
	_mesh(root, screw, metal).position = grate.position
	return root


static func _mesh(parent: Node3D, st: SurfaceTool, mat: Material) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, mat, "metal")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)
	return mi
