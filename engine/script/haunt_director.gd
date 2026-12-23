extends Node
## Händelseregissören: en bank av spökhändelser (katalogtypen "haunt") som slumpas under spelets gång.
## En intensitet vandrar mellan lugn, oro, aktivitet och storm, så ibland händer inget och ibland mycket.
## En händelse har krav (inne/ute, mål i närheten: en kran, en spegel, en dörr, ett fönster, en trappa ...,
## i synfältet eller bakom) och en tidslinje av steg. Stegen är motorns vokabulär:
##   sound {sound, at: target|behind|near|far_room|above|below|outside|player, db}
##   effect {name}            målnodens haunt(name, env) (kranen rinner, lampan gungar, boken faller ...)
##   door {vel}               knuffar måldörren (positivt öppnar, negativt stänger)
##   torch {mode: flicker|off, s}
##   figure {path: window|cross|stairs_down|stand|outside_run, s}
##   react {s}                kameran (på tur) vänder sig snabbt mot händelsen och söker av med lampan
## Inga händelser är skrivna i motorn: allt står i content/haunts/*.json.

const Catalog = preload("res://engine/core/catalog.gd")

var enabled := true
var ctx: Object = null
var audio: Object = null
var player: Object = null # main: react_to(pos, s), torch_event(mode, s), eye_height()
var world_root: Node3D = null
var haunts: Array = []
var targets := {} # effektnamn -> Array[Node3D]
var tension := 0.0
var mode := "lugnt"
var hlog := "--haunt-log" in OS.get_cmdline_user_args()
var storm := "--haunt-storm" in OS.get_cmdline_user_args() # test: alltid storm
var last := ""
var fired_count := {}
var _cool := {}
var _mode_left := 0.0
var _target_tension := 0.0
var _active: Array = [] # {"h", "t", "steps_done", "pos", "target"}
var _figures: Array = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _since := 0.0
var _figure_script: Script = null
var _forcing := false

const MODES := {
	"lugnt": [0.0, 0.15, 50.0, 120.0],
	"oroligt": [0.25, 0.45, 40.0, 90.0],
	"aktivt": [0.55, 0.8, 30.0, 70.0],
	"storm": [0.9, 1.0, 20.0, 40.0],
}


func setup(world_ctx: Object, root: Node3D, audio_dir: Object, main: Object, ids: Array, seed_value: int) -> void:
	ctx = world_ctx
	world_root = root
	audio = audio_dir
	player = main
	_rng.seed = seed_value
	haunts.clear()
	targets.clear()
	_active.clear()
	for f in _figures:
		(f["node"] as Node).queue_free()
	_figures.clear()
	var cat: Object = Catalog.shared()
	var all: Array = cat.of_type("haunt")
	for h in all:
		if ids.is_empty() or _matches(h, ids):
			haunts.append(h)
	_collect(root, cat)
	if audio and audio.has_method("require"):
		var sids := {}
		for hh in haunts:
			for st in hh.get("steps", []):
				if st.has("sound"):
					sids[st["sound"]] = true
		# föremålens effekter: skriptets konstant SOUNDS (motorn känner inte till innehållets skript)
		for lst in targets.values():
			for nd in lst:
				var scr: Script = (nd as Object).get_script()
				if scr:
					for sx in scr.get_script_constant_map().get("SOUNDS", []):
						sids[sx] = true
				break
		audio.require(sids.keys())
	_figure_script = load("res://content/kinds/shadow_figure/figure.gd") if ResourceLoader.exists("res://content/kinds/shadow_figure/figure.gd") else null
	mode = "lugnt"
	_mode_left = _rng.randf_range(25.0, 45.0)
	_target_tension = 0.05
	if hlog:
		var counts := {}
		for k in targets:
			counts[k] = (targets[k] as Array).size()
		print("HAUNT %d händelser, mål %s" % [haunts.size(), counts])


## ids: katalog-id eller taggar ("tag:asylum") som väljer händelser ur banken.
static func _matches(h: Dictionary, ids: Array) -> bool:
	for i in ids:
		var s := String(i)
		if s.begins_with("tag:") and s.substr(4) in h.get("tags", []):
			return true
		if s == h["id"] or "haunt." + s == h["id"]:
			return true
	return false


func _collect(n: Node, cat: Object) -> void:
	for c in n.get_children():
		if c.has_meta("entity") and c.has_method("haunt"):
			var e: Dictionary = c.get_meta("entity")
			var m: Dictionary = cat.get_entry(cat.resolve(e["kind"], "kind"))
			c.set_meta("haunt_manifest", m)
			for eff in m.get("haunt", []):
				if not targets.has(eff):
					targets[eff] = []
				targets[eff].append(c)
		if c.get_child_count() > 0 and not c.has_meta("entity"):
			_collect(c, cat)


func _process(delta: float) -> void:
	if ctx == null or haunts.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# pågående händelser och figurer spelas klart även när slumpen är avstängd (bilder, --haunt-fire)
	_run_active(delta, cam)
	_move_figures(delta, cam)
	if not enabled:
		return
	_t += delta
	_since += delta
	_update_tension(delta)
	# hur ofta: nästan aldrig i lugnet, tätt i stormen
	var per_min := 0.25 + 7.0 * tension * tension
	if _t > (2.0 if storm else 15.0) and _rng.randf() < per_min / 60.0 * delta and _since > 4.0:
		_try_fire(cam)


func _update_tension(delta: float) -> void:
	_mode_left -= delta
	if storm:
		mode = "storm"
		_target_tension = 1.0
		tension = 1.0
		return
	if _mode_left <= 0.0:
		var r := _rng.randf()
		mode = "lugnt" if r < 0.38 else ("oroligt" if r < 0.7 else ("aktivt" if r < 0.92 else "storm"))
		var md: Array = MODES[mode]
		_target_tension = _rng.randf_range(md[0], md[1])
		_mode_left = _rng.randf_range(md[2], md[3])
		if hlog:
			print("HAUNT läge %s (%.2f) i %.0f s" % [mode, _target_tension, _mode_left])
	tension = lerpf(tension, _target_tension, 1.0 - exp(-delta * 0.3))


## Tvingar fram en händelse (regler, test): id eller tom för valfri.
func fire(id: String = "") -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or not enabled:
		return false
	_forcing = id != ""
	var ok := _try_fire(cam, id)
	_forcing = false
	return ok


func _try_fire(cam: Camera3D, only: String = "") -> bool:
	var eye := cam.global_position
	var feet: Vector3 = eye - Vector3(0, player.eye_height() if player else 1.65, 0)
	var room: Dictionary = ctx.structure.room_at(feet.x, feet.z, feet.y + 0.9) if ctx.get("structure") != null else {}
	var cands: Array = []
	var weights: Array = []
	for h in haunts:
		if only != "" and h["id"] != only and "haunt." + only != h["id"]:
			continue
		var band: Array = h.get("intensity", [0.0, 1.0])
		if only == "" and (tension < float(band[0]) - 0.05 or tension > float(band[1]) + 0.05):
			continue
		if only == "" and _t < float(_cool.get(h["id"], -1e9)):
			continue
		if only == "" and int(fired_count.get(h["id"], 0)) >= int(h.get("max_per_run", 99)):
			continue
		var wh: String = h.get("where", "any")
		if wh == "indoor" and room.is_empty() or wh == "outdoor" and not room.is_empty():
			continue
		var rt: Array = h.get("room_types", [])
		if not rt.is_empty() and (room.is_empty() or not (room.get("type", "") in rt)):
			continue
		var tg := _pick_target(h, cam, feet)
		if tg.is_empty() and h.has("target"):
			continue
		cands.append([h, tg])
		weights.append(float(h.get("weight", 1.0)))
	if cands.is_empty():
		return false
	var total := 0.0
	for w in weights:
		total += w
	var r := _rng.randf() * total
	var pick: Array = cands[0]
	for i in cands.size():
		r -= weights[i]
		if r <= 0.0:
			pick = cands[i]
			break
	var hh: Dictionary = pick[0]
	_cool[hh["id"]] = _t + float(hh.get("cooldown_s", 90.0))
	fired_count[hh["id"]] = int(fired_count.get(hh["id"], 0)) + 1
	_since = 0.0
	_active.append({"h": hh, "t": 0.0, "done": 0, "target": pick[1]})
	last = String(hh["id"]).get_file()
	if hlog:
		print("HAUNT t=%.0f %s [%s %.2f] mål %s" % [_t, hh["id"], mode, tension, (pick[1] as Dictionary).get("pos", "-")])
	return true


## Mål: {"pos": Vector3, "node"?, "door"?, "window"?, "stair"?}
func _pick_target(h: Dictionary, cam: Camera3D, feet: Vector3) -> Dictionary:
	if not h.has("target"):
		return {}
	var tdef: Dictionary = h["target"]
	var dist: Array = h.get("distance", [1.5, 12.0])
	var want_view: Variant = h.get("in_view", null)
	var list: Array = []
	if tdef.has("effect"):
		for nd in targets.get(tdef["effect"], []):
			if is_instance_valid(nd):
				var pend := (nd as Node).get_node_or_null("Pendant") as Node3D
				var tp: Vector3 = pend.global_position - Vector3(0, 0.6, 0) if pend else (nd as Node3D).global_position + Vector3(0, float(tdef.get("lift", 1.0)), 0)
				list.append({"pos": tp, "node": nd})
	elif tdef.has("door"):
		# dörrar som kan röra sig åt det håll händelsen vill (inte stänga en stängd dörr)
		var want_vel := 0.0
		for st0 in h.get("steps", []):
			if st0.get("do", "") == "door":
				want_vel = float(st0.get("vel", 0.0))
				break
		for i in ctx.structure.doors.size():
			var d: Dictionary = ctx.structure.doors[i]
			if d["fixed"]:
				continue
			if want_vel < 0.0 and float(d["theta"]) < float(d["min"]) + 0.3:
				continue
			if want_vel > 0.0 and float(d["theta"]) > float(d["max"]) - 0.3:
				continue
			var hp: Vector2 = d["hinge"]
			list.append({"pos": Vector3(hp.x, float(d["y0"]) + 1.2, hp.y), "door": i})
	elif tdef.has("window"):
		for b in ctx.structure.buildings.values():
			for w in b.get("windows", []):
				var c: Vector2 = w["c"]
				list.append({"pos": Vector3(c.x, (float(w["y0"]) + float(w["y1"])) * 0.5, c.y), "window": w})
	elif tdef.has("stairs"):
		for b2 in ctx.structure.buildings.values():
			for s in b2.get("stairs", []):
				var sr: Rect2 = s["rect"]
				list.append({"pos": Vector3(sr.get_center().x, float(s["y1"]) + 1.0, sr.get_center().y), "stair": s})
	elif tdef.has("room"):
		var r0: Dictionary = ctx.structure.room_at(feet.x, feet.z, feet.y + 0.3)
		if not r0.is_empty():
			var rc: Rect2 = r0["rect"]
			list.append({"pos": Vector3(rc.get_center().x, float(r0["y"]) + 1.2, rc.get_center().y), "room": r0})
	var ok: Array = []
	var near_ok: Array = []
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	for c2 in list:
		var p: Vector3 = c2["pos"]
		var d2 := Vector2(p.x - feet.x, p.z - feet.z).length()
		if d2 < float(dist[0]) or d2 > float(dist[1]):
			continue
		if h.get("same_floor", true) and absf(p.y - (feet.y + 1.2)) > 2.2 and not tdef.has("stairs"):
			continue
		near_ok.append(c2)
		if want_view != null:
			var dirv := (p - eye).normalized()
			# sikt i ögonhöjd (smalt band), så att ett fönsterbräde eller en säng inte räknas som vägg
			var seen: bool = fwd.dot(dirv) > 0.8 and not ctx.structure.blocked_line(Vector2(eye.x, eye.z), Vector2(p.x, p.z), (eye.y + p.y) * 0.5, 0.3)
			if bool(want_view) != seen:
				continue
		ok.append(c2)
	if ok.is_empty() and _forcing and want_view != null:
		# framtvingad: ta närmaste även om den inte syns
		var best := 1e9
		for c3 in near_ok:
			var dd := (c3["pos"] as Vector3).distance_to(eye)
			if dd < best:
				best = dd
				ok = [c3]
	if ok.is_empty():
		return {}
	return ok[_rng.randi() % ok.size()]


func _run_active(delta: float, cam: Camera3D) -> void:
	for a in _active:
		a["t"] = float(a["t"]) + delta
		var steps: Array = a["h"].get("steps", [])
		while int(a["done"]) < steps.size() and float(steps[int(a["done"])].get("t", 0.0)) <= float(a["t"]):
			_step(steps[int(a["done"])], a["target"], cam)
			a["done"] = int(a["done"]) + 1
	_active = _active.filter(func(a): return int(a["done"]) < (a["h"].get("steps", []) as Array).size())


func _step(st: Dictionary, tg: Dictionary, cam: Camera3D) -> void:
	var pos: Vector3 = tg.get("pos", cam.global_position)
	match st.get("do", ""):
		"sound":
			var at: Variant = st.get("at", "target")
			if at is String and at == "target":
				at = [pos.x, pos.y, pos.z]
			if audio:
				audio.play(st["sound"], at, float(st.get("db", -6.0)))
		"effect":
			var nd: Node = tg.get("node")
			if nd and is_instance_valid(nd):
				nd.haunt(st["name"], {"audio": audio, "rng": _rng, "ctx": ctx, "cam": cam, "manifest": nd.get_meta("haunt_manifest", {})})
		"door":
			if tg.has("door"):
				ctx.structure.nudge_door(int(tg["door"]), float(st.get("vel", -1.2)))
		"torch":
			if player and player.has_method("torch_event"):
				player.torch_event(st.get("mode", "flicker"), float(st.get("s", 1.0)))
		"react":
			if player and player.has_method("react_to"):
				player.react_to(pos, float(st.get("s", 3.0)))
		"figure":
			_spawn_figure(st, tg, cam)


# ---------- skuggfigurer ----------

func _spawn_figure(st: Dictionary, tg: Dictionary, cam: Camera3D) -> void:
	if _figure_script == null or world_root == null:
		return
	var path := _figure_path(String(st.get("path", "cross")), tg, cam)
	if path.size() < 2:
		return
	var f: Node3D = _figure_script.new()
	world_root.add_child(f)
	f.global_position = path[0]
	var spd: float = st.get("speed", 3.5)
	f.set_meta("speed", spd)
	if f.has_method("set_running"):
		f.set_running(spd > 2.2)
	if hlog:
		print("HAUNT figur %s från %s till %s" % [st.get("path", ""), path[0], path[-1]])
	_figures.append({"node": f, "path": path, "i": 1, "life": float(st.get("s", 6.0)), "vanish": bool(st.get("vanish_seen", false))})


func _figure_path(kind: String, tg: Dictionary, cam: Camera3D) -> Array:
	var eye := cam.global_position
	var feet: Vector3 = eye - Vector3(0, player.eye_height() if player else 1.65, 0)
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP)
	match kind:
		"window":
			# utanför fönstret, längs fasaden
			if not tg.has("window"):
				return []
			var w: Dictionary = tg["window"]
			var c: Vector2 = w["c"]
			var hz: bool = w["horizontal"]
			var outn := Vector2(0, float(w["out"])) if hz else Vector2(float(w["out"]), 0)
			var along := Vector2(1, 0) if hz else Vector2(0, 1)
			var base := c + outn * 16.0 # så långt ut att man ser den genom fönstret även från en upphöjd våning
			var gy: float = ctx.height(base.x, base.y)
			var a := base - along * 7.0
			var b := base + along * 7.0
			if _rng.randf() < 0.5:
				var tmp := a
				a = b
				b = tmp
			return [Vector3(a.x, ctx.height(a.x, a.y), a.y), Vector3(b.x, gy, b.y)]
		"stairs_down":
			if not tg.has("stair"):
				return []
			var s: Dictionary = tg["stair"]
			var la: Dictionary = s["lanes"][0]
			var lb: Dictionary = s["lanes"][1]
			var lr: Rect2 = s["landing"]
			var top := _lane_pt(lb, true)
			var mid := Vector3(lr.get_center().x, float(s["mid"]), lr.get_center().y)
			var bot := _lane_pt(la, false)
			return [top, _lane_pt(lb, false), mid, _lane_pt(la, true), bot, bot + (bot - _lane_pt(la, true)).normalized() * 2.0]
		"stand":
			# så långt bort som sikten räcker (i en korridor långt, i ett litet rum nära dörren)
			var dist := _visible_dist(eye, fwd, _rng.randf_range(7.0, 11.0))
			if dist < 3.0:
				return []
			# lite vid sidan, halvt i mörkret, inte mitt i bild
			var p := feet + fwd * dist + side * _rng.randf_range(0.6, 1.4) * (1.0 if _rng.randf() < 0.5 else -1.0)
			if ctx.structure.blocked_line(Vector2(eye.x, eye.z), Vector2(p.x, p.z), eye.y, 0.3):
				p = feet + fwd * dist
			return [p, p + fwd * 0.01]
		"corner":
			# i ett hörn av rummet man tittar in i (genom en dörr): nära, i ögonvrån, inte mitt i bild
			var look_r: Dictionary = ctx.structure.room_at(eye.x + fwd.x * 2.2, eye.z + fwd.z * 2.2, feet.y + 0.3)
			if look_r.is_empty():
				return []
			var rr: Rect2 = (look_r["rect"] as Rect2).grow(-0.45)
			var best := Vector3.INF
			var score := -INF
			# helst framför fönstret (det ljusaste i rummet): en svart siluett mot ljuset, lite åt sidan
			for b in ctx.structure.buildings.values():
				for w in b.get("windows", []):
					var wc: Vector2 = w["c"]
					if not (look_r["rect"] as Rect2).grow(0.3).has_point(wc) or absf(float(w["y0"]) - float(look_r["y"])) > 2.0:
						continue
					var inn := (look_r["rect"] as Rect2).get_center() - wc
					inn = Vector2(0, signf(inn.y)) if w["horizontal"] else Vector2(signf(inn.x), 0)
					var along := Vector2(1, 0) if w["horizontal"] else Vector2(0, 1)
					var wp := wc + inn * 0.55 + along * _rng.randf_range(-0.35, 0.35)
					var cpw := Vector3(wp.x, float(look_r["y"]), wp.y)
					if not ctx.structure.leaf_blocks(Vector2(eye.x, eye.z), wp, eye.y - 0.4):
						return [cpw, cpw + fwd * 0.01]
			for cc in [rr.position, Vector2(rr.end.x, rr.position.y), rr.end, Vector2(rr.position.x, rr.end.y)]:
				var cp := Vector3((cc as Vector2).x, float(look_r["y"]), (cc as Vector2).y)
				var to := Vector3(cp.x - eye.x, 0, cp.z - eye.z)
				if to.length() < 2.2 or ctx.structure.blocked_line(Vector2(eye.x, eye.z), Vector2(cp.x, cp.z), eye.y, 0.3) \
						or ctx.structure.leaf_blocks(Vector2(eye.x, eye.z), Vector2(cp.x, cp.z), eye.y - 0.4):
					continue
				var ang := absf(fwd.signed_angle_to(to.normalized(), Vector3.UP))
				if ang > 0.55:
					continue # utanför bild eller bakom dörrbladet
				var sc := -absf(ang - 0.1) * 2.0 + to.length() * 0.1 + _rng.randf() * 0.05 # bortre hörnet, i lampans sken
				if sc > score:
					score = sc
					best = cp
			if best == Vector3.INF:
				return []
			return [best, best + fwd * 0.01]
		"outside_run":
			var a2 := _rng.randf() * TAU
			var c3 := feet + Vector3(cos(a2), 0, sin(a2)) * 18.0
			var d3 := c3 + side.rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5)) * 16.0
			return [Vector3(c3.x, ctx.height(c3.x, c3.z), c3.z), Vector3(d3.x, ctx.height(d3.x, d3.z), d3.z)]
	# "cross": tvärs över korridoren/rummet en bit framför, där man ser
	var da := _visible_dist(eye, fwd, _rng.randf_range(6.0, 10.0))
	if da < 3.0:
		return []
	var ahead := feet + fwd * da
	return [ahead - side * 2.2, ahead + side * 2.2]


## Hur långt (upp till want) man ser rakt fram i ögonhöjd, minus en halvmeter.
func _visible_dist(eye: Vector3, fwd: Vector3, want: float) -> float:
	var d := want
	while d > 2.0:
		var q := eye + fwd * d
		if not ctx.structure.blocked_line(Vector2(eye.x, eye.z), Vector2(q.x, q.z), eye.y, 0.3):
			return d - 0.5
		d -= 1.0
	return 0.0


static func _lane_pt(ln: Dictionary, high: bool) -> Vector3:
	var r: Rect2 = ln["rect"]
	var axis: String = ln["axis"]
	var c := r.get_center()
	var toward_max := (axis == "z" or axis == "x") == high
	if axis.ends_with("z"):
		c.y = (r.end.y - 0.3) if toward_max else (r.position.y + 0.3)
	else:
		c.x = (r.end.x - 0.3) if toward_max else (r.position.x + 0.3)
	return Vector3(c.x, float(ln["y1"]) if high else float(ln["y0"]), c.y)


func _move_figures(delta: float, cam: Camera3D) -> void:
	for f in _figures:
		var nd: Node3D = f["node"]
		f["life"] = float(f["life"]) - delta
		var path: Array = f["path"]
		var i: int = f["i"]
		if i < path.size():
			var tgt: Vector3 = path[i]
			var spd: float = nd.get_meta("speed", 3.0)
			var d := tgt - nd.global_position
			if d.length() < spd * delta + 0.02:
				nd.global_position = tgt
				f["i"] = i + 1
			else:
				nd.global_position += d.normalized() * spd * delta
				var flat := Vector3(d.x, 0, d.z)
				if flat.length() > 0.01:
					nd.look_at(nd.global_position + flat, Vector3.UP, true)
		var gone: bool = float(f["life"]) <= 0.0 or (int(f["i"]) >= path.size() and nd.get_meta("speed", 0.0) > 0.05)
		if f["vanish"]:
			var to := (nd.global_position + Vector3(0, 1.2, 0) - cam.global_position).normalized()
			# försvinner när man har tittat rakt på den en liten stund (lampan träffar)
			if (-cam.global_transform.basis.z).dot(to) > 0.97:
				f["seen"] = float(f.get("seen", 0.0)) + delta
				if float(f["seen"]) > 0.7:
					gone = true
		if gone:
			nd.queue_free()
			f["dead"] = true
	_figures = _figures.filter(func(f): return not f.get("dead", false))
