extends RefCounted
## Föremål som hänger på väggen i prästgården (lokalt -z = väggen, origo på golvet vid väggen; mitten på
## höjden data.hang_y). Hänger på en spik: noden "Hang" sitter vid spiken så att föremålet kan sätta sig
## snett, svänga och falla (picture_node.gd: pic_tilt, pic_swing, pic_fall).
## 0 ikon: Guds moder med barnet på guldgrund i förgylld ram, en liten hylla med en röd ikonlampa under;
## 1 krucifix: mörkt träkors med en blek kristusfigur och INRI-skylt;
## 2 bonad: broderad text i korsstygnsram (data.text), årtal under;
## 3 svart sjal med broderade rosor, hängd över en pinnstång, med frans;
## 4 förgylld oval spegel med krön av voluter och blad;
## 5 korstavla: mörkgrön tavla i träram med många små kors i rader.

const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Reflections = preload("res://engine/presentation/reflections.gd")
const PictureNode = preload("res://content/kinds/picture/picture_node.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const DECOR = preload("res://content/kinds/wall_decor/decor.gdshader")

## variant: [bredd, höjd] (yttermått, m), spikens höjd över mitten
const SIZE := [[0.4, 0.48], [0.28, 0.5], [0.56, 0.42], [1.02, 0.8], [0.56, 0.86], [0.58, 0.48]]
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
	var mesh: ArrayMesh = style.cached("wall_decor:%d:%.1f" % [v, cond], func() -> ArrayMesh: return _build(v, cond, style))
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
			hang.add_child(_shawl(c0, sid, style))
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
	var tilt := float(p.get("tilt_deg", 0.0))
	if tilt == 0.0 and v != 3:
		var rs := Geo.stream(sid)
		tilt = rs.rng(-2.5, 2.5)
	hang.rotation.z = deg_to_rad(tilt)
	return root


## Målad eller broderad yta (decor.gdshader) med mitten i c.
static func _canvas(parent: Node3D, c: Vector3, size: Vector2, mode: float, sid: int, cond: float, style: Object) -> void:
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
static func _shawl(c0: Vector3, sid: int, style: Object) -> Node3D:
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
	cloth.set_instance_shader_parameter("mode", 2.0)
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


static func _build(v: int, cond: float, style: Object) -> ArrayMesh:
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
	var mesh := ArrayMesh.new()
	parts.commit(mesh, {"gilt": Wear.material(style, "brass", [0.8, 0.62, 0.3], cond * 0.8),
		"wood": PG.painted_mat(style, true, 0.4, Color(0.3, 0.19, 0.1)), "vc": style.aged_mat("wall_decor", 0.55)})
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
