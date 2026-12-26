extends Node3D
## Skuggfigur: en lång, smal, mörk gestalt utan detaljer. Kanterna löses upp (fresnel), den syns bäst mot ljus.
## Framåt = +Z. Går eller springer (benen och armarna svänger efter farten). Används av händelseregissören.

const SHADER := preload("res://content/kinds/shadow_figure/shadow.gdshader")
const SMOKE := preload("res://content/kinds/shadow_figure/smoke.gdshader")

var _legs: Array = []
var _arms: Array = []
var _head: Node3D
var _t := 0.0
var _run := false
var _mat: ShaderMaterial
var _fade := 0.0
var _smoke: GPUParticles3D
var _smat: ShaderMaterial


## seated: sitter på en stol (sitsen i origo + 0.46 m, framåt +Z), syns direkt utan att tona in. Sätts före add_child.
var seated := false
## syns direkt med full täthet (en bildruta rakt framför en), ingen intoning
var instant := false
## kryper på alla fyra (fort, fel: armarna och benen för långa, huvudet upplyft mot en). Sätts före add_child.
var crawl := false
## kastar skugga (sätts före _ready): en låg lampa på golvet ger långa skuggor av benen
var shadows := false
var _crawl_body: Node3D
## pale: en blek, grå gengångare (den grå damen, gråterskorna) i stället för en svart skugga; tint = färgen
var pale := false
var tint := Color(0.62, 0.62, 0.6)
## size: skala på hela gestalten (barnet ~0.6). Sätts före add_child.
var size := 1.0


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("alpha", 0.0)
	if pale:
		_mat.set_shader_parameter("body_color", Vector3(tint.r, tint.g, tint.b))
		_mat.set_shader_parameter("glow", 0.6)
		_mat.set_shader_parameter("cloud", 0.55)
	if size != 1.0:
		scale = Vector3.ONE * size
	if instant:
		_fade = 1.0
	if seated:
		_build_seated()
		return
	if crawl:
		_build_crawl()
		_make_smoke()
		_smoke.position = Vector3(0, 0.55, 0)
		(_smoke.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(0.2, 0.25, 0.6)
		return
	var body := Node3D.new()
	# lite framåtböjd: ryggen krökt, huvudet fram (en människa som står still länge, inte en skyltdocka)
	body.rotation.x = 0.07
	add_child(body)
	_part(body, _capsule(0.17, 0.75), Vector3(0, 1.32, 0), Vector3(1.0, 1.0, 0.65))
	# axlarna: en bred, sluttande skuldra (ingen hängare med armar på pinnar), den ena lägre
	_part(body, _capsule(0.085, 0.5), Vector3(0, 1.585, -0.01), Vector3(1.0, 1.0, 0.75))
	(body.get_child(body.get_child_count() - 1) as Node3D).rotation = Vector3(0.0, 0.0, PI * 0.5 + 0.09)
	# lång rock ner till knäna: inget ljus mellan höfterna
	_part(body, _capsule(0.2, 0.95), Vector3(0, 0.98, 0), Vector3(1.0, 1.0, 0.62))
	_head = Node3D.new()
	_head.position = Vector3(0, 1.72, 0.05)
	body.add_child(_head)
	_part(_head, _sphere(0.115), Vector3(0, 0.12, 0.02), Vector3(0.92, 1.15, 1.05))
	# håret: en tovig massa som hänger ner bak och över sidorna (bryter huvudets runda kontur)
	_part(_head, _sphere(0.13), Vector3(0, 0.07, -0.035), Vector3(1.0, 1.25, 0.95))
	_part(body, _capsule(0.05, 0.16), Vector3(0, 1.7, 0.03), Vector3.ONE)
	for sx in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(sx * 0.09, 0.95, 0)
		body.add_child(hip)
		_part(hip, _capsule(0.065, 0.95), Vector3(0, -0.47, 0), Vector3.ONE)
		_legs.append(hip)
		var sh := Node3D.new()
		sh.position = Vector3(sx * 0.21, 1.62, 0)
		body.add_child(sh)
		_part(sh, _capsule(0.045, 0.78), Vector3(0, -0.38, 0), Vector3.ONE)
		_arms.append(sh)
	_make_smoke()


## Rök som väller ur kroppen och driver uppåt och bakåt (släpar efter när den rör sig): ingen fast kontur.
func _make_smoke() -> void:
	_smoke = GPUParticles3D.new()
	_smoke.amount = 160
	_smoke.lifetime = 2.4
	_smoke.preprocess = 1.0
	_smoke.local_coords = false
	_smoke.visibility_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 3.5, 4))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.24, 0.85, 0.14)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 80.0
	pm.initial_velocity_min = 0.03
	pm.initial_velocity_max = 0.18
	pm.gravity = Vector3(0, 0.12, 0)
	pm.damping_min = 0.2
	pm.damping_max = 0.5
	pm.scale_min = 0.55
	pm.scale_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 1.6))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 1))
	g.add_point(0.6, Color(1, 1, 1, 0.7))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	_smoke.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.7, 0.7)
	_smat = ShaderMaterial.new()
	_smat.shader = SMOKE
	_smat.set_shader_parameter("alpha", 0.0)
	if pale:
		_smat.set_shader_parameter("smoke_color", Vector3(tint.r, tint.g, tint.b) * 0.8)
	qm.material = _smat
	_smoke.draw_pass_1 = qm
	_smoke.position = Vector3(0, 1.05, 0)
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke)


## Sittande: lätt framåtlutad, händerna i knät, huvudet sänkt och lite på sned. Ingen rök (den ska bara synas
## en bildruta, skarpt).
func _build_seated() -> void:
	_fade = 1.0
	_mat.set_shader_parameter("alpha", 1.0)
	var body := Node3D.new()
	body.rotation.x = 0.14
	body.position = Vector3(0, 0.46, -0.08)
	add_child(body)
	_part(body, _capsule(0.17, 0.72), Vector3(0, 0.42, 0), Vector3(1.0, 1.0, 0.65))
	_part(body, _capsule(0.2, 0.42), Vector3(0, 0.12, 0.02), Vector3(1.0, 1.0, 0.75))
	_part(body, _capsule(0.05, 0.16), Vector3(0, 0.8, 0.02), Vector3.ONE)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.84, 0.03)
	_head.rotation = Vector3(0.35, 0.0, 0.22)
	body.add_child(_head)
	_part(_head, _sphere(0.115), Vector3(0, 0.12, 0.02), Vector3(0.95, 1.12, 1.0))
	for sx in [-1.0, 1.0]:
		# lår framåt, smalben ner till golvet
		_part(self, _capsule(0.07, 0.5), Vector3(sx * 0.1, 0.5, 0.16), Vector3.ONE)
		(get_child(get_child_count() - 1) as Node3D).rotation.x = PI * 0.5
		_part(self, _capsule(0.06, 0.5), Vector3(sx * 0.1, 0.24, 0.4), Vector3.ONE)
		# armar ner längs sidan, underarmarna in mot knät
		_part(body, _capsule(0.045, 0.34), Vector3(sx * 0.21, 0.52, 0.02), Vector3.ONE)
		_part(self, _capsule(0.04, 0.32), Vector3(sx * 0.13, 0.56, 0.2), Vector3.ONE)
		(get_child(get_child_count() - 1) as Node3D).rotation = Vector3(PI * 0.42, 0, -sx * 0.4)


## På alla fyra: bålen vågrät i knähöjd längs +Z, huvudet längst fram, upplyft och vridet mot en. Armarna är
## för långa och står rakt ner med armbågarna bakåt, benen vikta som en grodas. Lederna (_arms, _legs) svänger
## i diagonalt par som hos ett djur, fort.
func _build_crawl() -> void:
	var body := Node3D.new()
	body.position = Vector3(0, 0.62, 0)
	add_child(body)
	_crawl_body = body
	var torso := _capsule(0.16, 0.95)
	_part(body, torso, Vector3(0, 0, 0), Vector3(1.0, 1.0, 0.7))
	(body.get_child(body.get_child_count() - 1) as Node3D).rotation.x = PI * 0.5 - 0.12
	_part(body, _capsule(0.08, 0.46), Vector3(0, 0.06, 0.36), Vector3(1.0, 1.0, 0.75))
	(body.get_child(body.get_child_count() - 1) as Node3D).rotation = Vector3(0, 0, PI * 0.5)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.16, 0.56)
	body.add_child(_head)
	_part(_head, _sphere(0.115), Vector3(0, 0.05, 0.04), Vector3(0.92, 1.15, 1.05))
	_part(_head, _sphere(0.13), Vector3(0, 0.0, -0.03), Vector3(1.0, 1.25, 0.95))
	for sx in [-1.0, 1.0]:
		# arm: axeln framtill, armbågen bakåt och ut (fel håll), handen långt fram på golvet (golvet: y -0.62)
		var sh := Node3D.new()
		var shp := Vector3(sx * 0.22, 0.02, 0.36)
		sh.position = shp
		body.add_child(sh)
		var elb := Vector3(sx * 0.33, -0.22, 0.2) - shp
		var hand := Vector3(sx * 0.27, -0.6, 0.52) - shp
		_seg(sh, Vector3.ZERO, elb, 0.045)
		_seg(sh, elb, hand, 0.04)
		_seg(sh, hand, hand + Vector3(sx * 0.02, -0.01, 0.1), 0.03)
		_arms.append(sh)
		# ben: höften baktill, knäna ut åt sidorna och fram, låga; fötterna bakåt på golvet (som en groda)
		var hip := Node3D.new()
		var hpp := Vector3(sx * 0.12, -0.02, -0.4)
		hip.position = hpp
		body.add_child(hip)
		var knee := Vector3(sx * 0.38, -0.42, -0.2) - hpp
		var foot := Vector3(sx * 0.24, -0.58, -0.66) - hpp
		_seg(hip, Vector3.ZERO, knee, 0.065)
		_seg(hip, knee, foot, 0.055)
		_legs.append(hip)


## En lem mellan två punkter (i förälderns rum): en kapsel längs a->b.
func _seg(parent: Node3D, a: Vector3, b: Vector3, r: float) -> void:
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var mi := MeshInstance3D.new()
	mi.mesh = _capsule(r, d.length() + r * 2.0)
	mi.material_override = _mat
	mi.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _crawl_step(delta: float) -> void:
	var spd: float = get_meta("speed", 0.0)
	var f := 2.4 * clampf(spd / 2.5, 0.25, 1.8)
	var amp := 0.55 if spd > 0.1 else 0.04
	# diagonala par: vänster arm med höger ben
	for i in 2:
		var ph := _t * TAU * f + PI * i
		(_arms[i] as Node3D).rotation.x = sin(ph) * amp
		(_legs[1 - i] as Node3D).rotation.x = -sin(ph) * amp * 0.8
	if _crawl_body:
		_crawl_body.position.y = 0.62 + absf(sin(_t * TAU * f)) * 0.04 * amp
		_crawl_body.rotation.z = sin(_t * TAU * f) * 0.08 * amp
	# huvudet ryckvis: står den still vrids det mot en och lägger sig på sned
	var still := 1.0 - clampf(spd / 0.3, 0.0, 1.0)
	_head.rotation = Vector3(-0.25 + 0.1 * sin(_t * 9.0) * (1.0 - still), 0.0, 0.5 * still + 0.15 * sin(_t * 3.1))


func set_running(r: bool) -> void:
	_run = r


func _process(delta: float) -> void:
	if seated:
		return
	_t += delta
	_fade = minf(1.0, _fade + delta * 2.5)
	_mat.set_shader_parameter("alpha", _fade)
	if _smat:
		_smat.set_shader_parameter("alpha", _fade)
	if crawl:
		_crawl_step(delta)
		return
	var spd: float = get_meta("speed", 0.0)
	var f := (2.6 if _run else 1.6) * clampf(spd / (3.5 if _run else 1.3), 0.0, 1.4)
	var amp := 0.75 if _run else 0.35
	if spd < 0.05:
		amp = 0.02
	for i in _legs.size():
		(_legs[i] as Node3D).rotation.x = sin(_t * TAU * f + PI * i) * amp
		(_arms[i] as Node3D).rotation.x = -sin(_t * TAU * f + PI * i) * amp * 0.8
	rotation.x = -0.15 if _run else 0.0
	# står den still: huvudet på sned, en axel lägre, armarna lite framåt. Långsamt, nyfiket
	var still := 1.0 - clampf(spd / 0.3, 0.0, 1.0)
	_head.rotation = Vector3(0.12 * still, 0.25 * still * sin(_t * 0.35), 0.38 * still)
	if _arms.size() == 2:
		(_arms[0] as Node3D).rotation.x += -0.18 * still
		(_arms[0] as Node3D).position.y = 1.62 - 0.05 * still


func _part(parent: Node3D, mesh: Mesh, at: Vector3, sc: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.position = at
	mi.scale = sc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _capsule(r: float, h: float) -> Mesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 10
	m.rings = 4
	return m


static func _sphere(r: float) -> Mesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 6
	return m
