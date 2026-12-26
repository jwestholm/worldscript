extends "res://content/kinds/_shared/haunt_node.gd"
## Moraklockans rotnod: pendeln (shadern i "Pendulum") går eller står still. knock: det knackar i fodralet och
## pendeln stannar (eller, om den stod still, börjar den gå igen med en knuff).

var running := true
var amp := 0.055


func apply() -> void:
	var w := get_node_or_null("Pendulum") as GeometryInstance3D
	if w:
		w.set_instance_shader_parameter("amp", amp if running else 0.0)
		w.set_instance_shader_parameter("rest", 0.0 if running else 0.012)


## Stannar eller startar pendeln mjukt (sekunder).
func set_running(on: bool, secs: float = 1.2) -> void:
	var w := get_node_or_null("Pendulum") as GeometryInstance3D
	running = on
	if w == null:
		return
	var from := 0.0 if on else amp
	var to := amp if on else 0.0
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: w.set_instance_shader_parameter("amp", a), from, to, secs)


func haunt(name: String, env: Dictionary) -> void:
	if busy:
		return
	if name == "knock":
		_done_after(3.0)
		_sound(env, "sound.pipe_bang", Vector3(0, 1.0, 0.1), -6.0)
		set_running(not running, 0.4 if running else 2.5)
		return
	super.haunt(name, env)
