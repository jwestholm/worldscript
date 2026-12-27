extends "res://content/kinds/_shared/haunt_node.gd"
## Tavlans spökeffekter (pic_*, så att de inte blandas ihop med lampornas swing): tilt (sätter sig snett med ett ryck), swing (svänger och stannar snett), fall (lossnar
## och slår i golvet, glaset spricker) och wipe (dammet torkas bort i ett svep, som av en osynlig hand). wipe
## kan också göras av spelaren (E framför tavlan): då syns bilden under dammet.

var fallen := false


func haunt(name: String, env: Dictionary) -> void:
	if busy or fallen:
		return
	var hang := get_node_or_null("Hang") as Node3D
	if hang == null:
		return
	var rng: RandomNumberGenerator = env["rng"]
	match name:
		"pic_tilt":
			_done_after(2.0)
			_sound(env, "sound.thud", hang.position, -20.0)
			var to := hang.rotation.z + rng.randf_range(0.14, 0.4) * (1.0 if rng.randf() < 0.5 else -1.0)
			var tw := create_tween()
			tw.tween_property(hang, "rotation:z", clampf(to, -0.7, 0.7), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"pic_swing":
			_done_after(8.0)
			_sound(env, "sound.chain_squeak", hang.position, -16.0)
			var base := hang.rotation.z
			var amp := rng.randf_range(0.25, 0.4)
			var end := rng.randf_range(0.12, 0.3) * (1.0 if rng.randf() < 0.5 else -1.0)
			var tw2 := create_tween()
			tw2.tween_method(func(t: float) -> void:
				hang.rotation.z = lerpf(base, end, minf(1.0, t / 6.0)) + amp * exp(-t * 0.55) * sin(t * 4.2), 0.0, 7.0, 7.0)
		"pic_fall":
			fallen = true
			_done_after(3.0)
			if get_meta("standing", false):
				# En stående ram tippar fram över sin fot på underlaget.
				var tip: Tween = create_tween().set_parallel(true)
				tip.tween_property(hang, "rotation:x", PI * 0.5, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tip.tween_property(hang, "position:y", 0.06, 0.36)
				tip.chain().tween_callback(func() -> void: _sound(env, "sound.thud", hang.position, -10.0))
				return
			var floor_drop := hang.position.y - 0.25
			var tw3 := create_tween()
			tw3.tween_property(hang, "rotation:z", hang.rotation.z + rng.randf_range(-0.3, 0.3), 0.15)
			tw3.tween_property(hang, "position", hang.position + Vector3(0, -floor_drop, 0.12), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw3.parallel().tween_property(hang, "rotation:x", -0.35, 0.42)
			tw3.tween_callback(func() -> void:
				_sound(env, "sound.glass_crack", hang.position, -6.0)
				_sound(env, "sound.thud", hang.position, -8.0))
			tw3.tween_property(hang, "rotation:x", -0.28, 0.2)
		"pic_wipe":
			wipe(rng.randf_range(0.38, 0.62), 1.0 if rng.randf() < 0.5 else -1.0, env)
		_:
			super.haunt(name, env)


## Dammet torkas bort i ett svep (y: var på bilden, 0..1; dir: från vänster eller höger).
func wipe(y: float, dir: float, env: Dictionary = {}) -> void:
	var cv := get_node_or_null("Hang/Canvas") as GeometryInstance3D
	if cv == null or busy:
		return
	_done_after(2.5)
	cv.set_instance_shader_parameter("wipe_y", y)
	cv.set_instance_shader_parameter("wipe_dir", dir)
	if not env.is_empty():
		_sound(env, "sound.wind_soft", (get_node("Hang") as Node3D).position, -18.0)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: cv.set_instance_shader_parameter("wipe", v), 0.0, 1.0, 1.4).set_ease(Tween.EASE_OUT)
