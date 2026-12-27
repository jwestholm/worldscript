extends "res://content/kinds/_shared/haunt_node.gd"

var draft: float = 0.2
var garments: Array[MeshInstance3D] = []
var _time: float = 0.0
var _gust: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	for i: int in garments.size():
		var garment := garments[i]
		if not garment.has_meta("fallen"):
			garment.rotation.x = sin(_time * 2.3 + i * 0.82) * (draft * 0.15 + _gust)


func haunt(effect: String, env: Dictionary) -> void:
	if busy:
		return
	match effect:
		"tear_down":
			_tear_down(env)
		"sway":
			_done_after(4.0)
			var tw := create_tween().set_trans(Tween.TRANS_SINE)
			tw.tween_property(self, "_gust", 0.48, 0.65)
			tw.tween_property(self, "_gust", 0.0, 3.2)


func _tear_down(env: Dictionary) -> void:
	var hanging := garments.filter(func(g: MeshInstance3D) -> bool: return not g.has_meta("fallen"))
	if hanging.is_empty():
		return
	_done_after(2.0)
	var rng: RandomNumberGenerator = env["rng"]
	var count := mini(hanging.size(), rng.randi_range(1, 2))
	for i: int in count:
		var g: MeshInstance3D = hanging.pop_at(rng.randi_range(0, hanging.size() - 1))
		g.set_meta("fallen", true)
		var start := g.position
		# Vid +90° kring x blir lokal +z undersidan. Plagget lägger sig vid sidan av linan.
		var floor_y := g.get_aabb().end.z + 0.006
		var land := Vector3(start.x, floor_y, 0.32)
		var falling := sqrt(2.0 * (start.y - floor_y) / 9.81)
		var tw := create_tween()
		tw.tween_interval(float(i) * 0.16)
		tw.tween_property(g, "position:z", -0.07, 0.14)
		tw.tween_property(g, "position", land, falling).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(g, "rotation", Vector3(PI * 0.5, rng.randf_range(-0.2, 0.2), 0), falling)
		tw.tween_callback(func() -> void: _sound(env, "sound.thud", land, -28.0))
