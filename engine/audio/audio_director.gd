extends Node
const Prof = preload("res://engine/core/prof.gd")
## Ljudregissören (arkitektur-3 §4): bäddar (ambiens), akustiska zoner, fotsteg och händelser.
## Läser en soundscape ur katalogen och världens struktur (rum, golv, väggar). Allt ljud
## syntetiseras i bakgrunden (engine/audio/synth.gd) när en soundscape väljs; inget i layouten
## ändras av ljud. Bussar: WS_Amb (lågpass, för bäddar) och WS_World (efterklang, för allt i världen).

const Synth = preload("res://engine/audio/synth.gd")
const Catalog = preload("res://engine/core/catalog.gd")
const Structure = preload("res://engine/world/structure.gd")

const BUS_AMB := "WS_Amb"
const BUS_WORLD := "WS_World"

var scape: Dictionary = {}
var scape_id := ""
var ctx: Object = null
var style: Object = null
var eye := 1.65
## Var örat är när det inte är kameran (skjutbanevyn: kameran står bakom duken, örat i dukens plan).
var ear: Node3D = null
var enabled := true
var _door_chime: AudioStreamWAV
var volume_db := 0.0

var streams := {} # sound id -> Array[AudioStreamWAV]
var manifests := {} # sound id -> manifest
var _group := -1
var _jobs: Array = [] # [id, variant, recipe, params, seed, loop]
var _results: Array = []
var _mutex := Mutex.new()

var _beds: Array = [] # [AudioStreamPlayer, bed-dict]
var played_log: Array = [] # senaste spelade ljud-id (för test och verifiering), högst 200
var _step_players: Array = []
var _pending: Array = [] # syntesjobb som väntar på nästa omgång
var _beds_started := false
var _step_i := 0
var _dist := 0.0
var _last := Vector3.INF
var _timers: Array = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _zone := {"size": 0.1, "wet": 0.04, "damp": 0.5, "lp": 20000.0, "indoor": 0.0}
var _zone_now := {"size": 0.1, "wet": 0.04, "damp": 0.5, "lp": 20000.0, "indoor": 0.0}
var room_now: Dictionary = {}
var last_event := ""
var _log := "--audio-log" in OS.get_cmdline_user_args()
var _last_mat := ""
var _t_synth := 0
var _next_event_t := 0.0
var _speed := 0.0
var gait_phase := -1.0 # stegfas från spelaren (heltal = hälisättning); < 0: räkna själv på sträckan
var gait_speed := 0.0
var _gait_last := -1
var _moving_t := 0.0 # hur länge man gått i sträck (för eko-stegen när man stannar)
var _still_t := 0.0
var _echo_cool := 0.0
var _echo: Array = [] # [tid kvar, sid, position, db, pitch]
var echo_log: Array = []


var _rec: AudioEffectRecord = null
var _rec_path := ""


func _ready() -> void:
	_ensure_buses()
	if DisplayServer.get_name() != "headless":
		var sm: int = AudioServer.get_speaker_mode()
		print("AUDIO högtalare: %s (%d Hz)" % [["stereo", "3.1", "5.1", "7.1"][clampi(sm, 0, 3)], int(AudioServer.get_mix_rate())])
	var args := OS.get_cmdline_user_args()
	var ri := args.find("--audio-record")
	if ri >= 0 and ri + 1 < args.size():
		_rec_path = args[ri + 1]
		_rec = AudioEffectRecord.new()
		_rec.format = AudioStreamWAV.FORMAT_16_BITS
		AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), _rec)
		_rec.set_recording_active(true)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_WORLD
		add_child(p)
		_step_players.append(p)


## Anropas efter varje bygge. Ny soundscape -> ny syntes; samma -> bara nya rum/golv.
func setup(world_ctx: Object, world_style: Object, id: String, eye_h: float, seed_value: int) -> void:
	ctx = world_ctx
	style = world_style
	eye = eye_h
	_rng.seed = seed_value
	var wid: String = world_style.weather_id if world_style != null else ""
	if id + "|" + wid == scape_id:
		return
	_stop_all()
	scape_id = id + "|" + wid
	scape = {}
	if id == "" or not enabled:
		return
	var cat: Object = Catalog.shared()
	scape = cat.get_entry(cat.resolve(id, "soundscape")).duplicate(true)
	if scape.is_empty():
		push_warning("okänd soundscape " + id)
		return
	# vädret lägger till sina ljudbäddar (regn ute, trummande inne) och händelser (fler droppar)
	if world_style != null:
		var wth: Dictionary = world_style.weather
		scape["beds"] = (scape.get("beds", []) as Array) + (wth.get("beds", []) as Array).duplicate(true)
		scape["events"] = (scape.get("events", []) as Array) + (wth.get("events", []) as Array).duplicate(true)
		if wth.has("lightning"):
			scape["preload"] = (scape.get("preload", []) as Array) + [String(wth["lightning"].get("sound", "")) + "_near", String(wth["lightning"].get("sound", "")) + "_far"]
	var ids := {}
	for b in scape.get("beds", []):
		ids[b["sound"]] = true
	for k in scape.get("footsteps", {}):
		ids[scape["footsteps"][k]] = true
	for k2 in scape.get("creaky_floors", {}):
		ids[scape["creaky_floors"][k2]["sound"]] = true
	for e in scape.get("events", []):
		ids[e["sound"]] = true
	for extra in scape.get("preload", []):
		ids[extra] = true
	if scape.has("door_creak"):
		ids[scape["door_creak"]] = true
	if scape.has("scuff"):
		ids[scape["scuff"]] = true
	for dk in scape.get("doors", {}):
		for f in ["hinge", "shut"]:
			if (scape["doors"][dk] as Dictionary).has(f):
				ids[scape["doors"][dk][f]] = true
	_jobs.clear()
	_pending.clear()
	require(ids.keys())
	_jobs = _pending.duplicate()
	_pending.clear()
	_timers.clear()
	for e in scape.get("events", []):
		var ev: Array = e["every_s"]
		_timers.append(float(e.get("first_s", _rng.randf_range(float(ev[0]), float(ev[1])))))
	_results.clear()
	_results.resize(_jobs.size())
	if _jobs.is_empty():
		_start_beds()
		return
	_t_synth = Time.get_ticks_msec()
	_group = WorkerThreadPool.add_group_task(_render_job, _jobs.size(), -1, true, "synth")


## En cachad fil per (recept, parametrar, seed, syntesversion) i user://synth_cache: andra starten är omedelbar.
func _render_job(i: int) -> void:
	var j: Array = _jobs[i]
	var key := "%s|%s|%d|%d" % [j[2], JSON.stringify(j[3], "", true), j[4], Synth.VERSION]
	var path := "user://synth_cache/%s.wav" % key.md5_text()
	var w: AudioStreamWAV = null
	if FileAccess.file_exists(path):
		w = AudioStreamWAV.load_from_file(path)
	if w == null or w.data.is_empty():
		var x := Synth.render(j[2], j[3], j[4])
		w = Synth.to_wav(x, false)
		DirAccess.make_dir_recursive_absolute("user://synth_cache")
		w.save_to_wav(path)
	if j[5]:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = w.data.size() / 2
	_mutex.lock()
	_results[i] = w
	_mutex.unlock()


func ready_count() -> int:
	return streams.size()


func _process(delta: float) -> void:
	Prof.begin("audio")
	_process_body(delta)
	Prof.end("audio")


func _process_body(delta: float) -> void:
	if _group >= 0:
		if not WorkerThreadPool.is_group_task_completed(_group):
			return
		WorkerThreadPool.wait_for_group_task_completion(_group)
		_group = -1
		for i in _jobs.size():
			var sid: String = _jobs[i][0]
			if not streams.has(sid):
				streams[sid] = []
			(streams[sid] as Array).append(_results[i])
		_results.clear()
		if not _beds_started:
			_start_beds()
		if _log:
			print("AUDIO klart: %d ljud, %d varianter, %d ms" % [streams.size(), _jobs.size(), Time.get_ticks_msec() - _t_synth])
		_jobs.clear()
	if _group < 0 and not _pending.is_empty():
		# fler ljud som behövs (händelsebanken): nästa omgång i bakgrunden
		_jobs = _pending.duplicate()
		_pending.clear()
		_results.clear()
		_results.resize(_jobs.size())
		_t_synth = Time.get_ticks_msec()
		_group = WorkerThreadPool.add_group_task(_render_job, _jobs.size(), -1, true, "synth")
	if scape.is_empty() or ctx == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_t += delta
	var pos := _ear(cam)
	var feet := pos - Vector3(0, eye, 0)
	room_now = ctx.structure.room_at(feet.x, feet.z, feet.y + 0.3) if ctx.get("structure") != null else {}
	_update_zone(delta)
	_update_beds(delta)
	_footsteps(pos, feet)
	_events(delta, cam)


# ---------- bussar och zoner ----------

func _ensure_buses() -> void:
	if AudioServer.get_bus_index(BUS_AMB) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS_AMB)
		AudioServer.set_bus_send(i, "Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(i, lp)
	if AudioServer.get_bus_index(BUS_WORLD) < 0:
		AudioServer.add_bus()
		var k := AudioServer.bus_count - 1
		AudioServer.set_bus_name(k, BUS_WORLD)
		AudioServer.set_bus_send(k, "Master")
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.2
		rv.wet = 0.05
		rv.dry = 1.0
		rv.predelay_msec = 20.0
		rv.hipass = 0.1
		AudioServer.add_bus_effect(k, rv)


## Akustisk profil för platsen: rummets storlek och ytor -> efterklang; inne -> dämpad vind.
func zone_for(room: Dictionary) -> Dictionary:
	if room.is_empty():
		return {"size": 0.15, "wet": 0.05, "damp": 0.6, "lp": 20000.0, "indoor": 0.0}
	var r: Rect2 = room["rect"]
	var h: float = room.get("h", 3.0)
	var longest := maxf(r.size.x, r.size.y)
	var area := r.size.x * r.size.y
	var size := clampf((sqrt(area) * 0.45 + longest * 0.16 + h * 0.25) / 10.0, 0.12, 0.95)
	var floor_mat: String = room.get("sound_floor", "concrete")
	var hard := 0.8 if floor_mat in ["concrete", "tile", "granite"] else 0.55
	var t: String = room.get("type", "")
	if t in ["ward", "office", "dayroom"]:
		hard -= 0.1
	if float(room.get("y", 0.0)) < -1.0:
		hard += 0.15 # källare
	var lp := 650.0 if not room.get("burnt", false) else 2500.0
	return {"size": size, "wet": clampf(0.12 + 0.32 * hard * (0.4 + size), 0.05, 0.6), "damp": 1.0 - hard * 0.7, "lp": lp, "indoor": 1.0}


var _hush_left := 0.0
var _hush_fade := 1.5
var _hush_db := 0.0


## Omgivningen tystnar (bäddarna, vinden): s sekunder, med fade sekunders in- och uttoning.
func hush(s: float, fade: float = 1.5) -> void:
	_hush_left = s
	_hush_fade = maxf(0.05, fade)


func _update_zone(delta: float) -> void:
	_hush_left = maxf(0.0, _hush_left - delta)
	var want := -45.0 if _hush_left > 0.0 else 0.0
	_hush_db = move_toward(_hush_db, want, 45.0 / _hush_fade * delta)
	_zone = zone_for(room_now)
	var k := 1.0 - exp(-delta * 2.5)
	for key in _zone_now:
		_zone_now[key] = lerpf(_zone_now[key], _zone[key], k)
	var iw := AudioServer.get_bus_index(BUS_WORLD)
	var rv := AudioServer.get_bus_effect(iw, 0) as AudioEffectReverb
	if rv:
		rv.room_size = _zone_now["size"]
		rv.wet = _zone_now["wet"]
		rv.damping = _zone_now["damp"]
		rv.predelay_msec = 10.0 + 40.0 * float(_zone_now["size"])
	var ia := AudioServer.get_bus_index(BUS_AMB)
	var lpf := AudioServer.get_bus_effect(ia, 0) as AudioEffectLowPassFilter
	if lpf:
		lpf.cutoff_hz = _zone_now["lp"]
	AudioServer.set_bus_volume_db(ia, _hush_db)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), volume_db)


# ---------- bäddar ----------

func _start_beds() -> void:
	_beds_started = true
	for b in scape.get("beds", []):
		var list: Array = streams.get(b["sound"], [])
		if list.is_empty():
			continue
		var p := AudioStreamPlayer.new()
		p.stream = list[0]
		p.mix_target = AudioStreamPlayer.MIX_TARGET_SURROUND # bädden (regn, vind, sus) runt om i alla högtalare, inte bara fram
		p.bus = BUS_AMB if b.get("bus", "amb") == "amb" else BUS_WORLD
		p.volume_db = -60.0
		add_child(p)
		p.play(_rng.randf() * (list[0] as AudioStreamWAV).get_length())
		_beds.append([p, b])


func _update_beds(delta: float) -> void:
	var indoor: float = _zone_now["indoor"]
	var dark: float = style.dark if style else 0.0
	for pb in _beds:
		var p: AudioStreamPlayer = pb[0]
		var b: Dictionary = pb[1]
		var target := lerpf(float(b.get("db_out", -12.0)), float(b.get("db_in", -12.0)), indoor) + float(b.get("db_dark", 0.0)) * dark
		var lin := db_to_linear(p.volume_db)
		lin = lerpf(lin, db_to_linear(target), 1.0 - exp(-delta * 1.2))
		p.volume_db = linear_to_db(maxf(lin, 1e-5))


# ---------- fotsteg ----------

func floor_material(feet: Vector3) -> String:
	if not room_now.is_empty():
		var fm: String = room_now.get("sound_floor", "concrete")
		if float(room_now.get("decay", 0.0)) > 0.35 and _rng.randf() < float(room_now.get("decay", 0.0)) * 0.6:
			return "debris"
		return fm
	if style and style.get("snow_ground") and float(style.snow_ground) > 0.4:
		return "snow"
	if style and style.get("ground") and style.ground != null:
		var s: Array = style.ground.surface(feet.x, feet.z)
		if String(s[0]) != "" and float(s[1]) < float(s[2]) * 0.5 + 0.2:
			return String(s[0])
	return "grass"


func _footsteps(pos: Vector3, feet: Vector3) -> void:
	if _last == Vector3.INF or _last.distance_to(pos) > 3.0:
		_last = pos
		return
	var d := Vector2(pos.x - _last.x, pos.z - _last.z).length() + absf(pos.y - _last.y) * 0.6
	_last = pos
	var dt := maxf(get_process_delta_time(), 0.001)
	_speed = lerpf(_speed, d / dt, 0.1)
	# i luften (flyg, flygtur) eller fortare än man springer: inga steg
	if ctx != null and ctx.has_method("ground"):
		var gy: float = ctx.ground(feet.x, feet.z, feet.y)
		if not is_nan(gy) and feet.y - gy > 0.7:
			_dist = 0.0
			return
	if _speed > 6.0:
		_dist = 0.0
		return
	_echo_tick(dt, feet)
	if gait_phase >= 0.0:
		# i takt med spelarens gång: ett steg när fasen passerar ett heltal
		var gi := floori(gait_phase)
		if _gait_last < 0 or gi - _gait_last > 3:
			_gait_last = gi
		if gi == _gait_last:
			return
		_gait_last = gi
	else:
		_dist += d
		# längre steg när man går fort
		var stride: float = float(scape.get("stride_m", 0.75)) * clampf(_speed / 1.3, 1.0, 1.9)
		if _dist < stride:
			return
		_dist = fmod(_dist, stride)
	var steps: Dictionary = scape.get("footsteps", {})
	var mat := floor_material(feet)
	if _log and mat != _last_mat:
		print("AUDIO steg: %s (rum %s)" % [mat, room_now.get("id", "ute")])
		_last_mat = mat
	var sid: String = steps.get(mat, steps.get("default", ""))
	var list: Array = streams.get(sid, [])
	if list.is_empty():
		return
	var p: AudioStreamPlayer = _step_players[_step_i % _step_players.size()]
	_step_i += 1
	p.stream = list[_rng.randi() % list.size()]
	p.pitch_scale = _rng.randf_range(0.9, 1.08)
	var m: Dictionary = manifests.get(sid, {})
	# vänster och höger fot låter lite olika, och inget steg är exakt som det förra. Hårdheten varierar:
	# ett hårt steg är starkare och ljusare, ett mjukt dovare. Sakta (försiktigt) = mjukare, fort = hårdare.
	var foot := 1.0 if _step_i % 2 == 0 else -1.0
	var spd := gait_speed if gait_phase >= 0.0 else _speed
	var hard := clampf(_rng.randf_range(-0.6, 0.6) + (spd - 1.0) * 0.6, -1.0, 1.0)
	p.pitch_scale *= (1.0 + 0.02 * foot) * (1.0 + 0.06 * hard)
	p.volume_db = float(scape.get("footstep_db", -8.0)) + float(m.get("gain_db", 0.0)) + hard * 3.0 + 0.6 * foot + _rng.randf_range(-1.0, 1.0)
	p.play()
	# ibland släpar foten (skrap) eller trampar på något löst
	var scuff: String = String(scape.get("scuff", ""))
	if scuff != "" and _rng.randf() < 0.14:
		var sl: Array = streams.get(scuff, [])
		if not sl.is_empty():
			var q2: AudioStreamPlayer = _step_players[_step_i % _step_players.size()]
			_step_i += 1
			q2.stream = sl[_rng.randi() % sl.size()]
			q2.pitch_scale = _rng.randf_range(0.85, 1.1)
			q2.volume_db = float(scape.get("footstep_db", -8.0)) - 7.0 + _rng.randf_range(-3.0, 0.0)
			q2.play()
	_last_step = [sid, p.volume_db, p.pitch_scale]
	# lösa plankor: vissa ställen i golvet knarrar alltid (samma ställe varje gång)
	var cf: Dictionary = (scape.get("creaky_floors", {}) as Dictionary).get(mat, {})
	if not cf.is_empty():
		var cell := float(cf.get("cell_m", 0.7))
		var hk := hash(Vector3i(floori(feet.x / cell), floori(feet.z / cell), roundi(feet.y)))
		if float(absi(hk) % 1000) / 1000.0 < float(cf.get("share", 0.15)):
			var cl: Array = streams.get(String(cf["sound"]), [])
			if not cl.is_empty():
				var q: AudioStreamPlayer = _step_players[_step_i % _step_players.size()]
				_step_i += 1
				q.stream = cl[absi(hk) % cl.size()]
				q.pitch_scale = _rng.randf_range(0.92, 1.06)
				q.volume_db = float(cf.get("db", -9.0)) + _rng.randf_range(-2.0, 1.0)
				q.play()


## Eko-steg: när man stannar efter att ha gått en stund fortsätter ibland ett par steg till, bakom en,
## på samma golv. Som om någon gick i takt och inte hann stanna (soundscape.echo_steps: chance, cool_s,
## db, steps [min, max], back_m [min, max]).
var _last_step: Array = []


func _echo_tick(dt: float, feet: Vector3) -> void:
	var cfg: Dictionary = scape.get("echo_steps", {})
	_echo_cool -= dt
	var spd := gait_speed if gait_phase >= 0.0 else _speed
	if spd > 0.35:
		_moving_t += dt
		_still_t = 0.0
	else:
		_still_t += dt
		if _still_t > 0.25 and _moving_t > 4.0 and not cfg.is_empty() and _echo_cool <= 0.0 and not _last_step.is_empty() \
				and not room_now.is_empty() and _rng.randf() < float(cfg.get("chance", 0.3)):
			var cam := get_viewport().get_camera_3d()
			if cam != null:
				var back := -cam.global_transform.basis.z
				back.y = 0.0
				back = -back.normalized()
				var bm: Array = cfg.get("back_m", [5.0, 9.0])
				var at := feet + back * _rng.randf_range(float(bm[0]), float(bm[1])) + Vector3(0, 0.1, 0)
				var ns: Array = cfg.get("steps", [2, 4])
				var n := _rng.randi_range(int(ns[0]), int(ns[1]))
				var gap := _rng.randf_range(0.5, 0.62)
				for k in n:
					_echo.append([0.15 + gap * k, String(_last_step[0]), at + back * 0.35 * k, float(cfg.get("db", -12.0)) - 1.5 * k, float(_last_step[2]) * _rng.randf_range(0.9, 0.97)])
				_echo_cool = float(cfg.get("cool_s", 45.0))
				echo_log.append(_t)
				if _log:
					print("AUDIO t=%.1f eko-steg x%d bakom %s" % [_t, n, at])
		if _still_t > 0.25:
			_moving_t = 0.0
	for e in _echo:
		e[0] = float(e[0]) - dt
		if float(e[0]) <= 0.0:
			var pl := play(String(e[1]), [(e[2] as Vector3).x, (e[2] as Vector3).y, (e[2] as Vector3).z], float(e[3]))
			if pl != null:
				pl.pitch_scale = float(e[4])
	_echo = _echo.filter(func(e2): return float(e2[0]) > 0.0)


# ---------- händelser ----------

func _events(delta: float, cam: Camera3D) -> void:
	var evs: Array = scape.get("events", [])
	for i in evs.size():
		_timers[i] -= delta
		if _timers[i] > 0.0:
			continue
		var e: Dictionary = evs[i]
		var ev: Array = e["every_s"]
		_timers[i] = _rng.randf_range(float(ev[0]), float(ev[1]))
		var inside := not room_now.is_empty()
		if e.get("indoor", false) and not inside:
			continue
		if e.get("outdoor", false) and inside:
			continue
		# bara i vissa rum (rummets schema eller typ, t.ex. "basement"): källarens droppar och rör
		if e.has("rooms") and not (String(room_now.get("scheme", "")) in e["rooms"] or String(room_now.get("type", "")) in e["rooms"]):
			continue
		var dk: float = style.dark if style else 0.0
		if e.get("day", false) and dk > 0.6 or e.get("night", false) and dk < 0.6:
			continue
		if _t < float(e.get("after_s", 0.0)):
			continue
		if _rng.randf() > float(e.get("chance", 1.0)):
			continue
		# tystnad emellan: händelser (utom "free", t.ex. droppar) väntar in soundscape.event_gap_s
		if not e.get("free", false):
			if _t < _next_event_t:
				_timers[i] = _rng.randf_range(1.0, 5.0)
				continue
			var gap: Variant = scape.get("event_gap_s", 0.0)
			_next_event_t = _t + (_rng.randf_range(float(gap[0]), float(gap[1])) if gap is Array else float(gap))
		play(e["sound"], e.get("where", "near"), float(e.get("db", -6.0)), cam)


## Se till att ljuden finns (syntetiseras i bakgrunden om de inte redan gjorts). Händelsebanken anropar den.
func require(sids: Array) -> void:
	if not enabled:
		return
	var cat: Object = Catalog.shared()
	for sid in sids:
		var m: Dictionary = cat.get_entry(cat.resolve(String(sid), "sound"))
		if m.is_empty():
			push_warning("okänt ljud " + String(sid))
			continue
		manifests[sid] = m
		if streams.has(sid):
			continue
		var queued := false
		for j in _jobs + _pending:
			if j[0] == sid:
				queued = true
				break
		if queued:
			continue
		var syn: Dictionary = m.get("synth", {})
		for v in int(m.get("variants", 1)):
			_pending.append([sid, v, String(m["recipe"]), syn, hash(String(sid)) + v * 7919, bool(syn.get("loop", false))])


## En dörr har satts i rörelse: knarr (soundscape.door_creak), starkare ju fortare den går.
func door_moved(at: Vector3, speed: float) -> void:
	var sid: String = scape.get("door_creak", "")
	if sid == "":
		return
	play(sid, [at.x, at.y, at.z], clampf(-14.0 + speed * 6.0, -14.0, 0.0))


## Samma dörrpling var som helst i världen, även utan ljudlandskap.
func play_door_chime(at: Vector3, db: float = -9.0) -> AudioStreamPlayer3D:
	if not enabled or not is_inside_tree():
		return null
	if _door_chime == null:
		_door_chime = Synth.door_chime()
	var p := AudioStreamPlayer3D.new()
	p.stream = _door_chime
	p.bus = BUS_WORLD
	p.volume_db = db
	p.unit_size = 3.0
	p.max_distance = 30.0
	add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()
	return p


## Dörrarnas ljud varje bildruta (soundscape.doors per dörrtyp: hinge = slinga, shut = slag mot karmen,
## silent = andel tysta gångjärn, db, pitch [lo, hi]). Knarret spelar exakt så länge bladet rör sig,
## starkare och ljusare ju fortare; tunga dörrar knarrar lågt. Varje dörr har sin egen ton (av id).
var _door_voice := {} # id -> AudioStreamPlayer3D


func doors_tick(doors: Array, dt: float) -> void:
	var cfg: Dictionary = scape.get("doors", {})
	if cfg.is_empty() or not enabled:
		return
	for d in doors:
		if d["fixed"]:
			continue
		var id: String = d["id"]
		var c: Dictionary = cfg.get(String(d.get("type", "plain")), cfg.get("plain", {}))
		var th: float = d["theta"]
		var v := absf(float(d["vel"]))
		var pth: float = float(d.get("_aud_th", th))
		var pv: float = float(d.get("_aud_v", 0.0))
		d["_aud_th"] = th
		d["_aud_v"] = v
		var h: Vector2 = d["hinge"]
		var mid := h + Structure.leaf_dir(d) * float(d["w"]) * 0.6
		var at := Vector3(mid.x, float(d["y0"]) + 1.3, mid.y)
		var mn: float = d["min"]
		# slår igen mot karmen
		if th <= mn + 0.02 and pth > mn + 0.02 and pv > 0.35 and c.has("shut"):
			play(String(c["shut"]), [at.x, at.y, at.z], float(c.get("shut_db", -6.0)) + clampf(20.0 * log(pv / 2.0) / log(10.0), -14.0, 2.0))
		var hv := (hash(id) & 0xffff) / 65535.0
		var silent := hv < float(c.get("silent", 0.4))
		var p: AudioStreamPlayer3D = _door_voice.get(id)
		var moving := v > 0.1 and not silent and c.has("hinge")
		if moving:
			if p == null:
				p = play(String(c["hinge"]), [at.x, at.y, at.z], -60.0)
				if p == null:
					continue
				p.finished.disconnect(p.queue_free)
				p.play(_rng.randf() * (p.stream as AudioStreamWAV).get_length())
				_door_voice[id] = p
			var pr: Array = c.get("pitch", [0.85, 1.15])
			var p0 := lerpf(float(pr[0]), float(pr[1]), fposmod(hv * 7.31, 1.0))
			p.pitch_scale = p0 * (0.82 + 0.22 * clampf(v / 1.5, 0.0, 1.5))
			var want := float(c.get("db", -8.0)) + clampf(20.0 * log(v / 1.2) / log(10.0), -20.0, 3.0) + float((manifests.get(String(c["hinge"]), {}) as Dictionary).get("gain_db", 0.0))
			p.volume_db = lerpf(p.volume_db, want, clampf(dt * 18.0, 0.0, 1.0)) if p.volume_db > -50.0 else want
			p.global_position = at
		elif p != null:
			# tonar ut på ett ögonblick när bladet stannar
			p.volume_db -= dt * 160.0
			if p.volume_db < -45.0:
				p.queue_free()
				_door_voice.erase(id)


## Spelar ett ljud i världen. where: near | far_room | above | below | behind | outside | player | [x,y,z]
func _logged(sid: String) -> void:
	played_log.append(sid)
	if played_log.size() > 200:
		played_log.pop_front()


## Ett ljud utan plats (åska, hela himlen): på omgivningsbussen, som dämpas inomhus.
func play_flat(sid: String, db: float = -6.0, pitch: float = 1.0) -> AudioStreamPlayer:
	var list: Array = streams.get(sid, [])
	if list.is_empty():
		return null
	var p := AudioStreamPlayer.new()
	p.stream = list[_rng.randi() % list.size()]
	p.bus = BUS_AMB
	p.mix_target = AudioStreamPlayer.MIX_TARGET_SURROUND # hela himlen: i alla högtalare (5.1/7.1), i stereo som förut
	_logged(sid)
	p.volume_db = db + float((manifests.get(sid, {}) as Dictionary).get("gain_db", 0.0))
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	if _log:
		print("AUDIO t=%.1f %s flat db=%.0f" % [_t, sid, p.volume_db])
	return p


func _ear(cam: Camera3D) -> Vector3:
	return ear.global_position if ear != null and is_instance_valid(ear) and ear.is_inside_tree() else cam.global_position


func play(sid: String, where: Variant = "near", db: float = -6.0, cam: Camera3D = null) -> AudioStreamPlayer3D:
	var list: Array = streams.get(sid, [])
	if list.is_empty():
		return null
	if cam == null:
		cam = get_viewport().get_camera_3d()
	if cam == null:
		return null
	var pos := _ear(cam)
	var feet := pos - Vector3(0, eye, 0)
	var at := _place(where, cam, feet)
	if at == Vector3.INF:
		return null
	var m: Dictionary = manifests.get(sid, {})
	_logged(sid)
	var p := AudioStreamPlayer3D.new()
	p.stream = list[_rng.randi() % list.size()]
	p.bus = BUS_WORLD
	p.volume_db = db + float(m.get("gain_db", 0.0))
	p.pitch_scale = _rng.randf_range(0.93, 1.05)
	p.unit_size = float(m.get("unit_m", 4.0))
	p.max_distance = 60.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	var blocked := false
	if ctx and ctx.get("structure") != null:
		# huvudhöjd (1,3–1,9 m): väggar och höga skåp skymmer ljudet, inte en säng eller ett bord
		blocked = ctx.structure.blocked_line(Vector2(feet.x, feet.z), Vector2(at.x, at.z), feet.y + 1.6, 0.6) or absf(at.y - pos.y) > 2.5
	p.attenuation_filter_cutoff_hz = 1400.0 if blocked else 9000.0
	p.attenuation_filter_db = -18.0
	add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)
	last_event = "%s @ %s" % [sid.get_file(), where if where is String else "pos"]
	if _log:
		print("AUDIO t=%.1f %s at %s ear %s blocked=%s db=%.0f room=%s" % [_t, sid, at, pos, blocked, p.volume_db, room_now.get("id", "ute")])
	return p


func _place(where: Variant, cam: Camera3D, feet: Vector3) -> Vector3:
	if where is Array:
		return Vector3(where[0], where[1], where[2])
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	match where:
		"player":
			return cam.global_position
		"behind":
			var side := fwd.cross(Vector3.UP) * _rng.randf_range(-0.8, 0.8)
			return cam.global_position - fwd * _rng.randf_range(1.2, 2.4) + side + Vector3(0, -0.15, 0)
		"above":
			return feet + Vector3(_rng.randf_range(-3, 3), 4.6, _rng.randf_range(-3, 3))
		"below":
			return feet + Vector3(_rng.randf_range(-3, 3), -2.6, _rng.randf_range(-3, 3))
		"outside":
			var a := _rng.randf() * TAU
			return feet + Vector3(cos(a), 0.0, sin(a)) * _rng.randf_range(15.0, 40.0) + Vector3(0, 1.5, 0)
		"room_behind":
			# mitt i ett rum bakom en (3–12 m), på samma våning: där man nyss gick förbi
			if ctx and ctx.get("structure") != null:
				var best := Vector3.INF
				var bd := INF
				for r in ctx.structure.rooms:
					var c: Vector2 = (r["rect"] as Rect2).get_center()
					var to := c - Vector2(feet.x, feet.z)
					var dd := to.length()
					if dd > 3.0 and dd < 12.0 and absf(float(r["y"]) - feet.y) < 1.5 and to.normalized().dot(Vector2(fwd.x, fwd.z)) < -0.3 and dd < bd:
						bd = dd
						best = Vector3(c.x, float(r["y"]) + 1.3, c.y)
				if best != Vector3.INF:
					return best
			return cam.global_position - fwd * 5.0
		"far_room":
			if ctx and ctx.get("structure") != null and not (ctx.structure.rooms as Array).is_empty():
				var cands: Array = []
				for r in ctx.structure.rooms:
					var c: Vector2 = (r["rect"] as Rect2).get_center()
					var dd := c.distance_to(Vector2(feet.x, feet.z))
					if dd > 7.0 and dd < 32.0 and absf(float(r["y"]) - feet.y) < 5.0:
						cands.append(r)
				if not cands.is_empty():
					var rr: Dictionary = cands[_rng.randi() % cands.size()]
					var c2: Vector2 = (rr["rect"] as Rect2).get_center()
					return Vector3(c2.x, float(rr["y"]) + 1.2, c2.y)
			return Vector3.INF
	# near
	var a2 := _rng.randf() * TAU
	return feet + Vector3(cos(a2), 0.0, sin(a2)) * _rng.randf_range(2.0, 6.0) + Vector3(0, _rng.randf_range(0.3, 2.6), 0)


func _stop_all() -> void:
	for pb in _beds:
		(pb[0] as Node).queue_free()
	_beds.clear()
	_beds_started = false
	_pending.clear()
	for c in get_children():
		if c is AudioStreamPlayer3D:
			c.queue_free()
	if _group >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_group)
		_group = -1


## Sparar inspelningen (--audio-record fil.wav): hela mixen, för att lyssna i efterhand eller jämföra.
func save_recording() -> void:
	if _rec == null or not _rec.is_recording_active():
		return
	_rec.set_recording_active(false)
	var w := _rec.get_recording()
	if w:
		w.save_to_wav(_rec_path)
		print("AUDIO inspelning: %s (%.1f s)" % [_rec_path, w.get_length()])


func _exit_tree() -> void:
	save_recording()
	if _group >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_group)
		_group = -1
