extends RefCounted
## Spår som händelserna lämnar och som pågår en stund (motor): våta fotspår som kommer gående och torkar bort,
## föremål som kryper närmare när man inte ser dem, något som kravlar i väggen, ljus under en dörr med fötter,
## föremål som vänds mot en, en hand under sängen som dras in när ljuset träffar den. Regissören (dr) äger slumpen, världen, ljudet och platsen ("spot") som stegen delar;
## här finns bara spåren och deras förlopp. Steg: footprints, ceiling_prints, creep, face_all, in_wall, under_door.

const UNDER_DOOR = preload("res://engine/presentation/shaders/under_door.gdshader")
const SHEET = preload("res://engine/presentation/shaders/sheet.gdshader")
const FOOTPRINT = preload("res://engine/presentation/shaders/footprint.gdshader")
const HANDPRINT = preload("res://engine/presentation/shaders/handprint.gdshader")
const EYE_GLINT = preload("res://engine/presentation/shaders/eye_glint.gdshader")
const BALL = preload("res://engine/presentation/shaders/ball.gdshader")
const SHADOW_LIMB = preload("res://engine/presentation/shaders/shadow_limb.gdshader")
const Geo = preload("res://engine/presentation/geo.gd")
const Rng = preload("res://engine/core/rng.gd")

var dr: Node ## regissören
var _walks: Array = [] ## osynliga gångare som lämnar våta fotspår: {pts, i, next, every, sound, db0, db1}
var _creeps: Array = [] ## föremål som kryper närmare när man inte ser: {node, until, next, step, stop, sound, db, moves}
var _doorlights: Array = [] ## ljus under en stängd dörr med fötter som kommer: {mat, mi, t, s, ...}
var _crawls: Array = [] ## något som kravlar inuti väggen bredvid en: {left, s, next, every, sound, thump, knock, db}
var _drapes: Array = [] # kroppar under lakan (draped): {mi, phase, seen_s, unseen_s, left, ...}
var _shadows: Array = [] # skuggor som går genom lampans ljus (shadow_pass): {node, a, b, t, s}
var _grips: Array = [] # fingrar runt en dörrkant (door_fingers): {mi, a, b, t, out_s, hold, back_s}
var _eyes: Array = [] # ögon i mörkret (eyes): {node, mats, t, s, blinks, seen, seen_s, gone, sound, db}
var _balls: Array = [] # bollar som rullar fram (ball): {mi, a, b, t, roll_s, bounces, r, axis, life}
var _reaches: Array = [] # händer under sängar (reach): {mi, out, in, phase, seen_s, left, k, ...}
var _chain: Array = [] # lampor som slår till i tur och ordning (chain)
var _wet: Array = [] ## våta fotspår som torkar: [material, ålder, börjar torka, torkar på, nod]
var _hands: Array = [] ## handavtryck i taket som bleknar: [material, ålder, börjar blekna, bleknar på, nod, täckning]


## Varje bildruta (regissören anropar, även när slumpen är avstängd).
func tick(delta: float, cam: Camera3D) -> void:
	if not _walks.is_empty() or not _wet.is_empty() or not _hands.is_empty():
		_walk_prints(delta)
	if not _creeps.is_empty():
		_creep(delta, cam)
	if not _crawls.is_empty():
		_crawl(delta, cam)
	if not _doorlights.is_empty():
		_door_light(delta)
	if not _chain.is_empty():
		_chain_step(delta)
	if not _drapes.is_empty():
		_drape_step(delta, cam)
	if not _reaches.is_empty():
		_reach_step(delta, cam)
	if not _grips.is_empty():
		_grip_step(delta)
	if not _eyes.is_empty():
		_eyes_step(delta, cam)
	if not _balls.is_empty():
		_ball_step(delta, cam)
	if not _shadows.is_empty():
		_shadow_step(delta)


## Något kommer närmare genom lamporna (steget chain): föremål med effekten name som man ser framför sig
## (inom radius, ej skymda, på samma våning) slår till i tur och ordning, längst bort först, med every s
## mellan. Den närmaste slår alltid till vid samma tid (t + (max-1)*every), så händelsens övriga steg kan
## räknas från den. Ljud sound vid varje föremål, och step_sound (step_db) på golvet under det. Färre än min föremål: händelsen avbryts.
func chain(st: Dictionary, cam: Camera3D) -> void:
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var rad := float(st.get("radius", 22.0))
	var found: Array = []
	for nd in dr.targets.get(String(st["name"]), []):
		if not is_instance_valid(nd):
			continue
		var p: Vector3 = (nd as Node3D).global_position
		var dist := p.distance_to(eye)
		if dist > rad or absf(p.y - eye.y) > 2.2 or fwd.dot((p - eye).normalized()) < float(st.get("min_dot", 0.6)):
			continue
		if dr.ctx.structure.sight_blocked(eye, p - (p - eye).normalized() * 0.3):
			continue
		found.append([dist, nd])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var mx := int(st.get("max", 5))
	if found.size() > mx:
		found = found.slice(found.size() - mx)
	if found.size() < int(st.get("min", 2)):
		if dr.hlog:
			print("HAUNT chain: bara %d föremål i sikte, avbryter" % found.size())
		dr._abort = true
		return
	var every := float(st.get("every", 1.0))
	var t0 := every * float(mx - found.size())
	for i in found.size():
		_chain.append({"in": t0 + every * i, "node": found[i][1], "name": String(st["name"]), "hold": float(st.get("hold_s", 0.5)),
			"sound": String(st.get("sound", "")), "db": float(st.get("db", -8.0)), "step": String(st.get("step_sound", "")), "step_db": float(st.get("step_db", -10.0))})
	if dr.hlog:
		print("HAUNT chain %s: %d föremål, närmast %.1f m" % [st["name"], found.size(), float(found[-1][0])])


func _chain_step(delta: float) -> void:
	var cam := dr.get_viewport().get_camera_3d()
	var keep: Array = []
	for c in _chain:
		c["in"] = float(c["in"]) - delta
		if float(c["in"]) > 0.0:
			keep.append(c)
			continue
		var nd: Node = c["node"]
		if not is_instance_valid(nd):
			continue
		var env := {"audio": dr.audio, "rng": dr._rng, "ctx": dr.ctx, "cam": cam, "manifest": nd.get_meta("haunt_manifest", {}), "hold_s": float(c["hold"])}
		nd.set("busy", false)
		nd.haunt(String(c["name"]), env)
		if dr.hlog:
			print("HAUNT chain %s vid %s" % [nd.name, (nd as Node3D).global_position])
		if String(c["sound"]) != "":
			var at: Vector3 = (nd as Node3D).global_position
			dr.audio.play(String(c["sound"]), [at.x, at.y, at.z], float(c["db"]))
		if String(c["step"]) != "":
			# ett steg under lampan (något går under dem), lite tidigare än ljuset
			var sp: Vector3 = (nd as Node3D).global_position
			dr.audio.play(String(c["step"]), [sp.x, sp.y - 0.9, sp.z], float(c["step_db"]))
	_chain = keep


## Något kravlar i väggen (steget in_wall).
func in_wall(st: Dictionary) -> void:
	_crawls.append({"left": float(st.get("s", 8.0)), "s": float(st.get("s", 8.0)), "next": 0.0, "every": float(st.get("every", 0.5)),
		"sound": String(st.get("sound", "")), "thump": String(st.get("thump", "")), "knock": String(st.get("knock", "")),
		"db": float(st.get("db", -8.0)), "lead": float(st.get("lead_m", 3.0)), "side": 0.0})


## Målet kryper närmare när man inte ser det (steget creep).
func creep(st: Dictionary, cn: Node) -> void:
	if cn and is_instance_valid(cn) and cn is Node3D:
		_creeps.append({"node": cn, "until": dr._t + float(st.get("s", 60.0)), "next": float(st.get("gap", 2.0)), "gap": float(st.get("gap", 2.0)),
			"step": float(st.get("step_m", 0.55)), "stop": float(st.get("stop_m", 1.2)), "sound": String(st.get("sound", "")),
			"db": float(st.get("db", -16.0)), "face": bool(st.get("face", true)), "moves": 0})


## Våta fotspår av bara fötter som kommer gående mot en, ett i taget med blöta steg, och stannar framför en
## (två fötter bredvid varandra). Ingen syns. Spåren börjar så långt bort det går i blickens riktning (helst rakt
## fram, annars upp till 30 grader åt sidan), på golvet och fritt från väggar. Spåren torkar bort efter en stund.
## st: from_m [min, max], stop_m, every (s mellan stegen), sound, db [långt bort, nära], dry_after, dry_s.
func footprints(st: Dictionary, cam: Camera3D) -> void:
	if dr.world_root == null:
		return
	var eye := cam.global_position
	var feet_y: float = eye.y - (dr.player.eye_height() if dr.player else 1.65)
	var e2 := Vector2(eye.x, eye.z)
	var f3 := -cam.global_transform.basis.z
	var fw := Vector2(f3.x, f3.z).normalized()
	var rng_m: Array = st.get("from_m", [3.0, 7.0])
	var stop := float(st.get("stop_m", 0.6))
	var best_d := 0.0
	var best_dir := fw
	for k in 5:
		# rakt fram först, sedan växelvis åt sidorna (högst 30 grader: inom synfältet)
		var ang := deg_to_rad(15.0 * float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0))
		var dir := fw.rotated(ang)
		var d := stop
		while d < float(rng_m[1]):
			var q := e2 + dir * d
			if dr.ctx.structure.push_out(q, feet_y, 0.3, 1.8) != q or dr.ctx.structure.room_at(q.x, q.y, feet_y + 0.3).is_empty():
				break
			d += 0.1
		d -= 0.2
		# rakt fram vinner om det räcker; en sida måste vara klart längre
		if d > best_d + (1.5 if k > 0 else 0.0):
			best_d = d
			best_dir = dir
		if k == 0 and d >= float(rng_m[1]) - 0.3:
			break
	if best_d < float(rng_m[0]):
		if dr.hlog:
			print("HAUNT footprints: inget fritt golv (%.1f m)" % best_d)
		dr._abort = true
		return
	var floor_y := feet_y
	var room: Dictionary = dr.ctx.structure.room_at(eye.x, eye.z, feet_y + 0.3)
	if not room.is_empty():
		floor_y = float(room["y"])
	# stegen från långt bort mot en; foten pekar mot en, vänster och höger om gånglinjen
	var toward := -best_dir
	var side := Vector2(-toward.y, toward.x) # åt höger sett i gångriktningen
	var stride := 0.55
	var pts: Array = []
	var d2 := best_d
	var left: bool = dr._rng.randf() < 0.5
	while d2 > stop + 0.05:
		var c: Vector2 = e2 + best_dir * d2 + side * (-0.09 if left else 0.09) + Vector2(dr._rng.randf_range(-0.02, 0.02), dr._rng.randf_range(-0.02, 0.02))
		pts.append([Vector3(c.x, floor_y + 0.004, c.y), toward.rotated(dr._rng.randf_range(-0.12, 0.12) + (0.1 if left else -0.1)), left])
		left = not left
		d2 -= stride
	# den sista foten ställs bredvid den förra: den står still framför en
	var lastp: Array = pts[-1]
	var lc: Vector3 = lastp[0]
	var off := side * (-0.18 if lastp[2] else 0.18)
	pts.append([lc - Vector3(off.x, 0, off.y), toward.rotated(dr._rng.randf_range(-0.06, 0.06)), not lastp[2]])
	var db: Array = st.get("db", [-12.0, -3.0])
	_walks.append({"pts": pts, "i": 0, "next": 0.0, "every": float(st.get("every", 0.6)), "sound": String(st.get("sound", "")),
		"db0": float(db[0]), "db1": float(db[1]), "dry_after": float(st.get("dry_after", 12.0)), "dry_s": float(st.get("dry_s", 40.0))})
	if dr.hlog:
		print("HAUNT footprints: %d steg från %.1f m" % [pts.size(), best_d])


func _walk_prints(delta: float) -> void:
	for w in _walks:
		w["next"] = float(w["next"]) - delta
		if float(w["next"]) > 0.0:
			continue
		var pts: Array = w["pts"]
		var i := int(w["i"])
		var pt: Array = pts[i]
		var at: Vector3 = pt[0]
		var dir: Vector2 = pt[1]
		if String(w.get("kind", "")) == "hand":
			_put_hand(w, pt, i, (pts.size() - 1) as int)
			i += 1
			w["i"] = i
			w["next"] = (0.22 if i == pts.size() - 1 else float(w["every"]) * dr._rng.randf_range(0.8, 1.2))
			continue
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.12, 0.28) * dr._rng.randf_range(0.97, 1.05)
		mi.mesh = pm
		var sm := ShaderMaterial.new()
		sm.shader = FOOTPRINT
		sm.set_shader_parameter("size", pm.size)
		sm.set_shader_parameter("seed", float(i) * 0.37 + dr._rng.randf())
		sm.set_shader_parameter("left", 1.0 if pt[2] else 0.0)
		sm.set_shader_parameter("appear", 0.0)
		mi.material_override = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dr.world_root.add_child(mi)
		mi.global_position = at
		# planets -z (UV y = 0) är tårna: vänd det mot gångriktningen
		mi.rotation.y = atan2(-dir.x, -dir.y)
		_wet.append([sm, 0.0, float(w["dry_after"]), float(w["dry_s"]), mi])
		var k := float(i) / maxf(1.0, float(pts.size() - 1))
		if dr.audio and String(w["sound"]) != "":
			dr.audio.play(String(w["sound"]), [at.x, at.y + 0.05, at.z], lerpf(float(w["db0"]), float(w["db1"]), k))
		dr._spot = at + Vector3(0, 0.05, 0)
		dr._last_snd = dr._spot
		dr._last_snd_t = dr._t
		i += 1
		w["i"] = i
		# den sista foten ställs ner strax efter den förra (den stannar), annars i jämn takt med lite ojämnhet
		w["next"] = (0.28 if i == pts.size() - 1 else float(w["every"]) * dr._rng.randf_range(0.9, 1.12))
	_walks = _walks.filter(func(w2: Dictionary) -> bool: return int(w2["i"]) < (w2["pts"] as Array).size())
	for e in _wet:
		e[1] = float(e[1]) + delta
		var sm2: ShaderMaterial = e[0]
		sm2.set_shader_parameter("appear", clampf(float(e[1]) / 0.12, 0.0, 1.0))
		sm2.set_shader_parameter("dry", clampf((float(e[1]) - float(e[2])) / float(e[3]), 0.0, 1.0))
		if float(e[1]) > float(e[2]) + float(e[3]):
			(e[4] as Node).queue_free()
	_wet = _wet.filter(func(e2: Array) -> bool: return float(e2[1]) <= float(e2[2]) + float(e2[3]))
	for e in _hands:
		e[1] = float(e[1]) + delta
		var fade := clampf(float(e[1]) / 0.1, 0.0, 1.0) * (1.0 - clampf((float(e[1]) - float(e[2])) / float(e[3]), 0.0, 1.0))
		var col: Color = e[5]
		(e[0] as ShaderMaterial).set_shader_parameter("tint", Color(col.r, col.g, col.b, col.a * fade * 0.5)) # man ska skymta dem
		if float(e[1]) > float(e[2]) + float(e[3]):
			(e[4] as Node).queue_free()
	_hands = _hands.filter(func(e2: Array) -> bool: return float(e2[1]) <= float(e2[2]) + float(e2[3]))


## Något kryper i taket (steget ceiling_prints): smutsiga, fuktiga handavtryck dyker upp i taket ett i taget,
## vänster och höger, och kommer mot en från from_m bort tills de står stilla strax framför och ovanför
## (stop_m), två händer bredvid varandra. Ljud sound (ett blött klafs) vid varje hand. Sätter platsen "spot"
## (den sista handen), så att dropp och blickar därefter går upp mot den. Ingen plats i rummet: avbryts.
func ceiling_prints(st: Dictionary, cam: Camera3D) -> void:
	if dr.world_root == null:
		return
	var eye := cam.global_position
	var feet_y: float = eye.y - (dr.player.eye_height() if dr.player else 1.65)
	var room: Dictionary = dr.ctx.structure.room_near(eye.x, eye.z, feet_y + 0.3)
	if room.is_empty():
		dr._abort = true
		return
	var rc: Rect2 = (room["rect"] as Rect2).grow(-0.18)
	var e2 := Vector2(eye.x, eye.z)
	var f3 := -cam.global_transform.basis.z
	var fw := Vector2(f3.x, f3.z).normalized()
	var rng_m: Array = st.get("from_m", [2.5, 6.0])
	var stop := float(st.get("stop_m", 0.3))
	var best_d := 0.0
	var best_dir := fw
	for k in 7:
		var ang := deg_to_rad(20.0 * float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0))
		var dir := fw.rotated(ang)
		var d := stop
		while d < float(rng_m[1]) and rc.has_point(e2 + dir * d):
			d += 0.1
		d -= 0.15
		if d > best_d + (1.0 if k > 0 else 0.0):
			best_d = d
			best_dir = dir
	if best_d < float(rng_m[0]):
		if dr.hlog:
			print("HAUNT taket: för lite tak framför (%.1f m)" % best_d)
		dr._abort = true
		return
	var toward := -best_dir
	var side := Vector2(-toward.y, toward.x)
	var pts: Array = []
	var d2 := best_d
	var left: bool = dr._rng.randf() < 0.5
	var stride := float(st.get("stride_m", 0.42))
	while d2 > stop + 0.05:
		var c: Vector2 = e2 + best_dir * d2 + side * (0.16 if left else -0.16) + Vector2(dr._rng.randf_range(-0.03, 0.03), dr._rng.randf_range(-0.03, 0.03))
		# händerna pekar framåt och lite utåt, som när man drar sig fram; precis under takytan (valv, undertak)
		pts.append([Vector3(c.x, dr.ctx.structure.ceiling_at(c.x, c.y, feet_y + 0.3) - 0.008, c.y), toward.rotated(dr._rng.randf_range(-0.15, 0.15) + (0.3 if left else -0.3)), left])
		left = not left
		d2 -= stride
	var lastp: Array = pts[-1]
	var off := side * (0.32 if lastp[2] else -0.32)
	var lp: Vector3 = (lastp[0] as Vector3) - Vector3(off.x, 0, off.y)
	lp.y = dr.ctx.structure.ceiling_at(lp.x, lp.z, feet_y + 0.3) - 0.008
	pts.append([lp, toward.rotated(dr._rng.randf_range(-0.1, 0.1) + (0.3 if not lastp[2] else -0.3)), not lastp[2]])
	var db: Array = st.get("db", [-18.0, -8.0])
	var tint: Array = st.get("tint", [0.06, 0.045, 0.035, 1.0])
	if not is_finite((pts[0][0] as Vector3).y):
		dr._abort = true
		return
	_walks.append({"kind": "hand", "feet_y": feet_y, "pts": pts, "i": 0, "next": 0.0, "every": float(st.get("every", 0.5)), "sound": String(st.get("sound", "")),
		"db0": float(db[0]), "db1": float(db[1]), "dry_after": float(st.get("dry_after", 20.0)), "dry_s": float(st.get("dry_s", 30.0)),
		"tint": Color(tint[0], tint[1], tint[2], tint[3])})
	if dr.hlog:
		print("HAUNT taket: %d händer från %.1f m, taket %.2f" % [pts.size(), best_d, (pts[0][0] as Vector3).y])


func _put_hand(w: Dictionary, pt: Array, i: int, last: int) -> void:
	var at: Vector3 = pt[0]
	var dir: Vector2 = pt[1]
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.18, 0.3) * dr._rng.randf_range(0.95, 1.08) # stora händer, långa fingrar
	mi.mesh = qm
	var sm := ShaderMaterial.new()
	sm.shader = HANDPRINT
	sm.set_shader_parameter("size", qm.size)
	sm.set_shader_parameter("seed", float(i) * 3.7 + (0.0 if pt[2] else 1.3) + dr._rng.randf() * 20.0)
	sm.set_shader_parameter("smear", dr._rng.randf_range(0.15, 0.5))
	sm.set_shader_parameter("tint", Color(0, 0, 0, 0))
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dr.world_root.add_child(mi)
	# fyrkantens +y (fingrarna) längs krypriktningen, framsidan mot rummet: takytans normal (valvet lutar)
	var st: Object = dr.ctx.structure
	var fy0 := float(w["feet_y"]) + 0.3
	var gx: float = (st.ceiling_at(at.x + 0.05, at.z, fy0) - st.ceiling_at(at.x - 0.05, at.z, fy0)) / 0.1
	var gz: float = (st.ceiling_at(at.x, at.z + 0.05, fy0) - st.ceiling_at(at.x, at.z - 0.05, fy0)) / 0.1
	var fz := Vector3(gx, -1.0, gz).normalized()
	# (handavtryckets fingrar ligger mot fyrkantens -y sett från framsidan)
	var fy := -Vector3(dir.x, 0, dir.y)
	fy = (fy - fz * fy.dot(fz)).normalized()
	mi.global_transform = Transform3D(Basis(fy.cross(fz), fy, fz), at)
	_hands.append([sm, 0.0, float(w["dry_after"]), float(w["dry_s"]), mi, w["tint"]])
	var k := float(i) / maxf(1.0, float(last))
	if dr.audio and String(w["sound"]) != "":
		dr.audio.play(String(w["sound"]), [at.x, at.y - 0.05, at.z], lerpf(float(w["db0"]), float(w["db1"]), k))
	dr._spot = at - Vector3(0, 0.05, 0)
	dr._last_snd = dr._spot
	dr._last_snd_t = dr._t


## Ljus tänds bakom en stängd dörr och läcker ut på golvet under den. Steg där inne; skuggorna av två fötter
## kommer in i ljuset och stannar mitt framför dörren, på andra sidan. Står kvar. Ljuset slocknar tvärt.
## st: s (hela förloppet), walk_s (fötterna kommer), sound (steg där inne), db, light (styrka)
func under_door(st: Dictionary, di: int, cam: Camera3D) -> void:
	var d: Dictionary = dr.ctx.structure.doors[di]
	var h: Vector2 = d["hinge"]
	var l: Vector2 = (d["u"] as Vector2) * cos(float(d["theta"])) + (d["n"] as Vector2) * sin(float(d["theta"]))
	var w := float(d["w"])
	var nrm: Vector2 = d["n"]
	var eye := cam.global_position
	var mid := h + l * w * 0.5
	var side := 1.0 if (Vector2(eye.x, eye.z) - mid).dot(nrm) > 0.0 else -1.0
	var out := nrm * side
	var depth := 0.55
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, depth)
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = UNDER_DOOR
	sm.set_shader_parameter("width_m", w)
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dr.world_root.add_child(mi)
	var c := mid + out * (depth * 0.5 + 0.03)
	mi.global_position = Vector3(c.x, float(d["y0"]) + 0.006, c.y)
	# planets x längs dörren (UV.x), z utåt (UV.y = 0 på -z, alltså vid tröskeln)
	var bx := Vector3(l.x, 0, l.y)
	var bz := Vector3(out.x, 0, out.y)
	mi.global_basis = Basis(bx, Vector3.UP if bx.cross(Vector3.UP).dot(bz) > 0.0 else Vector3.DOWN, bz).orthonormalized()
	# fötterna kommer från den ena sidan
	var from: float = -0.3 if dr._rng.randf() < 0.5 else 1.3
	_doorlights.append({"mat": sm, "mi": mi, "t": 0.0, "s": float(st.get("s", 12.0)), "walk": float(st.get("walk_s", 4.0)),
		"from": from, "stop": 0.5 + dr._rng.randf_range(-0.08, 0.08), "light": float(st.get("light", 1.6)),
		"sound": String(st.get("sound", "")), "db": float(st.get("db", -12.0)), "next_step": 0.6,
		"at": Vector3(mid.x - out.x * 0.8, float(d["y0"]) + 0.1, mid.y - out.y * 0.8)})
	dr._spot = Vector3(mid.x, float(d["y0"]) + 1.2, mid.y)
	dr._last_snd = dr._spot
	dr._last_snd_t = dr._t
	if dr.hlog:
		print("HAUNT under_door %s vid %s" % [d.get("id", di), mi.global_position])


func _door_light(delta: float) -> void:
	for e in _doorlights:
		e["t"] = float(e["t"]) + delta
		var t := float(e["t"])
		var sm: ShaderMaterial = e["mat"]
		var walk := float(e["walk"])
		var s := float(e["s"])
		# ljuset tänds med ett ryck (en glödlampa), står, och slocknar tvärt på slutet
		var lit := float(e["light"]) * (smoothstep(0.0, 0.15, t) * (0.6 if t < 0.35 else 1.0)) * (0.0 if t > s - 0.05 else 1.0)
		sm.set_shader_parameter("light", lit)
		# fötterna: in efter en sekund, stegvis (en fot i taget), stannar mitt för dörren
		var k := clampf((t - 1.0) / walk, 0.0, 1.0)
		var pos := lerpf(float(e["from"]), float(e["stop"]), k)
		var stepk := floorf(k * 8.0)
		var lead := 0.06 * (1.0 if int(stepk) % 2 == 0 else -1.0) * (1.0 - k)
		var f1 := pos - 0.07 + lead
		var f2 := pos + 0.07 - lead
		sm.set_shader_parameter("feet", Vector2(f1, f2) if t > 1.0 else Vector2(-9.0, -9.0))
		if String(e["sound"]) != "" and dr.audio and t > 1.0 and k < 1.0:
			e["next_step"] = float(e["next_step"]) - delta
			if float(e["next_step"]) <= 0.0:
				var at: Vector3 = e["at"]
				dr.audio.play(String(e["sound"]), [at.x, at.y, at.z], float(e["db"]))
				e["next_step"] = walk / 8.0
		if t > s:
			(e["mi"] as Node).queue_free()
	_doorlights = _doorlights.filter(func(e2: Dictionary) -> bool: return float(e2["t"]) <= float(e2["s"]))


## Den närmaste väggytan runt fötterna inom reach: [punkt på ytan, normal ut ur väggen, väggens riktning] eller [].
func nearest_wall(feet: Vector3, reach: float) -> Array:
	var e2 := Vector2(feet.x, feet.z)
	var best: Array = []
	var bd := 1e9
	for k in 24:
		var a := TAU * float(k) / 24.0
		var dir := Vector2(cos(a), sin(a))
		var d := 0.15
		while d < reach and d < bd:
			var q := e2 + dir * d
			var po: Vector2 = dr.ctx.structure.push_out(q, feet.y, 0.03, 1.8)
			if po != q:
				var nw := (po - q).normalized()
				bd = d
				best = [po - nw * 0.03, nw, Vector2(-nw.y, nw.x)]
				break
			d += 0.05
	return best


## Något som kravlar inuti väggen bredvid en: rispningar och dunsar som kommer längs väggen mot en (eller
## följer med när man går), sist alldeles vid huvudet. Ett knack, sedan tyst.
func _crawl(delta: float, cam: Camera3D) -> void:
	var eye := cam.global_position
	var feet: Vector3 = eye - Vector3(0, dr.player.eye_height() if dr.player else 1.65, 0)
	for c in _crawls:
		c["left"] = float(c["left"]) - delta
		c["next"] = float(c["next"]) - delta
		if float(c["next"]) > 0.0:
			continue
		var w := nearest_wall(feet, 2.6)
		if w.is_empty():
			c["next"] = 0.3
			continue
		var hit: Vector2 = w[0]
		var tg: Vector2 = w[2]
		# från den sida man tittar bort ifrån (bakifrån längs väggen), närmare för varje stöt
		if float(c["side"]) == 0.0:
			var f3 := -cam.global_transform.basis.z
			c["side"] = -1.0 if Vector2(f3.x, f3.z).dot(tg) > 0.0 else 1.0
		var k := clampf(float(c["left"]) / float(c["s"]), 0.0, 1.0)
		var along := float(c["side"]) * float(c["lead"]) * k
		var h: float = 0.6 + 1.0 * (1.0 - k) + dr._rng.randf_range(-0.2, 0.2)
		var at := Vector3(hit.x + tg.x * along, feet.y + h, hit.y + tg.y * along)
		var last := float(c["left"]) <= 0.0
		if dr.audio:
			if last:
				if String(c["knock"]) != "":
					dr.audio.play(String(c["knock"]), [at.x, at.y, at.z], float(c["db"]) + 2.0)
			else:
				if String(c["sound"]) != "":
					dr.audio.play(String(c["sound"]), [at.x, at.y, at.z], float(c["db"]) + dr._rng.randf_range(-3.0, 1.0) + 3.0 * (1.0 - k))
				if String(c["thump"]) != "" and dr._rng.randf() < 0.3:
					dr.audio.play(String(c["thump"]), [at.x, at.y, at.z], float(c["db"]) - 8.0)
		dr._spot = at
		dr._last_snd = at
		dr._last_snd_t = dr._t
		# ojämn takt: stötar, och ibland en paus där det lyssnar
		c["next"] = float(c["every"]) * dr._rng.randf_range(0.6, 1.5) + (1.2 if dr._rng.randf() < 0.15 else 0.0)
		if dr.hlog:
			print("HAUNT in_wall %s %s" % ["knack" if last else "risp", at])
		if last:
			c["left"] = -99.0
	_crawls = _crawls.filter(func(c2: Dictionary) -> bool: return float(c2["left"]) > -50.0)


func face_all(st: Dictionary, cam: Camera3D) -> void:
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var rad := float(st.get("radius", 8.0))
	var n := 0
	for nd in dr.targets.get(String(st.get("name", "occupied")), []):
		if not is_instance_valid(nd) or not nd is Node3D:
			continue
		var p: Vector3 = (nd as Node3D).global_position
		if p.distance_to(eye) > rad or absf(p.y - (eye.y - 1.6)) > 1.5:
			continue
		var c := p + Vector3(0, 0.5, 0)
		if fwd.dot((c - eye).normalized()) > 0.45 and not dr.ctx.structure.sight_blocked(eye, c):
			continue
		# bara i rum man kan se in i härifrån (inte genom väggar): annars hittar man det aldrig
		if bool(st.get("same_room", true)) and dr.ctx.structure.sight_blocked(Vector3(eye.x, p.y + 0.9, eye.z), Vector3(p.x, p.y + 0.9, p.z)):
			continue
		var to := Vector2(eye.x - p.x, eye.z - p.z)
		(nd as Node3D).rotation.y = atan2(to.x, to.y) + dr._rng.randf_range(-0.08, 0.08)
		n += 1
	if dr.hlog:
		print("HAUNT face_all: %d vända mot en" % n)


func _creep(delta: float, cam: Camera3D) -> void:
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	for c in _creeps:
		var nd: Node3D = c["node"]
		if not is_instance_valid(nd):
			c["until"] = -1.0
			continue
		var p := nd.global_position
		var to := Vector2(eye.x - p.x, eye.z - p.z)
		var dist := to.length()
		var seen: bool = fwd.dot((p + Vector3(0, 0.5, 0) - eye).normalized()) > 0.5 and not dr.ctx.structure.sight_blocked(eye, p + Vector3(0, 0.5, 0))
		c["next"] = float(c["next"]) - delta
		if seen:
			# den som ser den får aldrig se den röra sig: vänta en stund efter att blicken lämnat den
			c["next"] = maxf(float(c["next"]), float(c["gap"]) * 0.6)
			continue
		if float(c["next"]) > 0.0 or dist <= float(c["stop"]) or dr._t > float(c["until"]):
			continue
		var stp := minf(float(c["step"]), dist - float(c["stop"]))
		var q := Vector2(p.x, p.z) + to.normalized() * stp
		var feet_y := p.y
		# aldrig in i eller genom en vägg: den glider längs väggen, och fastnar den stannar den där den står
		q = dr.ctx.structure.push_out(q, feet_y, 0.25, 1.2)
		if q.distance_to(Vector2(p.x, p.z)) < 0.08 or dr.ctx.structure.sight_blocked(p + Vector3(0, 0.6, 0), Vector3(q.x, p.y + 0.6, q.y), 0.0):
			if dr.hlog:
				print("HAUNT creep %s: fast" % nd.name)
			c["until"] = -1.0
			continue
		nd.global_position = Vector3(q.x, p.y, q.y)
		if c["face"]:
			# vänd mot en (lite snett: ingen ställer en stol exakt)
			nd.rotation.y = atan2(to.x, to.y) + dr._rng.randf_range(-0.15, 0.15)
		if String(c["sound"]) != "" and dr.audio:
			dr.audio.play(String(c["sound"]), [q.x, p.y + 0.3, q.y], float(c["db"]))
		c["moves"] = int(c["moves"]) + 1
		dr._last_snd = Vector3(q.x, p.y + 0.5, q.y)
		dr._last_snd_t = dr._t
		c["next"] = float(c["gap"]) * dr._rng.randf_range(0.8, 1.6)
		if dr.hlog:
			print("HAUNT creep %s: %.1f m kvar" % [nd.name, dist - stp])
	_creeps = _creeps.filter(func(c2: Dictionary) -> bool: return dr._t <= float(c2["until"]))


## Någon ligger under ett lakan på målet (steget draped): lokalt på målet ligger kroppen längs z med huvudet
## mot -z, ovanpå at_y. Fas 0 ligger, 1 sitter upp, 2 borta (lakanet platt, ligger kvar). Byter bara när man
## inte ser: först efter att man har sett den en stund.
func draped(st: Dictionary, nd: Node, cam: Camera3D) -> void:
	if nd == null or not is_instance_valid(nd) or not (nd is Node3D):
		dr._abort = true
		return
	var w := float(st.get("width", 0.92))
	var l := float(st.get("length", 1.9))
	var seed: int = (dr._rng as RandomNumberGenerator).randi() % 1000
	var mi := MeshInstance3D.new()
	mi.mesh = _drape_mesh(w, l, 0, seed)
	var m := ShaderMaterial.new()
	m.shader = SHEET
	mi.material_override = m
	mi.position = Vector3(0, float(st.get("at_y", 0.58)), 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(nd as Node3D).add_child(mi)
	_drapes.append({"mi": mi, "phase": 0, "seen_s": 0.0, "unseen_s": 0.0, "left": float(st.get("s", 90.0)), "w": w, "l": l, "seed": seed,
		"sit": String(st.get("sit_sound", "")), "gone": String(st.get("gone_sound", "")), "db": float(st.get("db", -12.0))})
	var at := mi.global_position
	dr._spot = at
	if dr.hlog:
		print("HAUNT lakan på %s vid %s" % [nd.name, at])


func _drape_step(delta: float, cam: Camera3D) -> void:
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var keep: Array = []
	for d in _drapes:
		var mi: MeshInstance3D = d["mi"]
		if not is_instance_valid(mi):
			continue
		var p := mi.global_position + Vector3(0, 0.25, 0)
		var seen: bool = fwd.dot((p - eye).normalized()) > 0.55 and eye.distance_to(p) < 14.0 and not dr.ctx.structure.sight_blocked(eye, p)
		d["left"] = float(d["left"]) - delta
		if seen:
			d["seen_s"] = float(d["seen_s"]) + delta
			d["unseen_s"] = 0.0
		else:
			d["unseen_s"] = float(d["unseen_s"]) + delta
		var ph := int(d["phase"])
		var turn: bool = not seen and float(d["unseen_s"]) > 0.35 and (float(d["seen_s"]) > (1.0 if ph == 0 else 0.6) or float(d["left"]) < 0.0)
		if ph < 2 and turn:
			ph += 1 if float(d["left"]) >= 0.0 else 2 - ph
			d["phase"] = ph
			d["seen_s"] = 0.0
			# den som sitter upp vrider överkroppen mot en (ansiktet åt fotändan, +z)
			var twist := 0.0
			if ph == 1:
				var to: Vector3 = mi.global_transform.affine_inverse() * eye
				twist = clampf(atan2(to.x, to.z), -1.2, 1.2)
			mi.mesh = _drape_mesh(float(d["w"]), float(d["l"]), ph, int(d["seed"]), twist)
			var snd := String(d["sit"]) if ph == 1 else String(d["gone"])
			if snd != "":
				dr.audio.play(snd, [p.x, p.y, p.z], float(d["db"]))
				dr._last_snd = p
				dr._last_snd_t = dr._t
			if dr.hlog:
				print("HAUNT lakan: %s" % ("sitter upp" if ph == 1 else "borta"))
		keep.append(d)
	_drapes = keep


## Lakanet över en kropp: ett rutnät över sängen som vilar på kroppens form (huvud, bröst, höfter, ben, fötter
## med tårna uppåt), spänt mellan dem som tyg och hänger ner över kanterna. pose 0 ligger, 1 sitter (överkroppen
## vriden upp kring höften), 2 ingen kropp (platt med veck).
static func _drape_mesh(w: float, l: float, pose: int, seed: int, turn := 0.0) -> ArrayMesh:
	var rs := RandomNumberGenerator.new()
	rs.seed = seed
	var nx := 26
	var nz := 52
	var ox := w * 0.5 + 0.24
	var oz0 := -l * 0.5 - 0.08
	var oz1 := l * 0.5 + 0.14
	var hs := PackedFloat32Array()
	hs.resize((nx + 1) * (nz + 1))
	var body := PackedFloat32Array()
	body.resize(hs.size())
	var inside := PackedByteArray()
	inside.resize(hs.size())
	var shapes: Array = [] # [cx, cz, rx, rz, top]
	if pose != 2:
		var sc := l / 1.9
		# huvud, bröst, mage, höfter, lår, smalben, fötter (tårna upp), armarna längs sidorna
		shapes = [[0.0, -0.75 * sc, 0.085, 0.1, 0.16], [0.0, -0.47 * sc, 0.2, 0.17 * sc, 0.15], [0.0, -0.21 * sc, 0.17, 0.15 * sc, 0.11],
			[0.0, 0.02 * sc, 0.19, 0.14 * sc, 0.12], [-0.085, 0.3 * sc, 0.075, 0.22 * sc, 0.095], [0.085, 0.3 * sc, 0.075, 0.22 * sc, 0.095],
			[-0.08, 0.62 * sc, 0.06, 0.2 * sc, 0.075], [0.08, 0.62 * sc, 0.06, 0.2 * sc, 0.075],
			[-0.1, 0.84 * sc, 0.065, 0.075, 0.12], [0.1, 0.84 * sc, 0.065, 0.075, 0.12],
			[-0.25, -0.25 * sc, 0.05, 0.3 * sc, 0.07], [0.25, -0.25 * sc, 0.05, 0.3 * sc, 0.07]]
	var hip_z := 0.04 * l / 1.9
	if pose == 1:
		# sitter: bara benen ligger kvar under lakanet; överkroppen blir ett eget tygstycke (_sit_drape)
		shapes = shapes.filter(func(sh: Array) -> bool: return float(sh[1]) > hip_z + 0.05)
	for j in nz + 1:
		for i in nx + 1:
			var x := lerpf(-ox, ox, float(i) / nx)
			var z := lerpf(oz0, oz1, float(j) / nz)
			var k := j * (nx + 1) + i
			var bh := 0.0
			for sh in shapes:
				var dx := (x - float(sh[0])) / float(sh[2])
				var dz := (z - float(sh[1])) / float(sh[3])
				var q := 1.0 - dx * dx - dz * dz
				if q > 0.0:
					bh = maxf(bh, float(sh[4]) * pow(q, 0.4)) # flat ovansida (en kropp, inte klot)
			body[k] = bh
			var ins := absf(x) <= w * 0.5 and z >= -l * 0.5 and z <= l * 0.5
			inside[k] = 1 if ins else 0
			# utanför sängen hänger tyget ner (med lite veck), annars ligger det på madrassen
			var over := maxf(absf(x) - w * 0.5, 0.0) + maxf(z - l * 0.5, 0.0) + maxf(-l * 0.5 - z, 0.0)
			hs[k] = 0.012 + bh if ins else -over * 1.6 + 0.01
	# tyget spänns mellan kroppens toppar (avspänning: aldrig under kroppen, sjunker mellan stöden)
	for it in 40:
		for j in range(1, nz):
			for i in range(1, nx):
				var k := j * (nx + 1) + i
				if inside[k] == 0:
					continue
				var avg := (hs[k - 1] + hs[k + 1] + hs[k - nx - 1] + hs[k + nx + 1]) * 0.25
				hs[k] = maxf(body[k] + 0.012, avg - 0.0035)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var j0 := 0
	if pose == 1:
		# lakanets huvudända har följt med överkroppen upp: rutnätet börjar vid höften
		j0 = clampi(int((hip_z + 0.02 - oz0) / (oz1 - oz0) * nz), 0, nz - 1)
	for j in range(j0, nz + 1):
		for i in nx + 1:
			var x := lerpf(-ox, ox, float(i) / nx)
			var z := lerpf(oz0, oz1, float(j) / nz)
			var k := j * (nx + 1) + i
			var y := hs[k]
			# veck: mjuka vågor i tyget, mest där det hänger och där det är platt
			y += sin(x * 23.0 + z * 7.0 + float(seed)) * 0.004 + sin(z * 17.0 - x * 5.0) * 0.003
			if inside[k] == 0:
				x += sin(z * 14.0 + float(seed)) * 0.012 * minf(-y * 4.0, 1.0) * signf(x)
			var v := Vector3(x, y, z)
			st.set_uv(Vector2(float(i) / nx, float(j) / nz))
			st.add_vertex(v)
	for j in nz - j0:
		for i in nx:
			var a0 := j * (nx + 1) + i
			st.add_index(a0)
			st.add_index(a0 + 1)
			st.add_index(a0 + nx + 1)
			st.add_index(a0 + 1)
			st.add_index(a0 + nx + 2)
			st.add_index(a0 + nx + 1)
	st.generate_normals()
	var mesh := st.commit()
	if pose == 1:
		_sit_drape(mesh, Vector3(0, 0, hip_z - 0.14), seed, turn)
	return mesh


## Överkroppen som sitter upp under lakanet: tyget faller från huvudet över axlarna och ner runt kroppen och
## lägger sig i en vid kjol på madrassen. Elliptiska ringar uppifrån och ner (bredare över axlarna än djupt),
## hängande veck under axlarna. Ansiktet åt +z, huvudet lite framåtlutat.
static func _sit_drape(mesh: ArrayMesh, c: Vector3, seed: int, turn := 0.0) -> void:
	var na := 40
	var nh := 30
	var top := 0.86
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in nh + 1:
		var u := float(k) / nh # 0 = toppen av huvudet, 1 = nere på madrassen
		var h := top * (1.0 - u)
		var rx: float
		var rz: float
		if h > 0.66:
			var q := clampf((top - h) / 0.2, 0.0, 1.0)
			rx = 0.098 * sqrt(q * (2.0 - q))
			rz = 0.112 * sqrt(q * (2.0 - q))
		elif h > 0.57:
			# från hakan spänns tyget kort och brant ut till axlarna (ingen hals syns): en tydlig axellinje
			var w := (0.66 - h) / 0.09
			rx = lerpf(0.098, 0.25, sqrt(clampf(w, 0.0, 1.0)))
			rz = lerpf(0.112, 0.165, w)
		else:
			# rakt ner från axlarna över armarna, och sist ut i en kjol på madrassen
			var f := smoothstep(0.14, 0.0, h)
			rx = 0.25 + 0.012 * sin(PI * clampf((0.57 - h) / 0.45, 0.0, 1.0)) + 0.16 * f
			rz = 0.165 - 0.02 * sin(PI * clampf((0.57 - h) / 0.4, 0.0, 1.0)) + 0.2 * f
		# lite framåtböjd: ryggen kröker sig framåt från midjan och huvudet hänger fram
		var lean := 0.06 * smoothstep(0.25, 0.6, h) + 0.06 * smoothstep(0.6, 0.82, h)
		for a in na + 1:
			var th := TAU * float(a) / na
			var fold := 1.0 + (0.07 * sin(th * 7.0 + float(seed)) + 0.04 * sin(th * 13.0 + h * 9.0)) * smoothstep(0.6, 0.15, h)
			# ansiktet trycker genom tyget: näsa och haka framåt (+z), och armarna som raka veck längs sidorna
			var front := maxf(0.0, sin(th))
			var face := 0.03 * pow(front, 10.0) * exp(-pow((h - 0.755) / 0.03, 2.0)) + 0.018 * pow(front, 4.0) * exp(-pow((h - 0.69) / 0.025, 2.0))
			var arm := 0.025 * exp(-pow((absf(cos(th)) - 0.97) / 0.05, 2.0)) * smoothstep(0.57, 0.5, h) * smoothstep(0.1, 0.25, h)
			# överkroppen vrids mot betraktaren (mer uppåt, höfterna står kvar)
			var tw := turn * smoothstep(0.1, 0.6, h)
			var v := c + Basis(Vector3.UP, tw) * Vector3(cos(th) * (rx * fold + arm), h, sin(th) * (rz * fold + face) + lean)
			st.set_uv(Vector2(float(a) / na, u))
			st.add_vertex(v)
	for k in nh:
		for a in na:
			var i0 := k * (na + 1) + a
			st.add_index(i0)
			st.add_index(i0 + na + 1)
			st.add_index(i0 + 1)
			st.add_index(i0 + 1)
			st.add_index(i0 + na + 1)
			st.add_index(i0 + na + 2)
	st.generate_normals()
	st.commit(mesh)


## Fingrar runt dörrkanten (steget door_fingers): på andra sidan ett dörrblad som står på glänt griper en hand om
## bladets fria kant, i huvudhöjd. Fingrarna kryper sakta fram runt kanten (out_s), ligger kvar (hold) och dras
## undan snabbt (sound). Ingen kropp syns: bara fyra fingrar runt kanten och en tumme. grip_sound: när de griper tag.
func door_fingers(st: Dictionary, di: int, cam: Camera3D) -> void:
	var doors: Array = dr.ctx.structure.doors
	if di < 0 or di >= doors.size() or dr.world_root == null:
		dr._abort = true
		return
	var d: Dictionary = doors[di]
	var ld: Vector2 = (d["u"] as Vector2) * cos(float(d["theta"])) + (d["n"] as Vector2) * sin(float(d["theta"]))
	var edge: Vector2 = (d["hinge"] as Vector2) + ld * float(d["w"])
	var nl := Vector2(-ld.y, ld.x)
	var cam2 := Vector2(cam.global_position.x, cam.global_position.z)
	var side := 1.0 if (cam2 - edge).dot(nl) >= 0.0 else -1.0
	var x3 := Vector3(ld.x, 0, ld.y)
	var toward := Vector3(nl.x, 0, nl.y) * side # mot kameran
	var y3 := -toward # fingrarna kröks mot -y: runt kanten mot en
	var z3 := x3.cross(y3)
	var rng: RandomNumberGenerator = dr._rng
	var hy := float(d["y0"]) + rng.randf_range(1.45, 1.7)
	var mi := MeshInstance3D.new()
	mi.mesh = _hand_mesh(rng.randi() % 1000)
	mi.material_override = _limb_material(float(st.get("erode", 0.55)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dr.world_root.add_child(mi)
	# handflatan bakom bladet (bortre sidan), fingertopparna sticker fram runt kanten
	# (krökningen djupare än för handen på golvet: fingertopparna ska nå runt bladet till ens sida)
	var shown := Vector3(edge.x, hy, edge.y) - x3 * 0.125 - toward * 0.03
	var hidden := shown - x3 * 0.2
	mi.global_transform = Transform3D(Basis(x3, y3 * 1.9, z3), hidden)
	d["vel"] = 0.0
	_grips.append({"mi": mi, "a": hidden, "b": shown, "t": 0.0, "out_s": float(st.get("out_s", 1.8)),
		"hold": float(st.get("hold", 2.2)), "back_s": 0.18, "sound": String(st.get("sound", "")), "db": float(st.get("db", -10.0)), "done": false,
		"grip_sound": String(st.get("grip_sound", "")), "gripped": false})
	if String(st.get("grip_sound", "")) != "":
		dr.audio.require([String(st["grip_sound"])])
	dr._spot = shown
	if dr.hlog:
		print("HAUNT fingrar runt dörr %s vid %s" % [d["id"], shown])


func _grip_step(delta: float) -> void:
	var keep: Array = []
	for g in _grips:
		var mi: MeshInstance3D = g["mi"]
		if not is_instance_valid(mi):
			continue
		g["t"] = float(g["t"]) + delta
		var t := float(g["t"])
		var out_s := float(g["out_s"])
		var hold := float(g["hold"])
		var a: Vector3 = g["a"]
		var b: Vector3 = g["b"]
		if t < out_s:
			# fram i små ryck, fingrarna först
			var k := t / out_s
			k = k - sin(k * TAU * 3.0) / (TAU * 3.0) * 0.8
			mi.global_position = a.lerp(b, clampf(k, 0.0, 1.0))
		elif t < out_s + hold:
			if not g["gripped"]:
				g["gripped"] = true
				if String(g["grip_sound"]) != "":
					dr.audio.play(String(g["grip_sound"]), [b.x, b.y, b.z], float(g["db"]) - 2.0)
			mi.global_position = b + Vector3(0, sin(t * 7.0) * 0.002, 0)
		else:
			if not g["done"]:
				g["done"] = true
				if String(g["sound"]) != "":
					dr.audio.play(String(g["sound"]), [b.x, b.y, b.z], float(g["db"]))
			var k2 := (t - out_s - hold) / float(g["back_s"])
			mi.global_position = b.lerp(a - (b - a) * 0.5, clampf(k2 * k2, 0.0, 1.0))
			if k2 >= 1.0:
				mi.queue_free()
				continue
		keep.append(g)
	_grips = keep


## Ögon i mörkret (steget eyes): längst bort i blickens riktning (ahead_m, eller där sikten tar slut) står något
## i huvudhöjd (h över golvet) som bara syns som två ögon som kastar tillbaka ficklampans ljus. De lyser bara när
## lampan träffar dem; de blinkar vid tiderna blinks. Har man lyst rakt på dem i seen_s s blinkar de en sista gång
## och är borta (ljudet sound där de var). Annars släcks de efter s s. Sätter platsen "spot".
func eyes(st: Dictionary, cam: Camera3D) -> void:
	if dr.world_root == null:
		dr._abort = true
		return
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		dr._abort = true
		return
	fwd = fwd.normalized()
	var want := float(st.get("ahead_m", 9.0))
	var d := 0.6
	while d < want:
		if dr.ctx.structure.sight_blocked(eye, eye + fwd * (d + 0.4)):
			break
		d += 0.2
	if d < float(st.get("min_m", 3.5)):
		if dr.hlog:
			print("HAUNT ögon: bara %.1f m fritt framåt, avbryter" % d)
		dr._abort = true
		return
	var floor_y: float = eye.y - (dr.player.eye_height() if dr.player and dr.player.has_method("eye_height") else 1.65)
	var side := Vector3(-fwd.z, 0, fwd.x)
	var rng: RandomNumberGenerator = dr._rng
	d = maxf(d - 0.55, 0.6) # kroppen bakom ögonen ska rymmas framför väggen
	var at := eye + fwd * d
	at.y = floor_y + float(st.get("h", 1.58))
	# lite åt sidan, men aldrig in i en sidovägg: kroppen (axlarna) ska ha fritt omkring sig
	var off := rng.randf_range(-0.3, 0.3)
	for k in 6:
		var c := at + side * off
		if not dr.ctx.structure.sight_blocked(c - side * 0.32, c + side * 0.32) and not dr.ctx.structure.sight_blocked(eye, c):
			break
		off *= -0.5 if k % 2 == 0 else 1.0
		if k >= 3:
			off = 0.0
	at += side * off
	# möbler (en panna, ett skåp) i vägen: närmare, tills sikten är fri (väggarna har vi redan kollat)
	var hit := objects_on_line(eye, at)
	while hit >= 0.0 and at.distance_to(eye) > float(st.get("min_m", 3.5)):
		at = eye + (at - eye) * maxf(0.5, hit - 0.08)
		hit = objects_on_line(eye, at)
	if hit >= 0.0:
		if dr.hlog:
			print("HAUNT ögon: föremål i vägen, avbryter")
		dr._abort = true
		return
	d = at.distance_to(eye)
	var nd := Node3D.new()
	dr.world_root.add_child(nd)
	nd.global_position = at
	var mats: Array = []
	# lite snett: huvudet på sned (det ena ögat högre), avståndet som en människas
	var tilt := rng.randf_range(-0.35, 0.35)
	for sx in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.07, 0.07)
		mi.mesh = qm
		var m := ShaderMaterial.new()
		m.shader = EYE_GLINT
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nd.add_child(mi)
		mi.global_position = at + side * sx * 0.032 + Vector3(0, sx * sin(tilt) * 0.032, 0)
		mats.append(m)
	# kroppen: en nästan osynlig, rykande mörk form bakom ögonen (body_cloud), så att de inte svävar mot en ljus vägg
	var body: Node3D = null
	if st.get("body", true) and dr._figure_script != null:
		body = dr._figure_script.new()
		dr.world_root.add_child(body)
		# ögonen sitter på huvudets framsida: kroppen bakom (huvudet är framåtböjt och ~1.83 m upp på figuren)
		var bp := at + fwd * 0.4
		bp.y = at.y - 1.83
		body.global_position = bp
		body.look_at(bp - fwd, Vector3.UP, true)
		var fm: Variant = body.get("_mat")
		if fm != null:
			(fm as ShaderMaterial).set_shader_parameter("cloud", float(st.get("body_cloud", 0.9)))
			(fm as ShaderMaterial).set_shader_parameter("rim_k", 0.0)
	_eyes.append({"node": nd, "body": body, "mats": mats, "t": 0.0, "s": float(st.get("s", 8.0)), "blinks": st.get("blinks", [1.6]),
		"seen": 0.0, "seen_s": float(st.get("seen_s", 0.9)), "gone": -1.0, "sound": String(st.get("sound", "")), "db": float(st.get("db", -12.0)),
		"lit": 0.0})
	if String(st.get("sound", "")) != "":
		dr.audio.require([String(st["sound"])])
	dr._spot = at
	if dr.hlog:
		print("HAUNT ögon %.1f m bort vid %s" % [d, at])


## En boll rullar fram ur mörkret (steget ball): längst bort där man ser (from_m, eller där sikten tar slut) kommer en
## gammal gummiboll studsande (som om någon kastat den), studsarna allt lägre och tätare, och rullar sedan fram och
## stannar en bit framför en (stop_m). Studsarnas ljud (bounce_sound, samma tidsschema: gap_s, gap_k) och rullandets
## (roll_sound). Bollen ligger kvar en stund (life s) och tas bort när man inte ser den. Sätter platsen "spot" (där den
## kommer ifrån).
func ball(st: Dictionary, cam: Camera3D) -> void:
	if dr.world_root == null:
		dr._abort = true
		return
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		dr._abort = true
		return
	fwd = fwd.normalized()
	var want := float(st.get("from_m", 8.0))
	# den längsta fria sikten nära blickriktningen (blicken, eller längs korridoren om man råkar titta på en vägg)
	var best_d := 0.0
	var best_f := fwd
	var cands: Array = [fwd]
	for ax in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		if (ax as Vector3).dot(fwd) > 0.45:
			cands.append(ax)
	for cf in cands:
		var dd := 0.6
		while dd < want:
			if dr.ctx.structure.sight_blocked(eye, eye + (cf as Vector3) * (dd + 0.4)):
				break
			dd += 0.2
		if dd > best_d + 0.5:
			best_d = dd
			best_f = cf
	var d := best_d
	fwd = best_f
	var stop_m := float(st.get("stop_m", 1.3))
	if d < stop_m + 2.5:
		if dr.hlog:
			print("HAUNT boll: bara %.1f m fritt framåt, avbryter" % d)
		dr._abort = true
		return
	var floor_y: float = eye.y - (dr.player.eye_height() if dr.player and dr.player.has_method("eye_height") else 1.65)
	var r := float(st.get("radius", 0.09))
	var rng: RandomNumberGenerator = dr._rng
	var side := Vector3(-fwd.z, 0, fwd.x)
	var a := eye + fwd * (d - 0.3) + side * rng.randf_range(-0.3, 0.3)
	a.y = floor_y + r
	var b := eye + fwd * stop_m + side * rng.randf_range(-0.25, 0.25)
	b.y = floor_y + r
	if String(st.get("from", "ahead")) == "behind":
		# bakifrån: den studsar bakom en, rullar förbi fötterna och ut i mörkret framför, stannar där
		var back := 0.6
		while back < 4.0 and not dr.ctx.structure.sight_blocked(eye, eye - fwd * (back + 0.4)):
			back += 0.2
		if back < 2.0:
			dr._abort = true
			return
		a = eye - fwd * (back - 0.3) + side * rng.randf_range(0.15, 0.3)
		a.y = floor_y + r
		b = eye + fwd * minf(d - 0.5, float(st.get("out_m", 5.0))) + side * rng.randf_range(-0.3, 0.1)
		b.y = floor_y + r
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 24
	sm.rings = 12
	mi.mesh = sm
	var m := ShaderMaterial.new()
	m.shader = BALL
	m.set_shader_parameter("seed", rng.randf() * 10.0)
	m.set_shader_parameter("beach", 1.0 if String(st.get("look", "")) == "beach" else 0.0)
	mi.material_override = m
	dr.world_root.add_child(mi)
	mi.global_position = a + Vector3(0, float(st.get("drop_m", 0.55)), 0)
	# studsarna: samma schema som ljudet (sound.ball_bounce: gap_s, gap_k)
	var gap := float(st.get("gap_s", 0.46))
	var bounces: Array = []
	var tb := 0.0
	for k in int(st.get("count", 6)):
		bounces.append([tb, gap])
		tb += gap
		gap *= float(st.get("gap_k", 0.7))
	var roll_s := float(st.get("roll_s", 2.6))
	_balls.append({"mi": mi, "a": a, "b": b, "t": -0.0001, "bounce_t": tb, "bounces": bounces, "roll_s": roll_s, "r": r,
		"axis": side, "dist": a.distance_to(b), "life": float(st.get("life", 40.0)), "drop": float(st.get("drop_m", 0.55)),
		"roll_sound": String(st.get("roll_sound", "")), "rolled": false, "db": float(st.get("db", -6.0))})
	var snd := String(st.get("bounce_sound", ""))
	if snd != "":
		dr.audio.require([snd])
		dr.audio.play(snd, [a.x, a.y, a.z], float(st.get("db", -6.0)))
	if String(st.get("roll_sound", "")) != "":
		dr.audio.require([String(st["roll_sound"])])
	dr._spot = (b if String(st.get("from", "ahead")) == "behind" else a) + Vector3(0, 0.25, 0) # framför: där den kommer ifrån; bakifrån: dit den rullar
	if dr.hlog:
		print("HAUNT boll (%s) från %s till %s" % [String(st.get("from", "ahead")), str(a.snapped(Vector3.ONE * 0.1)), str(b.snapped(Vector3.ONE * 0.1))])


func _ball_step(delta: float, cam: Camera3D) -> void:
	var keep: Array = []
	for e in _balls:
		var mi: MeshInstance3D = e["mi"]
		if not is_instance_valid(mi):
			continue
		e["t"] = float(e["t"]) + delta
		var t := float(e["t"])
		var a: Vector3 = e["a"]
		var b: Vector3 = e["b"]
		var tb := float(e["bounce_t"])
		var total := tb + float(e["roll_s"])
		# hur långt den kommit: studsarna tar en tredjedel av vägen, sedan rullar den och saktar in (kvadratiskt)
		var k := 0.0
		if t < tb:
			k = 0.33 * t / tb
		else:
			var u := clampf((t - tb) / float(e["roll_s"]), 0.0, 1.0)
			k = 0.33 + 0.67 * (1.0 - (1.0 - u) * (1.0 - u))
			if not e["rolled"]:
				e["rolled"] = true
				if String(e["roll_sound"]) != "":
					var mid := a.lerp(b, 0.6)
					dr.audio.play(String(e["roll_sound"]), [mid.x, mid.y, mid.z], float(e["db"]) - 4.0)
		var pos := a.lerp(b, k)
		# höjden: parabler mellan studsarna, var och en lägre (höjden går med tiden i kvadrat)
		var h := 0.0
		if t < tb:
			for bo in e["bounces"]:
				var t0 := float(bo[0])
				var g := float(bo[1])
				if t >= t0 and t < t0 + g:
					var x := (t - t0) / g
					h = 4.0 * x * (1.0 - x) * (g / 0.46) * (g / 0.46) * float(e["drop"])
			if t < 0.0001:
				h = float(e["drop"])
		var prev := mi.global_position
		mi.global_position = pos + Vector3(0, h, 0)
		# rullar: vrid runt sidoaxeln efter hur långt den gått
		var moved := Vector2(pos.x - prev.x, pos.z - prev.z).length()
		if moved > 0.0001:
			mi.global_rotate(e["axis"] as Vector3, -moved / float(e["r"]))
		e["life"] = float(e["life"]) - delta
		if float(e["life"]) <= 0.0 and t > total:
			var cf := -cam.global_transform.basis.z
			if cf.dot((mi.global_position - cam.global_position).normalized()) < 0.3:
				mi.queue_free()
				continue
		keep.append(e)
	_balls = keep


## Första föremålet (synlig geometri under världens Objects) som linjen a->b går igenom: andel 0..1 av vägen, eller -1.
## Grovt (lådorna runt delarna), men räcker för att inte ställa något bakom en panna eller ett skåp.
func objects_on_line(a: Vector3, b: Vector3) -> float:
	var objs: Node = dr.world_root.get_node_or_null("Objects") if dr.world_root else null
	if objs == null:
		return -1.0
	var best := 2.0
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)) - Vector3.ONE * 0.5
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z)) + Vector3.ONE * 0.5
	var span := AABB(lo, hi - lo)
	var stack: Array = [objs]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c is GeometryInstance3D and (c as GeometryInstance3D).is_visible_in_tree():
				var gi := c as GeometryInstance3D
				var bb: AABB = gi.global_transform * gi.get_aabb()
				if bb.size.length() > 6.0 or not bb.intersects(span):
					continue # golv, väggar och stora skal räknas inte (de har sin egen sikt)
				var hp: Variant = bb.intersects_segment(a, b)
				if hp != null:
					best = minf(best, a.distance_to(hp as Vector3) / maxf(a.distance_to(b), 0.001))
			if c.get_child_count() > 0:
				stack.append(c)
	return best if best <= 1.0 else -1.0


func _eyes_step(delta: float, cam: Camera3D) -> void:
	var torch: SpotLight3D = dr.player.get("torch") if dr.player else null
	var keep: Array = []
	for e in _eyes:
		var nd: Node3D = e["node"]
		if not is_instance_valid(nd):
			continue
		e["t"] = float(e["t"]) + delta
		var t := float(e["t"])
		var p := nd.global_position
		# ficklampan: på, och ögonen inne i käglan (mjukt mot kanten); ingen lampa = inga ögon
		var want := 0.0
		if torch != null and torch.is_visible_in_tree() and torch.light_energy > 0.05:
			var to := (p - torch.global_position)
			var cosang := (-torch.global_transform.basis.z).dot(to.normalized())
			var half := deg_to_rad(torch.spot_angle)
			want = smoothstep(cos(half), cos(half * 0.45), cosang) * clampf(torch.light_energy / 1.5, 0.0, 1.0)
		e["lit"] = lerpf(float(e["lit"]), want, minf(1.0, delta * 25.0))
		# blinkar: snabbt ner, lite långsammare upp
		var lid := 0.0
		for b in e["blinks"]:
			var bt := t - float(b)
			if bt >= 0.0 and bt < 0.22:
				lid = maxf(lid, 1.0 - absf(bt - 0.07) / (0.07 if bt < 0.07 else 0.15))
		# sedd: man lyser rakt på dem en stund
		var cf := -cam.global_transform.basis.z
		if float(e["gone"]) < 0.0 and cf.dot((p - cam.global_position).normalized()) > 0.985 and float(e["lit"]) > 0.4:
			e["seen"] = float(e["seen"]) + delta
		if float(e["gone"]) < 0.0 and (float(e["seen"]) >= float(e["seen_s"]) or t >= float(e["s"])):
			e["gone"] = t
			if float(e["seen"]) >= float(e["seen_s"]) and String(e["sound"]) != "":
				dr.audio.play(String(e["sound"]), [p.x, p.y, p.z], float(e["db"]))
		if float(e["gone"]) >= 0.0:
			var gt := t - float(e["gone"])
			lid = maxf(lid, clampf(gt / 0.09, 0.0, 1.0))
			if gt > 0.2:
				nd.queue_free()
				if is_instance_valid(e["body"]):
					(e["body"] as Node).queue_free()
				continue
		for m in e["mats"]:
			(m as ShaderMaterial).set_shader_parameter("lit", float(e["lit"]))
			(m as ShaderMaterial).set_shader_parameter("lid", lid)
		keep.append(e)
	_eyes = keep


## En hand under sängen (steget reach): en blek, smal hand med underarmen in under sängen ligger på golvet vid
## långsidan som vetter mot en, och kryper sakta ut. När man har sett den react_s s dras den snabbt in under
## sängen (ljudet sound vid sängen) och är borta. Ser man den aldrig dras den in efter s sekunder, tyst.
## half_w: halva sängens bredd (m), där sängkanten går.
func reach(st: Dictionary, nd: Node, cam: Camera3D) -> void:
	if nd == null or not is_instance_valid(nd) or not (nd is Node3D):
		dr._abort = true
		return
	var n3 := nd as Node3D
	var lc: Vector3 = n3.global_transform.affine_inverse() * cam.global_position
	var side := 1.0 if lc.x >= 0.0 else -1.0
	var half := float(st.get("half_w", 0.45))
	var rng: RandomNumberGenerator = dr._rng
	var z := clampf(lc.z * 0.25, -0.45, 0.45) + rng.randf_range(-0.15, 0.15)
	var mi := MeshInstance3D.new()
	mi.mesh = _hand_mesh(rng.randi() % 1000)
	mi.material_override = _limb_material(float(st.get("erode", 0.55)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation.y = 0.0 if side > 0.0 else PI
	var out_x := side * (half + 0.03)
	var in_x := side * (half - 0.5)
	mi.position = Vector3(out_x - side * 0.05, 0.0, z)
	n3.add_child(mi)
	_reaches.append({"mi": mi, "out": out_x, "in": in_x, "side": side, "phase": 0, "seen_s": 0.0, "k": 0.0,
		"left": float(st.get("s", 40.0)), "react": float(st.get("react_s", 0.5)), "dot": cos(deg_to_rad(float(st.get("lit_deg", 20.0)))),
		"sound": String(st.get("sound", "")), "db": float(st.get("db", -10.0))})
	dr._spot = mi.global_position
	if dr.hlog:
		print("HAUNT hand under %s vid %s" % [nd.name, mi.global_position])


func _reach_step(delta: float, cam: Camera3D) -> void:
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var keep: Array = []
	for r in _reaches:
		var mi: MeshInstance3D = r["mi"]
		if not is_instance_valid(mi):
			continue
		var side := float(r["side"])
		var p := mi.global_position + mi.global_transform.basis.x * 0.08 + Vector3(0, 0.03, 0)
		r["left"] = float(r["left"]) - delta
		if int(r["phase"]) == 0:
			# kryper sakta ut (fem centimeter), fingrarna först
			mi.position.x = move_toward(mi.position.x, float(r["out"]), delta * 0.012)
			# "sedd" = ljuskäglan (blickens mitt) träffar den, inte bara i bildkanten
			var seen: bool = fwd.dot((p - eye).normalized()) > float(r["dot"]) and eye.distance_to(p) < 10.0 and not dr.ctx.structure.sight_blocked(eye, p + Vector3(0, 0.25, 0))
			r["seen_s"] = float(r["seen_s"]) + delta if seen else maxf(0.0, float(r["seen_s"]) - delta)
			if float(r["seen_s"]) > float(r["react"]) or (float(r["left"]) < 0.0 and not seen):
				r["phase"] = 1
				r["x0"] = mi.position.x
				if seen and String(r["sound"]) != "":
					dr.audio.play(String(r["sound"]), [p.x, p.y, p.z], float(r["db"]))
					dr._last_snd = p
					dr._last_snd_t = dr._t
				if dr.hlog:
					print("HAUNT hand: dras in%s" % (" (sedd)" if seen else ""))
		else:
			# ryck in under sängen: snabbt, accelererande
			r["k"] = float(r["k"]) + delta / 0.26
			var k := minf(float(r["k"]), 1.0)
			mi.position.x = lerpf(float(r["x0"]), float(r["in"]), k * k)
			if k >= 1.0:
				mi.queue_free()
				continue
		keep.append(r)
	_reaches = keep


## Handen: underarm från -x (in under sängen) till handleden vid x = 0, handflatan nedåt, fyra långa smala
## fingrar framåt (+x) som är krökta mot golvet (fingertopparna nuddar), tummen ut åt sidan. Blek, smutsig.
## Handen som mesh, för innehåll som vill låta något gripa tag (samma som under sängen).
static func hand_mesh(seed: int) -> ArrayMesh:
	return _hand_mesh(seed)


## Skuggans material för händer och lemmar (shadow_limb.gdshader): svart, uppfrätt, rökig kant: man skymtar dem.
static func _limb_material(erode: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADOW_LIMB
	m.set_shader_parameter("erode", erode)
	return m


static func _hand_mesh(seed: int) -> ArrayMesh:
	var rs := RandomNumberGenerator.new()
	rs.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skin := Color(0.66, 0.63, 0.57)
	var dirt := Color(0.3, 0.26, 0.21)
	var sides := 8
	var cols := func(c: Color) -> Array:
		var a: Array = []
		for j in sides:
			a.append(c.darkened(0.12 * float(j % 3)))
		return a
	# underarmen (smal, knotig vid handleden)
	var arm: Array = [Vector3(-0.5, 0.034, 0.0), Vector3(-0.25, 0.032, 0.004), Vector3(-0.06, 0.028, 0.0), Vector3(0.0, 0.026, 0.0)]
	Geo.tube(st, arm, [0.034, 0.031, 0.025, 0.024], sides, [cols.call(skin.darkened(0.35)), cols.call(skin.darkened(0.2)), cols.call(skin), cols.call(skin)], 1.0)
	# handflatan: en hel, tillplattad form (knogarna lite högre), övergår i handleden
	var prs := Rng.Stream.new(seed)
	Geo.blob(st, Vector3(0.045, 0.021, 0.002), 0.05, 0.36, prs, func(_d: Vector3) -> Color: return skin.darkened(prs.rng(0.0, 0.08)), 1.0, 5, 12, 0.25)
	Geo.blob(st, Vector3(0.075, 0.026, 0.0), 0.04, 0.32, prs, func(_d: Vector3) -> Color: return skin.darkened(prs.rng(0.02, 0.1)), 1.0, 4, 10, 0.2)
	# fingrarna: tre leder, krökta nedåt så att topparna nuddar golvet, lite utspärrade
	var lens := [0.95, 1.06, 1.0, 0.8]
	for f in 4:
		var zf := -0.03 + 0.02 * f
		var splay := (float(f) - 1.5) * 0.09 + rs.randf_range(-0.05, 0.05)
		var dir := Vector3(cos(splay), 0.0, sin(splay))
		var pts: Array = [Vector3(0.078, 0.026, zf)]
		var radii: Array = [0.0125]
		var cl: Array = [cols.call(skin)]
		var seg := [0.058, 0.036, 0.028]
		var pitch := [-0.12, -0.55, -0.95]
		var curl := rs.randf_range(-0.1, 0.15)
		for k in 3:
			var pa: float = float(pitch[k]) - curl * k
			var d := (dir * cos(pa) + Vector3(0, sin(pa), 0)) * float(seg[k]) * float(lens[f]) * 1.2
			var mid: Vector3 = (pts[-1] as Vector3) + d * 0.5
			pts.append(mid)
			radii.append(0.011 - 0.0013 * k)
			cl.append(cols.call(skin.lerp(dirt, 0.15 * k)))
			pts.append((pts[-2] as Vector3) + d)
			radii.append(0.0102 - 0.0015 * k)
			cl.append(cols.call(skin.lerp(dirt, 0.2 + 0.2 * k)))
		var tip: Vector3 = pts[-1]
		if tip.y < 0.004:
			for q in pts.size():
				pts[q] = (pts[q] as Vector3) + Vector3(0, 0.004 - tip.y, 0)
		pts.append((pts[-1] as Vector3) + (pts[-1] - pts[-2] as Vector3).normalized() * 0.006)
		radii.append(0.002)
		cl.append(cols.call(dirt))
		Geo.tube(st, pts, radii, sides, cl, 1.0)
	# tummen: ut åt sidan och framåt, två leder
	var tz := 0.044
	var tp: Array = [Vector3(0.02, 0.02, tz), Vector3(0.05, 0.016, tz + 0.025), Vector3(0.075, 0.011, tz + 0.036), Vector3(0.095, 0.006, tz + 0.04), Vector3(0.1, 0.005, tz + 0.041)]
	Geo.tube(st, tp, [0.013, 0.011, 0.009, 0.007, 0.002], sides, [cols.call(skin), cols.call(skin), cols.call(skin), cols.call(skin.lerp(dirt, 0.4)), cols.call(dirt)], 1.0)
	return st.commit()


## Något går genom lampans ljus (steget shadow_pass): en gestalt som bara kastar skugga (syns inte själv) går
## tvärs genom ljuskäglan mellan lampan och väggen man lyser på, så att en stor skugga sveper över väggen.
## s: hur länge passagen tar, width_m: hur långt den går i sidled. Står väggen för nära eller långt bort
## (min_m, max_m) avbryts händelsen. Sätter platsen "spot" (där den gick).
func shadow_pass(st: Dictionary, cam: Camera3D) -> void:
	var torch: Node3D = dr.player.get("torch") if dr.player else null
	if torch == null or not torch.is_visible_in_tree():
		dr._abort = true
		return
	var o := torch.global_position
	var fwd := -torch.global_transform.basis.z
	var wall_d := -1.0
	var t := 0.4
	while t < float(st.get("max_m", 7.0)):
		if dr.ctx.structure.sight_blocked(o, o + fwd * t):
			wall_d = t
			break
		t += 0.2
	if wall_d < float(st.get("min_m", 1.6)):
		if dr.hlog:
			print("HAUNT skugga: ingen vägg mellan %.1f och %.1f m i ljuset" % [float(st.get("min_m", 1.6)), float(st.get("max_m", 7.0))])
		dr._abort = true
		return
	var d := clampf(wall_d * 0.33, 0.6, 2.0)
	var side := Vector3(fwd.z, 0, -fwd.x).normalized()
	if (dr._rng as RandomNumberGenerator).randf() < 0.5:
		side = -side
	var floor_y: float = cam.global_position.y - (dr.player.eye_height() if dr.player and dr.player.has_method("eye_height") else 1.65)
	var mid := o + fwd * d
	mid.y = floor_y
	var w := float(st.get("width_m", 2.2))
	var nd := Node3D.new()
	var body := _shadow_body()
	nd.add_child(body)
	dr.world_root.add_child(nd)
	nd.global_position = mid - side * w * 0.5
	nd.look_at(nd.global_position + side, Vector3.UP)
	_shadows.append({"node": nd, "a": mid - side * w * 0.5, "b": mid + side * w * 0.5, "t": 0.0, "s": float(st.get("s", 0.8))})
	dr._spot = mid + Vector3(0, 1.2, 0)
	if dr.hlog:
		print("HAUNT skugga genom ljuset %.1f m framför, väggen %.1f m" % [d, wall_d])


func _shadow_step(delta: float) -> void:
	var keep: Array = []
	for sh in _shadows:
		var nd: Node3D = sh["node"]
		if not is_instance_valid(nd):
			continue
		sh["t"] = float(sh["t"]) + delta
		var k := clampf(float(sh["t"]) / float(sh["s"]), 0.0, 1.0)
		# lugn gång som tar fart i mitten (ingen jämn glidning), lite gungande
		var e := k * k * (3.0 - 2.0 * k)
		nd.global_position = (sh["a"] as Vector3).lerp(sh["b"], e) + Vector3(0, absf(sin(k * PI * 3.0)) * 0.03, 0)
		if k >= 1.0:
			nd.queue_free()
			continue
		keep.append(sh)
	_shadows = keep


## En människa i skugga, sedd från sidan när den går förbi (lokalt: -z är gångriktningen): framåtlutad bål,
## nacke och huvud skjutet framåt, ben i kliv och armar som pendlar. Bara skuggan ritas.
static func _shadow_body() -> Node3D:
	var root := Node3D.new()
	# [radie, längd, mitt, lutning framåt (rad, kring x)]
	var parts := [
		[0.17, 0.72, Vector3(0, 1.17, 0.0), 0.12], # bål
		[0.06, 0.2, Vector3(0, 1.55, -0.05), 0.5], # nacke
		[0.105, 0.24, Vector3(0, 1.66, -0.1), 0.2], # huvud
		[0.075, 0.9, Vector3(0, 0.47, -0.12), 0.28], # främre ben
		[0.075, 0.9, Vector3(0, 0.47, 0.12), -0.28], # bakre ben
		[0.05, 0.68, Vector3(0.12, 1.12, 0.1), -0.3], # arm bakåt
		[0.05, 0.68, Vector3(-0.12, 1.12, -0.12), 0.35], # arm framåt
	]
	for pt in parts:
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = float(pt[0])
		cm.height = maxf(float(pt[1]), float(pt[0]) * 2.0)
		cm.radial_segments = 12
		cm.rings = 4
		mi.mesh = cm
		mi.position = pt[2]
		mi.rotation = Vector3(-float(pt[3]), 0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		root.add_child(mi)
	return root
