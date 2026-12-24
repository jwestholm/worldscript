extends "res://content/kinds/_shared/haunt_node.gd"
## Journalmappens spöke: pen_write. Pennan reser sig, skriver raderna i "write" bokstav för bokstav (bläcket
## syns där spetsen gått), raspar mot pappret, och lägger sig sedan där den slutade.

const SOUNDS_EXTRA := ["sound.pen_scratch"]
var written := false


func haunt(name: String, env: Dictionary) -> void:
	if name == "pen_write":
		if busy or written:
			return
		_write(env, 7.0)
	else:
		super.haunt(name, env)


func _write(env: Dictionary, dur: float) -> void:
	var note := get_node_or_null("Note") as Node3D
	var ink := get_node_or_null("Note/Write") as GeometryInstance3D
	var pen := get_node_or_null("Pen") as Node3D
	var path: Array = get_meta("write_path", [])
	if note == null or ink == null or pen == null or path.is_empty():
		return
	written = true
	_done_after(dur + 3.0)
	var times: Array = preload("res://content/kinds/dossier/kind.gd").path_times(path)
	# platt lista: [punkt i rotens rum, tid, skriver?]
	var flat: Array = []
	for si in path.size():
		var pts: Array = path[si]
		for i in pts.size():
			flat.append([note.transform * (pts[i] as Vector3), float(times[si][i]), i > 0])
	var back := Vector3(0.3, 0.85, 0.45).normalized()
	var start := pen.transform
	var tip_off := Vector3(0, 0, 0.022)
	var last_stroke := [-1]
	var tw := create_tween()
	# pennan lyfts och ställs på första punkten
	tw.tween_method(func(u: float) -> void:
		var p0: Vector3 = flat[0][0]
		var b := Basis.looking_at(back, Vector3(0, 0, -1))
		var target := Transform3D(b, p0 + Vector3(0, 0.004, 0) - b * tip_off)
		pen.transform = start.interpolate_with(target, smoothstep(0.0, 1.0, u)), 0.0, 1.0, 1.2)
	tw.tween_method(func(r: float) -> void:
		ink.set_instance_shader_parameter("reveal", r)
		var k := 1
		while k < flat.size() - 1 and float(flat[k][1]) < r:
			k += 1
		var a: Array = flat[k - 1]
		var b2: Array = flat[k]
		var f := clampf((r - float(a[1])) / maxf(float(b2[1]) - float(a[1]), 1e-6), 0.0, 1.0)
		var p := (a[0] as Vector3).lerp(b2[0], f)
		var lift := 0.0 if b2[2] else sin(PI * f) * 0.006
		# skrivhanden: pennan vickar lite med strecken
		var wob := Vector3(sin(r * 90.0) * 0.06, 0, cos(r * 70.0) * 0.05)
		var bb := Basis.looking_at((back + wob).normalized(), Vector3(0, 0, -1))
		pen.transform = Transform3D(bb, p + Vector3(0, 0.0004 + lift, 0) - bb * tip_off)
		if b2[2] and k != last_stroke[0] and not a[2]:
			last_stroke[0] = k
			_sound(env, "sound.pen_scratch", p, -14.0), 0.0, 1.0, dur)
	# lägger sig ner bredvid där den slutade
	tw.tween_callback(func() -> void:
		var endp: Vector3 = flat[-1][0]
		var rest := Transform3D(Basis(Vector3.UP, 0.5 + randf() * 0.4), endp + Vector3(0.03, 0.0045, 0.02))
		var tw2 := create_tween()
		tw2.tween_property(pen, "transform", rest, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw2.tween_callback(func() -> void: _sound(env, "sound.thud", endp, -26.0)))
