extends CanvasLayer
## POP THE BALLOON (spelregler, inte motor): skjutbanans tvåspelarspel med samma regler, nu med riktiga ballonger i en
## WorldScript-värld. Spelare 1 har blå ballonger, spelare 2 rosa (skjutbanans kamera ser inte rött). Varje nivå får
## spelare 1 ett skott, sedan spelare 2: SPELARE X -> 3 -> 2 -> 1 -> NU!, sedan 20 sekunder att skjuta. En egen
## ballong = POP (100 poäng och tidsbonus); bara motståndarens = FEL FÄRG och en miss; inget = MISS; tiden ute = miss.
## Tre missar slår ut, men nivån spelas klart. Den som först har poppat alla sina vinner; annars poäng efter 30 nivåer.
## Gula powerups följer med skottet (poäng, större, mindre, långsammare, snabbare, riktning, kaos, frys, blixt,
## dynamit, slump). Världen står still mellan skotten; bara under NU-tiden rör sig ballongerna.
##
## Ballongerna lever i spelytans bildpunkter som originalet (REF_W bred, höjden efter fönstrets form) och visas i
## världen på ett plan strax bakom duken. Ett skott prövas där ballongerna var när det small (age_s), inte där de
## hunnit flyga när träffen kommer fram.

const RangeView = preload("res://engine/player/range_view.gd")
const BalloonKind = preload("res://content/kinds/party_balloon/kind.gd")
const REF_W := 1280.0
const HOLE_PX := 3.0 # kulhålets radie i spelytans bildpunkter (4,5 mm på en 90 cm duk är ~6 px bred)
const LATE_S := 0.6 # så länge efter tiden ett skott får komma fram (det small före, frysningen och kameran tar tid)
const AGAIN_S := 4.0 # vinnarskärmen står minst så länge innan ett skott börjar om
const HIST_S := 1.0
const POWERS := ["score100", "score100", "score250", "score500", "big", "small", "slow", "fast", "dir_left", "dir_right",
	"dir_up", "dir_down", "chaos", "freeze", "lightning", "bomb", "random"]
const POWER_LABEL := {"score100": "+100", "score250": "+250", "score500": "+500", "big": "BIG", "small": "SMALL",
	"slow": "SLOW", "fast": "FAST", "dir_left": "←", "dir_right": "→", "dir_up": "↑", "dir_down": "↓", "chaos": "C",
	"freeze": "ICE", "lightning": "⚡", "bomb": "BOMB", "random": "?"}

var main: Node = null
var brk: Node = null
var data: Dictionary = {}
var cfg := {}
var balloons: Array = [] # {kind, owner, power, x, y, vx, vy, r, alive, node, phase, switch_at, hist}
var mods := {}
var score := {1: 0, 2: 0}
var misses := {1: 0, 2: 0}
var remaining := {1: 0, 2: 0}
var level := 1
var player := 1
var phase := "load" # intro count3 count2 count1 now live processing result game_over
var phase_until := 0.0
var turn_started := 0.0
var freeze_until := 0.0
var over_title := ""
var over_reason := ""
var rng := RandomNumberGenerator.new()
var _clock := 0.0
var _root: Node3D = null
var _kind: Object = null
var _hud_l: Label
var _hud_c: Label
var _hud_r: Label
var _center: Label
var _sub: Label
var _band: ColorRect
var _ref_h := 720.0
var _pops_this_frame := 0
var _made := 0
var _age_s := 0.0 # skottets ålder medan det avgörs (powerups prövas också där ballongerna var)
var _over_at := 0.0
var _again_shown := false


func setup(main_node: Node, breakables: Node, game_data: Dictionary) -> void:
	main = main_node
	brk = breakables
	data = game_data
	cfg = {
		"balloons": int(data.get("balloons", 30)), "levels": int(data.get("levels", 30)), "misses": int(data.get("misses", 3)),
		"shot_s": float(data.get("shot_s", 20.0)), "radius": float(data.get("radius_px", 24.0)),
		"power_radius": float(data.get("power_radius_px", 23.0)), "top": float(data.get("top_px", 104.0)),
		"depth": float(data.get("depth_m", 0.5)), "speed": float(data.get("speed", 1.0)),
	}
	var colors: Array = data.get("colors", [[0.45, 0.72, 1.0], [1.0, 0.67, 0.65]])
	cfg["c1"] = colors[0]
	cfg["c2"] = colors[1] if colors.size() > 1 else [1.0, 0.67, 0.65]
	cfg["cp"] = data.get("power_color", [1.0, 0.84, 0.25])
	if _hud_l == null:
		_build_ui()
	_kind = load("res://content/kinds/party_balloon/kind.gd").new()
	var au: Object = main.get("audio") if main != null else null
	if au != null and au.has_method("require"):
		au.call("require", ["balloon_pop"])
	reset_game()


# ------------------------------------------------------------------ regler (samma som skjutbanans pop_the_balloon)

func reset_game() -> void:
	# eget frö = samma parti varje gång (prov, tester); annars nytt varje gång, som originalet
	var sd := String(data.get("seed", ""))
	if sd != "":
		rng.seed = hash(sd)
	else:
		rng.randomize()
	mods = {1: _mods0(), 2: _mods0()}
	score = {1: 0, 2: 0}
	misses = {1: 0, 2: 0}
	remaining = {1: int(cfg["balloons"]), 2: int(cfg["balloons"])}
	level = 1
	player = 1
	freeze_until = 0.0
	over_title = ""
	over_reason = ""
	_ref_h = _ref_height()
	_clear()
	for owner: int in [1, 2]:
		for k: int in int(cfg["balloons"]):
			balloons.append(_make(owner, "player", ""))
	_start_turn(1)


static func _mods0() -> Dictionary:
	return {"size": 1.0, "speed": 1.0, "chaos": 1.0, "dir": "", "freeze": false}


func _make(owner: int, kind: String, power: String) -> Dictionary:
	var r: float = cfg["radius"] if kind == "player" else cfg["power_radius"]
	var xy := _spawn_xy(r)
	var sp := rng.randf_range(28.0, 46.0) * float(cfg["speed"])
	var a := rng.randf_range(0.0, TAU)
	var f := 1.0 if kind == "player" else 0.85
	_made += 1
	return {"kind": kind, "owner": owner, "power": power, "x": xy.x, "y": xy.y, "vx": cos(a) * sp * f, "vy": sin(a) * sp * f,
		"r": r, "alive": true, "node": null, "phase": rng.randf_range(0.0, TAU), "layer": (_made * 5) % 8,
		"switch_at": _clock + rng.randf_range(0.45, 1.2) * (1.0 if kind == "player" else 1.4), "hist": []}


func _spawn_xy(r: float) -> Vector2:
	var left := r + 8.0
	var top: float = cfg["top"] + r
	var right := maxf(left + 1.0, REF_W - r - 8.0)
	var bottom := maxf(top + 1.0, _ref_h - r - 8.0)
	for k: int in 50:
		var p := Vector2(rng.randf_range(left, right), rng.randf_range(top, bottom))
		var ok := true
		for b: Dictionary in balloons:
			if b["alive"] and p.distance_to(Vector2(b["x"], b["y"])) < (float(b["r"]) + r) * 0.55:
				ok = false
				break
		if ok:
			return p
	return Vector2(rng.randf_range(left, right), rng.randf_range(top, bottom))


func radius_of(b: Dictionary) -> float:
	return float(b["r"]) * (float(mods[b["owner"]]["size"]) if b["kind"] == "player" else 1.0)


func _start_turn(p: int) -> void:
	player = p
	var powers := 0
	for b: Dictionary in balloons:
		if b["alive"] and b["kind"] == "power":
			powers += 1
	if powers < 5:
		var pw: String = POWERS[rng.randi() % POWERS.size()]
		balloons.append(_make(0, "power", pw))
	_phase("intro", 0.72, "SPELARE %d" % p, "", _pcol(p))


func _phase(name: String, dur: float, title: String, sub: String = "", col: Color = Color.WHITE) -> void:
	phase = name
	phase_until = _clock + dur
	_show(title, sub, col)


func _advance() -> void:
	match phase:
		"intro":
			_phase("count3", 0.58, "3", "", _pcol(player))
		"count3":
			_phase("count2", 0.58, "2", "", _pcol(player))
		"count2":
			_phase("count1", 0.58, "1", "", _pcol(player))
		"count1":
			_phase("now", 0.52, "NU!", "", _pcol(player))
		"now":
			phase = "live"
			turn_started = _clock
			_show("", "")
			if mods[player]["freeze"]:
				mods[player]["freeze"] = false
				freeze_until = _clock + 4.0
			else:
				freeze_until = 0.0
		"result":
			_after_result()


func _after_result() -> void:
	if player == 1:
		_start_turn(2)
		return
	if _resolve_end():
		return
	level += 1
	_start_turn(1)


func _resolve_end() -> bool:
	var d1: bool = remaining[1] <= 0
	var d2: bool = remaining[2] <= 0
	var o1: bool = misses[1] >= int(cfg["misses"])
	var o2: bool = misses[2] >= int(cfg["misses"])
	var n := int(cfg["balloons"])
	if d1 or d2:
		if d1 and d2:
			_by_score("Båda poppade sin sista ballong på samma nivå.")
		elif d1:
			_end("SPELARE 1 VINNER!", "Alla %d blå ballonger är poppade." % n)
		else:
			_end("SPELARE 2 VINNER!", "Alla %d rosa ballonger är poppade." % n)
		return true
	if o1 or o2:
		if o1 and o2:
			_by_score("Båda nådde %d missar på samma nivå." % int(cfg["misses"]))
		elif o1:
			_end("SPELARE 2 VINNER!", "Spelare 1 fick %d missar." % int(cfg["misses"]))
		else:
			_end("SPELARE 1 VINNER!", "Spelare 2 fick %d missar." % int(cfg["misses"]))
		return true
	if level >= int(cfg["levels"]):
		_by_score("%d nivåer spelade." % int(cfg["levels"]))
		return true
	return false


func _by_score(reason: String) -> void:
	if score[1] > score[2]:
		_end("SPELARE 1 VINNER!", reason + " Högst poäng avgör.")
	elif score[2] > score[1]:
		_end("SPELARE 2 VINNER!", reason + " Högst poäng avgör.")
	else:
		_end("OAVGJORT!", reason + " Poängen är också lika.")


func _end(title: String, reason: String) -> void:
	phase = "game_over"
	over_title = title
	over_reason = reason
	_over_at = _clock
	_again_shown = false
	_show(title, reason, Color(1, 0.95, 0.7))


## Ett skott på punkten (spelytans bildpunkter). Ballongerna prövas där de var för age_s sedan.
func resolve_shot(x: float, y: float, age_s: float = 0.0) -> Dictionary:
	if phase != "live":
		return {}
	# skottet gick för age_s sedan: efter tiden räknas det som TIME OUT, tidsbonusen räknas från när det small
	var shot_t := _clock - age_s - turn_started
	if shot_t > float(cfg["shot_s"]):
		_time_out()
		return {"result": "timeout"}
	phase = "processing"
	_age_s = age_s
	var hits: Array = []
	for b: Dictionary in balloons:
		if b["alive"] and _contains(b, x, y, age_s):
			hits.append(b)
	var power_hits := hits.filter(func(b: Dictionary) -> bool: return b["kind"] == "power")
	var msgs: Array = []
	for b: Dictionary in power_hits:
		msgs.append(_apply_power(b))
	var normal := hits.filter(func(b: Dictionary) -> bool: return b["kind"] == "player" and b["alive"])
	var own := normal.filter(func(b: Dictionary) -> bool: return int(b["owner"]) == player)
	var enemy := normal.filter(func(b: Dictionary) -> bool: return int(b["owner"]) != player)
	if not own.is_empty():
		for b: Dictionary in own:
			_pop_player(b, player)
		for b: Dictionary in enemy:
			_pop_player(b, 0)
		var left := maxf(0.0, float(cfg["shot_s"]) - shot_t)
		var bonus := int(left) * 5
		score[player] += bonus
		var det: Array = ["1 egen" if own.size() == 1 else "%d egna" % own.size(), "tidsbonus +%d" % bonus]
		if not enemy.is_empty():
			det.append("%d av motståndarens följde med" % enemy.size())
		det.append_array(msgs)
		var n := own.size() + enemy.size() + power_hits.size()
		_phase("result", 1.35, "POP x%d!" % n if n > 1 else "POP!", " • ".join(det), Color(0.55, 1.0, 0.65))
		return {"result": "pop", "own": own.size(), "enemy": enemy.size(), "power": power_hits.size()}
	if not power_hits.is_empty():
		_phase("result", 1.35, "POWER UP!", " • ".join(msgs), Color(1.0, 0.88, 0.3))
		return {"result": "power", "power": power_hits.size()}
	if not enemy.is_empty():
		for b: Dictionary in enemy:
			_pop_player(b, 0)
		_miss()
		_phase("result", 1.35, "FEL FÄRG!", "%d motståndarballong poppad • MISS %d/%d" % [enemy.size(), misses[player], int(cfg["misses"])], Color(1.0, 0.45, 0.4))
		return {"result": "wrong", "enemy": enemy.size()}
	_miss()
	_phase("result", 1.35, "MISS!", "MISS %d/%d" % [misses[player], int(cfg["misses"])], Color(1.0, 0.45, 0.4))
	return {"result": "miss"}


## Träff om kulhålet når ballongens form som den ritas (kindens profil: smal nertill vid knuten, bredast en bit
## över mitten; originalets ellips r x 1,22r var bredare nertill än ballongen).
func _contains(b: Dictionary, x: float, y: float, age_s: float) -> bool:
	var p := _back(b, age_s)
	var r := maxf(1.0, radius_of(b))
	var yu := -(y - p.y) / r # uppåt positiv, i radier
	var prof: Array = BalloonKind.PROF
	var lo: Array = prof[0]
	var hi: Array = prof[prof.size() - 1]
	var tol := HOLE_PX / r
	if yu < float(lo[1]) - tol or yu > float(hi[1]) + tol:
		return false
	return absf(x - p.x) <= half_width(clampf(yu, float(lo[1]), float(hi[1]))) * r + HOLE_PX


## Ballongens halva bredd (i radier) på höjden yu (radier, uppåt positiv).
static func half_width(yu: float) -> float:
	var prof: Array = BalloonKind.PROF
	for i: int in range(1, prof.size()):
		var a: Array = prof[i - 1]
		var c: Array = prof[i]
		if yu <= float(c[1]):
			var t := clampf((yu - float(a[1])) / maxf(float(c[1]) - float(a[1]), 1e-6), 0.0, 1.0)
			return lerpf(float(a[0]), float(c[0]), t)
	return 0.0


## Där ballongen var när skottet som avgörs nu gick.
func _pos(b: Dictionary) -> Vector2:
	return _back(b, _age_s)


func _miss() -> void:
	misses[player] = mini(int(cfg["misses"]), int(misses[player]) + 1)


func _apply_power(b: Dictionary) -> String:
	var pw := String(b["power"])
	var at := _pos(b)
	var px := at.x
	var py := at.y
	_kill(b)
	var me := player
	var other := 2 if me == 1 else 1
	match pw:
		"score100", "score250", "score500":
			var v := int(pw.substr(5))
			score[me] += v
			return "+%d POÄNG" % v
		"big":
			mods[me]["size"] = minf(1.4, float(mods[me]["size"]) + 0.1)
			return "BIG +1"
		"small":
			mods[other]["size"] = maxf(0.6, float(mods[other]["size"]) - 0.1)
			return "MOTSTÅNDAREN MINDRE"
		"slow":
			mods[me]["speed"] = maxf(0.6, float(mods[me]["speed"]) - 0.1)
			return "DINA LÅNGSAMMARE"
		"fast":
			mods[other]["speed"] = minf(1.6, float(mods[other]["speed"]) + 0.1)
			return "MOTSTÅNDAREN SNABBARE"
		"dir_left", "dir_right", "dir_up", "dir_down":
			var dname := pw.substr(4)
			mods[me]["dir"] = dname
			return "RIKTNING %s" % {"left": "← VÄNSTER", "right": "→ HÖGER", "up": "↑ UPP", "down": "↓ NER"}[dname]
		"chaos":
			mods[other]["chaos"] = minf(3.0, float(mods[other]["chaos"]) + 0.35)
			return "MOTSTÅNDAREN: CHAOS"
		"freeze":
			mods[me]["freeze"] = true
			return "FREEZE READY"
		"lightning":
			var t := _near(px, py, me, 155.0)
			for x: Dictionary in t:
				_pop_player(x, me)
			return "BLIXT: %d EGNA POP" % t.size()
		"bomb":
			var own := 0
			var enemy := 0
			for x: Dictionary in balloons:
				if x["alive"] and x["kind"] == "player" and _pos(x).distance_to(Vector2(px, py)) <= 175.0:
					if int(x["owner"]) == me:
						own += 1
						_pop_player(x, me)
					else:
						enemy += 1
						_pop_player(x, 0)
			if enemy > 0:
				_miss()
			return "DYNAMIT: %d EGNA / %d MOTSTÅNDARE" % [own, enemy] + (" / 1 MISS" if enemy > 0 else "")
		"random":
			return _random_power(me, other)
	return pw.to_upper()


func _random_power(me: int, other: int) -> String:
	var outs := ["bigger", "slower", "enemy_fast", "enemy_small", "heal_miss", "take_miss", "mega_pop", "chaos_self", "reset_bad"]
	match String(outs[rng.randi() % outs.size()]):
		"bigger":
			mods[me]["size"] = minf(1.4, float(mods[me]["size"]) + 0.2)
			return "RANDOM: JACKPOT +20% STORLEK"
		"slower":
			mods[me]["speed"] = maxf(0.6, float(mods[me]["speed"]) - 0.2)
			return "RANDOM: -20% FART"
		"enemy_fast":
			mods[other]["speed"] = minf(1.6, float(mods[other]["speed"]) + 0.2)
			return "RANDOM: MOTSTÅNDAREN +20% FART"
		"enemy_small":
			mods[other]["size"] = maxf(0.6, float(mods[other]["size"]) - 0.2)
			return "RANDOM: MOTSTÅNDAREN -20% STORLEK"
		"heal_miss":
			misses[me] = maxi(0, int(misses[me]) - 1)
			return "RANDOM: EN MISS ÅTERSTÄLLD"
		"take_miss":
			_miss()
			return "RANDOM: BACKFIRE - 1 MISS"
		"mega_pop":
			var own: Array = balloons.filter(func(b: Dictionary) -> bool: return b["alive"] and b["kind"] == "player" and int(b["owner"]) == me)
			for i: int in range(own.size() - 1, 0, -1):
				var j := rng.randi() % (i + 1)
				var t: Variant = own[i]
				own[i] = own[j]
				own[j] = t
			own = own.slice(0, mini(5, own.size()))
			for b: Dictionary in own:
				_pop_player(b, me)
			return "RANDOM: MEGA POP x%d" % own.size()
		"chaos_self":
			mods[me]["chaos"] = minf(3.0, float(mods[me]["chaos"]) + 0.7)
			return "RANDOM: DINA BALLONGER CHAOS"
	mods[me]["speed"] = minf(float(mods[me]["speed"]), 1.0)
	mods[me]["size"] = maxf(float(mods[me]["size"]), 1.0)
	mods[me]["chaos"] = 1.0
	return "RANDOM: NEGATIVA MODS RESET"


func _near(x: float, y: float, owner: int, r: float) -> Array:
	return balloons.filter(func(b: Dictionary) -> bool: return b["alive"] and b["kind"] == "player" and int(b["owner"]) == owner and _pos(b).distance_to(Vector2(x, y)) <= r)


func _pop_player(b: Dictionary, score_owner: int) -> void:
	if not b["alive"] or b["kind"] != "player":
		return
	_kill(b)
	remaining[b["owner"]] = maxi(0, int(remaining[b["owner"]]) - 1)
	if score_owner == int(b["owner"]):
		score[score_owner] += 100


func _kill(b: Dictionary) -> void:
	b["alive"] = false
	var nd: Variant = b.get("node")
	if nd != null and is_instance_valid(nd) and (nd as Node).has_method("pop"):
		(nd as Node).call("pop")
		_pop_sound()
	b["node"] = null


## Smällen när en ballong spricker (platt: på skjutbanan står ballongerna vid duken, framför skytten); högst
## några på samma gång när blixten eller dynamiten tar många.
func _pop_sound() -> void:
	var au: Object = main.get("audio") if main != null else null
	if au == null or not au.has_method("play_flat") or _pops_this_frame >= 4:
		return
	_pops_this_frame += 1
	au.call("play_flat", "balloon_pop", -6.0 - 2.0 * float(_pops_this_frame - 1), rng.randf_range(0.9, 1.15))


# ------------------------------------------------------------------ rörelse (bara under NU-tiden)

func step(dt: float) -> void:
	if phase != "live":
		return
	# en stund extra: ett skott som small före tiden kan vara på väg (frysningen, kameran)
	if _clock - turn_started >= float(cfg["shot_s"]) + LATE_S:
		_time_out()
		return
	if _clock - turn_started >= float(cfg["shot_s"]):
		return # tiden är ute: ballongerna står still medan sena skott kommer fram
	if _clock < freeze_until:
		return
	var lm := 1.0 + float(level - 1) * 0.018
	for b: Dictionary in balloons:
		if not b["alive"]:
			continue
		var mul := lm
		if b["kind"] == "player":
			var m: Dictionary = mods[b["owner"]]
			mul *= float(m["speed"])
			var push := 36.0 * dt
			match String(m["dir"]):
				"right":
					b["vx"] += push
				"left":
					b["vx"] -= push
				"up":
					b["vy"] -= push
				"down":
					b["vy"] += push
			var ch := float(m["chaos"])
			if ch > 1.0:
				b["phase"] = float(b["phase"]) + dt * (2.1 + ch)
				var lf := (ch - 1.0) * 58.0
				b["vx"] += cos(b["phase"]) * lf * dt
				b["vy"] += sin(b["phase"]) * lf * dt
				if _clock >= float(b["switch_at"]):
					var turn := (ch - 1.0) * 38.0
					b["vx"] += rng.randf_range(-turn, turn)
					b["vy"] += rng.randf_range(-turn, turn)
					if rng.randf() < 0.42:
						var ovx := float(b["vx"])
						b["vx"] = -float(b["vy"])
						b["vy"] = ovx * (1.0 if rng.randf() < 0.5 else -1.0)
					b["switch_at"] = _clock + rng.randf_range(0.22, 0.6) / ch
		else:
			mul *= 0.9
		var vmax := 78.0 * float(cfg["speed"])
		b["vx"] = clampf(b["vx"], -vmax, vmax)
		b["vy"] = clampf(b["vy"], -vmax, vmax)
		b["x"] = float(b["x"]) + float(b["vx"]) * mul * dt
		b["y"] = float(b["y"]) + float(b["vy"]) * mul * dt
		_bounce(b)


func _time_out() -> void:
	phase = "processing"
	_miss()
	_phase("result", 1.35, "TIME OUT!", "MISS %d/%d" % [misses[player], int(cfg["misses"])], Color(1.0, 0.45, 0.4))


func _bounce(b: Dictionary) -> void:
	var r := radius_of(b)
	var top: float = cfg["top"] + r
	if b["x"] <= r:
		b["x"] = r
		b["vx"] = absf(b["vx"])
	elif b["x"] >= REF_W - r:
		b["x"] = REF_W - r
		b["vx"] = -absf(b["vx"])
	if b["y"] <= top:
		b["y"] = top
		b["vy"] = absf(b["vy"])
	elif b["y"] >= _ref_h - r:
		b["y"] = _ref_h - r
		b["vy"] = -absf(b["vy"])


func _remember() -> void:
	for b: Dictionary in balloons:
		if not b["alive"]:
			continue
		var h: Array = b["hist"]
		h.append([_clock, float(b["x"]), float(b["y"])])
		while h.size() > 2 and _clock - float(h[0][0]) > HIST_S:
			h.pop_front()


## Där ballongen var för age_s sedan (mellan två sparade lägen); nu om historiken inte räcker.
func _back(b: Dictionary, age_s: float) -> Vector2:
	var h: Array = b["hist"]
	var want := _clock - age_s
	if age_s <= 0.0 or h.is_empty():
		return Vector2(b["x"], b["y"])
	if want <= float(h[0][0]):
		return Vector2(h[0][1], h[0][2])
	for i: int in range(h.size() - 1, 0, -1):
		var a: Array = h[i - 1]
		var c: Array = h[i]
		if float(a[0]) <= want and want <= float(c[0]):
			var t := (want - float(a[0])) / maxf(float(c[0]) - float(a[0]), 1e-6)
			return Vector2(lerpf(a[1], c[1], t), lerpf(a[2], c[2], t))
	return Vector2(b["x"], b["y"])


# ------------------------------------------------------------------ värden och spelaren

func can_shoot() -> bool:
	return phase == "live"


## Skott utanför NU-tiden: när vinnarskärmen stått en stund börjar det om (ett vilset skott eller en dubbel
## träff direkt efter sista skottet tar inte bort den innan någon hunnit läsa).
func click() -> void:
	print("[POP] skott utanför NU-tiden (%s)" % phase)
	if phase == "game_over" and _clock - _over_at >= AGAIN_S:
		reset_game()


## R börjar om (som originalet; skjutbanan skickar KEY R).
func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_R and main != null:
		reset_game()
		get_viewport().set_input_as_handled() # spelarens egen R bygger annars om hela världen också


## Skottet tas före världen: punkten på duken i spelytans bildpunkter. Träffar det en ballong stannar kulan där;
## annars går den vidare in i världen (ett hål i trädet bakom), men skottet är förbrukat.
func intercept(o: Vector3, d: Vector3, age_s: float = 0.0) -> Dictionary:
	var cam := get_viewport().get_camera_3d()
	if cam == null or phase != "live":
		return {}
	var vs := get_viewport().get_visible_rect().size
	var sp := cam.unproject_position(o + d * (cfg["depth"] as float))
	var x := sp.x / vs.x * REF_W
	var y := sp.y / vs.y * _ref_h
	var hit_any := false
	for b: Dictionary in balloons:
		if b["alive"] and _contains(b, x, y, age_s):
			hit_any = true
	var res := resolve_shot(x, y, age_s)
	print("[POP] spelare %d nivå %d: %s vid %.0f,%.0f (för %.0f ms sedan)" % [player, level, String(res.get("result", "-")), x, y, age_s * 1000.0])
	if not hit_any:
		return {}
	return {"kind": "party_balloon", "material": "latex", "pos": o + d * (cam.near + float(cfg["depth"])), "entity": "ballong", "result": res.get("result", "")}


func _process(delta: float) -> void:
	if main == null:
		return
	_clock += delta
	_pops_this_frame = 0
	_follow_window()
	if phase == "game_over" and not _again_shown and _clock - _over_at >= AGAIN_S:
		_again_shown = true
		_show(over_title, over_reason + "\nSkjut för att spela igen", Color(1, 0.95, 0.7))
	if phase in ["intro", "count3", "count2", "count1", "now", "result"] and _clock >= phase_until:
		_advance()
	step(delta)
	_remember()
	_place_nodes()
	_update_hud()


## Fönstret byter form: spelytans höjd följer med och ballongerna behåller sin plats i bilden.
func _follow_window() -> void:
	var rh := _ref_height()
	if absf(rh - _ref_h) < 0.5:
		return
	var k := rh / maxf(_ref_h, 1.0)
	for b: Dictionary in balloons:
		b["y"] = float(b["y"]) * k
		for h: Array in b["hist"]:
			h[2] = float(h[2]) * k
	_ref_h = rh


func _ref_height() -> float:
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	return REF_W * vs.y / maxf(vs.x, 1.0)


## Ballongerna i världen: ett plan depth_m bakom duken, samma bildpunkt som i spelytan.
func _place_nodes() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _root == null or not is_instance_valid(_root):
		_root = Node3D.new()
		_root.name = "Ballonger"
		main.add_child(_root)
	var vs := get_viewport().get_visible_rect().size
	var depth: float = cam.near + float(cfg["depth"])
	var w_m := RangeView.point(cam, Vector2(0, vs.y * 0.5), vs, depth).distance_to(RangeView.point(cam, Vector2(vs.x, vs.y * 0.5), vs, depth))
	# ett lager djupare än en ballong är tjock (största storleken), så att två lager aldrig skär varandra
	var layer_m := minf(0.2, 2.0 * 1.45 * float(cfg["radius"]) / REF_W * w_m)
	for b: Dictionary in balloons:
		if not b["alive"]:
			continue
		var nd: Node3D = b["node"] if b["node"] != null and is_instance_valid(b["node"]) else null
		if nd == null:
			var col: Array = cfg["c1"] if int(b["owner"]) == 1 else (cfg["c2"] if int(b["owner"]) == 2 else cfg["cp"])
			nd = _kind.call("node", {"id": "ballong/%d" % balloons.find(b)}, {"color": col, "radius_m": 0.14,
				"label": POWER_LABEL.get(b["power"], "") if b["kind"] == "power" else ""}, main.get("style"), main.get("ctx"))
			_root.add_child(nd)
			b["node"] = nd
			# skuggor av ballonger som svävar tätt framför varandra blir bara prickar (skuggkartans upplösning)
			for c: Node in nd.get_children():
				if c is GeometryInstance3D:
					(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# lite olika djup (som riktiga ballonger): de som överlappar skär inte in i varandra. Storleken följer
		# djupet så att ballongen fyller samma bildpunkter (träffen prövas i bildplanet)
		var dk := depth + layer_m * float(b.get("layer", 0))
		# inte cam.project_position: den tar inte med skjutbanevyns frustum_offset (ballongerna ritades en radie
		# ovanför där träffen prövas)
		var p := RangeView.point(cam, Vector2(float(b["x"]) / REF_W * vs.x, float(b["y"]) / _ref_h * vs.y), vs, dk)
		nd.global_position = p
		nd.scale = Vector3.ONE * (radius_of(b) / REF_W * w_m * (dk / depth) / 0.14)
		nd.rotation.z = 0.06 * sin(_clock * 0.9 + float(b["phase"])) if phase == "live" else nd.rotation.z


func _clear() -> void:
	for b: Dictionary in balloons:
		var nd: Variant = b.get("node")
		if nd != null and is_instance_valid(nd):
			(nd as Node).queue_free()
	balloons.clear()


func _pcol(p: int) -> Color:
	var c: Array = cfg["c1"] if p == 1 else cfg["c2"]
	return Color(c[0], c[1], c[2])


# ------------------------------------------------------------------ bild

func _build_ui() -> void:
	layer = 20
	_band = ColorRect.new()
	_band.color = Color(0.88, 0.93, 0.97, 0.9) # ljus rad: skjutbanans kamera ser hålen i den
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	_hud_l = _label(22, HORIZONTAL_ALIGNMENT_LEFT)
	_hud_c = _label(22, HORIZONTAL_ALIGNMENT_CENTER)
	_hud_r = _label(22, HORIZONTAL_ALIGNMENT_RIGHT)
	_center = _label(54, HORIZONTAL_ALIGNMENT_CENTER)
	_center.add_theme_color_override("font_outline_color", Color(0.08, 0.1, 0.16, 0.9))
	_center.add_theme_constant_override("outline_size", 10)
	_sub = _label(26, HORIZONTAL_ALIGNMENT_CENTER)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.add_theme_color_override("font_color", Color.WHITE)
	_sub.add_theme_color_override("font_outline_color", Color(0.08, 0.1, 0.16, 0.9))
	_sub.add_theme_constant_override("outline_size", 8)


func _label(font: int, align: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", Color(0.12, 0.15, 0.22))
	l.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.7))
	l.add_theme_constant_override("outline_size", 4)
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
	var band_h: float = float(cfg["top"]) / _ref_h * vs.y * 0.9
	_band.position = Vector2.ZERO
	_band.size = Vector2(vs.x, band_h)
	for l: Label in [_hud_l, _hud_c, _hud_r]:
		l.position = Vector2(16, 10)
		l.size = Vector2(vs.x - 32, band_h)
		l.add_theme_font_size_override("font_size", int(clampf(vs.y / 30.0, 14.0, 30.0)))
	_hud_l.text = _panel(1)
	_hud_r.text = _panel(2)
	var t := ""
	if phase == "live":
		t = "%d s" % int(ceilf(maxf(0.0, float(cfg["shot_s"]) - (_clock - turn_started))))
		if _clock < freeze_until:
			t += "  ICE"
	_hud_c.text = String(data.get("title", "POP THE BALLOON")) + "\nNivå %d/%d   %s" % [level, int(cfg["levels"]), t]
	_center.position = Vector2(0, vs.y * 0.36)
	_center.size = Vector2(vs.x, vs.y * 0.3)
	var big := int(clampf(vs.y / 11.0, 24.0, 72.0))
	_center.add_theme_font_size_override("font_size", big)
	_sub.position = Vector2(vs.x * 0.08, vs.y * 0.36 + big * 1.5)
	_sub.size = Vector2(vs.x * 0.84, vs.y * 0.3)
	_sub.add_theme_font_size_override("font_size", int(big * 0.42))


func _panel(p: int) -> String:
	var dots := ""
	for k: int in int(cfg["misses"]):
		dots += "●" if k < int(misses[p]) else "○"
	var mark := "▶ " if p == player and phase != "game_over" else ""
	return "%sSPELARE %d  %d p\nKvar %d   Miss %s" % [mark, p, int(score[p]), int(remaining[p]), dots]
