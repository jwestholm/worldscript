extends RefCounted
## Dörr: karm i väggöppningen och dörrblad på gångjärn (noderna "Hinge0"/"Hinge1", rotation.y = sväng).
## Lokalt: väggen längs x, positiv sväng öppnar mot -z. Tillstånd: open, ajar, closed, hanging (i ett gångjärn),
## fallen (bladet ligger på golvet), gone (bara karmen). Motorn (ctx.structure.doors) rör bladen.

const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Structure = preload("res://engine/world/structure.gd")
const GLASS = preload("res://content/kinds/door/sprayed_glass.gdshader")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var w: float = p["w"]
	var t: float = p["wall_t"]
	var typ: String = p["type"]
	if typ == "sliding":
		return _sliding(p, style)
	var state: String = p.get("state", "open")
	var pc: Array = p["paint"]
	var paint := Color(pc[0], pc[1], pc[2])
	var wear: float = p.get("wear", 0.5)
	var rs := Geo.stream(hash(e["id"]))
	var root := Node3D.new()
	var st := Geo.begin()
	var dark := Geo.begin()
	var h := 2.3 if w > 1.2 else 2.1
	var frame := paint.lerp(Color(0.66, 0.64, 0.58), 0.35) # fodret: dörrens kulör, lite ljusare (inte vitt)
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
			var leaf := _leaf(typ, lw, h, dirx, paint.darkened(rs.rng(0.0, 0.12)), wear, rs, style, p)
			if state == "fallen":
				# bladet har lossnat och ligger på golvet en bit in i rummet, lite snett
				var lie := Node3D.new()
				# (rakt in från karmen och bara lite vridet: ett 0.8 m brett blad som vrids mycket når sidoväggarna)
				lie.position = Vector3(hinge_x + dirx * rs.rng(-0.05, 0.12), 0.03 + 0.02 * li, -side * (0.35 + rs.rng(0.0, 0.5)))
				lie.rotation = Vector3(side * PI * 0.5, rs.rng(-0.18, 0.18), 0.0)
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
	mi2.set_instance_shader_parameter("seed", rs.rng(0.0, 100.0))
	mi2.set_instance_shader_parameter("decay", clampf(wear, 0.2, 1.0))
	mi2.set_instance_shader_parameter("damage", clampf(wear * 0.6, 0.0, 1.0))
	mi2.set_meta("in_wall", true) # karmen sitter i väggen med flit (väggkontrollen hoppar över den)
	root.add_child(mi2)
	return root


## Automatdörr på väggens +z-sida: överliggande skena, givare och två blad i samma plan.
static func _sliding(p: Dictionary, style: Object) -> Node3D:
	var w: float = p["w"]
	var t: float = p["wall_t"]
	var h := 2.3 if w > 1.2 else 2.1
	var z := Structure.sliding_leaf_z(t)
	var alu := Wear.material(style, "chrome", [0.61, 0.63, 0.65], 0.48)
	var root := Node3D.new()
	var frame := Geo.begin()
	var sensor := Geo.begin()
	for side in [-1.0, 1.0]:
		Geo.box(frame, Vector3(side * (w * 0.5 + 0.02), h * 0.5, 0), Vector3(0.026, h * 0.5, t * 0.5 + 0.015), Color.WHITE)
		var zs: float = side * (t * 0.5 + 0.055)
		Geo.box(sensor, Vector3(0, h + 0.075, zs), Vector3(0.105, 0.037, 0.031), Color(0.09, 0.10, 0.11))
	Geo.box(frame, Vector3(0, h + 0.062, z), Vector3(w + 0.045, 0.062, 0.04), Color.WHITE)
	var header := MeshInstance3D.new()
	var header_mesh := ArrayMesh.new()
	Geo.commit(frame, header_mesh, alu, "metal")
	Geo.commit(sensor, header_mesh, style.vc_mat("sliding_sensor", 0.38), "plastic")
	header.mesh = header_mesh
	header.set_meta("in_wall", true)
	root.add_child(header)
	if p.get("state") == "gone":
		return root

	var opened := clampf(float(p.get("state_open", 0.0)), 0.0, 1.0)
	match p.get("state"):
		"open": opened = 1.0
		"ajar", "stuck_half": opened = 0.5
	var rail := Geo.begin()
	var glass := Geo.begin()
	var hw := w * 0.25 - 0.004
	var hh := h * 0.5 - 0.017
	var cy := hh + 0.012
	for side in [-1.0, 1.0]:
		Geo.box(rail, Vector3(side * (hw - 0.018), cy, 0), Vector3(0.018, hh, 0.022), Color.WHITE)
	Geo.box(rail, Vector3(0, cy - hh + 0.034, 0), Vector3(hw - 0.036, 0.034, 0.022), Color.WHITE)
	Geo.box(rail, Vector3(0, cy + hh - 0.02, 0), Vector3(hw - 0.036, 0.02, 0.022), Color.WHITE)
	Geo.box(glass, Vector3(0, cy + 0.014, 0), Vector3(hw - 0.036, hh - 0.054, 0.005), Color.WHITE)
	var glass_mat: Material = style.cached("sliding_glass", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.64, 0.77, 0.79, 0.19)
		m.roughness = 0.1
		m.metallic_specular = 0.85
		return m)
	var mesh := ArrayMesh.new()
	Geo.commit(rail, mesh, alu, "metal")
	Geo.commit(glass, mesh, glass_mat, "glass")
	for i in 2:
		var leaf := MeshInstance3D.new()
		leaf.name = "Slide%d" % i
		leaf.mesh = mesh
		leaf.set_meta("ws_break_max_m", h) # rutan är högre än den vanliga gränsen för brytbara delar
		leaf.position = Vector3(Structure.sliding_leaf_x(w, opened, i), 0.0, z)
		root.add_child(leaf)
	return root


## Ett dörrblad som börjar i gångjärnet (x = 0) och går åt dirx. Tjocklek ~4 cm.
static func _leaf(typ: String, lw: float, h: float, dirx: float, col: Color, wear: float, rs: Object, style: Object, p: Dictionary = {}) -> MeshInstance3D:
	var ls := Geo.begin()
	var dk := Geo.begin()
	var gl := Geo.begin()
	var cx := dirx * lw * 0.5
	var th := 0.022 if typ != "cell" else 0.03
	var hl := h - 0.01
	var locked: bool = p.get("locked", false)
	# cell: de massiva dörrarna byttes 1964-65 mot enklare trädörrar (Läkartidningen 1999): släta
	# skivdörrar med ett runt titthål och en matlucka; en del cellers dörrar (wood_share) är sådana
	var wood_cell: bool = typ == "cell" and not locked and rs.f() < float(p.get("wood_share", 0.35))
	if wood_cell:
		th = 0.024
		Geo.box(ls, Vector3(cx, hl * 0.5, 0), Vector3(lw * 0.5 - 0.01, hl * 0.5, th), col)
		# titthålet: en liten mässingsring med mörkt glas, på båda sidor
		for sz in [-1.0, 1.0]:
			Geo.cylinder(ls, Vector3(cx, 1.52, sz * th), Vector3(cx, 1.52, sz * (th + 0.006)), 0.018, 10, Color(0.5, 0.42, 0.24), true)
			Geo.cylinder(dk, Vector3(cx, 1.52, sz * (th + 0.0062)), Vector3(cx, 1.52, sz * (th + 0.0068)), 0.009, 10, Color(0.03, 0.03, 0.04), true)
		# matluckan: en inskuren lucka med ram och liten regel
		Geo.box(ls, Vector3(cx, 0.9, th + 0.004), Vector3(0.17, 0.1, 0.004), col.darkened(0.18))
		Geo.box(ls, Vector3(cx + dirx * 0.12, 0.9, th + 0.011), Vector3(0.03, 0.008, 0.006), Color(0.4, 0.38, 0.35))
	elif typ == "cell" or typ == "double":
		# titthål (cell) eller glasparti (pardörr)
		# cell: en smal stående glipa (fotona från Säter), pardörr: glasparti; låst: ett observationsfönster
		var hx := 0.035 if typ == "cell" else lw * 0.3
		var hy := 0.24 if typ == "cell" else 0.45
		var hcy := 1.42 if typ == "cell" else 1.5
		if locked:
			hx = 0.13
			hy = 0.16
			hcy = 1.5
		Geo.box(ls, Vector3(cx, (hcy - hy) * 0.5, 0), Vector3(lw * 0.5 - 0.01, (hcy - hy) * 0.5, th), col)
		Geo.box(ls, Vector3(cx, (hl + hcy + hy) * 0.5, 0), Vector3(lw * 0.5 - 0.01, (hl - hcy - hy) * 0.5, th), col)
		Geo.box(ls, Vector3(cx - dirx * (lw * 0.25 + hx * 0.5), hcy, 0), Vector3((lw * 0.5 - hx) * 0.5, hy, th), col)
		Geo.box(ls, Vector3(cx + dirx * (lw * 0.25 + hx * 0.5), hcy, 0), Vector3((lw * 0.5 - hx) * 0.5, hy, th), col)
		if locked:
			_locked_frame(ls, Vector3(cx, hcy, 0), hx, hy, th)
		elif typ == "cell":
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
	elif String(p.get("style", "")) == "home":
		# spegeldörr: ram med tre fyllningar (hög övre, smal mitt, nedre), profilerade lister runt varje fyllning
		Geo.box(ls, Vector3(cx, hl * 0.5, 0), Vector3(lw * 0.5 - 0.01, hl * 0.5, th * 0.55), col)
		var stile := 0.11
		var fields: Array = [[0.12, 0.62], [0.72, 0.98], [1.1, hl - 0.13]]
		for sz in [-1.0, 1.0]:
			# ramverket (stiles och rails) står ut, fyllningarna ligger infällda
			Geo.box(ls, Vector3(cx - dirx * (lw * 0.5 - 0.01 - stile * 0.5), hl * 0.5, sz * th * 0.78), Vector3(stile * 0.5, hl * 0.5, th * 0.25), col)
			Geo.box(ls, Vector3(cx + dirx * (lw * 0.5 - 0.01 - stile * 0.5), hl * 0.5, sz * th * 0.78), Vector3(stile * 0.5, hl * 0.5, th * 0.25), col)
			var rails: Array = [[0.0, 0.12], [0.62, 0.72], [0.98, 1.1], [hl - 0.13, hl]]
			for rl: Array in rails:
				Geo.box(ls, Vector3(cx, (float(rl[0]) + float(rl[1])) * 0.5, sz * th * 0.78), Vector3(lw * 0.5 - 0.01 - stile, (float(rl[1]) - float(rl[0])) * 0.5, th * 0.25), col)
			for fd: Array in fields:
				var y0f: float = fd[0]
				var y1f: float = fd[1]
				var fw := lw * 0.5 - 0.01 - stile
				var yc := (y0f + y1f) * 0.5
				var fh := (y1f - y0f) * 0.5
				# lister: smala, lite ljusare (fångar ljuset), en upphöjd platta i mitten
				for e: Array in [[0.0, fh - 0.012, fw, 0.012], [0.0, -fh + 0.012, fw, 0.012]]:
					Geo.box(ls, Vector3(cx + float(e[0]), yc + float(e[1]), sz * th * 0.62), Vector3(float(e[2]), float(e[3]), th * 0.16), col.lightened(0.06))
				for e2: Array in [[fw - 0.012], [-fw + 0.012]]:
					Geo.box(ls, Vector3(cx + float(e2[0]), yc, sz * th * 0.62), Vector3(0.012, fh, th * 0.16), col.lightened(0.06))
				Geo.box(ls, Vector3(cx, yc, sz * th * 0.6), Vector3(fw - 0.05, fh - 0.05, th * 0.12), col.lightened(0.02))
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
	# ett trycke per sida: långskylt mot bladet, hals ut, trycket pekar mot gångjärnet; cylinder under
	var hx2 := dirx * (lw - 0.075)
	var metal := Color(0.55, 0.55, 0.53)
	var home := String(p.get("style", "")) == "home"
	if home:
		metal = Color(0.72, 0.56, 0.28) # mässing
	# trycket (hals och spak, båda sidor) är en egen nod "Lever" med vridpunkten i halsen, så att det kan röra sig
	var lv := Geo.begin()
	var piv := Vector3(hx2, 1.07, 0.0)
	for sz2 in [-1.0, 1.0]:
		if home:
			# rund rosett, böjt mässingsvred och en nyckelskylt med nyckelhål under
			Geo.cylinder(ls, Vector3(hx2, 1.07, sz2 * th), Vector3(hx2, 1.07, sz2 * (th + 0.008)), 0.026, 12, metal, true)
			Geo.box(ls, Vector3(hx2, 0.95, sz2 * (th + 0.003)), Vector3(0.016, 0.03, 0.003), metal)
			Geo.box(dk, Vector3(hx2, 0.945, sz2 * (th + 0.0065)), Vector3(0.004, 0.009, 0.001), Color(0.02, 0.02, 0.02))
			Geo.box(lv, Vector3(hx2, 1.07, sz2 * (th + 0.008 + 0.02)) - piv, Vector3(0.008, 0.008, 0.02), metal)
			Geo.box(lv, Vector3(hx2 - dirx * 0.05, 1.07, sz2 * (th + 0.046)) - piv, Vector3(0.055, 0.009, 0.009), metal.lightened(0.05))
			Geo.cylinder(lv, Vector3(hx2 - dirx * 0.105, 1.07, sz2 * (th + 0.046)) - piv, Vector3(hx2 - dirx * 0.105, 1.064, sz2 * (th + 0.046)) - piv, 0.012, 8, metal, true)
			continue
		Geo.box(ls, Vector3(hx2, 1.0, sz2 * (th + 0.004)), Vector3(0.022, 0.12, 0.004), metal)
		Geo.box(lv, Vector3(hx2, 1.07, sz2 * (th + 0.008 + 0.022)) - piv, Vector3(0.009, 0.009, 0.022), metal.darkened(0.1))
		Geo.box(lv, Vector3(hx2 - dirx * 0.055, 1.07, sz2 * (th + 0.052)) - piv, Vector3(0.062, 0.008, 0.01), metal.darkened(0.05))
		Geo.box(ls, Vector3(hx2, 0.93, sz2 * (th + 0.011)), Vector3(0.011, 0.011, 0.004), metal.darkened(0.3))
	if not home:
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
	var lmesh := ArrayMesh.new()
	Geo.commit(lv, lmesh, style.vc_mat("door_lever", 0.45))
	var lever := MeshInstance3D.new()
	lever.name = "Lever"
	lever.mesh = lmesh
	lever.position = piv
	lever.set_meta("dirx", dirx)
	mi.add_child(lever)
	# ytan per dörrblad (door.gdshader): trä eller plåt, slitage, skador, var handtaget sitter
	mi.set_instance_shader_parameter("seed", rs.rng(0.0, 100.0))
	mi.set_instance_shader_parameter("steel", 1.0 if typ == "cell" and not wood_cell else 0.0)
	mi.set_instance_shader_parameter("decay", clampf(wear * 0.9 + (0.0 if home else 0.1), 0.0, 1.0))
	mi.set_instance_shader_parameter("damage", clampf(wear * rs.rng(0.5, 1.3), 0.0, 1.0))
	mi.set_instance_shader_parameter("handle", Vector2(hx2, 1.07))
	if locked:
		var hcy2 := 1.5
		mi.add_child(_sprayed_glass(Vector3(cx, hcy2, 0), 0.13, 0.16, float(p.get("spray", 0.6)), rs))
		mi.add_child(_lock_hardware(dirx, lw, th, float(p.get("view_side", 1.0)), hx2, rs, style))
	return mi


## Ram runt observationsfönstret i en låst dörr (båda sidor).
static func _locked_frame(ls: SurfaceTool, c: Vector3, hx: float, hy: float, th: float) -> void:
	var fr := Color(0.3, 0.3, 0.29)
	for sz in [-1.0, 1.0]:
		Geo.box(ls, c + Vector3(0, hy + 0.012, sz * (th + 0.004)), Vector3(hx + 0.024, 0.012, 0.004), fr)
		Geo.box(ls, c + Vector3(0, -hy - 0.012, sz * (th + 0.004)), Vector3(hx + 0.024, 0.012, 0.004), fr)
		Geo.box(ls, c + Vector3(-hx - 0.012, 0, sz * (th + 0.004)), Vector3(0.012, hy, 0.004), fr)
		Geo.box(ls, c + Vector3(hx + 0.012, 0, sz * (th + 0.004)), Vector3(0.012, hy, 0.004), fr)


## Glaset i observationsfönstret: trådglas, smutsigt och översprejat (sprayed_glass.gdshader räknar allt).
## Samma röda färg som varningen, ibland vit: syns mot mörkret bakom.
static func _sprayed_glass(c: Vector3, hx: float, hy: float, spray: float, rs: Object) -> MeshInstance3D:
	var red: bool = rs.f() < 0.65
	var q := QuadMesh.new()
	q.size = Vector2(hx * 2.0, hy * 2.0)
	var m := ShaderMaterial.new()
	m.shader = GLASS
	m.set_shader_parameter("paint", Color(0.48, 0.045, 0.035) if red else Color(0.82, 0.81, 0.77))
	m.set_shader_parameter("spray", spray)
	m.set_shader_parameter("size", q.size)
	q.material = m
	var gi := MeshInstance3D.new()
	gi.name = "SprayedGlass"
	gi.mesh = q
	gi.position = c
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.set_instance_shader_parameter("seed", rs.rng(0.0, 50.0))
	return gi


## Hasp, märla, hänglås och kedja på ena sidan (vs) av en låst dörr. Rundad geometri (rör, lofts), slitna
## metallmaterial (worn.gdshader): rostigt järn, mässing som mörknat, kedja i stål med rost.
static func _lock_hardware(dirx: float, lw: float, th: float, vs: float, hx2: float, rs: Object, style: Object) -> Node3D:
	var root := Node3D.new()
	root.name = "Lock"
	var ir := Geo.begin()   # hasp och märla
	var ch := Geo.begin()   # kedja
	var c0 := Color(1, 1, 1)
	var hy2 := 1.2
	var ex := dirx * (lw - 0.03)
	var sx := ex + dirx * 0.06   # märlan sitter i karmen
	var zf := vs * (th + 0.003)
	# haspen: ett plattjärn över springan med ett slitsat hål om märlan, gångjärnsknut och nitar
	var a := ex - dirx * 0.16
	var hb := 0.02
	var t := 0.0022
	var seg_box := func(x0: float, x1: float, y0: float, y1: float) -> void:
		Geo.box(ir, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, zf), Vector3(absf(x1 - x0) * 0.5, (y1 - y0) * 0.5, t), c0)
	seg_box.call(a, sx - dirx * 0.009, hy2 - hb, hy2 + hb)
	seg_box.call(sx + dirx * 0.009, sx + dirx * 0.026, hy2 - hb, hy2 + hb)
	seg_box.call(sx - dirx * 0.009, sx + dirx * 0.009, hy2 + 0.015, hy2 + hb)
	seg_box.call(sx - dirx * 0.009, sx + dirx * 0.009, hy2 - hb, hy2 - 0.015)
	Geo.cylinder(ir, Vector3(a, hy2 - hb - 0.004, zf), Vector3(a, hy2 + hb + 0.004, zf), 0.0055, 8, c0)
	for k in 3:
		var rx := lerpf(a + dirx * 0.03, sx - dirx * 0.04, float(k) / 2.0)
		for ry in [-0.01, 0.01]:
			Geo.cylinder(ir, Vector3(rx, hy2 + ry, zf), Vector3(rx, hy2 + ry, zf + vs * (t + 0.0025)), 0.0032, 6, c0)
	# märlan: en böjd bygel ut från karmen, genom hålet i haspen
	var stp: Array = []
	var rad: Array = []
	var cols: Array = []
	for k in 13:
		var ang := PI * float(k) / 12.0
		stp.append(Vector3(sx, hy2 + cos(ang) * 0.011, vs * (th + 0.004 + sin(ang) * 0.02)))
		rad.append(0.0028)
		cols.append([c0, c0, c0, c0, c0, c0])
	Geo.tube(ir, stp, rad, 6, cols, 1.0)
	# hänglåset: egen nod (lutar lite), böjeln genom märlan
	var lock := Node3D.new()
	lock.name = "Padlock"
	lock.position = Vector3(sx, hy2 - 0.029, vs * (th + 0.016))
	lock.rotation = Vector3(0, 0.0 if vs > 0 else PI, rs.rng(-0.12, 0.12))
	var body := Geo.begin()
	var sh := Geo.begin()
	var y0 := -0.055
	var y1 := -0.004
	Geo.loft(body, [[-0.012, 0.021, y0 + 0.003, y1 - 0.003, 0.006], [-0.0095, 0.024, y0, y1, 0.009], [0.0095, 0.024, y0, y1, 0.009], [0.012, 0.021, y0 + 0.003, y1 - 0.003, 0.006]], c0, 3)
	Geo.box(body, Vector3(0, y0 + 0.014, 0.0122), Vector3(0.0022, 0.006, 0.0006), Color(0.05, 0.05, 0.05))
	var sp: Array = []
	var sr: Array = []
	var sc: Array = []
	sp.append(Vector3(-0.0135, y1 - 0.002, 0))
	for k in 11:
		var ang2 := PI * float(k) / 10.0
		sp.append(Vector3(-cos(ang2) * 0.0135, 0.016 + sin(ang2) * 0.0135, 0))
	sp.append(Vector3(0.0135, y1 - 0.002, 0))
	for k in sp.size():
		sr.append(0.0034)
		sc.append([c0, c0, c0, c0, c0, c0, c0])
	Geo.tube(sh, sp, sr, 7, sc, 1.0)
	var lm := ArrayMesh.new()
	Geo.commit(body, lm, Wear.material(style, "brass", [0.5, 0.42, 0.24], 0.85))
	Geo.commit(sh, lm, Wear.material(style, "iron", [0.5, 0.5, 0.5], 0.6))
	var lmi := MeshInstance3D.new()
	lmi.mesh = lm
	lock.add_child(lmi)
	root.add_child(lock)
	# kedjan: ovala länkar längs en hängande kurva från böjeln, genom trycket och ned
	var zc := vs * (th + 0.03)
	var ctrl: Array[Vector3] = [
		Vector3(sx, hy2 - 0.02, vs * (th + 0.016)),
		Vector3((sx + hx2) * 0.5 + dirx * 0.01, hy2 - 0.17, zc),
		Vector3(hx2, 1.07, zc),
		Vector3(hx2 - dirx * 0.025, 0.95, zc + vs * 0.004),
		Vector3(hx2 - dirx * 0.015, 0.82 + rs.rng(-0.03, 0.03), zc + vs * 0.006)]
	var path: Array[Vector3] = []
	for i in ctrl.size() - 1:
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, ctrl.size() - 1)]
		for k in 16:
			var u := float(k) / 16.0
			path.append(0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u))
	path.append(ctrl[ctrl.size() - 1])
	var pitch := 0.019
	var along := 0.0
	var next := 0.0
	var idx := 0
	for i in path.size() - 1:
		var pa: Vector3 = path[i]
		var pb: Vector3 = path[i + 1]
		var sl := pa.distance_to(pb)
		while next <= along + sl:
			var f := (next - along) / maxf(sl, 0.0001)
			var cpos := pa.lerp(pb, f)
			var d := (pb - pa).normalized()
			# varannan länk står vinkelrätt mot nästa (omlott)
			var side := Vector3(0, 0, 1).cross(d).normalized() if idx % 2 == 0 else Vector3(0, 0, 1)
			side = side.rotated(d, rs.rng(-0.25, 0.25))
			var lp: Array = []
			var lr: Array = []
			var lc: Array = []
			for k in 13:
				var ang3 := TAU * float(k) / 12.0
				# stadion: raka sidor, runda ändar
				var cx3 := cos(ang3)
				var e := signf(cx3) * pow(absf(cx3), 0.6)
				lp.append(cpos + d * e * 0.0105 + side * sin(ang3) * 0.0048)
				lr.append(0.0021)
				lc.append([c0, c0, c0, c0, c0])
			Geo.tube(ch, lp, lr, 5, lc, 1.0)
			idx += 1
			next += pitch
		along += sl
	var hm := ArrayMesh.new()
	Geo.commit(ir, hm, Wear.material(style, "iron", [0.24, 0.22, 0.2], 0.9))
	Geo.commit(ch, hm, Wear.material(style, "iron", [0.42, 0.41, 0.4], 0.75))
	var hmi := MeshInstance3D.new()
	hmi.mesh = hm
	root.add_child(hmi)
	Wear.seed_node(root, "lock%.2f" % rs.f())
	return root


static func _paint_mat(style: Object, rough: float) -> ShaderMaterial:
	return style.cached("door_paint:%.2f" % rough, func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = preload("res://content/kinds/door/door.gdshader")
		m.set_shader_parameter("rough", rough)
		return m)
