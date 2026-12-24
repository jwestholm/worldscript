extends SceneTree
## Provark för en kind: bygger föremålet med varje parameteruppsättning bredvid varandra framför en vägg, i två
## ljus (varmt glödlampsljus och kall ficklampa), och sparar en bild. Till för att se epoker, färger och skick.
##   godot4 --audio-driver Dummy --path . --script res://tools/kind_sheet.gd -- <kind> <ut.png> '<json: [{param..., "_yaw": grader}, ...]>' [spacing_m] [kamerahöjd_m]

const Catalog = preload("res://engine/core/catalog.gd")
const Style = preload("res://engine/presentation/style.gd")
const Schema = preload("res://engine/core/schema.gd")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var ua := OS.get_cmdline_user_args()
	var kind_id: String = ua[0] if ua.size() > 0 else "sink"
	var out_path: String = ua[1] if ua.size() > 1 else "user://kind_sheet.png"
	var sets: Array = JSON.parse_string(ua[2]) if ua.size() > 2 else [{}]
	var spacing := float(ua[3]) if ua.size() > 3 else 0.8
	var cam_h := float(ua[4]) if ua.size() > 4 else 1.15 # kamerans höjd (högre = ser ner i föremålen)
	var wait_frames := int(ua[5]) if ua.size() > 5 else 12 # fler för saker som tonar in (gestalter, partiklar)
	var cat: Object = Catalog.shared()
	var man: Dictionary = cat.get_entry(cat.resolve(kind_id, "kind"))
	var script: Script = cat.script_of(cat.resolve(kind_id, "kind"))
	var kind: Object = script.new()
	var style: RefCounted = Style.make({"environment": "environment.boreal", "season": "season.late_autumn", "time_of_day": "day"}, "High", 1)
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 900)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var w3 := Node3D.new()
	vp.add_child(w3)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.05, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.25, 0.25, 0.27)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w3.add_child(env)
	var n := sets.size()
	var width := spacing * float(n)
	# vägg och golv
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width + 1.0, 2.4, 0.1)
	wall.mesh = bm
	wall.position = Vector3(width * 0.5 - spacing * 0.5, 1.2, -0.25)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.6, 0.62, 0.58)
	wall.material_override = wm
	w3.add_child(wall)
	var floor_mi := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(width + 1.0, 0.05, 2.0)
	floor_mi.mesh = fm
	floor_mi.position = Vector3(width * 0.5 - spacing * 0.5, -0.025, 0.6)
	var flm := StandardMaterial3D.new()
	flm.albedo_color = Color(0.35, 0.33, 0.3)
	floor_mi.material_override = flm
	w3.add_child(floor_mi)
	for i in n:
		var pset: Dictionary = sets[i]
		var e := {"id": "sheet_%d" % i, "kind": kind_id, "variant": int(pset.get("variant", 0)), "data": pset}
		var look := Schema.with_defaults(pset, man.get("params", {}))
		var nd: Node3D = kind.node(e, look, style, null)
		# stora föremål flyttas fram så att de inte går in i väggen
		var fpz: Array = man.get("footprint_m", [0.5, 0.5])
		nd.position = Vector3(float(i) * spacing, 0, maxf(0.0, maxf(float(fpz[0]), float(fpz[1])) * 0.5 - 0.2) if absf(float(pset.get("_yaw", 0.0))) > 1.0 else 0.0)
		# "_yaw": vrid föremålet (grader), t.ex. ett badkar på tvären
		nd.rotation.y = deg_to_rad(float(pset.get("_yaw", 0.0)))
		w3.add_child(nd)
		var lb := Label3D.new()
		lb.text = ", ".join(pset.keys().filter(func(k): return not String(k).begins_with("_")).map(func(k): return "%s" % [str(pset[k])]))
		lb.pixel_size = 0.0012
		lb.position = Vector3(float(i) * spacing, 0.08, 0.35)
		lb.modulate = Color(0.9, 0.9, 0.9)
		w3.add_child(lb)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.82, 0.6)
	lamp.light_energy = 2.2
	lamp.omni_range = width + 4.0
	lamp.position = Vector3(width * 0.5 - spacing * 0.5, 2.3, 1.4)
	lamp.shadow_enabled = true
	w3.add_child(lamp)
	var torch := SpotLight3D.new()
	torch.light_color = Color(0.85, 0.9, 1.0)
	torch.light_energy = 5.0
	torch.spot_range = 6.0
	torch.spot_angle = 30.0
	torch.shadow_enabled = true
	var cam := Camera3D.new()
	cam.fov = 42.0
	cam.position = Vector3(width * 0.5 - spacing * 0.5, cam_h, maxf(width * 1.05, 1.8))
	w3.add_child(cam)
	cam.look_at(Vector3(width * 0.5 - spacing * 0.5, 0.95, 0), Vector3.UP)
	cam.current = true
	torch.position = cam.position + Vector3(0.3, -0.2, 0)
	torch.spot_angle = 45.0
	w3.add_child(torch)
	torch.look_at(Vector3(width * 0.5 - spacing * 0.5, 0.9, 0), Vector3.UP)
	for k in wait_frames:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out_path)
	print("KIND-SHEET ", out_path)
	quit()
