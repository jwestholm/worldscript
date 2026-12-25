extends Node3D
const Prof = preload("res://engine/core/prof.gd")
## Väder i scenen (katalogtypen weather, via style.weather): regn och blixtar. Återanvändbart i alla världar.
## - Regn: GPU-partiklar i en låda som följer kameran. En höjdfältskollision (också den följer kameran)
##   gör att tak stoppar regnet; under ett takhål regnar det in. Nedslagen stänker.
## - Blixt: ett eget riktat ljus med skuggor blinkar 1–3 gånger, himlen och omgivningsljuset lyser upp.
##   Ljuset kommer in genom fönstren eftersom väggarna kastar skugga. Åskan kommer efter en fördröjning
##   som beror på avståndet (nära: knall direkt, långt bort: dovt muller efter flera sekunder).
## Andra system kan lyssna på signalen `flashed(strength)` (t.ex. händelseregissören).

signal flashed(strength: float)

var style: Object
var env: Environment
var audio: Node
var lightning: Dictionary = {}
var per_min := 0.0
var strength := 0.0 # aktuell blixtstyrka 0..1 (för shaders, figurer, ...)
var hold := -1.0     # >= 0: lås blixtstyrkan (bilder och test)

var _rng := RandomNumberGenerator.new()
var _rain: GPUParticles3D
var _splash: GPUParticles3D
var _hf: GPUParticlesCollisionHeightField3D
var _bolt: DirectionalLight3D
var _next := 0.0
var _seq: Array = []   # [[t_slut, styrka], ...] för pågående blixt
var _t := 0.0
var _thunder: Array = [] # [[t, near]]
var _base := {}


func setup(world_style: Object, environment: Environment, audio_director: Node, seed_value: int) -> void:
	style = world_style
	env = environment
	audio = audio_director
	_rng.seed = seed_value
	var w: Dictionary = style.weather
	var rain := float(w.get("rain", 0.0))
	if rain > 0.0:
		_make_rain(rain)
	per_min = float(w.get("lightning_per_min", 0.0))
	lightning = w.get("lightning", {})
	if per_min > 0.0:
		_make_bolt()
		_next = _rng.randf_range(4.0, 10.0)


## Tvinga fram en blixt nu (test, bilder, händelser). near: 0..1, eller -1 = slumpa.
## from_behind: blixten rakt bakom kameran (det man tittar på lyses upp, in genom dörrar och fönster).
func strike(near: float = -1.0, from_behind := false) -> void:
	if _bolt == null:
		_make_bolt()
	var n := near if near >= 0.0 else (1.0 if _rng.randf() < float(lightning.get("near_share", 0.3)) else _rng.randf_range(0.0, 0.5))
	var e := lerpf(0.35, 1.0, n)
	var az := _rng.randf() * TAU
	# oftare framför kameran: blixten ska synas, inte bara höras
	var cam := get_viewport().get_camera_3d()
	if cam != null and (from_behind or _rng.randf() < 0.6):
		var f := cam.global_basis.z # blixten bakom/över kameran: det man tittar på lyses upp (himlen lyser ändå överallt)
		# snett bakifrån, aldrig rakt i ryggen: släpljus ger hårda skuggor och relief (rakt bakifrån blir allt platt)
		az = atan2(f.z, f.x) + (_rng.randf_range(-0.25, 0.25) if from_behind else (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.55, 1.25))
	var el := deg_to_rad(_rng.randf_range(28.0, 58.0))
	_bolt.global_basis = Basis.looking_at(-Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az)))
	_seq.clear()
	var t := _t
	for k in 1 + _rng.randi() % 3:
		t += _rng.randf_range(0.04, 0.11)
		_seq.append([t, e * (1.0 if k == 0 else _rng.randf_range(0.4, 0.9))])
		t += _rng.randf_range(0.04, 0.18)
		_seq.append([t, 0.0])
	_thunder.append([_t + lerpf(_rng.randf_range(2.5, 7.0), _rng.randf_range(0.15, 0.6), n), n])
	flashed.emit(e)


func _process(delta: float) -> void:
	Prof.begin("weather")
	_process_body(delta)
	Prof.end("weather")


func _process_body(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	if _rain != null and cam != null:
		var fwd := -cam.global_basis.z
		fwd.y = 0.0
		# lådan ligger lite framför kameran: där syns regnet
		_rain.global_position = cam.global_position + fwd.normalized() * 4.0 + Vector3(0, 9.0, 0)
	if per_min > 0.0:
		_next -= delta
		if _next <= 0.0:
			strike()
			# klungor: ibland kommer nästa direkt efter
			_next = _rng.randf_range(1.5, 4.0) if _rng.randf() < 0.25 else -log(maxf(_rng.randf(), 0.01)) * 60.0 / per_min + 2.0
	_step_flash()
	for th in _thunder.duplicate():
		if _t >= float(th[0]):
			_thunder.erase(th)
			_play_thunder(float(th[1]))


func _step_flash() -> void:
	if _bolt == null:
		return
	var s := 0.0
	while not _seq.is_empty() and _t >= float(_seq[0][0]) and _seq.size() > 1 and _t >= float(_seq[1][0]):
		_seq.pop_front()
	if not _seq.is_empty() and _t < float(_seq[0][0]):
		s = float(_seq[0][1])
	elif not _seq.is_empty():
		_seq.pop_front()
	# eftersken: ljuset dör ut mjukt i stället för att slockna på en bildruta
	strength = maxf(s, strength * 0.82) if hold < 0.0 else hold
	if strength < 0.01:
		strength = 0.0
	_bolt.visible = strength > 0.0
	_bolt.light_energy = float(lightning.get("energy", 3.0)) * strength
	if env != null and env.sky != null:
		var sm := env.sky.sky_material as ProceduralSkyMaterial
		if sm != null:
			if _base.is_empty():
				_base = {"sky": sm.sky_energy_multiplier, "amb": env.ambient_light_energy, "top": sm.sky_top_color, "hor": sm.sky_horizon_color}
			# molnen lyser upp: himlen går mot blixtens färg, inte bara starkare (en svart himmel × 15 är fortfarande svart)
			var fc: Color = _bolt.light_color
			sm.sky_top_color = (_base["top"] as Color).lerp(fc * 0.35, strength * 0.8)
			sm.sky_horizon_color = (_base["hor"] as Color).lerp(fc * 0.55, strength * 0.8)
			sm.sky_energy_multiplier = float(_base["sky"]) * (1.0 + 2.0 * strength)
			env.ambient_light_energy = float(_base["amb"]) * (1.0 + 3.0 * strength) # mest från själva blixten: kontrast


func _play_thunder(near: float) -> void:
	if audio == null or not audio.has_method("play_flat"):
		return
	var sid := String(lightning.get("sound", "sound.thunder"))
	audio.play_flat(sid + ("_near" if near > 0.7 else "_far"), lerpf(-14.0, -1.0, near), _rng.randf_range(0.85, 1.08))


func _make_bolt() -> void:
	_bolt = DirectionalLight3D.new()
	_bolt.name = "Lightning"
	var c: Array = lightning.get("color", [0.82, 0.86, 1.0])
	_bolt.light_color = Color(c[0], c[1], c[2])
	_bolt.shadow_enabled = true
	_bolt.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_bolt.directional_shadow_max_distance = 60.0
	_bolt.light_volumetric_fog_energy = 2.0
	_bolt.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_bolt.visible = false
	add_child(_bolt)


func _make_rain(amount: float) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(13.0, 1.0, 13.0)
	var wa := _rng.randf() * TAU
	var wind: float = style.wind
	pm.direction = Vector3(cos(wa) * 0.12 * wind, -1.0, sin(wa) * 0.12 * wind).normalized()
	pm.spread = 2.0
	pm.initial_velocity_min = 8.5
	pm.initial_velocity_max = 10.5
	pm.gravity = Vector3(0, -3.0, 0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	pm.collision_use_scale = false
	pm.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_AT_COLLISION
	pm.sub_emitter_amount_at_collision = 1
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = int(9000.0 * amount)
	_rain.lifetime = 1.9
	_rain.preprocess = 2.0
	_rain.local_coords = false
	_rain.fixed_fps = 0
	_rain.visibility_aabb = AABB(Vector3(-20, -30, -20), Vector3(40, 40, 40))
	_rain.collision_base_size = 0.02
	_rain.process_material = pm
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(0.008, 0.42)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.75, 0.8, 0.86, 0.32)
	m.albedo_texture = _streak_tex()
	m.roughness = 0.2
	m.emission_enabled = true
	m.emission = Color(0.2, 0.22, 0.26) * (1.0 - 0.7 * float(style.dark))
	m.emission_energy_multiplier = 0.25
	q.material = m
	_rain.draw_pass_1 = q
	add_child(_rain)
	# stänk där dropparna slår ner
	var sp := ParticleProcessMaterial.new()
	sp.direction = Vector3.UP
	sp.spread = 60.0
	sp.initial_velocity_min = 0.6
	sp.initial_velocity_max = 1.4
	sp.gravity = Vector3(0, -9.8, 0)
	sp.scale_min = 0.5
	sp.scale_max = 1.0
	_splash = GPUParticles3D.new()
	_splash.name = "Splash"
	_splash.amount = int(3000.0 * amount)
	_splash.lifetime = 0.22
	_splash.emitting = false
	_splash.local_coords = false
	_splash.process_material = sp
	_splash.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	var sq := QuadMesh.new()
	sq.size = Vector2(0.02, 0.02)
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.7, 0.75, 0.8, 0.35) * (1.0 - 0.6 * float(style.dark))
	sq.material = sm
	_splash.draw_pass_1 = sq
	_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_splash)
	_rain.sub_emitter = _rain.get_path_to(_splash)
	# tak och mark: höjdfält som följer kameran
	_hf = GPUParticlesCollisionHeightField3D.new()
	_hf.name = "RainCollision"
	_hf.size = Vector3(40.0, 60.0, 40.0)
	_hf.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_512
	_hf.follow_camera_enabled = true
	_hf.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	add_child(_hf)


static func _streak_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.6, Color(1, 1, 1, 1))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0.5, 1.0)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 4
	t.height = 64
	return t
