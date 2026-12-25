extends RefCounted
## Reklamskylt vid vägen: tavla på två stolpar (en för smala tavlor), baksida i grå plåt, motiv och ram i
## billboard.gdshader, rubrik och undertext som Label3D. Framsidan vetter mot lokala +z. Lampor på armar när
## stilen tänder lyktorna.

const BB = preload("res://content/kinds/billboard/billboard.gdshader")
const Geo = preload("res://engine/presentation/geo.gd")
const MOTIFS := ["none", "cucumber", "sun", "waves", "stripes", "arrow", "dots", "tower"]


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var w := float(p["width_m"])
	var h := float(p["height_m"])
	var y0 := float(p["post_m"])
	var lit: bool = style.lamp_on("auto")
	# stolpar och tavlans låda (vertexfärger)
	var st := Geo.begin()
	var pole := Color(0.32, 0.33, 0.35)
	var posts := [0.0] if w < 5.0 else [-w * 0.3, w * 0.3]
	for x in posts:
		Geo.box(st, Vector3(x, (y0 + h * 0.5) * 0.5, -0.25), Vector3(0.16, (y0 + h * 0.5) * 0.5, 0.16), pole)
	Geo.box(st, Vector3(0, y0 + h * 0.5, -0.12), Vector3(w * 0.5 + 0.08, h * 0.5 + 0.08, 0.1), Color(0.5, 0.5, 0.52))
	# gångbord och lampor
	Geo.box(st, Vector3(0, y0 - 0.05, 0.35), Vector3(w * 0.5, 0.04, 0.35), Color(0.3, 0.3, 0.32))
	var nl := maxi(1, int(w / 4.0))
	for i in nl:
		var x := -w * 0.5 + w * (float(i) + 0.5) / float(nl)
		Geo.box(st, Vector3(x, y0 + h + 0.25, 0.4), Vector3(0.03, 0.03, 0.45), pole)
		Geo.box(st, Vector3(x, y0 + h + 0.22, 0.85), Vector3(0.22, 0.07, 0.1), pole)
	var mi := MeshInstance3D.new()
	var am := ArrayMesh.new()
	Geo.commit(st, am, style.vc_mat("billboard_frame", 0.6), "frame")
	mi.mesh = am
	root.add_child(mi)
	# tavlans framsida
	var face := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	face.mesh = qm
	face.position = Vector3(0, y0 + h * 0.5, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = BB
	mat.set_shader_parameter("bg", _c(p["bg"]))
	mat.set_shader_parameter("accent", _c(p["accent"]))
	mat.set_shader_parameter("motif", MOTIFS.find(String(p["motif"])))
	mat.set_shader_parameter("aspect", w / h)
	mat.set_shader_parameter("lit", 0.9 if lit else 0.0)
	face.material_override = mat
	root.add_child(face)
	# texten: rubrik vänster/uppe, undertext under; motivet tar högra delen
	var motif := String(p["motif"]) != "none" and String(p["motif"]) != "waves"
	var tw := w * (0.6 if motif else 0.9)
	var tx := -w * 0.5 + w * 0.05 + tw * 0.5 - (0.0 if motif else w * 0.01)
	var fg := _c(p["fg"])
	var sub := String(p["sub"])
	_label(root, String(p["text"]), Vector3(tx, y0 + h * (0.62 if sub != "" else 0.5), 0.02), tw, h * (0.36 if sub != "" else 0.5), fg, true)
	if sub != "":
		_label(root, sub, Vector3(tx, y0 + h * 0.26, 0.02), tw, h * 0.17, fg, false)
	if lit:
		var l := OmniLight3D.new()
		l.position = Vector3(0, y0 + h + 0.4, 1.6)
		l.light_color = Color(1.0, 0.92, 0.8)
		l.light_energy = 1.5
		l.omni_range = w * 0.7
		root.add_child(l)
	return root


static func _label(root: Node3D, text: String, pos: Vector3, max_w: float, max_h: float, col: Color, bold: bool) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.modulate = col
	lb.outline_size = 0
	lb.font_size = 96
	lb.double_sided = false
	lb.shaded = true
	lb.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# storlek: rubriken fyller höjden om den får plats, annars bredden (ungefär 0,6 tecken per höjd)
	var chars := maxf(1.0, float(text.length()))
	var hh := minf(max_h, max_w / (chars * (0.68 if bold else 0.56)))
	lb.pixel_size = hh / 96.0
	if bold:
		var f := SystemFont.new()
		f.font_weight = 800
		lb.font = f
	root.add_child(lb)


static func _c(v: Variant) -> Color:
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return Color(1, 0, 1)
