extends RefCounted
## Lusthus: öppen mångkant av trä. Lokalt +Z = ingången, origo på marken i mitten.

const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var n := int(p["sides"])
	var r := float(p["radius_m"])
	var cond := float(p["condition"])
	var wc: Array = p["color"]
	var rc: Array = p["roof_color"]
	var key := "gazebo:%d:%.2f:%.1f:%s:%s:%d" % [n, r, snappedf(cond, 0.1), str(wc), str(rc), int(p["noose"])]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(n, r, cond, wc, rc, bool(p["noose"]), style))
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_instance_shader_parameter("seed", float(absi(hash(String(e.get("id", "")))) % 1000) * 0.37)
	root.add_child(mi)
	return root


static func _build(n: int, r: float, cond: float, wc: Array, rc: Array, noose: bool, style: Object) -> ArrayMesh:
	var wood := Geo.begin()
	var roof := Geo.begin()
	var rope := Geo.begin()
	var W := Color.WHITE
	var rs := Geo.stream(n * 31 + int(r * 100.0))
	var deck_y := 0.28
	var eave := 2.35
	var corner := func(i: int, rad: float) -> Vector3:
		var a := TAU * (float(i) + 0.5) / float(n)
		return Vector3(sin(a) * rad, 0, cos(a) * rad)
	# golv: brädor över en åttkantig ram, på låga plintar
	for i in n:
		var a0: Vector3 = corner.call(i, r)
		var a1: Vector3 = corner.call(i + 1, r)
		Geo.tri(wood, Vector3(0, deck_y, 0), a0 + Vector3(0, deck_y, 0), a1 + Vector3(0, deck_y, 0), Vector3.UP, W)
		Geo.box(wood, (a0 + a1) * 0.5 + Vector3(0, deck_y - 0.08, 0), Vector3((a1 - a0).length() * 0.5, 0.08, 0.04), W, Basis(Vector3.UP, atan2((a1 - a0).x, (a1 - a0).z) - PI * 0.5))
	# trappsteg vid ingången
	Geo.box(wood, Vector3(0, 0.12, r + 0.25), Vector3(0.5, 0.04, 0.18), W)
	var entry := 0 # sidan mellan hörn n-1 och 0 vetter mot +Z
	for i in n:
		var a0: Vector3 = corner.call(i, r)
		var a1: Vector3 = corner.call(i + 1, r)
		# stolpe
		Geo.box(wood, a0 + Vector3(0, (eave - 0.14 + deck_y) * 0.5, 0), Vector3(0.06, (eave - 0.14 - deck_y) * 0.5 + 0.06, 0.06), W, Basis(Vector3.UP, TAU * (float(i) + 0.5) / float(n)))
		var mid := (a0 + a1) * 0.5
		var dir := a1 - a0
		var len := dir.length()
		var rot := Basis(Vector3.UP, atan2(dir.x, dir.z) - PI * 0.5)
		# hammarband upptill
		Geo.box(wood, mid + Vector3(0, eave - 0.05, 0), Vector3(len * 0.5, 0.06, 0.05), W, rot)
		if i == n - 1:
			continue # ingången: inget räcke (sidan mellan sista och första hörnet ligger mot +Z)
		# räcke: överliggare, underliggare, kryss
		Geo.box(wood, mid + Vector3(0, deck_y + 0.62, 0), Vector3(len * 0.5, 0.035, 0.06), W, rot)
		Geo.box(wood, mid + Vector3(0, deck_y + 0.12, 0), Vector3(len * 0.5, 0.03, 0.03), W, rot)
		var broken := rs.f() < cond * 0.35
		for sgn in [-1.0, 1.0]:
			if broken and sgn > 0.0:
				continue
			var p0 := a0.lerp(a1, 0.06) + Vector3(0, deck_y + 0.14 if sgn > 0.0 else deck_y + 0.6, 0)
			var p1 := a0.lerp(a1, 0.94) + Vector3(0, deck_y + 0.6 if sgn > 0.0 else deck_y + 0.14, 0)
			Geo.cylinder(wood, p0, p1, 0.022, 4, W, false)
		# bänk längs räcket, på insidan
		var inn := -mid.normalized() * 0.26
		Geo.box(wood, mid + inn + Vector3(0, deck_y + 0.43, 0), Vector3(len * 0.42, 0.025, 0.17), W, rot)
		Geo.box(wood, mid + inn * 1.3 + Vector3(0, deck_y + 0.21, 0), Vector3(len * 0.38, 0.21, 0.02), W, rot)
	# tak: valmat, brädor ner över hammarbandet, en takknopp
	var apex := Vector3(0, eave + 1.05, 0)
	var ro := r + 0.32
	for i in n:
		var a0: Vector3 = corner.call(i, ro) + Vector3(0, eave - 0.12, 0)
		var a1: Vector3 = corner.call(i + 1, ro) + Vector3(0, eave - 0.12, 0)
		var nn := (a1 - a0).cross(apex - a0).normalized()
		if nn.y < 0.0:
			nn = -nn
		Geo.tri(roof, a0, a1, apex, nn, W)
		Geo.tri(roof, a0 + Vector3(0, -0.03, 0), a1 + Vector3(0, -0.03, 0), apex + Vector3(0, -0.04, 0), -nn, W)
		# takstol från stolpen till toppen
		var c0: Vector3 = corner.call(i, r) + Vector3(0, eave, 0)
		Geo.cylinder(wood, c0, apex - Vector3(0, 0.12, 0), 0.04, 4, W, false)
	Geo.cylinder(wood, apex - Vector3(0, 0.1, 0), apex + Vector3(0, 0.25, 0), 0.06, 6, W, true)
	# bindbjälke tvärs över, där en snara kan hänga
	var b0: Vector3 = corner.call(1, r) + Vector3(0, eave + 0.02, 0)
	var b1: Vector3 = corner.call(1 + n / 2, r) + Vector3(0, eave + 0.02, 0)
	Geo.box(wood, (b0 + b1) * 0.5, Vector3((b1 - b0).length() * 0.5, 0.06, 0.05), W, Basis(Vector3.UP, atan2((b1 - b0).x, (b1 - b0).z) - PI * 0.5))
	if noose:
		var top := Vector3(0, eave - 0.03, 0)
		var knot := Vector3(0.02, eave - 0.62, 0.01)
		Geo.cylinder(rope, top + Vector3(0, 0.06, 0), knot, 0.012, 5, W, false)
		Geo.cylinder(rope, knot, knot - Vector3(0, 0.09, 0), 0.02, 6, W, true)
		var lc := knot - Vector3(0, 0.09 + 0.13, 0)
		var seg := 12
		for k in seg:
			var t0 := TAU * float(k) / float(seg)
			var t1 := TAU * float(k + 1) / float(seg)
			var q0 := lc + Vector3(sin(t0) * 0.1, cos(t0) * 0.13, sin(t0) * 0.02)
			var q1 := lc + Vector3(sin(t1) * 0.1, cos(t1) * 0.13, sin(t1) * 0.02)
			Geo.cylinder(rope, q0, q1, 0.011, 5, W, false)
	var mesh := ArrayMesh.new()
	Geo.commit(wood, mesh, Wear.material(style, "wood", wc, cond), "wood")
	Geo.commit(roof, mesh, Wear.material(style, "paint", rc, cond), "roof")
	if noose:
		Geo.commit(rope, mesh, Wear.material(style, "plastic", [0.55, 0.48, 0.34], cond * 0.7), "rope")
	return mesh
