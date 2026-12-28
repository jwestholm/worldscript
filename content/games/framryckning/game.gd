extends CanvasLayer
## FRAMRYCKNING (spelregler, inte motor): fiender rycker fram mellan skydd mot skytten. Vid varje skydd siktar de en
## stund och skjuter; hinner de skjuta förlorar man ett liv. En träff fäller fienden. Skjut alla innan livet tar slut.
##
## Demot: "game": "res://content/games/framryckning/game.gd", "game_data": {"lives": 3, "kind": "soldier",
##   "waves": [{"name": "Bakgatan", "view": 0, "enemies": [
##     {"path": [[x, z], [x, z], ...], "delay": 0.0, "aim_s": 2.6, "walk_mps": 1.8, "params": {...}}]}]}
## path: där fienden dyker upp och sedan skydden den springer mellan (vid varje skydd: sikta, skjuta, vidare).
## Utseende, poser och kroppens kapslar kommer från kinden (soldier: hunter/rig.gd); reglerna är här.
## Skotten tas före världen (intercept): en fiende bakom ett skydd skyddas av det (bilen, muren tar kulan).
## Rörliga mål: träffen prövas mot där fienderna var när skottet gick (age_s från skjutbanan: smällens ålder plus
## projektorns fördröjning), inte där de hunnit springa när träffen kommer fram.

const SCORE := {"head": 150, "body": 100, "arm": 60, "leg": 60}
const ZONE_NAME := {"head": "HUVUD", "body": "KROPP", "arm": "ARM", "leg": "BEN"}
const WARN_S := 0.9 # så länge före skottet syns varningen över fienden
const HIST_S := 1.0 # så långt bakåt fiendernas lägen sparas (för skott som kommer fram en stund efter smällen)

var main: Node = null
var brk: Node = null
var data: Dictionary = {}
var waves: Array = []
var wave_i := 0
var lives := 3
var score := 0
var shots := 0
var hits := 0
var heads := 0
var enemies: Array = [] # {node, path, i, state, t, aim_s, walk, warn}
var _root: Node3D = null
var _bar: Label
var _feed: Control
var _flash: ColorRect
var _state := "load" # load | intro | play | cleared | over | done
var _t := 0.0
var _started := false
var _clock := 0.0 # spelets klocka (står still när bilden är fryst)


func setup(main_node: Node, breakables: Node, game_data: Dictionary) -> void:
	main = main_node
	brk = breakables
	data = game_data
	waves = data.get("waves", [])
	if _bar == null:
		_build_ui()
	if not _started:
		var ua := OS.get_cmdline_user_args()
		var wi := ua.find("--wave")
		if wi >= 0 and wi + 1 < ua.size():
			wave_i = clampi(int(ua[wi + 1]) - 1, 0, maxi(0, waves.size() - 1))
	_started = true
	_new_game(wave_i)


func _new_game(first: int) -> void:
	lives = int(data.get("lives", 3))
	score = 0
	shots = 0
	hits = 0
	heads = 0
	wave_i = first
	_state = "load"
	_clear_enemies()
	_update_bar()


func can_shoot() -> bool:
	if brk != null and brk.has_method("is_ready") and not bool(brk.call("is_ready")):
		return false
	return _state == "play" or _state == "intro" or _state == "cleared"


## Skott när spelet är slut: spela igen (världen byggs hel).
func click() -> void:
	if _state == "over" or _state == "done":
		_state = "load"
		if main != null and main.has_method("reset_world"):
			wave_i = 0
			main.call("reset_world")


func shot(_hit: Dictionary) -> void:
	if _state == "play":
		shots += 1
		_update_bar()


## Skottet genom fienderna först: närmaste kapsel som strålen går igenom, om inget i världen ligger framför.
func intercept(o: Vector3, d: Vector3, age_s: float = 0.0) -> Dictionary:
	if _state != "play":
		return {}
	var best_t := INF
	var best_e: Dictionary = {}
	var best_zone := ""
	for e: Dictionary in enemies:
		if e["state"] == "down" or e["state"] == "wait" or not is_instance_valid(e["node"]):
			continue # en fiende som inte dykt upp än kan inte träffas
		var rig: Node = e["node"]
		if not rig.has_method("hit_segments"):
			continue
		for seg: Array in _segs_at(e, age_s):
			var t := _ray_capsule(o, d, seg[0], seg[1], float(seg[2]))
			if t < best_t:
				best_t = t
				best_e = e
				best_zone = String(seg[3])
	if best_e.is_empty():
		return {}
	if brk != null and brk.has_method("pick"):
		var cover: Dictionary = brk.call("pick", o, d, best_t)
		if not cover.is_empty() and o.distance_to(cover["pos"]) < best_t - 0.03:
			return {} # skyddet tar kulan
	var at := o + d * best_t
	_down(best_e, best_zone, d)
	hits += 1
	if best_zone == "head":
		heads += 1
	var pts: int = SCORE.get(best_zone, 50)
	score += pts
	_pop(at, "+%d %s" % [pts, ZONE_NAME.get(best_zone, "")])
	_update_bar()
	return {"kind": "soldier", "material": best_zone, "entity": "fiende/%d" % enemies.find(best_e), "pos": at, "zone": best_zone}


func _process(delta: float) -> void:
	if main == null:
		return
	_t += delta
	_clock += delta
	match _state:
		"load":
			if brk != null and brk.has_method("is_ready") and not bool(brk.call("is_ready")):
				return
			_start_wave(wave_i)
		"intro":
			if _t > 2.2:
				_state = "play"
				_t = 0.0
		"play":
			var alive := 0
			for e: Dictionary in enemies:
				_step(e, delta)
				_remember(e)
				if e["state"] != "down":
					alive += 1
			if alive == 0 and not enemies.is_empty():
				_state = "cleared"
				_t = 0.0
				if wave_i + 1 < waves.size():
					_pop_center("Rent!", "Nästa: " + String((waves[wave_i + 1] as Dictionary).get("name", "")))
		"cleared":
			if _t > 2.6:
				if wave_i + 1 < waves.size():
					_start_wave(wave_i + 1)
				else:
					_finish(true)


func _start_wave(i: int) -> void:
	wave_i = i
	var w: Dictionary = waves[i] if i < waves.size() else {}
	if main.has_method("set_view"):
		main.call("set_view", int(w.get("view", 0)))
	_clear_enemies()
	_root = Node3D.new()
	_root.name = "Fiender"
	main.add_child(_root)
	var kind_path := "res://content/kinds/%s/kind.gd" % String(data.get("kind", "soldier"))
	var kind: Object = load(kind_path).new()
	var k := 0
	for ed: Dictionary in w.get("enemies", []):
		var path: Array = []
		for p: Array in ed.get("path", []):
			path.append(Vector2(float(p[0]), float(p[1])))
		if path.size() < 2:
			continue
		var params: Dictionary = ed.get("params", {})
		var rig: Node3D = kind.call("node", {"id": "fiende/%d" % k}, params, main.get("style"), main.get("ctx"))
		_root.add_child(rig)
		var e := {"node": rig, "path": path, "i": 1, "state": "wait", "t": float(ed.get("delay", 0.0)),
			"aim_s": float(ed.get("aim_s", 2.6)), "walk": float(ed.get("walk_mps", 1.8)), "warn": null,
			"hide_s": float(ed.get("hide_s", 0.0)),
			"pos": path[0], "yaw": 0.0, "hist": []}
		e["yaw"] = _yaw_to(path[0], path[1])
		_place(e)
		rig.visible = float(e["t"]) <= 0.0
		enemies.append(e)
		k += 1
	_state = "intro"
	_t = 0.0
	_update_bar()
	_pop_center(String(w.get("name", "")), "%d fiender. Skjut dem innan de skjuter dig." % enemies.size())


func _step(e: Dictionary, delta: float) -> void:
	var rig: Node3D = e["node"]
	match String(e["state"]):
		"wait":
			e["t"] = float(e["t"]) - delta
			if float(e["t"]) <= 0.0:
				rig.visible = true
				e["state"] = "move"
				rig.call("set_anim", "walk", float(e["walk"]))
		"move":
			var target: Vector2 = (e["path"] as Array)[int(e["i"])]
			var pos: Vector2 = e["pos"]
			var to := target - pos
			var step := float(e["walk"]) * delta
			if to.length() <= step:
				e["pos"] = target
				_take_cover(e)
			else:
				e["pos"] = pos + to.normalized() * step
				e["yaw"] = _turn(float(e["yaw"]), atan2(to.x, to.y), 7.0 * delta)
		"aim":
			var me: Vector2 = e["pos"]
			var c := _player()
			e["yaw"] = _turn(float(e["yaw"]), atan2(c.x - me.x, c.y - me.y), 6.0 * delta)
			e["t"] = float(e["t"]) - delta
			if float(e["t"]) < WARN_S and e["warn"] == null:
				e["warn"] = _warn(e)
			if float(e["t"]) <= 0.0:
				_enemy_fires(e)
		"hide":
			# hukar bakom skyddet; reser sig sedan och siktar
			e["t"] = float(e["t"]) - delta
			if float(e["t"]) <= 0.0:
				e["state"] = "aim"
				e["t"] = float(e["aim_s"])
				rig.call("set_anim", "aim", 0.0)
		"pause":
			e["t"] = float(e["t"]) - delta
			if float(e["t"]) <= 0.0:
				e["state"] = "move"
				rig.call("set_anim", "walk", float(e["walk"]))
	_place(e)


## Fienderna som syns och kan träffas, som rektanglar i fönstrets bildpunkter: [[id, Rect2], ...] (värdläget
## berättar dem för skjutbanan). Ordning: de som siktar (mest bråttom, står still), de som springer, de som hukar.
func regions() -> Array:
	var out: Array = []
	if _state != "play":
		return out
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return out
	var vr := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var prio := {"aim": 0, "pause": 1, "move": 1, "hide": 2}
	var found: Array = []
	for i: int in enemies.size():
		var e: Dictionary = enemies[i]
		var st := String(e["state"])
		if not prio.has(st) or not is_instance_valid(e["node"]) or not (e["node"] as Node3D).visible:
			continue
		var rig: Node3D = e["node"]
		if not rig.has_method("hit_segments"):
			continue
		var box := AABB()
		var first := true
		for seg: Array in rig.call("hit_segments"):
			for p: Vector3 in [seg[0], seg[1]]:
				var b := AABB(p - Vector3.ONE * float(seg[2]), Vector3.ONE * 2.0 * float(seg[2]))
				box = b if first else box.merge(b)
				first = false
		if first or cam.is_position_behind(box.get_center()):
			continue
		var r := Rect2()
		for k: int in 8:
			var sp := cam.unproject_position(box.get_endpoint(k))
			r = Rect2(sp, Vector2.ZERO) if k == 0 else r.expand(sp)
		r = r.intersection(vr)
		if r.size.x >= 1.0 and r.size.y >= 1.0:
			found.append([int(prio[st]), i, r])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for f: Array in found:
		out.append(["fiende/%d" % int(f[1]), f[2]])
	return out


## Vid ett skydd: huka först (hide_s > 0), annars sikta direkt.
func _take_cover(e: Dictionary) -> void:
	var rig: Node3D = e["node"]
	if float(e["hide_s"]) > 0.0:
		e["state"] = "hide"
		# lite olika länge vid varje skydd och för varje fiende (deterministiskt), så att de inte reser sig i takt
		e["t"] = float(e["hide_s"]) * (0.7 + 0.6 * fposmod(float(e["i"]) * 0.618 + float(enemies.find(e)) * 0.414, 1.0))
		rig.call("set_anim", "crouch", 0.0)
	else:
		e["state"] = "aim"
		e["t"] = float(e["aim_s"])
		rig.call("set_anim", "aim", 0.0)


## Fiendens läge sparas varje bildruta (spelets klocka, riggens plats och vridning, kroppens kapslar) en sekund bakåt.
## Kapslarna följer med för att en fiende som reser sig ur huk eller tar ett steg ändrar form på den tiden.
func _remember(e: Dictionary) -> void:
	var h: Array = e["hist"]
	var rig: Node3D = e["node"]
	h.append([_clock, rig.global_transform, rig.call("hit_segments") if rig.has_method("hit_segments") else []])
	while h.size() > 2 and _clock - float(h[0][0]) > HIST_S:
		h.pop_front()


## Kroppens kapslar för age_s sekunder sedan, mellan de två sparade bildrutorna runt den tiden. Utan sparade
## kapslar: kapslarna nu, flyttade med _back.
func _segs_at(e: Dictionary, age_s: float) -> Array:
	var rig: Node3D = e["node"]
	var h: Array = e["hist"]
	if age_s > 0.0 and not h.is_empty() and (h[0] as Array).size() > 2 and not (h[0][2] as Array).is_empty():
		var want := _clock - age_s
		var k := 0
		for i: int in range(h.size() - 1, -1, -1):
			if float(h[i][0]) <= want:
				k = i
				break
		var a: Array = h[k][2]
		if k + 1 >= h.size() or float(h[k][0]) > want:
			return a
		var b: Array = h[k + 1][2]
		var f := clampf((want - float(h[k][0])) / maxf(float(h[k + 1][0]) - float(h[k][0]), 1e-6), 0.0, 1.0)
		var out: Array = []
		for i: int in mini(a.size(), b.size()):
			out.append([(a[i][0] as Vector3).lerp(b[i][0], f), (a[i][1] as Vector3).lerp(b[i][1], f), a[i][2], a[i][3]])
		return out
	var back := _back(e, age_s)
	var now: Array = []
	for seg: Array in rig.call("hit_segments"):
		now.append([back * (seg[0] as Vector3), back * (seg[1] as Vector3), seg[2], seg[3]])
	return now


## Flyttar kroppen från där fienden är nu till där den var för age_s sekunder sedan (bara läge och vridning).
func _back(e: Dictionary, age_s: float) -> Transform3D:
	var h: Array = e["hist"]
	if age_s <= 0.0 or h.is_empty():
		return Transform3D.IDENTITY
	var want := _clock - age_s
	var then: Transform3D = h[0][1]
	for k: int in range(h.size() - 1, -1, -1):
		if float(h[k][0]) <= want:
			then = h[k][1]
			if k + 1 < h.size():
				var t0 := float(h[k][0])
				var t1 := float(h[k + 1][0])
				then = then.interpolate_with(h[k + 1][1], clampf((want - t0) / maxf(t1 - t0, 1e-6), 0.0, 1.0))
			break
	return then * (e["node"] as Node3D).global_transform.affine_inverse()


func _enemy_fires(e: Dictionary) -> void:
	var rig: Node3D = e["node"]
	if rig.has_method("fire"):
		rig.call("fire")
	_clear_warn(e)
	lives -= 1
	_hurt()
	_update_bar()
	if lives <= 0:
		_finish(false)
		return
	var path: Array = e["path"]
	if int(e["i"]) + 1 < path.size():
		e["i"] = int(e["i"]) + 1
		e["state"] = "pause"
		e["t"] = 0.5
	elif float(e["hide_s"]) > 0.0:
		_take_cover(e) # sista skyddet: hukar, reser sig och skjuter igen
	else:
		e["t"] = float(e["aim_s"]) * 1.3 # sista skyddet: skjuter igen


func _down(e: Dictionary, zone: String, dir: Vector3) -> void:
	e["state"] = "down"
	_clear_warn(e)
	var rig: Node3D = e["node"]
	rig.call("set_anim", "idle", 0.0)
	# faller bakåt bort från skottet (riggens framåt är +Z, mot skytten)
	# armträff: geväret faller; benträff: knäet viker sig först; huvudträff: faller direkt och fortare
	if zone == "arm" and rig.has_method("drop_weapon"):
		rig.call("drop_weapon")
	var tw := rig.create_tween()
	var fall := -1.5 if (rig.global_transform.basis.z.dot(dir) < 0.0) else 1.5
	if zone == "leg":
		rig.call("set_anim", "crouch", 0.0)
	tw.tween_interval({"leg": 0.3, "arm": 0.12}.get(zone, 0.0))
	tw.tween_property(rig, "rotation:x", fall, 0.4 if zone == "head" else 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _finish(won: bool) -> void:
	_state = "done" if won else "over"
	for e: Dictionary in enemies:
		_clear_warn(e)
		if e["state"] != "down" and is_instance_valid(e["node"]):
			(e["node"] as Node).call("set_anim", "idle", 0.0)
			e["state"] = "idle"
	var acc := 0 if shots == 0 else int(round(100.0 * float(hits) / float(shots)))
	var head := "Alla nere!" if won else "Du blev träffad."
	_pop_center(head, "Poäng %d\nTräffar %d av %d skott (%d %%), %d i huvudet\nSkjut för att spela igen" % [score, hits, shots, acc, heads], 0.0, 28)


func _clear_enemies() -> void:
	for e: Dictionary in enemies:
		_clear_warn(e)
	enemies.clear()
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null


func _place(e: Dictionary) -> void:
	var rig: Node3D = e["node"]
	var p: Vector2 = e["pos"]
	var y := 0.0
	var c: Object = main.get("ctx")
	if c != null and c.has_method("height"):
		y = float(c.call("height", p.x, p.y))
	rig.position = Vector3(p.x, y, p.y)
	rig.rotation.y = float(e["yaw"])


func _player() -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector2.ZERO
	return Vector2(cam.global_position.x, cam.global_position.z)


static func _yaw_to(a: Vector2, b: Vector2) -> float:
	return atan2(b.x - a.x, b.y - a.y)


static func _turn(from: float, to: float, step: float) -> float:
	var diff := wrapf(to - from, -PI, PI)
	return wrapf(from + clampf(diff, -step, step), -PI, PI)


## Strålens avstånd till en kapsel (sträckan a-b med radie r): INF om den missar.
static func _ray_capsule(o: Vector3, d: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	var ab := b - a
	var ao := o - a
	var ab2 := ab.dot(ab)
	var abd := ab.dot(d)
	var aoab := ao.dot(ab)
	var denom := ab2 - abd * abd
	var t := 0.0
	if absf(denom) > 1e-9:
		t = (abd * aoab - ab2 * ao.dot(d)) / denom
	t = maxf(t, 0.0)
	var s := clampf((aoab + t * abd) / maxf(ab2, 1e-9), 0.0, 1.0)
	# närmaste punkten på sträckan, sen närmaste punkt på strålen till den
	var q := a + ab * s
	t = maxf((q - o).dot(d), 0.0)
	var dist := (o + d * t).distance_to(q)
	if dist > r:
		return INF
	return t - sqrt(maxf(r * r - dist * dist, 0.0))


# --- bild ---

func _calm() -> bool:
	return main != null and main.has_node("RemoteShots") and "--still" in OS.get_cmdline_user_args()


func _build_ui() -> void:
	layer = 20
	_bar = Label.new()
	_bar.position = Vector2(18, 12)
	_bar.add_theme_font_size_override("font_size", 20)
	_bar.add_theme_color_override("font_color", Color(1, 1, 1))
	_bar.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_bar.add_theme_constant_override("outline_size", 6)
	add_child(_bar)
	_feed = Control.new()
	_feed.set_anchors_preset(Control.PRESET_FULL_RECT)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1.0, 0.72, 0.45, 0.0)
	add_child(_flash)


func _update_bar() -> void:
	if _bar == null:
		return
	var hearts := ""
	for k: int in int(data.get("lives", 3)):
		hearts += "●" if k < lives else "○"
	var w: Dictionary = waves[wave_i] if wave_i < waves.size() else {}
	var left := 0
	for e: Dictionary in enemies:
		if e["state"] != "down":
			left += 1
	_bar.text = "%s   Våg %d/%d: %s   Liv %s   Kvar: %d   Poäng: %d" % [String(data.get("title", "FRAMRYCKNING")),
		wave_i + 1, waves.size(), String(w.get("name", "")), hearts, left, score]


## Fienden skjuter strax: ett utropstecken över huvudet (står still, fienden siktar).
func _warn(e: Dictionary) -> Label:
	var cam := get_viewport().get_camera_3d()
	var rig: Node3D = e["node"]
	if cam == null:
		return null
	var at := rig.global_position + Vector3(0, 2.15, 0)
	if cam.is_position_behind(at):
		return null
	var l := Label.new()
	l.text = "!"
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	_feed.add_child(l)
	l.position = cam.unproject_position(at) - Vector2(6, 40)
	return l


func _clear_warn(e: Dictionary) -> void:
	var l: Variant = e.get("warn")
	if l != null and is_instance_valid(l):
		(l as Node).queue_free()
	e["warn"] = null


func _hurt() -> void:
	var tw := _flash.create_tween()
	tw.tween_property(_flash, "color:a", 0.25, 0.06)
	tw.tween_property(_flash, "color:a", 0.0, 0.45)
	_pop_center("TRÄFFAD!", "", 1.0)


func _pop(at: Vector3, text: String) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(at):
		return
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	_feed.add_child(l)
	l.position = cam.unproject_position(at) + Vector2(-30, -30)
	var tw := l.create_tween()
	if _calm():
		tw.tween_interval(1.2)
		tw.tween_property(l, "modulate:a", 0.0, 0.4)
	else:
		tw.tween_property(l, "position:y", l.position.y - 50.0, 1.4).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(l, "modulate:a", 0.0, 1.4).set_delay(0.5)
	tw.tween_callback(l.queue_free)


## Text mitt i bilden; hold = 0: ligger kvar tills nästa.
func _pop_center(title: String, sub: String, hold: float = 1.8, font: int = 34) -> void:
	for c: Node in _feed.get_children():
		if c.has_meta("center"):
			c.queue_free()
	var l := Label.new()
	l.set_meta("center", true)
	l.text = title if sub == "" else title + "\n" + sub
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 8)
	_feed.add_child(l)
	var vs := get_viewport().get_visible_rect().size
	l.size = Vector2(vs.x, 200)
	l.position = Vector2(0, vs.y * 0.3)
	if hold > 0.0:
		var tw := l.create_tween()
		tw.tween_interval(hold)
		tw.tween_property(l, "modulate:a", 0.0, 0.6)
		tw.tween_callback(l.queue_free)
