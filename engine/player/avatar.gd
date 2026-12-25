extends Node3D
## Spelarens kropp, bara synlig i speglar (lager REFLECTION_ONLY): mörk jacka, huva, en arm som håller
## ficklampan dit lampan pekar, en lysande lins. Följer kameran; fötterna på golvet.

const Reflections = preload("res://engine/presentation/reflections.gd")

var head: Node3D
var arm: Node3D
var _cloth: StandardMaterial3D
var _skin: StandardMaterial3D
var _stare_pt := Vector3.INF # spegelbilden som inte vänder sig bort: tittar hit (steget stare)
var _stare_left := 0.0
var _stare_dur := 0.0
var _stare_tilt := 0.0
var _stare_yaw := 0.0
var _back := 0.0 # efter stirrandet: hur långt kvar tills kroppen följer kameran igen (rycket tillbaka)
var bounce: OmniLight3D # ljuset från lampan som studsar tillbaka på en själv (lyser bara på kroppen)


func build(eye_h: float, has_torch: bool) -> void:
	_cloth = StandardMaterial3D.new()
	_cloth.albedo_color = Color(0.09, 0.1, 0.11)
	_cloth.roughness = 0.9
	_skin = StandardMaterial3D.new()
	_skin.albedo_color = Color(0.3, 0.23, 0.2) # i skuggan under huvan
	_skin.roughness = 0.7
	var k := eye_h / 1.65
	# bål: jacka (axlar bredare än midjan), hals, ben i byxor, ena armen längs sidan
	_part(self, CapsuleMesh, Vector3(0, 1.22 * k, 0.0), Vector3(0.16, 0.56 * k, 0.16), _cloth, Vector3(1.15, 1.0, 0.62))
	_part(self, CapsuleMesh, Vector3(0, 1.42 * k, 0.0), Vector3(0.09, 0.5, 0.09), _cloth, Vector3(2.3, 1.0, 1.05), Vector3(0, 0, PI * 0.5)) # axlar
	_part(self, CapsuleMesh, Vector3(0, 0.98 * k, 0.0), Vector3(0.15, 0.3 * k, 0.15), _cloth, Vector3(1.05, 1.0, 0.65)) # höfter
	_part(self, CylinderMesh, Vector3(0, 1.55 * k, 0.01), Vector3(0.045, 0.12, 0.045), _skin) # hals
	var pants := StandardMaterial3D.new()
	pants.albedo_color = Color(0.12, 0.12, 0.13)
	pants.roughness = 0.95
	_part(self, CapsuleMesh, Vector3(-0.085, 0.45 * k, 0.0), Vector3(0.065, 0.92 * k, 0.065), pants)
	_part(self, CapsuleMesh, Vector3(0.085, 0.45 * k, 0.0), Vector3(0.065, 0.92 * k, 0.065), pants)
	head = Node3D.new()
	head.position = Vector3(0, eye_h + 0.02, 0.05)
	add_child(head)
	_part(head, SphereMesh, Vector3(0, -0.02, 0.0), Vector3(0.088, 0.23, 0.088), _skin, Vector3(0.92, 1.0, 1.05))
	_part(head, SphereMesh, Vector3(0, 0.02, 0.03), Vector3(0.112, 0.25, 0.112), _cloth, Vector3(1.0, 1.0, 1.0)) # huvan runt huvudet
	_part(head, CapsuleMesh, Vector3(0, 0.085, -0.075), Vector3(0.035, 0.2, 0.035), _cloth, Vector3(1.0, 1.0, 0.8), Vector3(0, 0, PI * 0.5)) # huvans kant över pannan
	for sx in [-1.0, 1.0]:
		_part(head, CapsuleMesh, Vector3(sx * 0.085, -0.01, -0.06), Vector3(0.03, 0.2, 0.03), _cloth, Vector3(0.8, 1.0, 1.0)) # huvans sidor
	_part(self, CapsuleMesh, Vector3(-0.22, 1.12 * k, 0.0), Vector3(0.05, 0.62 * k, 0.05), _cloth, Vector3.ONE, Vector3(0, 0, -0.08))
	arm = Node3D.new()
	arm.position = Vector3(0.2, 1.42 * k, 0.0)
	add_child(arm)
	_part(arm, CapsuleMesh, Vector3(0, 0, -0.27), Vector3(0.05, 0.56, 0.05), _cloth, Vector3.ONE, Vector3(PI * 0.5, 0, 0))
	if has_torch:
		var t := _part(arm, CylinderMesh, Vector3(0, 0.0, -0.58), Vector3(0.022, 0.2, 0.022), null, Vector3.ONE, Vector3(PI * 0.5, 0, 0))
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(0.15, 0.15, 0.16)
		tm.metallic = 0.6
		t.material_override = tm
		var lens := _part(arm, CylinderMesh, Vector3(0, 0, -0.685), Vector3(0.026, 0.01, 0.026), null, Vector3.ONE, Vector3(PI * 0.5, 0, 0))
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = Color(1.0, 0.95, 0.85)
		lm.emission_enabled = true
		lm.emission = Color(1.0, 0.95, 0.85)
		lm.emission_energy_multiplier = 6.0
		lens.material_override = lm
		lens.name = "Lens"
	Reflections.reflection_only(self)
	if has_torch:
		bounce = OmniLight3D.new()
		bounce.position = Vector3(0.1, 1.45 * k, -0.7)
		bounce.omni_range = 1.6
		bounce.light_energy = 0.3
		bounce.light_color = Color(1.0, 0.93, 0.82)
		bounce.light_cull_mask = Reflections.MASK_REFLECTION_ONLY
		bounce.shadow_enabled = false
		add_child(bounce)


func _part(parent: Node3D, kind: Variant, pos: Vector3, dims: Vector3, mat: Material, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m: PrimitiveMesh = kind.new()
	if m is CapsuleMesh:
		(m as CapsuleMesh).radius = dims.x
		(m as CapsuleMesh).height = maxf(dims.y, dims.x * 2.0)
	elif m is SphereMesh:
		(m as SphereMesh).radius = dims.x
		(m as SphereMesh).height = dims.y
	elif m is CylinderMesh:
		(m as CylinderMesh).top_radius = dims.x
		(m as CylinderMesh).bottom_radius = dims.x
		(m as CylinderMesh).height = dims.y
	mi.mesh = m
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	if mat:
		mi.material_override = mat
	parent.add_child(mi)
	return mi


## Kroppen (den man bara ser i speglar) slutar följa en i s sekunder: står kvar vänd mot pt och tittar dit,
## och lägger efter en stund huvudet på sned (tilt, rad). Sedan rycker den tillbaka till ens egen hållning.
func stare(pt: Vector3, s: float, tilt := 0.0) -> void:
	_stare_pt = pt
	_stare_left = s
	_stare_dur = s
	_stare_tilt = tilt
	_stare_yaw = rotation.y


## feet: fötternas punkt. yaw: kroppens riktning. aim: ficklampans riktning (värld), eller ZERO.
func follow(feet: Vector3, yaw: float, pitch: float, aim: Vector3) -> void:
	if is_inside_tree():
		global_position = feet
	else:
		position = feet # (prov utan scenträd)
	if bounce:
		bounce.visible = aim != Vector3.ZERO
	var dt := get_process_delta_time()
	if _stare_left > 0.0:
		_stare_left -= dt
		var el := _stare_dur - _stare_left
		var d := _stare_pt - (feet + Vector3(0, head.position.y, 0))
		var want := atan2(-d.x, -d.z)
		# kroppen vänder sig sakta mot punkten (inte med kameran), huvudet hela vägen; lutar huvudet efter 1.5 s
		_stare_yaw = lerp_angle(_stare_yaw, want, minf(1.0, dt * 1.5))
		rotation = Vector3(-0.09 * smoothstep(2.0, 5.0, el), _stare_yaw, 0) # lutar sig sakta fram mot glaset
		var hy := wrapf(want - _stare_yaw, -PI, PI)
		var hp := atan2(d.y, Vector2(d.x, d.z).length())
		head.rotation = Vector3(hp * 0.9, hy, _stare_tilt * smoothstep(1.5, 3.5, el))
		if bounce:
			# ljuset på den i spegeln släpper inte heller: den syns lite tydligare än man själv borde
			bounce.visible = true
			bounce.light_energy = 0.3 + 0.45 * smoothstep(0.5, 2.5, el)
		if _stare_left <= 0.0:
			_back = 0.12
	elif _back > 0.0:
		# ryck tillbaka: på några bildrutor, inte mjukt
		_back -= dt
		if bounce:
			bounce.light_energy = 0.3
		rotation = Vector3(0, lerp_angle(rotation.y, yaw, 0.5), 0)
		head.rotation = head.rotation.lerp(Vector3(pitch * 0.8, 0, 0), 0.5)
	else:
		rotation = Vector3(0, yaw, 0)
		head.rotation = Vector3(pitch * 0.8, 0, 0)
	# armen med lampan följer alltid den riktiga lampan (ljuset kommer därifrån), även när kroppen står kvar
	if aim != Vector3.ZERO:
		var la := (global_transform.basis if is_inside_tree() else basis).inverse() * aim
		arm.rotation = Vector3(atan2(la.y, Vector2(la.x, la.z).length()) , atan2(-la.x, -la.z), 0)
	else:
		arm.rotation = Vector3(pitch * 0.6, 0, 0)
