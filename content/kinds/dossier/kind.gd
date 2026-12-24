extends RefCounted
## Journalmapp på ett bord (lokalt: läsaren sitter på +z-sidan, texten "uppåt" = -z, origo på bordsskivan).
## Bladen är quads med paper.gdshader, maskinskriften Label3D (systemets skrivmaskinsfont), fotot en quad med
## picture-shadern (motiv 4), handskriften band av bokstavsstreck (lettering.gd:s glyfer) med ink.gdshader.
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Lettering = preload("res://engine/presentation/lettering.gd")
const DossierNode = preload("res://content/kinds/dossier/dossier_node.gd")
const PAPER = preload("res://content/kinds/dossier/paper.gdshader")
const INK = preload("res://content/kinds/dossier/ink.gdshader")
const PICTURE = preload("res://content/kinds/picture/picture.gdshader")

const NOTE_SIZE := Vector2(0.17, 0.21)
const NOTE_POS := Vector3(0.02, 0.0062, 0.085)
const NOTE_ROT := -0.06
const CAP := 0.0135
const LINE := 0.027


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var sid := absi(hash(String(e.get("id", "dossier"))))
	var root: Node3D = DossierNode.new()
	var pm: ShaderMaterial = style.cached("dossier_paper", func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = PAPER
		return m)
	# mappen, journalen, PM:et (lite huller om buller)
	_sheet(root, pm, Vector2(0.25, 0.33), Vector3(-0.12, 0.0012, -0.05), 0.04, 1.0, sid + 1)
	var j := _sheet(root, pm, Vector2(0.21, 0.297), Vector3(-0.12, 0.0024, -0.06), 0.06, 0.0, sid + 2)
	_typed(j, String(p.get("journal", "")), Vector2(0.21, 0.297), 70)
	var m2 := _sheet(root, pm, Vector2(0.21, 0.297), Vector3(0.14, 0.0036, -0.075), -0.1, 0.0, sid + 3)
	_typed(m2, String(p.get("memo", "")), Vector2(0.21, 0.297), 82)
	_stamp(m2, String(p.get("stamp", "VARNING")), sid)
	# journalfotot med gem
	var ph := _sheet(root, pm, Vector2(0.075, 0.1), Vector3(-0.27, 0.0048, 0.07), 0.22, 2.0, sid + 4)
	var pq := QuadMesh.new()
	pq.size = Vector2(0.065, 0.088)
	var pmi := MeshInstance3D.new()
	pmi.mesh = pq
	pmi.material_override = style.cached("dossier_photo", func() -> ShaderMaterial:
		var sm := ShaderMaterial.new()
		sm.shader = PICTURE
		return sm)
	pmi.rotation.x = -PI * 0.5
	pmi.position = Vector3(0, 0.0004, 0)
	pmi.set_instance_shader_parameter("subject", 4.0)
	pmi.set_instance_shader_parameter("seed", float(sid % 97))
	pmi.set_instance_shader_parameter("aspect", 0.065 / 0.088)
	pmi.set_instance_shader_parameter("dust", 0.05)
	ph.add_child(pmi)
	var clip := Geo.begin()
	Geo.cylinder(clip, Vector3(-0.012, 0.001, -0.05), Vector3(-0.012, 0.001, -0.03), 0.0007, 4, Color(0.6, 0.6, 0.6), false)
	Geo.cylinder(clip, Vector3(-0.006, 0.0018, -0.052), Vector3(-0.006, 0.0018, -0.026), 0.0007, 4, Color(0.6, 0.6, 0.6), false)
	var cm := ArrayMesh.new()
	Geo.commit(clip, cm, Wear.material(style, "iron", [0.55, 0.55, 0.55], 0.6))
	var cmi := MeshInstance3D.new()
	cmi.mesh = cm
	ph.add_child(cmi)
	# handskrivna blad överst, närmast läsaren
	var note := _sheet(root, pm, NOTE_SIZE, NOTE_POS, NOTE_ROT, 0.0, sid + 5)
	note.name = "Note"
	var ink_m: ShaderMaterial = style.cached("dossier_ink", func() -> ShaderMaterial:
		var im := ShaderMaterial.new()
		im.shader = INK
		return im)
	var lines: Array = p.get("note", [])
	var old := _handwriting(lines, 0, sid)
	note.add_child(_ink_mesh(old, ink_m, "Old"))
	var wr := _handwriting(p.get("write", []), lines.size(), sid + 77)
	var wmi := _ink_mesh(wr, ink_m, "Write")
	wmi.set_instance_shader_parameter("reveal", 0.0)
	note.add_child(wmi)
	root.set_meta("write_path", wr)
	# pennan bredvid bladet
	var pen := Node3D.new()
	pen.name = "Pen"
	var pst := Geo.begin()
	Geo.cylinder(pst, Vector3(0, 0, 0), Vector3(0, 0, -0.13), 0.0045, 8, Color(0.08, 0.07, 0.06), true)
	Geo.cylinder(pst, Vector3(0, 0, 0), Vector3(0, 0, 0.012), 0.0035, 8, Color(0.5, 0.42, 0.25), true)
	Geo.cylinder(pst, Vector3(0, 0, 0.012), Vector3(0, 0, 0.022), 0.0012, 6, Color(0.6, 0.55, 0.4), true)
	var penm := ArrayMesh.new()
	Geo.commit(pst, penm, Wear.material(style, "plastic", [0.08, 0.07, 0.06], 0.6))
	var penmi := MeshInstance3D.new()
	penmi.mesh = penm
	pen.add_child(penmi)
	pen.position = NOTE_POS + Vector3(NOTE_SIZE.x * 0.5 + 0.03, 0.0045, 0.02)
	pen.rotation.y = 0.35
	root.add_child(pen)
	root.set_meta("pen_rest", pen.transform)
	return root


func _sheet(root: Node3D, pm: ShaderMaterial, sz: Vector2, pos: Vector3, rot: float, tone: float, sd: int) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = rot
	root.add_child(n)
	var q := QuadMesh.new()
	q.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = pm
	mi.rotation.x = -PI * 0.5
	mi.set_instance_shader_parameter("seed", float(sd % 1000) * 0.31)
	mi.set_instance_shader_parameter("tone", tone)
	mi.set_instance_shader_parameter("size", sz)
	n.add_child(mi)
	return n


static func _font_mono() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Nimbus Mono PS", "FreeMono", "Liberation Mono", "DejaVu Sans Mono", "monospace"])
	return f


func _typed(sheet: Node3D, text: String, sz: Vector2, font_px: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = _font_mono()
	l.font_size = font_px
	l.pixel_size = 0.0001
	l.outline_size = 0
	l.modulate = Color(0.12, 0.11, 0.12, 0.92)
	l.shaded = true
	# mjuk kant (blandad), inte urklippt: på håll blir texten en grå ton i stället för prickar
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.render_priority = 1
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.rotation.x = -PI * 0.5
	l.position = Vector3(-sz.x * 0.5 + 0.016, 0.0003, -sz.y * 0.5 + 0.02)
	sheet.add_child(l)


func _stamp(sheet: Node3D, text: String, sd: int) -> void:
	var l := Label3D.new()
	l.text = text
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["DejaVu Sans", "Liberation Sans", "sans-serif"])
	f.font_weight = 800
	l.font = f
	l.font_size = 150
	l.pixel_size = 0.0001
	l.outline_size = 0
	l.modulate = Color(0.55, 0.06, 0.05, 0.85)
	l.shaded = true
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	var holder := Node3D.new()
	holder.rotation.y = 0.22 + float(sd % 7) * 0.02
	holder.position = Vector3(0.02, 0.0005, 0.085)
	holder.add_child(l)
	sheet.add_child(holder)


## Versaler i en darrig hand: [[Vector3...] streck i bladets plan], rad `first_line` och framåt.
static func _handwriting(lines: Array, first_line: int, sd: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var strokes: Array = []
	var s := CAP / 6.0
	for li in lines.size():
		var x := -NOTE_SIZE.x * 0.5 + 0.014 + rng.randf_range(0.0, 0.006)
		var base_z := -NOTE_SIZE.y * 0.5 + 0.03 + (first_line + li) * LINE
		for ch in String(lines[li]):
			if ch == " ":
				x += s * 4.2
				continue
			var g: Array = Lettering.G.get(ch, [])
			var sc := s * rng.randf_range(0.92, 1.08)
			var slant := rng.randf_range(0.08, 0.22)
			var dy := rng.randf_range(-0.0006, 0.0006)
			for stroke in g:
				var pts2: Array = []
				for pt in stroke:
					pts2.append(Vector2(float(pt[0]) + float(pt[1]) * slant, float(pt[1])))
				pts2 = Lettering._chaikin(Lettering._wobble(pts2, 0.12, rng), 1)
				var out: Array = []
				for v in pts2:
					var vv: Vector2 = v
					out.append(Vector3(x + vv.x * sc, 0.0, base_z - vv.y * sc + dy))
				strokes.append(out)
			x += sc * rng.randf_range(5.0, 5.8)
	return strokes


## Banden för strecken; UV.x = tidpunkt (0..1) när pennan drar där (pennan lyfts snabbare mellan strecken).
static func _ink_mesh(strokes: Array, mat: ShaderMaterial, nm: String) -> MeshInstance3D:
	var times := path_times(strokes)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.00045
	for si in strokes.size():
		var pts: Array = strokes[si]
		var tl: Array = times[si]
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var d := (b - a)
			if d.length() < 1e-6:
				continue
			var n := Vector3(-d.z, 0, d.x).normalized() * w
			var ta: float = tl[i]
			var tb: float = tl[i + 1]
			var y := Vector3(0, 0.0004, 0)
			var quad := [[a - n + y, ta], [b - n + y, tb], [b + n + y, tb], [a + n + y, ta]]
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(quad[k][1], 0.0))
				st.add_vertex(quad[k][0])
	var mi := MeshInstance3D.new()
	mi.name = nm
	if strokes.is_empty():
		return mi
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


## Tidpunkt (0..1) för varje punkt längs strecken: skrivfart 1, lyft mellan strecken fart 3.
static func path_times(strokes: Array) -> Array:
	var total := 0.0
	var prev := Vector3.INF
	var raw: Array = []
	for pts in strokes:
		var tl: Array = []
		for i in (pts as Array).size():
			var p: Vector3 = pts[i]
			if prev != Vector3.INF:
				total += p.distance_to(prev) / (3.0 if i == 0 else 1.0)
			tl.append(total)
			prev = p
		raw.append(tl)
	for tl in raw:
		for i in (tl as Array).size():
			tl[i] = float(tl[i]) / maxf(total, 1e-6)
	return raw
