extends RefCounted
## En aktör i världen: nod (utseende) + beteende (logik). Beteenden styr bara via
## dessa hjälpmetoder, så samma beteende fungerar för människor och djur.

const Rng = preload("res://engine/core/rng.gd")

var id := ""
var node: Node3D
var entity: Dictionary
var ctx: Object
var behavior: Object = null
var pos := Vector2.ZERO
var yaw := 0.0
var player := Vector3.ZERO
var rng: Rng.Stream


func _init(e: Dictionary, n: Node3D, world_ctx: Object) -> void:
	id = e["id"]
	entity = e
	node = n
	ctx = world_ctx
	pos = Vector2(e["x"], e["z"])
	yaw = float(e["rot"])
	rng = Rng.Stream.new(Rng.hash_str(id))


func data(key: String, fallback: Variant = null) -> Variant:
	return entity.get("data", {}).get(key, fallback)


func ground_position() -> Vector2:
	return pos


func player_ground() -> Vector2:
	return Vector2(player.x, player.z)


func set_anim(name: String, speed: float = 0.0) -> void:
	if node.has_method("set_anim"):
		node.set_anim(name, speed)


func look_at_player(on: bool) -> void:
	if on and node.has_method("look_at_point"):
		node.look_at_point(player)
	elif node.has_method("clear_look"):
		node.clear_look()


## Vrid mot en riktning (i markplanet). Returnerar kvarvarande vinkel.
func turn_toward(dir: Vector2, rate: float, delta: float) -> float:
	if dir.length_squared() < 1e-6:
		return 0.0
	var want := atan2(dir.x, dir.y)
	var diff := wrapf(want - yaw, -PI, PI)
	yaw = wrapf(yaw + clampf(diff, -rate * delta, rate * delta), -PI, PI)
	return absf(wrapf(want - yaw, -PI, PI))


## Gå mot en punkt. Returnerar true när framme.
func walk_to(target: Vector2, speed: float, delta: float) -> bool:
	var d := target - pos
	var dist := d.length()
	if dist < 0.05:
		set_anim("idle")
		return true
	turn_toward(d, 4.0, delta)
	pos = pos.move_toward(target, speed * delta)
	set_anim("walk", speed)
	return false


func call_behavior(method: String, args: Array = []) -> void:
	if behavior != null and behavior.has_method(method):
		behavior.callv(method, [self] + args)


func tick(delta: float, player_pos: Vector3) -> void:
	player = player_pos
	if behavior != null:
		behavior.tick(self, delta)
	node.position = Vector3(pos.x, ctx.height(pos.x, pos.y), pos.y)
	node.rotation.y = yaw
