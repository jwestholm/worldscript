extends Node3D
## Skogstest: läser receptet, bygger skogen, låter dig gå runt.
## Receptfilen bevakas: spara den så byggs skogen om ("game as document").

const ForestGen = preload("res://generators/forest/forest_gen.gd")
const ForestMeshes = preload("res://presentation/meshes.gd")
const Presenter = preload("res://presentation/presenter.gd")

const PROFILES_PATH := "res://presentation/profiles.json"
const SEASON_SV := {"summer": "sommar", "autumn": "höst", "winter": "vinter"}

var recipe_path := "res://recipes/forest.json"
var recipe: Dictionary = {}
var seed_override := ""
var quality := 1
var profiles: Dictionary = {}
var quality_names: Array = []

var gen: ForestGen
var layout: Dictionary = {}
var world_root: Node3D
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var hud: Label
var hud_visible := true

var last_mtime := 0
var poll_t := 0.0
var error_msg := ""
var build_ms := 0
var layout_hash := ""

var yaw := 0.0
var pitch := 0.0
var fly := false
var eye_y := 0.0
var counts := {}

var cli := {"shot": "", "view": 1, "dump": "", "bench": 0.0, "tour": false}
var season_override := ""
var touring := false
var tour_t := 0.0
const TOUR_LEN := 62.0
const SEASONS := ["summer", "autumn", "winter"]

# bakgrundsbygge
var _job: Thread = null
var _job_again := false

# meny
var menu: PanelContainer
var menu_buttons := {}
var cur_view := 1


func _ready() -> void:
	_load_profiles()
	_parse_args()
	_use_external_recipe()
	if cli["dump"] != "":
		_dump_layout()
		return
	_setup_nodes()
	if not _load_recipe():
		push_error(error_msg)
	_rebuild()
	if cli["shot"] != "":
		_do_shot()
	elif cli["bench"] > 0.0:
		_do_bench()
	elif cli["tour"]:
		_start_tour()


func _parse_args() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		var k: String = a[i]
		var v: String = a[i + 1] if i + 1 < a.size() else ""
		match k:
			"--recipe":
				recipe_path = v
				i += 1
			"--seed":
				seed_override = v
				i += 1
			"--quality":
				quality = clampi(int(v), 0, quality_names.size() - 1)
				i += 1
			"--shot":
				cli["shot"] = v
				i += 1
			"--view":
				cli["view"] = int(v)
				i += 1
			"--dump-layout":
				cli["dump"] = v
				i += 1
			"--tour":
				cli["tour"] = true
			"--bench":
				cli["bench"] = float(v)
				i += 1
		i += 1


# ---------- exporterad version: dokumentet ligger bredvid programmet ----------

## I en export är res:// skrivskyddat. Receptet läggs ut bredvid programfilen första gången
## så att det går att redigera (och bevakas) precis som i projektet.
func _use_external_recipe() -> void:
	if not OS.has_feature("template") or not recipe_path.begins_with("res://recipes/"):
		return
	var dir := OS.get_executable_path().get_base_dir().path_join("recipes")
	DirAccess.make_dir_recursive_absolute(dir)
	for name in DirAccess.get_files_at("res://recipes"):
		if not name.ends_with(".json"):
			continue
		var ext := dir.path_join(name)
		if FileAccess.file_exists(ext):
			continue
		var f := FileAccess.open(ext, FileAccess.WRITE)
		if f == null:
			continue
		f.store_string(FileAccess.get_file_as_string("res://recipes/" + name))
		f.close()
		print("RECIPE skrev ", ext)
	recipe_path = dir.path_join(recipe_path.get_file())


## Alla recept (dokument) i samma mapp som det aktuella.
func _recipe_files() -> PackedStringArray:
	var out := PackedStringArray()
	for name in DirAccess.get_files_at(recipe_path.get_base_dir()):
		if name.ends_with(".json"):
			out.append(name)
	out.sort()
	return out


func _next_recipe() -> void:
	var files := _recipe_files()
	if files.is_empty():
		return
	var i := files.find(recipe_path.get_file())
	var prev := recipe_path
	recipe_path = recipe_path.get_base_dir().path_join(files[(i + 1) % files.size()])
	if _load_recipe():
		seed_override = ""
		season_override = ""
		_rebuild()
	else:
		recipe_path = prev


func _shots_dir() -> String:
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir().path_join("shots")
	return ProjectSettings.globalize_path("res://shots")


# ---------- profiler (PresentationProfile) ----------

func _load_profiles() -> void:
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(PROFILES_PATH)) != OK:
		push_error("kan inte läsa " + PROFILES_PATH)
		return
	profiles = j.data["profiles"]
	quality_names = j.data["order"]
	quality = maxi(quality_names.find(j.data["default"]), 0)


func _profile() -> Dictionary:
	return profiles[quality_names[quality]]


# ---------- recept ----------

func _load_recipe() -> bool:
	if not FileAccess.file_exists(recipe_path):
		error_msg = "Hittar inte receptet: " + recipe_path
		return false
	last_mtime = FileAccess.get_modified_time(recipe_path)
	var text := FileAccess.get_file_as_string(recipe_path)
	var j := JSON.new()
	if j.parse(text) != OK:
		error_msg = "JSON-fel rad %d: %s" % [j.get_error_line(), j.get_error_message()]
		return false
	var errs := ForestGen.validate(j.data)
	if not errs.is_empty():
		error_msg = "Receptfel: " + "; ".join(errs)
		return false
	recipe = j.data
	error_msg = ""
	return true


func _dump_layout() -> void:
	if not _load_recipe():
		printerr(error_msg)
		get_tree().quit(1)
		return
	var g := ForestGen.new(recipe, seed_override)
	var t0 := Time.get_ticks_msec()
	var lay := g.generate_layout()
	var ms := Time.get_ticks_msec() - t0
	var h := ForestGen.layout_hash(lay)
	var f := FileAccess.open(cli["dump"], FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"world_id": recipe["world_id"], "seed": g.seed_text,
		"generator": ForestGen.GENERATOR_ID, "generator_version": ForestGen.GENERATOR_VERSION,
		"rng_version": ForestGen.RNG_VERSION, "layout_hash": h, "layout": lay,
	}, " ", false))
	f.close()
	print("LAYOUT seed=%s trees=%d rocks=%d bushes=%d hash=%s ms=%d" % [g.seed_text, lay["trees"].size(), lay["rocks"].size(), lay["bushes"].size(), h, ms])
	get_tree().quit()


# ---------- scen ----------

func _setup_nodes() -> void:
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.1
	cam.far = 400.0
	add_child(cam)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	env = Environment.new()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(10, 8)
	hud.add_theme_font_size_override("font_size", 14)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 4)
	layer.add_child(hud)
	_setup_menu(layer)


## Startar ett bygge i en bakgrundstråd. Gamla världen ligger kvar tills den nya är klar.
func _rebuild() -> void:
	if recipe.is_empty():
		return
	if _job != null:
		_job_again = true
		return
	var r: Dictionary = recipe.duplicate(true)
	if season_override != "":
		r["style"]["season"] = season_override
	var params := {"recipe": r, "seed": seed_override, "profile": _profile().duplicate(true), "t0": Time.get_ticks_msec()}
	_job = Thread.new()
	_job.start(_build_job.bind(params))


## Körs i bakgrundstråden: skapar data, resurser och en fristående nodgren, rör inte scenträdet.
static func _build_job(p: Dictionary) -> Dictionary:
	var g := ForestGen.new(p["recipe"], p["seed"])
	var lay := g.generate_layout()
	var root := Presenter.build(g, lay, p["profile"])
	return {"g": g, "lay": lay, "root": root, "hash": ForestGen.layout_hash(lay), "t0": p["t0"]}


func _poll_job() -> void:
	if _job == null or _job.is_alive():
		return
	var res: Dictionary = _job.wait_to_finish()
	_job = null
	_apply_build(res)
	if _job_again:
		_job_again = false
		_rebuild()


func _apply_build(res: Dictionary) -> void:
	var first := gen == null
	if world_root:
		remove_child(world_root)
		world_root.queue_free()
	world_root = res["root"]
	add_child(world_root)
	gen = res["g"]
	layout = res["lay"]
	layout_hash = res["hash"]
	var birch := 0
	var inside := 0
	for e in layout["trees"]:
		if gen.inside(e["x"], e["z"]):
			inside += 1
			if e["kind"] == "birch":
				birch += 1
	counts = {"inside": inside, "birch": birch, "total": layout["trees"].size(), "rocks": layout["rocks"].size(), "bushes": layout["bushes"].size()}
	_apply_environment()
	build_ms = Time.get_ticks_msec() - int(res["t0"])
	if first:
		_set_view(1)
	print("BUILD seed=%s season=%s quality=%s trees=%d (i parken %d) ms=%d hash=%s" % [gen.seed_text, gen.recipe["style"]["season"], quality_names[quality], counts["total"], inside, build_ms, layout_hash.substr(0, 12)])


func _exit_tree() -> void:
	if _job != null:
		var res: Dictionary = _job.wait_to_finish()
		_job = null
		(res["root"] as Node).free()


func _apply_environment() -> void:
	var style: Dictionary = gen.recipe["style"]
	var pal := ForestMeshes.palette(style["season"])
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = pal["sky_top"]
	sky_mat.sky_horizon_color = pal["sky_horizon"]
	sky_mat.ground_horizon_color = pal["sky_horizon"]
	sky_mat.ground_bottom_color = (pal["ground_a"] as Color).darkened(0.6)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = pal["ambient"]
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_light_color = pal["fog"]
	env.fog_density = float(style["fog_density"])
	env.fog_sky_affect = 0.2
	env.fog_aerial_perspective = 0.1
	env.tonemap_exposure = 1.1
	env.ssao_enabled = bool(_profile()["ssao"])
	env.ssao_radius = 1.5
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.volumetric_fog_enabled = bool(_profile()["volumetric_fog"])
	env.volumetric_fog_density = float(style["fog_density"]) * 0.8
	env.volumetric_fog_albedo = pal["fog"]

	sun.rotation_degrees = Vector3(-float(style["sun_elevation_deg"]), float(style["sun_azimuth_deg"]), 0)
	sun.light_color = pal["sun"]
	sun.light_energy = pal["sun_energy"]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if int(_profile()["shadow_splits"]) == 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = float(_profile()["shadow_distance_m"])
	sun.shadow_blur = 1.5


# ---------- vyer och styrning ----------

func _set_view(v: int) -> void:
	if gen == null:
		return
	cur_view = v
	var s := gen.size
	var pos: Vector3
	var target: Vector3
	match v:
		2:
			var c := gen.clearing_center
			var away := Vector2(c.x - s * 0.5, c.y - s * 0.5).normalized()
			if away == Vector2.ZERO:
				away = Vector2(1, 0)
			var p := c + away * (gen.clearing_r * 1.7)
			pos = Vector3(p.x, gen.height(p.x, p.y) + 1.7, p.y)
			target = Vector3(c.x, gen.height(c.x, c.y) + 2.0, c.y)
			fly = false
		4:
			# markvy: medeltät skog (där ormbunkar växer), snett ner från 3 m
			var best := Vector2(s * 0.5, s * 0.5)
			var bscore := -99.0
			for ix in range(10, int(s) - 10, 3):
				for iz in range(10, int(s) - 10, 3):
					var sc := -absf(gen.density(ix, iz) - 0.45)
					if sc > bscore and gen.path_distance(ix, iz) > 6.0 and _clear_of_trees(ix, iz, 4.0):
						bscore = sc
						best = Vector2(ix, iz)
			pos = Vector3(best.x, gen.height(best.x, best.y) + 3.0, best.y)
			var tq := best + Vector2(5.0, 2.0)
			target = Vector3(tq.x, gen.height(tq.x, tq.y), tq.y)
			fly = true
		3:
			pos = Vector3(s * 0.5, gen.height(s * 0.5, s) + 38.0, s * 1.02)
			target = Vector3(s * 0.5, 0.0, s * 0.45)
			fly = true
		_:
			var x := s * 0.12
			pos = Vector3(x, gen.height(x, gen.path_z(x)) + 1.7, gen.path_z(x))
			var x2 := x + 12.0
			target = Vector3(x2, gen.height(x2, gen.path_z(x2)) + 1.5, gen.path_z(x2))
			fly = false
	cam.position = pos
	eye_y = pos.y
	cam.look_at(target, Vector3.UP)
	yaw = cam.rotation.y
	pitch = cam.rotation.x


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if menu.visible:
			return
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0025
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.45, 1.45)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				_toggle_menu()
			KEY_R:
				if _load_recipe():
					_rebuild()
			KEY_N:
				_step_seed(-1 if event.shift_pressed else 1)
			KEY_Q:
				quality = (quality + 1) % quality_names.size()
				_rebuild()
			KEY_F:
				fly = not fly
			KEY_T:
				if touring:
					_stop_tour()
				else:
					_start_tour()
			KEY_1:
				_set_view(1)
			KEY_2:
				_set_view(2)
			KEY_3:
				_set_view(3)
			KEY_4:
				_set_view(4)
			KEY_H:
				hud_visible = not hud_visible
			KEY_F11:
				var w := get_window()
				w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			KEY_F12:
				_save_shot("")
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_START:
				_toggle_menu()
			JOY_BUTTON_Y:
				_step_seed(1)
			JOY_BUTTON_X:
				quality = (quality + 1) % quality_names.size()
				_rebuild()
			JOY_BUTTON_BACK:
				fly = not fly
			JOY_BUTTON_DPAD_LEFT:
				_set_view(1)
			JOY_BUTTON_DPAD_UP:
				_set_view(2)
			JOY_BUTTON_DPAD_RIGHT:
				_set_view(3)


func _step_seed(d: int) -> void:
	if gen == null:
		return
	var base := (seed_override if seed_override != "" else gen.seed_text).hex_to_int()
	seed_override = "0x%x" % ((base + d) & 0xFFFFFFFF)
	_rebuild()


func _process(delta: float) -> void:
	_poll_job()
	poll_t += delta
	if poll_t > 0.5:
		poll_t = 0.0
		if FileAccess.file_exists(recipe_path) and FileAccess.get_modified_time(recipe_path) != last_mtime:
			if _load_recipe():
				seed_override = ""
				_rebuild()
			else:
				last_mtime = FileAccess.get_modified_time(recipe_path)
	if gen == null:
		return
	if touring:
		_tour_step(delta)
	elif cli["bench"] <= 0.0 and not menu.visible:
		_move(delta)
	_update_hud()


func _move(delta: float) -> void:
	var mv := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): mv.y += 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): mv.y -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): mv.x += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): mv.x -= 1
	var jl := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if jl.length() > 0.2:
		mv += jl
	var jr := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if jr.length() > 0.2:
		yaw -= jr.x * 2.2 * delta
		pitch = clampf(pitch - jr.y * 1.6 * delta, -1.45, 1.45)
	mv = mv.limit_length(1.0)
	var run := Input.is_physical_key_pressed(KEY_SHIFT) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	var speed := (15.0 if fly else 4.0) * (2.5 if run else 1.0)
	cam.rotation = Vector3(pitch, yaw, 0)
	var fwd := -cam.global_transform.basis.z
	var right := cam.global_transform.basis.x
	if not fly:
		fwd = Vector3(fwd.x, 0, fwd.z).normalized()
		right = Vector3(right.x, 0, right.z).normalized()
	var p := cam.position + (fwd * mv.y + right * mv.x) * speed * delta
	p.x = clampf(p.x, 1.0, gen.size - 1.0) if not fly else p.x
	p.z = clampf(p.z, 1.0, gen.size - 1.0) if not fly else p.z
	var ground := gen.height(p.x, p.z)
	if fly:
		if Input.is_physical_key_pressed(KEY_SPACE): p.y += speed * delta
		if Input.is_physical_key_pressed(KEY_C): p.y -= speed * delta
		p.y = maxf(p.y, ground + 1.0)
	else:
		eye_y = lerpf(eye_y, ground + 1.7, 1.0 - exp(-10.0 * delta))
		p.y = eye_y
	cam.position = p


func _update_hud() -> void:
	hud.visible = hud_visible
	if not hud_visible:
		return
	var style: Dictionary = gen.recipe["style"]
	var t := "WorldScript E0  |  seed %s  |  %s  |  %s%s\n" % [gen.seed_text, SEASON_SV[style["season"]], quality_names[quality], ("  |  TUR (T avbryt)" if touring else ("  |  FLYG" if fly else ""))]
	t += "träd %d i parken (björk %d) + %d i brynet · stenar %d · buskar %d\n" % [counts["inside"], counts["birch"], counts["total"] - counts["inside"], counts["rocks"], counts["bushes"]]
	t += "bygge %d ms%s · %d fps · layout %s\n" % [build_ms, "  (bygger ny…)" if _job != null else "", Engine.get_frames_per_second(), layout_hash.substr(0, 12)]
	t += "recept: %s (sparas -> byggs om)\n" % ProjectSettings.globalize_path(recipe_path)
	t += "Esc meny · T tur · WASD gå · klick+mus titta · Shift spring · F flyg (Space/C) · N/Shift+N seed · Q kvalitet · 1-4 vyer · F11 helskärm · F12 bild · H dölj"
	if error_msg != "":
		t += "\n\n⚠ " + error_msg + "\n(behåller förra fungerande versionen)"
	hud.text = t
	hud.add_theme_color_override("font_color", Color(1, 0.6, 0.5) if error_msg != "" else Color(1, 1, 1))


# ---------- bilder och mätning ----------

func _save_shot(path: String) -> String:
	if path == "":
		DirAccess.make_dir_recursive_absolute(_shots_dir())
		path = _shots_dir().path_join("%s_%s_%s_%d.png" % [gen.seed_text, recipe["style"]["season"], quality_names[quality], Time.get_unix_time_from_system()])
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("SHOT ", path)
	return path


func _do_shot() -> void:
	hud_visible = false
	while gen == null or _job != null:
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	_set_view(cli["view"])
	if "--menu" in OS.get_cmdline_user_args():
		_toggle_menu()
	for i in 40:
		await get_tree().process_frame
	_save_shot(cli["shot"])
	get_tree().quit()


## Kameran går längs stigen. Vsync stängs av (om inte --vsync) så att marginalen syns.
func _do_bench() -> void:
	var dur: float = cli["bench"]
	var vsync := "--vsync" in OS.get_cmdline_user_args()
	if not vsync:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	while gen == null or _job != null:
		await get_tree().process_frame
	for i in 30:
		await get_tree().process_frame
	var times := PackedFloat32Array()
	var draws := 0.0
	var prims := 0.0
	var vram := 0.0
	var t := 0.0
	var s := gen.size
	while t < dur:
		var dt := get_process_delta_time()
		t += dt
		var x := lerpf(s * 0.08, s * 0.92, t / dur)
		var p := Vector3(x, gen.height(x, gen.path_z(x)) + 1.7, gen.path_z(x))
		var x2 := x + 8.0
		cam.position = p
		cam.look_at(Vector3(x2, gen.height(x2, gen.path_z(x2)) + 1.5, gen.path_z(x2)), Vector3.UP)
		await get_tree().process_frame
		times.append(get_process_delta_time() * 1000.0)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		vram = maxf(vram, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	var n := float(times.size())
	var sorted := times.duplicate()
	sorted.sort()
	var pct := func(q: float) -> float: return sorted[clampi(int(q * (sorted.size() - 1)), 0, sorted.size() - 1)]
	var mean := 0.0
	for v in times:
		mean += v
	mean /= n
	print("BENCH renderer=%s driver=%s gpu=%s quality=%s vsync=%s seed=%s trees=%d frames=%d avg_fps=%.0f p50=%.1fms p95=%.1fms p99=%.1fms max=%.1fms draw_calls=%.0f primitives=%.0fk vram=%.0fMB ram_static=%.0fMB nodes=%d build=%dms" % [
		RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_name(), quality_names[quality], "on" if vsync else "off", gen.seed_text,
		counts["total"], times.size(), 1000.0 / mean, pct.call(0.5), pct.call(0.95), pct.call(0.99), sorted[sorted.size() - 1],
		draws / n, prims / n / 1000.0, vram / 1048576.0, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), build_ms])
	get_tree().quit()


# ---------- meny (Esc / Start) ----------

func _setup_menu(layer: CanvasLayer) -> void:
	menu = PanelContainer.new()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	menu.add_child(vb)
	var title := Label.new()
	title.text = "WorldScript – meny"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	vb.add_child(title)
	for item in [["resume", "Fortsätt"], ["recipe", ""], ["quality", ""], ["seed", "Ny seed"], ["season", ""], ["view", ""],
			["tour", ""], ["fullscreen", ""], ["screen", ""], ["hud", "Visa/dölj text"], ["quit", "Avsluta"]]:
		var b := Button.new()
		b.text = item[1]
		b.custom_minimum_size = Vector2(340, 38)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(_on_menu.bind(item[0]))
		vb.add_child(b)
		menu_buttons[item[0]] = b
	var hint := Label.new()
	hint.text = "piltangenter/styrkors + Enter/A · Esc/Start stänger"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	vb.add_child(hint)
	menu.visible = false
	layer.add_child(menu)


func _toggle_menu() -> void:
	if menu.visible:
		menu.visible = false
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_menu()
	menu.visible = true
	menu.reset_size()
	menu.position = (get_viewport().get_visible_rect().size - menu.size) * 0.5
	(menu_buttons["resume"] as Button).grab_focus()


func _refresh_menu() -> void:
	var w := get_window()
	var season: String = gen.recipe["style"]["season"] if gen else "summer"
	var files := _recipe_files()
	menu_buttons["recipe"].text = "Recept: %s (%d av %d)" % [recipe_path.get_file(), files.find(recipe_path.get_file()) + 1, files.size()]
	menu_buttons["quality"].text = "Kvalitet: %s" % quality_names[quality]
	menu_buttons["season"].text = "Årstid: %s%s" % [SEASON_SV[season], "" if season_override == "" else " (ej sparad i receptet)"]
	menu_buttons["view"].text = "Vy: %d av 4" % cur_view
	menu_buttons["tour"].text = "Guidad tur: %s" % ("på" if touring else "av")
	menu_buttons["fullscreen"].text = "Helskärm: %s" % ("på" if w.mode == Window.MODE_FULLSCREEN else "av")
	menu_buttons["screen"].text = "Skärm: %d av %d" % [w.current_screen + 1, DisplayServer.get_screen_count()]


func _on_menu(id: String) -> void:
	var w := get_window()
	match id:
		"resume":
			menu.visible = false
			return
		"recipe":
			_next_recipe()
		"quality":
			quality = (quality + 1) % quality_names.size()
			_rebuild()
		"seed":
			_step_seed(1)
		"season":
			var cur: String = gen.recipe["style"]["season"] if gen else "summer"
			season_override = SEASONS[(SEASONS.find(cur) + 1) % SEASONS.size()]
			_rebuild()
		"view":
			if touring:
				_stop_tour()
			_set_view(cur_view % 4 + 1)
		"tour":
			if touring:
				_stop_tour()
			else:
				_start_tour()
		"fullscreen":
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		"screen":
			var fs := w.mode == Window.MODE_FULLSCREEN
			if fs:
				w.mode = Window.MODE_WINDOWED
			w.current_screen = (w.current_screen + 1) % DisplayServer.get_screen_count()
			if fs:
				w.mode = Window.MODE_FULLSCREEN
		"hud":
			hud_visible = not hud_visible
		"quit":
			get_tree().quit()
			return
	_refresh_menu()


# ---------- guidad tur: Claude styr kameran ----------

func _start_tour() -> void:
	touring = true
	tour_t = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _stop_tour() -> void:
	touring = false
	fly = false
	eye_y = cam.position.y
	yaw = cam.rotation.y
	pitch = cam.rotation.x


func _tour_step(delta: float) -> void:
	tour_t += delta
	if tour_t >= TOUR_LEN:
		tour_t = 0.0
		var cur: String = gen.recipe["style"]["season"]
		season_override = SEASONS[(SEASONS.find(cur) + 1) % SEASONS.size()]
		_rebuild()
	var pose := _tour_pose(tour_t)
	var p: Vector3 = pose[0]
	p.y = maxf(p.y, gen.height(p.x, p.z) + 1.2)
	cam.position = cam.position.lerp(p, 1.0 - exp(-6.0 * delta)) if tour_t > 0.1 else p
	var look: Vector3 = pose[1]
	var want := cam.global_transform.looking_at(look, Vector3.UP).basis.get_rotation_quaternion()
	var have := cam.global_transform.basis.get_rotation_quaternion()
	cam.quaternion = have.slerp(want, 1.0 - exp(-3.0 * delta)) if tour_t > 0.1 else want


func _path_pose(x: float) -> Vector3:
	return Vector3(x, gen.height(x, gen.path_z(x)) + 1.7, gen.path_z(x))


func _tour_pose(t: float) -> Array:
	var s := gen.size
	var c := gen.clearing_center
	var cpos := Vector3(c.x, gen.height(c.x, c.y), c.y)
	var walk_end := s * 0.55
	var a_end := _path_pose(walk_end)
	var into := Vector3(c.x, 0, c.y).lerp(Vector3(a_end.x, 0, a_end.z), 0.35)
	into.y = gen.height(into.x, into.z) + 1.7
	var center := Vector3(s * 0.5, gen.height(s * 0.5, s * 0.5), s * 0.5)
	var orbit_r := s * 0.62
	if t < 24.0:  # gå längs stigen
		var x := lerpf(s * 0.08, walk_end, t / 24.0)
		return [_path_pose(x), _path_pose(x + 9.0) - Vector3(0, 0.3, 0)]
	if t < 34.0:  # sväng in mot gläntan
		var u := smoothstep(0.0, 1.0, (t - 24.0) / 10.0)
		var p := a_end.lerp(into, u)
		p.y = gen.height(p.x, p.z) + 1.7
		return [p, _path_pose(walk_end + 9.0).lerp(cpos + Vector3(0, 3, 0), u)]
	var orbit_start := center + Vector3(sin(0.0) * orbit_r, 42.0, cos(0.0) * orbit_r)
	if t < 42.0:  # lyft upp över trädtopparna
		var u := smoothstep(0.0, 1.0, (t - 34.0) / 8.0)
		var p := into.lerp(orbit_start, u)
		p.y = lerpf(into.y, orbit_start.y, u * u)
		return [p, (cpos + Vector3(0, 3, 0)).lerp(center, u)]
	if t < 56.0:  # cirkla över skogen
		var ang := (t - 42.0) / 14.0 * PI * 0.9
		return [center + Vector3(sin(ang) * orbit_r, 42.0, cos(ang) * orbit_r), center]
	# glid ner mot början av stigen
	var u := smoothstep(0.0, 1.0, (t - 56.0) / 6.0)
	var ang_end := PI * 0.9
	var from := center + Vector3(sin(ang_end) * orbit_r, 42.0, cos(ang_end) * orbit_r)
	var start := _path_pose(s * 0.08)
	return [from.lerp(start, u), center.lerp(_path_pose(s * 0.08 + 9.0), u)]


func _clear_of_trees(x: float, z: float, r: float) -> bool:
	for e in layout["trees"]:
		var dx: float = float(e["x"]) - x
		var dz: float = float(e["z"]) - z
		if dx * dx + dz * dz < r * r:
			return false
	return true
