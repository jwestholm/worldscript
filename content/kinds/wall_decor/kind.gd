extends RefCounted
## Föremål som hänger på väggen i prästgården (lokalt -z = väggen, origo på golvet vid väggen; mitten på
## höjden data.hang_y). Hänger på en spik: noden "Hang" sitter vid spiken så att föremålet kan sätta sig
## snett, svänga och falla (picture_node.gd: pic_tilt, pic_swing, pic_fall).
## 0 ikon: Guds moder med barnet på guldgrund i förgylld ram, en liten hylla med en röd ikonlampa under;
## 1 krucifix: mörkt träkors med en blek kristusfigur och INRI-skylt;
## 2 bonad: broderad text i korsstygnsram (data.text), årtal under;
## 3 svart sjal med broderade rosor, hängd över en pinnstång, med frans;
## 4 förgylld oval spegel med krön av voluter och blad;
## 5 korstavla: mörkgrön tavla i träram med många små kors i rader;
## 6 prydnadstallrik: blåvitt porslin (delftmönster: bård, ring, blomma i mitten) i en ståltrådshängare.
##   Tre mönster som växlar efter föremålets id, så att en vägg med tallrikar inte blir likadan.
## 7 väggur: mörkt snidat trähus med krön och svarvade knoppar, rund målad urtavla (moraklockans tavla och
##   visare, data.time "HH:MM") och ett glasfönster mot pendeln under.

const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Reflections = preload("res://engine/presentation/reflections.gd")
const PictureNode = preload("res://content/kinds/picture/picture_node.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const F = preload("res://content/kinds/_shared/furn.gd")
const DECOR = preload("res://content/kinds/wall_decor/decor.gdshader")
const MoraClock = preload("res://content/kinds/mora_clock/kind.gd")
const DIAL = preload("res://content/kinds/mora_clock/dial.gdshader")

## variant: [bredd, höjd] (yttermått, m), spikens höjd över mitten
const SIZE := [[0.4, 0.48], [0.28, 0.5], [0.56, 0.42], [1.02, 0.8], [0.56, 0.86], [0.58, 0.48], [0.27, 0.27], [0.34, 0.66], [1.06, 0.78], [0.46, 1.14], [0.34, 0.54], [0.24, 0.46]]
const TEXT := "Små små ord af kärlek tala hvarje dag"


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, SIZE.size() - 1)
	var sid := absi(hash(String(e.get("id", ""))))
	var cond := snappedf(clampf(float(p.get("condition", 0.5)), 0.0, 1.0), 0.1)
	var hang_y := float(p.get("hang_y", 1.55))
	var sz: Array = SIZE[v]
	var root: Node3D = PictureNode.new()
	root.set_meta("wall_fit", false)
	var nail := Vector3(0, hang_y + float(sz[1]) * 0.5 + (0.06 if v != 3 else -0.02), 0.012)
	var hang := Node3D.new()
	hang.name = "Hang"
	hang.position = nail
	root.add_child(hang)
	var c0 := Vector3(0, hang_y, 0) - nail
	var pat := (sid % 3) if v == 6 else 0
	var mesh: ArrayMesh = style.cached("wall_decor:%d:%.1f:%d" % [v, cond, pat], func() -> ArrayMesh: return _build(v, cond, style, pat))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = c0
	mi.set_instance_shader_parameter("seed", float(sid % 1000) * 0.37)
	hang.add_child(mi)
	# spiken i väggen och snöret (inte för sjalen och korset, som sitter direkt på spiken)
	var nl := Geo.begin()
	Geo.cylinder(nl, Vector3(0, 0, -0.022), Vector3(0, 0.003, 0.006), 0.002, 5, Color(0.2, 0.17, 0.14))
	if v == 0 or v == 2 or v == 4 or v == 5:
		var hw := float(sz[0]) * 0.32
		var ty := c0.y + float(sz[1]) * 0.5 - 0.02
		Geo.cylinder(nl, Vector3(-hw, ty, -0.004), Vector3(0, 0, -0.004), 0.0012, 4, Color(0.3, 0.28, 0.25), false)
		Geo.cylinder(nl, Vector3(hw, ty, -0.004), Vector3(0, 0, -0.004), 0.0012, 4, Color(0.3, 0.28, 0.25), false)
	var nm := ArrayMesh.new()
	Geo.commit(nl, nm, style.vc_mat("wall_decor_nail", 0.6))
	var nmi := MeshInstance3D.new()
	nmi.mesh = nm
	hang.add_child(nmi)
	match v:
		0:
			_canvas(hang, c0 + Vector3(0, 0, 0.022), Vector2(0.3, 0.38), 0.0, sid, cond, style)
			for t: Array in [["ΜΡ", -0.11], ["ΘΥ", 0.11]]:
				var l := _label(String(t[0]), 46, Color(0.5, 0.1, 0.06, 0.9), "serif")
				l.position = c0 + Vector3(float(t[1]), 0.15, 0.0235)
				hang.add_child(l)
			# ikonlampan på hyllan under (rött glas): sitter i väggen, inte i ramen
			_lampada(root, Vector3(0, hang_y - 0.33, 0), style)
		1:
			var l := _label("INRI", 26, Color(0.12, 0.1, 0.08), "serif")
			l.position = c0 + Vector3(0, 0.205, 0.0235)
			hang.add_child(l)
		2:
			_canvas(hang, c0 + Vector3(0, 0, 0.012), Vector2(0.5, 0.36), 1.0, sid, cond, style)
			var t := _label(String(p.get("text", TEXT)), 64, Color(0.52, 0.09, 0.08), "serif")
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.width = 0.33 / t.pixel_size
			t.line_spacing = -4.0
			t.position = c0 + Vector3(0, 0.015, 0.0125)
			hang.add_child(t)
			var yr := _label(String(p.get("year", "A.L. 1907")), 42, Color(0.18, 0.24, 0.45), "serif")
			yr.position = c0 + Vector3(0, -0.098, 0.0125)
			hang.add_child(yr)
		3:
			hang.add_child(_shawl(c0, sid, style, String(p.get("shawl_pattern", "roses")) == "peacock"))
		4:
			var gl := MeshInstance3D.new()
			gl.mesh = PG.oval_mesh(0.2, 0.3)
			gl.position = c0 + Vector3(0, -0.04, 0.02)
			Reflections.tag(gl, Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector2(0.4, 0.6), "mirror",
				{"wear": 0.3 + 0.6 * cond, "strength": 0.88 - 0.25 * cond})
			hang.add_child(gl)
			root.set_meta("mirror_size", Vector2(0.4, 0.6))
		5:
			_canvas(hang, c0 + Vector3(0, 0, 0.012), Vector2(0.5, 0.4), 3.0, sid, cond, style)
		7:
			_clock_face(hang, c0, p, sid, cond, style)
		8, 9:
			var canvas_size: Vector2 = _embroidery_size(v)
			var mode: float = 4.0
			if v == 9:
				mode = 7.0 if bool(p.get("striped", false)) else 6.0
			var cv: MeshInstance3D = _canvas(hang, c0 + Vector3(0, 0, 0.008), canvas_size, mode, sid, cond, style)
			cv.set_instance_shader_parameter("thread", F.color_param(p.get("thread", []), Color(0.05, 0.045, 0.045)))
			cv.set_instance_shader_parameter("ground", F.color_param(p.get("ground", []), Color(0.88, 0.86, 0.8)))
	var tilt := float(p.get("tilt_deg", 0.0))
	if tilt == 0.0 and v != 3:
		var rs := Geo.stream(sid)
		tilt = rs.rng(-2.5, 2.5)
	hang.rotation.z = deg_to_rad(tilt)
	return root


## Väggurets tavla, visare och glas (husets framsida z = 0.1, tavlans mitt 0.13 över husets mitt).
static func _clock_face(hang: Node3D, c0: Vector3, p: Dictionary, sid: int, cond: float, style: Object) -> void:
	var r := 0.1
	var dc := c0 + Vector3(0, 0.13, 0.104)
	var q := QuadMesh.new()
	q.size = Vector2(r * 2.0, r * 2.0)
	var dial := MeshInstance3D.new()
	dial.mesh = q
	dial.material_override = style.cached("mora_dial_mat", func() -> ShaderMaterial:
		var sm := ShaderMaterial.new()
		sm.shader = DIAL
		return sm)
	dial.position = dc
	dial.set_instance_shader_parameter("seed", float(sid % 997) * 0.11)
	dial.set_instance_shader_parameter("age", 0.35 + 0.5 * cond)
	hang.add_child(dial)
	var hm := MoraClock._time(p, sid)
	var hands := Geo.begin()
	var iron := Color(0.07, 0.065, 0.06)
	var ha := -float(hm.x % 12 * 60 + hm.y) / 720.0 * TAU
	var ma := -float(hm.y) / 60.0 * TAU
	MoraClock._hand(hands, Basis(Vector3.BACK, ha), 0.006, r * 0.55, 0.0035, true, iron)
	MoraClock._hand(hands, Basis(Vector3.BACK, ma), 0.009, r * 0.84, 0.0024, false, iron)
	Geo.cylinder(hands, Vector3(0, 0, 0.002), Vector3(0, 0, 0.013), 0.005, 10, Color(0.55, 0.42, 0.2))
	var hmesh := ArrayMesh.new()
	Geo.commit(hands, hmesh, style.vc_mat("clock_hands", 0.5))
	var hmi := MeshInstance3D.new()
	hmi.mesh = hmesh
	hmi.position = dc
	hang.add_child(hmi)
	var gl := MeshInstance3D.new()
	gl.mesh = PG.oval_mesh(r + 0.004, r + 0.004)
	gl.position = dc + Vector3(0, 0, 0.018)
	Reflections.tag(gl, Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector2(r * 2.0, r * 2.0), "glass", {"strength": 0.18, "alpha": 0.05, "wear": 0.3 + 0.4 * cond})
	hang.add_child(gl)
	# pendelfönstret: mörkt glas med en mässingslins bakom
	var pw := MeshInstance3D.new()
	pw.mesh = PG.oval_mesh(0.07, 0.1)
	pw.position = c0 + Vector3(0, -0.15, 0.103)
	Reflections.tag(pw, Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector2(0.14, 0.2), "glass", {"strength": 0.2, "alpha": 0.06})
	hang.add_child(pw)


## Målad eller broderad yta (decor.gdshader) med mitten i c.
static func _canvas(parent: Node3D, c: Vector3, size: Vector2, mode: float, sid: int, cond: float, style: Object) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.name = "Canvas"
	mi.mesh = q
	mi.material_override = _decor_mat(style)
	mi.position = c
	mi.set_instance_shader_parameter("mode", mode)
	mi.set_instance_shader_parameter("aspect", size.x / size.y)
	mi.set_instance_shader_parameter("seed", float(sid % 1000) * 0.13)
	mi.set_instance_shader_parameter("age", 0.35 + 0.55 * cond)
	parent.add_child(mi)
	return mi


static func _decor_mat(style: Object) -> ShaderMaterial:
	return style.cached("wall_decor_mat", func() -> ShaderMaterial:
		var sm := ShaderMaterial.new()
		sm.shader = DECOR
		return sm)


static func _label(text: String, px: int, col: Color, family: String) -> Label3D:
	var l := Label3D.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["DejaVu Serif", "Liberation Serif", "FreeSerif", "serif"] if family == "serif" else ["DejaVu Sans", "sans-serif"])
	f.font_italic = family == "serif" and px >= 60
	l.font = f
	l.text = text
	l.font_size = px
	l.pixel_size = 0.0004 if px >= 40 else 0.00025
	l.outline_size = 0
	l.modulate = col
	l.double_sided = false
	l.shaded = true
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Ikonlampan: en liten halvrund hylla i väggen och en röd glaskopp med mässingsfot på den.
static func _lampada(root: Node3D, at: Vector3, style: Object) -> void:
	var st := Geo.begin()
	var wood := Color(0.24, 0.15, 0.09)
	var pts: Array = []
	for k in 13:
		var a := PI * float(k) / 12.0
		pts.append(Vector3(cos(a) * 0.09, 0, sin(a) * 0.085))
	for k in 12:
		for y: float in [0.0, -0.018]:
			Geo.tri(st, at + Vector3(0, y, 0), at + (pts[k] as Vector3) + Vector3(0, y, 0), at + (pts[k + 1] as Vector3) + Vector3(0, y, 0), Vector3.UP if y == 0.0 else Vector3.DOWN, wood)
		Geo.face4(st, at + (pts[k] as Vector3), at + (pts[k + 1] as Vector3), at + (pts[k + 1] as Vector3) + Vector3(0, -0.018, 0), at + (pts[k] as Vector3) + Vector3(0, -0.018, 0), at + Vector3(0, -0.009, 0), wood)
	# konsol under hyllan
	Geo.box(st, at + Vector3(0, -0.05, 0.012), Vector3(0.006, 0.032, 0.012), wood)
	var brass := Color(0.62, 0.48, 0.24)
	PG.lathe(st, [[0.0, 0.028], [0.006, 0.026], [0.012, 0.01], [0.03, 0.008], [0.036, 0.02]], brass, at.x, at.z + 0.045, 14)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.aged_mat("wall_decor_shelf", 0.6))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	var cup := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.034
	cm.bottom_radius = 0.022
	cm.height = 0.055
	cm.radial_segments = 16
	cup.mesh = cm
	cup.position = at + Vector3(0, 0.036 + 0.0275, 0.045)
	cup.material_override = style.cached("wall_decor_redglass", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.05, 0.05, 0.75)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.1
		m.metallic_specular = 0.8
		m.emission_enabled = true
		m.emission = Color(0.3, 0.02, 0.02)
		m.emission_energy_multiplier = 0.3
		return m)
	root.add_child(cup)


## Sjalen: hängd på mitten över en pinnstång, faller i en trekant med veck; frans längs de sneda kanterna.
static func _shawl(c0: Vector3, sid: int, style: Object, peacock: bool) -> Node3D:
	var holder := Node3D.new()
	var top := c0.y + 0.36
	var cols := 26
	var rows := 18
	var length := 0.72
	var hw0 := 0.5
	var rs := Geo.stream(sid)
	var ph := rs.rng(0.0, 6.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for r in rows + 1:
		var t := float(r) / float(rows)
		var row: Array = []
		for k in cols + 1:
			var u := float(k) / float(cols) * 2.0 - 1.0
			# trekant: bredden minskar nedåt; hörnen hänger lite längre ner än mitten av kanten
			var hw := hw0 * (1.0 - t) + 0.015
			var x := u * hw
			var y := top - t * length - (1.0 - absf(u)) * 0.0 - absf(u) * t * 0.04
			var taper := sqrt(maxf(1.0 - t, 0.0))
			var fold := (sin(u * 9.0 + ph) * 0.014 * (0.3 + t) + sin(u * 23.0 + ph * 2.0) * 0.004 * t) * taper
			var z := 0.03 + fold + (1.0 - t) * 0.012 * (1.0 - u * u)
			row.append(Vector3(x, y, z))
		grid.append(row)
	for r in rows:
		for k in cols:
			var a: Vector3 = grid[r][k]
			var b: Vector3 = grid[r][k + 1]
			var c: Vector3 = grid[r + 1][k + 1]
			var d: Vector3 = grid[r + 1][k]
			var uvs := [Vector2(float(k) / cols, float(r) / rows), Vector2(float(k + 1) / cols, float(r) / rows), Vector2(float(k + 1) / cols, float(r + 1) / rows), Vector2(float(k) / cols, float(r + 1) / rows)]
			var vs := [a, b, c, d]
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uvs[i])
				st.add_vertex(vs[i])
	st.index()
	st.generate_normals()
	var cloth := MeshInstance3D.new()
	cloth.mesh = st.commit()
	cloth.material_override = style.cached("wall_decor_shawl_mat", func() -> ShaderMaterial:
		var sm := ShaderMaterial.new()
		sm.shader = DECOR
		return sm)
	cloth.set_instance_shader_parameter("mode", 5.0 if peacock else 2.0)
	cloth.set_instance_shader_parameter("aspect", 1.4)
	cloth.set_instance_shader_parameter("seed", float(sid % 1000) * 0.13)
	holder.add_child(cloth)
	# fransen och stången
	var fr := Geo.begin()
	var black := Color(0.03, 0.03, 0.035)
	for side: float in [-1.0, 1.0]:
		for r in rows + 1:
			for j in 3:
				var t := (float(r) + float(j) / 3.0) / float(rows)
				if t > 1.0:
					continue
				var hw := hw0 * (1.0 - t) + 0.015
				var x := side * hw
				var y := top - t * length - t * 0.04
				var base := Vector3(x, y, 0.03 + sin(side * 9.0 + ph) * 0.014 * (0.3 + t) * sqrt(maxf(1.0 - t, 0.0)))
				var ln := 0.06 + rs.rng(0.0, 0.03)
				Geo.cylinder(fr, base, base + Vector3(side * 0.01 * rs.rng(-1.0, 1.0), -ln, rs.rng(-0.004, 0.006)), 0.0012, 3, black, false)
	var wood := Color(0.3, 0.19, 0.11)
	Geo.cylinder(fr, Vector3(-0.56, top + 0.012, 0.03), Vector3(0.56, top + 0.012, 0.03), 0.012, 10, wood)
	for sx: float in [-1.0, 1.0]:
		PG.blob(fr, Vector3(sx * 0.575, top + 0.012, 0.03), 0.02, wood)
		Geo.box(fr, Vector3(sx * 0.5, top + 0.012, 0.012), Vector3(0.01, 0.025, 0.014), wood)
	# tyget över stången
	Geo.cylinder(fr, Vector3(-0.5, top + 0.012, 0.03), Vector3(0.5, top + 0.012, 0.03), 0.016, 10, black)
	var fm := ArrayMesh.new()
	Geo.commit(fr, fm, style.aged_mat("wall_decor_fringe", 0.9))
	var fmi := MeshInstance3D.new()
	fmi.mesh = fm
	holder.add_child(fmi)
	return holder


## Profilerad ram (som tavlornas): yttre kant, krön, inre fals. w, h = bildens mått, fw ramens bredd.
static func _frame(st: SurfaceTool, c: Vector3, w: float, h: float, fw: float, fd: float, col: Color) -> void:
	for side in 4:
		var horiz := side < 2
		var sgn := -1.0 if side % 2 == 0 else 1.0
		var len_h := (w * 0.5 + fw) if horiz else (h * 0.5)
		var off := (h * 0.5 + fw * 0.5) if horiz else (w * 0.5 + fw * 0.5)
		var ctr := Vector3(0, sgn * off, 0) if horiz else Vector3(sgn * off, 0, 0)
		var inward := Vector3(0, -sgn, 0) if horiz else Vector3(-sgn, 0, 0)
		var along := Vector3(len_h, 0, 0) if horiz else Vector3(0, len_h, 0)
		for pt: Array in [[-0.36, 0.29, 0.6], [0.0, 0.44, 1.0], [0.36, 0.29, 0.75]]:
			var po: float = pt[0]
			var pw: float = pt[1]
			var pdz: float = pt[2]
			var half := along + (Vector3(0, fw * pw * 0.5, 0) if horiz else Vector3(fw * pw * 0.5, 0, 0)) + Vector3(0, 0, fd * pdz * 0.5)
			Geo.box(st, c + ctr + inward * po * fw + Vector3(0, 0, fd * pdz * 0.5), half, col)


static func _embroidery_size(variant: int) -> Vector2:
	return Vector2(1.0, 0.72) if variant == 8 else Vector2(0.40, 1.08)


static func _build(v: int, cond: float, style: Object, pat: int = 0) -> ArrayMesh:
	var parts := PG.Parts.new()
	var gilt := parts.get_st("gilt")
	var wood := parts.get_st("wood")
	var vc := parts.get_st("vc")
	var w := Color.WHITE
	var dark := Color(0.2, 0.12, 0.07)
	match v:
		0:
			# ikonen: tjock träskiva med en försänkt mitt (kovtjeg) i en förgylld profilram
			Geo.box(wood, Vector3(0, 0, 0.01), Vector3(0.16, 0.2, 0.01), dark)
			_frame(gilt, Vector3.ZERO, 0.3, 0.38, 0.045, 0.034, w)
			for k in 20:
				var t := float(k) / 19.0
				for sy: float in [-1.0, 1.0]:
					PG.blob(gilt, Vector3(lerpf(-0.17, 0.17, t), sy * 0.2, 0.034), 0.004, w)
		1:
			# korset med knoppar i ändarna, figuren och skylten
			Geo.box(wood, Vector3(0, 0, 0.012), Vector3(0.017, 0.24, 0.012), dark)
			Geo.box(wood, Vector3(0, 0.1, 0.012), Vector3(0.13, 0.017, 0.012), dark)
			for e: Vector3 in [Vector3(0, 0.25, 0.012), Vector3(-0.14, 0.1, 0.012), Vector3(0.14, 0.1, 0.012)]:
				PG.blob(wood, e, 0.022, dark)
			Geo.box(wood, Vector3(0, -0.24, 0.016), Vector3(0.03, 0.012, 0.016), dark)
			Geo.box(vc, Vector3(0, 0.205, 0.026), Vector3(0.028, 0.011, 0.002), Color(0.85, 0.82, 0.72))
			_corpus(vc, Vector3(0, -0.005, 0.03), Color(0.88, 0.84, 0.74))
		2:
			_frame(wood, Vector3.ZERO, 0.5, 0.36, 0.03, 0.022, Color(0.3, 0.19, 0.1))
			Geo.box(wood, Vector3(0, 0, 0.005), Vector3(0.25, 0.18, 0.005), dark)
		3:
			pass
		4:
			# den ovala ramen: flera rundstavar som bildar en profil, och en mörk baksida
			var o := Vector3(0, -0.04, 0)
			PG.oval_disc(wood, o + Vector3(0, 0, 0.006), Vector3.RIGHT, Vector3.UP, 0.25, 0.35, Vector3.BACK, dark, 40)
			PG.oval_ring(gilt, o + Vector3(0, 0, 0.022), Vector3.RIGHT, Vector3.UP, 0.206, 0.306, 0.007, w, 48, 6)
			PG.oval_ring(gilt, o + Vector3(0, 0, 0.026), Vector3.RIGHT, Vector3.UP, 0.225, 0.325, 0.016, w, 48, 8)
			PG.oval_ring(gilt, o + Vector3(0, 0, 0.018), Vector3.RIGHT, Vector3.UP, 0.247, 0.347, 0.008, w, 48, 6)
			for k in 48:
				var a := TAU * float(k) / 48.0
				PG.blob(gilt, o + Vector3(cos(a) * 0.258, sin(a) * 0.358, 0.016), 0.005, w)
			# krönet: rosett av två öglor, voluter och blad, och en bladdroppe nedtill
			var cy := o.y + 0.36
			for sx: float in [-1.0, 1.0]:
				PG.scroll(gilt, Vector3(sx * 0.05, cy + 0.02, 0.024), Vector3(sx, 0, 0), Vector3(0, 1, 0), -PI * 0.6, PI * 1.3, 0.05, 0.016, 0.009, 0.004, w, 16, 6)
				PG.scroll(gilt, Vector3(sx * 0.13, cy - 0.025, 0.02), Vector3(sx, 0, 0), Vector3(0, -1, 0), PI * 0.1, PI * 1.6, 0.04, 0.012, 0.007, 0.003, w, 14, 6)
				PG.oval_ring(gilt, Vector3(sx * 0.03, cy + 0.075, 0.026), Vector3(sx, 0.35, 0).normalized(), Vector3(-0.35 * sx, 1, 0).normalized(), 0.03, 0.017, 0.005, w, 16, 5)
				for k in 4:
					PG.leaf(gilt, Vector3(sx * (0.07 + float(k) * 0.035), cy - 0.005 - float(k) * 0.02, 0.026), Vector3(sx, -0.5 + float(k) * 0.1, 0).normalized(), Vector3(0, 0, 1).cross(Vector3(sx, -0.5, 0).normalized()), 0.05, 0.022, 0.006, w)
			PG.blob(gilt, Vector3(0, cy + 0.075, 0.03), 0.014, w)
			for k in 5:
				var a := lerpf(-0.6, 0.6, float(k) / 4.0)
				PG.leaf(gilt, Vector3(0, o.y - 0.35, 0.024), Vector3(sin(a), -cos(a), 0), Vector3(cos(a), sin(a), 0), 0.06 - absf(a) * 0.02, 0.022, 0.006, w)
		5:
			_frame(wood, Vector3.ZERO, 0.5, 0.4, 0.04, 0.028, Color(0.26, 0.16, 0.09))
			Geo.box(wood, Vector3(0, 0, 0.005), Vector3(0.25, 0.2, 0.005), dark)
			var rs := Geo.stream(5150)
			var colors := [Color(0.62, 0.5, 0.28), Color(0.06, 0.06, 0.06), Color(0.86, 0.84, 0.78), Color(0.35, 0.22, 0.12)]
			for r in 4:
				for k in 6:
					var c := Vector3(lerpf(-0.2, 0.2, float(k) / 5.0), lerpf(0.14, -0.14, float(r) / 3.0), 0.014)
					var s := rs.rng(0.75, 1.1) * (1.15 if (r + k) % 3 == 0 else 1.0)
					var typ := (r * 7 + k * 3) % 4
					var col: Color = colors[(r + k * 2) % 4]
					var st := gilt if col.r > 0.6 and col.b < 0.4 else vc
					_small_cross(st, c, s, typ, col if st == vc else w)
		7:
			# väggurets hus: låda med list, krön med svarvade knoppar, mässingsring runt tavlan, pendelns lins
			var wd := Color(0.24, 0.13, 0.07)
			Geo.box(wood, Vector3(0, 0, 0.05), Vector3(0.15, 0.3, 0.05), wd)
			Geo.box(wood, Vector3(0, 0.31, 0.055), Vector3(0.17, 0.016, 0.06), wd)
			Geo.box(wood, Vector3(0, -0.31, 0.055), Vector3(0.165, 0.016, 0.058), wd)
			Geo.box(wood, Vector3(0, -0.345, 0.045), Vector3(0.09, 0.02, 0.045), wd)
			for k in 8:
				var a0 := PI * float(k) / 8.0
				var a1 := PI * float(k + 1) / 8.0
				Geo.hull(wood, [Vector3(-0.15 * cos(a0), 0.326, 0.01), Vector3(-0.15 * cos(a1), 0.326, 0.01), Vector3(-0.15 * cos(a1), 0.326, 0.1), Vector3(-0.15 * cos(a0), 0.326, 0.1)],
					[Vector3(-0.15 * cos(a0), 0.326 + sin(a0) * 0.06, 0.01), Vector3(-0.15 * cos(a1), 0.326 + sin(a1) * 0.06, 0.01), Vector3(-0.15 * cos(a1), 0.326 + sin(a1) * 0.06, 0.1), Vector3(-0.15 * cos(a0), 0.326 + sin(a0) * 0.06, 0.1)], wd)
			for sx: float in [-1.0, 0.0, 1.0]:
				var top := 0.33 + (0.08 if sx == 0.0 else 0.0)
				PG.lathe(gilt, [[top, 0.0], [top + 0.012, 0.012], [top + 0.03, 0.014], [top + 0.045, 0.006], [top + 0.06, 0.0]], w, sx * 0.15, 0.055, 10)
			PG.oval_ring(gilt, Vector3(0, 0.13, 0.104), Vector3.RIGHT, Vector3.UP, 0.104, 0.104, 0.006, w, 32, 6)
			PG.oval_ring(gilt, Vector3(0, -0.15, 0.104), Vector3.RIGHT, Vector3.UP, 0.072, 0.102, 0.004, w, 28, 4)
			Geo.cylinder(gilt, Vector3(0, -0.17, 0.03), Vector3(0, -0.17, 0.04), 0.035, 16, w)
		8, 9:
			# Svarvad stång med knoppar; en list nedtill håller bonaden slät.
			var size: Vector2 = _embroidery_size(v)
			var x: float = size.x * 0.5
			var y: float = size.y * 0.5
			var rod: Color = Color(0.3, 0.18, 0.09)
			Geo.cylinder(wood, Vector3(-x - 0.02, y + 0.015, 0.012), Vector3(x + 0.02, y + 0.015, 0.012), 0.011, 10, rod)
			Geo.cylinder(wood, Vector3(-x, -y - 0.005, 0.01), Vector3(x, -y - 0.005, 0.01), 0.007, 8, rod)
			for sx: float in [-1.0, 1.0]:
				PG.blob(wood, Vector3(sx * (x + 0.035), y + 0.015, 0.012), 0.02, rod)
			Geo.box(vc, Vector3(0, 0.005, 0.004), Vector3(x, y + 0.01, 0.002), Color(0.8, 0.78, 0.72))
		10:
			_small_cross(gilt, Vector3(0, 0, 0.017), 5.0, 3, w)
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					PG.scroll(gilt, Vector3(sx * 0.034, 0.095 + sy * 0.036, 0.019), Vector3(sx, 0, 0),
						Vector3(0, sy, 0), 0.0, PI * 1.6, 0.049, 0.017, 0.005, 0.003, w, 14, 6)
			PG.oval_ring(gilt, Vector3(0, 0.09, 0.028), Vector3.RIGHT, Vector3.UP, 0.027, 0.027, 0.006, w, 24, 6)
		11:
			var iron: SurfaceTool = parts.get_st("iron")
			_small_cross(iron, Vector3(0, 0, 0.012), 4.6, 0, w)
			for tip: Vector3 in [Vector3(0, 0.21, 0.015), Vector3(0, -0.202, 0.015),
				Vector3(-0.109, 0.083, 0.015), Vector3(0.109, 0.083, 0.015)]:
				Geo.box(iron, tip, Vector3(0.018, 0.018, 0.007), w, Basis(Vector3.BACK, PI * 0.25))
		6:
			_plate(vc, pat)
			# ståltrådshängaren: fyra klor runt kanten, fjädrar upp till spiken
			var wire := Color(0.25, 0.24, 0.22)
			for a: float in [0.6, 2.55, 3.75, 5.7]:
				var q := Vector3(cos(a) * 0.132, sin(a) * 0.132, 0.012)
				Geo.cylinder(wood, q, Vector3(q.x * 0.55, 0.15, -0.002), 0.0012, 4, wire, false)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, {"gilt": Wear.material(style, "brass", [0.8, 0.62, 0.3], cond * 0.8),
		"wood": PG.painted_mat(style, true, 0.4, Color(0.3, 0.19, 0.1)), "vc": style.aged_mat("wall_decor", 0.55),
		"iron": Wear.material(style, "iron", [0.11, 0.095, 0.09], cond)})
	return mesh


## Kristusfiguren på korset (~0.27 m): huvudet lutar mot höger axel, armarna lite uppåt, benen över varandra.
static func _corpus(st: SurfaceTool, o: Vector3, col: Color) -> void:
	var rings: Array = []
	for pr: Array in [[0.02, 0.019, 0.011], [0.045, 0.017, 0.012], [0.075, 0.021, 0.013], [0.1, 0.026, 0.013], [0.118, 0.029, 0.011], [0.125, 0.02, 0.009], [0.13, 0.008, 0.007]]:
		rings.append(PG.ring(o.y + float(pr[0]), float(pr[1]), o.z - float(pr[2]), o.z + float(pr[2]), 2.6, 14))
	PG.stack(st, rings, col)
	# huvudet, sänkt mot höger
	PG.blob(st, o + Vector3(0.008, 0.147, 0.01), 0.017, col)
	PG.blob(st, o + Vector3(0.006, 0.155, 0.002), 0.018, col.darkened(0.35))
	# armarna
	for sx: float in [-1.0, 1.0]:
		PG.rod(st, [o + Vector3(sx * 0.024, 0.118, 0.0), o + Vector3(sx * 0.065, 0.112, 0.003), o + Vector3(sx * 0.112, 0.123, 0.002)], [0.0065, 0.0055, 0.0042], col, 6)
		PG.blob(st, o + Vector3(sx * 0.118, 0.124, 0.002), 0.0065, col)
	# ländklädet med knut
	PG.stack(st, [PG.ring(o.y + 0.005, 0.021, o.z - 0.013, o.z + 0.015, 2.5, 14), PG.ring(o.y + 0.03, 0.021, o.z - 0.013, o.z + 0.015, 2.5, 14)], col.darkened(0.06))
	PG.blob(st, o + Vector3(0.02, 0.018, 0.01), 0.008, col.darkened(0.06))
	# benen: knäna lite framåt, fötterna över varandra på en fotbräda
	for sx: float in [-1.0, 1.0]:
		PG.rod(st, [o + Vector3(sx * 0.009, 0.012, 0.0), o + Vector3(sx * 0.008, -0.055, 0.012), o + Vector3(sx * 0.002, -0.118, 0.004)], [0.0082, 0.0065, 0.005], col, 6)
	PG.blob(st, o + Vector3(0, -0.124, 0.008), 0.0075, col)
	Geo.box(st, o + Vector3(0, -0.135, -0.004), Vector3(0.02, 0.004, 0.012), Color(0.22, 0.14, 0.08))


## Litet kors: typ 0 latinskt, 1 ortodoxt (övre balk och sned fotbalk), 2 med knoppar, 3 klöverkors.
static func _small_cross(st: SurfaceTool, c: Vector3, s: float, typ: int, col: Color) -> void:
	var hh := 0.045 * s
	var bw := 0.004 * s
	Geo.box(st, c + Vector3(0, 0, 0.003), Vector3(bw, hh, 0.003), col)
	Geo.box(st, c + Vector3(0, hh * 0.4, 0.003), Vector3(hh * 0.55, bw, 0.003), col)
	match typ:
		1:
			Geo.box(st, c + Vector3(0, hh * 0.72, 0.003), Vector3(hh * 0.3, bw * 0.8, 0.003), col)
			Geo.box(st, c + Vector3(0, -hh * 0.55, 0.003), Vector3(hh * 0.32, bw * 0.8, 0.003), col, Basis(Vector3.BACK, -0.35))
		2:
			for e: Vector3 in [Vector3(0, hh, 0), Vector3(-hh * 0.55, hh * 0.4, 0), Vector3(hh * 0.55, hh * 0.4, 0)]:
				PG.blob(st, c + e + Vector3(0, 0, 0.004), bw * 1.8, col)
		3:
			for e: Vector3 in [Vector3(0, hh, 0), Vector3(-hh * 0.55, hh * 0.4, 0), Vector3(hh * 0.55, hh * 0.4, 0)]:
				for k in 3:
					var a := TAU * float(k) / 3.0 + PI * 0.5
					PG.blob(st, c + e + Vector3(cos(a), sin(a), 0) * bw * 1.4 + Vector3(0, 0, 0.004), bw * 1.2, col)


## Prydnadstallriken (radie 0,13 m) i ringar och sektorer med en färg per ruta: kanten och mitten lite
## upphöjda (fat), koboltblått på vitt. pat 0: blomma med bladkrans, 1: väderkvarn i landskap (stiliserad
## som ringar och kors), 2: stjärnrosett.
static func _plate(st: SurfaceTool, pat: int) -> void:
	var R := 0.13
	var nr := 30
	var na := 96
	var blue := Color(0.13, 0.22, 0.52)
	var pale := Color(0.45, 0.55, 0.78)
	var white := Color(0.93, 0.93, 0.9)
	var prof := func(r: float) -> float:
		# fatets profil: plan spegel, branta sidor, utvikt kant
		var t := r / R
		return 0.006 + 0.014 * smoothstep(0.55, 0.8, t) - 0.003 * smoothstep(0.9, 1.0, t)
	for i in nr:
		var r0 := R * float(i) / float(nr)
		var r1 := R * float(i + 1) / float(nr)
		for j in na:
			var a0 := TAU * float(j) / float(na)
			var a1 := TAU * float(j + 1) / float(na)
			var rm := (r0 + r1) * 0.5 / R
			var am := (a0 + a1) * 0.5
			var col := white
			if rm > 0.9:
				col = blue if (rm > 0.94 or sin(am * 24.0) > 0.2) else white
			elif rm > 0.86:
				col = white
			elif rm > 0.82:
				col = blue
			elif rm > 0.62:
				# bården: bågar och prickar
				var b := sin(am * 16.0)
				col = blue if absf(rm - (0.72 + 0.07 * b)) < 0.03 else (pale if b > 0.85 else white)
			elif rm > 0.58:
				col = pale
			else:
				match pat:
					0:
						var petal := 0.32 + 0.2 * absf(cos(am * 3.0))
						col = blue if rm < petal and rm > 0.08 else (pale if rm <= 0.08 else white)
						if rm > 0.4 and absf(sin(am * 9.0)) < 0.25:
							col = pale
					1:
						var arm := absf(sin(am * 2.0 + 0.4))
						col = blue if (arm < 0.12 and rm < 0.42) or rm < 0.07 else white
						if rm > 0.46 and rm < 0.5:
							col = pale
					_:
						var star := 0.25 + 0.25 * pow(absf(cos(am * 4.0)), 3.0)
						col = blue if rm < star else (pale if rm < star + 0.05 else white)
			var p00 := Vector3(cos(a0) * r0, sin(a0) * r0, prof.call(r0))
			var p01 := Vector3(cos(a1) * r0, sin(a1) * r0, prof.call(r0))
			var p11 := Vector3(cos(a1) * r1, sin(a1) * r1, prof.call(r1))
			var p10 := Vector3(cos(a0) * r1, sin(a0) * r1, prof.call(r1))
			if i == 0:
				Geo.tri(st, p00, p11, p10, Vector3(0, 0, 1), col)
			else:
				Geo.face4(st, p00, p01, p11, p10, Vector3(0, 0, -1.0), col)
	# baksida och kantens tjocklek
	for j in na:
		var a0 := TAU * float(j) / float(na)
		var a1 := TAU * float(j + 1) / float(na)
		var e0 := Vector3(cos(a0) * R, sin(a0) * R, 0.0)
		var e1 := Vector3(cos(a1) * R, sin(a1) * R, 0.0)
		var z: float = prof.call(R)
		Geo.face4(st, e0, e1, e1 + Vector3(0, 0, z), e0 + Vector3(0, 0, z), Vector3.ZERO, white)
		Geo.tri(st, Vector3.ZERO, e1 * 0.75, e0 * 0.75, Vector3(0, 0, -1), white.darkened(0.3))
