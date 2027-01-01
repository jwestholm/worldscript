extends Node3D
## Saker som går sönder (ADR 0007, docs/breakables-plan.md, docs/breakable-kinds.md).
##
## Allt i världen kan träffas: shoot() kastar en stråle, hittar ytan och delen (komponenten)
## som träffades och låter materialet avgöra vad som händer: splittras (glas, porslin),
## spricker (bildskärm), spricker i stycken (trä, plast), bucklas (metall), rivs (tyg, papper)
## eller smulas (puts). Delar som inte går sönder får ett träffmärke. Föremål som knuffas,
## lossnar eller tappar sitt stöd blir fysikkroppar; när de slår i något kan de gå sönder igen.
##
## Motorn nämner aldrig content-id:n: materialet kommer från ytans namn och kindens "break".

const F = preload("res://engine/damage/fracture.gd")
const Catalog = preload("res://engine/core/catalog.gd")
const Rng = preload("res://engine/core/rng.gd")
const Structure = preload("res://engine/world/structure.gd")
const DebrisBody = preload("res://engine/damage/debris_body.gd")
const RangeView = preload("res://engine/player/range_view.gd")
const MARK_SHADER = preload("res://engine/presentation/shaders/impact_mark.gdshader")
const PARTICLE_SHADER = preload("res://engine/presentation/shaders/debris_particle.gdshader")

signal struck(info: Dictionary)   ## varje träff: {entity, kind, material, at, broke, cause}
signal broke(info: Dictionary)    ## en del gick sönder: {entity, kind, material, surface, at, cause, depth}
signal fell(info: Dictionary)     ## ett föremål slog i golvet/något: {entity, kind, speed, at}
signal flew(info: Dictionary)     ## en kula for en sträcka: {from, to, dir, energy, shot, depth, hit} (spelet kan låta luften röra saker)

const MAX_PIECES_PER_BREAK := 42
const MIN_PIECE_VOL := 2.5e-7     # mindre bitar blir glitter (partiklar), inga kroppar
const BIG_M := 1.4                # komponenter större än så (väggar, golv) går aldrig sönder, får bara märken

var ctx: Object = null
var world: Node3D = null
var audio: Node = null
var enabled := true
var log_ms := false     # --break-log: tid per träff
## Spelets regel för studsar (rikoschetter): får träffen ({material, at, normal, dir, energy, left, broke, ...})
## och svarar {} (ingen studs) eller {"dir": ny riktning, "keep": andel av energin, "sound": ljud-id, "sparks": bool}.
## Motorn avgör inte själv när något studsar: det är spelets sak.
var deflect := Callable()
var max_bodies := 220
var mats: Dictionary = {}
var aliases: Dictionary = {}

var _tri := {}          # mesh instance_id -> TriangleMesh
var _live := {}         # MeshInstance3D instance_id -> {si: Array[soppa]} (egen kopia efter första skadan)
var _comp_cache := {}   # mesh instance_id -> {si: Array[soppa]}
var _hits := {}         # nyckel -> antal träffar
var _bodies: Array = [] # DebrisBody, äldst först
var _statics := {}      # entitetsnod instance_id -> StaticBody3D
var _walls_done := {}
var _walks_done := {}
var _ground: StaticBody3D = null
var _by_id := {} # entity-id -> nod (entity_box)
var _ground_mat := "" # markens material (miljöns ground_material), läst vid första träffen i terrängen
var _queue: Array = []  # entitetsnoder som väntar på kolliderare
var _mat_cache := {}
var _n := 0             # räknare för frön (deterministiskt per körning)
var _sound_t := {}      # ljud-id -> senaste tid (gallring)
var _clock := 0.0
var _last_rebreak := -9.0
var _rebreak_wait: Array = [] # [kropp, fart, punkt] som landade medan en annan delades
var _guess_cache := {}
var _brk_cache := {}
var _pick_list: Array[Node3D] = []
var _pick_dirty := true
var _pick_stale := false
var _measuring := false
var _structure_built := false
var _shot_t := -10.0
var _kick_later: Array = [] # [kropp, impuls, punkt, bildrutor kvar]
var _promote_after := {} # entitetens nod-id -> {at, j}: blir en kropp när formen är ombyggd (ett ben gick av)
var _md_q: Array[Mesh] = [] # meshar vars ytdata ska läsas innan första skottet
var _shot_rest: Array[Dictionary] = [] # kulor som gått igenom något och fortsätter nästa bildruta
var _last_proc_ms := 0.0 # hur lång förra bildrutans _process var (för SLOW FRAME) # något har tagits bort: listan rensas när det är lugnt
var _warm: Array[Material] = []
var _static_pending := {} # entitets-id -> jobb
var _was_ready := false
var _warmed := {}
var _md := {}             # mesh instance_id -> {arrays, fmts, names, ends} (läst en gång)
var _jobs: Array = []     # uppdelningar som räknas i bakgrunden
var _task_ids := {}       # jobbets jid -> WorkerThreadPool-uppgiften (hålls utanför jobbet, se _start_job)
var _job_seq := 0
var _pending := {}        # komponenter som håller på att delas
var _spawn_q: Array = []  # bitar som väntar på att läggas ut


func setup(context: Object, world_root: Node3D, audio_director: Node, profile: Dictionary = {}) -> void:
	ctx = context
	world = world_root
	_ground_mat = ""
	_was_ready = false
	_pick_dirty = true
	audio = audio_director
	max_bodies = int(profile.get("debris_bodies", max_bodies))
	log_ms = "--break-log" in OS.get_cmdline_user_args()
	if is_inside_tree() and not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)
		get_tree().node_removed.connect(_on_node_removed)
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string("res://engine/damage/break_materials.json")) == OK:
		var d: Dictionary = j.data
		mats = d.get("materials", {})
		aliases = d.get("aliases", {})
	if audio != null and audio.has_method("require"):
		var want: Array = ["gunshot"]
		for m_v: Variant in mats.values():
			var m: Dictionary = m_v
			for k: String in ["sound", "land"]:
				if m.has(k) and not (m[k] in want):
					want.append(m[k])
		var cat: Object = Catalog.shared()
		# ljud som kindernas vätskor gör (ett element som sprutar)
		for k_v: Variant in cat.call("of_type", "kind"):
			var kb: Dictionary = (k_v as Dictionary).get("break", {})
			var liqs: Array = [kb.get("liquid", {})] + (kb.get("liquid_by_variant", []) as Array)
			for lq: Variant in liqs:
				if lq is Dictionary and (lq as Dictionary).has("sound") and not ((lq as Dictionary)["sound"] in want):
					want.append((lq as Dictionary)["sound"])
		var have: Array = []
		for sid: Variant in want:
			if not (cat.get_entry(cat.resolve(String(sid), "sound")) as Dictionary).is_empty():
				have.append(sid)
		audio.require(have)
	_prewarm.call_deferred()
	# kolliderare för möbler byggs i bakgrunden, några per bildruta
	for n: Node in _entity_nodes(world):
		_queue.append(n)
	for c: Node in world.get_children():
		if c is MeshInstance3D and not c.has_meta("entity"):
			_queue.append(c) # terrängen m.m.: bara träffytan förbereds


## Ritar märken, partiklar och bitar en gång osynligt litet framför kameran så att
## shadrarna är kompilerade innan första skottet (annars hackar det).
func _prewarm() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := _warm_point(cam, 0.1)
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = at
	var tmp := MeshInstance3D.new()
	tmp.mesh = BoxMesh.new()
	tmp.scale = Vector3.ONE * 0.001
	holder.add_child(tmp)
	_mark_on(tmp, at, -cam.global_transform.basis.z, 0, mats.get("glass", {}), 0.001)
	for mat_id: String in mats:
		_burst(at, Vector3.UP, mat_id, 2)
	for kind_mark: int in 5:
		_mark_on(tmp, at, -cam.global_transform.basis.z, kind_mark, mats.get("glass", {}), 0.001)
	var p := F.prism(PackedVector2Array([Vector2(0, 0), Vector2(0.001, 0), Vector2(0, 0.001)]), 0.0005, Color.WHITE, Color.WHITE)
	var pm := MeshInstance3D.new()
	pm.mesh = F.to_mesh(p, StandardMaterial3D.new(), _inner_mat("wood", null, Color.WHITE))
	holder.add_child(pm)
	# studsar, fönsterglas och vätskor: deras material byggs och ritas en gång nu (annars 15–30 ms mitt i spelet)
	_sparks(at, Vector3.UP)
	var gw := MeshInstance3D.new()
	gw.mesh = F.to_mesh(p, _window_glass_mat(), _window_glass_mat())
	holder.add_child(gw)
	var water := Color(0.72, 0.78, 0.8)
	var wine := Color(0.4, 0.04, 0.09)
	for jet: bool in [true, false]:
		var dp := CPUParticles3D.new()
		dp.amount = 4
		dp.lifetime = 0.2
		var dq := QuadMesh.new()
		dq.size = Vector2(0.001, 0.001)
		dp.mesh = dq
		dp.material_override = _drop_mat(water, jet)
		holder.add_child(dp)
		dp.emitting = true
	for c: Color in [water, wine]:
		var pd := MeshInstance3D.new()
		pd.mesh = _puddle_mesh(1)
		pd.scale = Vector3.ONE * 0.001
		pd.material_override = _puddle_mat(c)
		holder.add_child(pd)
	for i: int in 4:
		await get_tree().process_frame
	holder.queue_free()


## Materialen på det som kan gå sönder ritas en gång i bitarnas vertexformat medan rummet laddas:
## annars kompileras en ny pipeline första gången en bit lossnar (en bildruta på 50–80 ms).
## Klart att skjuta: alla kolliderare och träffytor är byggda (spelet väntar in det, så att första
## skottet inte får vänta på bakgrundsjobben).
func is_ready() -> bool:
	# bara första gången: ombyggen efter en träff (några bildrutor) ska inte stoppa nästa skott
	if not _was_ready and _queue.is_empty() and _static_pending.is_empty() and _md_q.is_empty():
		_was_ready = true
	return _was_ready


func _note_materials(n: Node3D) -> void:
	if n == null:
		return
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		if mi.mesh == null:
			continue
		for si: int in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(si)
			if mat != null and not _warmed.has(mat.get_instance_id()):
				_warmed[mat.get_instance_id()] = true
				_warm.append(mat)


## En punkt mitt i bilden strax bortom kamerans närplan: det som förvärms måste ritas på riktigt (i
## skjutbanevyn klipps allt närmare än duken, 6 m bort, och då kompilerades ingenting i förväg).
func _warm_point(cam: Camera3D, extra: float) -> Vector3:
	var vs := get_viewport().get_visible_rect().size
	return RangeView.point(cam, vs * 0.5, vs, cam.near + 0.4 + extra)


func _warm_some() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var holder := Node3D.new()
	add_child(holder)
	holder.global_transform = Transform3D(cam.global_transform.basis, _warm_point(cam, 0.0))
	var p := F.prism(PackedVector2Array([Vector2(0, 0), Vector2(0.0008, 0), Vector2(0, 0.0008)]), 0.0004, Color.WHITE, Color.WHITE)
	var n := 0
	while not _warm.is_empty() and n < 24:
		var mat: Material = _warm.pop_back()
		n += 1
		if not is_instance_valid(mat):
			continue
		var pm := MeshInstance3D.new()
		pm.mesh = F.to_mesh(p, mat, _inner_mat("wood", null, Color.WHITE))
		holder.add_child(pm)
	get_tree().create_timer(0.25).timeout.connect(holder.queue_free)
	if log_ms:
		print("  warm %d materials (%d left)" % [n, _warm.size()])


func _process(delta: float) -> void:
	_clock += delta
	var t_proc := Time.get_ticks_usec()
	if log_ms and not _measuring:
		_measuring = true
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if log_ms and delta > 0.022 and _clock > 3.0:
		var vp := get_viewport().get_viewport_rid()
		print("SLOW FRAME %.1f ms bodies=%d jobs=%d spawn_q=%d queue=%d  draws %d prims %d  render cpu %.1f gpu %.1f  last process %.1f" % [delta * 1000.0, _bodies.size(), _jobs.size(), _spawn_q.size(), _queue.size(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp), _last_proc_ms])
	_jobs_tick()
	if _pick_dirty and _jobs.is_empty() and _spawn_q.is_empty():
		# i ett lugnt ögonblick, inte när nästa skott kommer
		_pick_list.clear()
		_collect_pick(world)
		_pick_dirty = false
		_pick_stale = false
	elif _pick_stale and _jobs.is_empty() and _spawn_q.is_empty():
		# rensa bort det som försvunnit och dubbletter (en del som flyttats in i en kropp läggs till igen)
		var seen := {}
		var keep: Array[Node3D] = []
		for n: Node3D in _pick_list:
			if is_instance_valid(n) and n.is_inside_tree() and not seen.has(n.get_instance_id()):
				seen[n.get_instance_id()] = true
				keep.append(n)
		_pick_list = keep
		_pick_stale = false
	var t0 := Time.get_ticks_usec()
	while not _queue.is_empty() and Time.get_ticks_usec() - t0 < 2500:
		var n: Variant = _queue.pop_front()
		if not is_instance_valid(n):
			continue
		if n is MeshInstance3D and not (n as Node).has_meta("entity"):
			var mesh: Mesh = (n as MeshInstance3D).mesh
			if mesh != null and not _tri.has(mesh.get_instance_id()):
				_tri[mesh.get_instance_id()] = mesh.generate_triangle_mesh()
			if mesh != null and not _md.has(mesh.get_instance_id()):
				_md_q.append(mesh) # ytdata läses under laddningen, inte vid första träffen (9 ms mitt i ett skott)
		else:
			var tsf := Time.get_ticks_usec()
			_static_for(n as Node3D)
			_note_materials(n as Node3D)
			if _clock > 3.0:
				_prof("static queued %s" % (n as Node).name, tsf)
	if _queue.is_empty() and not _structure_built and world != null:
		_structure_built = true
		var cam := get_viewport().get_camera_3d()
		_structure_colliders(cam.global_position if cam != null else Vector3.ZERO, 1.0e5)
	if _queue.is_empty() and not _warm.is_empty():
		_warm_some()
	if _queue.is_empty() and not _md_q.is_empty():
		var t_md := Time.get_ticks_usec()
		while not _md_q.is_empty() and Time.get_ticks_usec() - t_md < 4000:
			var mq: Mesh = _md_q.pop_back()
			if is_instance_valid(mq):
				_mdata(mq)
	# knuffar på kroppar som just skapats (de är inte med i fysikvärlden förrän efter en bildruta)
	var k := _kick_later.size() - 1
	while k >= 0:
		var kl: Array = _kick_later[k]
		if _wake_q.is_empty():
			kl[3] = int(kl[3]) - 1 # det som står ovanpå ska ha blivit kroppar först (statiska former håller fast)
		if int(kl[3]) <= 0:
			_kick_later.remove_at(k)
			var kb: Variant = kl[0]
			if is_instance_valid(kb) and ((kb as RigidBody3D).freeze or (kb as RigidBody3D).sleeping):
				# fryst eller sovande: väck den nu, knuffa nästa bildruta (annars försvinner knuffen)
				(kb as RigidBody3D).freeze = false
				(kb as RigidBody3D).sleeping = false
				kl[3] = 1
				_kick_later.append(kl)
			elif is_instance_valid(kb):
				var rb := kb as RigidBody3D
				rb.apply_impulse(kl[1] as Vector3, (kl[2] as Vector3) - rb.global_position)
				if log_ms:
					get_tree().create_timer(1.0).timeout.connect(func() -> void:
						if is_instance_valid(rb):
							print("  knuff %s +1 s: lutar %s" % [rb.name, rb.rotation_degrees]))
		k -= 1
	var tw0 := Time.get_ticks_usec()
	var n_w := 0
	while not _wake_q.is_empty() and n_w < 2 and Time.get_ticks_usec() - tw0 < 2000:
		var wn: Variant = _wake_q.pop_front()
		n_w += 1
		if is_instance_valid(wn) and (wn as Node).is_inside_tree() and _body_of(wn as Node) == null:
			var wb := promote(wn as Node3D)
			if wb != null:
				wb.sleeping = false
	if not _rebreak_wait.is_empty() and _clock - _last_rebreak >= 0.05:
		var rw: Array = _rebreak_wait.pop_front()
		if is_instance_valid(rw[0]):
			_rebreak(rw[0] as DebrisBody, float(rw[1]), rw[2] as Vector3)
	# kulans fortsatta väg: flera steg per bildruta så länge det ryms (ett diskställ ska inte ta en halv sekund)
	var t_rest := Time.get_ticks_usec()
	while not _shot_rest.is_empty() and Time.get_ticks_usec() - t_rest < 3500:
		var r: Dictionary = _shot_rest.pop_front()
		_shot_step(r["from"], r["dir"], float(r["energy"]), float(r["impulse"]), int(r["pen"]), int(r["depth"]), int(r["shot"]), r.get("skips", []) as Array)
	_last_proc_ms = (Time.get_ticks_usec() - t_proc) / 1000.0
	if log_ms and _clock - _shot_t < 0.4:
		print("  frame %.1f ms (process %.1f, physics %.1f) t=%.3f" % [delta * 1000.0, _last_proc_ms, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, _clock - _shot_t])


# ============================================================ skott och träffar

## Skjuter från origin längs dir. weapon: {energy_j, impulse_ns, penetration}.
## Svarar med träffen ({} = bom): {entity, kind, material, at, normal, broke}.
func shoot(origin: Vector3, dir: Vector3, weapon: Dictionary = {}) -> Dictionary:
	dir = dir.normalized()
	var energy := float(weapon.get("energy_j", 120.0))
	var impulse := float(weapon.get("impulse_ns", 0.9))
	var pen := int(weapon.get("penetration", 2))
	_shot_t = _clock
	_shot_no += 1
	return _shot_step(origin, dir, energy, impulse, pen, 0, _shot_no)


## Ett steg av kulans väg. Går den igenom (glas, tyg, papper, tunna skivor) fortsätter den, svagare, i
## nästa bildruta: hela vägen i en och samma bildruta tog 7 ms och fick bildrutan att missa 60 Hz.
func _shot_step(from: Vector3, dir: Vector3, energy: float, impulse: float, pen: int, depth: int, shot: int, skips: Array = []) -> Dictionary:
	var tq := Time.get_ticks_usec()
	var hit := pick(from, dir, 80.0)
	# delar kulan redan gått igenom (skärmens bortre sida, vasens andra vägg) hoppas över: det som finns
	# inuti (glödlampan i skärmen) träffas
	if not hit.is_empty() and not skips.is_empty() and _skipped(hit, skips):
		hit = _pick_past(from, dir, hit, skips)
	_prof("pick", tq)
	flew.emit({"from": from, "to": (hit["pos"] as Vector3) if not hit.is_empty() else from + dir * 30.0, "dir": dir,
		"energy": energy, "shot": shot, "depth": depth, "hit": not hit.is_empty()})
	if hit.is_empty():
		return {}
	tq = Time.get_ticks_usec()
	_colliders_near(hit["pos"] as Vector3, 3.0)
	_prof("colliders", tq)
	var imp := {"cause": "shot", "point": hit["pos"], "dir": dir, "energy": energy, "impulse": impulse,
		"contact": "point", "depth": depth, "shot": shot}
	var ta := Time.get_ticks_usec()
	var res := _apply(hit, imp)
	_prof("apply total", ta)
	# genomslag: kulan fortsätter med det som är kvar (lite olika varje gång: vinkel, var den tar)
	var cost := float(res.get("through_j", INF))
	if cost < INF:
		cost *= 0.8 + 0.4 * float(Rng.hash32(shot * 7919 + depth * 104729) & 0xFFFF) / 65536.0
	var left := energy - cost
	var bounce := {}
	if deflect.is_valid() and not res.is_empty() and depth < pen + 2:
		var q := res.duplicate()
		q["dir"] = dir
		q["energy"] = energy
		q["left"] = maxf(left, 0.0)
		q["depth"] = depth
		var dv: Variant = deflect.call(q)
		if dv is Dictionary:
			bounce = dv
	if not bounce.is_empty():
		# studs: kulan lämnar ytan i en ny riktning med en del av energin (går inte igenom)
		var nrm: Vector3 = hit["normal"]
		var nd: Vector3 = (bounce.get("dir", dir.bounce(nrm)) as Vector3).normalized()
		var keep := energy * clampf(float(bounce.get("keep", 0.3)), 0.0, 1.0)
		var at_b: Vector3 = hit["pos"]
		if bool(bounce.get("sparks", false)):
			_sparks(at_b, nd)
		if String(bounce.get("sound", "")) != "":
			_play(String(bounce["sound"]), at_b, float(bounce.get("db", -6.0)))
		if keep > MIN_SHOT_J:
			_shot_rest.append({"from": at_b + nrm * 0.004 + nd * 0.002, "dir": nd, "energy": keep,
				"impulse": impulse * sqrt(keep / maxf(energy, 1.0)), "pen": pen, "depth": depth + 1, "shot": shot, "skips": []})
		if log_ms:
			print("  shot depth %d: studs från %s %s, %.0f J kvar i riktning %s" % [depth, res.get("kind", "-"), res.get("material", ""), keep, nd])
	elif left > MIN_SHOT_J and depth < pen:
		var sk: Array = skips.duplicate()
		if res.has("skip"):
			sk.append(res["skip"])
		_shot_rest.append({"from": (hit["pos"] as Vector3) + dir * (0.003 + float(res.get("advance_m", 0.0))), "dir": dir, "energy": left,
			"impulse": impulse * sqrt(left / maxf(energy, 1.0)), "pen": pen, "depth": depth + 1, "shot": shot, "skips": sk})
	if log_ms:
		print("  shot depth %d: %s %s in %.0f J, kostar %.0f J, kvar %.0f J" % [depth, res.get("kind", "-"), res.get("material", ""), energy, minf(cost, 99999.0), maxf(left, 0.0)])
	return res


## Kulan träffar en lös bit (en bok som redan flyger, en skärva, en tallrik på golvet): den knuffas,
## spröda bitar går sönder igen, och kulan förlorar det biten tar upp.
func _hit_piece(body: DebrisBody, mi: MeshInstance3D, hit: Dictionary, imp: Dictionary) -> Dictionary:
	var mat_id := String(body.info.get("material", "wood"))
	var m: Dictionary = mats.get(mat_id, mats.get("wood", {}))
	var dir: Vector3 = imp["dir"]
	var pos: Vector3 = hit["pos"]
	var box := mi.get_aabb()
	var local := mi.global_transform.affine_inverse() * pos
	var thr := _through(m, box, local, mi.global_transform.basis.inverse() * dir)
	var e_in := maxf(float(imp["energy"]), 1.0)
	var took := minf(float(thr[0]), e_in)
	body.freeze = false
	body.sleeping = false
	body.apply_impulse(dir * float(imp["impulse"]) * clampf(sqrt(took / e_in), 0.05, 1.0), pos - body.global_position)
	_mark_on(mi, pos, hit["normal"] as Vector3, 0, m, 0.02)
	if bool(m.get("brittle", false)):
		_whole_broke(body, "shot", pos)
		_rebreak(body, 30.0, pos)
	_sound_for(m, "land", pos, -10.0, 0.03)
	var res := {"entity": "", "kind": String(body.info.get("kind", "")), "variant": 0, "material": mat_id, "at": pos,
		"normal": hit["normal"], "broke": bool(m.get("brittle", false)), "cause": "shot", "surface": String(body.info.get("surface", "")),
		"value": 0, "shot": imp.get("shot", _shot_no), "through_j": float(thr[0]), "exit_m": float(thr[1]), "piece": true, "skip": [mi.get_instance_id(), -1, ""], "dir": dir, "energy": imp["energy"]}
	struck.emit(res)
	return res


## En hel lös sak (skålen från hyllan, tallriken ur diskstället) gick sönder: säg det, en gång.
func _whole_broke(body: DebrisBody, cause: String, at: Vector3) -> void:
	if not bool(body.info.get("whole", false)) or String(body.info.get("entity", "")) == "":
		return
	body.info["whole"] = false
	broke.emit({"entity": String(body.info["entity"]), "kind": String(body.info.get("kind", "")), "variant": int(body.info.get("variant", 0)),
		"material": String(body.info.get("material", "")), "surface": String(body.info.get("surface", "")), "at": at, "cause": cause,
		"broke": true, "loose": true, "shot": _shot_no, "depth": 0})


func _skipped(hit: Dictionary, skips: Array) -> bool:
	var mi_v: Variant = hit["mi"]
	if not (mi_v is MeshInstance3D):
		return false
	var mi := mi_v as MeshInstance3D
	var id := mi.get_instance_id()
	for sk_v: Variant in skips:
		var sk: Array = sk_v
		if int(sk[0]) != id:
			continue
		if int(sk[1]) < 0:
			return true # en lös bit: hela
		var si := _surface_of(mi.mesh, int(hit["face"]))
		if si != int(sk[1]):
			continue
		var comps := _comps(mi, si)
		var ci := _comp_at(comps, mi.global_transform.affine_inverse() * (hit["pos"] as Vector3))
		if ci >= 0 and str(_cbox(comps[ci] as Dictionary)) == String(sk[2]):
			return true
	return false


const MIN_SHOT_J := 15.0
const HIT_J := 600.0 # så mycket upptagen energi räknas som en träff till # under det fastnar kulan i det den träffar


## [energi kulan förlorar, sträcka till utgången] för en träff i delen (lokala koordinater). Skal (glas,
## porslin, plåt) räknas på väggtjockleken, en vägg i tallrikar och rutor, två i ihåliga saker (koppar,
## vaser, glober); massiva delar på hela sträckan genom delens låda.
static func _through(m: Dictionary, box: AABB, p: Vector3, dl: Vector3) -> Array:
	var t_out := 0.0
	var found := false
	var dlen := dl.length()
	if dlen > 1e-6:
		var d := dl / dlen
		var t := INF
		for a: int in 3:
			if absf(d[a]) > 1e-6:
				var edge: float = box.end[a] if d[a] > 0.0 else box.position[a]
				var ta := (edge - p[a]) / d[a]
				if ta >= 0.0:
					t = minf(t, ta)
		if t < INF:
			t_out = t
			found = true
		# lokal sträcka -> världens (dl = basis^-1 * dir, |dir| = 1)
		t_out = t_out / dlen if found else 0.0
	var per_cm := float(m.get("stop_j_cm", 60.0))
	if String(m.get("form", "solid")) == "shell":
		var walls := 2.0 if t_out > 0.05 else 1.0
		return [per_cm * float(m.get("thick", 0.003)) * 100.0 * walls, t_out]
	return [per_cm * maxf(t_out, 0.003) * 100.0, t_out]


## Byggnadens vägg vid pos (structure.wall_at) och vad den kostar en kula som kommer längs dir:
## {material, cost (J), advance_m (sträckan genom väggen)}; {} om väggen saknar material (byggnaden stoppar allt).
## Massiva väggar (betong, tegel) kostar hela tjockleken, skal (regelvägg) bara skivorna.
func wall_cost(pos: Vector3, dir: Vector3, nrm: Vector3) -> Dictionary:
	if ctx == null or ctx.get("structure") == null:
		return {}
	var w: Dictionary = ctx.structure.call("wall_at", pos)
	var mid := String(w.get("mat", ""))
	if mid == "" or not mats.has(mid):
		return {}
	var m: Dictionary = mats[mid]
	var c := maxf(absf(dir.normalized().dot(nrm)), 0.2)
	var path := float(w["t"]) / c
	var per_cm := float(m.get("stop_j_cm", 60.0))
	var cost := per_cm * 100.0 * (float(m.get("thick", 0.003)) * 2.0 / c if String(m.get("form", "solid")) == "shell" else path)
	return {"material": mid, "cost": cost, "advance_m": path}


## Kulans väg utan att något händer (för spel som vill veta om ett skott når fram genom skydd): energin kvar
## efter max_d och lagren den gick igenom [{kind, entity, material, at, cost}]. Samma kostnader som shoot
## (glas, papp och trä släpper igenom, betongväggar stoppar), men utan studsar och utan slumpen i kostnaden.
func trace(origin: Vector3, dir: Vector3, max_d: float, energy: float) -> Dictionary:
	dir = dir.normalized()
	var from := origin
	var left := energy
	var layers: Array = []
	var skips: Array = []
	var gone := 0.0
	for _i: int in 10:
		if gone >= max_d:
			break
		var hit := pick(from, dir, max_d - gone)
		if not hit.is_empty() and not skips.is_empty() and _skipped(hit, skips):
			hit = _pick_past(from, dir, hit, skips)
		if hit.is_empty() or from.distance_to(hit["pos"] as Vector3) > max_d - gone:
			break
		var c := probe(hit, dir)
		layers.append({"kind": c.get("kind", ""), "entity": c.get("entity", ""), "material": c.get("material", ""),
			"at": hit["pos"], "cost": c["cost"]})
		left -= float(c["cost"])
		if left <= 0.0:
			left = 0.0
			break
		var adv := 0.003 + float(c.get("advance_m", 0.0))
		gone += from.distance_to(hit["pos"] as Vector3) + adv
		from = (hit["pos"] as Vector3) + dir * adv
		if c.has("skip"):
			skips.append(c["skip"])
	return {"left": left, "layers": layers}


## Vad en träff (från pick) kostar kulan, utan att något händer: {cost, material, kind, entity, skip, advance_m}.
func probe(hit: Dictionary, dir: Vector3) -> Dictionary:
	if hit["mi"] is MultiMeshInstance3D:
		# upprepade småsaker (böcker, papper): lådan runt instansen i ett gissat material
		var mm: Mesh = hit["mesh"]
		var m0: Dictionary = mats.get(material_of(_surface_name(mm, _surface_of(mm, int(hit["face"]))), {}, {}), mats.get("wood", {}))
		var box0 := mm.get_aabb()
		var g := hit["mi"] as MultiMeshInstance3D
		var xf := g.global_transform * g.multimesh.get_instance_transform(int(hit["inst"]))
		var thr0 := _through(m0, box0, xf.affine_inverse() * (hit["pos"] as Vector3), xf.basis.inverse() * dir)
		return {"cost": float(thr0[0]), "material": "", "kind": "", "entity": "", "skip": [g.get_instance_id(), -1, ""]}
	var mi: MeshInstance3D = hit["mi"]
	var ent_node := _entity_root(mi)
	if ent_node == null:
		var piece := _body_of(mi)
		if piece != null and piece.info.has("piece"):
			var pm: Dictionary = mats.get(String(piece.info.get("material", "wood")), mats.get("wood", {}))
			var thp := _through(pm, mi.get_aabb(), mi.global_transform.affine_inverse() * (hit["pos"] as Vector3), mi.global_transform.basis.inverse() * dir)
			return {"cost": float(thp[0]), "material": String(piece.info.get("material", "")), "kind": String(piece.info.get("kind", "")),
				"entity": "", "skip": [mi.get_instance_id(), -1, ""]}
	var e: Dictionary = ent_node.get_meta("entity") if ent_node != null else {}
	var shell := ent_node == null or _structural(ent_node)
	var out := {"kind": String(e.get("kind", "")), "entity": String(e.get("id", ""))}
	if shell and not _is_wall_glass(mi):
		var wc := {} if mi.has_meta("ws_grid") else wall_cost(hit["pos"] as Vector3, dir, hit["normal"] as Vector3)
		if wc.is_empty():
			var brk := break_of(e)
			var surface_name := _surface_name(mi.mesh, _surface_of(mi.mesh, int(hit["face"])))
			var material := material_of(surface_name, brk, _manifest(e)) if _known(surface_name, brk) else "plaster"
			out.merge({"cost": INF, "material": material})
		else:
			out.merge({"cost": float(wc["cost"]), "material": String(wc["material"]), "advance_m": float(wc["advance_m"])})
		return out
	var man := _manifest(e)
	var brk := break_of(e)
	var si := _surface_of(mi.mesh, int(hit["face"]))
	var sname := _surface_name(mi.mesh, si)
	var mat_id := "glass" if shell else material_of(sname, brk, man)
	var local: Vector3 = mi.global_transform.affine_inverse() * (hit["pos"] as Vector3)
	if mi.skin != null:
		# en skinnad figur: kulan stannar i den, som i _apply_inner (codex 1/1: probe lät den gå igenom)
		out.merge({"cost": INF, "material": mat_id})
		return out
	var comps := _comps(mi, si)
	var ci := _comp_at(comps, local)
	if ci < 0:
		out.merge({"cost": 0.0, "material": mat_id})
		return out
	var cbox := _cbox(comps[ci] as Dictionary)
	var m: Dictionary = mats.get(mat_id, mats.get("wood", {}))
	var thr := _through(m, cbox, local, mi.global_transform.basis.inverse() * dir)
	out.merge({"cost": float(thr[0]), "material": mat_id, "skip": [mi.get_instance_id(), si, str(cbox)]})
	return out


## Generell påverkan på en punkt (spöken, kast, explosioner): samma väg som ett skott.
func impact(at: Vector3, dir: Vector3, energy: float, impulse: float, cause: String = "strike") -> Dictionary:
	var hit := pick(at - dir.normalized() * 0.3, dir.normalized(), 0.6)
	if hit.is_empty():
		return {}
	_colliders_near(at, 3.0)
	return _apply(hit, {"cause": cause, "point": hit["pos"], "dir": dir.normalized(), "energy": energy,
		"impulse": impulse, "contact": "blunt", "depth": 0})


# ------------------------------------------------------------ plockning

## Bygg träffdata (TriangleMesh) nu för allt som kan plockas och saknar den. Första strålen mot en mesh bygger den
## annars, 20-30 ms för en stor mesh eller en figurs kropp, mitt i spelet. Ett spel anropar det när bilden ändå är
## svart, till exempel vid start. Dolda mesher räknas också (figurer som väntar). Returnerar antalet byggda.
func warm_picks() -> int:
	if world == null:
		return 0
	if _pick_dirty:
		_pick_list.clear()
		_collect_pick(world)
		_pick_dirty = false
	var n := 0
	for nd: Node3D in _pick_list:
		if not is_instance_valid(nd):
			continue
		var m: Mesh = null
		if nd is MeshInstance3D:
			m = (nd as MeshInstance3D).mesh
		elif nd is MultiMeshInstance3D and (nd as MultiMeshInstance3D).multimesh != null:
			m = (nd as MultiMeshInstance3D).multimesh.mesh
		if m == null or _tri.has(m.get_instance_id()):
			continue
		if _md.has(m.get_instance_id()):
			_trimesh_from(m, _md[m.get_instance_id()] as Dictionary)
		else:
			_tri[m.get_instance_id()] = m.generate_triangle_mesh()
		n += 1
	return n


## Närmaste mesh längs strålen: {mi, pos, normal, face, d} eller {}.
func pick(origin: Vector3, dir: Vector3, max_d: float) -> Dictionary:
	var best := {"d": INF}
	var end := origin + dir * max_d
	if _pick_dirty:
		# platt lista över det som kan träffas (att gå igenom hela trädet varje skott tar flera ms)
		_pick_list.clear()
		_collect_pick(world)
		_pick_dirty = false
	for n: Node3D in _pick_list:
		if not is_instance_valid(n) or not n.is_inside_tree() or not n.is_visible_in_tree():
			continue
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n
			if mi.mesh != null and not mi.has_meta("ws_no_pick"):
				_mesh_ray(mi, mi.mesh, mi.global_transform, origin, end, best, -1)
		else:
			var g: MultiMeshInstance3D = n
			if g.multimesh != null and g.get_aabb().intersects_segment(g.to_local(origin), g.to_local(end)) != null:
				for i: int in g.multimesh.instance_count:
					_mesh_ray(g, g.multimesh.mesh, g.global_transform * g.multimesh.get_instance_transform(i), origin, end, best, i)
	if not best.has("mi"):
		return {}
	return best


## Markens material vid en träff i terrängen: miljöns ground_material (staden: sten, parken och skogen: jord).
func _ground_material() -> String:
	if _ground_mat == "":
		_ground_mat = "soil"
		var doc: Dictionary = ctx.get("doc") if ctx != null and ctx.get("doc") is Dictionary else {}
		var cat: Object = Catalog.shared()
		var env: Dictionary = cat.call("get_entry", cat.call("resolve", String(doc.get("environment", "")), "environment"))
		if mats.has(String(env.get("ground_material", ""))):
			_ground_mat = String(env["ground_material"])
	return _ground_mat


## Det strålen träffar först, utan att något händer (för spel som vill pröva ett skott innan det går):
## {"entity": id ("" för väggar, mark och lösa bitar), "kind", "pos", "d"}; tomt om strålen inte träffar något.
func entity_at(origin: Vector3, dir: Vector3, max_d: float = 80.0) -> Dictionary:
	var h := pick(origin, dir, max_d)
	if h.is_empty():
		return {}
	var en := _entity_root(h["mi"] as Node)
	var e: Dictionary = en.get_meta("entity") if en != null and en.get_meta("entity") is Dictionary else {}
	return {"entity": String(e.get("id", "")), "kind": String(e.get("kind", "")), "pos": h.get("pos", origin + dir * float(h["d"])), "d": float(h["d"])}


## En entitets synliga box i världen (alla dess mesher), till exempel för att tala om för en värd var ett mål syns;
## tom (size noll) om entiteten inte finns.
func entity_box(id: String) -> AABB:
	var n: Variant = _by_id.get(id)
	if n == null or not is_instance_valid(n) or not (n as Node).is_inside_tree():
		_by_id.clear()
		for en: Node3D in _entity_nodes(world):
			var e: Variant = en.get_meta("entity")
			if e is Dictionary:
				_by_id[String((e as Dictionary).get("id", ""))] = en
		n = _by_id.get(id)
	if n == null or not is_instance_valid(n):
		return AABB()
	return _node_box(n as Node3D)


## Nästa träff bortom det som ska hoppas över. Ett varv genom allt som kan träffas (första träffen i
## varje mesh), sedan strålar bara genom de överhoppade meshen: att plocka om hela scenen för varje
## lager i en säng tog 10 ms.
func _pick_past(origin: Vector3, dir: Vector3, first: Dictionary, skips: Array) -> Dictionary:
	var end := origin + dir * 80.0
	var other := {"d": INF}
	var skip_mi: Node3D = first["mi"]
	for n: Node3D in _pick_list:
		if n == skip_mi or not is_instance_valid(n) or not n.is_inside_tree() or not n.is_visible_in_tree():
			continue
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n
			if mi.mesh != null and not mi.has_meta("ws_no_pick"):
				_mesh_ray(mi, mi.mesh, mi.global_transform, origin, end, other, -1)
		else:
			var g: MultiMeshInstance3D = n
			if g.multimesh != null and g.get_aabb().intersects_segment(g.to_local(origin), g.to_local(end)) != null:
				for i: int in g.multimesh.instance_count:
					_mesh_ray(g, g.multimesh.mesh, g.global_transform * g.multimesh.get_instance_transform(i), origin, end, other, i)
	var cur := first
	for guard: int in 16:
		if not _skipped(cur, skips):
			break
		# vidare genom samma mesh
		var at := (cur["pos"] as Vector3) + dir * 0.003
		if other.has("mi") and at.distance_squared_to(origin) >= float(other["d"]):
			cur = {}
			break
		var nxt := {"d": INF}
		var xf: Transform3D = skip_mi.global_transform
		if int(cur["inst"]) >= 0:
			xf = xf * (skip_mi as MultiMeshInstance3D).multimesh.get_instance_transform(int(cur["inst"]))
		_mesh_ray(skip_mi, cur["mesh"] as Mesh, xf, at, end, nxt, int(cur["inst"]))
		if not nxt.has("mi"):
			cur = {}
			break
		nxt["d"] = origin.distance_squared_to(nxt["pos"] as Vector3)
		cur = nxt
	if cur.is_empty() or not cur.has("mi") or (other.has("mi") and float(cur["d"]) > float(other["d"])):
		return other if other.has("mi") else {}
	return cur


func _collect_pick(node: Node) -> void:
	if node is MeshInstance3D or (node is MultiMeshInstance3D and node.has_meta("ws_edit_entities")):
		_pick_list.append(node)
	for c: Node in node.get_children():
		_collect_pick(c)


func _on_node_added(n: Node) -> void:
	if _pick_dirty or world == null:
		return
	if n is MeshInstance3D and world.is_ancestor_of(n):
		_pick_list.append(n as Node3D) # skärvor och flyttade delar: läggs till direkt, ingen omläsning av trädet
	elif n is MultiMeshInstance3D and world.is_ancestor_of(n):
		_pick_dirty = true


func _on_node_removed(n: Node) -> void:
	if (n is MeshInstance3D or n is MultiMeshInstance3D) and world != null and world.is_ancestor_of(n):
		_pick_stale = true


func _ray(node: Node, a: Vector3, b: Vector3, best: Dictionary) -> void:
	if node is Node3D and not (node as Node3D).is_visible_in_tree():
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		if mi.mesh != null and not mi.has_meta("ws_no_pick"):
			_mesh_ray(mi, mi.mesh, mi.global_transform, a, b, best, -1)
	elif node is MultiMeshInstance3D and node.has_meta("ws_edit_entities"):
		var g: MultiMeshInstance3D = node
		if g.multimesh != null and g.get_aabb().intersects_segment(g.to_local(a), g.to_local(b)) != null:
			for i: int in g.multimesh.instance_count:
				var xf := g.global_transform * g.multimesh.get_instance_transform(i)
				_mesh_ray(g, g.multimesh.mesh, xf, a, b, best, i)
	for c: Node in node.get_children():
		_ray(c, a, b, best)


func _mesh_ray(owner_node: Node3D, mesh: Mesh, xf: Transform3D, a: Vector3, b: Vector3, best: Dictionary, inst: int) -> void:
	if mesh == null or is_zero_approx(xf.basis.determinant()):
		return
	var inv := xf.affine_inverse()
	var la := inv * a
	var lb := inv * b
	var box := mesh.get_aabb().grow(0.002)
	if box.intersects_segment(la, lb) == null and not box.has_point(la):
		return
	var key := mesh.get_instance_id()
	if not _tri.has(key):
		var tg := Time.get_ticks_usec()
		if _md.has(key):
			_trimesh_from(mesh, _md[key] as Dictionary)
		else:
			_tri[key] = mesh.generate_triangle_mesh()
		if log_ms:
			print("  trimesh %s %s %.1f ms" % [owner_node.name, owner_node.get_parent().name, (Time.get_ticks_usec() - tg) / 1000.0])
	var tm: TriangleMesh = _tri[key]
	if tm == null:
		return
	var hit := tm.intersect_segment(la, lb)
	if hit.is_empty():
		return
	var p := xf * (hit["position"] as Vector3)
	var d := a.distance_squared_to(p)
	if d < float(best["d"]):
		best["d"] = d
		best["pos"] = p
		best["normal"] = (xf.basis.inverse().transposed() * (hit["normal"] as Vector3)).normalized()
		best["face"] = int(hit["face_index"])
		best["mi"] = owner_node
		best["inst"] = inst
		best["mesh"] = mesh


# ------------------------------------------------------------ vad träffades

func _apply(hit: Dictionary, imp: Dictionary) -> Dictionary:
	var t_start := Time.get_ticks_usec()
	var out := _apply_inner(hit, imp)
	if log_ms:
		print("BREAK %s %s %s broke=%s %.1f ms bodies=%d" % [out.get("kind", "-"), out.get("surface", ""), out.get("material", ""), out.get("broke", false), (Time.get_ticks_usec() - t_start) / 1000.0, _bodies.size()])
	return out


func _apply_inner(hit: Dictionary, imp: Dictionary) -> Dictionary:
	_n += 1
	var mi: MeshInstance3D = null
	if hit["mi"] is MultiMeshInstance3D:
		mi = _extract(hit["mi"] as MultiMeshInstance3D, int(hit["inst"]))
	else:
		mi = hit["mi"]
	if mi == null:
		return {}
	var t1 := Time.get_ticks_usec()
	var ent_node := _entity_root(mi)
	if ent_node == null:
		var piece := _body_of(mi)
		if piece != null and piece.info.has("piece") and imp["cause"] == "shot":
			return _hit_piece(piece, mi, hit, imp)
	var e: Dictionary = ent_node.get_meta("entity") if ent_node != null else {}
	var man := _manifest(e)
	_prof("manifest", t1)
	var brk := break_of(e)
	var si := _surface_of(mi.mesh, int(hit["face"]))
	_prof("surface", t1)
	var sname := _surface_name(mi.mesh, si)
	var mat_id := material_of(sname, brk, man)
	var local: Vector3 = mi.global_transform.affine_inverse() * (hit["pos"] as Vector3)
	var tq := Time.get_ticks_usec()
	var shell := ent_node == null or _structural(ent_node)
	# glaset i ett fönster sitter i byggnadens skal men går sönder som glas (en egen spegelyta per fönster)
	var wall_glass := shell and _is_wall_glass(mi)
	var structural := shell and not wall_glass
	# en skinnad mesh (en figur med skelett): träffytan är vilopositionen, inte den som syns. Den delas inte upp i
	# komponenter (en kropp tog 270 ms, 1/1) och går inte sönder; kulan stannar i den
	var skinned := not structural and mi.skin != null
	var comps: Array = [F.soup()] if structural else ([] if skinned else _comps(mi, si))
	var ci := 0 if structural else (-1 if skinned else _comp_at(comps, local))
	if structural:
		var whole := F.soup()
		whole["v"] = PackedVector3Array([local - Vector3.ONE * 5.0, local + Vector3.ONE * 5.0, local])
		comps = [whole]
	_prof("comps", tq)
	if ci >= 0 and not _known(sname, brk) and not structural:
		mat_id = _guess(mi, si, comps[ci] as Dictionary, mat_id)
	elif structural and not _known(sname, brk):
		# marken (terrängen) är jord, inte puts: ett skott i gräsmattan gav ett stort grått putsmärke
		mat_id = _ground_material() if mi.has_meta("ws_grid") else "plaster"
	# byggnadens vägg med ett material (betong, tegel, regelvägg): kulan betalar för väggens tjocklek
	var wallc := {}
	if structural and not mi.has_meta("ws_grid"):
		wallc = wall_cost(hit["pos"] as Vector3, imp["dir"] as Vector3, hit["normal"] as Vector3)
		if not wallc.is_empty():
			mat_id = String(wallc["material"])
	if wall_glass:
		mat_id = "glass"
	var m: Dictionary = mats.get(mat_id, mats.get("wood", {}))
	var res := {"entity": String(e.get("id", "")), "kind": String(e.get("kind", "")), "variant": int(e.get("variant", 0)), "material": mat_id,
		"at": hit["pos"], "normal": hit["normal"], "broke": false, "cause": imp["cause"], "surface": sname,
		"value": brk.get("value_sek", 0), "shot": imp.get("shot", _shot_no), "dir": imp["dir"], "energy": imp["energy"], "depth": imp["depth"]}
	if ci < 0:
		struck.emit(res)
		return res
	var comp: Dictionary = comps[ci]
	var cbox := _cbox(comp)
	var key := "%d|%d|%d" % [mi.get_instance_id(), si, ci]
	var n_hits := int(_hits.get(key, 0)) + 1
	_hits[key] = n_hits
	var mode: String = m.get("mode", "split")
	# väggar, golv och andra stora saker (husskal, terräng) går aldrig sönder: de får märken
	# En uttryckligt bräcklig del (t.ex. en bred glasskiva) kan vara större än standardgränsen.
	var max_part_m := float(mi.get_meta("ws_break_max_m", BIG_M))
	var big := structural or _largest(cbox.size) * _scale_of(mi) > max_part_m
	var need := _shots_needed(m, cbox, mi)
	var loose := sname in (brk.get("loose", []) as Array)
	# genomslag: vad kulan förlorar i den här delen och var den kommer ut (stora saker och väggar stoppar)
	var thr := _through(m, cbox, local, mi.global_transform.basis.inverse() * (imp["dir"] as Vector3))
	res["skip"] = [mi.get_instance_id(), si, str(cbox)] # kulan har betalat för hela delen: nästa steg går förbi den
	var cost: float = INF if structural else float(thr[0]) # bara byggnaden stoppar allt; en stor bakskiva kostar sin tjocklek
	if not wallc.is_empty():
		cost = float(wallc["cost"])
		res["advance_m"] = float(wallc["advance_m"])
	res["through_j"] = cost
	res["exit_m"] = float(thr[1])
	if imp["cause"] == "shot":
		# föremålet får den del av kulans rörelsemängd som motsvarar energin det tog upp
		var e_in := maxf(float(imp["energy"]), 1.0)
		imp["absorbed"] = minf(cost, e_in)
		imp["impulse"] = float(imp["impulse"]) * clampf(sqrt(minf(cost, e_in) / e_in), 0.05, 1.0)
		# en kula som stannar i delen (eller far på längden genom en bräda) lämnar mycket energi där:
		# det räknas som flera träffar (en hyllbräda knäcks, en dörr spricker)
		var extra := int(float(imp["absorbed"]) / HIT_J)
		if extra > 0:
			n_hits += extra
			_hits[key] = n_hits
	var pos: Vector3 = hit["pos"]
	var nrm: Vector3 = hit["normal"]
	var dir: Vector3 = imp["dir"]
	if imp["cause"] == "shot":
		_play("gunshot", pos, -30.0, 0.0) # nedslaget (själva knallen spelas av den som skjuter)
		if bool(m.get("sparks", false)):
			_sparks(pos, (nrm - dir * 0.3).normalized()) # stålkärnan mot plåt
	if loose and not big and not (bool(m.get("brittle", false)) and imp["cause"] == "shot"):
		# lös del (en bok i hyllan): lossnar och flyger, får ett hål (en tallrik i diskstället krossas i stället)
		var tl := Time.get_ticks_usec()
		var body := _detach(mi, si, ci, m, mat_id, sname, e)
		_prof("detach", tl)
		tl = Time.get_ticks_usec()
		if body != null:
			body.apply_impulse(dir * float(imp["impulse"]) * 1.6, pos - body.global_position)
			_mark_on(body.get_child(0) as Node3D, pos, nrm, 4 if mode == "tear" else 0, m, 0.03)
		_prof("mark", tl)
		tl = Time.get_ticks_usec()
		_sound_for(m, "sound", pos, -8.0)
		res["broke"] = true
		_wake_above(_global_box(mi, cbox), ent_node)
		_prof("sound+wake", tl)
		broke.emit(res)
		struck.emit(res)
		return res
	var breaks := not big and n_hits >= need and mode != "tear" and mode != "crack"
	if mode == "crack" and not big:
		# sprickan stannar på skärmen: aldrig större än avståndet till närmaste kant
		var edge := INF
		var smallest := minf(cbox.size.x, minf(cbox.size.y, cbox.size.z))
		for ax: int in 3:
			if cbox.size[ax] > smallest + 1e-5:
				edge = minf(edge, minf(local[ax] - cbox.position[ax], cbox.end[ax] - local[ax]))
		var csize := clampf(_largest(cbox.size) * 0.55, 0.12, 0.45)
		if edge < INF:
			csize = clampf(minf(csize, edge * 2.0 * _scale_of(mi)), 0.04, 0.45)
		_mark(mi, pos, nrm, 3, m, csize)
		var dies := float(m.get("dies", 0.0))
		if dies > 0.0 and (n_hits >= 2 or float(Rng.hash32(hash(key) ^ (_n * 2654435761)) & 0xFFFF) / 65536.0 < dies):
			# en sprucken skärm slocknar oftast (ibland lyser den vidare med sprickan; nästa träff släcker den)
			var dm := _dead_mat(mi.get_active_material(si))
			if dm != null:
				mi.set_surface_override_material(si, dm)
			_lights_off(ent_node if ent_node != null else mi)
			var sm_s := float(m.get("smoke_s", 0.0))
			if sm_s > 0.0 and not _hits.has(key + "|smoke"):
				# kortslutning: gnistor ur hålet och en tunn rökslinga som stiger en stund
				_hits[key + "|smoke"] = 1
				_sparks(pos, -dir)
				_smoke(pos - dir * 0.04, sm_s)
		_sound_for(m, "sound", pos, -4.0)
		_burst(pos, nrm, mat_id, 18)
		res["broke"] = n_hits == 1
		if n_hits >= 3:
			breaks = true # en sönderskjuten skärm rasar till slut
	elif mode == "tear":
		_mark(mi, pos, nrm, 4, m, 0.035 if imp["cause"] == "shot" else 0.08)
		_burst(pos, nrm, mat_id, 10)
		_sound_for(m, "sound", pos, -14.0)
		res["broke"] = n_hits == 1
	if breaks and ent_node != null and not shell and _body_of(ent_node) == null and String(brk.get("anchor", "rest")) == "rest":
		# ett bärande ben går av: föremålet blir en kropp när formen är ombyggd utan benet, och sviktar mot hörnet
		var gb := _global_box(mi, cbox)
		var eb := _node_box(ent_node)
		var horiz := maxf(gb.size.x, gb.size.z)
		if gb.position.y - eb.position.y < 0.04 and gb.size.y > 0.15 and gb.size.y > 2.5 * horiz:
			_promote_after[ent_node.get_instance_id()] = {"at": Vector3(gb.get_center().x, gb.end.y, gb.get_center().z),
				"j": (imp["dir"] as Vector3) * float(imp["impulse"])}
	if breaks:
		var energy := clampf(float(imp.get("absorbed", imp["energy"])) / 140.0, 0.15, 1.0)
		var tf := Time.get_ticks_usec()
		_fracture(mi, si, ci, m, mat_id, sname, local, energy, dir, imp, e)
		_prof("fracture (main)", tf)
		tf = Time.get_ticks_usec()
		res["broke"] = true
		if bool(m.get("light", false)) or mat_id in (brk.get("light_requires", []) as Array) or sname in (brk.get("light_requires", []) as Array):
			_lights_off(ent_node if ent_node != null else mi)
		broke.emit(res)
		_prof("after fracture", tf)
	elif bool(res["broke"]):
		broke.emit(res) # skärmen spricker, tyget får hål: förstört, fast inget faller isär
	elif mode != "crack" and mode != "tear":
		var kind_mark := 2 if mode == "dent" else (1 if mode == "shatter" else 0)
		_mark(mi, pos, nrm, kind_mark, m, 0.045 if kind_mark == 0 else (0.06 if kind_mark == 2 else 0.14))
		_burst(pos, nrm, mat_id, 8)
		_sound_for(m, "land", pos, -6.0)
	# knuffen: föremål som står fritt, hänger eller redan rör sig
	_prof("effects", tq)
	tq = Time.get_ticks_usec()
	if ent_node != null and not shell:
		var hang: Dictionary = brk.get("hang", {})
		var j := dir * float(imp["impulse"])
		if bool(hang.get("shot_release", false)):
			if imp["cause"] == "shot" and _staged_hang_hit(ent_node, mi, hang, pos, j, int(res["shot"])):
				if not bool(res["broke"]):
					res["broke"] = true
					broke.emit(res)
		elif not big:
			_push(ent_node, brk, man, pos, j, bool(res["broke"]), int(res["shot"]))
	_prof("push", tq)
	# vätska: det som var i (vinet i flaskan, vattnet i vasen) rinner ut; ett element under tryck sprutar
	if ent_node != null and not shell and not ent_node.has_meta("ws_leaked"):
		var liq := _liquid_of(brk, int(e.get("variant", 0)))
		if not liq.is_empty() and (bool(res["broke"]) or (bool(liq.get("jet", false)) and imp["cause"] == "shot")):
			ent_node.set_meta("ws_leaked", true)
			var tlk := Time.get_ticks_usec()
			_leak(ent_node, pos, nrm, liq)
			_prof("leak", tlk)
			res["liquid"] = liq
	# Föremål kan reagera på en bearbetad träff, t.ex. ändra form eller spara delens skick.
	if is_instance_valid(ent_node) and ent_node.has_method("on_breakable_hit"):
		ent_node.call("on_breakable_hit", res)
	struck.emit(res)
	return res


## Kindens break.liquid (eller liquid_by_variant): {"color": [r,g,b], "litres": l, "jet": bool, "seconds": s}.
static func _liquid_of(brk: Dictionary, variant: int) -> Dictionary:
	if brk.has("liquid_by_variant"):
		var lv: Array = brk["liquid_by_variant"]
		if variant < lv.size() and lv[variant] is Dictionary:
			return lv[variant]
		return {}
	return brk.get("liquid", {})


## Vätska ut: ett skvätt där kulan gick in, en stråle om det står under tryck, och en pöl som breder ut sig
## på det som finns under (bordet, golvet).
func _leak(ent_node: Node3D, at: Vector3, nrm: Vector3, liq: Dictionary) -> void:
	var cl: Array = liq.get("color", [0.7, 0.75, 0.78])
	var col := Color(float(cl[0]), float(cl[1]), float(cl[2]))
	var jet := bool(liq.get("jet", false))
	var drops := CPUParticles3D.new()
	drops.amount = 320 if jet else 40
	drops.lifetime = 0.55 if jet else 0.9
	drops.one_shot = not jet
	drops.explosiveness = 0.0 if jet else 0.9
	drops.direction = (nrm + Vector3.UP * 0.15).normalized() if nrm.length() > 0.1 else Vector3.UP
	drops.spread = 3.0 if jet else 60.0
	drops.initial_velocity_min = 2.8 if jet else 0.5
	drops.initial_velocity_max = 3.2 if jet else 1.8
	drops.gravity = Vector3(0, -9.8, 0)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.012, 0.012) if jet else Vector2(0.01, 0.01)
	drops.mesh = qm
	drops.material_override = _drop_mat(col, jet)
	add_child(drops)
	drops.global_position = at + nrm * 0.01
	drops.emitting = true
	var secs := float(liq.get("seconds", 25.0)) if jet else 2.0
	var snd: Node = null
	if String(liq.get("sound", "")) != "" and audio != null and audio.has_method("play"):
		snd = audio.play(String(liq["sound"]), [at.x, at.y, at.z], float(liq.get("db", -8.0)))
	get_tree().create_timer(secs).timeout.connect(func() -> void:
		if is_instance_valid(snd):
			snd.queue_free()
		if is_instance_valid(drops):
			drops.emitting = false
			get_tree().create_timer(2.0).timeout.connect(drops.queue_free))
	# pölen: på det som finns under (strålen landar en bit ut från elementet)
	var land := at
	if jet:
		# strålen landar där kastbanan når golvet: ut ~3 m/s från hålet
		var below := _surface_below(at + Vector3(nrm.x, 0.0, nrm.z).normalized() * 0.1, ent_node)
		var h := at.y - ((below["position"] as Vector3).y if not below.is_empty() else at.y - 0.5)
		var vh := 3.0 * Vector2(nrm.x, nrm.z).length()
		var vy := 3.0 * (nrm.y + 0.15)
		var t := (vy + sqrt(vy * vy + 2.0 * 9.8 * maxf(h, 0.02))) / 9.8
		land = at + Vector3(nrm.x, 0.0, nrm.z).normalized() * clampf(vh * t, 0.1, 2.0)
	var floor_hit := _surface_below(land + Vector3.UP * 0.05, ent_node)
	if floor_hit.is_empty():
		if log_ms:
			print("  läcker: %s men inget under %s" % [ent_node.name, land])
		return
	var fy: float = (floor_hit["position"] as Vector3).y
	# det synliga golvet (parketten, mattan) kan ligga någon centimeter över formen
	# (bara över golvets och markens former; ett bord har sin egen form. Högst några cm: en skärva eller burk som
	# ligger där pölen hamnar ska inte lyfta pölen upp i luften)
	var fc: Object = floor_hit["collider"]
	if fc == _ground or (fc is Node and (fc as Node).has_meta("ws_floor")):
		var vis := pick(Vector3((floor_hit["position"] as Vector3).x, fy + 0.12, (floor_hit["position"] as Vector3).z), Vector3.DOWN, 0.2)
		if not vis.is_empty() and absf((vis["pos"] as Vector3).y - fy) < 0.035:
			fy = maxf(fy, (vis["pos"] as Vector3).y)
	if log_ms:
		var on_name := ""
		for sid0: Variant in _statics:
			if _statics[sid0] == fc and instance_from_id(int(sid0)) is Node:
				on_name = (instance_from_id(int(sid0)) as Node).name
		print("  läcker: %s jet=%s pöl på %s (%s) y=%.3f" % [ent_node.name, jet, (fc as Node).name if fc is Node else "", on_name, fy])
	var raised := not (fc == _ground or (fc is Node and (fc as Node).has_meta("ws_floor")))
	var litres := float(liq.get("litres", 2.5 if jet else 0.3))
	var r_end := clampf(sqrt(litres / 1000.0 / 0.002 / PI), 0.06, 0.3 if raised else 1.1)
	# på marken utomhus sugs vattnet upp: en mörk, matt fläck (en blank pöl på gräset speglade himlen och såg ut
	# som en grå skiva i luften); på golv och bord blir det en blank pöl
	var soak := fc == _ground and col.get_luminance() > 0.4
	if soak:
		r_end *= 0.6
	var pm := MeshInstance3D.new()
	pm.mesh = _puddle_mesh(Rng.hash32(ent_node.get_instance_id()))
	pm.material_override = _wet_mat() if soak else _puddle_mat(col)
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pm)
	var pc := Vector3(land.x, fy + 0.003, land.z) if jet else Vector3((floor_hit["position"] as Vector3).x, fy + 0.003, (floor_hit["position"] as Vector3).z)
	if raised:
		# på ett bord: pölen stannar på skivan (rinner inte ut i luften)
		for sid: Variant in _statics:
			if _statics[sid] == fc:
				var on: Object = instance_from_id(int(sid))
				if on is Node3D:
					var tb := _node_box(on as Node3D)
					var half := minf(tb.size.x, tb.size.z) * 0.5
					r_end = minf(r_end, half * 0.8)
					pc.x = clampf(pc.x, tb.position.x + r_end * 1.1, tb.end.x - r_end * 1.1)
					pc.z = clampf(pc.z, tb.position.z + r_end * 1.1, tb.end.z - r_end * 1.1)
				break
	pm.global_position = pc
	pm.scale = Vector3.ONE * 0.02
	var tw := pm.create_tween()
	tw.tween_property(pm, "scale", Vector3(r_end, 1.0, r_end), secs if jet else 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)


## Materialen för droppar och pölar: ett per färg (samma inställningar = samma shader, förvärmd vid laddningen).
func _drop_mat(col: Color, jet: bool) -> Material:
	var key := "drop_%s_%s" % [jet, col.to_html()]
	if not _mat_cache.has(key):
		var dm := StandardMaterial3D.new()
		dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.albedo_color = Color(minf(col.r * 1.1, 1.0), minf(col.g * 1.1, 1.0), minf(col.b * 1.15, 1.0), 0.8) if jet else Color(col.r, col.g, col.b, 0.85)
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if jet else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		dm.roughness = 0.1
		_mat_cache[key] = dm
	return _mat_cache[key]


func _puddle_mat(col: Color) -> Material:
	var key := "puddle_%s" % col.to_html()
	if not _mat_cache.has(key):
		var mm := StandardMaterial3D.new()
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.albedo_color = Color(col.r * 0.6, col.g * 0.6, col.b * 0.6, 0.55) if col.get_luminance() > 0.4 else Color(col.r, col.g, col.b, 0.8)
		mm.roughness = 0.03
		mm.metallic_specular = 0.9
		mm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_cache[key] = mm
	return _mat_cache[key]


## Blöt mark (vatten på gräs eller jord): mörkare och matt, ingen spegling.
func _wet_mat() -> Material:
	if not _mat_cache.has("wet_ground"):
		var mm := StandardMaterial3D.new()
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.albedo_color = Color(0.02, 0.03, 0.01, 0.28)
		mm.roughness = 0.85
		mm.metallic_specular = 0.25
		mm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_cache["wet_ground"] = mm
	return _mat_cache["wet_ground"]


## Ytan under en punkt (golvet, bordsskivan), förbi lösa bitar och föremålets egen form.
func _surface_below(from: Vector3, ent_node: Node3D) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = []
	var own: Variant = _statics.get(ent_node.get_instance_id())
	if own != null and is_instance_valid(own):
		ex.append((own as StaticBody3D).get_rid())
	var body := _body_of(ent_node)
	if body != null:
		ex.append(body.get_rid())
	for i: int in 6:
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0)
		q.exclude = ex
		var r := space.intersect_ray(q)
		if r.is_empty():
			return {}
		# lösa bitar, och formen av något som just gick sönder (tas bort i slutet av bilden): förbi
		if r["collider"] is DebrisBody or (r["collider"] is Node and (r["collider"] as Node).is_queued_for_deletion()):
			ex.append((r["collider"] as CollisionObject3D).get_rid())
			continue
		return r
	return {}


## En pöl: en platt, ojämn rundel med radien 1 (skalas när den breder ut sig).
static func _puddle_mesh(seed_value: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rs := Rng.Stream.new(seed_value)
	var n := 28
	var rad: Array[float] = []
	var ph1 := rs.rng(0.0, TAU)
	var ph2 := rs.rng(0.0, TAU)
	for i: int in n:
		var a := TAU * float(i) / float(n)
		rad.append(1.0 + 0.18 * sin(a * 2.0 + ph1) + 0.1 * sin(a * 5.0 + ph2) + rs.rng(-0.05, 0.05))
	for i: int in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(a1), 0.0, sin(a1)) * rad[(i + 1) % n])
		st.add_vertex(Vector3(cos(a0), 0.0, sin(a0)) * rad[i])
	return st.commit()


func _known(sname: String, brk: Dictionary) -> bool:
	if (brk.get("surfaces", {}) as Dictionary).has(sname):
		return true
	var base := sname.to_lower()
	var k := base.find("_")
	if k > 0:
		base = base.substr(0, k)
	return mats.has(base) or aliases.has(base) or mats.has(sname.to_lower()) or aliases.has(sname.to_lower())


## Ytor utan känt namn (äldre kinds): genomskinligt material = glas, en platt skiva = papper/duk.
func _guess(mi: MeshInstance3D, si: int, comp: Dictionary, fallback: String) -> String:
	var gk := "%d|%d|%s" % [mi.mesh.get_instance_id(), si, str(F.bounds(comp).size)]
	if not _guess_cache.has(gk):
		_guess_cache[gk] = _guess_now(mi, si, comp, fallback)
	return _guess_cache[gk]


func _guess_now(mi: MeshInstance3D, si: int, comp: Dictionary, fallback: String) -> String:
	var mat := mi.get_active_material(si)
	if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return "glass"
	if mat is ShaderMaterial:
		var code := String((mat as ShaderMaterial).shader.code) if (mat as ShaderMaterial).shader != null else ""
		if code.contains("blend_add") or code.contains("ALPHA =") and code.contains("glass"):
			return "glass"
		if code.contains("mirror"):
			return "mirror"
	var e := F.bounds(comp).size
	if minf(e.x, minf(e.y, e.z)) < 0.002 and maxf(e.x, maxf(e.y, e.z)) > 0.05:
		return "paper"
	return fallback


func _prof(what: String, t0: int) -> void:
	if log_ms:
		print("  %s %.1f ms" % [what, (Time.get_ticks_usec() - t0) / 1000.0])


func _structural(n: Node3D) -> bool:
	if n.has_meta("ws_structural"):
		return bool(n.get_meta("ws_structural"))
	var v := _largest(_node_box(n).size) > 6.0
	n.set_meta("ws_structural", v)
	return v


func material_of(sname: String, brk: Dictionary, man: Dictionary) -> String:
	var over: Dictionary = brk.get("surfaces", {})
	if over.has(sname):
		return String(over[sname])
	var base := sname.to_lower()
	for cut: String in ["_", "-", " "]:
		if mats.has(base) or aliases.has(base):
			break
		var k := base.find(cut)
		if k > 0:
			var head := base.substr(0, k)
			if mats.has(head) or aliases.has(head):
				base = head
	if mats.has(base):
		return base
	if aliases.has(base):
		return String(aliases[base])
	if brk.has("material"):
		return String(brk["material"])
	for t: Variant in man.get("tags", []):
		var tag := String(t)
		if mats.has(tag):
			return tag
	return "wood"


func _shots_needed(m: Dictionary, box: AABB, mi: Node3D) -> int:
	var shots := float(m.get("shots", 0.0))
	if shots <= 0.0:
		return 1
	var s := box.size * _scale_of(mi)
	var e := [s.x, s.y, s.z]
	e.sort()
	var cross_cm := sqrt(maxf(float(e[0]), 0.002) * maxf(float(e[1]), 0.002)) * 100.0
	return maxi(1, roundi(shots * cross_cm))


func _largest(v: Vector3) -> float:
	return maxf(v.x, maxf(v.y, v.z))


func _scale_of(n: Node3D) -> float:
	var s := n.global_transform.basis.get_scale()
	return (absf(s.x) + absf(s.y) + absf(s.z)) / 3.0


# ============================================================ sönderdelning

func _fracture(mi: MeshInstance3D, si: int, ci: int, m: Dictionary, mat_id: String, sname: String,
		local_hit: Vector3, energy: float, dir: Vector3, imp: Dictionary, e: Dictionary) -> void:
	var comps := _comps(mi, si)
	var comp: Dictionary = comps[ci]
	var pkey := "%d|%d|%s" % [mi.get_instance_id(), si, str(F.bounds(comp))]
	if _pending.has(pkey):
		return
	_pending[pkey] = true
	var job := {"comp": comp, "m": m, "mat_id": mat_id, "sname": sname, "local_hit": local_hit, "energy": energy,
		"dir": dir, "imp": imp, "e": e, "mi": mi, "si": si, "pkey": pkey,
		"seed": Rng.hash32(hash(String(e.get("id", str(mi.get_instance_id())))) ^ (si * 7919) ^ (ci * 104729) ^ (_n * 2654435761)),
		"framed": _surface_count_live(mi) > 1 or comps.size() > 1, "wall_glass": _is_wall_glass(mi),
		"snap": _lying(mi, F.bounds(comp))}
	# uppdelningen räknas i en bakgrundstråd; delen syns tills bitarna är klara
	_start_job(job, _compute_pieces, "fracture")


## (tråd) Räknar fram bitarna. Rör inga noder.
static func _compute_pieces(job: Dictionary) -> void:
	var comp: Dictionary = job["comp"]
	var m: Dictionary = job["m"]
	var energy: float = job["energy"]
	var local_hit: Vector3 = job["local_hit"]
	var seed_value: int = job["seed"]
	var box := F.bounds(comp)
	var cells_r: Array = m.get("cells", [4, 10])
	var cells := int(round(lerpf(float(cells_r[0]), float(cells_r[1]), energy)))
	var inner_c := _lin(m.get("inner", [0.8, 0.8, 0.8]) as Array)
	var form: String = m.get("form", "solid")
	var pieces: Array = []
	var ext := box.size
	var order := [[ext.x, 0], [ext.y, 1], [ext.z, 2]]
	order.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var pane := false
	if form == "shell" and float(order[0][0]) < 0.012 and float(order[1][0]) > 0.04 and m.get("mode") == "shatter":
		# platt glas: radiella sprickor i skivans plan
		pane = true
		var az: int = order[0][1]
		var ay: int = order[1][1]
		var ax: int = order[2][1]
		var bx := Vector3.ZERO
		var by := Vector3.ZERO
		var bz := Vector3.ZERO
		bx[ax] = 1.0
		by[ay] = 1.0
		bz[az] = 1.0
		if bx.cross(by).dot(bz) < 0.0:
			bz = -bz
		var basis := Basis(bx, by, bz)
		var c := box.get_center()
		var rel := local_hit - c
		var col: Color = (comp["c"] as PackedColorArray)[0]
		pieces = F.pane(Vector2(ext[ax], ext[ay]), maxf(ext[az], 0.002), Vector2(rel[ax], rel[ay]), seed_value,
			energy, col, inner_c)
		for p: Dictionary in pieces:
			_rotate_piece(p, basis)
			p["center"] = c + basis * (p["center"] as Vector3)
	elif form == "shell":
		var sub := F.subdivide(comp, maxf(box.size.length() / 8.0, 0.01), 2500)
		var sd := F.seeds(box, local_hit, cells, seed_value, 0.45, 0.35)
		pieces = F.voronoi(sub, sd, {"mode": "shell", "thick": float(m.get("thick", 0.004)), "inner": inner_c})
	else:
		var sd := F.seeds(box, local_hit, cells, seed_value, 0.5, 0.3)
		var longest: int = order[2][1]
		if bool(job.get("snap", false)) and String(m.get("mode", "")) == "split" and float(order[2][0]) > 2.5 * float(order[1][0]) and float(order[0][0]) < 0.06 and float(order[2][0]) > 0.3:
			# en bräda (hyllplan, bordsben, ribba): knäcks där kulan tog, två halvor och flisor i brottet
			var h := local_hit[longest]
			var d := maxf(minf(h - box.position[longest], box.end[longest] - h) * 0.9, 0.012)
			var c := box.get_center()
			var a := c
			a[longest] = h - d
			var b := c
			b[longest] = h + d
			sd = PackedVector3Array([a, b])
			var st := Rng.Stream.new(seed_value)
			var spl := Vector3(ext.x * 0.45, ext.y * 0.45, ext.z * 0.45)
			spl[longest] = minf(0.03, d * 0.8)
			for k: int in 4:
				var q := local_hit + Vector3(st.rng(-1, 1) * spl.x, st.rng(-1, 1) * spl.y, st.rng(-1, 1) * spl.z)
				sd.append(c + (q - c).clamp(-ext * 0.5, ext * 0.5))
		var aniso := Vector3.ONE
		if bool(m.get("grain", false)):
			# stickor längs fiberriktningen (komponentens längsta axel)
			aniso[longest] = 0.3
		pieces = F.voronoi(comp, sd, {"mode": "solid", "inner": inner_c, "aniso": aniso})
	pieces.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p["volume"]) > float(q["volume"]))
	# kollisionspunkter räknas här också (inte i huvudtråden)
	for p: Dictionary in pieces:
		p["hull"] = F.hull_points(p, 16)
	(job["out"] as Dictionary)["pieces"] = pieces
	(job["out"] as Dictionary)["pane"] = pane


## Startar ett bakgrundsjobb. Tråden läser bara jobbet och skriver sina resultat i job["out"]; huvudtråden skriver
## inget i jobbet medan tråden går (1/1: uppgiftens id skrevs in efter starten, och tråden skrev sina resultat i
## samma Dictionary som huvudtråden läste varje bildruta; ibland saknades nycklar i tråden eller blev Nil).
func _start_job(job: Dictionary, fn: Callable, label: String) -> void:
	_job_seq += 1
	job["jid"] = _job_seq
	job["out"] = {}
	_task_ids[_job_seq] = WorkerThreadPool.add_task(fn.bind(job), false, label)
	_jobs.append(job)


## Är jobbet klart (eller vänta in det): då läggs trådens resultat i jobbet. true = klart.
func _job_done(job: Dictionary, wait: bool) -> bool:
	var jid := int(job.get("jid", -1))
	if _task_ids.has(jid):
		var tid: int = _task_ids[jid]
		if not wait and not WorkerThreadPool.is_task_completed(tid):
			return false
		WorkerThreadPool.wait_for_task_completion(tid)
		_task_ids.erase(jid)
	if job.has("out"):
		job.merge(job["out"] as Dictionary, true)
		job.erase("out")
	return true


func _exit_tree() -> void:
	# Trådarna räknar bara på sina jobb. Vänta in dem innan världen och jobben frigörs.
	for tid: int in _task_ids.values():
		WorkerThreadPool.wait_for_task_completion(tid)
	_task_ids.clear()


func _jobs_tick() -> void:
	var i := 0
	var t_tick := Time.get_ticks_usec()
	while i < _jobs.size():
		var job: Dictionary = _jobs[i]
		if job.get("type", "") == "static" and Time.get_ticks_usec() - t_tick > 3000:
			i += 1 # färdiga kolliderare läggs ut några per bildruta
			continue
		if _job_done(job, false):
			_jobs.remove_at(i)
			_pending.erase(job.get("pkey", ""))
			if job.get("type", "") == "static":
				var tst := Time.get_ticks_usec()
				_finish_static(job)
				if log_ms and job.has("ms"):
					var jm: Array = job["ms"]
					if float(jm[0]) > 20.0:
						print("  static job %s: %.0f ms (tri %.0f, comps %.0f, %d delar)" % [(job["node"] as Node).name if is_instance_valid(job["node"]) else "?", jm[0], jm[1], jm[2], jm[3]])
				continue
			if job.get("type", "") == "tri":
				var tmesh: Mesh = job["mesh"]
				if is_instance_valid(tmesh) and _tri.has(tmesh.get_instance_id()):
					_tri[tmesh.get_instance_id()] = job.get("tm", null)
				continue
			var t_f := Time.get_ticks_usec()
			if job.get("type", "") == "piece":
				_finish_rebreak(job)
			else:
				_finish_fracture(job)
			_prof("finish %d pieces" % (job["pieces"] as Array).size(), t_f)
			continue
		i += 1
	# bitarna läggs ut några per bildruta
	var n := 0
	var t_s := Time.get_ticks_usec()
	while not _spawn_q.is_empty() and n < 6:
		_spawn_piece(_spawn_q.pop_front() as Dictionary)
		n += 1
	if n > 0:
		_prof("spawn %d" % n, t_s)


func _finish_fracture(job: Dictionary) -> void:
	var mi: MeshInstance3D = job["mi"] if is_instance_valid(job["mi"]) else null
	if mi == null:
		return
	var si: int = job["si"]
	var comps := _comps(mi, si)
	var ci := -1
	for k: int in comps.size():
		if is_same(comps[k], job["comp"]):
			ci = k
			break
	if ci < 0:
		return
	var m: Dictionary = job["m"]
	var mat_id: String = job["mat_id"]
	var sname: String = job["sname"]
	var local_hit: Vector3 = job["local_hit"]
	var energy: float = job["energy"]
	var dir: Vector3 = job["dir"]
	var imp: Dictionary = job["imp"]
	var e: Dictionary = job["e"]
	var pieces: Array = job["pieces"]
	var framed: bool = job["framed"] and job["pane"]
	var box := F.bounds(job["comp"] as Dictionary)
	var seed_value: int = job["seed"]
	var inner_c := _lin(m.get("inner", [0.8, 0.8, 0.8]) as Array)
	# ta bort komponenten ur föremålet
	_remove_comp(mi, si, ci)
	var outer_mat := mi.get_active_material(si)
	var inner_mat := _inner_mat(mat_id, outer_mat, inner_c)
	var xf := mi.global_transform
	var sc := xf.basis.get_scale()
	var rot := Basis(xf.basis.x.normalized(), xf.basis.y.normalized(), xf.basis.z.normalized())
	var hit_g := xf * local_hit
	var spawned := 0
	var glitter := 0
	var st := Rng.Stream.new(seed_value)
	var base_v := Vector3.ZERO
	var host := _body_of(mi)
	if host != null:
		base_v = host.linear_velocity
	var wglass: bool = job.get("wall_glass", false) and job["pane"]
	for p: Dictionary in pieces:
		var vol := float(p["volume"]) * sc.x * sc.y * sc.z
		if wglass and imp["cause"] == "shot" and float(p.get("dist", 0.0)) > 0.045 and vol >= MIN_PIECE_VOL and st.f() < 0.93:
			# en fönsterruta: ett hål där kulan gick, resten sitter kvar sprucken i bågen
			_scale_piece(p, sc)
			var shard := MeshInstance3D.new()
			shard.mesh = _piece_mesh(p, _window_glass_mat(), _window_glass_mat(), sname)
			shard.set_meta("ws_glass_shard", true)
			mi.add_child(shard)
			shard.global_transform = Transform3D(rot, xf * (p["center"] as Vector3))
			_pick_dirty = true
			continue
		if vol < MIN_PIECE_VOL or spawned >= MAX_PIECES_PER_BREAK:
			glitter += 1
			continue
		_scale_piece(p, sc)
		var center_g: Vector3 = xf * ((p["center"] as Vector3))
		# bitar i kanten av en inramad ruta sitter ofta kvar i falsen
		if framed and bool(p.get("edge", false)) and float(p.get("dist", 0.0)) > 0.22 and st.f() < 0.6 and imp["cause"] == "shot":
			var keep := MeshInstance3D.new()
			keep.mesh = _piece_mesh(p, outer_mat, inner_mat, sname)
			mi.add_child(keep)
			keep.global_transform = Transform3D(rot, center_g)
			continue
		var out := (center_g - hit_g)
		var spread := out.normalized() if out.length() > 1e-4 else Vector3.UP
		var kick := 0.6 + 2.4 * energy if imp["cause"] == "shot" else 0.4 + 0.25 * float(imp["energy"])
		if m.get("mode") == "shatter":
			kick *= 1.4
		_spawn_q.append({"piece": p, "mat_id": mat_id, "sname": sname, "depth": int(imp.get("depth", 0)) + 1,
			"kind": String(e.get("kind", "")), "outer": outer_mat, "inner": inner_mat, "m": m, "vol": vol,
			"xf": Transform3D(rot, center_g),
			"v": base_v + spread * kick * st.rng(0.5, 1.2) + dir * kick * st.rng(0.1, 0.6),
			"w": Vector3(st.rng(-1, 1), st.rng(-1, 1), st.rng(-1, 1)) * (4.0 + 10.0 * energy)})
		spawned += 1
	_burst(hit_g, -dir, mat_id, 10 + glitter * 2)
	_sound_for(m, "sound", hit_g, -2.0 + 4.0 * energy)
	_drop_resting(mi, box, e)
	_wake_above(_global_box(mi, box), _entity_root(mi))
	_refresh_static(_entity_root(mi))
	_budget()


## Mesh för en bit; dess data registreras direkt (ingen läsning från RenderingServer senare).
func _piece_mesh(p: Dictionary, outer_mat: Material, inner_mat: Material, sname: String) -> ArrayMesh:
	var mesh := F.to_mesh(p, outer_mat, inner_mat)
	var arrays: Array = []
	var names: Array = []
	var fmts: Array = []
	for key: String in ["outer", "inner"]:
		if not ((p[key] as Dictionary)["v"] as PackedVector3Array).is_empty():
			arrays.append(F.soup_arrays(p[key] as Dictionary))
			names.append(sname)
			fmts.append(0)
	for i: int in mesh.get_surface_count():
		mesh.surface_set_name(i, sname)
	_register(mesh, arrays, fmts, names)
	return mesh


func _spawn_piece(q: Dictionary) -> void:
	var p: Dictionary = q["piece"]
	var m: Dictionary = q["m"]
	var body := _new_body({"piece": p, "material": q["mat_id"], "surface": q["sname"], "depth": q["depth"],
		"kind": q["kind"], "entity": ""})
	var pm := MeshInstance3D.new()
	pm.mesh = _piece_mesh(p, q["outer"] as Material, q["inner"] as Material, String(q["sname"]))
	body.add_child(pm)
	var shape := CollisionShape3D.new()
	var cs := ConvexPolygonShape3D.new()
	cs.points = p.get("hull", F.hull_points(p, 16))
	shape.shape = cs
	body.add_child(shape)
	body.mass = clampf(float(q["vol"]) * float(m.get("density", 1000.0)), 0.003, 40.0)
	add_child(body)
	body.global_transform = q["xf"]
	body.linear_velocity = q["v"]
	body.angular_velocity = q["w"]


static func _rotate_piece(p: Dictionary, b: Basis) -> void:
	for key: String in ["outer", "inner"]:
		var s: Dictionary = p[key]
		var v: PackedVector3Array = s["v"]
		var n: PackedVector3Array = s["n"]
		for i: int in v.size():
			v[i] = b * v[i]
			n[i] = b * n[i]
		s["v"] = v
		s["n"] = n


func _scale_piece(p: Dictionary, sc: Vector3) -> void:
	if sc.is_equal_approx(Vector3.ONE):
		return
	p.erase("hull")
	for key: String in ["outer", "inner"]:
		var s: Dictionary = p[key]
		var v: PackedVector3Array = s["v"]
		for i: int in v.size():
			v[i] = v[i] * sc
		s["v"] = v


## En lös komponent (bok, tallrik) blir en egen kropp, hel.
func _detach(mi: MeshInstance3D, si: int, ci: int, m: Dictionary, mat_id: String, sname: String, e: Dictionary) -> DebrisBody:
	var comp: Dictionary = _comps(mi, si)[ci]
	var tr := Time.get_ticks_usec()
	_remove_comp(mi, si, ci)
	_prof("remove comp", tr)
	var body := _loose_body(mi, si, comp, m, mat_id, sname, e)
	_refresh_static(_entity_root(mi))
	return body


## En lös kropp av en komponent (komponenten tas inte bort här).
func _loose_body(mi: MeshInstance3D, si: int, comp: Dictionary, m: Dictionary, mat_id: String, sname: String, e: Dictionary) -> DebrisBody:
	var box := F.bounds(comp)
	var c := box.get_center()
	var piece := {"outer": comp.duplicate(true), "inner": F.soup(), "center": c, "volume": box.get_volume() * 0.8}
	F._shift(piece["outer"], -c)
	var xf := mi.global_transform
	var sc := xf.basis.get_scale()
	_scale_piece(piece, sc)
	var rot := Basis(xf.basis.x.normalized(), xf.basis.y.normalized(), xf.basis.z.normalized())
	# en hel lös sak (en skål, en burk): bär sitt föremål med sig så att det kan räknas när den går sönder
	var body := _new_body({"piece": piece, "material": mat_id, "surface": sname, "depth": 0, "kind": String(e.get("kind", "")),
		"entity": String(e.get("id", "")), "variant": int(e.get("variant", 0)), "whole": true})
	var pm := MeshInstance3D.new()
	pm.mesh = _piece_mesh(piece, mi.get_active_material(si), null, sname)
	body.add_child(pm)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = (box.size * sc).max(Vector3.ONE * 0.004)
	shape.shape = bs
	body.add_child(shape)
	body.mass = clampf(box.get_volume() * sc.x * sc.y * sc.z * float(m.get("density", 700.0)) * 0.8, 0.02, 30.0)
	add_child(body)
	body.global_transform = Transform3D(rot, xf * c)
	return body


# ------------------------------------------------------------ ytor och komponenter

## Meshets data, läst EN gång (läsningar från RenderingServer väntar in renderingstråden
## och kan kosta en hel bildruta; därför görs de under laddningen eller aldrig).
func _mdata(mesh: Mesh) -> Dictionary:
	var k := mesh.get_instance_id()
	if _md.has(k):
		return _md[k]
	var arrays: Array = []
	var fmts: Array = []
	var names: Array = []
	for i: int in mesh.get_surface_count():
		arrays.append(mesh.surface_get_arrays(i))
		fmts.append(mesh.surface_get_format(i) if mesh is ArrayMesh else 0)
		names.append((mesh as ArrayMesh).surface_get_name(i) if mesh is ArrayMesh else "")
	return _register(mesh, arrays, fmts, names)


func _register(mesh: Mesh, arrays: Array, fmts: Array, names: Array) -> Dictionary:
	var ends := PackedInt32Array()
	var acc := 0
	for a_v: Variant in arrays:
		var a: Array = a_v
		var idx: Variant = a[Mesh.ARRAY_INDEX]
		acc += ((idx as PackedInt32Array).size() if idx != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		ends.append(acc)
	var d := {"arrays": arrays, "fmts": fmts, "names": names, "ends": ends}
	_md[mesh.get_instance_id()] = d
	return d


## Träffyta för ett mesh ur vår egen data (utan att fråga RenderingServer).
func _trimesh_from(mesh: Mesh, d: Dictionary) -> void:
	# en mesh utan trianglar (tom yta) får ingen TriangleMesh: null, så att den inte prövas igen
	var faces: PackedVector3Array = F.faces(d["arrays"] as Array)
	var tm := TriangleMesh.new()
	_tri[mesh.get_instance_id()] = tm if faces.size() >= 3 and faces.size() % 3 == 0 and tm.create_from_faces(faces) else null


func _surface_of(mesh: Mesh, face: int) -> int:
	var e: PackedInt32Array = _mdata(mesh)["ends"]
	for i: int in e.size():
		if face < e[i]:
			return i
	return maxi(e.size() - 1, 0)


func _surface_name(mesh: Mesh, si: int) -> String:
	var names: Array = _mdata(mesh)["names"]
	return String(names[si]) if si < names.size() else ""


func _comps(mi: MeshInstance3D, si: int) -> Array:
	var id := mi.get_instance_id()
	if _live.has(id) and (_live[id] as Dictionary).has(si):
		return (_live[id] as Dictionary)[si]
	var mk := mi.mesh.get_instance_id()
	if not _comp_cache.has(mk):
		_comp_cache[mk] = {}
	var cc: Dictionary = _comp_cache[mk]
	if not cc.has(si):
		var arrays: Array = _mdata(mi.mesh)["arrays"]
		cc[si] = F.components(F.from_arrays(arrays[si] as Array)) if si < arrays.size() else []
	return cc[si]


## En komponents låda, räknad en gång (stora tygdelar har tusentals hörn).
static func _cbox(c: Dictionary) -> AABB:
	var b: Variant = c.get("_box")
	if b is AABB and int(c.get("_box_n", -1)) == (c["v"] as PackedVector3Array).size():
		return b
	var box := F.bounds(c)
	c["_box"] = box
	c["_box_n"] = (c["v"] as PackedVector3Array).size()
	return box


func _comp_at(comps: Array, p: Vector3) -> int:
	var best := -1
	var bd := INF
	var inside: Array[int] = []
	for i: int in comps.size():
		if _cbox(comps[i] as Dictionary).grow(0.003).has_point(p):
			inside.append(i)
	if inside.size() == 1:
		return inside[0] # bara en låda: ingen triangelsökning
	for i: int in inside:
		var s: Dictionary = comps[i]
		var v: PackedVector3Array = s["v"]
		# närmaste triangelmitt avgör (komponenter kan ha överlappande lådor)
		for t: int in v.size() / 3:
			var c := (v[t * 3] + v[t * 3 + 1] + v[t * 3 + 2]) / 3.0
			var d := c.distance_squared_to(p)
			if d < bd:
				bd = d
				best = i
	return best


func _surface_count_live(mi: MeshInstance3D) -> int:
	var n := 0
	for i: int in mi.mesh.get_surface_count():
		if not _comps(mi, i).is_empty():
			n += 1
	return n


## Tar bort en komponent: föremålet får ett eget mesh (det delade cachade rörs inte).
func _remove_comp(mi: MeshInstance3D, si: int, ci: int) -> void:
	_remove_comps(mi, {si: [ci]})


## Tar bort flera komponenter (yta -> komponentindex) och bygger meshet en gång.
func _remove_comps(mi: MeshInstance3D, which: Dictionary) -> void:
	var id := mi.get_instance_id()
	var src: Mesh = mi.mesh
	var before := {}
	for si_v: Variant in which:
		before[si_v] = _comps(mi, int(si_v))
	if not _live.has(id):
		_live[id] = {}
	var live: Dictionary = _live[id]
	for si_v: Variant in which:
		var comps: Array = (before[si_v] as Array).duplicate()
		var cis: Array = (which[si_v] as Array).duplicate()
		cis.sort()
		cis.reverse()
		for ci_v: Variant in cis:
			comps.remove_at(int(ci_v))
		live[si_v] = comps
	var mats_now: Array = []
	for i: int in src.get_surface_count():
		mats_now.append(mi.get_active_material(i))
	var sd := _mdata(src)
	var out := ArrayMesh.new()
	var new_arrays: Array = []
	var new_fmts: Array = []
	for i: int in src.get_surface_count():
		var arr: Array
		var flags := 0
		if live.has(i):
			var s := F.soup()
			for c: Dictionary in live[i]:
				s["v"].append_array(c["v"])
				s["n"].append_array(c["n"])
				s["c"].append_array(c["c"])
				s["u"].append_array(c["u"])
			if (s["v"] as PackedVector3Array).is_empty():
				# tom yta behåller sin plats (ytindex används som nycklar)
				s["v"] = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
				s["n"] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
				s["c"] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
				s["u"] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			arr = F.soup_arrays(s)
		else:
			arr = (sd["arrays"] as Array)[i]
			# egna attribut (CUSTOM0..3) behåller sitt format
			for k: int in 4:
				flags |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM_BASE + k * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
			flags &= int((sd["fmts"] as Array)[i])
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
		out.surface_set_name(i, String((sd["names"] as Array)[i]))
		out.surface_set_material(i, mats_now[i] as Material)
		new_arrays.append(arr)
		new_fmts.append(flags)
	# komponenterna i ytor som inte ändrats följer med till det nya meshet
	var mk := src.get_instance_id()
	if _comp_cache.has(mk):
		var cc: Dictionary = _comp_cache[mk]
		for i_v: Variant in cc:
			if not live.has(i_v):
				live[i_v] = cc[i_v]
	var nd := _register(out, new_arrays, new_fmts, sd["names"] as Array)
	# träffytan byggs i bakgrunden; under tiden (några bildrutor) går skott rakt igenom föremålet
	_tri[out.get_instance_id()] = null
	var job := {"type": "tri", "mesh": out, "arrays": nd["arrays"]}
	_start_job(job, _compute_tri, "trimesh")
	mi.mesh = out
	_tri.erase(src.get_instance_id())
	var er := _entity_root(mi)
	if er != null:
		_box_cache.erase(er.get_instance_id())


static func _compute_tri(job: Dictionary) -> void:
	var tm := TriangleMesh.new()
	if tm.create_from_faces(F.faces(job["arrays"] as Array)):
		(job["out"] as Dictionary)["tm"] = tm


## En instans i en MultiMesh blir en egen nod (så att den kan gå sönder ensam).
func _extract(g: MultiMeshInstance3D, i: int) -> MeshInstance3D:
	var ents: Array = g.get_meta("ws_edit_entities", [])
	var xf := g.global_transform * g.multimesh.get_instance_transform(i)
	var holder := Node3D.new()
	if i < ents.size():
		holder.set_meta("entity", ents[i])
	g.get_parent().add_child(holder)
	holder.global_transform = xf
	var mi := MeshInstance3D.new()
	mi.mesh = g.multimesh.mesh
	mi.material_override = g.material_override
	holder.add_child(mi)
	g.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 1e-5), Vector3(0, -1000, 0)))
	_queue.push_front(holder)
	return mi


# ============================================================ rörelse

func _new_body(info: Dictionary) -> DebrisBody:
	var b := DebrisBody.new()
	b.owner_b = self
	b.info = info
	_bodies.append(b)
	return b


func _body_of(n: Node) -> DebrisBody:
	var p := n
	while p != null and p != world:
		if p is DebrisBody:
			return p
		p = p.get_parent()
	return null


## Knuffen från en träff: fritt stående föremål blir kroppar, hängande gungar och lossnar.
func _push(ent_node: Node3D, brk: Dictionary, man: Dictionary, at: Vector3, j: Vector3, broke_part: bool, shot: int) -> void:
	var anchor: String = brk.get("anchor", "rest")
	var body := _body_of(ent_node)
	if body != null:
		if body.info.has("joint"):
			# hänger redan i sin spik eller sladd: varje träff räknas mot att den lossnar
			_hang_count(body, at, j, shot)
			return
		body.freeze = false
		body.sleeping = false
		body.apply_impulse(j, at - body.global_position)
		return
	var hang: Dictionary = brk.get("hang", {})
	if hang.is_empty() and not brk.has("anchor"):
		# äldre kinds: en nod Hang (tavlor, speglar) eller Pendant (taklampor) hänger
		if ent_node.has_node("Hang"):
			hang = {"node": "Hang", "strength": 2}
		elif ent_node.has_node("Pendant"):
			hang = {"node": "Pendant", "strength": 3, "ball": true}
	if not hang.is_empty():
		var hn := ent_node.get_node_or_null(String(hang.get("node", "Hang"))) as Node3D
		if hn != null:
			var hanging := _hang_body(ent_node, hn, hang, true)
			if hanging != null:
				_hang_count(hanging, at, j, shot)
		return
	if anchor != "rest" or bool(man.get("solid", false)) and _mass_of(ent_node, brk) > 60.0:
		return
	if _promote_after.has(ent_node.get_instance_id()):
		return # benet gick av: blir en kropp när formen är ombyggd (_finish_static)
	if not _supported(ent_node):
		return # sitter på väggen eller i taket utan att hänga: rör sig inte
	var mass := _mass_of(ent_node, brk)
	# en kula rubbar inte en säng eller byrå; att en del gick sönder får bara lätta saker att tappa balansen
	if j.length() / mass < 0.08 and not (broke_part and mass < 25.0):
		return
	var b := promote(ent_node, brk)
	if b != null:
		b.apply_impulse(j, at - b.global_position)


## Står föremålet på något (golv, bord, hylla)? Annars sitter det fast på vägg eller i tak.
func _supported(ent_node: Node3D) -> bool:
	var box := _node_box(ent_node)
	if box.size == Vector3.ZERO:
		return false
	var space := get_world_3d().direct_space_state
	var own: Variant = _statics.get(ent_node.get_instance_id())
	var ex: Array[RID] = []
	if own != null and is_instance_valid(own):
		ex.append((own as StaticBody3D).get_rid())
	var y := box.position.y + 0.02
	var c := box.get_center()
	var h := box.size * 0.35
	for o: Vector2 in [Vector2.ZERO, Vector2(h.x, h.z), Vector2(-h.x, h.z), Vector2(h.x, -h.z), Vector2(-h.x, -h.z)]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(c.x + o.x, y, c.z + o.y), Vector3(c.x + o.x, y - 0.12, c.z + o.y))
		q.exclude = ex
		if not space.intersect_ray(q).is_empty():
			return true
	return false


## Gör ett föremål till en fysikkropp (det faller, välter, knuffas).
func promote(ent_node: Node3D, brk: Dictionary = {}) -> DebrisBody:
	var existing := _body_of(ent_node)
	if existing != null:
		existing.freeze = false
		return existing
	if brk.is_empty():
		brk = break_of(ent_node.get_meta("entity", {}) as Dictionary)
	var e: Dictionary = ent_node.get_meta("entity", {})
	var gx := ent_node.global_transform
	var bxf := Transform3D(gx.basis.orthonormalized(), gx.origin)
	var ready: Array = []
	var sb: Variant = _statics.get(ent_node.get_instance_id())
	if sb != null and is_instance_valid(sb) and (sb as Node3D).global_transform.is_equal_approx(bxf):
		ready = (sb as Node).get_meta("shapes", [])
	var tp := Time.get_ticks_usec()
	if ready.is_empty():
		if log_ms:
			print("  promote %s: formerna räknas om (statiska formen saknas eller har flyttats)" % ent_node.name)
		var inv0 := bxf.affine_inverse()
		for pts: PackedVector3Array in _hull_shapes(ent_node, 12):
			var local := PackedVector3Array()
			for p: Vector3 in pts:
				local.append(inv0 * p)
			var cs := ConvexPolygonShape3D.new()
			cs.points = local
			ready.append(cs)
	if ready.is_empty():
		return null
	var body := _new_body({"entity": String(e.get("id", "")), "kind": String(e.get("kind", "")), "variant": int(e.get("variant", 0)), "depth": 0})
	add_child(body)
	body.global_transform = bxf
	ent_node.reparent(body, true)
	for cs: Variant in ready:
		var sh := CollisionShape3D.new()
		sh.shape = cs as Shape3D
		body.add_child(sh)
	_prof("promote shapes", tp)
	tp = Time.get_ticks_usec()
	body.mass = _mass_of(ent_node, brk)
	_drop_static(ent_node)
	_prof("promote body", tp)
	tp = Time.get_ticks_usec()
	_wake_above(_node_box(ent_node), ent_node)
	_prof("promote wake", tp)
	return body


func _mass_of(ent_node: Node3D, brk: Dictionary) -> float:
	if brk.has("mass_kg"):
		return float(brk["mass_kg"])
	if ent_node.has_meta("ws_mass"):
		return float(ent_node.get_meta("ws_mass"))
	var mass := 0.0
	for mi: MeshInstance3D in _meshes(ent_node):
		var sc := _scale_of(mi)
		for si: int in mi.mesh.get_surface_count():
			var m: Dictionary = mats.get(material_of(_surface_name(mi.mesh, si), brk, {}), {})
			var dens := float(m.get("density", 700.0))
			for c: Dictionary in _comps(mi, si):
				var box := F.bounds(c)
				var v := box.get_volume() * pow(sc, 3.0)
				if m.get("form") == "shell":
					var s := box.size * sc
					v = 2.0 * (s.x * s.y + s.y * s.z + s.x * s.z) * float(m.get("thick", 0.003)) * 0.6
				else:
					v *= 0.55
				mass += v * dens
	mass = clampf(mass, 0.05, 400.0)
	ent_node.set_meta("ws_mass", mass)
	return mass


## Konvexa höljen (i världen) för ett föremåls komponenter; de minsta slås ihop.
func _hull_shapes(ent_node: Node3D, max_n: int) -> Array:
	var items: Array = []
	for mi: MeshInstance3D in _meshes(ent_node):
		var xf := mi.global_transform
		for si: int in mi.mesh.get_surface_count():
			for c: Dictionary in _comps(mi, si):
				var v: PackedVector3Array = c["v"]
				if v.size() < 9:
					continue
				var box := F.bounds(c)
				var pts := F.hull_points({"outer": c, "inner": F.soup()}, 32)
				var g := PackedVector3Array()
				for p: Vector3 in pts:
					g.append(xf * p)
				items.append([box.get_volume() + box.size.length() * 1e-4, g])
	items.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var out: Array = []
	var rest := PackedVector3Array()
	for i: int in items.size():
		if i < max_n - 1:
			out.append(items[i][1])
		else:
			rest.append_array(items[i][1] as PackedVector3Array)
	if rest.size() >= 4:
		var thin := PackedVector3Array()
		var step := maxi(1, rest.size() / 48)
		for i: int in range(0, rest.size(), step):
			thin.append(rest[i])
		out.append(thin)
	return out


## Krockformer i upphängningens ram. En sladd eller kedja kan ligga utanför delens krockform.
func _hang_shapes(hn: Node3D, hang: Dictionary) -> Array:
	var shape_node := hn.get_node_or_null(String(hang.get("shape_node", "."))) as Node3D
	if shape_node == null:
		return []
	var inv := Transform3D(hn.global_transform.basis.orthonormalized(), hn.global_transform.origin).affine_inverse()
	var out: Array = []
	for pts: PackedVector3Array in _hull_shapes(shape_node, 8):
		var local := PackedVector3Array()
		for p: Vector3 in pts:
			local.append(inv * p)
		var cs := ConvexPolygonShape3D.new()
		cs.points = local
		out.append(cs)
	return out


## En upphängd del gungar i en led eller blir en fri kropp direkt. Fästet stannar kvar.
func _hang_body(ent_node: Node3D, hn: Node3D, hang: Dictionary, pinned: bool) -> DebrisBody:
	var staged := bool(hang.get("shot_release", false))
	if staged and _static_pending.has(ent_node.get_instance_id()):
		_static_for(ent_node, true) # avsluta det gamla jobbet innan den flyttbara delen tas ut
	var ready: Array = hn.get_meta("ws_hang_shapes", [])
	if ready.is_empty():
		ready = _hang_shapes(hn, hang)
	if ready.is_empty():
		return null
	var e: Dictionary = ent_node.get_meta("entity", {})
	var body := _new_body({"entity": String(e.get("id", "")), "kind": String(e.get("kind", "")), "variant": int(e.get("variant", 0)), "depth": 0})
	var hx := hn.global_transform
	add_child(body)
	body.global_transform = Transform3D(hx.basis.orthonormalized(), hx.origin)
	body.set_meta("entity", e)
	hn.reparent(body, true)
	for cs: Shape3D in ready:
		var sh := CollisionShape3D.new()
		sh.shape = cs
		body.add_child(sh)
	body.mass = clampf(_mass_of(hn, hang), 0.3, 30.0)
	body.angular_damp = 0.4
	if pinned:
		var anchor := StaticBody3D.new()
		add_child(anchor)
		anchor.global_position = hx.origin
		var joint := PinJoint3D.new()
		add_child(joint)
		joint.global_position = hx.origin
		joint.node_a = joint.get_path_to(anchor)
		joint.node_b = joint.get_path_to(body)
		body.info["joint"] = {"node": joint, "anchor": anchor, "hits": 0, "config": hang}
	if staged:
		body.continuous_cd = true
		_refresh_static(ent_node)
	else:
		_drop_static(ent_node)
	return body


## Räknar separata skott i den rörliga delen. Stora delar kan också lossna vid ett fäste.
func _staged_hang_hit(ent_node: Node3D, mi: MeshInstance3D, hang: Dictionary, at: Vector3, j: Vector3, shot: int) -> bool:
	var hn := ent_node.get_node_or_null(String(hang.get("node", "Hang"))) as Node3D
	if hn == null or not hn.is_ancestor_of(mi):
		return false
	var body := _body_of(hn)
	if body != null and not body.info.has("joint"):
		body.sleeping = false
		body.freeze = false
		body.apply_impulse(j, at - body.global_position)
		return false
	var shots: Array = hn.get_meta("ws_hang_shots", [])
	if shot in shots:
		return false
	shots.append(shot)
	hn.set_meta("ws_hang_shots", shots)
	var release := shots.size() >= int(hang.get("strength", 2))
	if body == null and (release or bool(hang.get("swing", true))):
		body = _hang_body(ent_node, hn, hang, not release)
		if body == null:
			shots.pop_back()
			return false
	if body == null:
		return false
	var first_torn: Array = hang.get("first_torn", [])
	if shots.size() == 1:
		_tear_off(ent_node, first_torn)
	if release:
		_release_hang(body, hang, at)
	body.sleeping = false
	body.apply_impulse(j * float(hang.get("kick", 1.5)), at - body.global_position)
	return release or (shots.size() == 1 and not first_torn.is_empty())


## Ytorna (hang.torn, t.ex. sladden) försvinner när det som hängde lossnar: de slets av och blev kvar.
func _tear_off(b: Node, names: Array) -> void:
	if names.is_empty():
		return
	for c: Node in b.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var which := {}
		for si: int in mi.mesh.get_surface_count():
			if _surface_name(mi.mesh, si) in names:
				var all: Array = []
				for ci: int in _comps(mi, si).size():
					all.append(ci)
				if not all.is_empty():
					which[si] = all
		if not which.is_empty():
			_remove_comps(mi, which)


var _shot_no := 0
func _hang_count(body: DebrisBody, at: Vector3, j: Vector3, shot: int) -> void:
	var h: Dictionary = body.info["joint"]
	if int(h.get("shot", -1)) != shot:
		h["hits"] = int(h["hits"]) + 1
		h["shot"] = shot
	body.sleeping = false
	body.freeze = false
	var hang: Dictionary = h["config"]
	if int(h["hits"]) >= int(hang.get("strength", 2)):
		_release_hang(body, hang, at)
	body.apply_impulse(j * 1.5, at - body.global_position)


func _release_hang(body: DebrisBody, hang: Dictionary, at: Vector3) -> void:
	if body.info.has("joint"):
		var h: Dictionary = body.info["joint"]
		(h["node"] as Node).queue_free()
		(h["anchor"] as Node).queue_free()
		body.info.erase("joint")
	_lights_off(body) # sladden slits av: en nedfallen taklampa lyser inte
	_tear_off(body, hang.get("torn", []) as Array)
	_play("knock", at, -12.0, 0.05)


## Något slog i något: går det sönder?
func landed(body: DebrisBody, speed: float, at: Vector3, other_id: int = 0) -> void:
	if not is_instance_valid(body):
		return
	var info := body.info
	_crush(body, speed, at, other_id)
	var mat_id: String = info.get("material", "")
	if info.has("piece"):
		var m: Dictionary = mats.get(mat_id, {})
		_sound_for(m, "land", at, clampf(-26.0 + speed * 4.0, -30.0, -6.0), 0.04)
		var fall := float(m.get("fall_mps", 0.0))
		var p: Dictionary = info["piece"]
		if fall > 0.0 and speed > fall * 1.6 and int(info.get("depth", 1)) < 3 and float(p["volume"]) > 6e-6:
			_rebreak(body, speed, at)
		return
	# helt föremål: spröda delar nära kontakten går sönder
	fell.emit({"entity": info.get("entity", ""), "kind": info.get("kind", ""), "variant": info.get("variant", 0), "speed": speed, "at": at})
	var any := false
	for mi: MeshInstance3D in _meshes(body):
		var e: Dictionary = {}
		var en := _entity_root(mi)
		if en != null:
			e = en.get_meta("entity", {})
		var brk := break_of(e)
		for si: int in mi.mesh.get_surface_count():
			var mat2 := material_of(_surface_name(mi.mesh, si), brk, _manifest(e))
			var m2: Dictionary = mats.get(mat2, {})
			var fall2 := float(m2.get("fall_mps", 0.0))
			if fall2 <= 0.0 or speed < fall2:
				continue
			var comps := _comps(mi, si)
			for ci: int in range(comps.size() - 1, -1, -1):
				var cb := _global_box(mi, F.bounds(comps[ci] as Dictionary))
				if cb.grow(0.25).has_point(at) or cb.get_center().distance_to(at) < 0.35:
					var local := mi.global_transform.affine_inverse() * at
					local = F.bounds(comps[ci] as Dictionary).get_center().lerp(local, 0.5)
					var res := {"entity": String(e.get("id", "")), "kind": String(e.get("kind", "")), "variant": int(e.get("variant", 0)), "material": mat2,
						"at": at, "cause": "fall", "surface": _surface_name(mi.mesh, si), "value": brk.get("value_sek", 0)}
					_fracture(mi, si, ci, m2, mat2, _surface_name(mi.mesh, si), local, clampf(speed / 6.0, 0.2, 1.0),
						Vector3.DOWN, {"cause": "fall", "energy": speed, "depth": 0}, e)
					res["broke"] = true
					broke.emit(res)
					any = true
	if not any:
		_play("thud", at, clampf(-24.0 + speed * 3.0, -26.0, -4.0), 0.1)


## Det som faller slår sönder det det landar på (glaset under boken, tallriken under hyllbrädan):
## fallenergin mot sprött material nära kontakten. Kombos.
const CRUSH_J := 4.0 # så mycket fallenergi krossar glas och porslin
func _crush(body: DebrisBody, speed: float, at: Vector3, other_id: int) -> void:
	if other_id == 0 or speed < 1.2:
		return
	var ke := 0.5 * body.mass * speed * speed
	if ke < CRUSH_J:
		return
	var other: Object = instance_from_id(other_id)
	if other is DebrisBody:
		var ob := other as DebrisBody
		if ob != body and bool(ob.info.get("whole", false)) and bool((mats.get(String(ob.info.get("material", "")), {}) as Dictionary).get("brittle", false)):
			_rebreak(ob, speed, at)
		return
	var ent: Node3D = null
	for sid: Variant in _statics:
		if _statics[sid] == other:
			var on: Object = instance_from_id(int(sid))
			if on is Node3D:
				ent = on as Node3D
			break
	if log_ms:
		print("  landar på %s (%s) %.1f J" % [ent.name if ent != null else str(other), String(ent.get_meta("entity", {}).get("kind", "")) if ent != null else "-", ke])
	if ent == null or not is_instance_valid(ent) or _structural(ent):
		return
	var e: Dictionary = ent.get_meta("entity", {})
	var brk := break_of(e)
	var man := _manifest(e)
	for mi: MeshInstance3D in _meshes(ent):
		for si: int in mi.mesh.get_surface_count():
			var sname := _surface_name(mi.mesh, si)
			var mat2 := material_of(sname, brk, man)
			var m2: Dictionary = mats.get(mat2, {})
			if not bool(m2.get("brittle", false)):
				continue
			var comps := _comps(mi, si)
			for ci: int in comps.size():
				var cb := _global_box(mi, F.bounds(comps[ci] as Dictionary))
				if not cb.grow(0.03).has_point(at):
					continue
				var local := mi.global_transform.affine_inverse() * at
				var res := {"entity": String(e.get("id", "")), "kind": String(e.get("kind", "")), "variant": int(e.get("variant", 0)), "material": mat2,
					"at": at, "cause": "fall", "surface": sname, "value": brk.get("value_sek", 0), "broke": true}
				_fracture(mi, si, ci, m2, mat2, sname, local, clampf(ke / 40.0, 0.2, 1.0), Vector3.DOWN,
					{"cause": "fall", "energy": speed, "depth": 0}, e)
				broke.emit(res)
				if log_ms:
					print("  krossad av fall: %s %s (%.0f J)" % [ent.name, mat2, ke])
				return


func _rebreak(body: DebrisBody, speed: float, at: Vector3) -> void:
	# högst en ny uppdelning åt gången (de görs i huvudtråden och är små)
	if _clock - _last_rebreak < 0.05:
		# flera landar samtidigt (en hylla rasar): de väntar sin tur i stället för att bli hela
		if _rebreak_wait.size() < 24:
			_rebreak_wait.append([body, speed, at])
		return
	_last_rebreak = _clock
	var t_rb := Time.get_ticks_usec()
	_rebreak_now(body, speed, at)
	_prof("rebreak", t_rb)


func _rebreak_now(body: DebrisBody, speed: float, at: Vector3) -> void:
	var info := body.info
	if info.has("rebreaking"):
		return
	info["rebreaking"] = true
	_whole_broke(body, "fall", at)
	var p: Dictionary = info["piece"]
	var m: Dictionary = mats.get(String(info["material"]), {})
	# hela biten (yta + brottytor) blir en soppa som delas igen, i bakgrunden
	var s := (p["outer"] as Dictionary).duplicate(true)
	var inner: Dictionary = p["inner"]
	s["v"].append_array(inner["v"])
	s["n"].append_array(inner["n"])
	s["c"].append_array(inner["c"])
	s["u"].append_array(inner["u"])
	var job := {"type": "piece", "soup": s, "local": body.global_transform.affine_inverse() * at,
		"seed": Rng.hash32(body.get_instance_id() ^ (_n * 7919)), "m": m, "body": body, "speed": speed, "at": at,
		"inner": _lin(m.get("inner", [0.8, 0.8, 0.8]) as Array)}
	_n += 1
	_start_job(job, _compute_rebreak, "rebreak")


static func _compute_rebreak(job: Dictionary) -> void:
	var s: Dictionary = job["soup"]
	var parts := F.voronoi(s, F.seeds(F.bounds(s), job["local"] as Vector3, 3, int(job["seed"]), 0.5, 0.4),
		{"mode": "solid", "inner": job["inner"]})
	for q: Dictionary in parts:
		q["hull"] = F.hull_points(q, 12)
	(job["out"] as Dictionary)["pieces"] = parts


func _finish_rebreak(job: Dictionary) -> void:
	var body: DebrisBody = job["body"] if is_instance_valid(job["body"]) else null
	if body == null:
		return
	var info := body.info
	var m: Dictionary = job["m"]
	var speed: float = job["speed"]
	var at: Vector3 = job["at"]
	var mi := body.get_child(0) as MeshInstance3D
	var outer_mat: Material = mi.get_active_material(0) if mi != null else null
	var inner_mat := _inner_mat(String(info["material"]), outer_mat, job["inner"] as Color)
	var xf := body.global_transform
	var st := Rng.Stream.new(int(job["seed"]))
	for q: Dictionary in job["pieces"]:
		if float(q["volume"]) < MIN_PIECE_VOL:
			continue
		_spawn_q.append({"piece": q, "mat_id": info["material"], "sname": String(info.get("surface", "")),
			"depth": int(info.get("depth", 1)) + 1, "kind": info.get("kind", ""), "outer": outer_mat, "inner": inner_mat,
			"m": m, "vol": q["volume"], "xf": Transform3D(xf.basis, xf * (q["center"] as Vector3)),
			"v": body.linear_velocity * 0.3 + Vector3(st.rng(-1, 1), st.rng(0.3, 1.2), st.rng(-1, 1)) * speed * 0.25,
			"w": Vector3(st.rng(-1, 1), st.rng(-1, 1), st.rng(-1, 1)) * 8.0})
	_burst(at, Vector3.UP, String(info["material"]), 8)
	_sound_for(m, "sound", at, -14.0 + speed, 0.05)
	_bodies.erase(body)
	body.queue_free()


func settled(body: DebrisBody) -> void:
	if not is_instance_valid(body) or body.info.has("joint"):
		return
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.freeze = true


## Håller antalet kroppar nere: de äldsta som legat stilla förlorar sin kollision.
func _budget() -> void:
	_bodies = _bodies.filter(func(b: Variant) -> bool: return is_instance_valid(b))
	var extra := _bodies.size() - max_bodies
	var i := 0
	while extra > 0 and i < _bodies.size():
		var b: DebrisBody = _bodies[i]
		if b.info.has("piece") and (b.freeze or b.sleeping or b.age > 6.0):
			# biten ligger kvar som ett mesh utan fysik
			var mesh_n := b.get_child(0) as Node3D
			if mesh_n != null:
				var xf := mesh_n.global_transform
				mesh_n.reparent(self)
				mesh_n.global_transform = xf
			_bodies.remove_at(i)
			b.queue_free()
			extra -= 1
			continue
		i += 1


## När något under försvinner (hyllplan, bord) faller det som stod på det.
## Delar av samma föremål som vilade på den krossade delen (frukten i skålen, ljuset i stakens skål,
## blommorna i vasen) lossnar och faller. Bara små delar vars underkant ligger inom den krossade delens
## höjd och vars mitt står över den; aldrig fler än MAX_DROP.
const MAX_DROP := 32
func _drop_resting(mi: MeshInstance3D, gone: AABB, e: Dictionary) -> void:
	if mi.mesh == null:
		return
	var brk := break_of(e)
	if String(brk.get("anchor", "rest")) == "ceiling":
		return # i en taklampa hänger delarna i sladden: sladden ovanför globen vilar inte på den
	var man := _manifest(e)
	var which := {} # yta -> komponentindex som faller
	var dropped := 0
	var under: Array[AABB] = [gone]
	# flera varv: det som låg på det som föll faller också (frukten överst i högen)
	for round_i: int in 3:
		var fell: Array[AABB] = []
		for si: int in mi.mesh.get_surface_count():
			var comps := _comps(mi, si)
			for ci: int in comps.size():
				if dropped >= MAX_DROP:
					break
				if which.has(si) and ci in (which[si] as Array):
					continue
				var b := F.bounds(comps[ci] as Dictionary)
				if b.size != Vector3.ZERO and _largest(b.size) * _scale_of(mi) < 0.35 and (_rests_on(b, under) or (round_i > 0 and _attached_to(b, under))):
					if not which.has(si):
						which[si] = []
					(which[si] as Array).append(ci)
					fell.append(b)
					dropped += 1
		if log_ms and not fell.is_empty():
			print("  drop resting: %d delar (varv %d)" % [fell.size(), round_i + 1])
		if fell.is_empty() or dropped >= MAX_DROP:
			break
		under = fell
	if which.is_empty():
		return
	# lossnar glödlampan (bordslampans fot krossas och skärmen med lampan faller) slocknar lampan
	var needs: Array = brk.get("light_requires", [])
	for si_v0: Variant in which:
		var sn := _surface_name(mi.mesh, int(si_v0))
		if sn in needs or material_of(sn, brk, man) in needs or bool((mats.get(material_of(sn, brk, man), {}) as Dictionary).get("light", false)):
			var root := _entity_root(mi)
			_lights_off(root if root != null else mi)
			break
	for si_v: Variant in which:
		var si := int(si_v)
		var comps := _comps(mi, si)
		var sname := _surface_name(mi.mesh, si)
		var mat_id := material_of(sname, brk, man)
		for ci_v: Variant in which[si_v]:
			_loose_body(mi, si, comps[int(ci_v)] as Dictionary, mats.get(mat_id, mats.get("wood", {})), mat_id, sname, e)
	_remove_comps(mi, which)


static func _rests_on(b: AABB, under: Array[AABB]) -> bool:
	var c := b.get_center()
	for u: AABB in under:
		if minf(u.size.x, u.size.z) < 0.015:
			continue # en stående ruta (tavelglaset, luckans glas): på den vilar ingenting
		var f := u.grow(0.01)
		if b.position.y >= u.position.y - 0.005 and b.position.y <= u.end.y + 0.01 \
				and c.x > f.position.x and c.x < f.end.x and c.z > f.position.z and c.z < f.end.z:
			return true
	return false


## Sitter fast på något som föll (muggens öra på muggen): litet, rör vid det och börjar inte under det.
static func _attached_to(b: AABB, fell: Array[AABB]) -> bool:
	for u: AABB in fell:
		if b.get_volume() < u.get_volume() and b.position.y >= u.position.y - 0.002 and b.intersects(u.grow(0.003)):
			return true
	return false


func _wake_above(box: AABB, except: Node) -> void:
	var top := box.end.y
	var probe := AABB(Vector3(box.position.x - 0.02, top - 0.06, box.position.z - 0.02), Vector3(box.size.x + 0.04, 0.5, box.size.z + 0.04))
	for b_v: Variant in _bodies:
		if not is_instance_valid(b_v):
			continue
		var b: DebrisBody = b_v
		if b.freeze and probe.has_point(b.global_position):
			b.freeze = false
			b.sleeping = false
	var pc := probe.get_center()
	var reach := probe.size.length() * 0.5 + 2.5
	for n: Node in _entity_nodes(world):
		if n == except or (n as Node3D).global_position.distance_to(pc) > reach or _body_of(n) != null:
			continue
		var nb := _cached_box(n as Node3D)
		if nb.size == Vector3.ZERO:
			continue
		if absf(nb.position.y - top) < 0.08 and nb.intersects(probe) and nb.size.y < 1.2:
			var brk := break_of(n.get_meta("entity", {}) as Dictionary)
			if String(brk.get("anchor", "rest")) == "rest" and not _wake_q.has(n):
				# görs i de närmaste bildrutorna, ett par i taget (sex saker på ett bord i samma bildruta: 9 ms)
				_wake_q.append(n)


# ============================================================ kolliderare

func _colliders_near(at: Vector3, r: float) -> void:
	_structure_colliders(at, r)
	for n: Node in _entity_nodes(world):
		if (n as Node3D).global_position.distance_to(at) < r + 1.5:
			_static_for(n as Node3D, true)


## Väggar, bjälklag och marken som enkla former (de som är närmare än r från at). Byggs alla under
## laddningen; förut byggdes de vid första skottet och det kostade 7 ms mitt i skottet.
func _structure_colliders(at: Vector3, r: float) -> void:
	if ctx != null and ctx.get("structure") != null:
		var stc: Object = ctx.structure
		var walls: Array = stc.walls
		for i: int in walls.size():
			if _walls_done.has(i):
				continue
			var w: Dictionary = walls[i]
			var a: Vector2 = w["a"]
			var b: Vector2 = w["b"]
			var q := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), a, b)
			if q.distance_to(Vector2(at.x, at.z)) > r + 2.0:
				continue
			_walls_done[i] = true
			if bool(w.get("furniture", false)):
				continue # hindret runt en möbel: möbeln har sina egna former (annars fastnar den när den välter)
			var len := a.distance_to(b)
			if len < 0.01:
				continue
			var sb := StaticBody3D.new()
			var sh := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(len, float(w["y1"]) - float(w["y0"]), maxf(float(w["t"]), 0.05))
			sh.shape = bs
			sb.add_child(sh)
			add_child(sb)
			var mid := (a + b) * 0.5
			sb.global_position = Vector3(mid.x, (float(w["y0"]) + float(w["y1"])) * 0.5, mid.y)
			sb.rotation.y = -atan2(b.y - a.y, b.x - a.x)
		var walks: Array = stc.walks
		for i: int in walks.size():
			if _walks_done.has(i):
				continue
			var wk: Dictionary = walks[i]
			var rc: Rect2 = wk["rect"]
			if not rc.grow(r + 2.0).has_point(Vector2(at.x, at.z)):
				continue
			_walks_done[i] = true
			var sloped := String(wk.get("axis", "")) != ""
			var thickness := float(wk.get("thickness", 0.0))
			if sloped and thickness <= 0.0:
				continue # trapplopp utan eget bjälklag
			var sb := StaticBody3D.new()
			var sh := CollisionShape3D.new()
			var center := Vector3(rc.get_center().x, float(wk["y0"]), rc.get_center().y)
			if sloped:
				var points := PackedVector3Array()
				for x: float in [rc.position.x, rc.end.x]:
					for z: float in [rc.position.y, rc.end.y]:
						var top := Vector3(x, Structure.walk_plane_height(wk, x, z), z) - center
						points.append(top)
						points.append(top - Vector3.UP * thickness)
				var slab := ConvexPolygonShape3D.new()
				slab.points = points
				sh.shape = slab
			else:
				var bs := BoxShape3D.new()
				bs.size = Vector3(rc.size.x, 0.1, rc.size.y)
				sh.shape = bs
				center.y -= 0.05
			sb.add_child(sh)
			add_child(sb)
			sb.global_position = center
			sb.set_meta("ws_floor", true)
	if _ground == null and ctx != null and ctx.has_method("height"):
		_ground = StaticBody3D.new()
		var sh := CollisionShape3D.new()
		sh.shape = WorldBoundaryShape3D.new()
		_ground.add_child(sh)
		add_child(_ground)
		_ground.global_position = Vector3(0, float(ctx.height(at.x, at.z)), 0)


func _static_for(n: Node3D, sync := false) -> void:
	var id := n.get_instance_id()
	if _statics.has(id) or _body_of(n) != null or not n.is_inside_tree():
		return
	if _static_pending.has(id):
		if not sync:
			return
		# ett skott alldeles intill: vänta in bakgrundsjobbet (sällsynt; kön är klar långt innan)
		var pj: Dictionary = _static_pending[id]
		_job_done(pj, true)
		_jobs.erase(pj)
		_finish_static(pj)
		return
	var box := _node_box(n)
	var structural := box.size == Vector3.ZERO or _largest(box.size) > 6.0
	# meshdata läses här på huvudtråden (en gång, under laddningen); resten räknas i bakgrunden:
	# träffytor, komponenter och konvexa former (en full bokhylla tar annars ~100 ms)
	var items: Array = []
	for mi: MeshInstance3D in _meshes(n):
		var mesh := mi.mesh
		var mk := mesh.get_instance_id()
		var d := _mdata(mesh)
		var surf: Array = []
		for si: int in mesh.get_surface_count():
			var live: Variant = null
			var lid := mi.get_instance_id()
			if _live.has(lid) and (_live[lid] as Dictionary).has(si):
				live = (_live[lid] as Dictionary)[si]
			elif _comp_cache.has(mk) and (_comp_cache[mk] as Dictionary).has(si):
				live = (_comp_cache[mk] as Dictionary)[si]
			if live is Array:
				# tråden får egna (grunda) kopior: huvudtråden skriver "_box" i de delade när ett skott träffar, och
				# en Dictionary som skrivs i medan tråden läser gav Nil (1/1)
				live = (live as Array).map(func(c: Variant) -> Variant: return (c as Dictionary).duplicate() if c is Dictionary else c)
			surf.append(live)
		items.append({"mi": mi, "mk": mk, "xf": mi.global_transform, "arrays": d["arrays"], "surf": surf,
			"need_tri": not _tri.has(mk), "mesh": mesh})
	var job := {"type": "static", "node": n, "id": id, "items": items, "structural": structural, "max_n": 40}
	if sync:
		job["out"] = {}
		_compute_static(job)
		_job_done(job, true)
		_finish_static(job)
		return
	_static_pending[id] = job
	_start_job(job, _compute_static, "static")


static func _compute_static(job: Dictionary) -> void:
	var t_c := Time.get_ticks_usec()
	var t_tri := 0
	var t_comp := 0
	var hulls: Array = []
	for it: Dictionary in job["items"]:
		var arrays: Array = it["arrays"]
		if bool(it["need_tri"]):
			var t0 := Time.get_ticks_usec()
			var tm := TriangleMesh.new()
			var fa: PackedVector3Array = F.faces(arrays)
			# ytor utan hela trianglar (linjer, punkter, tomma ytor: t.ex. svalorna i Säter) får ingen träffyta
			if fa.size() >= 3 and fa.size() % 3 == 0 and tm.create_from_faces(fa):
				it["tri"] = tm
			t_tri += Time.get_ticks_usec() - t0
		if bool(job["structural"]):
			continue
		var surf: Array = it["surf"]
		var comps_out: Array = []
		var xf: Transform3D = it["xf"]
		for si: int in surf.size():
			var comps: Variant = surf[si]
			var fresh := comps == null
			if comps == null:
				var t1 := Time.get_ticks_usec()
				comps = F.components(F.from_arrays(arrays[si] as Array)) if si < arrays.size() else []
				t_comp += Time.get_ticks_usec() - t1
				comps_out.append(comps)
			else:
				comps_out.append(null) # fanns redan
			for c: Dictionary in comps:
				var v: PackedVector3Array = c["v"]
				if v.size() < 9:
					continue
				var bx := F.bounds(c)
				if fresh:
					# lådan sparas med komponenten (_cbox): första träffen i en säng räknade annars om alla
					c["_box"] = bx
					c["_box_n"] = v.size()
				var pts := F.hull_points({"outer": c, "inner": F.soup()}, 32)
				var g := PackedVector3Array()
				for q: Vector3 in pts:
					g.append(xf * q)
				hulls.append([bx.get_volume() + bx.size.length() * 1e-4, g])
		it["comps"] = comps_out
	hulls.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var out: Array = []
	var rest := PackedVector3Array()
	var max_n := int(job["max_n"])
	for i: int in hulls.size():
		if i < max_n - 1:
			out.append(hulls[i][1])
		else:
			rest.append_array(hulls[i][1] as PackedVector3Array)
	if rest.size() >= 4:
		var thin := PackedVector3Array()
		var step := maxi(1, rest.size() / 48)
		for i: int in range(0, rest.size(), step):
			thin.append(rest[i])
		out.append(thin)
	(job["out"] as Dictionary)["shapes"] = out
	(job["out"] as Dictionary)["ms"] = [(Time.get_ticks_usec() - t_c) / 1000.0, t_tri / 1000.0, t_comp / 1000.0, hulls.size()]


func _finish_static(job: Dictionary) -> void:
	var id: int = job["id"]
	_static_pending.erase(id)
	if _static_pending.is_empty() and _queue.is_empty() and log_ms and not _was_ready:
		print("BREAK READY t=%.2f s" % _clock)
	var n: Node3D = job["node"] if is_instance_valid(job["node"]) else null
	for it: Dictionary in job["items"]:
		var mesh: Mesh = it["mesh"]
		if not is_instance_valid(mesh):
			continue
		var mk := mesh.get_instance_id()
		if it.has("tri") and not _tri.has(mk):
			_tri[mk] = it["tri"]
		if it.has("comps"):
			if not _comp_cache.has(mk):
				_comp_cache[mk] = {}
			var cc: Dictionary = _comp_cache[mk]
			var co: Array = it["comps"]
			for si: int in co.size():
				if co[si] != null and not cc.has(si):
					cc[si] = co[si]
	if n == null or not n.is_inside_tree() or _statics.has(id) or _body_of(n) != null:
		return
	if bool(job["structural"]):
		_statics[id] = null # skal och terräng: structure sköter dem
		return
	var sb := StaticBody3D.new()
	add_child(sb)
	# i föremålets egen ram: formerna kan flyttas över till en kropp om det börjar röra sig
	sb.global_transform = Transform3D(n.global_transform.basis.orthonormalized(), n.global_transform.origin)
	var inv := sb.global_transform.affine_inverse()
	var keep: Array = []
	for pts: PackedVector3Array in job["shapes"]:
		var local := PackedVector3Array()
		for q: Vector3 in pts:
			local.append(inv * q)
		var cs := ConvexPolygonShape3D.new()
		cs.points = local
		var sh := CollisionShape3D.new()
		sh.shape = cs
		sb.add_child(sh)
		keep.append(cs)
	sb.set_meta("shapes", keep)
	_statics[id] = sb
	if _promote_after.has(id):
		var pa: Dictionary = _promote_after[id]
		_promote_after.erase(id)
		var b := promote(n)
		if log_ms:
			print("  ett ben gick av: %s blir en kropp (%.1f kg)" % [n.name, b.mass if b != null else 0.0])
		if b != null:
			# hörnet utan ben sviktar: bordet välter dit, det som stod på det följer med
			_kick_later.append([b, Vector3.DOWN * b.mass * 0.9 + (pa["j"] as Vector3), pa["at"], 2])
	# hängande del (tavla, taklampa): formen i upphängningens ram görs också nu (komponenterna finns nu)
	var hang: Dictionary = break_of(n.get_meta("entity", {})).get("hang", {})
	var names := ["Hang", "Pendant"] if hang.is_empty() else [String(hang.get("node", "Hang"))]
	for hname: String in names:
		var hn := n.get_node_or_null(hname) as Node3D
		if hn != null and not hn.has_meta("ws_hang_shapes"):
			hn.set_meta("ws_hang_shapes", _hang_shapes(hn, hang))
			_mass_of(hn, hang)


func _drop_static(n: Node) -> void:
	var id := n.get_instance_id()
	if _statics.has(id):
		var sb: Variant = _statics[id]
		if sb != null and is_instance_valid(sb):
			(sb as Node).queue_free()
		_statics.erase(id)


func _refresh_static(n: Node3D) -> void:
	if n == null or _body_of(n) != null or _structural(n):
		return # skal och terräng: structure har deras former; träffytan för ett ändrat mesh byggs i _remove_comps
	if _statics.has(n.get_instance_id()):
		# den gamla formen bort direkt (den lossade delen ska inte fastna i den), den nya byggs i kön
		_drop_static(n)
		if not _queue.has(n):
			_queue.push_front(n)


# ============================================================ syn och ljud

func _mark(mi: MeshInstance3D, at: Vector3, nrm: Vector3, kind: int, m: Dictionary, size: float) -> void:
	_mark_on(mi, at, nrm, kind, m, size)


func _mark_on(parent: Node3D, at: Vector3, nrm: Vector3, kind: int, m: Dictionary, size: float) -> void:
	if parent == null:
		return
	var q := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	q.mesh = quad
	q.set_meta("ws_no_pick", true)
	if not _mat_cache.has("mark"):
		var sm := ShaderMaterial.new()
		sm.shader = MARK_SHADER
		_mat_cache["mark"] = sm
	q.material_override = _mat_cache["mark"]
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(q)
	var n := nrm.normalized() if nrm.length() > 0.1 else Vector3.BACK
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(n).normalized()
	var y := n.cross(x)
	var spin := Basis(n, float(_n) * 2.39996)
	q.global_transform = Transform3D(spin * Basis(x, y, n), at + n * 0.0015)
	q.set_instance_shader_parameter("kind", kind)
	q.set_instance_shader_parameter("seed", float(_n % 997) * 0.37)
	var inner := _lin(m.get("inner", [0.6, 0.6, 0.6]) as Array)
	q.set_instance_shader_parameter("base", Vector3(inner.r, inner.g, inner.b))


## Partiklar: glitter av glas, damm av puts och trä, flisor, tygludd.
## Ljud som spelet använder utöver materialens (en rikoschett): laddas med de andra.
func require_sounds(ids: Array) -> void:
	if audio == null or not audio.has_method("require"):
		return
	var cat: Object = Catalog.shared()
	var have: Array = []
	for sid: Variant in ids:
		if not (cat.get_entry(cat.resolve(String(sid), "sound")) as Dictionary).is_empty():
			have.append(String(sid))
	audio.require(have)


## Gnistor där något hårt tog emot (en studs i metall eller sten): korta, ljusa, snabba.
func _sparks(at: Vector3, dir: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 18
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.direction = dir if dir.length() > 0.1 else Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -9.8, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.004, 0.004)
	p.mesh = quad
	if not _mat_cache.has("spark"):
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm.albedo_color = Color(1.0, 0.78, 0.4)
		sm.emission_enabled = true
		sm.emission = Color(1.0, 0.6, 0.2)
		sm.emission_energy_multiplier = 6.0
		_mat_cache["spark"] = sm
	p.material_override = _mat_cache["spark"]
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Ligger delens längsta axel ner (ett hyllplan), eller står den (ett ben)? Ben splittras i stället för att
## delas i två halvor som blir stående på varandra.
static func _lying(mi: MeshInstance3D, box: AABB) -> bool:
	var e := box.size
	var ax := 0
	if e.y > e[ax]:
		ax = 1
	if e.z > e[ax]:
		ax = 2
	var v := Vector3.ZERO
	v[ax] = 1.0
	return absf((mi.global_transform.basis * v).normalized().y) < 0.7


## Glaset i ett fönster i byggnadens skal (en spegelyta av sorten glass), eller en skärva som sitter kvar i det.
func _is_wall_glass(mi: MeshInstance3D) -> bool:
	if mi.has_meta("ws_glass_shard"):
		return true
	return mi.has_meta("reflector") and String((mi.get_meta("reflector") as Dictionary).get("kind", "")) == "glass"


func _window_glass_mat() -> Material:
	if not _mat_cache.has("window_glass"):
		var gm := StandardMaterial3D.new()
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_color = Color(0.62, 0.68, 0.66, 0.28)
		gm.roughness = 0.04
		gm.metallic_specular = 0.9
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_cache["window_glass"] = gm
	return _mat_cache["window_glass"]


## Föremål vars låda ligger närmare än r från sträckan from-to: [{node, entity, d, at, mass, body}],
## närmast först. Både stående föremål och lösa kroppar (det som redan flyger eller ligger).
func near_path(from: Vector3, to: Vector3, r: float) -> Array:
	var out: Array = []
	var seg := AABB(from, Vector3.ZERO).expand(to).grow(r)
	for n: Node in _entity_nodes(world):
		var n3 := n as Node3D
		var box := _node_box(n3)
		if box.size == Vector3.ZERO or not box.intersects(seg) or _largest(box.size) > 6.0:
			continue
		var c := box.get_center()
		var q := Geometry3D.get_closest_point_to_segment(c, from, to)
		# avstånd från sträckan till lådans yta (ungefär: till närmaste punkt i lådan)
		var inside := Vector3(clampf(q.x, box.position.x, box.end.x), clampf(q.y, box.position.y, box.end.y), clampf(q.z, box.position.z, box.end.z))
		var q2 := Geometry3D.get_closest_point_to_segment(inside, from, to)
		var d := q2.distance_to(inside)
		if d > r:
			continue
		var body := _body_of(n3)
		out.append({"node": n3, "entity": n3.get_meta("entity", {}), "d": d, "at": inside,
			"mass": body.mass if body != null else _mass_of(n3, break_of(n3.get_meta("entity", {}) as Dictionary)), "body": body})
	for b_v: Variant in _bodies:
		if not is_instance_valid(b_v):
			continue
		var b: DebrisBody = b_v
		if not b.info.has("piece"):
			continue
		var bp := b.global_position
		var q3 := Geometry3D.get_closest_point_to_segment(bp, from, to)
		var d3 := q3.distance_to(bp)
		if d3 <= r:
			out.append({"node": b, "entity": {}, "d": d3, "at": bp, "mass": b.mass, "body": b})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["d"]) < float(y["d"]))
	return out


## Allt löst (ribbor, spröjs, en bågram) vars mitt ligger i lådan lossnar och flyger åt dir, också långa delar som
## annars räknas som stora och står kvar: en kropp som kastar sig genom ett fönster river ut hela bågen, inte bara
## glaset. Ger antalet delar som lossnade.
func tear_out(box: AABB, dir: Vector3, impulse: float) -> int:
	var n := 0
	# (bågarna kan sitta inne i byggnadens skal: leta bland det som kan träffas, inte bara bland rotens föremål)
	if _pick_dirty:
		_pick_list.clear()
		_collect_pick(world)
		_pick_dirty = false
	var seen := {}
	for pn: Variant in _pick_list.duplicate():
		if not is_instance_valid(pn) or not pn is MeshInstance3D:
			continue
		var mi := pn as MeshInstance3D
		if mi.mesh == null or not (mi.global_transform * mi.get_aabb()).intersects(box):
			continue
		var n3 := _entity_root(mi)
		if n3 == null or seen.has(mi.get_instance_id()):
			continue
		seen[mi.get_instance_id()] = true
		var e: Dictionary = n3.get_meta("entity", {})
		var brk := break_of(e)
		var loose: Array = brk.get("loose", [])
		if loose.is_empty():
			continue
		var man := _manifest(e)
		var which := {}
		var bodies: Array = []
		for si: int in mi.mesh.get_surface_count():
			var sname := _surface_name(mi.mesh, si)
			if not sname in loose:
				continue
			var mat_id := material_of(sname, brk, man)
			var m: Dictionary = mats.get(mat_id, mats.get("wood", {}))
			var comps: Array = _comps(mi, si)
			for ci: int in comps.size():
				var gb := _global_box(mi, _cbox(comps[ci] as Dictionary))
				if not box.has_point(gb.get_center()):
					continue
				if not which.has(si):
					which[si] = []
				(which[si] as Array).append(ci)
				bodies.append(_loose_body(mi, si, comps[ci] as Dictionary, m, mat_id, sname, e))
		if which.is_empty():
			continue
		_remove_comps(mi, which)
		for b_v: Variant in bodies:
			var b := b_v as DebrisBody
			if b == null:
				continue
			# spridning utan slump (samma varje gång): ribborna far åt lite olika håll och snurrar
			var k := float(n) * 2.39996
			var j := (dir + Vector3(sin(k) * 0.35, 0.2 + sin(k * 1.7) * 0.2, cos(k) * 0.35)).normalized()
			b.apply_impulse(j * impulse * b.mass, Vector3(sin(k * 3.1), cos(k * 2.3), 0.0) * 0.05)
			n += 1
		_refresh_static(n3)
	return n


## En liten knuff utan träff (lufttryck, en vindstöt): lösa saker rör sig, lätta stående saker kan välta,
## hängande gungar (utan att räknas mot att de lossnar). Inget går sönder av själva knuffen.
func nudge(n: Node3D, j: Vector3, at: Vector3) -> bool:
	if n == null or not is_instance_valid(n):
		return false
	var body: DebrisBody = n as DebrisBody if n is DebrisBody else _body_of(n)
	if body != null:
		body.freeze = false
		body.sleeping = false
		body.apply_impulse(j, at - body.global_position)
		return true
	var e: Dictionary = n.get_meta("entity", {})
	var brk := break_of(e)
	var hang: Dictionary = brk.get("hang", {})
	if not hang.is_empty():
		return false # en tavla eller lampa rubbas inte av en fläkt
	if String(brk.get("anchor", "rest")) != "rest" or not _supported(n):
		return false
	var mass := _mass_of(n, brk)
	if j.length() / maxf(mass, 0.01) < 0.05:
		return false
	_colliders_near(at, 1.0)
	var b := promote(n, brk)
	if b != null:
		b.sleeping = false
		_kick_later.append([b, j, at, 1])
	return b != null


func _burst(at: Vector3, nrm: Vector3, mat_id: String, amount: int) -> void:
	if amount <= 0:
		return
	var m: Dictionary = mats.get(mat_id, {})
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = clampi(amount, 4, 80)
	p.lifetime = 1.4
	p.explosiveness = 0.95
	p.direction = nrm if nrm.length() > 0.1 else Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.8
	p.gravity = Vector3(0, -9.0, 0)
	p.damping_min = 0.5
	p.damping_max = 2.0
	var brittle := bool(m.get("brittle", false))
	var dusty := String(m.get("mode", "")) in ["crumble", "split", "tear"]
	var quad := QuadMesh.new()
	quad.size = Vector2(0.006, 0.006) if brittle else Vector2(0.012, 0.012)
	p.mesh = quad
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.6
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	var inner := _lin(m.get("inner", [0.8, 0.8, 0.8]) as Array)
	p.material_override = _burst_mat(mat_id, inner, brittle)
	add_child(p)
	p.global_position = at
	p.emitting = true
	if dusty:
		var d := CPUParticles3D.new()
		d.one_shot = true
		d.amount = 10
		d.lifetime = 2.2
		d.explosiveness = 0.9
		d.direction = p.direction
		d.spread = 50.0
		d.initial_velocity_min = 0.2
		d.initial_velocity_max = 0.7
		d.gravity = Vector3(0, -0.25, 0)
		d.damping_min = 1.5
		d.damping_max = 3.0
		var dq := QuadMesh.new()
		dq.size = Vector2(0.09, 0.09)
		d.mesh = dq
		d.scale_amount_min = 0.6
		d.scale_amount_max = 1.8
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 0.35))
		grad.set_color(1, Color(1, 1, 1, 0.0))
		d.color_ramp = grad
		d.material_override = _dust_mat(mat_id, inner)
		add_child(d)
		d.global_position = at
		d.emitting = true
		get_tree().create_timer(2.6).timeout.connect(d.queue_free)
	get_tree().create_timer(1.8).timeout.connect(p.queue_free)


## En tunn rök som stiger från en punkt i några sekunder (elektronik som kortsluter).
func _smoke(at: Vector3, secs: float) -> void:
	var d := CPUParticles3D.new()
	d.amount = 28
	d.lifetime = 3.2
	d.direction = Vector3.UP
	d.spread = 12.0
	d.initial_velocity_min = 0.05
	d.initial_velocity_max = 0.15
	d.gravity = Vector3(0.02, 0.12, 0)
	d.damping_min = 0.1
	d.damping_max = 0.3
	var dq := QuadMesh.new()
	dq.size = Vector2(0.2, 0.2)
	d.mesh = dq
	d.scale_amount_min = 0.6
	d.scale_amount_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.25))
	sc.add_point(Vector2(1, 1.0))
	d.scale_amount_curve = sc
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.0)])
	d.color_ramp = grad
	d.material_override = _smoke_mat()
	add_child(d)
	d.global_position = at
	d.emitting = true
	get_tree().create_timer(secs).timeout.connect(func() -> void:
		if is_instance_valid(d):
			d.emitting = false)
	get_tree().create_timer(secs + 3.5).timeout.connect(d.queue_free)


func _smoke_mat() -> Material:
	if not _mat_cache.has("smoke"):
		# mjuk rund puff: en radiell gradient räknad i koden (ingen texturfil)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		var sm := StandardMaterial3D.new()
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm.vertex_color_use_as_albedo = true
		sm.albedo_color = Color(0.6, 0.6, 0.62)
		sm.albedo_texture = gt
		sm.roughness = 1.0
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mat_cache["smoke"] = sm
	return _mat_cache["smoke"]


func _lights_off(n: Node) -> void:
	for c: Node in n.find_children("*", "Light3D", true, false):
		(c as Light3D).visible = false
	if n is Light3D:
		(n as Light3D).visible = false
	# glödlampan, skärmen och globen slutar lysa (egna kopior: materialen delas med andra lampor)
	var meshes: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for c2: Node in meshes:
		var mi := c2 as MeshInstance3D
		if mi.mesh == null:
			continue
		for i: int in mi.mesh.get_surface_count():
			var a := mi.get_active_material(i)
			var u := _unlit_mat(a)
			if u != a:
				mi.set_surface_override_material(i, u)


## Avstängd kopia av en skärm: shaderns "on" = 0 (samma shader), annars ett släckt material. null = som förut.
func _dead_mat(m: Material) -> Material:
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		if sm.shader == null or sm.get_shader_parameter("on") == null:
			return null
		var k := "dead_%d" % m.get_instance_id()
		if not _unlit_cache.has(k):
			var d := sm.duplicate() as ShaderMaterial
			d.set_shader_parameter("on", 0.0)
			_unlit_cache[k] = d
		return _unlit_cache[k]
	var u := _unlit_mat(m)
	return u if u != m else null


var _unlit_cache := {}
## Släckt kopia av ett självlysande material: samma shader (ingen ny kompilering), ingen emission.
func _unlit_mat(m: Material) -> Material:
	if not (m is BaseMaterial3D) or not (m as BaseMaterial3D).emission_enabled or (m as BaseMaterial3D).emission_energy_multiplier <= 0.0:
		return m
	var k := m.get_instance_id()
	if not _unlit_cache.has(k):
		var d := m.duplicate() as BaseMaterial3D
		d.emission_energy_multiplier = 0.0
		_unlit_cache[k] = d
	return _unlit_cache[k]


func _sound_for(m: Dictionary, key: String, at: Vector3, db: float, gap: float = 0.0) -> void:
	if m.has(key):
		_play(String(m[key]), at, db, gap)


func _play(sid: String, at: Vector3, db: float, gap: float = 0.0) -> void:
	if audio == null or not audio.has_method("play"):
		return
	if gap > 0.0 and _clock - float(_sound_t.get(sid, -9.0)) < gap:
		return
	_sound_t[sid] = _clock
	audio.play(sid, [at.x, at.y, at.z], db)


func _inner_mat(mat_id: String, outer: Material, inner_c: Color) -> Material:
	var m: Dictionary = mats.get(mat_id, {})
	if mat_id in ["glass", "mirror", "bulb"] and outer != null:
		return outer
	var key := "inner_" + mat_id
	if not _mat_cache.has(key):
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.roughness = 0.55 if bool(m.get("brittle", false)) else 0.9
		_mat_cache[key] = sm
	return _mat_cache[key]


func _burst_mat(mat_id: String, inner: Color, brittle: bool) -> Material:
	var key := "burst_" + mat_id
	if not _mat_cache.has(key):
		var sm := ShaderMaterial.new()
		sm.shader = PARTICLE_SHADER
		sm.set_shader_parameter("kind", 1 if brittle else 2)
		sm.set_shader_parameter("tint", Color(inner.r, inner.g, inner.b).linear_to_srgb())
		_mat_cache[key] = sm
	return _mat_cache[key]


## Dammoln: samma mjuka puff som röken, i materialets färg (shaderns egen billboard syntes knappt).
func _dust_mat(mat_id: String, inner: Color) -> Material:
	var key := "dust_" + mat_id
	if not _mat_cache.has(key):
		var sm := (_smoke_mat() as StandardMaterial3D).duplicate() as StandardMaterial3D
		sm.albedo_color = Color(inner.r, inner.g, inner.b).linear_to_srgb()
		_mat_cache[key] = sm
	return _mat_cache[key]


static func _lin(c: Array) -> Color:
	return Color(float(c[0]), float(c[1]), float(c[2])).srgb_to_linear()


# ============================================================ hjälp

func _entity_root(n: Node) -> Node3D:
	var p := n
	while p != null and p != world:
		if p.has_meta("entity"):
			return p as Node3D
		p = p.get_parent()
	return null


func _entity_nodes(root: Node) -> Array:
	var out: Array = []
	if root == null:
		return out
	for holder: Node in root.get_children():
		if holder.has_meta("entity") and holder is Node3D:
			out.append(holder)
		elif holder.name == "Objects" or holder is DebrisBody:
			for c: Node in holder.get_children():
				if c.has_meta("entity") and c is Node3D:
					out.append(c)
	return out


## Kindens "break" för just den här entitetens variant: by_variant[v] skriver över,
## value_sek_by_variant / mass_kg_by_variant ger värde och massa per variant.
func break_of(e: Dictionary) -> Dictionary:
	var man := _manifest(e)
	var base: Dictionary = man.get("break", {})
	if base.is_empty():
		return base
	var v := int(e.get("variant", 0))
	var key := "%s|%d" % [String(e.get("kind", "")), v]
	if _brk_cache.has(key):
		return _brk_cache[key]
	var out := base.duplicate()
	var over: Dictionary = (base.get("by_variant", {}) as Dictionary).get(str(v), {})
	for k: Variant in over:
		out[k] = over[k]
	for pair: Array in [["value_sek_by_variant", "value_sek"], ["mass_kg_by_variant", "mass_kg"]]:
		var arr: Array = base.get(pair[0], [])
		if v < arr.size():
			out[pair[1]] = arr[v]
	_brk_cache[key] = out
	return out


func _manifest(e: Dictionary) -> Dictionary:
	if e.is_empty() or not e.has("kind"):
		return {}
	var cat: Object = Catalog.shared()
	return cat.get_entry(cat.resolve(String(e["kind"]), "kind"))


func _meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and not n.has_meta("ws_no_pick"):
		out.append(n)
	for c: Node in n.get_children():
		if c is CollisionShape3D or c is DebrisBody:
			continue
		out.append_array(_meshes(c))
	return out


## _node_box för stående föremål, sparad så länge föremålet inte flyttats eller ändrats (en kedja av saker
## som välter frågade om alla rummets lådor flera gånger: 20 ms).
var _box_cache := {}
var _wake_q: Array = [] # föremål som stod på något som började röra sig: blir kroppar strax
func _cached_box(n: Node3D) -> AABB:
	var id := n.get_instance_id()
	var c: Variant = _box_cache.get(id)
	if c != null and ((c as Array)[0] as Transform3D).is_equal_approx(n.global_transform):
		return (c as Array)[1]
	var b := _node_box(n)
	_box_cache[id] = [n.global_transform, b]
	return b


func _node_box(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in _meshes(n):
		var b := mi.global_transform * mi.get_aabb()
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	return box


func _global_box(mi: Node3D, local: AABB) -> AABB:
	return mi.global_transform * local
