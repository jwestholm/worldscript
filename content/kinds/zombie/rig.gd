extends "res://content/kinds/hunter/rig.gd"
## Zombie: jägarens rigg (leder och kapslar) med zombiens rörelser ovanpå.
## Animationer (set_anim): idle (hopsjunken, svajar), shamble (haltar fram med armarna framåt), crawl (ligger på
## magen och drar sig fram med armarna), lie (ligger still), grab (kastar sig fram med armarna), crouch (gömd).
## stagger(): knuffas bakåt av en kroppsträff. lose_arm(sida): armen lossnar vid armbågen och faller till golvet.
## hit_segments(): som jägarens, utan en arm som lossnat.

var zanim := "idle"
var zw := {"arms": 0.0, "crawl": 0.0, "grab": 0.0, "lie": 0.0}
var _hitk := 0.0
var _lost := {}
var _sway := 0.0


func build(style: Object, p: Dictionary) -> void:
	super(style, p)
	_sway = fposmod(float(hash(str(p))) * 0.001, TAU)
	# sår: rödrosa fläckar vid sidan av bröstets mitt, ljusa nog (G >= 120, skjutbanans färgguide) för att kameran ska
	# se kulhål i dem; mörkrött mitt på bröstet tog bort hålen där skyttarna siktar (prov på banan 30/12)
	var blood := _flat(style, "zombie_wound", Color(0.8, 0.5, 0.44), 0.6)
	_part(j["chest"], _box(Vector3(0.07, 0.06, 0.02)), blood, Vector3(0.12, 0.36, 0.11))
	_part(j["chest"], _box(Vector3(0.05, 0.09, 0.02)), blood, Vector3(-0.13, 0.12, 0.105))
	_part(j["head"], _box(Vector3(0.02, 0.04, 0.05)), blood, Vector3(0.095, 0.08, 0.03))
	# ögonhålor och mun: ansiktet ska synas på avstånd (små mörka fält, huvudet är annars ljust för kameran)
	var hollow := _flat(style, "zombie_hollow", Color(0.12, 0.08, 0.07), 0.9)
	for ex: float in [-0.038, 0.038]:
		_part(j["head"], _box(Vector3(0.05, 0.035, 0.02)), hollow, Vector3(ex, 0.118, 0.088))
	_part(j["head"], _box(Vector3(0.07, 0.03, 0.02)), hollow, Vector3(0.0, 0.035, 0.095))


func set_anim(name: String, move_speed: float = 0.0) -> void:
	zanim = name
	speed = move_speed
	match name:
		"shamble":
			anim = "walk"
		"crouch":
			anim = "crouch"
		_:
			anim = "idle"


func stagger() -> void:
	_hitk = 1.0


func lose_arm(side: String) -> void:
	var el: Node3D = j.get(side + "_elbow")
	if el == null or _lost.has(side) or get_parent() == null:
		return
	_lost[side] = true
	var arm := el.duplicate() as Node3D
	get_parent().add_child(arm)
	arm.global_transform = el.global_transform
	el.visible = false
	var ground := global_position.y + 0.05
	var at := arm.global_position
	var tw := arm.create_tween().set_parallel(true)
	tw.tween_property(arm, "global_position", Vector3(at.x, ground, at.z), 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(arm, "rotation", Vector3(PI / 2.0, arm.rotation.y + 0.8, 0.3), 0.4)


func hit_segments() -> Array:
	var out: Array = []
	for seg: Array in super():
		out.append(seg)
	if _lost.is_empty():
		return out
	# jägarens ordning: huvud, kropp, sedan för l och r: överarm, underarm, lår, smalben
	var keep: Array = [out[0], out[1]]
	for si: int in 2:
		var s := "l" if si == 0 else "r"
		var base := 2 + si * 4
		keep.append(out[base])
		if not _lost.has(s):
			keep.append(out[base + 1])
		keep.append(out[base + 2])
		keep.append(out[base + 3])
	return keep


func _process(delta: float) -> void:
	super(delta)
	var k := 1.0 - exp(-5.0 * delta)
	zw["arms"] = lerpf(zw["arms"], 1.0 if zanim in ["idle", "shamble", "grab"] else 0.0, k)
	zw["crawl"] = lerpf(zw["crawl"], 1.0 if zanim in ["crawl", "lie"] else 0.0, 1.0 - exp(-7.0 * delta))
	zw["grab"] = lerpf(zw["grab"], 1.0 if zanim == "grab" else 0.0, 1.0 - exp(-9.0 * delta))
	zw["lie"] = lerpf(zw["lie"], 1.0 if zanim == "lie" else 0.0, k)
	_hitk = move_toward(_hitk, 0.0, delta * 2.2)
	var aw: float = zw["arms"]
	var cw: float = zw["crawl"]
	var gw: float = zw["grab"]
	var s := sin(phase)
	var tt := t + _sway
	# hopsjunken: bålen framåt, huvudet på sned
	(j["chest"] as Node3D).rotation.x += 0.22 * (1.0 - cw) - 0.6 * _hitk
	(j["head"] as Node3D).rotation.z += 0.25 * sin(tt * 0.7) * (1.0 - cw) + 0.18
	(j["head"] as Node3D).rotation.x += 0.15 * (1.0 - cw)
	(j["pelvis"] as Node3D).position.z -= 0.18 * _hitk
	(j["pelvis"] as Node3D).rotation.z += 0.06 * sin(tt * 1.3) * (1.0 - cw)
	# haltar: höger knä stelt
	(j["r_knee"] as Node3D).rotation.x *= 0.35
	# armarna framåt, lite isär, svajar
	for side: String in ["l", "r"]:
		var sg := 1.0 if side == "l" else -1.0
		var sh: Node3D = j[side + "_shoulder"]
		var el: Node3D = j[side + "_elbow"]
		var reach := -1.25 - 0.12 * sin(tt * 1.1 + sg) - 0.3 * gw
		sh.rotation.x = lerpf(sh.rotation.x, reach, aw)
		sh.rotation.z = lerpf(sh.rotation.z, sg * (0.12 + 0.05 * sin(tt * 0.9)), aw)
		el.rotation.x = lerpf(el.rotation.x, -0.25 + 0.15 * gw, aw)
	(j["chest"] as Node3D).rotation.x += 0.3 * gw
	(j["head"] as Node3D).rotation.x += 0.15 * gw
	# på magen: höften ned, kroppen framåt, armarna drar, huvudet upp mot skytten
	if cw > 0.01:
		var pel: Node3D = j["pelvis"]
		pel.position.y = lerpf(pel.position.y, 0.2, cw)
		pel.rotation.x = lerpf(pel.rotation.x, 1.45, cw)
		pel.rotation.y *= 1.0 - cw
		(j["chest"] as Node3D).rotation.x = lerpf((j["chest"] as Node3D).rotation.x, -0.12, cw)
		(j["head"] as Node3D).rotation.x = lerpf((j["head"] as Node3D).rotation.x, -1.1, cw)
		var still := 1.0 - float(zw["lie"])
		for side: String in ["l", "r"]:
			var sg := 1.0 if side == "l" else -1.0
			var pull := 0.45 * s * sg * still
			(j[side + "_shoulder"] as Node3D).rotation.x = lerpf((j[side + "_shoulder"] as Node3D).rotation.x, -2.55 + pull, cw)
			(j[side + "_shoulder"] as Node3D).rotation.z = lerpf((j[side + "_shoulder"] as Node3D).rotation.z, sg * 0.35, cw)
			(j[side + "_elbow"] as Node3D).rotation.x = lerpf((j[side + "_elbow"] as Node3D).rotation.x, -0.6 - 0.4 * maxf(0.0, s * sg) * still, cw)
			(j[side + "_hip"] as Node3D).rotation.x = lerpf((j[side + "_hip"] as Node3D).rotation.x, 0.08 * s * sg * still, cw)
			(j[side + "_knee"] as Node3D).rotation.x = lerpf((j[side + "_knee"] as Node3D).rotation.x, 0.25, cw)
			(j[side + "_ankle"] as Node3D).rotation.x = lerpf((j[side + "_ankle"] as Node3D).rotation.x, 0.9, cw)
