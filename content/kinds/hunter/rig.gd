extends Node3D
## Procedurell humanoid-rigg: leder som noder, kroppsdelar som enkla meshar, animation i kod.
## Gränssnitt mot aktörssystemet: set_anim(namn, hastighet), look_at_point(värld) / clear_look().
## Animationer: idle, walk, wave, look, aim (geväret mot axeln), crouch (huka bakom skydd), cower (skydda huvudet), point (peka).
## Lokalt: framåt = +Z.
## Kläder: outfit "hunter" (rutig flanell, jeans) eller "urban" (blågrått stadskamouflage: syns mot ljusa fasader och
## är ljust nog för en skjutbanekamera), "jacket" (jacka) eller "coat" (längre rock). jacket: true ger reflexband.
## carry: "back" (geväret på ryggen) eller "hands".
## hit_segments(): kroppen som kapslar i världen (huvud, kropp, armar, ben) för spel som träffar figuren.

const Geo = preload("res://engine/presentation/geo.gd")
const SKIN := Color(0.80, 0.62, 0.50)
const BOOT := Color(0.22, 0.15, 0.10)
const HATS := {"orange_beanie": Color(0.95, 0.38, 0.05), "green_beanie": Color(0.15, 0.3, 0.15), "grey_beanie": Color(0.4, 0.4, 0.42),
	"helmet": Color(0.52, 0.58, 0.6)}
## Geväret i händerna (bröstets rum): lågt beredskapsläge och mot axeln. Pipan är gevärsnodens +Y.
const RIFLE_READY := [Vector3(-0.11, 0.02, 0.46), Vector3(deg_to_rad(122.0), deg_to_rad(8.0), 0.0)]
const RIFLE_AIM := [Vector3(-0.1, 0.43, 0.62), Vector3(deg_to_rad(90.0), 0.0, 0.0)]

var j := {} # namn -> Node3D (leder)
var anim := "idle"
var speed := 0.0
var t := 0.0
var phase := 0.0
var w := {"walk": 0.0, "wave": 0.0, "look": 0.0, "aim": 0.0, "crouch": 0.0, "cower": 0.0, "point": 0.0}
## Huk: lårets vinkel framåt från lodrätt (radianer); smalbenet lutar lika mycket bakåt, så fötterna står kvar under
## höften, och höften sänks så att fötterna stannar på marken.
const CROUCH_THIGH := 1.3
var carry := "back"
var _kick := 0.0 # rekyl: avtar efter ett skott
var look_target = null # Vector3 eller null
var _rest := {}
var _torso := Vector3.ONE
var _hips := Vector3.ONE
var _arms := Vector3.ONE
var _legs := Vector3.ONE


func build(style: Object, p: Dictionary) -> void:
	var outfit := String(p.get("outfit", "hunter"))
	var urban := outfit == "urban"
	var female := String(p.get("body", "")) == "female"
	var child := bool(p.get("child", false))
	var jacket := bool(p.get("jacket", false))
	var hairstyle := String(p.get("hair", "none"))
	if female:
		_torso = Vector3(0.82, 0.91, 1.06)
		_hips = Vector3(1.05, 0.95, 1.08)
		_arms = Vector3(0.85, 0.93, 0.85)
		_legs = Vector3(0.92, 0.92, 0.92)
	if child:
		_torso *= Vector3(0.88, 0.95, 0.86)
		_hips *= Vector3(0.81, 0.93, 0.86)
		_arms *= Vector3(0.84, 0.87, 0.84)
		_legs *= Vector3(0.83, 0.94, 0.83)
	carry = String(p.get("carry", "back"))
	var shirt := _mat(style, "urban_camo", _urban_texture, 2.0) if urban else _mat(style, "plaid", _plaid_texture, 3.0)
	var jeans := _flat(style, "bluegrey_trousers", Color(0.5, 0.57, 0.62), 0.95) if urban else _mat(style, "denim", _denim_texture, 2.0)
	var skin := _flat(style, "skin", SKIN, 0.7)
	if p.has("skin_color"):
		skin = _flat(style, "skin:" + str(p["skin_color"]), _col(p["skin_color"]), 0.75)
	if p.has("shirt_color"):
		shirt = _flat(style, "shirt:" + str(p["shirt_color"]), _col(p["shirt_color"]), 0.9)
	if p.has("trouser_color"):
		jeans = _flat(style, "trousers:" + str(p["trouser_color"]), _col(p["trouser_color"]), 0.9)
	var boot := _flat(style, "tan_boot", Color(0.5, 0.4, 0.28), 0.7) if urban else _flat(style, "boot", BOOT, 0.6)
	var hat := _flat(style, "hat:" + String(p.get("hat", "orange_beanie")), HATS.get(p.get("hat", "orange_beanie"), HATS["orange_beanie"]), 0.95)
	var dark := _flat(style, "gunmetal", Color(0.08, 0.08, 0.09), 0.35, 0.7)
	var wood := _flat(style, "gunwood", Color(0.35, 0.18, 0.08), 0.45)
	var strap := _flat(style, "strap", Color(0.12, 0.08, 0.05), 0.8)
	var pelvis := _joint("pelvis", self, Vector3(0, 0.98 * _legs.y, 0))
	var chest := _joint("chest", pelvis, Vector3(0, 0.12 * _hips.y, 0))
	var neck := _joint("neck", chest, Vector3(0, 0.5 * _torso.y, 0))
	var head := _joint("head", neck, Vector3(0, 0.08 * _torso.y, 0))
	head.scale = Vector3.ONE * (1.12 if child else (0.96 if female else 1.0))
	_part(pelvis, _box(Vector3(0.34, 0.2, 0.21)), jeans, Vector3(0, 0.02, 0))
	_part(chest, _capsule(0.19, 0.56), shirt, Vector3(0, 0.27, 0), Vector3(1.0, 1.0, 0.62))
	if outfit == "coat" or outfit == "jacket" or jacket:
		# Jackans fåll följer höften och dragkedjan följer bröstet.
		var long_coat := outfit == "coat"
		var hem := _part(pelvis, _cyl(0.184, 0.26 if long_coat else 0.16),
			shirt, Vector3(0, 0.0 if long_coat else 0.04, 0), Vector3(1, 1, 0.70))
		hem.name = "coat_hem"
		_part(chest, _box(Vector3(0.015, 0.36, 0.014)), strap, Vector3(0, 0.25, 0.115))
	else:
		_part(chest, _box(Vector3(0.36, 0.05, 0.22)), strap, Vector3(0, 0.0, 0))
	_part(neck, _capsule(0.05, 0.12), skin, Vector3(0, 0.02, 0))
	_part(head, _sphere(0.105, 0.13), skin, Vector3(0, 0.1, 0.0))
	_part(head, _box(Vector3(0.03, 0.045, 0.04)), skin, Vector3(0, 0.08, 0.105))
	var eye := _flat(style, "eye", Color(0.06, 0.05, 0.05), 0.4)
	var beard := _flat(style, "beard", Color(0.32, 0.22, 0.14), 0.95)
	if p.has("eye_color"):
		eye = _flat(style, "eye:" + str(p["eye_color"]), _col(p["eye_color"]), 0.3)
	var has_beard := bool(p.get("beard", not female and not child))
	var brow := beard if has_beard else skin
	if not has_beard and (female or child):
		brow = _flat(style, "brow", Color(0.31, 0.23, 0.20), 0.95)
	for ex in [-0.036, 0.036]:
		_part(head, _sphere(0.013, 0.013), eye, Vector3(ex, 0.115, 0.093))
		_part(head, _box(Vector3(0.035, 0.008, 0.01)), brow, Vector3(ex, 0.137, 0.097))
	if has_beard or not (female or child):
		var jaw := beard if has_beard else skin
		_part(head, _box(Vector3(0.13, 0.07, 0.08)), jaw, Vector3(0, 0.035, 0.065))
		_part(head, _box(Vector3(0.06, 0.012, 0.01)), jaw, Vector3(0, 0.067, 0.107))
	else:
		_part(head, _sphere(0.028, 0.005), brow, Vector3(0, 0.06, 0.100), Vector3(1, 1, 0.16))
	if hairstyle in ["ponytail", "bun", "long"]:
		var color: Variant = p.get("hair_color", [0.26, 0.17, 0.11])
		_build_hair(head, hairstyle, _flat(style, "hair:" + str(color), _col(color), 0.88), strap)
	if String(p.get("hat", "")) == "helmet":
		_part(head, _sphere(0.135, 0.1), hat, Vector3(0, 0.15, -0.01), Vector3(1.0, 1.0, 1.08))
		_part(head, _cyl(0.142, 0.03), hat, Vector3(0, 0.12, -0.012), Vector3(1.0, 1.0, 1.08))
	elif String(p.get("hat", "")) == "none":
		pass
	else:
		_part(head, _sphere(0.112, 0.08), hat, Vector3(0, 0.16, -0.005), Vector3(1.0, 1.0, 1.0))
		_part(head, _cyl(0.113, 0.05), hat, Vector3(0, 0.14, -0.005))
	var reflective: Material
	if jacket:
		reflective = _flat(style, "jacket_reflective", Color(0.72, 0.76, 0.77), 0.32, 0.25)
		_part(chest, _cyl(0.194, 0.035), reflective, Vector3(0, 0.23, 0), Vector3(1, 1, 0.64)).name = "jacket_band"
		_part(chest, _cyl(0.194, 0.026), reflective, Vector3(0, 0.30, 0), Vector3(1, 1, 0.64))
	_shape_parts(pelvis, _hips)
	_shape_parts(chest, _torso)
	_shape_parts(neck, Vector3(_torso.x, _torso.y, _torso.x))
	for s in [-1.0, 1.0]:
		var nm := "l" if s > 0 else "r"
		var sh := _joint(nm + "_shoulder", chest, Vector3(s * 0.205, 0.44, 0) * _torso)
		_part(sh, _capsule(0.055, 0.32), shirt, Vector3(0, -0.14, 0))
		var el := _joint(nm + "_elbow", sh, Vector3(0, -0.29 * _arms.y, 0))
		_part(el, _capsule(0.047, 0.29), shirt, Vector3(0, -0.13, 0))
		if jacket:
			_part(sh, _cyl(0.057, 0.035), reflective, Vector3(0, -0.17, 0))
			_part(el, _cyl(0.049, 0.035), reflective, Vector3(0, -0.16, 0))
		var hand := _joint(nm + "_hand", el, Vector3(0, -0.27 * _arms.y, 0))
		_part(hand, _sphere(0.045, 0.1), skin, Vector3(0, -0.04, 0), Vector3(0.8, 1.0, 0.55))
		var hip := _joint(nm + "_hip", pelvis, Vector3(s * 0.1 * _hips.x, -0.04 * _legs.y, 0))
		_part(hip, _capsule(0.078, 0.47), jeans, Vector3(0, -0.21, 0))
		var knee := _joint(nm + "_knee", hip, Vector3(0, -0.44 * _legs.y, 0))
		_part(knee, _capsule(0.062, 0.46), jeans, Vector3(0, -0.21, 0))
		var ankle := _joint(nm + "_ankle", knee, Vector3(0, -0.43 * _legs.y, 0))
		_part(ankle, _box(Vector3(0.11, 0.1, 0.27)), boot, Vector3(0, -0.04, 0.05))
		for joint in [sh, el, hand]:
			_shape_parts(joint, _arms)
		for joint in [hip, knee, ankle]:
			_shape_parts(joint, _legs)
	# gevär på ryggen, rem över bröstet
	if p.get("rifle", true):
		var gun := _joint("rifle", chest, Vector3(0.02, 0.3, -0.16))
		gun.rotation = Vector3(0, 0, deg_to_rad(-28.0))
		if carry == "hands":
			gun.position = RIFLE_READY[0]
			gun.rotation = RIFLE_READY[1]
			var flash := _part(gun, _sphere(0.07, 0.11), _glow(style), Vector3(0, 0.72, 0))
			flash.name = "muzzle_flash"
			flash.visible = false
		_part(gun, _box(Vector3(0.045, 0.32, 0.06)), wood, Vector3(0, -0.36, 0))
		_part(gun, _box(Vector3(0.04, 0.22, 0.05)), dark, Vector3(0, -0.08, 0))
		_part(gun, _cyl(0.011, 0.62), dark, Vector3(0, 0.33, 0))
		_part(gun, _cyl(0.02, 0.26), dark, Vector3(0, 0.0, -0.045))
	if p.get("rifle", true) and carry != "hands":
		var band := _part(chest, _box(Vector3(0.05, 0.62, 0.02)), strap, Vector3(0.0, 0.25, 0.125))
		band.rotation.z = deg_to_rad(38.0)
		var band2 := _part(chest, _box(Vector3(0.05, 0.4, 0.02)), strap, Vector3(0.0, 0.3, -0.135))
		band2.rotation.z = deg_to_rad(38.0)
	for k in j:
		_rest[k] = (j[k] as Node3D).transform


func _build_hair(head: Node3D, hairstyle: String, hair: Material, tie: Material) -> void:
	# Hjässan och bakhuvudet täcks, ansiktet lämnas fritt.
	var cap := _part(head, _sphere(0.111, 0.083), hair, Vector3(0, 0.167, -0.012))
	cap.name = "hair_cap"
	_part(head, _sphere(0.105, 0.100), hair, Vector3(0, 0.112, -0.046), Vector3(1, 1, 0.72))
	match hairstyle:
		"ponytail":
			_part(head, _sphere(0.052, 0.042), tie, Vector3(0, 0.163, -0.118))
			var tail := _part(head, _sphere(0.052, 0.144), hair, Vector3(0, 0.055, -0.179))
			tail.rotation.x = 0.39
		"bun":
			_part(head, _sphere(0.067, 0.062), hair, Vector3(0, 0.172, -0.118))
		"long":
			_part(head, _sphere(0.111, 0.218), hair, Vector3(0, -0.025, -0.093), Vector3(1, 1, 0.60))
			for s in [-1.0, 1.0]:
				_part(head, _sphere(0.048, 0.178), hair, Vector3(s * 0.086, -0.016, -0.033))


func set_anim(name: String, move_speed: float = 0.0) -> void:
	anim = name
	speed = move_speed


## Ett skott: mynningsflamma en kort stund och rekyl.
func fire() -> void:
	_kick = 1.0
	var fl: Node3D = (j.get("rifle") as Node3D).get_node_or_null("muzzle_flash") if j.has("rifle") else null
	if fl != null:
		fl.visible = true
		get_tree().create_timer(0.07, false).timeout.connect(func() -> void: fl.visible = false)


## Tappar geväret (en träff i armen): det faller till marken bredvid och ligger kvar i världen.
func drop_weapon() -> void:
	if not j.has("rifle") or get_parent() == null:
		return
	var gun: Node3D = j["rifle"]
	j.erase("rifle")
	_rest.erase("rifle")
	var at := gun.global_transform
	gun.get_parent().remove_child(gun)
	get_parent().add_child(gun)
	gun.global_transform = at
	var ground := global_position.y + 0.04
	var side := global_transform.basis.x * 0.25
	var tw := gun.create_tween().set_parallel(true)
	tw.tween_property(gun, "global_position", Vector3(at.origin.x + side.x, ground, at.origin.z + side.z), 0.45) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(gun, "rotation", Vector3(0.0, gun.rotation.y + 0.6, PI / 2.0), 0.45)


## Kroppen som kapslar i världens koordinater: [[a, b, radie, zon], ...], zon = head | body | arm | leg.
func hit_segments() -> Array:
	var out: Array = []
	var g := func(n: String, off: Vector3 = Vector3.ZERO) -> Vector3: return (j[n] as Node3D).global_transform * off
	var sc := global_basis.get_scale().abs()
	var world_scale := maxf(sc.x, maxf(sc.y, sc.z))
	var head_radius := 0.12 * (j["head"] as Node3D).scale.x
	var torso_radius := maxf(0.19 * _torso.x, 0.17 * _hips.x)
	out.append([g.call("head", Vector3(0, 0.06, 0)), g.call("head", Vector3(0, 0.17, 0)), head_radius * world_scale, "head"])
	out.append([g.call("pelvis"), g.call("neck", Vector3(0, -0.06 * _torso.y, 0)), torso_radius * world_scale, "body"])
	for s: String in ["l", "r"]:
		out.append([g.call(s + "_shoulder"), g.call(s + "_elbow"), 0.065 * _arms.x * world_scale, "arm"])
		out.append([g.call(s + "_elbow"), g.call(s + "_hand", Vector3(0, -0.06 * _arms.y, 0)), 0.055 * _arms.x * world_scale, "arm"])
		out.append([g.call(s + "_hip"), g.call(s + "_knee"), 0.085 * _legs.x * world_scale, "leg"])
		out.append([g.call(s + "_knee"), g.call(s + "_ankle"), 0.07 * _legs.x * world_scale, "leg"])
	return out


func look_at_point(p: Vector3) -> void:
	look_target = p


func clear_look() -> void:
	look_target = null


func _process(delta: float) -> void:
	t += delta
	var k := 1.0 - exp(-6.0 * delta)
	for a in w:
		w[a] = lerpf(w[a], 1.0 if anim == a else 0.0, k)
	phase += delta * TAU * maxf(speed, 0.6) / 1.35
	for n in j:
		(j[n] as Node3D).transform = _rest[n]
	var ww: float = w["walk"]
	var sp := sin(phase)
	var cp := cos(phase)
	# ben
	_rx("l_hip", -0.42 * sp * ww)
	_rx("r_hip", 0.42 * sp * ww)
	_rx("l_knee", (0.65 * maxf(0.0, cp)) * ww + 0.04)
	_rx("r_knee", (0.65 * maxf(0.0, -cp)) * ww + 0.04)
	_rx("l_ankle", -0.15 * sp * ww)
	_rx("r_ankle", 0.15 * sp * ww)
	# huka: lår framåt, smalben bakåt, fötterna plana, höften ned och bålen framåt
	var cover: float = w["cower"]
	var cw := maxf(w["crouch"], cover)
	if cw > 0.01:
		var a := CROUCH_THIGH * cw
		var thigh := absf((j["l_knee"] as Node3D).position.y)
		var shin := absf((j["l_ankle"] as Node3D).position.y)
		var phi := asin(clampf(thigh * sin(a) / maxf(shin, 0.01), -1.0, 1.0))
		for s: String in ["l", "r"]:
			_rx(s + "_hip", -a)
			_rx(s + "_knee", a + phi - 0.04 * cw) # gångens jämna knäböj (0,04) tas bort i huk
			_rx(s + "_ankle", -phi)
		(j["pelvis"] as Node3D).position.y -= (thigh + shin) - (thigh * cos(a) + shin * cos(phi))
		(j["chest"] as Node3D).rotation.x += 0.3 * cw
		(j["head"] as Node3D).rotation.x -= 0.2 * cw
	# armar (motsatt benen), lätt böjda
	if carry == "hands":
		_hold_rifle(w["aim"], delta)
	else:
		_rx("l_shoulder", 0.32 * sp * ww)
		_rx("r_shoulder", -0.32 * sp * ww)
		_rx("l_elbow", -0.25 - 0.15 * ww)
		_rx("r_elbow", -0.25 - 0.15 * ww)
		_rz("l_shoulder", 0.07)
		_rz("r_shoulder", -0.07)
	# kropp: gungning och andning
	var pel: Node3D = j["pelvis"]
	pel.position.y += absf(sp) * 0.035 * ww - 0.015 * ww
	pel.rotation.y += 0.08 * sp * ww
	(j["chest"] as Node3D).rotation.y -= 0.12 * sp * ww
	(j["chest"] as Node3D).rotation.x += 0.05 * ww + 0.015 * sin(t * 1.6)
	# vinka med höger arm
	var wv: float = w["wave"]
	if wv > 0.01:
		var rs: Node3D = j["r_shoulder"]
		rs.rotation.z = lerpf(rs.rotation.z, -2.55, wv)
		rs.rotation.x = lerpf(rs.rotation.x, -0.25, wv)
		var re: Node3D = j["r_elbow"]
		re.rotation.x = lerpf(re.rotation.x, -0.15, wv)
		re.rotation.z = lerpf(re.rotation.z, 0.35 * sin(t * 8.5), wv)
		(j["head"] as Node3D).rotation.z += 0.06 * sin(t * 4.2) * wv
	# spana: vrid huvudet
	var lw: float = w["look"]
	(j["head"] as Node3D).rotation.y += 0.75 * sin(t * 0.8) * lw
	(j["chest"] as Node3D).rotation.y += 0.2 * sin(t * 0.8) * lw
	# titta mot en punkt (spelaren)
	if look_target != null:
		var lp: Vector3 = to_local(look_target)
		var yaw := clampf(atan2(lp.x, lp.z), -1.1, 1.1) * (1.0 - cover)
		(j["head"] as Node3D).rotation.y += yaw * 0.8
		(j["chest"] as Node3D).rotation.y += yaw * 0.2
	if cover > 0.01:
		_cover_head(cover)
	var point: float = w["point"]
	if point > 0.01 and look_target != null:
		_arm_towards(j["r_shoulder"], look_target, point)
		var elbow: Node3D = j["r_elbow"]
		elbow.quaternion = elbow.quaternion.slerp(Quaternion.IDENTITY, point)


func _cover_head(weight: float) -> void:
	var head: Node3D = j["head"]
	head.rotation.x += 0.50 * weight
	for s in [-1.0, 1.0]:
		var side := "l" if s > 0 else "r"
		var shoulder: Node3D = j[side + "_shoulder"]
		var elbow: Node3D = j[side + "_elbow"]
		# Lyft armbågen framför huvudet och vik in handen över hjässan.
		var elbow_dir := Vector3(s * 0.12, 0.78, 0.60).normalized()
		shoulder.quaternion = shoulder.quaternion.slerp(Quaternion(Vector3.DOWN, elbow_dir), weight)
		_arm_towards(elbow, head.to_global(Vector3(s * 0.074, 0.266, -0.02)), weight)


func _arm_towards(joint: Node3D, target: Vector3, weight: float) -> void:
	var parent := joint.get_parent_node_3d()
	var direction := parent.to_local(target) - joint.position
	if direction.length_squared() > 0.000001:
		joint.quaternion = joint.quaternion.slerp(Quaternion(Vector3.DOWN, direction.normalized()), weight)


## Geväret i händerna: lågt beredskapsläge (a = 0) till mot axeln (a = 1), armarna följer; rekylen knuffar bakåt.
func _hold_rifle(a: float, delta: float) -> void:
	_kick = move_toward(_kick, 0.0, delta * 6.0)
	if j.has("rifle"):
		var gun: Node3D = j["rifle"]
		gun.position = (RIFLE_READY[0] as Vector3).lerp(RIFLE_AIM[0], a) + Vector3(0, 0.01, -0.05) * _kick
		gun.rotation = (RIFLE_READY[1] as Vector3).lerp(RIFLE_AIM[1], a) + Vector3(-0.12, 0, 0) * _kick
	# höger hand vid avtryckaren, vänster under pipan
	_rx("r_shoulder", lerpf(-0.45, -1.2, a) + 0.1 * _kick)
	_rz("r_shoulder", lerpf(0.25, 0.32, a))
	_rx("r_elbow", lerpf(-1.25, -1.15, a))
	_rx("l_shoulder", lerpf(-0.75, -1.38, a))
	_rz("l_shoulder", lerpf(-0.5, -0.62, a))
	_rx("l_elbow", lerpf(-0.95, -0.35, a))
	(j["head"] as Node3D).rotation.x += 0.14 * a
	(j["head"] as Node3D).rotation.z += -0.1 * a
	(j["chest"] as Node3D).rotation.x += 0.08 * a - 0.04 * _kick


func _rx(n: String, a: float) -> void:
	(j[n] as Node3D).rotation.x += a


func _rz(n: String, a: float) -> void:
	(j[n] as Node3D).rotation.z += a


func _joint(n: String, parent: Node3D, at: Vector3) -> Node3D:
	var nd := Node3D.new()
	nd.name = n
	nd.position = at
	parent.add_child(nd)
	j[n] = nd
	return nd


func _part(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.scale = sc
	parent.add_child(mi)
	return mi


## Anpassa mesharna utan att skala de underliggande lederna.
static func _shape_parts(parent: Node3D, shape: Vector3) -> void:
	if shape == Vector3.ONE:
		return
	for part in parent.get_children():
		if part is MeshInstance3D:
			part.position *= shape
			part.scale *= shape


static func _col(v: Variant) -> Color:
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return Color.from_string(str(v), Color(0.5, 0.5, 0.5))


static func _capsule(r: float, h: float) -> Mesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 4
	return m


static func _sphere(r: float, h: float) -> Mesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = h * 2.0
	m.radial_segments = 14
	m.rings = 8
	return m


static func _box(s: Vector3) -> Mesh:
	var m := BoxMesh.new()
	m.size = s
	return m


static func _cyl(r: float, h: float) -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 10
	return m


static func _flat(style: Object, key: String, c: Color, rough: float, metal: float = 0.0) -> Material:
	return style.cached("hunter_" + key, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		return m)


static func _glow(style: Object) -> Material:
	return style.cached("hunter_muzzle_flash", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.85, 0.5)
		return m)


static func _mat(style: Object, key: String, tex_fn: Callable, uv: float) -> Material:
	return style.cached("hunter_" + key, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_texture = style.texture(key, tex_fn)
		m.uv1_scale = Vector3(uv, uv, uv)
		m.roughness = 0.9
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return m)


## Rödrutig flanell (buffalo check) med tunna ljusare linjer.
static func _plaid_texture() -> Texture2D:
	var n := 64
	var img := Geo.image(n, Color(0, 0, 0))
	var red := Color(0.62, 0.07, 0.05)
	var dred := Color(0.30, 0.03, 0.03)
	var blk := Color(0.05, 0.04, 0.04)
	for x in n:
		for y in n:
			var a := (x % 32) < 16
			var b := (y % 32) < 16
			var c := red if (a and b) else (blk if (not a and not b) else dred)
			if x % 32 == 24 or y % 32 == 24:
				c = c.lerp(Color(0.8, 0.35, 0.25), 0.25)
			var nz := 0.92 + 0.08 * float((x * 7 + y * 13) % 5) / 4.0
			img.set_pixel(x, y, c * nz)
	return Geo.to_texture(img)


## Stadskamouflage i blågrått: syns mot ljusa fasader och är ljust nog för kulhål i kameran (färgguiden: nivå 85+).
static func _urban_texture() -> Texture2D:
	var n := 64
	var img := Geo.image(n, Color(0, 0, 0))
	var cols := [Color(0.6, 0.68, 0.74), Color(0.46, 0.56, 0.64), Color(0.66, 0.72, 0.76), Color(0.5, 0.6, 0.62)]
	for x in n:
		for y in n:
			var v := sin(float(x) * 0.31 + sin(float(y) * 0.23) * 2.0) + sin(float(y) * 0.27 + sin(float(x) * 0.19) * 2.3)
			var v2 := sin(float(x) * 0.53 - float(y) * 0.41) * 0.6
			var k := clampi(int(floor((v + v2 + 2.6) / 5.2 * 4.0)), 0, 3)
			img.set_pixel(x, y, (cols[k] as Color) * (0.96 + 0.04 * float((x * 5 + y * 3) % 3) / 2.0))
	return Geo.to_texture(img)


static func _denim_texture() -> Texture2D:
	var n := 64
	var img := Geo.image(n, Color(0, 0, 0))
	var r := Geo.stream(0xDE41)
	for x in n:
		for y in n:
			var tw := 0.85 + 0.15 * float((x + y) % 4 < 2)
			var c := Color(0.16, 0.24, 0.42) * tw * r.rng(0.92, 1.06)
			img.set_pixel(x, y, c)
	return Geo.to_texture(img)
