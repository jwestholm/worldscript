extends "res://content/kinds/_shared/haunt_node.gd"
const Prof = preload("res://engine/core/prof.gd")
## Långsam svängning i draget från trasiga fönster: barn med meta "sway" (radianer) vrids runt x och z.

const SOUNDS_EXTRA := ["sound.draft_gust"]

var _t := 0.0


func _process(delta: float) -> void:
	Prof.begin("sway")
	_process_body(delta)
	Prof.end("sway")


func _process_body(delta: float) -> void:
	_t += delta
	for c in get_children():
		var a: float = c.get_meta("sway", 0.0)
		if a > 0.0:
			var ph := float(c.get_index()) * 1.7
			(c as Node3D).rotation.x = a * (sin(_t * 0.9 + ph) * 0.7 + sin(_t * 2.3 + ph * 2.0) * 0.3)
			(c as Node3D).rotation.z = a * 0.4 * sin(_t * 0.6 + ph * 0.5)


## coat_turn: rocken vrider sig långsamt så att framsidan vetter mot en (och står kvar så); sheet_billow:
## lakanet blåser in i rummet i en enda stöt, som när en dörr slås upp någonstans.
func haunt(name: String, env: Dictionary) -> void:
	if busy:
		return
	match name:
		"coat_turn":
			var coat := get_node_or_null("Coat") as Node3D
			var cam: Node3D = env.get("cam")
			if coat == null or cam == null:
				return
			_done_after(9.0)
			_sound(env, "sound.chain_squeak", coat.position, -22.0)
			var to_cam := coat.global_transform.affine_inverse() * cam.global_position
			var want := coat.rotation.y + atan2(to_cam.x, to_cam.z)
			var tw := create_tween()
			tw.tween_property(coat, "rotation:y", want, 6.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		"sheet_billow":
			_done_after(5.0)
			_sound(env, "sound.draft_gust", Vector3.ZERO, -10.0)
			for c in get_children():
				if c.has_meta("sway"):
					var a0: float = c.get_meta("sway")
					c.set_meta("sway", a0 * 6.0)
					var tw2 := create_tween()
					tw2.tween_interval(0.6)
					tw2.tween_callback(func() -> void: c.set_meta("sway", a0))
		_:
			super.haunt(name, env)
