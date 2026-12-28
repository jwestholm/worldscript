extends CanvasLayer
## SKJUTPRYLAR (spelregler, inte motor): skjutbanans Skjutprylar (content/games/can_shootout_game.py) med riktiga
## prylar i WorldScript. Två spelare, fem skott var mot sju mål på ett bord 20 m bort; målen har olika poäng (små och
## blanka mer). Träff i följd ger svitbonus (+25 per träff i rad, högst +100), fem av fem ger +500. Vem som har mest
## när båda skjutit vinner. Fysiken och förstörelsen är världens: burken bucklas och flyger, flaskan krossas.
##
## Stationer: varje spelare skjuter vid en egen station (bord i egen höjd och sidled, egen vy) så att den förstas
## nerskjutna prylar inte står kvar; nästa match tar nästa två (skjutbanans lagade hål hamnar inte under nya mål).
## Kantregeln (som originalet): kulhålet har kulans diameter (4,5 mm); når hålets kant målet räknas det.
##
## game_data: distance_m, shots, targets [{name, sub, say, points}], stations [{view, targets: [entity-id per mål]}].

const RangeView = preload("res://engine/player/range_view.gd")
const HOLE_MM := 4.5
const STREAK_STEP := 25
const STREAK_MAX := 100
const PERFECT := 500
const INTRO_S := 1.55
const RESULT_S := 1.8
const PLAYER_RESULT_S := 2.15
const AGAIN_S := 4.0
const STATE_PATH := "user://skjutprylar_station.txt"
const CHEERS := ["KLONK!", "TRÄFF!", "PANG!", "SNYGGT!"]

var main: Node = null
var brk: Node = null
var data: Dictionary = {}
var player := 1
var shots := {1: 0, 2: 0}
var score := {1: 0, 2: 0}
var hits := {1: 0, 2: 0}
var streak := {1: 0, 2: 0}
var best := {1: 0, 2: 0}
var phase := "load" # load intro live result player_result game_over
var phase_until := 0.0
var station := {1: 0, 2: 1}
var down := {} # entity-id -> true: redan träffade (ligger på marken)
var over_title := ""
var rng := RandomNumberGenerator.new()
var _clock := 0.0
var _over_at := 0.0
var _again_shown := false
var _restarting := false
var _want_view := -1
var _hud_l: Label
var _hud_c: Label
var _hud_r: Label
var _center: Label
var _sub: Label
var _band: ColorRect


func setup(main_node: Node, breakables: Node, game_data: Dictionary) -> void:
	main = main_node
	brk = breakables
	data = game_data
	if _hud_l == null:
		_build_ui()
	rng.randomize()
	_restarting = false
	_start_match()


func _start_match() -> void:
	shots = {1: 0, 2: 0}
	score = {1: 0, 2: 0}
	hits = {1: 0, 2: 0}
	streak = {1: 0, 2: 0}
	best = {1: 0, 2: 0}
	down.clear()
	over_title = ""
	# två stationer som inte användes förra matchen (sparas mellan starter, som skjutbanans bordshistorik)
	var n := maxi(1, (data.get("stations", []) as Array).size())
	var first := _next_station(n)
	# --view N (bilder, ljusrapporten): spelare 1 börjar vid stationen med den vyn
	var ua := OS.get_cmdline_user_args()
	var vi := ua.find("--view")
	if vi >= 0 and vi + 1 < ua.size():
		var sts: Array = data.get("stations", [])
		for k: int in sts.size():
			if int((sts[k] as Dictionary).get("view", -1)) == int(ua[vi + 1]) - 1:
				first = k
	station = {1: first % n, 2: (first + 1) % n}
	_start_player(1)


func _next_station(n: int) -> int:
	if main == null:
		return 0 # prov utan spelare: rör inte det riktiga spelets stationsföljd
	var k := 0
	if FileAccess.file_exists(STATE_PATH):
		k = int(FileAccess.get_file_as_string(STATE_PATH).strip_edges())
	var f := FileAccess.open(STATE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(str((k + 2) % maxi(n, 1)))
	return k % maxi(n, 1)


func _start_player(p: int) -> void:
	player = p
	var st: Dictionary = _station(p)
	_want_view = int(st.get("view", 0))
	_hold_view()
	_phase("intro", INTRO_S, "SPELARE %d" % p, "%d skott • %d mål • %.0f meter • välj smart" % [_shots_max(),
		(st.get("targets", []) as Array).size(), float(data.get("distance_m", 20.0))], _pcol(p))


## Kameran vid spelarens station (spelaren ställer sin startvy efter setup när världen byggs: håll fast i introt).
func _hold_view() -> void:
	if main != null and _want_view >= 0 and main.has_method("set_view") and int(main.get("cur_view")) != _want_view:
		main.call("set_view", _want_view)


func _station(p: int) -> Dictionary:
	var sts: Array = data.get("stations", [])
	return sts[int(station[p])] if int(station[p]) < sts.size() else {}


func _shots_max() -> int:
	return int(data.get("shots", 5))


func _phase(name: String, dur: float, title: String, sub: String = "", col: Color = Color.WHITE) -> void:
	phase = name
	phase_until = _clock + dur
	_show(title, sub, col)


func can_shoot() -> bool:
	if brk != null and brk.has_method("is_ready") and not bool(brk.call("is_ready")):
		return false
	return _shooting()


## Skjuttiden: då räknas skotten, kantregeln gäller och målen berättas för skjutbanan (PRYLJAKT ärver och byter).
func _shooting() -> bool:
	return phase == "live"


## Skott utanför skjuttiden: när slutskärmen stått en stund börjar en ny match (världen byggs hel igen).
func click() -> void:
	print("[PRYL] skott utanför skjuttiden (%s)" % phase)
	if phase == "game_over" and _clock - _over_at >= AGAIN_S:
		_restart()


func _restart() -> void:
	if _restarting:
		return
	_restarting = true
	phase = "load"
	_show("", "")
	if main != null and main.has_method("reset_world"):
		main.call("reset_world") # setup() kommer igen när världen står hel
	else:
		_restarting = false
		_start_match()


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_R and main != null:
		_restart()
		get_viewport().set_input_as_handled() # spelarens egen R bygger annars en gång till och nollar matchen


## Kantregeln: missar strålen genom hålets mitt målen men når hålets kant ett mål, går skottet dit (världen tar det
## som vanligt: bucklan, knuffen, krossen). Annars tar världen skottet som det är.
func intercept(o: Vector3, d: Vector3, _age_s: float = 0.0) -> Dictionary:
	if not _shooting() or brk == null or not brk.has_method("entity_at"):
		return {}
	var mid: Dictionary = brk.call("entity_at", o, d, 80.0)
	if _target_index(String(_entity_of(mid))) >= 0:
		return {}
	var cam := get_viewport().get_camera_3d()
	var g: Dictionary = main.get("_range") if main != null else {}
	if cam == null or g.is_empty():
		return {}
	var vs := get_viewport().get_visible_rect().size
	var sp := cam.unproject_position(o + d * 2.0)
	# hålets radie i bildpunkter: 4,5 mm på den riktiga duken (som originalet: hålet har verklig storlek, oberoende
	# av världens skala och målets avstånd)
	# (dukens höjd fyller fönstret när fönstret är bredare än duken: KEEP_HEIGHT i RangeView.apply)
	var px_per_m := vs.y / maxf(float(g.get("h", 0.7)), 0.01) if cam.keep_aspect == Camera3D.KEEP_HEIGHT else vs.x / maxf(float(g.get("w", 0.9)), 0.01)
	var r_px := HOLE_MM * 0.0005 * px_per_m
	var best_d := INF
	var best_ray: Array = []
	for k: int in 12:
		var a := TAU * float(k) / 12.0
		var rr: Array = RangeView.ray(cam, g, sp + Vector2(cos(a), sin(a)) * r_px, vs)
		var h: Dictionary = brk.call("entity_at", rr[0], rr[1], 80.0)
		if _target_index(String(_entity_of(h))) >= 0:
			var dd := float(h["d"])
			# något annat närmare i mitten (en annan pryl): det tog kulan, kanten räknas inte. Bordet räknas inte
			# som hinder (som originalet: hålets kant mot burkens nederkant räknas fast mitten tar bordsskivan)
			if dd < best_d and (mid.is_empty() or dd <= float(mid["d"]) + 0.02 or String(mid.get("kind", "")) == "target_stand"):
				best_d = dd
				best_ray = rr
	if best_ray.is_empty():
		return {}
	print("[PRYL] kantträff")
	return brk.call("shoot", best_ray[0], best_ray[1], main.get("_shoot_cfg"))


## Målen som syns och kan träffas just nu, som rektanglar i fönstrets bildpunkter: [[id, Rect2], ...] (värdläget
## berättar dem för skjutbanan, vars hålsökning då letar i dem först). Tomt utanför skjuttiden.
func regions() -> Array:
	var out: Array = []
	if not _shooting() or brk == null or not brk.has_method("entity_box"):
		return out
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return out
	var vr := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	for id: Variant in _station(player).get("targets", []):
		if down.has(String(id)):
			continue
		var b: AABB = brk.call("entity_box", String(id))
		if b.size == Vector3.ZERO:
			continue
		var r := Rect2()
		for k: int in 8:
			var sp := cam.unproject_position(b.get_endpoint(k))
			r = Rect2(sp, Vector2.ZERO) if k == 0 else r.expand(sp)
		r = r.intersection(vr)
		if r.size.x >= 1.0 and r.size.y >= 1.0:
			out.append([String(id), r])
	return out


static func _entity_of(h: Dictionary) -> String:
	if h.is_empty():
		return ""
	var e: Variant = h.get("entity", "")
	if e is Dictionary:
		return String((e as Dictionary).get("id", ""))
	return String(e)


## Målets nummer (originalets ordning) om id:t är ett mål vid den här spelarens station som inte redan fallit.
func _target_index(eid: String) -> int:
	if eid == "" or down.has(eid):
		return -1
	var ids: Array = _station(player).get("targets", [])
	return ids.find(eid)


func shot(hit: Dictionary) -> void:
	if phase != "live":
		return
	shots[player] = int(shots[player]) + 1
	var eid := _entity_of(hit)
	var ti := _target_index(eid)
	var targets: Array = data.get("targets", [])
	if ti >= 0 and ti < targets.size():
		down[eid] = true
		var t: Dictionary = targets[ti]
		streak[player] = int(streak[player]) + 1
		best[player] = maxi(int(best[player]), int(streak[player]))
		var bonus := mini(STREAK_MAX, maxi(0, int(streak[player]) - 1) * STREAK_STEP)
		var pts := int(t.get("points", 100))
		score[player] = int(score[player]) + pts + bonus
		hits[player] = int(hits[player]) + 1
		var sub := "%s • +%d" % [String(t.get("sub", "")), pts]
		if bonus > 0:
			sub += " • svit +%d" % bonus
		var say := String(t.get("say", ""))
		_phase("result", RESULT_S, say if say != "" else String(CHEERS[rng.randi() % CHEERS.size()]), sub, Color(0.55, 1.0, 0.65))
		print("[PRYL] spelare %d skott %d: träff %s +%d (svit +%d)" % [player, shots[player], t.get("name", ""), pts, bonus])
	else:
		streak[player] = 0
		_phase("result", RESULT_S, "MISS!", "Ingen träff i målformen", Color(1.0, 0.45, 0.4))
		print("[PRYL] spelare %d skott %d: miss (%s %s)" % [player, shots[player], String(hit.get("kind", "-")), eid])


func _process(delta: float) -> void:
	if main == null:
		return
	_clock += delta
	if phase == "intro":
		_hold_view()
	if phase == "intro" and _clock >= phase_until:
		phase = "live"
		_show("", "")
	elif phase == "result" and _clock >= phase_until:
		if int(shots[player]) >= _shots_max():
			_finish_player()
		else:
			phase = "live"
			_show("", "")
	elif phase == "player_result" and _clock >= phase_until:
		if player == 1:
			_start_player(2)
		else:
			_end_game()
	elif phase == "game_over" and not _again_shown and _clock - _over_at >= AGAIN_S:
		_again_shown = true
		_sub.text = _sub.text + "\nSkjut för att spela igen"
	_update_hud()


func _finish_player() -> void:
	if int(hits[player]) == _shots_max():
		score[player] = int(score[player]) + PERFECT
	var perfect := " • 5/5! +%d" % PERFECT if int(hits[player]) == _shots_max() else ""
	_phase("player_result", PLAYER_RESULT_S, "SPELARE %d: %d P" % [player, int(score[player])],
		"%d/%d träffar • bästa svit %d%s" % [int(hits[player]), _shots_max(), int(best[player]), perfect], _pcol(player))


func _end_game() -> void:
	phase = "game_over"
	_over_at = _clock
	_again_shown = false
	var p1 := int(score[1])
	var p2 := int(score[2])
	over_title = "SPELARE 1 VINNER!" if p1 > p2 else ("SPELARE 2 VINNER!" if p2 > p1 else "OAVGJORT!")
	_show(over_title, "%d  -  %d" % [p1, p2], _pcol(1) if p1 > p2 else (_pcol(2) if p2 > p1 else Color.WHITE))
	print("[PRYL] slut: %s %d-%d" % [over_title, p1, p2])


func _pcol(p: int) -> Color:
	return Color(0.4, 0.86, 0.96) if p == 1 else Color(1.0, 0.75, 0.3)


# ------------------------------------------------------------------ bild

func _build_ui() -> void:
	layer = 20
	_band = ColorRect.new()
	_band.color = Color(0.88, 0.93, 0.97, 0.9) # ljus rad: skjutbanans kamera ser hålen i den
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	_hud_l = _label(HORIZONTAL_ALIGNMENT_LEFT, Color(0.12, 0.15, 0.22), Color(1, 1, 1, 0.7), 4)
	_hud_c = _label(HORIZONTAL_ALIGNMENT_CENTER, Color(0.12, 0.15, 0.22), Color(1, 1, 1, 0.7), 4)
	_hud_r = _label(HORIZONTAL_ALIGNMENT_RIGHT, Color(0.12, 0.15, 0.22), Color(1, 1, 1, 0.7), 4)
	_center = _label(HORIZONTAL_ALIGNMENT_CENTER, Color.WHITE, Color(0.08, 0.1, 0.16, 0.9), 10)
	_sub = _label(HORIZONTAL_ALIGNMENT_CENTER, Color.WHITE, Color(0.08, 0.1, 0.16, 0.9), 8)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _label(align: int, col: Color, outline: Color, size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", outline)
	l.add_theme_constant_override("outline_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _show(title: String, sub: String, col: Color = Color.WHITE) -> void:
	if _center == null:
		return
	_center.text = title
	_center.add_theme_color_override("font_color", col)
	_sub.text = sub


func _update_hud() -> void:
	var vs := get_viewport().get_visible_rect().size
	var band_h := vs.y * 0.13
	_band.size = Vector2(vs.x, band_h)
	var fs := int(clampf(vs.y / 30.0, 14.0, 30.0))
	for l: Label in [_hud_l, _hud_c, _hud_r]:
		l.position = Vector2(16, 8)
		l.size = Vector2(vs.x - 32, band_h)
		l.add_theme_font_size_override("font_size", fs)
	_hud_l.text = _panel(1)
	_hud_r.text = _panel(2)
	var left := ""
	if phase == "live" or phase == "result":
		left = "Skott %d av %d" % [mini(int(shots[player]) + (1 if phase == "live" else 0), _shots_max()), _shots_max()]
	_hud_c.text = "SKJUTPRYLAR  %.0f m\n%s" % [float(data.get("distance_m", 20.0)), left]
	var big := int(clampf(vs.y / 11.0, 24.0, 72.0))
	_center.position = Vector2(0, vs.y * 0.3)
	_center.size = Vector2(vs.x, big * 1.4)
	_center.add_theme_font_size_override("font_size", big)
	_sub.position = Vector2(vs.x * 0.08, vs.y * 0.3 + big * 1.5)
	_sub.size = Vector2(vs.x * 0.84, vs.y * 0.3)
	_sub.add_theme_font_size_override("font_size", int(big * 0.42))


func _panel(p: int) -> String:
	var mark := "▶ " if p == player and phase != "game_over" else ""
	var dots := ""
	for k: int in _shots_max():
		dots += "●" if k < int(shots[p]) else "○"
	return "%sSPELARE %d  %d p\n%s  %d träffar" % [mark, p, int(score[p]), dots, int(hits[p])]
