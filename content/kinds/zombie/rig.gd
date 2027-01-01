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
var zw := {"arms": 0.0, "crawl": 0.0, "grab": 0.0, "lie": 0.0, "crawl_t": 0.0, "lie_t": 0.0}
var _fresh := true # första bildrutan: vikterna börjar vid målet (se zw["crawl"])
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
const BODY_LAYER := 1 << 3 # kroppens synlager: spelets sår (decals) målar bara det
## Rörelseklippen (ADR 0010, anim/clips.json): inspelade rörelser i stället för sinuskurvor. clips = false: de gamla.
var clips := true
var _rag_ghost := {}   # ragdollens delar som började inne i något fast (krockar när de är fria)
const RAG_MAX_V := 5.0   # m/s: ingen del slungas iväg
const RAG_MAX_W := 9.0   # rad/s
static var _clipdata: Dictionary = {}
var _cw := {}            # klipp -> vikt (blandas mjukt)
var _cphase := 0.0       # gång och lopp: gemensam fas 0..1
var _ct := {}            # övriga klipp: tid (s)
var _roar_t := 9.0       # vrålet (har sett bytet): tid sedan det började
var _roar_jaw := 0.0
var _feed_w := 0.0       # äter (zanim feed): hur mycket
var _grab_w := 0.0       # greppet: hur mycket
var _grab_t := 0.0
var _feed_t := 0.0
const ROAR_S := 1.05
var _vel := {}           # fjädrarnas farter (_sp)
var _ovl: Array = []     # träffklipp ovanpå: [{n, t, out (s sedan den började tonas ut, -1: inte)}]
static var _clip0 := {}  # klipp -> första bildrutan (träffklippen läggs på som skillnaden mot den)
var _hitv := 0.0         # knuffens fart (stagger: en stöt, inte ett hopp)
var _tw_goal := Vector2.ZERO
var _tw_v := Vector2.ZERO
var _look_y := 0.0       # blicken mot spelaren (mjuk)
var _vroot := Vector3.ZERO # riggens fart (spelet flyttar den): ragdollen får den när den dör
var _lastp := Vector3.INF
var _lasty := 0.0
var _yaw_rate := 0.0 # rad/s som spelet vrider den (den trippar med fötterna när den vrider sig på stället)
const LEGS := [["l_hip", "l_knee", "l_thigh"], ["l_knee", "l_ankle", "l_shin"], ["r_hip", "r_knee", "r_thigh"], ["r_knee", "r_ankle", "r_shin"],
	["l_shoulder", "l_elbow", "l_upper"], ["l_elbow", "l_hand", "l_fore"], ["r_shoulder", "r_elbow", "r_upper"], ["r_elbow", "r_hand", "r_fore"]]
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
	"chest": ["pelvis", "chest", "cone", 0.55, 0.25], "head": ["chest", "neck", "cone", 0.6, 0.5],
	"l_shoulder": ["chest", "l_shoulder", "cone", 1.5, 0.35], "r_shoulder": ["chest", "r_shoulder", "cone", 1.5, 0.35],
	"l_elbow": ["l_shoulder", "l_elbow", "hinge", 0.0, 2.2], "r_elbow": ["r_shoulder", "r_elbow", "hinge", 0.0, 2.2],
	"l_hip": ["pelvis", "l_hip", "cone", 0.75, 0.2], "r_hip": ["pelvis", "r_hip", "cone", 0.75, 0.2],
	"l_knee": ["l_hip", "l_knee", "hinge", -2.0, 0.0], "r_knee": ["r_hip", "r_knee", "hinge", -2.0, 0.0]}
## (1/1) Lederna sätts upp i viloläget (upprätt, armarna hängande), inte i posen när den dör: förut gällde gränserna
## runt dödsposen, och en som dog i ett kliv kunde böja höften 40° till (hamnade på knä med stjärten i vädret) och en
## framåtböjd kunde vika sig till en boll. Konens mitt lutar framåt (rad) där kroppen böjer sig mest framåt.
## En pose utanför konen när den dör (hukande: höften böjd 90°) vidgar konen till den, annars slog leden upp med en
## spark i första bilden.
const RAG_TILT := {"chest": 0.25, "head": 0.1, "l_hip": 0.35, "r_hip": 0.35, "l_shoulder": 0.5, "r_shoulder": 0.5}
## (31/12: gångjärnets axel är kroppens -x: knät böjs med negativ vinkel (foten bakåt), armbågen med positiv (handen
## fram). Förut var det tvärtom: knän och armbågar böjdes bakåt och kroppen knöt sig.)


func build(style: Object, p: Dictionary) -> void:
	super(style, p)
	_sway = fposmod(float(hash(str(p))) * 0.001, TAU)
	_cphase = fposmod(_sway * 1.17, 1.0) # (1/1: alla började på noll: de som kom samtidigt klev i takt, som kloner)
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
	mi.layers = BODY_LAYER # (bara sårens decals målar kroppen, inte väggarnas klotter)
	_mouth_cavity(rest)


## Munhålan: kroppens mesh har ingen insida bakom tänderna (man såg rakt igenom huvudet när käken gapade). Ett mörkt
## valv som följer huvudet och en tunga som följer käken.
func _mouth_cavity(rest: Dictionary) -> void:
	var mouth: Dictionary = _body.get("mouth", {})
	if not mouth.has("upper") or not mouth.has("lower") or not j.has("jaw"):
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.012, 0.012)
	mat.roughness = 0.45
	# valvet innanför överkäkens tandrad, tungan innanför underkäkens (lite bakom framtänderna, aldrig utanför läpparna)
	var up: AABB = mouth["upper"]
	var lo: AABB = mouth["lower"]
	for part: Array in [["head", up.get_center() + Vector3(0.0, -up.size.y * 0.15, -up.size.z * 0.12),
				Vector3(up.size.x * 0.4, maxf(up.size.y, 0.012) * 0.8, up.size.z * 0.38)],
			["jaw", lo.get_center() + Vector3(0.0, -lo.size.y * 0.1, -lo.size.z * 0.12),
				Vector3(lo.size.x * 0.38, 0.009, lo.size.z * 0.36)]]:
		var jn := String(part[0])
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 16
		sm.rings = 8
		var mc := MeshInstance3D.new()
		mc.name = "mouth_" + jn
		mc.mesh = sm
		mc.material_override = mat
		mc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mc.set_meta("ws_no_pick", true)
		mc.position = (part[1] as Vector3) - (rest[jn] as Vector3)
		mc.scale = part[2]
		(j[jn] as Node3D).add_child(mc)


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
	if clips and float(zw["crawl"]) <= 0.5 and not _data().is_empty():
		return 1.0 # klippen: fötterna följer farten (spelet flyttar den jämnt)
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
		"crouch", "feed":
			anim = "crouch"
		_:
			anim = "idle"


## Har sett en: drar in luft (bålen bakåt, huvudet upp), sedan vrålet: bålen fram, huvudet skjuts fram och upp,
## armarna ut med klor, huvudet skakar. Ovanpå det den gör (står still eller går).
func roar() -> void:
	_roar_t = 0.0


func stagger() -> void:
	# (1/1: _hitk = 1 flyttade bålen 15 cm bakåt på en bild, ett hopp; nu får den en stöt: fart bakåt, som fjädrar
	# tillbaka, högst ca 0,85 efter 0,12 s)
	_hitv += 0.85 * 8.0 * exp(1.0)
	# träffklippet ovanpå (1/1: "knock" var Hit_Knockback, en som slås omkull: till hälften inblandad sjönk zombien
	# halvvägs mot golvet vid varje kroppsträff. Nu alltid bröstträffen, och som en rörelse ovanpå den egna posen.)
	# En träff medan en annan pågår: den gamla tonas ut (förut började den om från noll, ett hopp)
	for o: Dictionary in _ovl:
		if float(o["out"]) < 0.0:
			o["out"] = 0.0
	_ovl.append({"n": "hit_chest", "t": 0.0, "out": -1.0})


## Döden: kroppen viker sig och faller till golvet på 0,45-0,6 s (knäna först, sedan bålen), på rygg om skottet kom
## framifrån (back) annars på magen. Sedan ligger den helt still: ingen andning, inga ryck, ingen process.
func die(back: bool = true, fast: bool = false, push: Vector3 = Vector3.ZERO) -> void:
	if _dead >= 0.0:
		return
	if ragdoll and is_inside_tree():
		_dead = 0.0
		_dead_back = back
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


var _vsm := 0.0 # farten som styr takt och steglängd (fjädrad)
var _amin := {} # klippets lägsta fotled över cykeln (gång, lopp), i den här riggens mått


static func _data() -> Dictionary:
	if _clipdata.is_empty():
		var f := FileAccess.open("res://content/kinds/zombie/anim/clips.json", FileAccess.READ)
		if f != null:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				# bildrutorna som vridningar och vektorer en gång (inte tal-listor som tolkas om varje bild)
				for c_v: Variant in ((d as Dictionary).get("clips", {}) as Dictionary).values():
					var typed: Array = []
					for fr_v: Variant in ((c_v as Dictionary)["frames"] as Array):
						var o := {}
						for k: String in (fr_v as Dictionary):
							var a: Array = (fr_v as Dictionary)[k]
							o[k] = _q(a) if a.size() == 4 else _v3(a)
						typed.append(o)
					(c_v as Dictionary)["frames"] = typed
					# benens medelriktning över cykeln (gång och lopp): kortare steg dras mot den
					if float((c_v as Dictionary).get("speed_leg", 0.0)) > 0.0 and not typed.is_empty():
						var nt := {}
						for k: String in ["l_thigh", "l_shin", "l_foot", "r_thigh", "r_shin", "r_foot"]:
							var sm := Vector3.ZERO
							for o: Dictionary in typed:
								sm += o[k] as Vector3
							nt[k] = sm.normalized()
						(c_v as Dictionary)["neutral"] = nt
				_clipdata = d
	return _clipdata


## Kortare steg (s < 1): benen dras mot sin medelriktning, och bäckenet följer så att den lägsta foten står på
## golvet (rakare ben når längre ned: annars gick fötterna genom golvet) och svävet (loppet: båda fötterna i luften)
## blir lika mycket lägre (codex 1/1: förut med klippets hela lyft: vid s nära noll guppade kroppen 30 cm på stela ben).
func _stride(pose: Dictionary, nm: String, c: Dictionary, s: float, hp: float) -> void:
	var nt: Dictionary = c.get("neutral", {})
	if nt.is_empty():
		return
	var lt := (_rest["l_knee"] as Transform3D).origin.length()
	var ls := (_rest["l_ankle"] as Transform3D).origin.length()
	if not _amin.has(nm):
		# klippets lägsta fotled över cykeln (den står i marken), i riggens mått
		var am := INF
		for o: Dictionary in c["frames"]:
			am = minf(am, (o["p"] as Vector3).y * hp + _low_foot(o, lt, ls))
		_amin[nm] = am
	var a0 := float(_amin[nm])
	var a := (pose["p"] as Vector3).y * hp + _low_foot(pose, lt, ls) # fotleden nu, i klippet
	for k: String in nt:
		pose[k] = (nt[k] as Vector3).slerp(pose[k] as Vector3, s)
	var p: Vector3 = pose["p"]
	pose["p"] = Vector3(p.x, (a0 + s * (a - a0) - _low_foot(pose, lt, ls)) / hp, p.z)


static func _low_foot(o: Dictionary, lt: float, ls: float) -> float:
	return minf((o["l_thigh"] as Vector3).y * lt + (o["l_shin"] as Vector3).y * ls,
		(o["r_thigh"] as Vector3).y * lt + (o["r_shin"] as Vector3).y * ls)


## Ett klipps pose vid tiden tt (s): bildrutorna blandas kubiskt (1/1: rakt mellan två bildrutor bytte lederna
## fart vid varje bildruta, 30 gånger i sekunden: ett fint darr i allt, tydligast i loppet och i fötterna).
func _clip_at(name: String, tt: float) -> Dictionary:
	var c: Dictionary = (_data()["clips"] as Dictionary)[name]
	var fr: Array = c["frames"]
	var fps := float(_data().get("fps", 30))
	var x := tt * fps
	var n := fr.size()
	var i0 := 0
	var f := 0.0
	if bool(c["loop"]):
		x = fposmod(x, float(n))
		i0 = int(x)
		f = x - i0
	else:
		x = clampf(x, 0.0, float(n - 1))
		i0 = mini(int(x), n - 1)
		f = x - i0
	var lp := bool(c["loop"])
	var a0: Dictionary = fr[(i0 - 1 + n) % n] if lp else fr[maxi(i0 - 1, 0)]
	var a: Dictionary = fr[i0]
	var b: Dictionary = fr[(i0 + 1) % n] if lp else fr[mini(i0 + 1, n - 1)]
	var b1: Dictionary = fr[(i0 + 2) % n] if lp else fr[mini(i0 + 2, n - 1)]
	var out := {}
	for k: String in a:
		var va: Variant = a[k]
		if va is Quaternion:
			out[k] = (va as Quaternion).spherical_cubic_interpolate(b[k] as Quaternion, a0[k] as Quaternion, b1[k] as Quaternion, f)
		elif k == "p":
			out[k] = (va as Vector3).cubic_interpolate(b[k] as Vector3, a0[k] as Vector3, b1[k] as Vector3, f)
		else:
			out[k] = (va as Vector3).cubic_interpolate(b[k] as Vector3, a0[k] as Vector3, b1[k] as Vector3, f).normalized()
	return out


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _q(a: Array) -> Quaternion:
	return Quaternion(float(a[0]), float(a[1]), float(a[2]), float(a[3]))


## Var zombie är sin egen (1/1: med klippen gick alla exakt likadant, kloner; det handskrivna, huvudet på sned och
## den slappa armen, skrevs över av klippet). Ovanpå klippet, fast per zombie: huvudet hänger åt ena sidan, ryggen
## mer eller mindre krum, den ena armen slapp och dinglande, den andra halvt lyft. I rusningen mindre (armarna fram).
func _character(pose: Dictionary) -> void:
	var h := absi(hash(str(_sway)))
	var lean := 1.0 if h % 2 == 0 else -1.0
	var tilt := (0.14 + float((h >> 3) % 9) * 0.02) * lean       # huvudet på sned, 0,14-0,3 rad
	var hunch := float((h >> 7) % 7) * 0.025                      # ryggen, 0-0,15 rad till
	var limp := "l" if (h >> 11) % 2 == 0 else "r"               # den slappa armen
	var k := 1.0 - 0.6 * clampf(_rage_w, 0.0, 1.0)
	pose["head"] = (pose["head"] as Quaternion) * Quaternion(Vector3.FORWARD, tilt * k)
	pose["chest"] = Quaternion(Vector3.RIGHT, hunch * k) * (pose["chest"] as Quaternion)
	for sd: String in ["l", "r"]:
		var sg := 1.0 if sd == "l" else -1.0
		if sd == limp:
			# hänger rakt ner och dinglar med kroppen
			pose[sd + "_upper"] = (pose[sd + "_upper"] as Vector3).slerp(Vector3(sg * 0.12, -1.0, 0.08).normalized(), 0.55 * k)
			pose[sd + "_fore"] = (pose[sd + "_fore"] as Vector3).slerp(Vector3(sg * 0.05, -1.0, 0.12).normalized(), 0.55 * k)
		else:
			# halvt lyft mot en, armbågen böjd
			pose[sd + "_upper"] = (pose[sd + "_upper"] as Vector3).slerp(Vector3(sg * 0.25, -0.55, 0.8).normalized(), 0.3 * k)
			pose[sd + "_fore"] = (pose[sd + "_fore"] as Vector3).slerp(Vector3(-sg * 0.1, -0.2, 1.0).normalized(), 0.3 * k)


## Ett klipp ovanpå posen som rörelse: skillnaden mellan klippet vid tt och dess första bildruta, med vikten wv.
func _additive(pose: Dictionary, name: String, tt: float, wv: float) -> Dictionary:
	if not _clip0.has(name):
		_clip0[name] = _clip_at(name, 0.0)
	var c0: Dictionary = _clip0[name]
	var c1 := _clip_at(name, tt)
	for k: String in pose:
		if not c1.has(k):
			continue
		var a: Variant = c0[k]
		var b: Variant = c1[k]
		if a is Quaternion:
			var dq: Quaternion = (b as Quaternion) * (a as Quaternion).inverse()
			pose[k] = Quaternion.IDENTITY.slerp(dq, wv) * (pose[k] as Quaternion)
		elif k == "p":
			pose[k] = (pose[k] as Vector3) + ((b as Vector3) - (a as Vector3)) * wv
		else:
			var an := (a as Vector3).normalized()
			var bn := (b as Vector3).normalized()
			var d := an.dot(bn)
			if d < 0.99999 and d > -0.9999:
				pose[k] = Quaternion.IDENTITY.slerp(Quaternion(an, bn), wv) * (pose[k] as Vector3)
	return pose


## Två poser blandade (f = 0: a, 1: b): läget rakt, vridningarna slerp, riktningarna normerade.
func _mix(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	var out := {}
	for k: String in a:
		var va: Variant = a[k]
		var vb: Variant = b[k]
		if va is Array:
			if (va as Array).size() == 4:
				out[k] = _q(va).slerp(_q(vb), f)
			elif k == "p":
				out[k] = _v3(va).lerp(_v3(vb), f)
			else:
				out[k] = _v3(va).lerp(_v3(vb), f).normalized()
		elif va is Quaternion:
			out[k] = (va as Quaternion).slerp(vb as Quaternion, f)
		elif k == "p":
			out[k] = (va as Vector3).lerp(vb as Vector3, f)
		else:
			out[k] = (va as Vector3).lerp(vb as Vector3, f).normalized()
	return out


## Vilka klipp som gäller nu (vikter mot målet) och deras pose, blandad; sedan lederna ur posen, och den blandas med
## den procedurella posen (krypandet, liggandet) efter cw.
func _clip_pose(delta: float, cw: float) -> void:
	var want := {}
	match zanim:
		"shamble":
			var run := clampf(_rage_w, 0.0, 1.0)
			want = {"walk": 1.0 - run, "jog": run}
		"grab":
			# (31/12: var "scratch", klösandet i golvet på huk: i greppet sjönk den under bildkanten)
			want = {"idle": 1.0}
		"crouch", "feed":
			want = {"crouch": 1.0}
		_:
			want = {"idle": 1.0}
	# vrider sig på stället (vänder sig mot en): trippar med fötterna i stället för att snurra som på en skiva
	var turn_w := smoothstep(0.4, 1.4, absf(_yaw_rate)) * 0.85
	if turn_w > 0.0 and zanim == "idle":
		want = {"idle": 1.0 - turn_w, "walk": turn_w}
	# ur huk reser den sig långsammare (1/1: upp på 0,15 s, som en fjäder)
	var cwk := 7.0 if float(_cw.get("crouch", 0.0)) > 0.25 and float(want.get("crouch", 0.0)) < 0.5 else 12.0
	var names := {} # (codex 1/1: ett klipp i både want och _cw fjädrades två gånger per bild)
	for nm: String in want.keys() + _cw.keys():
		names[nm] = true
	for nm: String in names:
		_cw[nm] = _sp("cw:" + nm, float(_cw.get(nm, 0.0)), float(want.get(nm, 0.0)), cwk, delta)
	var cd: Dictionary = _data()["clips"]
	# gång och lopp i samma fas, takten efter farten (spelets set_anim ger farten x 1,6)
	# fjädrad: spelet sätter farten på en bild (till noll när den snubblar): stegen kortas inte på en bild
	_vsm = _sp("vsm", _vsm, maxf(speed / 1.6, absf(_yaw_rate) * 0.3 * turn_w), 8.0, delta, 0.0, 20.0)
	var v := _vsm
	var ph := _sway
	# benens längd (lår och smalben): klippens fart är i källans benlängder per sekund (1/1: i bålhöjder, men riggens
	# bålhöjd räknas till golvet och källans till fotleden: loppet spelades för fort och fötterna gled bakåt)
	var leg := maxf(0.3, (_rest["l_knee"] as Transform3D).origin.length() + (_rest["l_ankle"] as Transform3D).origin.length())
	var hp := maxf(0.5, (_rest["pelvis"] as Transform3D).origin.y)
	var rate := 0.0
	var wsum := 0.0
	# långsammare än klippet: kortare steg och lägre takt, lika mycket av båda (1/1: bara takten: rusningen i 2,4 m/s
	# blev ett steg i sekunden, i slow motion; och stilla trampade den på stället)
	var sc := {}
	for nm: String in ["walk", "jog"]:
		var wv := float(_cw.get(nm, 0.0))
		if wv > 0.001:
			var c: Dictionary = cd[nm]
			var natural := float(c.get("speed_leg", 1.0)) * leg # m/s när klippet spelas i sin takt
			var r := v / maxf(natural, 0.05)
			var rt := clampf(r if r >= 1.0 else sqrt(r), 0.3, 2.2)
			sc[nm] = clampf(r / rt, 0.0, 1.0)
			rate += wv * rt / float(c["dur"])
			wsum += wv
	if wsum > 0.001:
		_cphase = fposmod(_cphase + delta * rate / wsum * minf(wsum, 1.0) + delta * (1.0 - minf(wsum, 1.0)) * 0.0, 1.0)
	var pose := {}
	var acc := 0.0
	for nm: String in _cw:
		var wv := float(_cw[nm])
		if wv < 0.002 or not cd.has(nm):
			continue
		var c: Dictionary = cd[nm]
		var tt := 0.0
		if nm in ["walk", "jog"]:
			tt = _cphase * float(c["dur"])
		else:
			_ct[nm] = float(_ct.get(nm, fposmod(ph * 3.1, float(c["dur"])))) + delta
			tt = float(_ct[nm])
		var cp := _clip_at(nm, tt)
		if sc.has(nm) and float(sc[nm]) < 1.0:
			_stride(cp, nm, c, float(sc[nm]), hp)
		pose = cp if acc <= 0.0 else _mix(pose, cp, wv / (acc + wv))
		acc += wv
	if pose.is_empty():
		return
	_character(pose)
	# rusningen: benen ur loppet, men armarna sträcks fram mot bytet (inte som en joggare) och bålen lutar fram
	var rw := float(_cw.get("jog", 0.0))
	if rw > 0.01:
		var sw := sin(_cphase * TAU)
		for sd: Array in [["l", 1.0], ["r", -1.0]]:
			var sg := float(sd[1])
			var bob := sw * sg * 0.18
			var up := Vector3(sg * 0.12, -0.1 + bob, 1.0).normalized()
			var fo := Vector3(sg * 0.02, 0.06 + bob * 0.5, 1.0).normalized()
			var hd := Vector3(-sg * 0.1, -0.25, 1.0).normalized()
			var nm := String(sd[0])
			pose[nm + "_upper"] = (pose[nm + "_upper"] as Vector3).slerp(up, rw)
			pose[nm + "_fore"] = (pose[nm + "_fore"] as Vector3).slerp(fo, rw)
			pose[nm + "_hand"] = (pose[nm + "_hand"] as Vector3).slerp(hd, rw)
		pose["chest"] = (pose["chest"] as Quaternion) * Quaternion(Vector3.RIGHT, 0.25 * rw)
		pose["head"] = (pose["head"] as Quaternion) * Quaternion(Vector3.RIGHT, -0.2 * rw)
	# greppet: upprätt utfall mot ansiktet, händerna i axlarna på en, huvudet fram och upp, käften hugger, sliter
	# i sidled
	_roar_jaw = 0.0
	var gwv := 1.0 if zanim == "grab" else 0.0
	# in snabbt (utfallet), ut lugnare (1/1: med 22 slog händerna ner i löpningen med 225 m/s²)
	_grab_w = _sp("grabw", _grab_w, gwv, 22.0 if gwv > 0.0 else 9.0, delta)
	if _grab_w <= 0.01:
		_grab_t = 0.0
	else:
		# klockan går tills greppet tonat ut (1/1: den nollställdes när greppet släppte, medan vikten var nära 1:
		# huvudet, bålen och händerna hoppade i sin svängning)
		_grab_t += delta
		var gt := _grab_t + _sway
		var snap := absf(sin(gt * 7.5))
		var thr := sin(gt * 9.0) * 0.22 + sin(gt * 23.0) * 0.06
		var g := _grab_w
		# reser sig mot ansiktet (31/12: framåtböjd hamnade huvudet en meter över golvet, under bildkanten)
		pose["chest"] = (pose["chest"] as Quaternion) * Quaternion(Vector3.RIGHT, (-0.3 + 0.08 * snap - 0.25 * rw) * g) * Quaternion(Vector3.UP, thr * 0.35 * g)
		# tittar upp i ansiktet på en (man är längre, och den hugger uppåt mot halsen)
		pose["neck"] = (pose["neck"] as Quaternion) * Quaternion(Vector3.RIGHT, (0.08 + 0.1 * snap) * g)
		pose["head"] = (pose["head"] as Quaternion) * Quaternion(Vector3.RIGHT, (-0.8 - 0.15 * snap) * g) * Quaternion(Vector3.UP, thr * g) \
			* Quaternion(Vector3.FORWARD, thr * 0.5 * g)
		for sd: Array in [["l", 1.0], ["r", -1.0]]:
			var sg := float(sd[1])
			var nm := String(sd[0])
			var tug := sin(gt * 6.0 + sg * 1.3) * 0.08
			pose[nm + "_upper"] = (pose[nm + "_upper"] as Vector3).slerp(Vector3(sg * 0.32, 0.4 + tug, 1.0).normalized(), g)
			pose[nm + "_fore"] = (pose[nm + "_fore"] as Vector3).slerp(Vector3(-sg * 0.3, 0.55 - tug, 0.8).normalized(), g)
			pose[nm + "_hand"] = (pose[nm + "_hand"] as Vector3).slerp(Vector3(-sg * 0.45, 0.35, 0.8).normalized(), g)
		_roar_jaw = maxf(_roar_jaw, (0.18 + 0.27 * snap) * g)
	# äter: framåtböjd över liket, händerna i det, huvudet ner och upp, sliter med ryck och tuggar
	var fw := 1.0 if zanim == "feed" else 0.0
	_feed_w = _sp("feedw", _feed_w, fw, 9.0, delta)
	if _feed_w > 0.01:
		_feed_t += delta
		var ft := _feed_t + _sway * 3.0
		var dip := 0.5 + 0.5 * sin(ft * 2.3)
		var tear := pow(maxf(0.0, sin(ft * 1.1)), 3.0)
		var fwv := _feed_w
		pose["chest"] = (pose["chest"] as Quaternion) * Quaternion(Vector3.RIGHT, (0.5 + 0.15 * dip - 0.25 * tear) * fwv)
		pose["neck"] = (pose["neck"] as Quaternion) * Quaternion(Vector3.RIGHT, (0.25 * dip - 0.2 * tear) * fwv)
		pose["head"] = (pose["head"] as Quaternion) * Quaternion(Vector3.RIGHT, (0.3 * dip - 0.35 * tear + sin(ft * 17.0) * 0.06 * tear) * fwv)
		for sd: Array in [["l", 1.0], ["r", -1.0]]:
			var sg := float(sd[1])
			var nm := String(sd[0])
			var pull := tear * (0.6 if sg > 0.0 else 0.35)
			pose[nm + "_upper"] = (pose[nm + "_upper"] as Vector3).slerp(Vector3(sg * 0.18, -0.8, 0.55 - 0.4 * pull).normalized(), fwv)
			pose[nm + "_fore"] = (pose[nm + "_fore"] as Vector3).slerp(Vector3(sg * 0.05, -0.75 + 0.6 * pull, 0.65).normalized(), fwv)
			pose[nm + "_hand"] = (pose[nm + "_hand"] as Vector3).slerp(Vector3(-sg * 0.1, -0.9, 0.35).normalized(), fwv)
		_roar_jaw = (0.12 + 0.2 * absf(sin(ft * 5.5))) * fwv
	if _roar_t < ROAR_S:
		_roar_t += delta
		var rt := _roar_t
		var inhale := smoothstep(0.0, 0.22, rt) * (1.0 - smoothstep(0.22, 0.38, rt))
		var yell := smoothstep(0.22, 0.4, rt) * (1.0 - smoothstep(ROAR_S - 0.22, ROAR_S, rt))
		var shake := sin(rt * 47.0) * 0.05 * yell
		# drar in luft: rätar på sig, huvudet bakåt. Vrålet: halsen skjuts fram, ansiktet upp mot en, käken vidöppen
		pose["chest"] = (pose["chest"] as Quaternion) * Quaternion(Vector3.RIGHT, -0.35 * inhale + 0.08 * yell)
		pose["neck"] = (pose["neck"] as Quaternion) * Quaternion(Vector3.RIGHT, -0.2 * inhale + 0.4 * yell)
		pose["head"] = (pose["head"] as Quaternion) * Quaternion(Vector3.RIGHT, -0.35 * inhale - 0.8 * yell + shake) \
			* Quaternion(Vector3.FORWARD, shake * 0.6)
		_roar_jaw = maxf(0.2 * inhale, 0.5 * yell)
		var aw := 1.0 - (1.0 - inhale * 0.4) * (1.0 - yell) # (1/1: maxf gav ett knyck där de möttes)
		for sd: Array in [["l", 1.0], ["r", -1.0]]:
			var sg := float(sd[1])
			var nm := String(sd[0])
			pose[nm + "_upper"] = (pose[nm + "_upper"] as Vector3).slerp(Vector3(sg * 0.75, -0.3, 0.6).normalized(), aw)
			pose[nm + "_fore"] = (pose[nm + "_fore"] as Vector3).slerp(Vector3(sg * 0.35, 0.05, 1.0).normalized(), aw)
			pose[nm + "_hand"] = (pose[nm + "_hand"] as Vector3).slerp(Vector3(sg * 0.1, -0.45, 1.0).normalized(), aw)
	if not _ovl.is_empty():
		# träffen: ett kort klipp ovanpå, in och ut mjukt, som skillnaden mot klippets början (1/1: förut blandades
		# klippets hela pose in; en framåtböjd zombie rätades upp till en människa som tar en träff)
		var keep: Array = []
		for o: Dictionary in _ovl:
			var nm := String(o["n"])
			if not cd.has(nm):
				continue
			var od := float((cd[nm] as Dictionary)["dur"])
			o["t"] = float(o["t"]) + delta
			var ot := float(o["t"])
			var ow := 0.9 * smoothstep(0.0, 0.08, ot) * (1.0 - smoothstep(od - 0.2, od, ot))
			if float(o["out"]) >= 0.0:
				o["out"] = float(o["out"]) + delta
				ow *= 1.0 - smoothstep(0.0, 0.15, float(o["out"]))
			if ot < od and float(o["out"]) < 0.15:
				keep.append(o)
			if ow > 0.001:
				pose = _additive(pose, nm, minf(ot, od), ow)
		_ovl = keep
	if cw > 0.002:
		# mot liggande (snubblar, lägger sig, reser sig): klippets pose lutar sig fram och sjunker med, så att
		# blandningen med den liggande posen aldrig går genom upprätt (1/1: huvudet for först bakåt, sedan fram)
		var tip := Quaternion(Vector3.RIGHT, 1.45 * cw)
		for k2: String in pose:
			var pv2: Variant = pose[k2]
			if k2 == "p":
				var p0: Vector3 = pv2
				pose[k2] = Vector3(p0.x, lerpf(p0.y, (0.2 - (_rest["pelvis"] as Transform3D).origin.y) / hp, cw), p0.z)
			elif pv2 is Quaternion:
				pose[k2] = tip * (pv2 as Quaternion)
			else:
				pose[k2] = tip * (pv2 as Vector3)
	_apply_pose(pose, cw, hp, cd)
	if (_roar_t < ROAR_S or _feed_w > 0.01 or _grab_w > 0.01) and j.has("jaw"):
		var jw: Node3D = j["jaw"]
		jw.rotation.x = maxf(jw.rotation.x, _roar_jaw * (1.0 - cw))


## Posen -> lederna. Bål, bröst, nacke och huvud: vridningen i karaktärens rum. Lemmarna: leden vrids så att dess
## segment pekar dit klippets segment pekar (kortaste vridningen från föräldern), händer och fötter likaså.
func _apply_pose(pose: Dictionary, cw: float, hp: float, cd: Dictionary) -> void:
	var gb := {} # led -> basis i riggens rum
	var tgt := {} # led -> lokal transform
	var pr: Transform3D = _rest["pelvis"]
	var gp := Basis(pose["pelvis"] as Quaternion)
	gb["pelvis"] = gp
	tgt["pelvis"] = Transform3D(gp, pr.origin + (pose["p"] as Vector3) * hp)
	for pair: Array in [["chest", "pelvis"], ["neck", "chest"], ["head", "neck"]]:
		var n := String(pair[0])
		var g := Basis(pose[n] as Quaternion)
		gb[n] = g
		tgt[n] = Transform3D((gb[String(pair[1])] as Basis).inverse() * g, (_rest[n] as Transform3D).origin)
	for leg: Array in LEGS:
		var n := String(leg[0])
		var par := String(PARENT[n])
		var b0: Basis = gb[par]
		var d0 := (_rest[String(leg[1])] as Transform3D).origin.normalized()
		var g := _aim(b0, b0 * d0, pose[String(leg[2])] as Vector3)
		gb[n] = g
		tgt[n] = Transform3D(b0.inverse() * g, (_rest[n] as Transform3D).origin)
	var rest_d: Dictionary = (cd["walk"] as Dictionary).get("rest", {})
	for e: Array in [["l_hand", "l_elbow", "l_hand", Vector3(0, -1, 0)], ["r_hand", "r_elbow", "r_hand", Vector3(0, -1, 0)],
			["l_ankle", "l_knee", "l_foot", null], ["r_ankle", "r_knee", "r_foot", null]]:
		var n := String(e[0])
		if not j.has(n):
			continue
		var b0: Basis = gb[String(e[1])]
		var d0: Vector3 = e[3] if e[3] != null else _v3(rest_d.get(String(e[2]), [0, -0.45, 0.89])).normalized()
		var g := _aim(b0, b0 * d0, pose[String(e[2])] as Vector3)
		gb[n] = g
		tgt[n] = Transform3D(b0.inverse() * g, (_rest[n] as Transform3D).origin)
	for n: String in tgt:
		var nd: Node3D = j[n]
		var t2: Transform3D = tgt[n]
		if cw > 0.005:
			var cur := nd.transform
			t2 = Transform3D(t2.basis.orthonormalized().slerp(cur.basis.orthonormalized(), cw), t2.origin.lerp(cur.origin, cw))
		nd.transform = t2
	# ovanpå: ryck i huvudet, blicken mot spelaren, knuffen bakåt av en träff
	var hd: Node3D = j["head"]
	hd.rotation.z += _tw.x * (1.0 - cw)
	hd.rotation.y += _tw.y * (1.0 - cw)
	hd.rotation.y += _look_y * 0.6 * (1.0 - cw)
	(j["chest"] as Node3D).rotation.y += _look_y * 0.2 * (1.0 - cw)
	# knuffen: bålen och huvudet slås bakåt (1/1: förut flyttades bäckenet bakåt, och med det fötterna: de gled 13 cm)
	(j["chest"] as Node3D).rotation.x -= 0.32 * _hitk * (1.0 - cw)
	hd.rotation.x -= 0.18 * _hitk * (1.0 - cw)


## Basis b0 vriden (kortaste vägen) så att riktningen from blir to.
static func _aim(b0: Basis, from: Vector3, to: Vector3) -> Basis:
	var a := from.normalized()
	var c := to.normalized()
	var d := a.dot(c)
	if d > 0.99999:
		return b0
	if d < -0.9999:
		var ax := a.cross(Vector3.RIGHT if absf(a.x) < 0.9 else Vector3.UP).normalized()
		return Basis(ax, PI) * b0
	return Basis(Quaternion(a, c)) * b0


## Leden i världen just nu.
func _gx(n: String) -> Transform3D:
	return global_transform * _in_rig(j[n] as Node3D)


func _rag_start(push: Vector3) -> void:
	_rag_t = 0.0
	var gx := {}
	var rg := {} # viloläget i världen (där riggen står): kropparna och lederna sätts upp i det, sedan till dödsposen
	for n: String in j:
		gx[n] = _gx(n)
		var t: Transform3D = _rest[n]
		var par0 := String(PARENT.get(n, ""))
		while par0 != "":
			t = (_rest[par0] as Transform3D) * t
			par0 = String(PARENT.get(par0, ""))
		rg[n] = global_transform * t
	for part: Array in RAG_PARTS:
		var n := String(part[0])
		if not j.has(n) or (n.ends_with("_elbow") and _lost.has(n.substr(0, 1))):
			continue
		var b := RigidBody3D.new()
		b.top_level = true
		b.collision_layer = 2 # zombiekroppar (lager 2): krockar med världen och skrotet (lager 1) och med varandra, också
		b.collision_mask = 3  # kroppens egna delar (armarna faller inte in i bålen; lederna undantar grannarna)
		b.mass = float(part[3])
		b.linear_damp = 0.15
		b.angular_damp = 2.2
		b.continuous_cd = true
		b.can_sleep = true
		var cs := CollisionShape3D.new()
		var r := float(part[2])
		var end := String(part[1])
		var bx: Transform3D = rg[n]
		if end != "" and j.has(end):
			var a := Vector3.ZERO
			var e: Vector3 = bx.affine_inverse() * (rg[end] as Transform3D).origin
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
		var at: Vector3 = (rg[String(jd[1])] as Transform3D).origin
		var basis_r: Basis = (rg["pelvis"] as Transform3D).basis.orthonormalized()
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
			c.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, float(jd[4]))
			jn = c
			# konens axel (lokala x) längs barnets segment
			var seg := ((_rag[child] as RigidBody3D).global_transform * ((_rag[child] as RigidBody3D).get_child(0) as Node3D).position - at)
			var xax := seg.normalized() if seg.length() > 0.01 else -basis_r.y
			var seg_rest := xax
			var tilt := float(RAG_TILT.get(child, 0.0))
			if tilt != 0.0:
				# konens mitt framåt (mot kroppens framsida, riggens +z)
				var ax := xax.cross(basis_r.z)
				if ax.length() > 0.01:
					xax = xax.rotated(ax.normalized(), tilt)
			# konens vinkel i dödsposen: axeln sitter i föräldern, segmentet i barnet
			var pa := String(jd[0])
			var ax_d := ((gx[pa] as Transform3D).basis * ((rg[pa] as Transform3D).basis.inverse() * xax)).normalized()
			# (codex 1/1: Jolt mäter mellan de två ledaxlarna, båda lutade: barnets lutade axel, inte dess segment)
			var sg_d := ((gx[child] as Transform3D).basis * ((rg[child] as Transform3D).basis.inverse() * xax)).normalized()
			c.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, maxf(float(jd[3]), ax_d.angle_to(sg_d) + 0.08))
			var yax := basis_r.z.cross(xax).normalized() if absf(xax.dot(basis_r.z)) < 0.95 else basis_r.y
			c.top_level = true
			add_child(c)
			c.global_transform = Transform3D(Basis(xax, yax, xax.cross(yax)).orthonormalized(), at)
		jn.node_a = jn.get_path_to(_rag[String(jd[0])] as Node)
		jn.node_b = jn.get_path_to(_rag[child] as Node)
		jn.exclude_nodes_from_collision = true
	# nu till dödsposen (lederna följer med: deras ramar sitter i kropparna), med farten den hade
	for n: String in _rag:
		var b: RigidBody3D = _rag[n]
		b.global_transform = gx[n]
		# fart: skottets knuff (mest i bålen och huvudet) plus den fart kroppen hade (en som rusar faller framåt)
		var k := 1.0 if n in ["chest", "head"] else 0.6
		b.linear_velocity = push * k + _vroot
		if _dead_back and push.length() > 0.1:
			# skjuten framifrån: benen går fram under den medan bålen slås bakåt, så den faller på rygg (1/1: en
			# framåtböjd zombie vek sig annars framåt till en boll, en hukande blev sittande)
			# (codex 1/1: mot skottets riktning blev det mest åt sidan vid ett snett skott) kroppens framåt
			var fw := global_transform.basis.z.normalized() * push.length()
			if n in ["l_knee", "r_knee"]:
				b.linear_velocity = _vroot + fw * 0.7
			elif n in ["l_hip", "r_hip"]:
				b.linear_velocity = _vroot + fw * 0.3
			elif n in ["chest", "head"]:
				b.linear_velocity = _vroot + push * 1.15
		# en del som börjar inne i något fast (dörrkarmen, plankorna den bröt igenom): krockar inte förrän den är fri,
		# annars slungas den ut (kroppen slog runt och fastnade i plankdörren, 31/12)
		if not n in ["l_hip", "r_hip", "l_knee", "r_knee"] and _overlaps(b):
			b.collision_mask = 0
			_rag_ghost[n] = true


## Ragdollens delar -> lederna (riggens hierarki) -> den skinnade kroppen. Fryser när den ligger still.
func _rag_step(delta: float) -> void:
	_rag_t += delta
	for n: String in _rag:
		var rb: RigidBody3D = _rag[n]
		if rb.linear_velocity.length() > RAG_MAX_V:
			rb.linear_velocity = rb.linear_velocity.limit_length(RAG_MAX_V)
		if rb.angular_velocity.length() > RAG_MAX_W:
			rb.angular_velocity = rb.angular_velocity.limit_length(RAG_MAX_W)
		if _rag_ghost.has(n) and (_rag_t > 0.6 or not _overlaps(rb)):
			rb.collision_mask = 3
			_rag_ghost.erase(n)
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
		_rag_ghost.clear()
		set_process(false) # ligger still för gott


## Står ragdolldelen i något fast (dörrkarmen, plankorna, en möbel)? Bara bål, huvud och armar frågas (de är högt upp
## när den dör, långt från golvet).
func _overlaps(b: RigidBody3D) -> bool:
	if not b.is_inside_tree() or b.get_child_count() == 0:
		return false
	var cs := b.get_child(0) as CollisionShape3D
	if cs == null or cs.shape == null:
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.transform = cs.global_transform
	q.collision_mask = 1
	q.exclude = [b.get_rid()]
	var hits: Array = b.get_world_3d().direct_space_state.intersect_shape(q, 4)
	for h: Dictionary in hits:
		var o: Object = h.get("collider")
		if o is PhysicsBody3D and not (o is RigidBody3D and (o as Node).get_parent() == self):
			return true
	return false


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


## Kritiskt dämpad fjäder mot målet: [nytt värde, ny fart]. (1/1: lerp mot målet, exp-jämningen, började varje
## övergång med full fart, ett knyck när zombien bytte från gång till grepp, från liggande till huk osv. Fjädern
## börjar med farten noll, växer och planar ut mot målet; w: hur snabbt, ungefär 1,7 gånger lerpens takt.)
static func _spring(x: float, v: float, to: float, w: float, dt: float) -> Vector2:
	var d := x - to
	var c := (v + w * d) * dt
	var e := exp(-w * dt)
	return Vector2(to + (d + c) * e, (v - w * c) * e)


## En vikt (0-1) mot målet med fjäder; farten sparas under nyckeln.
func _sp(key: String, x: float, to: float, w: float, dt: float, lo: float = 0.0, hi: float = 1.0) -> float:
	var r := _spring(x, float(_vel.get(key, 0.0)), to, w, dt)
	var nx := clampf(r.x, lo, hi)
	_vel[key] = r.y if nx == r.x else 0.0
	return nx


## Detaljnivå (1/1: 19 riggar kostade 8-11 ms per bildruta även långt bort och utanför bilden, i helikoptern):
## utanför bilden räknas posen var 6:e bildruta, i bild 22-40 m bort varannan och längre bort var 3:e, med den
## samlade tiden (fjädrarna är exakta, så ett större tidssteg ger samma rörelse). Nära och i bild: varje
## bildruta (var 14 m: på projektorn kan 30 Hz i armar och ben synas som ryck, och de flesta möten är under 15 m). Ragdollen och döden räknas alltid varje bildruta. lod = false stänger av det (mätverktygen).
var lod := true
var _lod_dt := 0.0
var _lod_k := -1
static var _fr_frame := -1
static var _fr_vp := 0
static var _fr_planes: Array[Plane] = []
static var _fr_cam := Vector3.INF


func _lod_every() -> int:
	if not is_inside_tree():
		return 1
	if not _ovl.is_empty() or _hitk > 0.02:
		return 1 # träffreaktionen (codex 1/1: fick annars hela det sparade tidssteget och började förbi toppen)
	var f := Engine.get_process_frames()
	var vp := get_viewport()
	if f != _fr_frame or vp.get_instance_id() != _fr_vp:
		_fr_frame = f
		_fr_vp = vp.get_instance_id()
		var cam := vp.get_camera_3d()
		_fr_planes = cam.get_frustum() if cam != null else ([] as Array[Plane])
		_fr_cam = cam.global_position if cam != null else Vector3.INF
	if _fr_cam == Vector3.INF:
		return 1
	var c := global_position + Vector3(0, 0.9, 0)
	var d := _fr_cam.distance_to(c)
	if d < 4.0:
		return 1
	for pl: Plane in _fr_planes:
		if pl.distance_to(c) > 1.3:
			return 6 # utanför bilden (med marginal för armar och ben)
	if d < 22.0:
		return 1
	return 2 if d < 40.0 else 3


func _process(delta: float) -> void:
	if _dead >= 0.0:
		_lod_dt = 0.0
		if not _rag.is_empty():
			_rag_step(delta)
		else:
			_die_step(delta)
		return
	# rotens fart och vridning mäts varje bildruta (codex 1/1: med detaljnivån blev steget mellan två mätningar
	# ibland över 0,5 m och räknades som ett hopp; ragdollen fick då ingen fart)
	if is_inside_tree():
		var gp := global_position
		if _lastp != Vector3.INF and delta > 0.0:
			var dp := gp - _lastp
			# (codex 1/1) ett hopp (bakåtspolningen flyttar den) är ingen fart
			_vroot = Vector3.ZERO if dp.length() > 0.5 else _vroot.lerp((dp / delta).limit_length(6.0), 0.7)
			var dy := wrapf(global_rotation.y - _lasty, -PI, PI)
			# (codex 1/1: en snäpp på 0,1 rad gav 1,8 rad/s på en bild: ett trippsteg) begränsad och jämnare
			_yaw_rate = 0.0 if absf(dy) > 0.6 else lerpf(_yaw_rate, clampf(dy / delta, -5.0, 5.0), 0.15)
		_lastp = gp
		_lasty = global_rotation.y
	if lod:
		_lod_dt += delta
		if _lod_k < 0:
			_lod_k = absi(get_instance_id()) % 6 # riggarna räknas inte alla på samma bildruta
		var every := _lod_every()
		if every > 1 and (Engine.get_process_frames() + _lod_k) % every != 0:
			return
		delta = minf(_lod_dt, 0.25)
		_lod_dt = 0.0
	# blicken sköts här (mjukt), inte i jägarens rigg (den slog om på en bild när spelaren kom bakom eller när
	# spelet slog på blicken)
	var lt: Variant = look_target
	look_target = null
	super(delta)
	look_target = lt
	var want_look := 0.0
	if lt != null and is_inside_tree():
		var lp: Vector3 = to_local(lt as Vector3)
		var la := atan2(lp.x, lp.z)
		# bakom den tittar den inte (vrider inte nacken ur led): blicken går tillbaka fram, mjukt
		want_look = clampf(la, -1.0, 1.0) * (1.0 - smoothstep(1.5, 2.3, absf(la)))
	_look_y = _sp("look", _look_y, want_look, 6.0, delta, -1.0, 1.0)
	(j["head"] as Node3D).rotation.y += _look_y * 0.8
	(j["chest"] as Node3D).rotation.y += _look_y * 0.2
	# armarna sträcks fram bara i rusningen och greppet (inte som en docka hela tiden); annars hänger de
	zw["arms"] = _sp("arms", zw["arms"], maxf(rage, 1.0 if zanim == "grab" else 0.0) if zanim in ["idle", "shamble", "grab"] else 0.0, 9.0, delta)
	# ner på golvet och upp igen: målet går först genom en snabbare fjäder, så rörelsen tar fart mjukt (1/1: från
	# stillhet fick fjädern full acceleration direkt, 90-140 m/s² i fötter och händer när den föll eller reste sig)
	var crawl_to := 1.0 if zanim in ["crawl", "lie"] else 0.0
	var lie_to := 1.0 if zanim == "lie" else 0.0
	if _fresh:
		# första bildrutan: ställningen börjar där den ska (en som lades ut liggande föll annars synligt ner)
		_fresh = false
		zw["crawl_t"] = crawl_to
		zw["crawl"] = crawl_to
		zw["lie_t"] = lie_to
		zw["lie"] = lie_to
	zw["crawl_t"] = _sp("crawl_t", float(zw.get("crawl_t", 0.0)), crawl_to, 20.0, delta)
	zw["crawl"] = _sp("crawl", zw["crawl"], zw["crawl_t"], 11.0, delta)
	zw["grab"] = _sp("grab", zw["grab"], 1.0 if zanim == "grab" else 0.0, 15.0, delta)
	zw["lie_t"] = _sp("lie_t", float(zw.get("lie_t", 0.0)), lie_to, 16.0, delta)
	zw["lie"] = _sp("lie", zw["lie"], zw["lie_t"], 9.0, delta)
	var hk := _spring(_hitk, _hitv, 0.0, 8.0, delta)
	_hitk = hk.x
	_hitv = hk.y
	var aw: float = zw["arms"]
	var cw: float = zw["crawl"]
	var gw: float = zw["grab"]
	var s := sin(phase)
	var tt := t + _sway
	_gait(float(w["walk"]) * (1.0 - cw))
	# hopsjunken: bålen framåt, huvudet på sned
	# träffen: hos en krypare bara ett ryck i bålen (1/1: bäckenet flyttades bakåt, och en liggande kropp gled då 15
	# cm längs golvet på en bildruta)
	(j["chest"] as Node3D).rotation.x += 0.22 * (1.0 - cw) - 0.6 * _hitk * (1.0 - 0.5 * cw)
	var lean := 1.0 if int(_sway * 100.0) % 2 == 0 else -1.0 # åt vilket håll kroppen hänger (per zombie)
	(j["head"] as Node3D).rotation.z += (0.25 * sin(tt * 0.7) + 0.32 * lean) * (1.0 - cw)
	(j["chest"] as Node3D).rotation.z += 0.1 * lean * (1.0 - cw)
	(j["head"] as Node3D).rotation.x += 0.15 * (1.0 - cw)
	(j["pelvis"] as Node3D).position.z -= 0.18 * _hitk * (1.0 - cw)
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
	_rage_w = _sp("rage", _rage_w, rage, 10.0, delta)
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
		# (1/1: knycken var ett hopp på en bild, upp till 0,5 rad, och såg ut som ett fel i bilden; nu ett snabbt
		# men mjukt ryck (ca 0,07 s upp), lite mindre, som släpper igen)
		_tw_goal = Vector2(float(h % 1000) / 500.0 - 1.0, float((h >> 10) % 1000) / 500.0 - 1.0) * Vector2(0.34, 0.28) * (0.6 + 0.6 * _rage_w)
		_tw_t = lerpf(2.4, 0.6, _rage_w) + float((h >> 20) % 9) * 0.12
	_tw_goal *= exp(-6.0 * delta)
	var twx := _spring(_tw.x, _tw_v.x, _tw_goal.x, 32.0, delta)
	var twy := _spring(_tw.y, _tw_v.y, _tw_goal.y, 32.0, delta)
	_tw = Vector2(twx.x, twy.x)
	_tw_v = Vector2(twx.y, twy.y)
	(j["head"] as Node3D).rotation.z += _tw.x * (1.0 - float(zw["lie"]))
	(j["head"] as Node3D).rotation.y += _tw.y * (1.0 - float(zw["lie"]))
	# käken hänger öppen, gapar vid ryck, vidöppen i rusningen (vrålet) och i greppet
	if j.has("jaw"):
		var open := 0.12 + 0.06 * sin(tt * 1.7) + 0.08 * float(w["walk"]) + absf(_tw.x) * 0.5
		# (31/12: högst ca 0,45: vidare än så sträcktes kinderna till väggar)
		open = lerpf(open, 0.4 + 0.05 * sin(tt * 13.0), _rage_w)
		open = maxf(open, 0.42 * gw)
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
			# (1/1: armen svepte bara 0,75 rad framför huvudet och benen låg isär i ett V: den gled fram som en
			# stålman. Nu når handen långt fram, tar i golvet och drar ända in under bröstet, armbågen viks.)
			var sx := -1.7
			var ex := -1.3
			var lift := 0.0
			if u < 0.4:
				# sträcks fram, handen lyfts över golvet
				var f := smoothstep(0.0, 1.0, u / 0.4)
				sx = lerpf(-1.7, -2.95, f)
				ex = lerpf(-1.3, -0.2, f)
				lift = sin(f * PI)
			else:
				# drar: handen i golvet, armen går bakåt in under bröstet, armbågen viks (handen stannar i golvet)
				var f := smoothstep(0.0, 1.0, (u - 0.4) / 0.6)
				sx = lerpf(-2.95, -1.7, f)
				ex = -0.2 - 1.1 * sin(f * PI * 0.5)
				roll += sg * sin(f * PI) * 0.22
			sx = lerpf(-2.55, sx, still)
			ex = lerpf(-0.6, ex, still)
			(j[side + "_shoulder"] as Node3D).rotation.x = lerpf((j[side + "_shoulder"] as Node3D).rotation.x, sx, cw)
			(j[side + "_shoulder"] as Node3D).rotation.z = lerpf((j[side + "_shoulder"] as Node3D).rotation.z, sg * (0.3 + 0.06 * lift * still), cw)
			(j[side + "_elbow"] as Node3D).rotation.x = lerpf((j[side + "_elbow"] as Node3D).rotation.x, ex, cw)
			# benen släpar efter, nästan ihop; det högra skjuter på (knät dras upp och sträcks) när den vänstra
			# handen drar, det vänstra släpar slappt
			var push := 0.0
			if side == "r":
				var ul := fposmod(phase / TAU, 1.0) # den vänstra armens cykel
				push = (sin(clampf((ul - 0.35) / 0.65, 0.0, 1.0) * PI) if ul > 0.35 else 0.0) * still
			(j[side + "_hip"] as Node3D).rotation.x = lerpf((j[side + "_hip"] as Node3D).rotation.x, 0.02 - 0.35 * push, cw)
			(j[side + "_hip"] as Node3D).rotation.z = lerpf((j[side + "_hip"] as Node3D).rotation.z, sg * (0.05 + 0.12 * push), cw)
			(j[side + "_knee"] as Node3D).rotation.x = lerpf((j[side + "_knee"] as Node3D).rotation.x, 0.1 + 0.9 * push, cw)
			(j[side + "_ankle"] as Node3D).rotation.x = lerpf((j[side + "_ankle"] as Node3D).rotation.x, 0.7, cw)
		(j["chest"] as Node3D).rotation.z += roll * cw
		(j["pelvis"] as Node3D).rotation.z += -roll * 0.4 * cw
		(j["head"] as Node3D).rotation.z += -roll * 0.6 * cw
		(j["head"] as Node3D).rotation.x += absf(roll) * 0.8 * cw # rycker upp med varje drag
	if clips and cw < 0.995 and not _data().is_empty():
		_clip_pose(delta, cw)
	elif not _ovl.is_empty() or not _vel.is_empty():
		# (codex 1/1) liggande: träffklippen spelas inte upp senare när den reser sig, och klippfjädrarnas farter
		# ligger inte kvar (de började annars med gammal fart)
		_ovl.clear()
		for key: String in _vel.keys():
			if key.begins_with("cw:"):
				_vel[key] = 0.0
		_vsm = speed / 1.6 # (codex 1/1: reste sig med farten den hade när den föll)
		_vel["vsm"] = 0.0
	_sync_body()
