extends RefCounted
## Dörr: karm i väggöppningen och dörrblad som hänger på gångjärnet. Lokalt: väggen längs x.

const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var w: float = p["w"]
	var t: float = p["wall_t"]
	var typ: String = p["type"]
	var pc: Array = p["paint"]
	var paint := Color(pc[0], pc[1], pc[2])
	var rs := Geo.stream(hash(e["id"]))
	var root := Node3D.new()
	var st := Geo.begin()
	var dark := Geo.begin()
	var h := 2.3 if w > 1.2 else 2.1
	var frame := Color(0.84, 0.83, 0.78)
	# karm (foder på båda sidor)
	for sz in [-1.0, 1.0]:
		var z: float = sz * (t * 0.5 + 0.01)
		Geo.box(st, Vector3(-w * 0.5 - 0.04, h * 0.5, z), Vector3(0.05, h * 0.5 + 0.04, 0.012), frame)
		Geo.box(st, Vector3(w * 0.5 + 0.04, h * 0.5, z), Vector3(0.05, h * 0.5 + 0.04, 0.012), frame)
		Geo.box(st, Vector3(0, h + 0.05, z), Vector3(w * 0.5 + 0.09, 0.05, 0.012), frame)
	var leaves := 2 if typ == "double" else 1
	var lw := w / leaves
	var swing := deg_to_rad(float(p["swing_deg"]))
	for li in leaves:
		var hinge_x := -w * 0.5 if li == 0 else w * 0.5
		var dirx := 1.0 if li == 0 else -1.0
		var ang := swing * (1.0 if li == 0 else -1.0) * (0.6 + 0.4 * rs.rng(0.0, 1.0) if leaves == 2 else 1.0)
		var hinge := Node3D.new()
		hinge.position = Vector3(hinge_x, 0, t * 0.5 - 0.03)
		hinge.rotation.y = ang
		root.add_child(hinge)
		var ls := Geo.begin()
		var col := paint.darkened(rs.rng(0.0, 0.15))
		var cx := dirx * lw * 0.5
		var th := 0.045
		if typ == "cell" or typ == "double":
			# blad med ett avlångt titthål (cell) eller ett glasparti (pardörr)
			var hx := 0.06 if typ == "cell" else lw * 0.3
			var hy := 0.2 if typ == "cell" else 0.45
			var hcy := 1.45 if typ == "cell" else 1.5
			Geo.box(ls, Vector3(cx, (hcy - hy) * 0.5, 0), Vector3(lw * 0.5 - 0.01, (hcy - hy) * 0.5, th), col)
			Geo.box(ls, Vector3(cx, (h + hcy + hy) * 0.5, 0), Vector3(lw * 0.5 - 0.01, (h - hcy - hy) * 0.5, th), col)
			Geo.box(ls, Vector3(cx - dirx * (lw * 0.25 + hx * 0.5), hcy, 0), Vector3((lw * 0.5 - hx) * 0.5, hy, th), col)
			Geo.box(ls, Vector3(cx + dirx * (lw * 0.25 + hx * 0.5), hcy, 0), Vector3((lw * 0.5 - hx) * 0.5, hy, th), col)
			if typ == "cell":
				Geo.box(dark, Vector3(cx, hcy, -0.01), Vector3(hx, hy, 0.01), Color(0.02, 0.02, 0.02))
		else:
			Geo.box(ls, Vector3(cx, h * 0.5, 0), Vector3(lw * 0.5 - 0.01, h * 0.5 - 0.01, th), col)
			Geo.box(ls, Vector3(cx, h * 0.5, th + 0.004), Vector3(lw * 0.5 - 0.12, h * 0.5 - 0.15, 0.004), col.darkened(0.08))
		# handtag/låsbleck och smuts nertill
		Geo.box(ls, Vector3(dirx * (lw - 0.09), 1.05, th + 0.01), Vector3(0.025, 0.11, 0.008), Color(0.62, 0.63, 0.64))
		Geo.box(ls, Vector3(cx, 0.15, th + 0.002), Vector3(lw * 0.5 - 0.02, 0.14, 0.002), col.darkened(0.35))
		var mesh := ArrayMesh.new()
		Geo.commit(ls, mesh, _paint_mat(style, 0.72))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		hinge.add_child(mi)
	var mesh2 := ArrayMesh.new()
	Geo.commit(st, mesh2, _paint_mat(style, 0.8))
	Geo.commit(dark, mesh2, style.vc_mat("door_dark", 1.0))
	var mi2 := MeshInstance3D.new()
	mi2.mesh = mesh2
	root.add_child(mi2)
	return root


static func _paint_mat(style: Object, rough: float) -> ShaderMaterial:
	return style.cached("door_paint:%.2f" % rough, func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = preload("res://content/kinds/door/door.gdshader")
		m.set_shader_parameter("rough", rough)
		return m)
