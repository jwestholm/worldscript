extends Node3D
## Skuggfigur: en lång, smal, mörk gestalt utan detaljer. Kanterna löses upp (fresnel), den syns bäst mot ljus.
## Framåt = +Z. Går eller springer (benen och armarna svänger efter farten). Används av händelseregissören.

const SHADER := preload("res://content/kinds/shadow_figure/shadow.gdshader")

var _legs: Array = []
var _arms: Array = []
var _head: Node3D
var _t := 0.0
var _run := false
var _mat: ShaderMaterial
var _fade := 0.0


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("alpha", 0.0)
	var body := Node3D.new()
	add_child(body)
	_part(body, _capsule(0.17, 0.75), Vector3(0, 1.32, 0), Vector3(1.0, 1.0, 0.65))
	# lång rock ner till knäna: inget ljus mellan höfterna
	_part(body, _capsule(0.2, 0.95), Vector3(0, 0.98, 0), Vector3(1.0, 1.0, 0.62))
	_head = Node3D.new()
	_head.position = Vector3(0, 1.74, 0)
	body.add_child(_head)
	_part(_head, _sphere(0.115), Vector3(0, 0.12, 0.02), Vector3(0.95, 1.12, 1.0))
	_part(body, _capsule(0.05, 0.16), Vector3(0, 1.72, 0), Vector3.ONE)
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


func set_running(r: bool) -> void:
	_run = r


func _process(delta: float) -> void:
	_t += delta
	_fade = minf(1.0, _fade + delta * 2.5)
	_mat.set_shader_parameter("alpha", _fade)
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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
