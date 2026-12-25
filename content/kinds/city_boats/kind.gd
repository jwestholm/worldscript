extends RefCounted
## Båtar (en entitet = en båt på sin slinga). Meshen byggs i vertexfärger: skrov (avsmalnande låda med spetsig
## för), däck, ruff/hytt, för segelbåten mast och segel, för turbåten två däck med räcke. Kölvattnet är ett
## genomskinligt V bakom båten. Rörelsen i boat.gd.

const Boat = preload("res://content/kinds/city_boats/boat.gd")
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	# banan i entitetens lokala koordinater (entiteten står i banans första punkt, ovriden)
	var origin := Vector2(float(e.get("x", 0.0)), float(e.get("z", 0.0)))
	var pts := PackedVector2Array()
	for q in p["path"]:
		pts.append(Vector2(float(q[0]), float(q[1])) - origin)
	if pts.size() < 2:
		return root
	var typ := String(p["type"])
	var col := _c(p["color"])
	var hull := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = style.cached("boat_%s_%s" % [typ, col.to_html()], func() -> Mesh: return _mesh(typ, col, style))
	hull.add_child(mi)
	var wake := MeshInstance3D.new()
	wake.mesh = style.cached("boat_wake_" + typ, func() -> Mesh: return _wake(typ))
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.add_child(wake)
	var b := Boat.new()
	b.name = "Boat"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(e.get("id", "boat")))
	b.setup(pts, float(p["speed_mps"]), float(p["water_y"]) - float(e.get("y", 0.0)), rng.randf(), hull)
	root.add_child(b)
	return root


static func _c(v: Variant) -> Color:
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return Color.WHITE


## Skrov längs +z (fören framåt), längd L, bredd W.
static func _hull(st: SurfaceTool, L: float, W: float, H: float, col: Color) -> void:
	var dark := col.darkened(0.25)
	var bottom := Color(0.55, 0.12, 0.1)
	var hl := L * 0.5
	var bow := L * 0.25
	# sidor: rak del och spetsig för, vattenlinjen målad
	var outline := [Vector2(-W * 0.5, -hl), Vector2(-W * 0.5, hl - bow), Vector2(0, hl), Vector2(W * 0.5, hl - bow), Vector2(W * 0.5, -hl)]
	for i in outline.size() - 1:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[i + 1]
		var n := Vector3(b.y - a.y, 0, -(b.x - a.x)).normalized() * -1.0
		Geo.tri(st, Vector3(a.x * 0.8, -0.3, a.y), Vector3(b.x * 0.8, -0.3, b.y), Vector3(b.x, 0.1, b.y), n, bottom)
		Geo.tri(st, Vector3(a.x * 0.8, -0.3, a.y), Vector3(b.x, 0.1, b.y), Vector3(a.x, 0.1, a.y), n, bottom)
		Geo.tri(st, Vector3(a.x, 0.1, a.y), Vector3(b.x, 0.1, b.y), Vector3(b.x, H, b.y), n, col)
		Geo.tri(st, Vector3(a.x, 0.1, a.y), Vector3(b.x, H, b.y), Vector3(a.x, H, a.y), n, col)
	# akterspegel
	Geo.quad(st, Vector3(0, H * 0.5 - 0.1, -hl), Vector3(-W * 0.5, 0, 0), Vector3(0, H * 0.5 + 0.2, 0), dark)
	# däck
	Geo.tri(st, Vector3(-W * 0.5, H, -hl), Vector3(W * 0.5, H, -hl), Vector3(W * 0.5, H, hl - bow), Vector3.UP, Color(0.75, 0.65, 0.5))
	Geo.tri(st, Vector3(-W * 0.5, H, -hl), Vector3(W * 0.5, H, hl - bow), Vector3(-W * 0.5, H, hl - bow), Vector3.UP, Color(0.75, 0.65, 0.5))
	Geo.tri(st, Vector3(-W * 0.5, H, hl - bow), Vector3(W * 0.5, H, hl - bow), Vector3(0, H, hl), Vector3.UP, Color(0.75, 0.65, 0.5))


static func _mesh(typ: String, col: Color, style: Object) -> Mesh:
	var st := Geo.begin()
	var glass := Color(0.12, 0.16, 0.2)
	match typ:
		"sail":
			_hull(st, 9.0, 3.0, 0.7, col)
			Geo.box(st, Vector3(0, 1.0, -0.8), Vector3(1.0, 0.3, 1.4), col.darkened(0.08))
			Geo.box(st, Vector3(0, 1.05, -0.2), Vector3(0.9, 0.2, 0.02), glass)
			Geo.box(st, Vector3(0, 6.5, 0.8), Vector3(0.06, 6.0, 0.06), Color(0.8, 0.8, 0.8))
			# storsegel och fock (dubbelsidiga trianglar)
			var sail := Color(0.96, 0.95, 0.9)
			for n in [Vector3.RIGHT, Vector3.LEFT]:
				Geo.tri(st, Vector3(0, 1.4, 0.75), Vector3(0, 12.0, 0.75), Vector3(0, 1.5, -3.2), n, sail)
				Geo.tri(st, Vector3(0, 0.9, 4.3), Vector3(0, 10.5, 0.9), Vector3(0, 1.3, 1.0), n, sail.darkened(0.05))
		"tour":
			_hull(st, 22.0, 6.0, 1.4, col)
			Geo.box(st, Vector3(0, 2.6, -1.5), Vector3(2.6, 1.2, 7.0), col)
			for sd in [-1.0, 1.0]:
				Geo.box(st, Vector3(2.62 * sd, 2.8, -1.5), Vector3(0.02, 0.55, 6.6), glass)
			Geo.box(st, Vector3(0, 3.85, -1.5), Vector3(2.8, 0.05, 7.3), Color(0.3, 0.3, 0.32))
			# räcke och styrhytt på soldäcket, några passagerare
			for sd in [-1.0, 1.0]:
				Geo.box(st, Vector3(2.7 * sd, 4.4, -1.5), Vector3(0.03, 0.5, 7.2), Color(0.9, 0.9, 0.9))
			Geo.box(st, Vector3(0, 4.9, 4.0), Vector3(1.4, 1.0, 1.2), col)
			Geo.box(st, Vector3(0, 5.2, 5.22), Vector3(1.2, 0.4, 0.02), glass)
			var rng := RandomNumberGenerator.new()
			rng.seed = 7
			for i in 18:
				var pc := Color.from_hsv(rng.randf(), 0.5, 0.75)
				var x := rng.randf_range(-2.2, 2.2)
				var z := rng.randf_range(-7.5, 2.5)
				Geo.box(st, Vector3(x, 4.55, z), Vector3(0.2, 0.55, 0.14), pc)
				Geo.box(st, Vector3(x, 5.25, z), Vector3(0.1, 0.12, 0.1), Color(0.85, 0.65, 0.5))
			# flagga i aktern
			Geo.box(st, Vector3(0, 3.5, -10.5), Vector3(0.03, 1.6, 0.03), Color(0.8, 0.8, 0.8))
			Geo.box(st, Vector3(0, 4.7, -10.95), Vector3(0.01, 0.3, 0.45), Color(0.05, 0.3, 0.65))
			Geo.box(st, Vector3(0.012, 4.7, -10.95), Vector3(0.002, 0.07, 0.45), Color(0.95, 0.8, 0.1))
			Geo.box(st, Vector3(0.012, 4.7, -10.8), Vector3(0.002, 0.3, 0.07), Color(0.95, 0.8, 0.1))
		_:
			_hull(st, 7.5, 2.6, 0.75, col)
			Geo.box(st, Vector3(0, 1.15, 0.2), Vector3(0.95, 0.4, 1.2), col.darkened(0.05))
			Geo.box(st, Vector3(0, 1.25, 1.42), Vector3(0.85, 0.25, 0.03), glass)
			Geo.box(st, Vector3(0, 0.95, -2.3), Vector3(0.3, 0.25, 0.4), Color(0.2, 0.2, 0.22)) # motorn
			Geo.box(st, Vector3(0.4, 1.0, -1.2), Vector3(0.18, 0.4, 0.14), Color(0.9, 0.35, 0.2))
			Geo.box(st, Vector3(0.4, 1.5, -1.2), Vector3(0.1, 0.1, 0.1), Color(0.85, 0.65, 0.5))
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("boat", 0.55), "boat")
	return mesh


## Kölvattnet: ett V från aktern som breder ut sig och bleknar, plus en ljus fåra rakt bakom.
static func _wake(typ: String) -> Mesh:
	var L := 9.0 if typ == "sail" else (22.0 if typ == "tour" else 7.5)
	var W := 3.0 if typ == "sail" else (6.0 if typ == "tour" else 2.6)
	var len := L * (3.0 if typ != "sail" else 1.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.08
	var z0 := L * 0.3
	var arms := [[Vector3(-W * 0.5, y, z0), Vector3(-W * 0.5 - len * 0.35, y, -L * 0.5 - len)], [Vector3(W * 0.5, y, z0), Vector3(W * 0.5 + len * 0.35, y, -L * 0.5 - len)]]
	for arm in arms:
		var a: Vector3 = arm[0]
		var b: Vector3 = arm[1]
		var side := (b - a).cross(Vector3.UP).normalized()
		var segs := 8
		for k in segs:
			var t0 := float(k) / float(segs)
			var t1 := float(k + 1) / float(segs)
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			var w0 := 0.4 + 2.2 * t0
			var w1 := 0.4 + 2.2 * t1
			var c0 := Color(1, 1, 1, 0.55 * (1.0 - t0))
			var c1 := Color(1, 1, 1, 0.55 * (1.0 - t1))
			for v in [[p0 - side * w0, c0], [p1 - side * w1, c1], [p1 + side * w1, c1], [p0 - side * w0, c0], [p1 + side * w1, c1], [p0 + side * w0, c0]]:
				st.set_normal(Vector3.UP)
				st.set_color(v[1])
				st.add_vertex(v[0])
	# fåran rakt bakom
	var segs2 := 8
	for k in segs2:
		var t0 := float(k) / float(segs2)
		var t1 := float(k + 1) / float(segs2)
		var z_0 := -L * 0.5 - len * 0.7 * t0
		var z_1 := -L * 0.5 - len * 0.7 * t1
		var w0 := W * 0.35 + t0 * W * 0.4
		var w1 := W * 0.35 + t1 * W * 0.4
		var c0 := Color(1, 1, 1, 0.5 * (1.0 - t0))
		var c1 := Color(1, 1, 1, 0.5 * (1.0 - t1))
		for v in [[Vector3(-w0, y + 0.01, z_0), c0], [Vector3(-w1, y + 0.01, z_1), c1], [Vector3(w1, y + 0.01, z_1), c1], [Vector3(-w0, y + 0.01, z_0), c0], [Vector3(w1, y + 0.01, z_1), c1], [Vector3(w0, y + 0.01, z_0), c0]]:
			st.set_normal(Vector3.UP)
			st.set_color(v[1])
			st.add_vertex(v[0])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.92, 0.92, 0.9, 1)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	mesh.surface_set_material(0, mat)
	return mesh
