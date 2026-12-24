extends "res://content/kinds/_shared/haunt_node.gd"
## Långsam svängning i draget från trasiga fönster: barn med meta "sway" (radianer) vrids runt x och z.

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	for c in get_children():
		var a: float = c.get_meta("sway", 0.0)
		if a > 0.0:
			var ph := float(c.get_index()) * 1.7
			(c as Node3D).rotation.x = a * (sin(_t * 0.9 + ph) * 0.7 + sin(_t * 2.3 + ph * 2.0) * 0.3)
			(c as Node3D).rotation.z = a * 0.4 * sin(_t * 0.6 + ph * 0.5)
