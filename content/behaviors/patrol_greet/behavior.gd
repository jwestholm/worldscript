extends RefCounted
## Går fram och tillbaka längs en rutt, stannar ibland och spanar.
## greet(): stannar, vänder sig mot spelaren och vinkar, går sedan vidare.

var p: Dictionary
var route: Object = null
var d := 0.0
var dir := 1.0
var lo := 0.0
var hi := 0.0
var state := "walk"
var timer := 0.0
var next_pause := 8.0


func setup(a: Object, params: Dictionary) -> void:
	p = params
	route = a.ctx.route(String(a.data("route", "")))
	if route != null:
		d = float(a.data("start_m", 0.0))
		lo = route.length * float(p["range_min"])
		hi = route.length * float(p["range_max"])
		d = clampf(d, lo, hi)
		a.pos = _target()
	next_pause = a.rng.rng(6.0, 14.0)


func _target() -> Vector2:
	var at: Vector2 = route.point_at(d)
	var tan: Vector2 = route.tangent_at(d) * dir
	return at + Vector2(tan.y, -tan.x) * float(p["side_m"])


func tick(a: Object, delta: float) -> void:
	match state:
		"walk":
			if route == null:
				a.set_anim("idle")
				return
			d += dir * float(p["speed_mps"]) * delta
			if d >= hi or d <= lo:
				d = clampf(d, lo, hi)
				dir = -dir
				_pause(a, a.rng.rng(2.0, 4.0))
			next_pause -= delta
			if next_pause <= 0.0 and a.rng.f() < float(p["pause_chance"]) * 4.0:
				_pause(a, a.rng.rng(2.5, 5.0))
			elif next_pause <= 0.0:
				next_pause = a.rng.rng(6.0, 14.0)
			var tgt := _target()
			a.turn_toward(tgt - a.pos, 3.5, delta)
			a.pos = a.pos.move_toward(tgt, float(p["speed_mps"]) * 1.6 * delta)
			a.set_anim("walk", float(p["speed_mps"]))
		"look":
			a.set_anim("look")
			timer -= delta
			if timer <= 0.0:
				state = "walk"
		"greet_turn":
			a.set_anim("idle")
			a.look_at_player(true)
			var left: float = a.turn_toward(a.player_ground() - a.pos, 3.0, delta)
			timer -= delta
			if left < 0.15 or timer <= 0.0:
				state = "greet"
				timer = float(p["wave_s"])
		"greet":
			a.look_at_player(true)
			a.turn_toward(a.player_ground() - a.pos, 2.0, delta)
			a.set_anim("wave")
			timer -= delta
			if timer <= 0.0:
				state = "after"
				timer = 1.2
		"after":
			a.set_anim("idle")
			timer -= delta
			if timer <= 0.0:
				a.look_at_player(false)
				state = "walk"


func _pause(a: Object, s: float) -> void:
	state = "look"
	timer = s
	next_pause = a.rng.rng(8.0, 16.0)


## Regelhandling: hälsa på spelaren.
func greet(_a: Object) -> void:
	if state.begins_with("greet"):
		return
	state = "greet_turn"
	timer = 1.5


func resume(a: Object) -> void:
	a.look_at_player(false)
	state = "walk"
