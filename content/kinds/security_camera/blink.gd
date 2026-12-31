extends Node3D
## Kamerans röda lampa blinkar: kort sken var 1,6 s. När ljuset släcks utifrån (skjuten sönder, strömmen gick:
## lampans ljus är dolt) är lampan släckt.
var led: MeshInstance3D
var light: OmniLight3D
var phase := 0.0
var _t := 0.0


func _process(delta: float) -> void:
	if led == null or light == null or not is_instance_valid(led) or not is_instance_valid(light):
		set_process(false)
		return
	_t += delta
	var on := fposmod(_t + phase, 1.6) < 0.2 and light.visible
	led.visible = on
	light.light_energy = 0.25 if on else 0.0
