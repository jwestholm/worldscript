extends RefCounted
## Hänglås i mässing med låsbygel och kedja i stål. Origo i låsets höjd, +z mot rummet.

const Geo = preload("res://engine/presentation/geo.gd")
const STEEL := Color(0.52, 0.56, 0.57)
const BRASS := Color(0.78, 0.58, 0.25)
const CHAIN_Z := -0.035


func node(_e: Dictionary, _p: Dictionary, _style: Object, _ctx: Object) -> Node3D:
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.metallic = 0.66
	metal.roughness = 0.36

	var root := Node3D.new()
	var mount := Geo.begin()
	# Öglorna sitter på var sin sida om dörrspringan. De blir kvar när låset faller.
	for x: float in [-0.235, 0.235]:
		Geo.box(mount, Vector3(x, 0.14, -0.114), Vector3(0.049, 0.064, 0.012), STEEL.darkened(0.24))
		for y: float in [0.105, 0.175]:
			Geo.cylinder(mount, Vector3(x, y, -0.105), Vector3(x, y, -0.012), 0.013, 8, STEEL)
		Geo.cylinder(mount, Vector3(x, 0.105, -0.012), Vector3(x, 0.175, -0.012), 0.013, 8, STEEL)
	var fixed := ArrayMesh.new()
	Geo.commit(mount, fixed, metal, "metal")
	_mesh(root, fixed)

	var hanging := Node3D.new()
	hanging.name = "LockAndChain"
	root.add_child(hanging)
	var chain := Geo.begin()
	# Länkarna växlar plan runt kedjans varv.
	for i: int in 18:
		var a := TAU * i / 18.0
		var at := Vector3(0.234 * cos(a), 0.142 + 0.083 * sin(a), CHAIN_Z)
		var u := Vector3(-0.234 * sin(a), 0.083 * cos(a), 0).normalized()
		var v := Vector3(-u.y, u.x, 0) if i % 2 == 0 else Vector3.BACK
		var points: Array = []
		for j: int in 13:
			var b := TAU * (j % 12) / 12.0
			points.append(at + u * cos(b) * 0.042 + v * sin(b) * 0.025)
		_tube(chain, points, 0.01, STEEL.darkened(0.05 + 0.04 * (i % 3)))
	var mesh := ArrayMesh.new()
	Geo.commit(chain, mesh, metal, "metal_chain")

	var shackle := Geo.begin()
	var arch: Array = [Vector3(-0.105, 0.073, 0.0)]
	for i: int in 9:
		var a := PI * (1.0 - i / 8.0)
		arch.append(Vector3(0.105 * cos(a), 0.155 + 0.065 * sin(a), 0.0))
	_tube(shackle, arch, 0.021, STEEL.lightened(0.12))
	Geo.commit(shackle, mesh, metal, "metal_shackle")
	var latch := Geo.begin()
	Geo.cylinder(latch, Vector3(0.105, 0.073, 0), Vector3(0.105, 0.156, 0), 0.021, 8, STEEL.lightened(0.12))
	Geo.commit(latch, mesh, metal, "metal_latch")
	_mesh(hanging, mesh)

	# Låskroppen bär krockformen i fallet, så länkarna inte hakar fast i öglorna igen.
	var lock_body := Geo.begin()
	Geo.box(lock_body, Vector3(0, -0.017, 0.0), Vector3(0.226, 0.102, 0.054), BRASS)
	for y: float in [-0.096, 0.064]:
		Geo.box(lock_body, Vector3(0, y, 0), Vector3(0.23, 0.012, 0.057), BRASS.darkened(0.18))
	var keyhole := Color(0.14, 0.105, 0.065)
	Geo.cylinder(lock_body, Vector3(0, -0.01, 0.054), Vector3(0, -0.01, 0.057), 0.015, 12, keyhole)
	Geo.box(lock_body, Vector3(0, -0.025, 0.056), Vector3(0.006, 0.017, 0.001), keyhole)
	var body_mesh := ArrayMesh.new()
	Geo.commit(lock_body, body_mesh, metal, "brass")
	_mesh(hanging, body_mesh).name = "Lock"
	return root


static func _tube(st: SurfaceTool, points: Array, radius: float, color: Color) -> void:
	var radii: Array = []
	var colors: Array = []
	for _point: Vector3 in points:
		radii.append(radius)
		colors.append([color, color, color, color, color, color])
	Geo.tube(st, points, radii, 6, colors, 0.0)


static func _mesh(parent: Node3D, mesh: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)
	return mi
