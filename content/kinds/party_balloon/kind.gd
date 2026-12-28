extends RefCounted
## Festballong i latex: droppformad kropp (smal nertill vid knuten, bredast en bit över mitten), blank som uppblåst
## gummi, knut och ett snöre som hänger ner. Origo mitt i kroppen. Noden har pop(): kroppen försvinner, gummibitar
## flyger åt alla håll och snöret faller. Spelet flyttar ballongen (kinden rör den inte).
## data: color [r,g,b] sRGB, radius_m (kroppens halva bredd), label (text på ballongen, t.ex. en powerup).

const H = preload("res://content/kinds/_shared/home.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const BalloonNode = preload("res://content/kinds/party_balloon/balloon_node.gd")

# kroppens profil [radie, höjd] i enheter av radius_m, nerifrån (knuten) och upp; höjden ~1,22 x bredden,
# mitt på origo (ett spels träffellips 1 x 1,22 radier täcker kroppen)
const PROF := [
	[0.0, -1.23], [0.1, -1.19], [0.22, -1.09], [0.42, -0.91], [0.66, -0.65], [0.86, -0.33],
	[0.97, 0.01], [1.0, 0.29], [0.95, 0.59], [0.82, 0.85], [0.6, 1.06], [0.32, 1.19], [0.0, 1.23]]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var r := clampf(float(p.get("radius_m", 0.14)), 0.02, 2.0)
	var col := H.color_param(p.get("color", [0.98, 0.84, 0.3]), Color(0.98, 0.84, 0.3))
	var root: Node3D = BalloonNode.new()
	root.name = String(e.get("id", "ballong")).replace("/", "_")
	# kroppen: rotationskropp, blank latex med klarlack och kantljus (gummit lyser igenom lite i motljus)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = style.cached("party_balloon:%.3f" % r, func() -> ArrayMesh: return _mesh_now(r)) if style != null and style.has_method("cached") else _mesh_now(r)
	body.material_override = _latex(style, col)
	root.add_child(body)
	# snöret: tunt, hänger ner med en mjuk böj
	var cord := MeshInstance3D.new()
	cord.name = "Cord"
	var cst := Geo.begin()
	var pts: Array = []
	var seed := float(absi(hash(String(e.get("id", ""))))) * 0.001
	for k: int in 9:
		var t := float(k) / 8.0
		pts.append(Vector3(sin(t * 2.6 + seed) * 0.18 * r * t, -1.33 * r - t * 3.2 * r, cos(t * 1.9 + seed) * 0.1 * r * t))
	H.tube(cst, pts, 0.006 * maxf(r / 0.14, 0.5), Color(0.92, 0.92, 0.9), 4)
	var cm := ArrayMesh.new()
	Geo.commit(cst, cm, _cord_mat(style), "cord")
	cord.mesh = cm
	root.add_child(cord)
	var label := String(p.get("label", ""))
	if label != "":
		var l := Label3D.new()
		l.name = "Label"
		l.text = label
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = false
		l.pixel_size = r * 0.009
		l.font_size = 96
		l.outline_size = 22
		l.modulate = Color(0.12, 0.1, 0.08)
		l.outline_modulate = Color(1, 1, 1, 0.9)
		l.position = Vector3(0, 0.05 * r, 0)
		root.add_child(l)
	root.set_meta("radius_m", r)
	root.set_meta("color", col)
	return root


static func _mesh_now(r: float) -> ArrayMesh:
	var st := Geo.begin()
	var prof: Array = []
	for q: Array in PROF:
		prof.append(Vector2(float(q[0]) * r, float(q[1]) * r))
	H.revolve(st, prof, Color.WHITE, 28, Vector3.ZERO, Vector3.UP, false, 50.0)
	# knuten: en liten tuss under kroppen
	H.ball(st, Vector3(0, -1.28 * r, 0), 0.075 * r, Color.WHITE, 10, 0.8)
	var m := ArrayMesh.new()
	Geo.commit(st, m, null, "latex")
	return m


static func _latex(style: Object, col: Color) -> Material:
	var make := func() -> Material:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.32
		m.metallic_specular = 0.6
		m.clearcoat_enabled = true
		m.clearcoat = 0.7
		m.clearcoat_roughness = 0.12
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.6
		m.backlight_enabled = true
		m.backlight = col * 0.35
		return m
	if style != null and style.has_method("cached"):
		return style.cached("party_balloon_latex:%s" % col.to_html(false), make)
	return make.call()


static func _cord_mat(style: Object) -> Material:
	var make := func() -> Material:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.8
		return m
	if style != null and style.has_method("cached"):
		return style.cached("party_balloon_cord", make)
	return make.call()
