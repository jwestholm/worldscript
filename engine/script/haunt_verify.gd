extends Node
## Verifiering av händelsebanken: för varje händelse ställs kameran där den kan ske (nära ett mål, med fri
## sikt, eller i en korridor/ute), händelsen avfyras och fyra bilder sparas under förloppet. En rapport
## (rapport.txt) säger om den gick att avfyra, hur många steg som kördes och vilka ljud som spelades.
## Körs med --haunt-verify <katalog> [--haunt-only <id,id>]. Fönster krävs (bilderna), ljud spelas på Dummy.

var main: Node
var haunt: Node
var ctx: Object
var dir := ""
var report: PackedStringArray = []
var _aborted_seen := {}


func run(main_node: Node, haunt_dir: Node, world_ctx: Object, out_dir: String, only: Array) -> void:
	main = main_node
	haunt = haunt_dir
	ctx = world_ctx
	dir = out_dir
	DirAccess.make_dir_recursive_absolute(dir)
	haunt.auto = false
	main.set("react_free", true)
	# rädslan växer av 99 händelser i rad och mörkar bilderna: av under kontrollen
	var dr: Variant = main.get("dread")
	if dr != null and is_instance_valid(dr):
		(dr as Node).set("enabled", false)
	var pt: Variant = main.get("painter")
	while pt != null and pt.pending() > 0:
		await get_tree().process_frame
	var cam: Camera3D = get_viewport().get_camera_3d()
	var stages := _stages()
	for h in haunt.haunts:
		var id: String = h["id"]
		if not only.is_empty() and not (id in only or id.trim_prefix("haunt.") in only):
			continue
		var pose := _stage_for(h, stages)
		if pose.is_empty():
			report.append("%-34s INGEN PLATS" % id)
			continue
		cam.global_position = pose[0]
		cam.look_at(pose[1], Vector3.UP)
		main.set("yaw", cam.rotation.y)
		main.set("pitch", cam.rotation.x)
		# fri gång håller egen fothöjd: sätt den, annars faller kameran mot den gamla nivån
		main.set("eye_y", (pose[0] as Vector3).y)
		main.set("feet_y", (pose[0] as Vector3).y - 1.65)
		for i in 8:
			await get_tree().process_frame
		var log0: int = (main.audio.played_log as Array).size()
		haunt.force_target = pose[3] if pose.size() > 3 else {}
		var tnode: Variant = (haunt.force_target as Dictionary).get("node")
		if tnode != null and is_instance_valid(tnode) and "busy" in tnode:
			tnode.set("busy", false) # varje händelse prövas för sig
		var ok: bool = haunt.fire(id)
		haunt.force_target = {}
		var steps: Array = h.get("steps", [])
		var t_end := 0.0
		var key_t: Array = []
		for st in steps:
			t_end = maxf(t_end, float(st.get("t", 0.0)) + float(st.get("s", 0.0)) * 0.5)
			if st.get("do", "") in ["figure", "effect", "door", "torch", "strike", "shadow_pass", "ceiling_prints", "handle", "door_fingers", "eyes", "ball"]:
				var lag := 0.6 if st.get("do", "") == "effect" else (float(st.get("s", 1.0)) * 0.5 if st.get("do", "") == "shadow_pass" else (3.5 if st.get("do", "") == "ceiling_prints" else (float(st.get("down_s", 0.5)) + 0.25 if st.get("do", "") == "handle" else 0.35)))
				if st.get("do", "") == "door_fingers":
					lag = float(st.get("out_s", 1.8)) + 0.5
				elif st.get("do", "") == "eyes":
					lag = 0.8 # kroppen bakom ögonen har tonat in
				elif st.get("do", "") == "ball":
					lag = 2.2 # studsarna är över, den rullar
				key_t.append(float(st.get("t", 0.0)) + lag)
		# bilder: strax efter start, strax efter de synliga stegen, och efteråt
		var times := [0.25]
		for kt in key_t:
			if times.size() < 3 and float(kt) - float(times[-1]) > 0.2:
				times.append(kt)
		while times.size() < 3:
			times.append(float(times[-1]) + maxf(0.5, t_end * 0.35))
		times.append(maxf(t_end + 1.0, float(times[-1]) + 0.6))
		var t := 0.0
		var figs := 0
		for k in times.size():
			while t < float(times[k]):
				await get_tree().process_frame
				t += get_process_delta_time()
				figs = maxi(figs, (haunt.get("_figures") as Array).size())
			var img := get_viewport().get_texture().get_image()
			img.resize(480, 360)
			img.save_png(dir.path_join("%s_%d.png" % [id.trim_prefix("haunt."), k]))
		var done := 0
		for a in haunt.get("_active"):
			if a["h"]["id"] == id:
				done = int(a["done"])
		var sounds := {}
		var pl: Array = main.audio.played_log
		for si in range(mini(log0, pl.size()), pl.size()):
			sounds[String(pl[si]).get_file()] = true
		var ab0: int = (haunt.get("aborted_count") as Dictionary).get(id, 0)
		if ab0 > _aborted_seen.get(id, 0):
			ok = false
		_aborted_seen[id] = ab0
		report.append("%-34s %s steg=%d/%d figurer=%d ljud=%s plats=%s" % [id, "OK " if ok else ("AVBRÖTS" if ab0 > 0 else "AVFYRADES INTE"), done if done > 0 else (steps.size() if ok else 0), steps.size(), figs, ",".join(sounds.keys()), pose[2]])
		# städa: inga kvarvarande figurer eller pågående steg mellan händelserna
		for f in haunt.get("_figures"):
			if is_instance_valid(f["node"]):
				(f["node"] as Node).queue_free()
		(haunt.get("_figures") as Array).clear()
		for i2 in 20:
			await get_tree().process_frame
	var fa := FileAccess.open(dir.path_join("rapport.txt"), FileAccess.WRITE)
	fa.store_string("\n".join(report) + "\n")
	fa.close()
	print("HAUNT-VERIFY %d händelser -> %s" % [report.size(), dir])
	get_tree().quit()


## Platser utan mål: en korridor (inne) och framsidan (ute), med blicken längs rummet.
func _stages() -> Dictionary:
	var out := {}
	var best_c: Dictionary = {}
	for r in ctx.structure.rooms:
		if r.get("type", "") == "corridor" and (best_c.is_empty() or (r["rect"] as Rect2).get_area() > (best_c["rect"] as Rect2).get_area()):
			best_c = r
	if not best_c.is_empty():
		var rc: Rect2 = best_c["rect"]
		var lx := rc.size.x >= rc.size.y
		var a := rc.position + rc.size * (Vector2(0.15, 0.5) if lx else Vector2(0.5, 0.15))
		var b := rc.position + rc.size * (Vector2(0.95, 0.5) if lx else Vector2(0.5, 0.95))
		var y := float(best_c["y"]) + 1.65
		out["indoor"] = [Vector3(a.x, y, a.y), Vector3(b.x, y - 0.1, b.y), String(best_c["id"])]
	for b2 in ctx.structure.buildings.values():
		for d in b2.get("doors", []):
			if d.get("ext", false):
				var at: Vector2 = d["at"]
				var n := Vector2(0, 1) if d.get("horizontal", true) else Vector2(1, 0)
				var c: Vector2 = (b2.get("rect", Rect2(at, Vector2.ONE)) as Rect2).get_center() if b2.has("rect") else at - n
				if (at - c).dot(n) < 0.0:
					n = -n
				var o := at + n * 14.0
				var gy: float = ctx.height(o.x, o.y)
				out["outdoor"] = [Vector3(o.x, gy + 1.65, o.y), Vector3(at.x, gy + 1.8, at.y) - Vector3(n.x, 0, n.y) * 4.0, "ute"]
				break
	return out


## Var kameran ska stå för händelsen: [öga, blickpunkt, beskrivning] eller [].
func _stage_for(h: Dictionary, stages: Dictionary) -> Array:
	var wh: String = h.get("where", "any")
	var base: Array = stages.get("outdoor" if wh == "outdoor" else "indoor", [])
	# bara på vissa våningar (källaren): ställ dig i den längsta korridoren eller det största rummet där
	var fls: Array = h.get("floors", [])
	if not fls.is_empty():
		var bestr: Dictionary = {}
		for r in ctx.structure.rooms:
			if String(r.get("floor", "")) in fls:
				var sc := (r["rect"] as Rect2).get_area() * (3.0 if r.get("type", "") == "corridor" else 1.0)
				if bestr.is_empty() or sc > float(bestr["_sc"]):
					bestr = r.duplicate()
					bestr["_sc"] = sc
		if not bestr.is_empty():
			var rc: Rect2 = bestr["rect"]
			var lx := rc.size.x >= rc.size.y
			var a := rc.position + rc.size * (Vector2(0.1, 0.5) if lx else Vector2(0.5, 0.1))
			var b := rc.position + rc.size * (Vector2(0.95, 0.5) if lx else Vector2(0.5, 0.95))
			var y := float(bestr["y"]) + 1.65
			base = [Vector3(a.x, y, a.y), Vector3(b.x, y - 0.1, b.y), String(bestr["id"])]
	for st in h.get("steps", []):
		if bool(st.get("mirror_only", false)) or (st.get("do", "") == "effect" and String(st.get("name", "")).begins_with("mirror")):
			var sp := _stage_reflector(h)
			if not sp.is_empty():
				return sp
		if st.get("path", "") == "corner":
			return _stage_doorway()
		if st.get("do", "") == "shadow_pass":
			return _stage_wall()
		if st.get("do", "") == "chain":
			return base # en rad lampor längs en korridor: stå i den längsta och titta längs den
		if st.get("path", "") == "door_ext":
			return stages.get("outdoor", [])
	if not h.has("target"):
		var rt: Array = h.get("room_types", [])
		if not rt.is_empty():
			for r in ctx.structure.rooms:
				if r.get("type", "") in rt:
					var rc: Rect2 = r["rect"]
					var y := float(r["y"]) + 1.65
					var e := rc.position + rc.size * Vector2(0.25, 0.3)
					var l := rc.position + rc.size * Vector2(0.8, 0.75)
					return [Vector3(e.x, y, e.y), Vector3(l.x, y - 0.3, l.y), String(r["id"])]
		return base
	var tdef: Dictionary = h["target"]
	if tdef.has("room"):
		return base
	var feet: Vector3 = (base[0] as Vector3) - Vector3(0, 1.65, 0) if not base.is_empty() else Vector3.ZERO
	var list: Array = haunt.target_list(h, feet)
	# --haunt-room <id>: pröva bara mål i det rummet (för att granska en viss plats)
	var ua := OS.get_cmdline_user_args()
	var hr := ua.find("--haunt-room")
	if hr >= 0 and hr + 1 < ua.size():
		var only_room := ua[hr + 1]
		list = list.filter(func(t): return String(ctx.structure.room_at((t["pos"] as Vector3).x, (t["pos"] as Vector3).z, (t["pos"] as Vector3).y - 0.8).get("id", "")).get_file() == only_room)
	if list.is_empty():
		return []
	var dist: Array = h.get("distance", [1.5, 12.0])
	var want := clampf(lerpf(float(dist[0]), float(dist[1]), 0.25), 2.2, 6.0)
	var view: Variant = h.get("in_view", null)
	# försök målen i tur och ordning (spridda över banken), hitta en fri plats med sikt
	var n := list.size()
	var start := absi(hash(String(h["id"]))) % n
	for k in mini(n, 12):
		var tg: Dictionary = list[(start + k * 7) % n]
		var p: Vector3 = tg["pos"]
		var floor_y: float = ctx.structure.ground(p.x, p.z, p.y - 0.6, NAN)
		if tg.has("stair"):
			floor_y = float(tg["stair"]["y1"])
		if tg.has("door"):
			floor_y = float(ctx.structure.doors[tg["door"]]["y0"])
		if tg.has("stair") and (tg["stair"].get("lanes", []) as Array).size() >= 2:
			# vid trappans överkant, med blicken ner längs loppet (där gestalten springer)
			var lb: Dictionary = tg["stair"]["lanes"][-1]
			var lr: Rect2 = lb["rect"]
			var top := Vector2(p.x, p.z)
			var dn := (lr.get_center() - top).normalized()
			for back in [1.4, 1.0, 1.8, 0.7]:
				var q2: Vector2 = top - dn * float(back)
				var fy2: float = ctx.structure.ground(q2.x, q2.y, floor_y + 0.3, NAN)
				if is_nan(fy2) or absf(fy2 - floor_y) > 0.4 or not ctx.structure.nav_free(q2, fy2, 0.25):
					continue
				var eye2 := Vector3(q2.x, fy2 + 1.65, q2.y)
				var low := Vector3(lr.get_center().x, float(tg["stair"]["mid"]) + 0.6, lr.get_center().y)
				return [eye2, low, "%s trappkrön %.1f m" % [String(ctx.structure.room_at(q2.x, q2.y, fy2 + 0.9).get("id", "")).get_file(), float(back)], tg]
		if tg.has("locked"):
			# framför den låsta dörren, med blicken i titthålet
			var nv: Vector2 = tg["locked"]["n"]
			var sq := Vector2(p.x, p.z) + nv * 0.75
			return [Vector3(sq.x, float(tg["locked"]["y"]) + 1.65, sq.y), p, "låst dörr " + String(tg["locked"]["id"]).get_file(), tg]
		var troom: Dictionary = ctx.structure.room_at(p.x, p.z, floor_y + 0.9)
		var tries: Array = []
		for pass_k in 2:
			for rr in [want, want * 0.75, want * 1.3, 2.0, 1.5]:
				tries.append([pass_k, rr])
		for tr in tries:
			var pass_i: int = tr[0]
			var ring: float = tr[1]
			for a in 16:
				var ang := TAU * a / 16.0
				var q := Vector2(p.x, p.z) + Vector2(cos(ang), sin(ang)) * float(ring)
				var fy: float = ctx.structure.ground(q.x, q.y, floor_y + 0.3, NAN)
				if absf(fy - floor_y) > 0.4 or not ctx.structure.nav_free(q, fy, 0.3):
					continue
				var qroom: Dictionary = ctx.structure.room_at(q.x, q.y, fy + 0.9)
				if qroom.is_empty() and wh == "indoor":
					continue
				if pass_i == 0 and not troom.is_empty() and qroom.get("id", "") != troom["id"]:
					continue
				var eye := Vector3(q.x, fy + 1.65, q.y)
				if ctx.structure.blocked_line(q, Vector2(p.x, p.z), (eye.y + p.y) * 0.5, 0.3):
					continue
				var look := p if view == null or bool(view) else eye + (eye - p)
				return [eye, look, "%s %.1f m" % [String(ctx.structure.room_at(q.x, q.y, fy + 0.9).get("id", "ute")).get_file(), float(ring)], tg]
	return []


## I en korridor, framför en öppen dörr, med blicken in i rummet (för "titta in"-händelser).
## Ett litet rum (3-6 m långt) med blicken mot bortre väggen, ungefär 2,5 m bort: för det som syns på en vägg.
func _stage_wall() -> Array:
	for r in ctx.structure.rooms:
		var rc: Rect2 = r["rect"]
		var lx := rc.size.x >= rc.size.y
		var ln := maxf(rc.size.x, rc.size.y)
		if ln < 3.0 or ln > 6.0 or minf(rc.size.x, rc.size.y) < 2.5:
			continue
		var y := float(r["y"]) + 1.65
		var a := rc.position + rc.size * 0.5 - (Vector2(1.25, 0) if lx else Vector2(0, 1.25))
		# snett mot bortre väggen, förbi en dörr mitt på den
		var b := rc.position + rc.size * (Vector2(1.0, 0.2) if lx else Vector2(0.2, 1.0))
		return [Vector3(a.x, y, a.y), Vector3(b.x, y - 0.35, b.y), String(r["id"])]
	return []


func _stage_doorway() -> Array:
	for d in ctx.structure.doors:
		if d["fixed"] or float(d["theta"]) < 1.2:
			continue
		var h: Vector2 = d["hinge"]
		var u: Vector2 = d["u"]
		var mid: Vector2 = h + u * float(d["w"]) * 0.5
		var nrm := Vector2(-u.y, u.x)
		for sgn in [1.0, -1.0]:
			var stand: Vector2 = mid + nrm * 0.9 * sgn
			var inside: Vector2 = mid - nrm * 2.0 * sgn
			var rs: Dictionary = ctx.structure.room_at(stand.x, stand.y, float(d["y0"]) + 0.9)
			var ri: Dictionary = ctx.structure.room_at(inside.x, inside.y, float(d["y0"]) + 0.9)
			if not rs.is_empty() and rs.get("type", "") == "corridor" and not ri.is_empty() and ri.get("type", "") == "cell":
				var y := float(d["y0"]) + 1.65
				return [Vector3(stand.x, y, stand.y), Vector3(inside.x, y - 0.2, inside.y), "dörr till " + String(ri["id"]).get_file()]
	return []


## Framför en spegel (eller ett fönster, för fönsterhändelser) som syns: 1,3 m ut, blicken på ytan.
func _stage_reflector(h: Dictionary) -> Array:
	var refl: Variant = main.get("reflections")
	if refl == null:
		return []
	var want_glass := (h.get("target", {}) as Dictionary).has("window")
	var tl: Array = haunt.target_list(h, Vector3.ZERO)
	var ua := OS.get_cmdline_user_args()
	var hr := ua.find("--haunt-room")
	var only_room := ua[hr + 1] if hr >= 0 and hr + 1 < ua.size() else ""
	for s in refl.surfaces:
		var mi: MeshInstance3D = s
		var r: Dictionary = mi.get_meta("reflector")
		if bool(r["two_sided"]) != want_glass:
			continue
		var xf := mi.global_transform
		var c: Vector3 = xf * (r["c"] as Vector3)
		var n: Vector3 = (xf.basis * (r["n"] as Vector3)).normalized()
		if want_glass:
			n = -n # fönster: stå inne i rummet (glasets normal pekar ut)
		var st2 := Vector2(c.x + n.x * 1.3, c.z + n.z * 1.3)
		var room: Dictionary = ctx.structure.room_at(st2.x, st2.y, c.y - 0.6)
		if room.is_empty():
			continue
		if only_room != "" and String(room["id"]).get_file() != only_room:
			continue
		var fy := float(room["y"])
		if not ctx.structure.nav_free(st2, fy, 0.25) or ctx.structure.blocked_line(Vector2(c.x + n.x * 0.15, c.z + n.z * 0.15), st2, fy + 1.4, 0.05):
			continue
		# målet som hör till ytan
		var tg: Dictionary = {}
		for t in tl:
			var nd: Variant = t.get("node")
			if nd != null and is_instance_valid(nd) and (nd as Node).is_ancestor_of(mi):
				tg = t
			elif t.has("window") and Vector2((t["window"]["c"] as Vector2)).distance_to(Vector2(c.x, c.z)) < 0.8:
				tg = t
		if tg.is_empty() and not tl.is_empty() and not want_glass:
			continue
		var eye := Vector3(st2.x, fy + 1.65, st2.y)
		return [eye, c, "spegel i " + String(room["id"]).get_file(), tg]
	return []
