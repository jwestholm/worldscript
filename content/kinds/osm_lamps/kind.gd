extends RefCounted
## Gatlyktor i en ruta (generatorn city.osm). Stolpe, arm mot gatan (lokalt +Z) och armatur; armaturen lyser när det
## är mörkt (style.lamp_on) eller när motorns skymning tänder den (head.gdshader). En MultiMesh per sort: gata (8 m) och led/motorväg (12 m, längre arm).

const Geo = preload("res://engine/presentation/geo.gd")
const HEAD = preload("res://content/kinds/osm_lamps/head.gdshader")
const HALO = preload("res://content/kinds/osm_lamps/halo.gdshader")


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var lit: bool = style.lamp_on("auto")
	var by := [[], []]
	for l in p.get("l", []):
		by[clampi(int(l[3]), 0, 1)].append(l)
	for sort in 2:
		var items: Array = by[sort]
		if items.is_empty():
			continue
		var mesh: Mesh = style.cached("osm_lamp_%d_%s" % [sort, lit], func() -> Mesh: return _mesh(sort, lit, style))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = items.size()
		for i in items.size():
			var l: Array = items[i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(l[2])), Vector3(float(l[0]), 0.0, float(l[1]))))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		root.add_child(mi)
	return root


static func _mesh(sort: int, lit: bool, style: Object) -> Mesh:
	var h := 8.0 if sort == 0 else 12.0
	var arm := 1.4 if sort == 0 else 2.4
	var st := Geo.begin()
	var c := Color(0.45, 0.46, 0.47)
	var sides := 6
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var r0 := 0.11
		var r1 := 0.06
		var p0 := Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p1 := Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var q0 := Vector3(cos(a0) * r1, h, sin(a0) * r1)
		var q1 := Vector3(cos(a1) * r1, h, sin(a1) * r1)
		var nrm := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
		Geo.tri(st, p0, p1, q1, nrm, c)
		Geo.tri(st, p0, q1, q0, nrm, c)
	# armen: en smal låda ut mot gatan, lite uppåt
	var a := Vector3(0, h - 0.1, 0)
	var b := Vector3(0, h + 0.25, arm)
	var mid := (a + b) * 0.5
	var half := (b - a) * 0.5
	Geo.quad(st, mid + Vector3(0.04, 0, 0), half, Vector3(0, 0.04, 0), c)
	Geo.quad(st, mid - Vector3(0.04, 0, 0), -half, Vector3(0, 0.04, 0), c)
	Geo.quad(st, mid + Vector3(0, 0.04, 0), Vector3(0.04, 0, 0), -half, c)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("osm_lamp_pole", 0.6), "pole")
	# armaturen: platt låda vid armens ände, undersidan lyser
	var hs := Geo.begin()
	var hc := Vector3(0, h + 0.2, arm + 0.15)
	var hx := Vector3(0.18, 0, 0)
	var hz := Vector3(0, 0, 0.35)
	Geo.quad(hs, hc + Vector3(0, 0.07, 0), hx, -hz, Color(0.35, 0.35, 0.36))
	Geo.quad(hs, hc - Vector3(0, 0.07, 0), hx, hz, Color(1, 0.86, 0.6))
	var hm := ShaderMaterial.new()
	hm.shader = HEAD
	hm.set_shader_parameter("on", 1.0 if lit else 0.0)
	Geo.commit(hs, mesh, hm, "head")
	# gloria: en quad i armaturens mitt (UV -1..1); shadern vänder den mot kameran och tänder den
	var gs := SurfaceTool.new()
	gs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gc := hc - Vector3(0, 0.15, 0)
	for k in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
		gs.set_uv(Vector2(k[0], k[1]))
		gs.set_normal(Vector3.UP)
		gs.add_vertex(gc)
	var gm := ShaderMaterial.new()
	gm.shader = HALO
	gm.set_shader_parameter("on", 1.0 if lit else 0.0)
	gs.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, gm)
	mesh.surface_set_name(mesh.get_surface_count() - 1, "halo")
	return mesh
