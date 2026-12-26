extends Node3D
## Rotnod för föremål som kan "spöka". Händelseregissören anropar haunt(namn, env). Effekterna är
## generiska (vatten ur en kran, ansikte i en spegel, gunga, skrapa, rulla, skaka, falla, flimra, andas) och
## läser sina punkter ur kindens manifest ("haunt_at": {effekt: [x, y, z]} lokalt). env: audio, rng, cam, manifest.

const Geo = preload("res://engine/presentation/geo.gd")
const Shapes = preload("res://engine/presentation/shapes.gd")
const MIRROR_PRESS = preload("res://content/kinds/_shared/mirror_press.gdshader")
const HauntTraces = preload("res://engine/script/haunt_traces.gd")
const MIRROR_CRACK = preload("res://content/kinds/_shared/mirror_crack.gdshader")

## Ljuden effekterna använder (händelseregissören ser till att de syntetiseras)
const SOUNDS := ["sound.bed_scrape", "sound.book_drop", "sound.breath", "sound.chain_squeak", "sound.chair_scrape", "sound.door_creak", "sound.door_hinge_metal", "sound.floor_creak", "sound.glass_crack", "sound.glass_squeak", "sound.light_hum", "sound.metal_clang", "sound.phone_ring", "sound.pipe_bang", "sound.rock_creak", "sound.thud", "sound.water_tap", "sound.wheel_squeak", "sound.wind_soft"]

var busy := false


func haunt(name: String, env: Dictionary) -> void:
	if busy:
		return
	var m: Dictionary = env.get("manifest", {})
	var at_l: Array = (m.get("haunt_at", {}) as Dictionary).get(name, [0.0, 0.8, 0.0])
	var at := Vector3(at_l[0], at_l[1], at_l[2])
	var rng: RandomNumberGenerator = env["rng"]
	match name:
		"water": _water(at, env)
		"flush": _sound(env, "sound.water_tap", at, -6.0)
		"fill": _fill(at, env)
		"mirror": _mirror_face(at, env)
		"mirror_crack": _mirror_crack(at, env)
		"swing": _swing(env, rng)
		"flicker": _flicker(at, env, rng)
		"mains": _mains(at, env, rng)
		"scrape": _slide(env, "sound.chair_scrape", rng.randf_range(0.12, 0.32), rng.randf_range(-0.35, 0.35), 0.5)
		"shift": _slide(env, "sound.bed_scrape", rng.randf_range(0.05, 0.12), rng.randf_range(-0.06, 0.06), 0.35)
		"roll": _slide(env, "sound.wheel_squeak", rng.randf_range(0.5, 1.2), rng.randf_range(-0.25, 0.25), 2.6)
		"topple": _topple(env, rng)
		"sway": _sway(env, rng)
		"rock": _rock(env, rng.randf_range(0.1, 0.16), 9, false)
		"throw": _rock(env, 0.42, 4, true)
		"rattle": _rattle(env, rng)
		"ring": _ring(at, env, rng)
		"knock": _sound(env, "sound.pipe_bang", at, -4.0)
		"book_drop": _book_drop(env, rng)
		"occupied": _occupied(at, env)
		"sit_dent": _sit_dent(at, env, rng)
		"flash_sit": _flash_sit(at, env)
		"flutter": _flutter(env, rng)
		"hatch": _hatch(at, env, rng)
		"locker_open": _door_open(at, env, rng)


## En lucka på gångjärn (barnnoden "Hatch", vriden kring y) glider upp, knarrande, till metan hatch_open (rad).
## Finns ljuset "Glow" glöder det därinne: tänds sakta, andas några gånger och slocknar. Luckan blir stående öppen.
func _hatch(at: Vector3, env: Dictionary, rng: RandomNumberGenerator) -> void:
	var h := get_node_or_null("Hatch") as Node3D
	if h == null:
		return
	_done_after(16.0)
	_sound(env, "sound.door_creak", at, -7.0)
	var tw := create_tween()
	# först ett ryck (regeln släpper), sedan sakta upp
	tw.tween_property(h, "rotation:y", float(get_meta("hatch_open", -1.3)) * 0.08, 0.12)
	tw.tween_interval(0.5)
	tw.tween_property(h, "rotation:y", float(get_meta("hatch_open", -1.3)), 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var g := get_node_or_null("Glow") as OmniLight3D
	if g:
		g.visible = true
		var tg := create_tween()
		tg.tween_interval(1.2)
		for k in 4:
			tg.tween_property(g, "light_energy", rng.randf_range(0.5, 0.9), rng.randf_range(0.9, 1.4)).set_trans(Tween.TRANS_SINE)
			tg.tween_property(g, "light_energy", rng.randf_range(0.12, 0.3), rng.randf_range(0.7, 1.2)).set_trans(Tween.TRANS_SINE)
		tg.tween_property(g, "light_energy", 0.0, 2.5)
		tg.tween_callback(func() -> void: g.visible = false)
	var hd: Variant = get_meta("hatch_hand", null)
	if hd is Dictionary:
		_hatch_hand(hd as Dictionary, env, rng)


## Något därinne: fingrar (sotiga, grå) kryper sakta ut över kanten på öppningen, ligger kvar en stund i glöden
## och rycks in med en smäll. hatch_hand: {"lip": [x, y, z] (mitt på underkanten), "dir": [x, z] (utåt),
## "t": när fingrarna börjar komma (s efter att luckan släppte), "hold": hur länge de ligger kvar}.
func _hatch_hand(hd: Dictionary, env: Dictionary, rng: RandomNumberGenerator) -> void:
	var lip_a: Array = hd.get("lip", [0.0, 0.6, 0.7])
	var lip := Vector3(float(lip_a[0]), float(lip_a[1]), float(lip_a[2]))
	var dir_a: Array = hd.get("dir", [0.0, 1.0])
	var out := Vector3(float(dir_a[0]), 0.0, float(dir_a[1])).normalized()
	var mi := MeshInstance3D.new()
	mi.mesh = HauntTraces.hand_mesh(rng.randi() % 1000)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.42, 0.38, 0.35) # sot och aska
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	# handens +x (armen in, fingrarna ut) längs "dir"; lite snett, som om den kommer från ena hörnet
	mi.basis = Basis(Vector3.UP, atan2(-out.z, out.x) + rng.randf_range(-0.25, 0.25))
	var x_off := out.cross(Vector3.UP) * rng.randf_range(-0.07, 0.07)
	var hidden := lip + x_off - out * 0.26 - Vector3(0, 0.01, 0)
	var shown := lip + x_off - out * 0.075 + Vector3(0, 0.002, 0)
	mi.position = hidden
	mi.visible = false
	add_child(mi)
	var t0 := float(hd.get("t", 4.2))
	var tw := create_tween()
	tw.tween_interval(t0)
	tw.tween_callback(func() -> void: mi.visible = true)
	# kryper ut i små ryck (fingrarna letar efter kanten)
	for k in 4:
		tw.tween_property(mi, "position", hidden.lerp(shown, float(k + 1) / 4.0), rng.randf_range(0.3, 0.55)).set_trans(Tween.TRANS_SINE)
		tw.tween_interval(rng.randf_range(0.08, 0.3))
	tw.tween_callback(func() -> void: _sound(env, "sound.floor_creak", lip, -16.0))
	tw.tween_interval(float(hd.get("hold", 1.3)))
	tw.tween_callback(func() -> void: _sound(env, "sound.metal_clang", lip, -6.0))
	tw.tween_property(mi, "position", hidden - out * 0.15, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


func _sound(env: Dictionary, sid: String, local: Vector3, db: float) -> void:
	var a: Object = env.get("audio")
	if a:
		var w := to_global(local)
		a.play(sid, [w.x, w.y, w.z], db)


func _done_after(s: float) -> void:
	busy = true
	get_tree().create_timer(s).timeout.connect(func(): busy = false)


## Kranen hostar och vattnet rinner en stund: en tunn glänsande stråle och ett stänk.
func _water(at: Vector3, env: Dictionary, jet_len := 0.22) -> void:
	_done_after(9.0)
	_sound(env, "sound.water_tap", at, -3.0)
	var jet := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.014
	cm.bottom_radius = 0.026
	cm.height = jet_len
	cm.radial_segments = 8
	jet.mesh = cm
	var mat := StandardMaterial3D.new()
	# rostigt vatten: brunaktigt, blankt, lite eget ljus så att det syns i mörkret
	mat.albedo_color = Color(0.62, 0.5, 0.36, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.05
	mat.metallic_specular = 1.0
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.2, 0.14)
	mat.emission_energy_multiplier = 1.2
	jet.material_override = mat
	jet.position = at - Vector3(0, jet_len * 0.5, 0)
	jet.scale = Vector3(1, 0.01, 1)
	add_child(jet)
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_property(jet, "scale", Vector3.ONE, 0.25)
	tw.tween_interval(5.0)
	tw.tween_property(jet, "scale", Vector3(0.4, 1.0, 0.4), 0.5)
	tw.tween_callback(jet.queue_free)


## En mörk gestalt syns i spegeln en kort stund, som om någon står bakom en.
## Badkaret fylls: strålen ur kranen och en brunaktig vattenyta som stiger.
func _fill(at: Vector3, env: Dictionary) -> void:
	_water(at, env, float(get_meta("fill_jet", 0.22)))
	_done_after(14.0)
	var surf := MeshInstance3D.new()
	var lo: float
	var hi: float
	var fm: Variant = get_meta("fill", null)
	if fm is Array:
		# karets egen insida: rundad yta som växer när den stiger (insidan vidgas uppåt)
		var f: Array = fm
		var st := Geo.begin()
		Shapes.cap(st, Vector3.ZERO, [0.0, float(f[0]), float(f[1]), float(f[2])], true, 5)
		var am := ArrayMesh.new()
		st.generate_tangents()
		st.commit(am)
		surf.mesh = am
		lo = float(f[3]) + 0.03
		hi = float(f[4]) - 0.04
		surf.scale = Vector3(0.62, 1, 0.78)
	else:
		var fp: Array = (env.get("manifest", {}) as Dictionary).get("footprint_m", [1.6, 0.7])
		var hgt := float((env.get("manifest", {}) as Dictionary).get("height_m", 0.6))
		var pm := PlaneMesh.new()
		pm.size = Vector2(float(fp[0]) * 0.82, float(fp[1]) * 0.72)
		surf.mesh = pm
		lo = hgt * 0.2
		hi = hgt * 0.75
	var mat := StandardMaterial3D.new()
	# rostbrunt, grumligt vatten: blankt så att lampan speglas i det
	mat.albedo_color = Color(0.24, 0.15, 0.08, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.02
	mat.metallic_specular = 1.0
	mat.emission_enabled = true
	mat.emission = Color(0.05, 0.03, 0.015)
	surf.material_override = mat
	surf.position = Vector3(0, lo, 0)
	add_child(surf)
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(surf, "position:y", hi, 10.0)
	if fm is Array:
		tw.parallel().tween_property(surf, "scale", Vector3.ONE, 10.0)


func _mirror_face(at: Vector3, env: Dictionary) -> void:
	# någon lutar sig mot glaset från andra sidan: imman andas fram, ett huvud och två händer trycks mot den,
	# händerna glider sakta nedåt och allt torkar bort (mirror_press.gdshader)
	_done_after(8.0)
	var rng: RandomNumberGenerator = env["rng"]
	var sz: Vector2 = get_meta("mirror_size", Vector2(0.42, 0.54))
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	q.mesh = qm
	q.position = at + Vector3(0, 0, 0.012)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = MIRROR_PRESS
	mat.set_shader_parameter("size", sz)
	mat.set_shader_parameter("seed", rng.randf() * 50.0)
	mat.set_shader_parameter("tilt", rng.randf_range(-0.25, 0.25))
	q.material_override = mat
	add_child(q)
	_sound(env, "sound.breath", at, -12.0)
	var tw := create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("fog", v), 0.0, 1.0, 1.8).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _sound(env, "sound.thud", at, -16.0))
	tw.tween_method(func(v: float): mat.set_shader_parameter("press", v), 0.0, 1.0, 0.25)
	tw.tween_interval(1.4)
	tw.tween_callback(func(): _sound(env, "sound.glass_squeak", at, -10.0))
	tw.tween_method(func(v: float): mat.set_shader_parameter("drag", v), 0.0, 1.0, 1.6).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.8)
	tw.tween_method(func(v: float): mat.set_shader_parameter("fade", v), 0.0, 1.0, 2.4)
	tw.tween_callback(q.queue_free)


## Spegeln spricker: sprickorna växer ut från en slagpunkt på en halv sekund och ligger kvar (mirror_crack.gdshader).
func _mirror_crack(at: Vector3, env: Dictionary) -> void:
	if has_meta("cracked"):
		return
	set_meta("cracked", true)
	_sound(env, "sound.glass_crack", at, -4.0)
	var rng: RandomNumberGenerator = env["rng"]
	var sz: Vector2 = get_meta("mirror_size", Vector2(0.42, 0.54))
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	q.mesh = qm
	q.position = at + Vector3(0, 0, 0.011)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = MIRROR_CRACK
	mat.set_shader_parameter("size", sz)
	mat.set_shader_parameter("seed", rng.randf() * 40.0)
	mat.set_shader_parameter("center", Vector2(rng.randf_range(-0.25, 0.25) * sz.x, rng.randf_range(-0.2, 0.25) * sz.y))
	q.material_override = mat
	add_child(q)
	var tw := create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("grow", v), 0.0, 0.7, 0.12)
	tw.tween_method(func(v: float): mat.set_shader_parameter("grow", v), 0.7, 1.0, 1.4).set_ease(Tween.EASE_OUT)


## Lampan börjar gunga (barnet "Pendant"), dämpad pendel, kedjan gnisslar.
func _swing(env: Dictionary, rng: RandomNumberGenerator) -> void:
	var pend := get_node_or_null("Pendant") as Node3D
	if pend == null:
		return
	_done_after(12.0)
	_sound(env, "sound.chain_squeak", pend.position, -8.0)
	var amp := rng.randf_range(0.18, 0.32)
	var axis := "rotation:x" if rng.randf() < 0.5 else "rotation:z"
	var tw := create_tween()
	var period := 1.5
	for k in 7:
		var a := amp * pow(0.72, k)
		tw.tween_property(pend, axis, a, period * 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(pend, axis, -a, period * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(pend, axis, 0.0, period * 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## Ljuset försöker tändas: glödlampan blinkar till med ett brum fast strömmen är borta sedan länge.
func _flicker(at: Vector3, env: Dictionary, rng: RandomNumberGenerator) -> void:
	var pend := get_node_or_null("Pendant") as Node3D
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.78, 0.5)
	lt.omni_range = 5.5
	lt.light_energy = 0.0
	lt.shadow_enabled = true
	lt.position = at
	(pend if pend else self).add_child(lt)
	_done_after(4.0)
	_sound(env, "sound.light_hum", at, -6.0)
	var tw := create_tween()
	for k in rng.randi_range(5, 9):
		tw.tween_property(lt, "light_energy", rng.randf_range(0.6, 2.2), 0.03)
		tw.tween_interval(rng.randf_range(0.03, 0.25))
		tw.tween_property(lt, "light_energy", 0.0, 0.03)
		tw.tween_interval(rng.randf_range(0.05, 0.35))
	tw.tween_callback(lt.queue_free)


## Huvudströmbrytaren (paviljongen hade en som tände hela huset): lampan tänds med full styrka, samtidigt
## som alla andra, lyser en stund och slocknar i ett fladder. Ingen skugga (många lampor på en gång).
func _mains(at: Vector3, env: Dictionary, rng: RandomNumberGenerator) -> void:
	var pend := get_node_or_null("Pendant") as Node3D
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.8, 0.55)
	lt.omni_range = 6.0
	lt.light_energy = 0.0
	lt.shadow_enabled = false
	lt.position = at
	(pend if pend else self).add_child(lt)
	_done_after(4.0)
	var on_s := float(env.get("hold_s", 1.4))
	var tw := create_tween()
	tw.tween_property(lt, "light_energy", 2.4, 0.04)
	tw.tween_property(lt, "light_energy", 1.9, 0.12)
	tw.tween_interval(on_s + rng.randf_range(-0.1, 0.1))
	for k in rng.randi_range(2, 4):
		tw.tween_property(lt, "light_energy", 0.2, 0.03)
		tw.tween_interval(rng.randf_range(0.02, 0.08))
		tw.tween_property(lt, "light_energy", 1.6, 0.03)
		tw.tween_interval(rng.randf_range(0.03, 0.1))
	tw.tween_property(lt, "light_energy", 0.0, 0.25)
	tw.tween_callback(lt.queue_free)


## Föremålet flyttar sig en bit av sig självt (stol, säng, rullstol).
func _slide(env: Dictionary, sid: String, dist: float, turn: float, dur: float) -> void:
	_done_after(dur + 3.0)
	_sound(env, sid, Vector3(0, 0.3, 0), -4.0)
	var dirv := global_transform.basis.z * (1.0 if env["rng"].randf() < 0.5 else -1.0)
	dirv.y = 0.0
	var p0 := global_position
	var r0 := rotation.y
	var p1 := p0 + dirv.normalized() * dist
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "global_position", p1, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "rotation:y", r0 + turn, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# kollisionen följer med (fasta föremål har väggar i strukturen med entitetens id som ägare)
	var ctx: Object = env.get("ctx")
	if ctx != null and ctx.get("structure") != null and has_meta("entity"):
		var c0 := Vector2(p0.x, p0.z)
		# rotation.y i Godot vrider planet (x, z) åt motsatt håll mot Transform2D(x, y)
		var xf := Transform2D(0.0, Vector2(p1.x, p1.z)) * Transform2D(-turn, Vector2.ZERO) * Transform2D(0.0, -c0)
		ctx.structure.move_owner(String(get_meta("entity")["id"]), xf)


## En stol välter.
func _topple(env: Dictionary, rng: RandomNumberGenerator) -> void:
	if has_meta("toppled"):
		return
	set_meta("toppled", true)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var tw := create_tween()
	tw.tween_property(self, "rotation:x", side * 0.25, 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "rotation:x", side * PI * 0.5, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "position:y", position.y + 0.18, 0.32)
	tw.tween_callback(func(): _sound(env, "sound.thud", Vector3(0, 0.2, 0), -3.0))


## Gungar (gungstol, vagga): barnet "Rocker" sitter i medarnas krökningscentrum, så att en vridning kring x
## låter medarna rulla på golvet. throw: först ett kraftigt kast framåt (den som sitter kastas av), sedan
## dämpad gungning. Ett knarr i varje vändläge.
func _rock(env: Dictionary, amp: float, cycles: int, throw: bool) -> void:
	var r := get_node_or_null("Rocker") as Node3D
	if r == null:
		return
	var period := 1.6
	_done_after(period * cycles + 1.0)
	var tw := create_tween()
	if throw:
		tw.tween_property(r, "rotation:x", -0.18, 0.5).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func(): _sound(env, "sound.rock_creak", Vector3(0, 0.3, 0), -2.0))
		tw.tween_property(r, "rotation:x", amp, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): _sound(env, "sound.thud", Vector3(0, 0.1, 0.5), -4.0))
	for k in cycles:
		var a := amp * pow(0.8, k + (1 if throw else 0))
		tw.tween_property(r, "rotation:x", a, period * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func(): _sound(env, "sound.rock_creak", Vector3(0, 0.3, 0), -10.0 - 2.0 * k))
		tw.tween_property(r, "rotation:x", -a * 0.8, period * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(r, "rotation:x", 0.0, period * 0.4).set_trans(Tween.TRANS_SINE)


## Ett drag går genom rummet: gardinerna (första barnet) böljar in i rummet och lägger sig igen.
func _sway(env: Dictionary, rng: RandomNumberGenerator) -> void:
	if get_child_count() == 0:
		return
	var c := get_child(0) as Node3D
	_done_after(5.0)
	_sound(env, "sound.wind_soft", Vector3(0, 1.8, 0), -14.0)
	var z0 := c.position.z
	var tw := create_tween()
	for k in 5:
		var a := rng.randf_range(0.04, 0.09) * pow(0.75, k)
		tw.tween_property(c, "position:z", z0 + a, 0.45).set_trans(Tween.TRANS_SINE)
		tw.tween_property(c, "position:z", z0 + a * 0.2, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "position:z", z0, 0.6)


## Skakar till (skåpet: något är där inne).
func _shake(env: Dictionary, sid: String, amp: float, dur: float) -> void:
	_done_after(dur + 2.0)
	_sound(env, sid, Vector3(0, 1.0, 0), -6.0)
	var p0 := position
	var tw := create_tween()
	var rng: RandomNumberGenerator = env["rng"]
	for k in int(dur / 0.05):
		tw.tween_property(self, "position", p0 + Vector3(rng.randf_range(-amp, amp), 0, rng.randf_range(-amp, amp)), 0.05)
	tw.tween_property(self, "position", p0, 0.05)


## Skåpet skallrar: har det en dörr (barnet "Door") är det den som rycker i låset, inifrån; annars hela skåpet.
func _rattle(env: Dictionary, rng: RandomNumberGenerator) -> void:
	var d := get_node_or_null("Door") as Node3D
	if d == null:
		_shake(env, "sound.metal_clang", 0.012, 0.9)
		return
	_done_after(3.0)
	_sound(env, "sound.metal_clang", d.position + Vector3(0.3, 0.8, 0), -5.0)
	var r0 := d.rotation.y
	var tw := create_tween()
	for k in 14:
		tw.tween_property(d, "rotation:y", r0 + rng.randf_range(-0.05, 0.02), 0.045)
	tw.tween_property(d, "rotation:y", r0, 0.08)


## Dörren (barnet "Door", vriden kring y) glider sakta upp till metan door_open: först andas det därinne,
## sedan ett litet ryck och ett långt gnissel. Dörren blir stående öppen; skåpet är tomt.
func _door_open(at: Vector3, env: Dictionary, rng: RandomNumberGenerator) -> void:
	var d := get_node_or_null("Door") as Node3D
	if d == null:
		return
	_done_after(9.0)
	_sound(env, "sound.breath", at, -16.0)
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_callback(func(): _sound(env, "sound.door_hinge_metal", at, -8.0))
	tw.tween_property(d, "rotation:y", d.rotation.y - 0.05, 0.1)
	tw.tween_interval(0.35)
	tw.tween_property(d, "rotation:y", float(get_meta("door_open", -1.7)) + rng.randf_range(-0.1, 0.1), 3.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Telefonen ringer en signal: klockan, och luren skallrar i klykan (barnet "Handset").
func _ring(at: Vector3, env: Dictionary, rng: RandomNumberGenerator) -> void:
	_done_after(1.3)
	_sound(env, "sound.phone_ring", at, -2.0)
	var hs := get_node_or_null("Handset") as Node3D
	if hs == null:
		return
	var p0 := hs.position
	var tw := create_tween()
	for k in 20:
		tw.tween_property(hs, "position", p0 + Vector3(rng.randf_range(-0.0015, 0.0015), rng.randf_range(0.0, 0.002), 0), 0.05)
	tw.tween_property(hs, "position", p0, 0.05)


## En bok glider ut ur hyllan och faller (barnen "Book*").
func _book_drop(env: Dictionary, rng: RandomNumberGenerator) -> void:
	var books: Array = []
	for c in get_children():
		if String(c.name).begins_with("Book") and not c.has_meta("fallen"):
			books.append(c)
	if books.is_empty():
		return
	_done_after(3.0)
	var b: Node3D = books[rng.randi() % books.size()]
	b.set_meta("fallen", true)
	var start := b.position
	var land := Vector3(start.x + rng.randf_range(-0.3, 0.3), 0.02, start.z + rng.randf_range(0.45, 0.85))
	var tw := create_tween()
	tw.tween_property(b, "position:z", start.z + 0.12, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "rotation:x", 0.35, 0.15)
	var fall := sqrt(2.0 * maxf(0.1, start.y) / 9.8)
	tw.tween_property(b, "position", land, fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(b, "rotation", Vector3(PI * 0.5, rng.randf_range(-1.0, 1.0), 0), fall)
	tw.tween_callback(func(): _sound(env, "sound.book_drop", land, -1.0))


## Någon sätter sig på stolen: den knarrar till, rör sig en aning, och man hör andning.
func _occupied(at: Vector3, env: Dictionary) -> void:
	_done_after(12.0)
	_sound(env, "sound.floor_creak", at, -8.0)
	var tw := create_tween()
	tw.tween_property(self, "position:y", position.y - 0.006, 0.4)
	tw.tween_interval(1.4)
	tw.tween_callback(func(): _sound(env, "sound.breath", at + Vector3(0, 0.6, 0), -12.0))


## Ett avtryck i en bäddad säng: en grund grop trycks sakta ner i överkastet, som om någon osynlig satte sig
## på sängkanten, med ett knarr i ramen och ett andetag. Gropen ligger kvar (gäster har sett avtrycken på morgonen).
func _sit_dent(at: Vector3, env: Dictionary, rng: RandomNumberGenerator) -> void:
	_done_after(9.0)
	_sound(env, "sound.floor_creak", at, -9.0)
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.5))
	g.set_color(1, Color(0, 0, 0, 0.0))
	g.add_point(0.55, Color(0, 0, 0, 0.28))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.albedo_color = Color(1, 1, 1, 0.0)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = 2 # efter överkastet (som kan vara genomskinligt, virkat)
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.46, 0.38)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at + Vector3(0, 0.006, 0)
	mi.rotation.y = rng.randf_range(-0.3, 0.3)
	add_child(mi)
	var tw := create_tween()
	tw.tween_interval(0.3)
	tw.tween_property(m, "albedo_color:a", 1.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _sound(env, "sound.breath", at + Vector3(0, 0.5, 0), -16.0))


## Någon sitter på stolen, i två bildrutor, och är borta. Inget ljud när den syns; ett knarr efteråt.
func _flash_sit(at: Vector3, env: Dictionary) -> void:
	_done_after(6.0)
	var fig: Node3D = load("res://content/kinds/shadow_figure/figure.gd").new()
	fig.set("seated", true)
	fig.position = Vector3(at.x, at.y - 0.5, at.z)
	add_child(fig)
	for i in 2:
		await get_tree().process_frame
	fig.queue_free()
	await get_tree().create_timer(0.7).timeout
	_sound(env, "sound.floor_creak", at, -12.0)


## Papper lyfter och lägger sig igen, som i ett drag.
func _flutter(env: Dictionary, rng: RandomNumberGenerator) -> void:
	_done_after(4.0)
	_sound(env, "sound.wind_soft", Vector3.ZERO, -16.0)
	var tw := create_tween()
	tw.tween_property(self, "position", position + Vector3(rng.randf_range(-0.3, 0.3), 0.05, rng.randf_range(-0.3, 0.3)), 0.6).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(self, "rotation:y", rotation.y + rng.randf_range(-0.8, 0.8), 0.6)
	tw.tween_property(self, "position:y", position.y, 0.5)
