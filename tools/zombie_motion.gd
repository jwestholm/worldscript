extends SceneTree
## Zombiens rörelser mätta: en zombie går igenom en bestämd följd (står, går, vänder, vrålar, rusar, tas av träffar,
## griper, snubblar, kryper), med fast bildtakt, och varje leds läge (relativt kroppen) skrivs per bild. Ut: ryck per
## led och del av följden (accelerationens topp och 95:e percentil, antal "knyck": bilder där leden accelererar mer än
## KNYCK), och med [bilder a-b] en bildremsa från sidan och framifrån.
##   godot4 --audio-driver Dummy --fixed-fps 60 --path . --script res://tools/zombie_motion.gd -- <ut-prefix> [följd] [a-b[/n]] [roll] [side|front|oblique|face (spelarens blick i greppet)]
## följd: steg skilda med ";", varje steg "namn sekunder [fart]":
##   idle | shamble | crawl | lie | crouch | grab | feed (set_anim), rage <0-1>, roar, stagger, turn <grader> <s>,
##   look on | look off (blicken mot en kamera som går förbi), pass (kameran går förbi bakom den),
##   die [back|front] (skjuten: ragdollen; lägg en idle efter så syns fallet)
## Standardföljden prövar det spelet gör. Per steg: "fot" = den lägre fotens fart längs golvet (median/p90) och
## rotens; i loppet är båda fötterna ofta i luften: miljövariabeln ZM_FEET=1 skriver fotlederna bild för bild
## ("FEET t steg rot_z l_y l_z r_y r_z l_x r_x") för en noggrannare koll av när foten står i marken.
## Fast bildtakt (--fixed-fps 60): delta är alltid 1/60 s, så två körningar ger samma siffror.

const Style = preload("res://engine/presentation/style.gd")
const DEFAULT := "idle 1.5;look on;idle 1.0;roar;idle 1.4;shamble 2.5 0.7;turn 70 0.8;shamble 1.5 0.7;stagger;shamble 1.2 0.7;" \
	+ "rage 1;shamble 2.0 2.6;grab 1.2;shamble 1.0 2.6;lie 1.2;crouch 0.6;shamble 1.5 2.6;rage 0;pass;shamble 2.0 0.7;" \
	+ "crawl 3.0 0.4;stagger;crawl 1.0 0.4;idle 1.5"
const JOINTS := ["head", "chest", "pelvis", "l_hand", "r_hand", "l_ankle", "r_ankle"]
const KNYCK := 60.0 # m/s²: en led som accelererar så här mycket på en bild (1/60 s) ser ut att rycka


func _init() -> void:
	_run.call_deferred()


func _box(parent: Node3D, size: Vector3, at: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	mi.material_override = m
	mi.position = at
	parent.add_child(mi)


func _run() -> void:
	var ua := OS.get_cmdline_user_args()
	var out: String = ua[0] if ua.size() > 0 else "user://zombie_motion"
	var seq: String = ua[1] if ua.size() > 1 and ua[1] != "" else DEFAULT
	var win := Vector2(-1.0, -1.0)
	var every := 1 # a-b/n: var n:e bild
	if ua.size() > 2 and "-" in ua[2]:
		var wa := ua[2].get_slice("/", 0)
		win = Vector2(float(wa.get_slice("-", 0)), float(wa.get_slice("-", 1)))
		if "/" in ua[2]:
			every = maxi(1, int(ua[2].get_slice("/", 1)))
	var role: String = ua[3] if ua.size() > 3 else "larare"
	var view: String = ua[4] if ua.size() > 4 else "side"
	var style: RefCounted = Style.make({"environment": "environment.boreal", "season": "season.late_autumn", "time_of_day": "day"}, "High", 1)
	var w3 := Node3D.new()
	root.add_child(w3)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.05, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.45, 0.45, 0.47)
	w3.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	w3.add_child(sun)
	_box(w3, Vector3(60, 0.1, 60), Vector3(0, -0.05, 0), Color(0.35, 0.34, 0.32))
	var floor_body := StaticBody3D.new() # golvet för ragdollen (die)
	var fcs := CollisionShape3D.new()
	var fbs := BoxShape3D.new()
	fbs.size = Vector3(60, 0.1, 60)
	fcs.shape = fbs
	floor_body.add_child(fcs)
	floor_body.position = Vector3(0, -0.05, 0)
	w3.add_child(floor_body)
	for i: int in 30: # linjer på golvet: fötter som glider syns mot dem
		_box(w3, Vector3(60, 0.012, 0.03), Vector3(0, 0.006, -29.0 + i * 2.0), Color(0.2, 0.2, 0.2))
	var kind: Object = load("res://content/kinds/zombie/kind.gd").new()
	var kp := {"role": role}
	if ":" in role:
		kp = {"role": role.get_slice(":", 0), "outfit_mesh": role.get_slice(":", 1)}
	var rig: Node3D = kind.call("node", {"id": "motion/%s" % role}, kp, style, null)
	rig.set("lod", false) # mätningen vill ha varje bildruta, hur långt bort kameran än står
	w3.add_child(rig)
	var cam := Camera3D.new()
	cam.fov = 45
	w3.add_child(cam)
	cam.current = true
	var eye := Node3D.new() # det zombien tittar på (spelaren)
	w3.add_child(eye)
	# följden -> steg med start och slut
	var steps: Array = []
	var tt := 0.0
	for s: String in seq.split(";", false):
		var p := s.strip_edges().split(" ", false)
		var nm := String(p[0])
		var dur := float(p[1]) if p.size() > 1 and nm in ["idle", "shamble", "crawl", "lie", "crouch", "grab", "feed", "turn"] else 0.0
		if nm == "turn":
			dur = float(p[2]) if p.size() > 2 else 1.0
		steps.append({"nm": nm, "a": tt, "b": tt + dur, "p": p, "label": s.strip_edges()})
		tt += dur
	var total := tt
	var dt := 1.0 / 60.0
	var t := 0.0
	var si := -1
	var yaw := 0.0
	var yaw_to := 0.0
	var turn_w := 0.0
	var v := 0.0
	var pos := Vector3.ZERO
	var look := false
	var pass_t := -1.0
	var rows: Array = [] # [t, steg, root(Vector3), {led: Vector3 relativt roten}]
	var focus := Vector3(0, 0.9, 0) # kameran tittar på bäckenet (i döden ligger kroppen inte vid roten)
	var shots: Array = [[], []]
	while t < total:
		# nästa steg?
		while si + 1 < steps.size() and float(steps[si + 1]["a"]) <= t + 1e-6:
			si += 1
			var st: Dictionary = steps[si]
			var p: PackedStringArray = st["p"]
			match String(st["nm"]):
				"idle", "crawl", "lie", "crouch", "grab", "feed":
					v = float(p[2]) if p.size() > 2 else 0.0
					rig.call("set_anim", String(st["nm"]), v * 1.6)
				"shamble":
					v = float(p[2]) if p.size() > 2 else 0.7
					rig.call("set_anim", "shamble", v * 1.6)
				"rage":
					rig.set("rage", float(p[1]) if p.size() > 1 else 1.0)
				"roar":
					rig.call("roar")
				"stagger":
					rig.call("stagger")
				"die":
					# skjuten framifrån (faller bakåt) eller bakifrån ("die front": faller framåt)
					var back := p.size() < 2 or p[1] != "front"
					rig.call("die", back, false, Basis(Vector3.UP, yaw) * Vector3(0, 0, -2.0 if back else 2.0))
					v = 0.0
				"turn":
					yaw_to = yaw + deg_to_rad(float(p[1]) if p.size() > 1 else 90.0)
					turn_w = absf(yaw_to - yaw) / maxf(0.05, float(st["b"]) - float(st["a"]))
				"look":
					look = p.size() < 2 or p[1] == "on"
				"pass":
					pass_t = 0.0
					look = true
		# roten som spelet flyttar den: framåt i farten, vrids som spelets _turn (jämn vridfart)
		yaw = move_toward(yaw, yaw_to, turn_w * dt) if turn_w > 0.0 else yaw
		var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
		var gs := float(rig.call("gait_speed")) if rig.has_method("gait_speed") else 1.0
		pos += fwd * v * gs * dt
		rig.position = pos
		rig.rotation.y = yaw
		# spelaren: 5 m framför; "pass": går förbi från vänster framför till höger bakom på 2 s
		var ep := pos + fwd * 5.0 + Vector3(0, 1.6, 0)
		if pass_t >= 0.0:
			pass_t += dt
			var a := lerpf(-1.2, 3.6, clampf(pass_t / 2.0, 0.0, 1.0)) # vinkel runt zombien (0 = rakt fram)
			ep = pos + Vector3(sin(yaw + a), 0.0, cos(yaw + a)) * 2.5 + Vector3(0, 1.6, 0)
		eye.position = ep
		rig.set("look_target", ep if look else null)
		var grab_now := win.x >= 0.0 and t + dt >= win.x and t + dt <= win.y and (rows.size() + 1) % every == 0
		if grab_now:
			# kameran före bildrutan (bilden som läses efter den är den som ritades med kameran här)
			var off: Vector3 = {"side": Vector3(2.6, 0.1, 0.2), "front": Vector3(0.5, 0.2, 2.6), "oblique": Vector3(1.6, 0.9, 1.9),
				"face": Vector3(0.0, 0.85, 1.15)}.get(view, Vector3(2.6, 0.1, 0.2))
			cam.global_position = focus + Basis(Vector3.UP, yaw) * off
			cam.look_at(focus + (Vector3(0, 0.6, 0) if view == "face" else Vector3.ZERO), Vector3.UP)
		await process_frame
		t += dt
		var jd: Dictionary = rig.get("j")
		var rel := {}
		var inv := rig.global_transform.affine_inverse()
		for n: String in JOINTS:
			if jd.has(n):
				rel[n] = inv * (jd[n] as Node3D).global_position
		rows.append([t, si, rig.global_position, rel, rig.global_transform])
		if OS.has_environment("ZM_FEET") and jd.has("l_ankle"):
			var la: Vector3 = (jd["l_ankle"] as Node3D).global_position
			var ra: Vector3 = (jd["r_ankle"] as Node3D).global_position
			print("FEET %.4f %d %.4f %.4f %.4f %.4f %.4f %.4f %.4f" % [t, si, rig.global_position.z, la.y, la.z, ra.y, ra.z, la.x, ra.x])
		if jd.has("pelvis"):
			var pg: Vector3 = (jd["pelvis"] as Node3D).global_position
			focus = Vector3(pg.x, clampf(pg.y, 0.45, 0.9), pg.z)
		if grab_now:
			shots[0].append(root.get_viewport().get_texture().get_image())
	# ryck per steg och led
	var f := FileAccess.open(out + ".txt", FileAccess.WRITE)
	var worst := []
	for s_i: int in steps.size():
		var st: Dictionary = steps[s_i]
		var line := "%-22s" % String(st["label"]).left(22)
		var any := false
		for n: String in JOINTS + ["root"]:
			var acc: Array = []
			for i: int in range(12, rows.size()): # (de första bilderna: riggen byggs, inte rörelse)
				if int(rows[i][1]) != s_i and int(rows[i - 1][1]) != s_i:
					continue
				var p0: Vector3 = _jp(rows[i - 2], n)
				var p1: Vector3 = _jp(rows[i - 1], n)
				var p2: Vector3 = _jp(rows[i], n)
				var a := ((p2 - p1) - (p1 - p0)).length() / (dt * dt)
				acc.append(a)
				worst.append([a, float(rows[i][0]), n, String(st["label"])])
			if acc.is_empty():
				continue
			any = true
			acc.sort()
			var knyck := 0
			for a: float in acc:
				if a > KNYCK:
					knyck += 1
			line += "  %s %.0f/%.0f%s" % [n.replace("_", ""), acc[int(acc.size() * 0.95)], acc[-1], ("!%d" % knyck) if knyck > 0 else ""]
		# fötterna: den lägre fotens fart längs golvet (glider den, eller står den där den satts ned?), och roten
		var sk: Array = []
		var rv: Array = []
		for i: int in range(12, rows.size()):
			if int(rows[i][1]) != s_i or int(rows[i - 1][1]) != s_i or not (rows[i][3] as Dictionary).has("l_ankle"):
				continue
			var low := "l_ankle" if ((rows[i][3] as Dictionary)["l_ankle"] as Vector3).y < ((rows[i][3] as Dictionary)["r_ankle"] as Vector3).y else "r_ankle"
			var w1: Vector3 = (rows[i][4] as Transform3D) * ((rows[i][3] as Dictionary)[low] as Vector3)
			var w0: Vector3 = (rows[i - 1][4] as Transform3D) * ((rows[i - 1][3] as Dictionary)[low] as Vector3)
			sk.append(Vector2(w1.x - w0.x, w1.z - w0.z).length() / dt)
			rv.append(Vector2((rows[i][2] as Vector3).x - (rows[i - 1][2] as Vector3).x, (rows[i][2] as Vector3).z - (rows[i - 1][2] as Vector3).z).length() / dt)
		if sk.size() > 4:
			sk.sort()
			rv.sort()
			line += "  fot %.2f/%.2f m/s (rot %.2f)" % [sk[sk.size() / 2], sk[int(sk.size() * 0.9)], rv[rv.size() / 2]]
		if any:
			f.store_line(line)
	worst.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	f.store_line("--- värsta (m/s², tid, led, steg) ---")
	for i: int in mini(15, worst.size()):
		f.store_line("%6.0f  %5.2f  %-8s %s" % worst[i])
	var tot := 0
	for wv: Array in worst:
		if float(wv[0]) > KNYCK:
			tot += 1
	f.store_line("KNYCK totalt %d" % tot)
	f.close()
	print("ZOMBIE_MOTION ", out, ".txt knyck ", tot)
	if not shots[0].is_empty():
		var n2: int = shots[0].size()
		var cols := mini(n2, 8)
		var rws := int(ceil(n2 / float(cols)))
		var w := 240
		var h := 300
		for vi: int in 1:
			var sheet := Image.create(w * cols, h * rws, false, Image.FORMAT_RGBA8)
			for i: int in n2:
				var im: Image = shots[vi][i]
				im.convert(Image.FORMAT_RGBA8)
				# mitten av bilden (stående format): zombien
				var cw2 := int(im.get_height() * 0.8)
				im = im.get_region(Rect2i((im.get_width() - cw2) / 2, 0, cw2, im.get_height()))
				im.resize(w, h)
				sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
			sheet.save_png("%s_%s.png" % [out, view])
	quit()


static func _jp(row: Array, n: String) -> Vector3:
	if n == "root":
		return row[2]
	return (row[3] as Dictionary).get(n, Vector3.ZERO)
