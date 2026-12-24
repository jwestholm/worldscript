extends RefCounted
## Spår som händelserna lämnar och som pågår en stund (motor): våta fotspår som kommer gående och torkar bort,
## föremål som kryper närmare när man inte ser dem, något som kravlar i väggen, ljus under en dörr med fötter,
## föremål som vänds mot en. Regissören (dr) äger slumpen, världen, ljudet och platsen ("spot") som stegen delar;
## här finns bara spåren och deras förlopp. Steg: footprints, creep, face_all, in_wall, under_door.

const UNDER_DOOR = preload("res://engine/presentation/shaders/under_door.gdshader")
const FOOTPRINT = preload("res://engine/presentation/shaders/footprint.gdshader")

var dr: Node ## regissören
var _walks: Array = [] ## osynliga gångare som lämnar våta fotspår: {pts, i, next, every, sound, db0, db1}
var _creeps: Array = [] ## föremål som kryper närmare när man inte ser: {node, until, next, step, stop, sound, db, moves}
var _doorlights: Array = [] ## ljus under en stängd dörr med fötter som kommer: {mat, mi, t, s, ...}
var _crawls: Array = [] ## något som kravlar inuti väggen bredvid en: {left, s, next, every, sound, thump, knock, db}
var _chain: Array = [] # lampor som slår till i tur och ordning (chain)
var _wet: Array = [] ## våta fotspår som torkar: [material, ålder, börjar torka, torkar på, nod]


## Varje bildruta (regissören anropar, även när slumpen är avstängd).
func tick(delta: float, cam: Camera3D) -> void:
	if not _walks.is_empty() or not _wet.is_empty():
		_walk_prints(delta)
	if not _creeps.is_empty():
		_creep(delta, cam)
	if not _crawls.is_empty():
		_crawl(delta, cam)
	if not _doorlights.is_empty():
		_door_light(delta)
	if not _chain.is_empty():
		_chain_step(delta)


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
	var side := Vector2(-toward.y, toward.x)
	var stride := 0.55
	var pts: Array = []
	var d2 := best_d
	var left: bool = dr._rng.randf() < 0.5
	while d2 > stop + 0.05:
		var c: Vector2 = e2 + best_dir * d2 + side * (0.09 if left else -0.09) + Vector2(dr._rng.randf_range(-0.02, 0.02), dr._rng.randf_range(-0.02, 0.02))
		pts.append([Vector3(c.x, floor_y + 0.004, c.y), toward.rotated(dr._rng.randf_range(-0.12, 0.12) + (0.1 if left else -0.1)), left])
		left = not left
		d2 -= stride
	# den sista foten ställs bredvid den förra: den står still framför en
	var lastp: Array = pts[-1]
	var lc: Vector3 = lastp[0]
	var off := side * (0.18 if lastp[2] else -0.18)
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
