extends Node3D
## Ballongens drift: rakt med vinden från startpunkten, långsamt gupp och vridning, börjar om efter drift_m.
## Brännaren flammar till några sekunder åt gången. Bara presentation.

var _body: Node3D
var _flame: Node3D
var _light: OmniLight3D
var _h := 250.0
var _v := Vector2(1.2, 0.4)
var _span := 900.0
var _t := 0.0
var _burn := 0.0


func setup(body: Node3D, flame: Node3D, light: OmniLight3D, h: float, v: Vector2, span: float, phase: float) -> void:
	_body = Node3D.new()
	add_child(_body)
	_body.add_child(body)
	_body.add_child(flame)
	_body.add_child(light)
	_flame = flame
	_light = light
	_h = h
	_v = v
	_span = span
	_t = phase * span / maxf(v.length(), 0.01)
	_place(0.0)


func _place(dt: float) -> void:
	_t += dt
	var dist := fposmod(_t * _v.length(), _span)
	var dir := _v.normalized()
	var p := dir * dist
	_body.position = Vector3(p.x, _h + sin(_t * 0.21) * 4.0 + sin(_t * 0.07) * 9.0, p.y)
	_body.rotation.y = _t * 0.02
	# brännaren: på en stund var tionde sekund ungefär
	_burn = fposmod(_t, 11.0)
	var on := _burn < 2.4
	_flame.visible = on
	_light.light_energy = (2.5 + sin(_t * 40.0) * 0.6) if on else 0.0
	_flame.scale = Vector3(1, 0.8 + 0.3 * sin(_t * 31.0), 1)


func _process(delta: float) -> void:
	_place(delta)
