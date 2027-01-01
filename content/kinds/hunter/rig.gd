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


## Formerna (1/1: "de ser ut som playmobilgubbar"): varje kroppsdel är en mjuk yta byggd av ringar längs leden
## (loft) i stället för kapslar och lådor. Ring: [y, halvbredd x, framkant z, bakkant z (negativ), exponent]
## (superellips: 2 = ellips, större = fyrkantigare). Lederna, deras lägen och namn är desamma som förut.
const HEAD := [[-0.032, 0.014, 0.072, 0.050, 2.0], [-0.024, 0.036, 0.086, 0.020, 2.2], [-0.010, 0.052, 0.093, -0.018, 2.3],
	[0.010, 0.062, 0.097, -0.050, 2.3], [0.035, 0.069, 0.099, -0.075, 2.2], [0.065, 0.074, 0.099, -0.093, 2.1],
	[0.095, 0.077, 0.097, -0.103, 2.1], [0.125, 0.078, 0.095, -0.107, 2.1], [0.155, 0.079, 0.094, -0.107, 2.1],
	[0.185, 0.074, 0.083, -0.100, 2.1], [0.208, 0.062, 0.064, -0.084, 2.0], [0.226, 0.042, 0.038, -0.058, 2.0],
	[0.236, 0.016, 0.012, -0.026, 2.0], [0.239, 0.002, 0.0, -0.004, 2.0]]
const NECK := [[-0.06, 0.058, 0.05, -0.06, 2.0], [0.0, 0.048, 0.042, -0.05, 2.0], [0.06, 0.046, 0.04, -0.048, 2.0],
	[0.115, 0.045, 0.035, -0.05, 2.0], [0.13, 0.03, 0.02, -0.035, 2.0]]
const TORSO_M := [[-0.08, 0.15, 0.092, -0.086, 2.3], [0.04, 0.148, 0.098, -0.086, 2.3], [0.15, 0.155, 0.105, -0.09, 2.3],
	[0.25, 0.166, 0.114, -0.096, 2.3], [0.33, 0.176, 0.117, -0.1, 2.4], [0.40, 0.192, 0.104, -0.1, 2.6],
	[0.45, 0.208, 0.08, -0.085, 2.7], [0.475, 0.168, 0.064, -0.07, 2.4], [0.5, 0.075, 0.042, -0.052, 2.0], [0.512, 0.01, 0.0, -0.01, 2.0]]
const TORSO_F := [[-0.08, 0.178, 0.086, -0.088, 2.3], [0.04, 0.152, 0.078, -0.08, 2.3], [0.12, 0.158, 0.084, -0.085, 2.3],
	[0.22, 0.172, 0.1, -0.09, 2.3], [0.28, 0.178, 0.122, -0.092, 2.2], [0.33, 0.182, 0.12, -0.095, 2.3],
	[0.38, 0.192, 0.1, -0.095, 2.5], [0.43, 0.218, 0.078, -0.082, 2.7], [0.465, 0.176, 0.062, -0.066, 2.4],
	[0.495, 0.08, 0.042, -0.052, 2.0], [0.508, 0.01, 0.0, -0.01, 2.0]]
const PELVIS := [[-0.15, 0.02, 0.02, -0.03, 2.0], [-0.13, 0.1, 0.06, -0.075, 2.2], [-0.09, 0.15, 0.08, -0.097, 2.4],
	[-0.03, 0.168, 0.09, -0.107, 2.4], [0.04, 0.163, 0.092, -0.096, 2.3], [0.11, 0.152, 0.092, -0.086, 2.2], [0.14, 0.12, 0.07, -0.07, 2.0]]
const JACKET_HEM := [[-0.085, 0.172, 0.1, -0.108, 2.4], [0.0, 0.17, 0.098, -0.106, 2.4], [0.1, 0.16, 0.098, -0.094, 2.3],
	[0.15, 0.125, 0.082, -0.078, 2.3]]
const COAT_HEM := [[-0.34, 0.2, 0.13, -0.135, 2.3], [-0.15, 0.186, 0.112, -0.122, 2.4], [0.0, 0.172, 0.1, -0.108, 2.4],
	[0.1, 0.16, 0.098, -0.094, 2.3], [0.15, 0.125, 0.082, -0.078, 2.3]]
const COLLAR := [[-0.05, 0.08, 0.072, -0.074, 2.0], [-0.01, 0.066, 0.06, -0.066, 2.0], [0.035, 0.061, 0.055, -0.063, 2.0]]
const UPPER_ARM := [[0.014, 0.01, 0.01, -0.01, 2.0], [0.006, 0.034, 0.036, -0.036, 2.0], [-0.02, 0.048, 0.05, -0.05, 2.0],
	[-0.05, 0.054, 0.052, -0.052, 2.0], [-0.16, 0.048, 0.047, -0.046, 2.0], [-0.26, 0.042, 0.042, -0.04, 2.0],
	[-0.31, 0.03, 0.03, -0.03, 2.0], [-0.325, 0.008, 0.008, -0.008, 2.0]]
const FOREARM := [[0.03, 0.02, 0.02, -0.02, 2.0], [0.015, 0.04, 0.04, -0.04, 2.0], [-0.03, 0.045, 0.043, -0.043, 2.0],
	[-0.09, 0.044, 0.04, -0.04, 2.0], [-0.2, 0.033, 0.03, -0.03, 2.0], [-0.262, 0.026, 0.022, -0.022, 2.0],
	[-0.28, 0.018, 0.015, -0.015, 2.0], [-0.288, 0.004, 0.004, -0.004, 2.0]]
## Handflatan: bred längs z (handen hänger med handflatan mot låret), tunn längs x.
const PALM := [[0.012, 0.012, 0.016, -0.016, 2.0], [0.0, 0.018, 0.024, -0.022, 2.0], [-0.025, 0.02, 0.032, -0.03, 2.4],
	[-0.06, 0.019, 0.039, -0.036, 2.6], [-0.084, 0.016, 0.039, -0.035, 2.6], [-0.094, 0.006, 0.02, -0.02, 2.0]]
const THIGH := [[0.06, 0.03, 0.03, -0.03, 2.0], [0.04, 0.066, 0.07, -0.074, 2.0], [-0.03, 0.078, 0.082, -0.086, 2.0],
	[-0.12, 0.078, 0.08, -0.08, 2.0], [-0.25, 0.07, 0.07, -0.066, 2.0], [-0.38, 0.058, 0.058, -0.055, 2.0],
	[-0.45, 0.054, 0.056, -0.052, 2.0], [-0.49, 0.03, 0.03, -0.03, 2.0], [-0.5, 0.005, 0.005, -0.005, 2.0]]
const SHIN := [[0.03, 0.03, 0.03, -0.03, 2.0], [0.015, 0.052, 0.054, -0.05, 2.0], [-0.04, 0.054, 0.05, -0.06, 2.0],
	[-0.11, 0.054, 0.048, -0.064, 2.0], [-0.2, 0.048, 0.044, -0.054, 2.0], [-0.32, 0.041, 0.041, -0.043, 2.0],
	[-0.41, 0.04, 0.042, -0.042, 2.0], [-0.44, 0.026, 0.026, -0.026, 2.0], [-0.45, 0.004, 0.004, -0.004, 2.0]]
## Skon: stationer längs z [z, halvbredd, ovankant y, underkant y].
const SHOE := [[-0.078, 0.018, -0.035, -0.088], [-0.066, 0.036, -0.0, -0.092], [-0.03, 0.042, 0.025, -0.092],
	[0.02, 0.044, -0.01, -0.092], [0.08, 0.047, -0.042, -0.092], [0.135, 0.045, -0.056, -0.092],
	[0.172, 0.034, -0.064, -0.09], [0.19, 0.012, -0.074, -0.086]]
const NOSE := [[0.124, 0.006, 0.093, 0.08, 2.0], [0.106, 0.0085, 0.102, 0.082, 2.0], [0.085, 0.0105, 0.111, 0.083, 2.0],
	[0.068, 0.0135, 0.118, 0.084, 2.0], [0.058, 0.0165, 0.116, 0.085, 2.2], [0.05, 0.014, 0.107, 0.086, 2.0],
	[0.046, 0.005, 0.099, 0.088, 2.0]]
const LONG_HAIR := [[-0.16, 0.07, -0.05, -0.128, 2.0], [-0.1, 0.085, -0.01, -0.132, 2.0], [-0.03, 0.09, 0.02, -0.13, 2.0],
	[0.04, 0.092, 0.04, -0.128, 2.0], [0.12, 0.092, 0.06, -0.128, 2.0]]

static var _meshes := {}
static var _mesh_lock := Mutex.new()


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
		# ett nioårigt barn: smalare, kortare armar och ben, större huvud i förhållande till kroppen
		_torso *= Vector3(0.88, 0.95, 0.86)
		_hips *= Vector3(0.81, 0.93, 0.86)
		_arms *= Vector3(0.84, 0.86, 0.84)
		_legs *= Vector3(0.83, 0.91, 0.83)
	carry = String(p.get("carry", "back"))
	var shirt := _mat(style, "urban_camo", _urban_texture, 2.0) if urban else _mat(style, "plaid", _plaid_texture, 3.0)
	var jeans := _vc(style, "bluegrey_trousers", Color(0.5, 0.57, 0.62), 0.95) if urban else _mat(style, "denim", _denim_texture, 2.0)
	var skin_c := SKIN
	if p.has("skin_color"):
		skin_c = _col(p["skin_color"])
	var skin := _skin(style, skin_c)
	var coated := outfit == "coat" or outfit == "jacket" or jacket
	if p.has("shirt_color"):
		# jackor och rockar är lite blanka (nylon, ylle), skjortor matta
		shirt = _vc(style, "shirt:" + str(p["shirt_color"]) + (":j" if coated else ""), _col(p["shirt_color"]), 0.72 if coated else 0.9)
	if p.has("trouser_color"):
		jeans = _vc(style, "trousers:" + str(p["trouser_color"]), _col(p["trouser_color"]), 0.9)
	var boot := _vc(style, "tan_boot", Color(0.5, 0.4, 0.28), 0.7) if urban else _vc(style, "boot", BOOT, 0.55)
	var sole := _vc(style, "sole", Color(0.07, 0.065, 0.06), 0.85)
	var hat := _vc(style, "hat:" + String(p.get("hat", "orange_beanie")), HATS.get(p.get("hat", "orange_beanie"), HATS["orange_beanie"]), 0.95)
	var dark := _flat(style, "gunmetal", Color(0.08, 0.08, 0.09), 0.35, 0.7)
	var wood := _flat(style, "gunwood", Color(0.35, 0.18, 0.08), 0.45)
	var strap := _flat(style, "strap", Color(0.12, 0.08, 0.05), 0.8)
	var pelvis := _joint("pelvis", self, Vector3(0, 0.98 * _legs.y, 0))
	var chest := _joint("chest", pelvis, Vector3(0, 0.12 * _hips.y, 0))
	var neck := _joint("neck", chest, Vector3(0, 0.5 * _torso.y, 0))
	var head := _joint("head", neck, Vector3(0, 0.08 * _torso.y, 0))
	head.scale = Vector3.ONE * (1.2 if child else (0.96 if female else 1.0))
	var torso_rings: Array = TORSO_F if female else TORSO_M
	_part(pelvis, _cm("pelvis", func() -> Mesh: return _loft(PELVIS, 26, {"step": 0.018})), jeans, Vector3.ZERO)
	_part(chest, _cm("torso:%s" % female, func() -> Mesh: return _loft(torso_rings, 30, {"step": 0.018, "col": _cloth_col})),
		shirt, Vector3.ZERO)
	if coated:
		# Jackans fåll följer höften (ett eget lager utanpå byxorna), dragkedjan följer bröstet, kragen står upp.
		var long_coat := outfit == "coat"
		var hem_rings: Array = COAT_HEM if long_coat else JACKET_HEM
		var hem := _part(pelvis, _cm("hem:%s" % long_coat, func() -> Mesh:
			return _loft(hem_rings, 30, {"step": 0.03, "off": 0.008, "cap": false, "col": _cloth_col})), shirt, Vector3.ZERO)
		hem.name = "coat_hem"
		_part(pelvis, _cm("hem_zip:%s" % long_coat, func() -> Mesh:
			return _loft(hem_rings, 4, {"step": 0.03, "off": 0.0115, "cap": false, "a0": -0.028, "a1": 0.028})), strap, Vector3.ZERO)
		_part(chest, _cm("zip:%s" % female, func() -> Mesh:
			return _loft(torso_rings, 4, {"y0": -0.08, "y1": 0.47, "off": 0.0045, "cap": false, "a0": -0.03, "a1": 0.03})),
			strap, Vector3.ZERO)
		_part(neck, _cm("collar", func() -> Mesh:
			return _loft(COLLAR, 30, {"step": 0.02, "cap": false, "a0": 0.3, "a1": TAU - 0.3})), _two_sided(style, shirt), Vector3.ZERO)
		if long_coat:
			var button := _vc(style, "button", Color(0.16, 0.12, 0.09), 0.5)
			for by: float in [0.02, 0.14, 0.26]:
				_part(chest, _sphere(0.009, 0.004), button, Vector3(0.022, by, _front_z(torso_rings, by, 0.022) + 0.006))
	else:
		_part(chest, _cm("belt:%s" % female, func() -> Mesh:
			return _loft(torso_rings, 30, {"y0": -0.05, "y1": -0.01, "off": 0.006, "cap": false})), strap, Vector3.ZERO)
		_part(chest, _box(Vector3(0.045, 0.035, 0.012)), dark, Vector3(0, -0.03, _front_z(torso_rings, -0.03, 0.0) + 0.01))
	_part(neck, _cm("neck", func() -> Mesh: return _loft(NECK, 20, {"step": 0.02})), skin, Vector3.ZERO)
	_build_head(style, head, p, female, child, skin, skin_c, hat)
	var reflective: Material
	if jacket:
		reflective = _flat(style, "jacket_reflective", Color(0.72, 0.76, 0.77), 0.32, 0.25)
		_part(chest, _cm("band1:%s" % female, func() -> Mesh:
			return _loft(torso_rings, 30, {"y0": 0.212, "y1": 0.247, "off": 0.005, "cap": false})), reflective, Vector3.ZERO).name = "jacket_band"
		_part(chest, _cm("band2:%s" % female, func() -> Mesh:
			return _loft(torso_rings, 30, {"y0": 0.29, "y1": 0.316, "off": 0.005, "cap": false})), reflective, Vector3.ZERO)
	_shape_parts(pelvis, _hips)
	_shape_parts(chest, _torso)
	_shape_parts(neck, Vector3(_torso.x, _torso.y, _torso.x))
	for s in [-1.0, 1.0]:
		var nm := "l" if s > 0 else "r"
		var sh := _joint(nm + "_shoulder", chest, Vector3(s * 0.205, 0.44, 0) * _torso)
		_part(sh, _cm("upper_arm", func() -> Mesh: return _loft(UPPER_ARM, 18, {"col": _cloth_col})), shirt, Vector3.ZERO)
		var el := _joint(nm + "_elbow", sh, Vector3(0, -0.29 * _arms.y, 0))
		_part(el, _cm("forearm", func() -> Mesh: return _loft(FOREARM, 18, {"col": _cloth_col})), shirt, Vector3.ZERO)
		if coated:
			# muddar vid handlederna
			_part(el, _cm("cuff", func() -> Mesh: return _loft(FOREARM, 18, {"y0": -0.255, "y1": -0.215, "off": 0.006, "cap": false})),
				shirt, Vector3.ZERO)
		if jacket:
			_part(sh, _cm("arm_band", func() -> Mesh: return _loft(UPPER_ARM, 18, {"y0": -0.19, "y1": -0.155, "off": 0.004, "cap": false})),
				reflective, Vector3.ZERO)
			_part(el, _cm("fore_band", func() -> Mesh: return _loft(FOREARM, 18, {"y0": -0.18, "y1": -0.145, "off": 0.004, "cap": false})),
				reflective, Vector3.ZERO)
		var hand := _joint(nm + "_hand", el, Vector3(0, -0.27 * _arms.y, 0))
		_part(hand, _cm("hand:%s" % s, func() -> Mesh: return _hand_mesh(s)), skin, Vector3.ZERO)
		var hip := _joint(nm + "_hip", pelvis, Vector3(s * 0.1 * _hips.x, -0.04 * _legs.y, 0))
		_part(hip, _cm("thigh", func() -> Mesh: return _loft(THIGH, 20, {"col": _cloth_col})), jeans, Vector3.ZERO)
		var knee := _joint(nm + "_knee", hip, Vector3(0, -0.44 * _legs.y, 0))
		_part(knee, _cm("shin", func() -> Mesh: return _loft(SHIN, 20, {"col": _cloth_col})), jeans, Vector3.ZERO)
		var ankle := _joint(nm + "_ankle", knee, Vector3(0, -0.43 * _legs.y, 0))
		_part(ankle, _cm("shoe", func() -> Mesh: return _shoe_mesh(0.0)), boot, Vector3.ZERO)
		_part(ankle, _cm("sole", func() -> Mesh: return _shoe_mesh(1.0)), sole, Vector3.ZERO)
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


## Huvudet: oval skalle med käke och haka, näsa, ögonbrynsbåge, ögonhålor med små ögon, öron och läppar.
func _build_head(style: Object, head: Node3D, p: Dictionary, female: bool, child: bool, skin: Material, skin_c: Color, hat: Material) -> void:
	var kind := "c" if child else ("f" if female else "m")
	var rings := _head_rings(kind)
	_part(head, _cm("head:" + kind, func() -> Mesh:
		return _loft(rings, 36, {"step": 0.009, "off": _face_relief, "col": _face_col})), skin, Vector3.ZERO)
	var nose_sc := Vector3(0.78, 0.66, 0.62) if child else (Vector3(1.08, 1.05, 1.08) if not female else Vector3(0.9, 0.9, 0.88))
	var nose_base := 0.067 if child else 0.06
	var nose := _part(head, _cm("nose", func() -> Mesh: return _loft(NOSE, 14, {"step": 0.006, "col": _face_col})), skin, Vector3.ZERO)
	nose.position = Vector3(0, nose_base - 0.06 * nose_sc.y, 0.086 * (1.0 - nose_sc.z))
	nose.scale = nose_sc
	for s: float in [-1.0, 1.0]:
		_part(head, _sphere(0.008, 0.007), skin, Vector3(s * 0.0125 * nose_sc.x, nose_base - 0.004 * nose_sc.y, 0.104 * nose_sc.z + 0.086 * (1.0 - nose_sc.z)),
			nose_sc)
	var eye := _vc(style, "eye", Color(0.2, 0.13, 0.08), 0.25)
	if p.has("eye_color"):
		eye = _vc(style, "eye:" + str(p["eye_color"]), _col(p["eye_color"]), 0.25)
	var white := _vc(style, "sclera", Color(0.86, 0.83, 0.79), 0.3)
	var hair_color: Variant = p.get("hair_color", [0.26, 0.17, 0.11])
	var has_beard := bool(p.get("beard", not female and not child))
	var brow := _vc(style, "brow:" + str(hair_color), _col(hair_color) * 0.75, 0.95)
	if has_beard:
		brow = _vc(style, "beard", Color(0.32, 0.22, 0.14), 0.95)
	var lash := _vc(style, "lash", Color(0.1, 0.07, 0.06), 0.9)
	var lid := _skin(style, skin_c * Color(0.86, 0.78, 0.76))
	var eye_r := 0.0128 if child else 0.0115
	var eye_y := 0.113 if child else 0.117
	for s: float in [-1.0, 1.0]:
		var ex := s * 0.032
		_part(head, _sphere(eye_r, eye_r * 0.62), white, Vector3(ex, eye_y, 0.079), Vector3(1.0, 1.0, 0.56))
		_part(head, _sphere(0.0064 if child else 0.0056, 0.0064 if child else 0.0056), eye, Vector3(ex, eye_y - 0.0005, 0.0846), Vector3(1.0, 1.0, 0.4))
		_part(head, _sphere(eye_r * 1.08, 0.0017), lash if (female or child) else lid, Vector3(ex, eye_y + 0.0076, 0.0836), Vector3(1.0, 1.0, 0.5))
		_part(head, _sphere(eye_r * 1.0, 0.0012), lid, Vector3(ex, eye_y - 0.0078, 0.0824), Vector3(1.0, 1.0, 0.45))
		var br := _part(head, _sphere(0.0175, 0.0034), brow, Vector3(s * 0.035, eye_y + 0.022, 0.0915), Vector3(1.0, 1.0, 0.32))
		br.rotation.z = s * -0.03
		br.rotation.y = s * 0.3
		var ear := _part(head, _sphere(0.02, 0.028), skin, Vector3(s * 0.078, 0.098, -0.012), Vector3(0.42, 1.0, 0.82))
		ear.rotation.y = s * 0.3
	var lip_c := skin_c.lerp(Color(0.72, 0.36, 0.36), 0.32 if female else 0.18) * 0.93
	var lips := _skin(style, lip_c)
	var mouth_y := 0.047 if child else 0.036
	_part(head, _sphere(0.021, 0.0048), lips, Vector3(0, mouth_y, 0.0965), Vector3(1.0, 1.0, 0.36))
	_part(head, _sphere(0.019, 0.0058), lips, Vector3(0, mouth_y - 0.0095, 0.0945), Vector3(1.0, 1.0, 0.42))
	_part(head, _box(Vector3(0.032, 0.0018, 0.004)), lash, Vector3(0, mouth_y - 0.0045, 0.0985))
	if has_beard:
		var beard := _vc(style, "beard", Color(0.32, 0.22, 0.14), 0.95)
		_part(head, _cm("beard:" + kind, func() -> Mesh:
			return _loft(rings, 36, {"step": 0.009, "y1": 0.1, "off": _beard_off, "cap": false, "col": _hair_col})), _two_sided(style, beard), Vector3.ZERO)
		_part(head, _sphere(0.025, 0.007), beard, Vector3(0, mouth_y + 0.009, 0.0985), Vector3(1.0, 1.0, 0.45))
	if hairstyle_of(p) in ["ponytail", "bun", "long"]:
		_build_hair(head, hairstyle_of(p), _hair_mat(style, _col(hair_color)), _flat(style, "strap", Color(0.12, 0.08, 0.05), 0.8), rings)
	var hat_kind := String(p.get("hat", ""))
	if hat_kind == "helmet":
		_part(head, _cm("helmet:" + kind, func() -> Mesh:
			return _loft(rings, 32, {"y0": 0.115, "step": 0.012, "off": 0.03, "lift": true})), hat, Vector3.ZERO)
		_part(head, _cm("helmet_rim:" + kind, func() -> Mesh:
			return _loft(rings, 32, {"y0": 0.11, "y1": 0.128, "off": 0.036, "cap": false})), _two_sided(style, hat), Vector3.ZERO)
	elif hat_kind == "none":
		pass
	else:
		_part(head, _cm("beanie:" + kind, func() -> Mesh:
			return _loft(rings, 32, {"y0": 0.13, "step": 0.012, "off": 0.013, "lift": true, "col": _knit_col})), hat, Vector3.ZERO)
		_part(head, _cm("beanie_cuff:" + kind, func() -> Mesh:
			return _loft(rings, 32, {"y0": 0.128, "y1": 0.172, "off": 0.019, "cap": false, "col": _knit_col})), _two_sided(style, hat), Vector3.ZERO)


static func hairstyle_of(p: Dictionary) -> String:
	return String(p.get("hair", "none"))


static func _head_rings(kind: String) -> Array:
	var out: Array = []
	for r: Array in HEAD:
		var q := r.duplicate()
		var y: float = q[0]
		if kind == "m" and y < 0.07:
			# bredare, fyrkantigare käke
			var k := clampf((0.07 - y) / 0.06, 0.0, 1.0)
			q[1] = float(q[1]) * (1.0 + 0.08 * k)
			q[4] = float(q[4]) + 0.3 * k
		elif kind == "f" and y < 0.07:
			q[1] = float(q[1]) * 0.97
		elif kind == "c":
			# barn: rundare kind, kortare ansikte och liten haka; skallen större i förhållande till ansiktet
			if y < 0.1:
				q[0] = 0.1 - (0.1 - y) * 0.84
				var cheek := exp(-pow((y - 0.05) / 0.04, 2.0))
				q[1] = float(q[1]) * (1.0 + 0.05 * cheek) * (0.93 if y < 0.0 else 1.0)
				q[2] = float(q[2]) * 0.98
			else:
				q[1] = float(q[1]) * 1.03
				q[3] = float(q[3]) * 1.03
		out.append(q)
	return out


## Ansiktets relief (radiellt, meter): ögonhålor, ögonbrynsbåge, kindben och haka.
static func _face_relief(pt: Vector3, a: float) -> float:
	var front := clampf(cos(a) * 2.2 - 0.4, 0.0, 1.0)
	if front <= 0.0:
		return 0.0
	var o := 0.0
	for s: float in [-1.0, 1.0]:
		o -= 0.0055 * _g2(pt.x - s * 0.032, pt.y - 0.116, 0.013)
		o += 0.0028 * _g2(pt.x - s * 0.052, pt.y - 0.086, 0.014)
	o += 0.0026 * exp(-pow((pt.y - 0.139) / 0.008, 2.0)) * clampf((0.062 - absf(pt.x)) / 0.02, 0.0, 1.0)
	o += 0.004 * _g2(pt.x, pt.y + 0.012, 0.014)
	o -= 0.002 * _g2(pt.x, pt.y - 0.02, 0.01) # under underläppen
	return o * front


static func _g2(dx: float, dy: float, sg: float) -> float:
	return exp(-(dx * dx + dy * dy) / (sg * sg))


static func _face_col(pt: Vector3, a: float) -> Color:
	var c := Color(1, 1, 1)
	var front := clampf(cos(a) * 2.0, 0.0, 1.0)
	for s: float in [-1.0, 1.0]:
		c = c.lerp(Color(1.0, 0.86, 0.84), 0.5 * front * _g2(pt.x - s * 0.046, pt.y - 0.068, 0.02))
		c *= 1.0 - 0.14 * front * _g2(pt.x - s * 0.032, pt.y - 0.118, 0.015)
	if pt.y < 0.0:
		c *= 1.0 - 0.12 * clampf(-pt.y / 0.03, 0.0, 1.0)
	return c * (0.975 + 0.05 * _hash(pt))


static func _cloth_col(pt: Vector3, a: float) -> Color:
	var v := 0.95 + 0.035 * sin(pt.y * 55.0 + sin(a * 3.0) * 2.0) * sin(a * 2.0 + pt.y * 9.0) + 0.03 * _hash(pt)
	return Color(v, v, v)


static func _knit_col(pt: Vector3, a: float) -> Color:
	var v := 0.9 + 0.1 * absf(sin(a * 24.0)) + 0.02 * _hash(pt)
	return Color(v, v, v)


static func _hair_col(pt: Vector3, a: float) -> Color:
	var v := 0.86 + 0.1 * sin(a * 31.0 + pt.y * 20.0) * sin(a * 7.0 - pt.y * 40.0) + 0.06 * _hash(pt) + 0.05 * clampf(pt.y * 6.0, -1.0, 1.0)
	return Color(v, v, v)


static func _hash(pt: Vector3) -> float:
	return fposmod(sin(pt.x * 127.1 + pt.y * 311.7 + pt.z * 74.7) * 43758.5453, 1.0)


## Hårfästet: håret ligger utanpå skallen (volym uppåt), under hårfästet går det in under huden (syns inte).
static func _hair_off(pt: Vector3, a: float) -> float:
	var af := absf(wrapf(a, -PI, PI))
	var edge: float
	if af < 1.2:
		edge = 0.178 - 0.022 * (af / 1.2) - 0.006 * _g2(af - 0.55, 0.0, 0.25)
	elif af < 1.95:
		edge = lerpf(0.152, 0.108, (af - 1.2) / 0.75)
	else:
		edge = lerpf(0.108, 0.0, clampf((af - 1.95) / 0.55, 0.0, 1.0))
	var k := smoothstep(edge - 0.007, edge + 0.006, pt.y)
	var vol := 0.008 + 0.009 * clampf((pt.y - 0.1) / 0.12, 0.0, 1.0)
	return lerpf(-0.013, vol, k)


## Skägget: käken och kinderna upp till en linje under munnen och längs kinden till polisongerna.
static func _beard_off(pt: Vector3, a: float) -> float:
	var af := absf(wrapf(a, -PI, PI))
	if af > 2.0:
		return -0.013
	var edge := 0.018 if af < 0.22 else (lerpf(0.05, 0.065, (af - 0.22) / 0.7) if af < 0.92 else 0.12)
	var k := smoothstep(edge + 0.006, edge - 0.004, pt.y) * smoothstep(2.0, 1.75, af)
	return lerpf(-0.013, 0.008, k)


func _build_hair(head: Node3D, hairstyle: String, hair: Material, tie: Material, rings: Array = HEAD) -> void:
	# Hjässan och bakhuvudet täcks, ansiktet lämnas fritt; hårfästet följer pannan och tinningarna.
	var cap := _part(head, _cm("hair_cap:%d" % rings.hash(), func() -> Mesh:
		return _loft(rings, 40, {"y0": -0.01, "step": 0.008, "off": _hair_off, "lift": true, "col": _hair_col})), hair, Vector3.ZERO)
	cap.name = "hair_cap"
	match hairstyle:
		"ponytail":
			_part(head, _sphere(0.019, 0.016), tie, Vector3(0, 0.158, -0.118), Vector3(1.0, 1.0, 0.8))
			_part(head, _cm("ponytail", func() -> Mesh:
				return _tube([Vector3(0, 0.162, -0.112), Vector3(0, 0.152, -0.142), Vector3(0, 0.11, -0.163), Vector3(0, 0.045, -0.165),
					Vector3(0, -0.025, -0.155), Vector3(0.004, -0.085, -0.142), Vector3(0.006, -0.115, -0.137)],
					[Vector2(0.018, 0.016), Vector2(0.028, 0.024), Vector2(0.034, 0.027), Vector2(0.033, 0.025), Vector2(0.027, 0.02),
					Vector2(0.015, 0.012), Vector2(0.003, 0.003)], 16, true, true, _hair_col)), hair, Vector3.ZERO)
		"bun":
			var bun := _part(head, _cm("bun", func() -> Mesh:
				return _loft([[-0.036, 0.004, 0.004, -0.004, 2.0], [-0.03, 0.03, 0.026, -0.026, 2.0], [-0.01, 0.044, 0.038, -0.038, 2.0],
					[0.012, 0.045, 0.04, -0.04, 2.0], [0.03, 0.032, 0.028, -0.028, 2.0], [0.038, 0.004, 0.004, -0.004, 2.0]],
					22, {"step": 0.006, "col": _hair_col})), hair, Vector3(0, 0.17, -0.118))
			bun.rotation.x = -1.0
			var band := _part(head, _cyl(0.034, 0.008), tie, Vector3(0, 0.152, -0.1))
			band.rotation.x = -1.0
		"long":
			_part(head, _cm("long_hair", func() -> Mesh:
				return _loft(LONG_HAIR, 30, {"step": 0.02, "cap": false, "a0": 1.2, "a1": TAU - 1.2, "col": _hair_col})),
				hair, Vector3.ZERO)
			for s: float in [-1.0, 1.0]:
				_part(head, _cm("strand:%s" % s, func() -> Mesh:
					return _tube([Vector3(s * 0.066, 0.19, 0.04), Vector3(s * 0.083, 0.13, 0.012), Vector3(s * 0.086, 0.06, -0.012),
						Vector3(s * 0.08, -0.03, -0.035), Vector3(s * 0.072, -0.11, -0.06)],
						[Vector2(0.014, 0.02), Vector2(0.016, 0.026), Vector2(0.015, 0.024), Vector2(0.012, 0.02), Vector2(0.004, 0.008)],
						12, true, true, _hair_col)), hair, Vector3.ZERO)


## Handen: handflata, fyra fingrar (lätt böjda mot handflatan) och en tumme framåt.
static func _hand_mesh(s: float) -> Mesh:
	var parts: Array = [_loft(PALM, 16, {"step": 0.008})]
	var fingers := [[0.026, 0.066], [0.009, 0.074], [-0.009, 0.069], [-0.026, 0.055]]
	for f: Array in fingers:
		var z: float = f[0]
		var ln: float = f[1]
		parts.append(_tube([Vector3(0, -0.078, z), Vector3(-s * 0.005, -0.078 - ln * 0.5, z * 1.05),
			Vector3(-s * 0.014, -0.078 - ln, z * 1.08)],
			[Vector2(0.0085, 0.0095), Vector2(0.0075, 0.0085), Vector2(0.006, 0.0068)], 8, false, true, Callable()))
	parts.append(_tube([Vector3(-s * 0.006, -0.012, 0.024), Vector3(-s * 0.012, -0.035, 0.04), Vector3(-s * 0.018, -0.058, 0.046)],
		[Vector2(0.011, 0.012), Vector2(0.009, 0.01), Vector2(0.007, 0.0075)], 8, false, true, Callable()))
	return _merge(parts)


## Skon (som = 1: sulan, lite bredare och mörk under skon).
static func _shoe_mesh(sole: float) -> Mesh:
	var rows: Array = []
	var e := 2.0 / (3.2 if sole < 0.5 else 4.0)
	var seg := 20
	for st: Array in SHOE:
		var z: float = st[0]
		var rx: float = float(st[1]) + 0.004 * sole
		var top: float = st[2] if sole < 0.5 else float(st[3]) + 0.016
		var bot: float = float(st[3]) - 0.001 * sole
		if sole > 0.5:
			z += 0.004 * signf(z)
		var cy := (top + bot) * 0.5
		var pts := PackedVector3Array()
		for k in seg:
			var a := TAU * float(k) / float(seg)
			var sn := sin(a)
			var cs := cos(a)
			var x := rx * signf(sn) * pow(absf(sn), e)
			var y := (cy + (top - cy) * pow(absf(cs), e)) if cs >= 0.0 else (cy - (cy - bot) * pow(absf(cs), e))
			pts.append(Vector3(x, y, z))
		rows.append([Vector3(0, cy, z), pts])
	var cols: Array = []
	for r: Array in rows:
		var pc := PackedColorArray()
		for pt: Vector3 in (r[1] as PackedVector3Array):
			var v := 0.9 + 0.1 * clampf((pt.y + 0.09) / 0.08, 0.0, 1.0) + 0.02 * _hash(pt)
			pc.append(Color(v, v, v))
		cols.append(pc)
	return _grid(rows, cols, true, true, true)


## Mesh-cache: samma form byggs en gång (alla figurer med samma kropp delar den).
static func _cm(key: String, fn: Callable) -> Mesh:
	_mesh_lock.lock()
	var m: Mesh = _meshes.get(key)
	_mesh_lock.unlock()
	if m == null:
		m = fn.call()
		_mesh_lock.lock()
		if _meshes.has(key):
			m = _meshes[key]
		else:
			_meshes[key] = m
		_mesh_lock.unlock()
	return m


## Ringens parametrar vid höjden y (Catmull-Rom mellan nyckelringarna, som sorteras stigande).
static func _prof(rings: Array, y: float) -> Array:
	var n := rings.size()
	if y <= float(rings[0][0]):
		return rings[0]
	if y >= float(rings[n - 1][0]):
		return rings[n - 1]
	var k := 0
	while k < n - 2 and y > float(rings[k + 1][0]):
		k += 1
	var r0: Array = rings[maxi(k - 1, 0)]
	var r1: Array = rings[k]
	var r2: Array = rings[k + 1]
	var r3: Array = rings[mini(k + 2, n - 1)]
	var t := (y - float(r1[0])) / maxf(float(r2[0]) - float(r1[0]), 0.00001)
	var out := [y]
	for i in range(1, 5):
		var v := _catmull(float(r0[i]), float(r1[i]), float(r2[i]), float(r3[i]), t)
		# ingen översving förbi grannringarna
		v = clampf(v, minf(float(r1[i]), float(r2[i])) - 0.004, maxf(float(r1[i]), float(r2[i])) + 0.004)
		out.append(v)
	out[1] = maxf(float(out[1]), 0.0005)
	out[4] = maxf(float(out[4]), 1.5)
	return out


static func _catmull(p0: float, p1: float, p2: float, p3: float, t: float) -> float:
	var t2 := t * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t2 * t)


static func _sorted(rings: Array) -> Array:
	var r := rings.duplicate()
	r.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return r


## Framkantens z vid höjden y och sidoläget x (för knappar och spännen på bålen).
static func _front_z(rings: Array, y: float, x: float) -> float:
	var pr := _prof(_sorted(rings), y)
	var s := clampf(x / float(pr[1]), -1.0, 1.0)
	return float(pr[2]) * pow(maxf(1.0 - pow(absf(s), float(pr[4])), 0.0), 1.0 / float(pr[4]))


## En mjuk yta av ringar längs y. o: step (m mellan ringarna), y0/y1 (del av profilen), off (m utåt, eller
## Callable(punkt, vinkel) -> m), lift (off lyfter också toppen), cap (slut i spetsar), a0/a1 (öppen båge; vinkel 0 =
## framåt +z, PI/2 = +x), col (Callable(punkt, vinkel) -> Color, multipliceras med materialets färg).
static func _loft(rings_in: Array, seg: int, o: Dictionary = {}) -> Mesh:
	var rings := _sorted(rings_in)
	var lo := maxf(float(rings[0][0]), float(o.get("y0", -INF)))
	var hi := minf(float(rings[rings.size() - 1][0]), float(o.get("y1", INF)))
	var step := float(o.get("step", 0.02))
	var nr := maxi(2, int(ceil((hi - lo) / step)) + 1)
	var off: Variant = o.get("off", 0.0)
	var lift := bool(o.get("lift", false))
	var a0 := float(o.get("a0", 0.0))
	var a1 := float(o.get("a1", TAU))
	var closed := not (o.has("a0") or o.has("a1"))
	var cap := bool(o.get("cap", true)) and closed
	var colfn: Callable = o.get("col", Callable())
	var npts := seg if closed else seg + 1
	var rows: Array = []
	var cols: Array = []
	for i in nr:
		var y := lerpf(lo, hi, float(i) / float(nr - 1))
		var pr := _prof(rings, y)
		var e := 2.0 / float(pr[4])
		var pts := PackedVector3Array()
		var pc := PackedColorArray()
		var cy := y
		for k in npts:
			var a := lerpf(a0, a1, float(k) / float(seg))
			var sn := sin(a)
			var cs := cos(a)
			var base := Vector3(float(pr[1]) * signf(sn) * pow(absf(sn), e), y,
				(float(pr[2]) if cs >= 0.0 else -float(pr[3])) * signf(cs) * pow(absf(cs), e))
			var d := 0.0
			if off is Callable:
				d = (off as Callable).call(base, a)
			else:
				d = float(off)
			var pt := base + Vector3(sn, 0.0, cs) * d
			if lift:
				pt.y += d * clampf((y - 0.15) / 0.089, 0.0, 1.0)
			if k == 0:
				cy = pt.y
			pts.append(pt)
			pc.append((colfn.call(base, a) as Color) if colfn.is_valid() else Color(1, 1, 1) * (0.975 + 0.05 * _hash(base)))
		rows.append([Vector3(0, cy, (float(pr[2]) + float(pr[3])) * 0.5), pts])
		cols.append(pc)
	return _grid(rows, cols, closed, cap, cap)


## Ett rör längs en mjuk kurva genom pts, radierna (Vector2: bredd, djup) längs kurvan.
static func _tube(pts_in: Array, radii_in: Array, seg: int, cap0: bool, cap1: bool, colfn: Callable) -> Mesh:
	var pts: Array = []
	var radii: Array = []
	var sub := 3
	for i in pts_in.size() - 1:
		var p0: Vector3 = pts_in[maxi(i - 1, 0)]
		var p1: Vector3 = pts_in[i]
		var p2: Vector3 = pts_in[i + 1]
		var p3: Vector3 = pts_in[mini(i + 2, pts_in.size() - 1)]
		for k in sub:
			var t := float(k) / float(sub)
			pts.append(Vector3(_catmull(p0.x, p1.x, p2.x, p3.x, t), _catmull(p0.y, p1.y, p2.y, p3.y, t), _catmull(p0.z, p1.z, p2.z, p3.z, t)))
			radii.append((radii_in[i] as Vector2).lerp(radii_in[i + 1], t))
	pts.append(pts_in[-1])
	radii.append(radii_in[-1])
	var rows: Array = []
	var cols: Array = []
	var nrm := Vector3.ZERO
	for i in pts.size():
		var tg: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		if i == 0:
			nrm = Vector3.RIGHT if absf(tg.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
		nrm = (nrm - tg * nrm.dot(tg)).normalized()
		var bn := tg.cross(nrm)
		var r: Vector2 = radii[i]
		var ring := PackedVector3Array()
		var pc := PackedColorArray()
		for k in seg:
			var a := TAU * float(k) / float(seg)
			var pt: Vector3 = (pts[i] as Vector3) + nrm * r.x * cos(a) + bn * r.y * sin(a)
			ring.append(pt)
			pc.append((colfn.call(pt, a) as Color) if colfn.is_valid() else Color(1, 1, 1) * (0.975 + 0.05 * _hash(pt)))
		rows.append([pts[i], ring])
		cols.append(pc)
	return _grid(rows, cols, true, cap0, cap1)


## Rutnät av ringar -> mesh med mjuka normaler (ur grannpunkterna), UV (varv, längd) och vertexfärger.
static func _grid(rows: Array, cols: Array, closed: bool, cap0: bool, cap1: bool) -> ArrayMesh:
	var nr := rows.size()
	var m := (rows[0][1] as PackedVector3Array).size()
	var mm := m + 1 if closed else m
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var vacc := 0.0
	for i in nr:
		var row: PackedVector3Array = rows[i][1]
		var ctr: Vector3 = rows[i][0]
		var up: PackedVector3Array = rows[mini(i + 1, nr - 1)][1]
		var dn: PackedVector3Array = rows[maxi(i - 1, 0)][1]
		if i > 0:
			vacc += ctr.distance_to(rows[i - 1][0])
		for jj in mm:
			var jq := jj % m
			var jp := (jq + 1) % m if closed else mini(jq + 1, m - 1)
			var jm := (jq - 1 + m) % m if closed else maxi(jq - 1, 0)
			var tu := row[jp] - row[jm]
			var tv := up[jq] - dn[jq]
			var n := tu.cross(tv)
			if n.length_squared() < 1e-14:
				n = row[jq] - ctr
			n = n.normalized()
			if n.dot(row[jq] - ctr) < 0.0:
				n = -n
			verts.append(row[jq])
			norms.append(n)
			colors.append((cols[i] as PackedColorArray)[jq])
			uvs.append(Vector2(float(jj) / float(m), vacc * 4.0))
	for i in nr - 1:
		for jj in mm - 1:
			var a := i * mm + jj
			var b := a + 1
			var c := a + mm
			var d := c + 1
			_tri(idx, verts, norms, a, c, b)
			_tri(idx, verts, norms, b, c, d)
	for end in 2:
		if (end == 0 and not cap0) or (end == 1 and not cap1):
			continue
		var ri := 0 if end == 0 else nr - 1
		var ctr: Vector3 = rows[ri][0]
		var other: Vector3 = rows[1 if end == 0 else nr - 2][0]
		var pole := verts.size()
		verts.append(ctr)
		norms.append((ctr - other).normalized())
		colors.append((cols[ri] as PackedColorArray)[0])
		uvs.append(Vector2(0.5, 0.0 if end == 0 else vacc * 4.0))
		for jj in mm - 1:
			_tri(idx, verts, norms, pole, ri * mm + jj, ri * mm + jj + 1)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## Triangel med framsidan utåt (Godot: medurs sett framifrån), efter normalerna.
static func _tri(idx: PackedInt32Array, v: PackedVector3Array, n: PackedVector3Array, a: int, b: int, c: int) -> void:
	var g := (v[b] - v[a]).cross(v[c] - v[a])
	if g.dot(n[a] + n[b] + n[c]) > 0.0:
		idx.append_array([a, c, b])
	else:
		idx.append_array([a, b, c])


## Flera meshar (en yta var) till en.
static func _merge(meshes: Array) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m: Mesh in meshes:
		st.append_from(m, 0, Transform3D.IDENTITY)
	return st.commit()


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
		m.vertex_color_use_as_albedo = true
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


## Tyg och annat med vertexfärger (små färgskiftningar och veck i meshen).
static func _vc(style: Object, key: String, c: Color, rough: float) -> Material:
	return style.cached("hunter_vc_" + key, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.vertex_color_use_as_albedo = true
		m.metallic_specular = 0.35
		return m)


## Hud: halvmatt med ett mjukt ljus i kanterna (som ljus genom huden), vertexfärgerna ger kinder och ögonhålor.
static func _skin(style: Object, c: Color) -> Material:
	return style.cached("hunter_skin2:" + str(c), func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.56
		m.metallic_specular = 0.4
		m.vertex_color_use_as_albedo = true
		m.rim_enabled = true
		m.rim = 0.18
		m.rim_tint = 0.7
		return m)


## Hår: lite glans, båda sidor (öppna hårsjok).
static func _hair_mat(style: Object, c: Color) -> Material:
	return style.cached("hunter_hair2:" + str(c), func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.62
		m.metallic_specular = 0.45
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)


## Samma material synligt från båda sidor (krage, fåll, mössans kant).
static func _two_sided(style: Object, base: Material) -> Material:
	return style.cached("hunter_2s:%d" % base.get_instance_id(), func() -> Material:
		var m := base.duplicate() as BaseMaterial3D
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)
