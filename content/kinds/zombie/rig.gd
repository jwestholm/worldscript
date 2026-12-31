extends "res://content/kinds/hunter/rig.gd"
## Zombie: jägarens rigg (leder och kapslar) med zombiens rörelser ovanpå.
## Animationer (set_anim): idle (hopsjunken, svajar), shamble (haltar fram med armarna framåt), crawl (ligger på
## magen och drar sig fram med armarna), lie (ligger still), grab (kastar sig fram med armarna), crouch (gömd).
## die(bakåt, snabbt): faller ihop till golvet (på rygg eller på magen) och ligger sedan helt still, plant.
## stagger(): knuffas bakåt av en kroppsträff. lose_arm(sida): armen lossnar vid armbågen och faller till golvet.
## hit_segments(): som jägarens, utan en arm som lossnat.
## Kropp: med "outfit_mesh" (overall | skjorta | randig) en riktig människokropp ur MakeHuman (CC0, ADR 0008,
## body_mesh.gd) som skinnas mot riggens leder; lederna flyttas då till kroppens mått. Utan: jägarens kapslar.

const Body := preload("res://content/kinds/zombie/body_mesh.gd")
const PARENT := {"jaw": "head", "pelvis": "", "chest": "pelvis", "neck": "chest", "head": "neck", "l_shoulder": "chest", "l_elbow": "l_shoulder",
	"l_hand": "l_elbow", "r_shoulder": "chest", "r_elbow": "r_shoulder", "r_hand": "r_elbow", "l_hip": "pelvis", "l_knee": "l_hip",
	"l_ankle": "l_knee", "r_hip": "pelvis", "r_knee": "r_hip", "r_ankle": "r_knee"}

var zanim := "idle"
var zw := {"arms": 0.0, "crawl": 0.0, "grab": 0.0, "lie": 0.0}
var _hitk := 0.0
var _lost := {}
var _sway := 0.0
var _body := {}
## Raseri 0-1 (spelet sätter 1 när zombien rusar): bålen framåt, huvudet upp mot offret, armarna högre och klösande,
## tätare ryck i huvudet. Rycken (twitch) finns alltid: snabba, korta knyckar i nacken med ojämna mellanrum.
var rage := 0.0
var _rage_w := 0.0
var _tw := Vector2.ZERO
var _tw_t := 1.0
var _tw_n := 0
var _skel: Skeleton3D = null
var _dead := -1.0       # sekunder sedan döden (-1: lever)
var _dead_dur := 0.6
var _dead_back := true
var _dead_from := {}    # lederna när den dog
var _dead_to := {}      # liggande: lederna på golvet
## Ragdoll (31/12: "de rullar genom golvet och ligger med händerna i luften"): när den dör faller kroppen med fysik,
## elva delar med leder och gränser (knän och armbågar böjs bara åt rätt håll), mot golv, väggar och möbler. När den
## ligger still fryses den (delarna tas bort, posen ligger kvar). ragdoll = false: den gamla glidningen till en pose.
var ragdoll := true
var _rag := {}          # led -> RigidBody3D
var _rag_rel := {}      # led utan egen kropp -> [föräldraled med kropp, läge relativt den]
var _rag_t := 0.0
const RAG_PARTS := [
	# led, segmentets slut (led eller ""), radie, massa (kg)
	["pelvis", "", 0.14, 11.0], ["chest", "neck", 0.15, 16.0], ["head", "", 0.11, 5.0],
	["l_shoulder", "l_elbow", 0.055, 2.2], ["l_elbow", "l_hand", 0.045, 1.4],
	["r_shoulder", "r_elbow", 0.055, 2.2], ["r_elbow", "r_hand", 0.045, 1.4],
	["l_hip", "l_knee", 0.075, 7.0], ["l_knee", "l_ankle", 0.06, 3.5],
	["r_hip", "r_knee", 0.075, 7.0], ["r_knee", "r_ankle", 0.06, 3.5]]
## barn -> [förälder, led där de möts, typ, sväng (rad), vridning (rad)]; gångjärn: [förälder, led, "hinge", min, max]
const RAG_JOINTS := {
	"chest": ["pelvis", "chest", "cone", 0.45, 0.25], "head": ["chest", "neck", "cone", 0.65, 0.5],
	"l_shoulder": ["chest", "l_shoulder", "cone", 1.2, 0.5], "r_shoulder": ["chest", "r_shoulder", "cone", 1.2, 0.5],
	"l_elbow": ["l_shoulder", "l_elbow", "hinge", -2.3, 0.0], "r_elbow": ["r_shoulder", "r_elbow", "hinge", -2.3, 0.0],
	"l_hip": ["pelvis", "l_hip", "cone", 0.8, 0.25], "r_hip": ["pelvis", "r_hip", "cone", 0.8, 0.25],
	"l_knee": ["l_hip", "l_knee", "hinge", 0.0, 2.3], "r_knee": ["r_hip", "r_knee", "hinge", 0.0, 2.3]}


func build(style: Object, p: Dictionary) -> void:
	super(style, p)
	_sway = fposmod(float(hash(str(p))) * 0.001, TAU)
	if String(p.get("outfit_mesh", "")) != "":
		_body = Body.load_outfit(String(p["outfit_mesh"]))
	if not _body.is_empty():
		_use_body()
		return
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


## Byter kapslarna mot den skinnade kroppen: lederna till kroppens viloläge, ett skelett med samma leder.
func _use_body() -> void:
	for n: String in j:
		for c: Node in (j[n] as Node3D).get_children():
			if c is MeshInstance3D:
				c.free()
	var rest: Dictionary = _body["rest"]
	if rest.has("jaw") and not j.has("jaw"):
		# käken (ADR 0008): en led under huvudet, munnen gapar när den vrids nedåt
		var jaw := Node3D.new()
		jaw.name = "jaw"
		(j["head"] as Node3D).add_child(jaw)
		j["jaw"] = jaw
	for n: String in PARENT:
		if not j.has(n) or not rest.has(n):
			continue
		var par := String(PARENT[n])
		(j[n] as Node3D).position = (rest[n] as Vector3) - ((rest[par] as Vector3) if par != "" else Vector3.ZERO)
		_rest[n] = (j[n] as Node3D).transform
	_skel = Skeleton3D.new()
	_skel.name = "body_skeleton"
	add_child(_skel)
	for n: String in _body["order"]:
		var i := _skel.add_bone(n)
		_skel.set_bone_rest(i, Transform3D(Basis(), rest[n]))
	_skel.reset_bone_poses()
	var mi := MeshInstance3D.new()
	mi.name = "body"
	mi.mesh = _body["mesh"]
	_skel.add_child(mi)
	mi.skin = _skel.create_skin_from_rest_transforms()
	mi.skeleton = NodePath("..")


## Ledens läge i riggens rum just nu.
func _in_rig(nd: Node3D) -> Transform3D:
	var xf := nd.transform
	var p := nd.get_parent() as Node3D
	while p != null and p != self:
		xf = p.transform * xf
		p = p.get_parent() as Node3D
	return xf


func _sync_body() -> void:
	if _skel == null:
		return
	var rest: Dictionary = _body["rest"]
	var order: Array = _body["order"]
	for i: int in order.size():
		var n := String(order[i])
		var xf := _in_rig(j[n] as Node3D)
		var side := n.substr(0, 1)
		if _lost.has(side) and (n.ends_with("_elbow") or n.ends_with("_hand")):
			# armen är borta: underarmen och handen krymper ihop i armbågen
			var e := _in_rig(j[side + "_elbow"] as Node3D)
			xf = Transform3D(e.basis.scaled_local(Vector3.ONE * 0.01), e.origin)
			if n.ends_with("_hand"):
				xf = xf * Transform3D(Basis(), (rest[n] as Vector3) - (rest[side + "_elbow"] as Vector3))
		_skel.set_bone_pose_position(i, xf.origin)
		_skel.set_bone_pose_rotation(i, xf.basis.get_rotation_quaternion())
		_skel.set_bone_pose_scale(i, xf.basis.get_scale())


## Hur mycket av farten zombien har just nu i gångcykeln (medel 1): den lunkar fram i ryck med varje steg och
## står nästan still när det släpande benet dras fram. Spelet flyttar zombien med farten gånger detta.
func gait_speed() -> float:
	if float(zw["crawl"]) > 0.5:
		# kryper i ryck: fart när en hand drar (två drag per cykel), nästan stilla när handen sträcks fram
		var pl := 0.0
		for off: float in [0.0, PI]:
			var u := fposmod((phase + off) / TAU, 1.0)
			if u >= 0.4:
				pl = maxf(pl, sin((u - 0.4) / 0.6 * PI))
		return 0.25 + 1.35 * pl
	return lerpf(0.45 + 1.1 * (0.5 - 0.5 * cos(2.0 * phase)), 1.0, _rage_w) # springer jämnt


## Zombiegången (ersätter jägarens ben): mjuka kurvor utan knyck, vänster ben kliver, höger släpar stelt.
func _gait(ww: float) -> void:
	if ww < 0.005:
		return
	# i rusningen (raseri) springer den: långa kliv med båda benen, höga knän, inget släpande ben
	var run := _rage_w
	for side: String in ["l", "r"]:
		var off := 0.0 if side == "l" else PI
		var sn := sin(phase + off)
		var lift := 0.5 - 0.5 * cos(phase + off) # 0..1, mjukt
		var drag := side == "r" and run < 0.5
		var hip := lerpf((-0.36 if not drag else -0.22), -0.8, run) * sn
		var knee := lerpf((0.6 * lift * lift if not drag else 0.14 * lift) + 0.06, 1.25 * lift + 0.12, run)
		var ankle := lerpf(-0.12 * sn + (0.25 * lift if drag else 0.0), -0.3 * sn + 0.2 * lift, run) # släpfoten: tån mot golvet
		var h: Node3D = j[side + "_hip"]
		var k: Node3D = j[side + "_knee"]
		var a: Node3D = j[side + "_ankle"]
		h.rotation.x = lerpf(h.rotation.x, hip, ww)
		h.rotation.z = lerpf(h.rotation.z, (0.06 if side == "l" else -0.1) * (1.0 if drag else lift), ww)
		k.rotation.x = lerpf(k.rotation.x, knee, ww)
		a.rotation.x = lerpf(a.rotation.x, ankle, ww)
	var pel: Node3D = j["pelvis"]
	var sp := sin(phase)
	# jägarens studs (|sin|, knyck vid varje steg) byts mot en mjuk; höften sjunker mot det släpande benet
	pel.position.y += (-absf(sp) * 0.035 + 0.03 * (0.5 - 0.5 * cos(2.0 * phase)) - 0.02) * ww
	pel.position.y += (0.05 * absf(cos(phase)) - 0.07) * run * ww # löpstudsen, lite lägre
	pel.rotation.z += 0.07 * sin(phase + 0.6) * ww
	pel.rotation.y += -0.08 * sp * ww + 0.05 * sin(phase) * ww
	(j["chest"] as Node3D).rotation.z += -0.05 * sin(phase + 0.6) * ww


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


## Döden: kroppen viker sig och faller till golvet på 0,45-0,6 s (knäna först, sedan bålen), på rygg om skottet kom
## framifrån (back) annars på magen. Sedan ligger den helt still: ingen andning, inga ryck, ingen process.
func die(back: bool = true, fast: bool = false, push: Vector3 = Vector3.ZERO) -> void:
	if _dead >= 0.0:
		return
	if ragdoll and is_inside_tree():
		_dead = 0.0
		zanim = "dead"
		_rag_start(push)
		return
	_dead = 0.0
	_dead_dur = 0.45 if fast else 0.62
	_dead_back = back
	zanim = "dead"
	for n: String in j:
		_dead_from[n] = (j[n] as Node3D).transform
	_dead_to = _lying_pose(back)


## Liggande på golvet (rotationer per led ovanpå viloläget). Höften 0,12 m över golvet (kroppens halva tjocklek),
## förskjuten så att fötterna stannar ungefär där zombien stod. Huvudet vänt åt sidan (per zombie).
func _lying_pose(back: bool) -> Dictionary:
	var side := 1.0 if int(_sway * 37.0) % 2 == 0 else -1.0
	var rot := {}
	if back:
		rot = {"pelvis": Vector3(-PI * 0.5, 0.0, 0.04 * side), "chest": Vector3(0.0, 0.0, -0.05 * side),
			"neck": Vector3(-0.1, 0.0, 0.0), "head": Vector3(-0.15, 0.85 * side, 0.1 * side), "jaw": Vector3(0.32, 0.0, 0.0),
			"l_shoulder": Vector3(-0.15, 0.0, 1.15), "r_shoulder": Vector3(-0.3, 0.0, -0.8),
			"l_elbow": Vector3(-0.06, 0.0, 0.0), "r_elbow": Vector3(-0.12, 0.25, 0.0),
			"l_hand": Vector3(0.25, 0.0, 0.0), "r_hand": Vector3(0.3, 0.0, 0.0),
			"l_hip": Vector3(-0.12, 0.0, 0.14), "r_hip": Vector3(-0.3, 0.0, -0.1),
			"l_knee": Vector3(0.18, 0.0, 0.0), "r_knee": Vector3(0.5, 0.0, 0.0),
			"l_ankle": Vector3(0.35, 0.0, 0.0), "r_ankle": Vector3(0.3, 0.0, 0.0)}
	else:
		rot = {"pelvis": Vector3(PI * 0.5, 0.0, 0.05 * side), "chest": Vector3(0.0, 0.0, 0.04 * side),
			"neck": Vector3(0.0, 0.0, 0.0), "head": Vector3(-0.05, 1.15 * side, 0.0), "jaw": Vector3(0.25, 0.0, 0.0),
			"l_shoulder": Vector3(-2.5 if side > 0.0 else 0.08, 0.0, 0.35 if side > 0.0 else 0.18),
			"r_shoulder": Vector3(-2.5 if side < 0.0 else 0.08, 0.0, -0.35 if side < 0.0 else -0.18),
			"l_elbow": Vector3(-0.5 if side > 0.0 else -0.1, 0.0, 0.0), "r_elbow": Vector3(-0.5 if side < 0.0 else -0.1, 0.0, 0.0),
			"l_hip": Vector3(0.04, 0.0, 0.12), "r_hip": Vector3(0.1, 0.0, -0.06),
			"l_knee": Vector3(0.12, 0.0, 0.0), "r_knee": Vector3(0.35, 0.0, 0.0),
			"l_ankle": Vector3(0.95, 0.0, 0.0), "r_ankle": Vector3(0.9, 0.0, 0.0)}
	var out := {}
	for n: String in j:
		var r: Transform3D = _rest[n]
		var e: Vector3 = rot.get(n, Vector3.ZERO)
		out[n] = Transform3D(r.basis * Basis.from_euler(e), r.origin)
	var pel: Transform3D = out["pelvis"]
	# höften ned mot golvet och bakåt (på rygg) eller framåt (på magen) med benens längd
	var leg := absf((j["l_knee"] as Node3D).position.y) + absf((j["l_ankle"] as Node3D).position.y)
	pel.origin = Vector3(pel.origin.x, 0.12, pel.origin.z + (-leg * 0.92 if back else leg * 0.92))
	out["pelvis"] = pel
	return out


## Leden i världen just nu.
func _gx(n: String) -> Transform3D:
	return global_transform * _in_rig(j[n] as Node3D)


func _rag_start(push: Vector3) -> void:
	_rag_t = 0.0
	var gx := {}
	for n: String in j:
		gx[n] = _gx(n)
	for part: Array in RAG_PARTS:
		var n := String(part[0])
		if not j.has(n) or (n.ends_with("_elbow") and _lost.has(n.substr(0, 1))):
			continue
		var b := RigidBody3D.new()
		b.top_level = true
		b.collision_layer = 2 # zombiekroppar: krockar med världen (lager 1), inte med varandra eller skrotet
		b.collision_mask = 1
		b.mass = float(part[3])
		b.linear_damp = 0.15
		b.angular_damp = 1.2
		b.continuous_cd = true
		b.can_sleep = true
		var cs := CollisionShape3D.new()
		var r := float(part[2])
		var end := String(part[1])
		var bx: Transform3D = gx[n]
		if end != "" and j.has(end):
			var a := Vector3.ZERO
			var e: Vector3 = bx.affine_inverse() * (gx[end] as Transform3D).origin
			var ln := maxf(e.length(), 0.05)
			var cap := CapsuleShape3D.new()
			cap.radius = r
			cap.height = maxf(ln + r * 0.6, r * 2.05)
			cs.shape = cap
			var yax := (e - a).normalized()
			var xax := yax.cross(Vector3.FORWARD if absf(yax.z) < 0.9 else Vector3.RIGHT).normalized()
			cs.transform = Transform3D(Basis(xax, yax, xax.cross(yax)).orthonormalized(), (a + e) * 0.5)
		else:
			var sph := SphereShape3D.new()
			sph.radius = r
			cs.shape = sph
			cs.position = Vector3(0, 0.09, 0) if n == "head" else Vector3(0, 0.02, 0)
		b.add_child(cs)
		add_child(b)
		b.global_transform = bx
		# fart: skottets knuff (mest i bålen och huvudet) plus den fart kroppen hade
		var k := 1.0 if n in ["chest", "head"] else 0.6
		b.linear_velocity = push * k
		_rag[n] = b
	for n: String in j:
		if _rag.has(n):
			continue
		var par := String(PARENT.get(n, ""))
		while par != "" and not _rag.has(par):
			par = String(PARENT.get(par, ""))
		if par != "":
			_rag_rel[n] = [par, (gx[par] as Transform3D).affine_inverse() * (gx[n] as Transform3D)]
	for child: String in RAG_JOINTS:
		var jd: Array = RAG_JOINTS[child]
		if not _rag.has(child) or not _rag.has(String(jd[0])):
			continue
		var at: Vector3 = (gx[String(jd[1])] as Transform3D).origin
		var basis_r: Basis = (gx["pelvis"] as Transform3D).basis.orthonormalized()
		var jn: Joint3D
		if String(jd[2]) == "hinge":
			var h := HingeJoint3D.new()
			h.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
			h.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, float(jd[3]))
			h.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, float(jd[4]))
			jn = h
			# gångjärnets axel (lokala z) = kroppens sida (riggens x)
			h.top_level = true
			add_child(h)
			h.global_transform = Transform3D(Basis(basis_r.z, basis_r.y, -basis_r.x).orthonormalized(), at)
		else:
			var c := ConeTwistJoint3D.new()
			c.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, float(jd[3]))
			c.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, float(jd[4]))
			jn = c
			# konens axel (lokala x) längs barnets segment
			var seg := ((_rag[child] as RigidBody3D).global_transform * ((_rag[child] as RigidBody3D).get_child(0) as Node3D).position - at)
			var xax := seg.normalized() if seg.length() > 0.01 else -basis_r.y
			var yax := basis_r.z.cross(xax).normalized() if absf(xax.dot(basis_r.z)) < 0.95 else basis_r.y
			c.top_level = true
			add_child(c)
			c.global_transform = Transform3D(Basis(xax, yax, xax.cross(yax)).orthonormalized(), at)
		jn.node_a = jn.get_path_to(_rag[String(jd[0])] as Node)
		jn.node_b = jn.get_path_to(_rag[child] as Node)
		jn.exclude_nodes_from_collision = true


## Ragdollens delar -> lederna (riggens hierarki) -> den skinnade kroppen. Fryser när den ligger still.
func _rag_step(delta: float) -> void:
	_rag_t += delta
	var inv := global_transform.affine_inverse()
	var rx := {}
	for n: String in _rag:
		rx[n] = inv * (_rag[n] as RigidBody3D).global_transform
	for n: String in _rag_rel:
		var rr: Array = _rag_rel[n]
		rx[n] = (rx[String(rr[0])] as Transform3D) * (rr[1] as Transform3D)
	for n: String in PARENT:
		if not j.has(n) or not rx.has(n):
			continue
		var par := String(PARENT[n])
		var px: Transform3D = rx[par] if par != "" and rx.has(par) else Transform3D()
		(j[n] as Node3D).transform = px.affine_inverse() * (rx[n] as Transform3D)
	_sync_body()
	var still := true
	for n: String in _rag:
		var b: RigidBody3D = _rag[n]
		if b.linear_velocity.length() > 0.08 or b.angular_velocity.length() > 0.3:
			still = false
	if (still and _rag_t > 1.2) or _rag_t > 5.0:
		for c: Node in get_children():
			if c is RigidBody3D or c is Joint3D:
				c.queue_free()
		_rag.clear()
		_rag_rel.clear()
		set_process(false) # ligger still för gott


func _die_step(delta: float) -> void:
	_dead += delta
	var u := clampf(_dead / _dead_dur, 0.0, 1.0)
	var f := u * u * (3.0 - 2.0 * u)      # lederna viker sig mjukt
	var fy := u * u                         # höften faller allt fortare
	for n: String in j:
		var a: Transform3D = _dead_from[n]
		var b: Transform3D = _dead_to[n]
		var x := Transform3D(a.basis.slerp(b.basis, f), a.origin.lerp(b.origin, f))
		if n == "pelvis":
			x.origin.y = lerpf(a.origin.y, b.origin.y, fy)
		(j[n] as Node3D).transform = x
	_sync_body()
	if u >= 1.0:
		set_process(false) # ligger still för gott


func lose_arm(side: String) -> void:
	var el: Node3D = j.get(side + "_elbow")
	if el == null or _lost.has(side) or get_parent() == null:
		return
	_lost[side] = true
	var arm: Node3D
	if not _body.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = (_body["arm"] as Dictionary)[side]
		arm = Node3D.new()
		arm.add_child(mi)
		get_parent().add_child(arm)
		arm.global_transform = el.global_transform
	else:
		arm = el.duplicate() as Node3D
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
	if _dead >= 0.0:
		if not _rag.is_empty():
			_rag_step(delta)
		else:
			_die_step(delta)
		return
	super(delta)
	var k := 1.0 - exp(-5.0 * delta)
	# armarna sträcks fram bara i rusningen och greppet (inte som en docka hela tiden); annars hänger de
	zw["arms"] = lerpf(zw["arms"], maxf(rage, 1.0 if zanim == "grab" else 0.0) if zanim in ["idle", "shamble", "grab"] else 0.0, k)
	zw["crawl"] = lerpf(zw["crawl"], 1.0 if zanim in ["crawl", "lie"] else 0.0, 1.0 - exp(-7.0 * delta))
	zw["grab"] = lerpf(zw["grab"], 1.0 if zanim == "grab" else 0.0, 1.0 - exp(-9.0 * delta))
	zw["lie"] = lerpf(zw["lie"], 1.0 if zanim == "lie" else 0.0, k)
	_hitk = move_toward(_hitk, 0.0, delta * 2.2)
	var aw: float = zw["arms"]
	var cw: float = zw["crawl"]
	var gw: float = zw["grab"]
	var s := sin(phase)
	var tt := t + _sway
	_gait(float(w["walk"]) * (1.0 - cw))
	# hopsjunken: bålen framåt, huvudet på sned
	(j["chest"] as Node3D).rotation.x += 0.22 * (1.0 - cw) - 0.6 * _hitk
	var lean := 1.0 if int(_sway * 100.0) % 2 == 0 else -1.0 # åt vilket håll kroppen hänger (per zombie)
	(j["head"] as Node3D).rotation.z += (0.25 * sin(tt * 0.7) + 0.32 * lean) * (1.0 - cw)
	(j["chest"] as Node3D).rotation.z += 0.1 * lean * (1.0 - cw)
	(j["head"] as Node3D).rotation.x += 0.15 * (1.0 - cw)
	(j["pelvis"] as Node3D).position.z -= 0.18 * _hitk
	(j["pelvis"] as Node3D).rotation.z += 0.06 * sin(tt * 1.3) * (1.0 - cw)
	# haltar: höger knä stelt (i gången sköter _gait det)
	# armarna framåt, lite isär, svajar
	for side: String in ["l", "r"]:
		var sg := 1.0 if side == "l" else -1.0
		var sh: Node3D = j[side + "_shoulder"]
		var el: Node3D = j[side + "_elbow"]
		# hängande armar: den ena slapp och dinglande, den andra halvt lyft och ryckig (per zombie), pendlar med gången
		var limp := sg == lean
		var hang_x := (0.12 if limp else -0.55 - 0.15 * sin(tt * 2.3 + _sway)) + 0.18 * sin(phase + sg * PI * 0.5) * (1.0 - cw)
		sh.rotation.x += hang_x * (1.0 - aw) * (1.0 - cw)
		sh.rotation.z += sg * (0.06 if limp else 0.16) * (1.0 - aw) * (1.0 - cw)
		el.rotation.x += (-0.05 if limp else -0.7) * (1.0 - aw) * (1.0 - cw)
		var reach := -1.25 - 0.12 * sin(tt * 1.1 + sg) - 0.3 * gw
		sh.rotation.x = lerpf(sh.rotation.x, reach, aw)
		sh.rotation.z = lerpf(sh.rotation.z, sg * (0.12 + 0.05 * sin(tt * 0.9)), aw)
		el.rotation.x = lerpf(el.rotation.x, -0.25 + 0.15 * gw, aw)
	(j["chest"] as Node3D).rotation.x += 0.3 * gw
	(j["head"] as Node3D).rotation.x += 0.15 * gw
	# raseri och ryck
	_rage_w = lerpf(_rage_w, rage, 1.0 - exp(-6.0 * delta))
	var up := (1.0 - cw) * _rage_w
	(j["chest"] as Node3D).rotation.x += 0.38 * up
	(j["head"] as Node3D).rotation.x -= 0.5 * up
	for side: String in ["l", "r"]:
		var sg := 1.0 if side == "l" else -1.0
		(j[side + "_shoulder"] as Node3D).rotation.x -= 0.4 * up * aw
		(j[side + "_elbow"] as Node3D).rotation.x += 0.4 * sin(tt * 11.0 + sg * 1.7) * up * aw
	_tw_t -= delta
	if _tw_t <= 0.0:
		_tw_n += 1
		var h := absi(hash(str(_sway) + ":" + str(_tw_n)))
		_tw = Vector2(float(h % 1000) / 500.0 - 1.0, float((h >> 10) % 1000) / 500.0 - 1.0) * Vector2(0.5, 0.4) * (0.6 + 0.6 * _rage_w)
		_tw_t = lerpf(2.2, 0.45, _rage_w) + float((h >> 20) % 9) * 0.12
	_tw *= exp(-10.0 * delta)
	(j["head"] as Node3D).rotation.z += _tw.x * (1.0 - float(zw["lie"]))
	(j["head"] as Node3D).rotation.y += _tw.y * (1.0 - float(zw["lie"]))
	# käken hänger öppen, gapar vid ryck, vidöppen i rusningen (vrålet) och i greppet
	if j.has("jaw"):
		var open := 0.12 + 0.06 * sin(tt * 1.7) + 0.08 * float(w["walk"]) + absf(_tw.x) * 0.5
		open = lerpf(open, 0.62 + 0.06 * sin(tt * 13.0), _rage_w)
		open = maxf(open, 0.58 * gw)
		(j["jaw"] as Node3D).rotation.x += open
	# på magen: höften ned, kroppen framåt, armarna drar, huvudet upp mot skytten
	if cw > 0.01:
		var pel: Node3D = j["pelvis"]
		pel.position.y = lerpf(pel.position.y, 0.2, cw)
		pel.rotation.x = lerpf(pel.rotation.x, 1.45, cw)
		pel.rotation.y *= 1.0 - cw
		(j["chest"] as Node3D).rotation.x = lerpf((j["chest"] as Node3D).rotation.x, -0.12, cw)
		(j["head"] as Node3D).rotation.x = lerpf((j["head"] as Node3D).rotation.x, -1.1, cw)
		var still := 1.0 - float(zw["lie"])
		# släpar sig fram: ena handen sträcks fram och tar i golvet, drar kroppen ett ryck framåt, sedan den andra.
		# Bröstet rullar mot armen som drar, huvudet rycker med; benen släpar slappa efter (ett ben skjuter ibland)
		var roll := 0.0
		for side: String in ["l", "r"]:
			var sg := 1.0 if side == "l" else -1.0
			var u := fposmod((phase + (0.0 if side == "l" else PI)) / TAU, 1.0)
			var sx := -2.0
			var ex := -1.1
			var lift := 0.0
			if u < 0.4:
				# sträcks fram, handen lyfts över golvet
				var f := smoothstep(0.0, 1.0, u / 0.4)
				sx = lerpf(-2.0, -2.75, f)
				ex = lerpf(-1.1, -0.35, f)
				lift = sin(f * PI)
			else:
				# drar: handen i golvet, armen går bakåt under bröstet, armbågen viks
				var f := (u - 0.4) / 0.6
				sx = lerpf(-2.75, -2.0, f)
				ex = -0.35 - 0.75 * sin(f * PI * 0.5)
				roll += sg * sin(f * PI) * 0.16
			sx = lerpf(-2.55, sx, still)
			ex = lerpf(-0.6, ex, still)
			(j[side + "_shoulder"] as Node3D).rotation.x = lerpf((j[side + "_shoulder"] as Node3D).rotation.x, sx, cw)
			(j[side + "_shoulder"] as Node3D).rotation.z = lerpf((j[side + "_shoulder"] as Node3D).rotation.z, sg * (0.3 + 0.06 * lift * still), cw)
			(j[side + "_elbow"] as Node3D).rotation.x = lerpf((j[side + "_elbow"] as Node3D).rotation.x, ex, cw)
			# benen släpar raka och slappa efter (ena foten skrapar lite mot golvet), fötterna utåt längs golvet
			var kick := maxf(0.0, sin(phase * 0.5 + sg)) * 0.1 * still if side == "r" else 0.0
			(j[side + "_hip"] as Node3D).rotation.x = lerpf((j[side + "_hip"] as Node3D).rotation.x, 0.02 - kick, cw)
			(j[side + "_hip"] as Node3D).rotation.z = lerpf((j[side + "_hip"] as Node3D).rotation.z, sg * 0.12, cw)
			(j[side + "_knee"] as Node3D).rotation.x = lerpf((j[side + "_knee"] as Node3D).rotation.x, 0.08 + kick * 0.8, cw)
			(j[side + "_ankle"] as Node3D).rotation.x = lerpf((j[side + "_ankle"] as Node3D).rotation.x, 0.7, cw)
		(j["chest"] as Node3D).rotation.z += roll * cw
		(j["pelvis"] as Node3D).rotation.z += -roll * 0.4 * cw
		(j["head"] as Node3D).rotation.z += -roll * 0.6 * cw
		(j["head"] as Node3D).rotation.x += absf(roll) * 0.8 * cw # rycker upp med varje drag
	_sync_body()
