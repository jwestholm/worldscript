extends Node3D
## Kamerans lilla röda lysdiod blinkar: kort och diskret, var 2 s. När ljuset släcks utifrån (skjuten sönder, strömmen gick:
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
	var on := fposmod(_t + phase, 2.0) < 0.12 and light.visible
	led.visible = on
