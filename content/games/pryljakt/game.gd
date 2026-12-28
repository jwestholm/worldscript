extends "res://content/games/skjutprylar/game.gd"
## PRYLJAKT (spelregler, inte motor): mål dyker upp. Samma bord och prylar som SKJUTPRYLAR, men en pil pekar ut en
## pryl i taget, och den ska träffas innan tiden går ut. Snabb träff ger mer: prylens poäng plus fartbonus (upp till
## +100 för en träff direkt). Fel pryl, bom eller för sent ger inget, och nästa pryl pekas ut. Tiden krymper för varje
## träff. Skott innan pilen syns: FÖR TIDIGT (en pryl som träffas då faller ändå). Alla prylar träffade: +500.
## Två spelare, var sin station; mest poäng vinner.
##
## Pilen står still (ingen gungning eller blinkning): skjutbanans kamera jämför bilderna före och efter skottet, och en
## rörelse vid målen kunde se ut som ett hål. Klockan står medan bilden är fryst efter ett skott (trädet pausas).
##
## game_data: som SKJUTPRYLAR (distance_m, targets, stations) plus calls (utpekningar per spelare), time_s (första
## tiden), time_min_s, time_step_s (så mycket kortare per träff), wait_s [min, max] (paus innan nästa pryl).

const SPEED_MAX := 100
const ALL_BONUS := 500
const ARROW_COL := Color(1.0, 0.56, 0.12)
## Skjutbanan säger till om skottet upp till ~0,5 s efter att det small (ljudtoppen, bildtiden), och klockan står först
## då: utpekningen tar emot skott så här länge efter tiden, och skottet bedöms vid sin verkliga tid (intercept: age_s).
const GRACE_S := 0.55

var active := "" # entity-id för den utpekade prylen ("" = ingen)
var active_at := 0.0 # när den pekades ut (spelets klocka)
var active_s := 0.0 # tiden för den här utpekningen
var last := ""
var calls := {1: 0, 2: 0}
var react := {1: 0.0, 2: 0.0} # summan av reaktionstiderna för träffarna
var _arrow: Node3D = null
var _shot_age := 0.0 # hur gammalt skottet var när skjutbanan sa till (intercept), för nästa shot()


func _start_player(p: int) -> void:
	player = p
	calls[p] = 0
	react[p] = 0.0
	active = ""
	last = ""
	_point_at("")
	_want_view = int(_station(p).get("view", 0))
	_hold_view()
	_phase("intro", INTRO_S, "SPELARE %d" % p, "Skjut prylen som pilen pekar på • %d prylar • %s s var" % [_calls_max(),
		_sek(_time_for(p))], _pcol(p))


func _shooting() -> bool:
	return phase == "live" or phase == "wait"


func _calls_max() -> int:
	return int(data.get("calls", maxi(1, (_station(player).get("targets", []) as Array).size())))


func _time_for(p: int) -> float:
	return maxf(float(data.get("time_min_s", 3.0)), float(data.get("time_s", 5.0)) - float(data.get("time_step_s", 0.3)) * int(hits[p]))


func _standing() -> Array:
	var out: Array = []
	for id: Variant in _station(player).get("targets", []):
		if not down.has(String(id)):
			out.append(String(id))
	return out


func _name(eid: String) -> String:
	var ti := (_station(player).get("targets", []) as Array).find(eid)
	var ts: Array = data.get("targets", [])
	return String((ts[ti] as Dictionary).get("name", "")) if ti >= 0 and ti < ts.size() else eid


static func _sek(t: float) -> String:
	return ("%.1f" % t).replace(".", ",")


func _process(delta: float) -> void:
	if main == null:
		return
	step(delta)
	_update_hud()


## Spelets klocka (provet kör den utan spelare).
func step(delta: float) -> void:
	_clock += delta
	match phase:
		"intro":
			_hold_view()
			if _clock >= phase_until:
				_wait()
		"wait":
			if _clock >= phase_until:
				_activate()
		"live":
			if _clock - active_at >= active_s and _arrow != null and _arrow.visible:
				_point_at("") # tiden är ute: pilen går bort, ett skott som redan small räknas ännu en stund
			if _clock - active_at >= active_s + GRACE_S:
				_late()
		"result":
			if _clock >= phase_until:
				_next()
		"player_result":
			if _clock >= phase_until:
				if player == 1:
					_start_player(2)
				else:
					_end_game()
		"game_over":
			if not _again_shown and _clock - _over_at >= AGAIN_S:
				_again_shown = true
				_sub.text = _sub.text + "\nSkjut för att spela igen"


func _wait() -> void:
	var w: Array = data.get("wait_s", [1.0, 2.0])
	if w.is_empty():
		w = [1.0, 2.0]
	phase = "wait"
	phase_until = _clock + rng.randf_range(float(w[0]), float(w[w.size() - 1]))
	active = ""
	_point_at("")
	_show("", "")


func _next() -> void:
	if int(calls[player]) >= _calls_max() or _standing().is_empty():
		_finish_player()
	else:
		_wait()


func _activate() -> void:
	var st := _standing()
	if st.is_empty():
		_finish_player()
		return
	if st.size() > 1:
		st.erase(last) # inte samma pryl två gånger i rad
	calls[player] = int(calls[player]) + 1
	active = String(st[rng.randi() % st.size()])
	last = active
	active_at = _clock
	active_s = _time_for(player)
	phase = "live"
	_show("", "")
	_point_at(active)
	print("[PRYL] spelare %d utpekning %d: %s (%s s)" % [player, calls[player], _name(active), _sek(active_s)])


func _late() -> void:
	streak[player] = 0
	print("[PRYL] spelare %d: för sent (%s)" % [player, _name(active)])
	_result("FÖR SENT!", "%s hann undan" % _name(active), Color(1.0, 0.45, 0.4))


func _result(title: String, sub: String, col: Color) -> void:
	active = ""
	_point_at("")
	_phase("result", RESULT_S, title, sub, col)


func intercept(o: Vector3, d: Vector3, age_s: float = 0.0) -> Dictionary:
	_shot_age = maxf(0.0, age_s)
	return super(o, d, age_s)


## Som SKJUTPRYLAR, med den utpekade prylen först (live_check --targets siktar på första målet).
func regions() -> Array:
	var out: Array = super()
	for k: int in out.size():
		if String((out[k] as Array)[0]) == active and k > 0:
			var a: Variant = out[k]
			out.remove_at(k)
			out.push_front(a)
			break
	return out


func _restart() -> void:
	active = ""
	_point_at("")
	super()


func shot(hit: Dictionary) -> void:
	var age := _shot_age
	_shot_age = 0.0
	if not _shooting():
		return
	shots[player] = int(shots[player]) + 1
	var eid := _entity_of(hit)
	var ti := _target_index(eid)
	# skottets verkliga tid: före pilen är för tidigt, efter tiden för sent (fast skjutbanan sa till senare)
	var used := _clock - age - active_at
	if phase == "live" and used < 0.0:
		phase = "wait" # small innan pilen syntes: ingen utpekning går åt
		calls[player] = maxi(0, int(calls[player]) - 1)
	if phase == "live" and used > active_s:
		if ti >= 0:
			down[eid] = true # den faller ändå
		_late()
		return
	if phase == "wait":
		if ti >= 0:
			down[eid] = true # den faller ändå
		streak[player] = 0
		print("[PRYL] spelare %d: för tidigt (%s)" % [player, eid])
		_result("FÖR TIDIGT!", "Vänta på pilen", Color(1.0, 0.45, 0.4))
		return
	used = maxf(used, 0.0)
	var targets: Array = data.get("targets", [])
	if eid == active and ti >= 0 and ti < targets.size():
		down[eid] = true
		var t: Dictionary = targets[ti]
		var speed := int(round(SPEED_MAX * clampf(1.0 - used / maxf(active_s, 0.01), 0.0, 1.0)))
		var pts := int(t.get("points", 100))
		score[player] = int(score[player]) + pts + speed
		hits[player] = int(hits[player]) + 1
		react[player] = float(react[player]) + used
		streak[player] = int(streak[player]) + 1
		best[player] = maxi(int(best[player]), int(streak[player]))
		var say := String(t.get("say", ""))
		print("[PRYL] spelare %d: träff %s på %s s +%d fart +%d" % [player, t.get("name", ""), _sek(used), pts, speed])
		_result(say if say != "" else String(CHEERS[rng.randi() % CHEERS.size()]),
			"%s s • +%d • fart +%d" % [_sek(used), pts, speed], Color(0.55, 1.0, 0.65))
	elif ti >= 0:
		down[eid] = true
		streak[player] = 0
		print("[PRYL] spelare %d: fel pryl %s (pilen: %s)" % [player, _name(eid), _name(active)])
		_result("FEL PRYL!", "Pilen pekade på %s" % _name(active), Color(1.0, 0.45, 0.4))
	else:
		streak[player] = 0
		print("[PRYL] spelare %d: miss (%s %s)" % [player, String(hit.get("kind", "-")), eid])
		_result("MISS!", "Ingen träff i målformen", Color(1.0, 0.45, 0.4))


func _finish_player() -> void:
	active = ""
	_point_at("")
	# alla: varje utpekning träffad, eller alla prylar på bordet (fler utpekningar än prylar)
	var all := int(hits[player]) > 0 and int(hits[player]) >= mini(_calls_max(), (_station(player).get("targets", []) as Array).size())
	if all:
		score[player] = int(score[player]) + ALL_BONUS
	var h := int(hits[player])
	var avg := " • snitt %s s" % _sek(float(react[player]) / h) if h > 0 else ""
	_phase("player_result", PLAYER_RESULT_S, "SPELARE %d: %d P" % [player, int(score[player])],
		"%d/%d träffar%s%s" % [h, int(calls[player]), avg, " • alla! +%d" % ALL_BONUS if all else ""], _pcol(player))


# ------------------------------------------------------------------ bild

## Pilen ovanför den utpekade prylen; skulle den hamna under poängraden pekar den i stället upp mot prylen underifrån.
func _point_at(eid: String) -> void:
	if _arrow == null:
		_arrow = _make_arrow()
		add_child(_arrow)
	_arrow.visible = false
	if eid == "" or brk == null or not brk.has_method("entity_box"):
		return
	var b: AABB = brk.call("entity_box", eid)
	if b.size == Vector3.ZERO:
		return
	var k := clampf(float(data.get("distance_m", 20.0)) / 20.0, 0.5, 2.5) # lika stor i bilden på alla avstånd
	var c := b.get_center()
	_arrow.scale = Vector3.ONE * k
	_arrow.rotation = Vector3.ZERO
	_arrow.position = Vector3(c.x, b.end.y + 0.03 * k, c.z)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		var top := cam.unproject_position(_arrow.position + Vector3(0, 0.2 * k, 0))
		if top.y < get_viewport().get_visible_rect().size.y * 0.15:
			_arrow.rotation = Vector3(PI, 0, 0)
			# framför bordsskivan, mot kameran (target_stand är 0,33 m djup), spetsen strax under skivans kant
			var toward := Vector3(cam.global_position.x - c.x, 0.0, cam.global_position.z - c.z).normalized()
			_arrow.position = Vector3(c.x, b.position.y - 0.06 * k, c.z) + toward * maxf(0.25, b.size.length() * 0.5 + 0.05)
	_arrow.visible = true


func _make_arrow() -> Node3D:
	var root := Node3D.new()
	root.name = "Pilen"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = ARROW_COL
	# mörk kontur (baksidan, lite större): pilen syns mot gräs, snö och höstlöv
	var edge := StandardMaterial3D.new()
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge.albedo_color = Color(0.12, 0.08, 0.05)
	edge.cull_mode = BaseMaterial3D.CULL_FRONT
	edge.grow = true
	edge.grow_amount = 0.008
	mat.next_pass = edge
	var tip := CylinderMesh.new() # spetsen nedåt
	tip.top_radius = 0.055
	tip.bottom_radius = 0.0
	tip.height = 0.09
	tip.radial_segments = 16
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.02
	shaft.bottom_radius = 0.02
	shaft.height = 0.11
	shaft.radial_segments = 10
	for part: Array in [[tip, 0.045], [shaft, 0.09 + 0.055]]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0, float(part[1]), 0)
		root.add_child(mi)
	root.visible = false
	return root


func _update_hud() -> void:
	super()
	var line := ""
	if phase == "live":
		line = "Skjut: %s  (%s s)" % [_name(active), _sek(active_s)]
	elif phase == "wait" or phase == "result":
		line = "Pryl %d av %d" % [mini(int(calls[player]) + (1 if phase == "wait" else 0), _calls_max()), _calls_max()]
	_hud_c.text = "PRYLJAKT  %.0f m\n%s" % [float(data.get("distance_m", 20.0)), line]


func _panel(p: int) -> String:
	var mark := "▶ " if p == player and phase != "game_over" else ""
	var h := int(hits[p])
	var avg := "  snitt %s s" % _sek(float(react[p]) / h) if h > 0 else ""
	return "%sSPELARE %d  %d p\n%d träffar%s" % [mark, p, int(score[p]), h, avg]
