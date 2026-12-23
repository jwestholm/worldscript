extends RefCounted
## Dörr: karm i väggöppningen och dörrblad på gångjärn (noderna "Hinge0"/"Hinge1", rotation.y = sväng).
## Lokalt: väggen längs x, positiv sväng öppnar mot -z. Tillstånd: open, ajar, closed, hanging (i ett gångjärn),
## fallen (bladet ligger på golvet), gone (bara karmen). Motorn (ctx.structure.doors) rör bladen.

const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var w: float = p["w"]
	var t: float = p["wall_t"]
	var typ: String = p["type"]
	var state: String = p.get("state", "open")
	var pc: Array = p["paint"]
	var paint := Color(pc[0], pc[1], pc[2])
	var wear: float = p.get("wear", 0.5)
	var rs := Geo.stream(hash(e["id"]))
	var root := Node3D.new()
	var st := Geo.begin()
	var dark := Geo.begin()
	var h := 2.3 if w > 1.2 else 2.1
	var frame := paint.lerp(Color(0.84, 0.83, 0.78), 0.6)
	# karm (foder på båda sidor)
	for sz in [-1.0, 1.0]:
		var z: float = sz * (t * 0.5 + 0.01)
		Geo.box(st, Vector3(-w * 0.5 - 0.035, h * 0.5, z), Vector3(0.04, h * 0.5 + 0.035, 0.01), frame)
		Geo.box(st, Vector3(w * 0.5 + 0.035, h * 0.5, z), Vector3(0.04, h * 0.5 + 0.035, 0.01), frame)
		Geo.box(st, Vector3(0, h + 0.04, z), Vector3(w * 0.5 + 0.075, 0.04, 0.01), frame)
	if state != "gone":
		var leaves := 2 if typ == "double" else 1
		var lw := w / leaves
		var swing := deg_to_rad(float(p["swing_deg"]))
		var side := 1.0 if swing >= 0.0 else -1.0
		for li in leaves:
			var hinge_x := -w * 0.5 if li == 0 else w * 0.5
			var dirx := 1.0 if li == 0 else -1.0
			var hinge := Node3D.new()
			hinge.name = "Hinge%d" % li
			var leaf := _leaf(typ, lw, h, dirx, paint.darkened(rs.rng(0.0, 0.12)), wear, rs, style)
			if state == "fallen":
				# bladet har lossnat och ligger på golvet en bit in i rummet, lite snett
				var lie := Node3D.new()
				lie.position = Vector3(hinge_x + dirx * rs.rng(-0.2, 0.3), 0.03 + 0.02 * li, -side * (0.4 + rs.rng(0.0, 0.6)))
				lie.rotation = Vector3(side * PI * 0.5, rs.rng(-0.5, 0.5), 0.0)
				lie.position.z -= side * 0.0
				root.add_child(lie)
				lie.add_child(leaf)
				# lie: bladets höjd (lokalt y) blir golvets z-led
				continue
			hinge.position = Vector3(hinge_x, 0, -side * (t * 0.5 - 0.03))
			hinge.rotation.y = swing * (1.0 if li == 0 else -1.0)
			root.add_child(hinge)
			if state == "hanging":
				# övre gångjärnet håller: bladet har sjunkit och lutar, nedre hörnet mot golvet
				var tilt := Node3D.new()
				tilt.position = Vector3(0, h - 0.15, 0)
				tilt.rotation.z = -dirx * deg_to_rad(9.0 + 6.0 * rs.f())
				hinge.add_child(tilt)
				leaf.position = Vector3(0, -(h - 0.15) - 0.05, 0)
				tilt.add_child(leaf)
			else:
				hinge.add_child(leaf)
	var mesh2 := ArrayMesh.new()
	Geo.commit(st, mesh2, _paint_mat(style, 0.8))
	Geo.commit(dark, mesh2, style.vc_mat("door_dark", 1.0))
	var mi2 := MeshInstance3D.new()
	mi2.mesh = mesh2
	root.add_child(mi2)
	return root


## Ett dörrblad som börjar i gångjärnet (x = 0) och går åt dirx. Tjocklek ~4 cm.
static func _leaf(typ: String, lw: float, h: float, dirx: float, col: Color, wear: float, rs: Object, style: Object) -> MeshInstance3D:
	var ls := Geo.begin()
	var dk := Geo.begin()
	var gl := Geo.begin()
	var cx := dirx * lw * 0.5
	var th := 0.022 if typ != "cell" else 0.03
	var hl := h - 0.01
	if typ == "cell" or typ == "double":
		# titthål (cell) eller glasparti (pardörr)
		# cell: en smal stående glipa (fotona från Säter), pardörr: glasparti
		var hx := 0.035 if typ == "cell" else lw * 0.3
		var hy := 0.24 if typ == "cell" else 0.45
		var hcy := 1.42 if typ == "cell" else 1.5
		Geo.box(ls, Vector3(cx, (hcy - hy) * 0.5, 0), Vector3(lw * 0.5 - 0.01, (hcy - hy) * 0.5, th), col)
		Geo.box(ls, Vector3(cx, (hl + hcy + hy) * 0.5, 0), Vector3(lw * 0.5 - 0.01, (hl - hcy - hy) * 0.5, th), col)
		Geo.box(ls, Vector3(cx - dirx * (lw * 0.25 + hx * 0.5), hcy, 0), Vector3((lw * 0.5 - hx) * 0.5, hy, th), col)
		Geo.box(ls, Vector3(cx + dirx * (lw * 0.25 + hx * 0.5), hcy, 0), Vector3((lw * 0.5 - hx) * 0.5, hy, th), col)
		if typ == "cell":
			# luckan: ibland borta (mörkt hål), annars en plåt med ram
			if rs.f() < 0.6:
				pass # luckan borta: ett öppet hål man ser igenom
			else:
				Geo.box(ls, Vector3(cx, hcy, th * 0.3), Vector3(hx, hy, 0.004), col.darkened(0.3))
			# matlucka nedtill
			Geo.box(ls, Vector3(cx, 0.75, th + 0.003), Vector3(0.16, 0.09, 0.004), col.darkened(0.25))
		else:
			# glas: smutsigt, lite blankt (ibland krossat: bara ett hål)
			if rs.f() < 0.7:
				Geo.box(gl, Vector3(cx, hcy, 0), Vector3(hx, hy, 0.003), Color(0.32, 0.34, 0.32, 0.45))
	else:
		Geo.box(ls, Vector3(cx, hl * 0.5, 0), Vector3(lw * 0.5 - 0.01, hl * 0.5, th), col)
		# speglar (fyllningar) på båda sidor
		for sz in [-1.0, 1.0]:
			Geo.box(ls, Vector3(cx, hl * 0.7, sz * (th + 0.003)), Vector3(lw * 0.5 - 0.1, hl * 0.2, 0.003), col.darkened(0.07))
			Geo.box(ls, Vector3(cx, hl * 0.27, sz * (th + 0.003)), Vector3(lw * 0.5 - 0.1, hl * 0.17, 0.003), col.darkened(0.07))
		# sparkhål i den nedre fyllningen
		if wear > 0.7:
			Geo.box(dk, Vector3(cx + dirx * rs.rng(-0.1, 0.1), 0.42, 0), Vector3(0.13, 0.1, th + 0.002), Color(0.03, 0.03, 0.03))
	# handtag och låsbleck på båda sidor, sparkplåt
	for sz2 in [-1.0, 1.0]:
		Geo.box(ls, Vector3(dirx * (lw - 0.08), 1.05, sz2 * (th + 0.008)), Vector3(0.022, 0.09, 0.006), Color(0.55, 0.55, 0.53))
		Geo.box(ls, Vector3(dirx * (lw - 0.08) - dirx * 0.05, 1.08, sz2 * (th + 0.03)), Vector3(0.06, 0.01, 0.012), Color(0.5, 0.5, 0.48))
	Geo.box(ls, Vector3(cx, 0.13, th + 0.002), Vector3(lw * 0.5 - 0.02, 0.12, 0.002), col.darkened(0.35))
	var mesh := ArrayMesh.new()
	Geo.commit(ls, mesh, _paint_mat(style, 0.72))
	Geo.commit(dk, mesh, style.vc_mat("door_dark", 1.0))
	Geo.commit(gl, mesh, style.cached("door_glass", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.12
		m.metallic_specular = 0.8
		return m))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi


static func _paint_mat(style: Object, rough: float) -> ShaderMaterial:
	return style.cached("door_paint:%.2f" % rough, func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = preload("res://content/kinds/door/door.gdshader")
		m.set_shader_parameter("rough", rough)
		return m)
