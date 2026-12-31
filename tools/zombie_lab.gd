extends SceneTree
## Zombielabbet: en zombie i ett enkelt rum (golv, vägg, en låda att falla mot), filmad från sidan och framifrån.
## Till för att se rörelser och döden (ragdoll) på nära håll, utan att spela fram till rätt ställe.
##   godot4 --audio-driver Dummy --path . --script res://tools/zombie_lab.gd -- <ut.png> [anim] [dö_vid_s] [knuff_x,y,z] [roll | roll:modell] [rage] [vy]
## anim: shamble | idle | crawl | grab | crouch; dö_vid_s < 0: dör aldrig. Bilden: 2 rader (sidan, framifrån) x 8 tider.
## [vy]: near = huvud och bål på nära håll (ansiktet framifrån, snett från sidan).

const Style = preload("res://engine/presentation/style.gd")


func _init() -> void:
	_run.call_deferred()


func _box(parent: Node3D, size: Vector3, at: Vector3, col: Color) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	mi.material_override = m
	sb.add_child(mi)
	sb.position = at
	parent.add_child(sb)


func _run() -> void:
	var ua := OS.get_cmdline_user_args()
	var out_path: String = ua[0] if ua.size() > 0 else "user://zombie_lab.png"
	var anim: String = ua[1] if ua.size() > 1 else "shamble"
	var die_at := float(ua[2]) if ua.size() > 2 else 1.0
	var pv: PackedStringArray = (ua[3] if ua.size() > 3 else "0,0,2").split(",")
	var push := Vector3(float(pv[0]), float(pv[1]), float(pv[2]))
	var role: String = ua[4] if ua.size() > 4 else "larare"
	var rage := float(ua[5]) if ua.size() > 5 else 0.0
	var near := ua.size() > 6 and ua[6] == "near"
	var style: RefCounted = Style.make({"environment": "environment.boreal", "season": "season.late_autumn", "time_of_day": "day"}, "High", 1)
	var w3 := Node3D.new()
	root.add_child(w3)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.05, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.35, 0.35, 0.37)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w3.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.shadow_enabled = true
	w3.add_child(sun)
	_box(w3, Vector3(8, 0.1, 8), Vector3(0, -0.05, 0), Color(0.35, 0.34, 0.32))   # golvet
	_box(w3, Vector3(8, 2.6, 0.2), Vector3(0, 1.3, -1.4), Color(0.6, 0.62, 0.58))  # väggen bakom
	_box(w3, Vector3(0.6, 0.75, 0.6), Vector3(0.9, 0.375, 0.6), Color(0.45, 0.32, 0.2))  # en låda (bord) att falla mot
	var kind: Object = load("res://content/kinds/zombie/kind.gd").new()
	var kp := {"role": role}
	if ":" in role: # roll:modell (en bestämd modell, t.ex. larare:kofta)
		kp = {"role": role.get_slice(":", 0), "outfit_mesh": role.get_slice(":", 1)}
	var rig: Node3D = kind.call("node", {"id": "lab/%s" % role}, kp, style, null)
	w3.add_child(rig)
	rig.call("set_anim", "idle" if anim == "roar" else anim, 1.2 if anim == "shamble" else 0.6)
	rig.set("rage", rage)
	if anim == "roar": # vrålet (har sett en): börjar strax före första bilden
		var rt: SceneTreeTimer = create_timer(0.05)
		rt.timeout.connect(func() -> void: rig.call("roar"))
	var cam := Camera3D.new()
	cam.fov = 50
	w3.add_child(cam)
	cam.current = true
	var views := [[Vector3(3.2, 1.1, 0.2), Vector3(0, 0.8, 0.2)], [Vector3(0.3, 1.3, 3.4), Vector3(0, 0.7, 0)]]
	if near:
		views = [[Vector3(0.05, 1.55, 1.0), Vector3(0, 1.5, 0)], [Vector3(0.7, 1.45, 0.75), Vector3(0, 1.4, 0)]]
	var times: Array = []
	for i: int in 8:
		times.append(maxf(0.0, die_at) - 0.2 + i * 0.35 if die_at >= 0.0 else 0.3 + i * 0.35)
	var shots: Array = [[], []]
	var t0 := Time.get_ticks_msec()
	var t := 0.0
	var died := false
	var ti := 0
	while ti < times.size():
		await process_frame
		t = (Time.get_ticks_msec() - t0) / 1000.0
		if die_at >= 0.0 and t >= die_at and not died:
			died = true
			rig.call("die", true, false, push)
		if t >= float(times[ti]):
			for v: int in 2:
				cam.global_position = views[v][0]
				cam.look_at(views[v][1], Vector3.UP)
				if near:
					# huvudet där det är just nu (zombien lutar sig fram): ansiktet framifrån och snett nedifrån
					var hp: Vector3 = ((rig.get("j") as Dictionary)["head"] as Node3D).global_position + Vector3(0, 0.08, 0)
					var off: Vector3 = [Vector3(0.0, -0.12, 0.62), Vector3(0.45, -0.05, 0.45)][v]
					cam.global_position = hp + off
					cam.look_at(hp, Vector3.UP)
				await process_frame
				await process_frame
				shots[v].append(root.get_viewport().get_texture().get_image())
			ti += 1
	var w := 400
	var h := 300
	var sheet := Image.create(w * 8, h * 2, false, Image.FORMAT_RGBA8)
	for v: int in 2:
		for i: int in shots[v].size():
			var im: Image = shots[v][i]
			im.convert(Image.FORMAT_RGBA8)
			im.resize(w, h)
			sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i(i * w, v * h))
	sheet.save_png(out_path)
	print("ZOMBIE_LAB ", out_path)
	quit()
