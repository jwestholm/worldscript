extends Node3D
## Båten följer sin slinga (världskoordinater omräknade till förälderns lokala) med jämn fart, vänd längs
## banan, guppar och krängar lite. Bara presentation.

var _pts := PackedVector2Array()
var _cum := PackedFloat32Array()
var _len := 0.0
var _s := 0.0
var _v := 6.0
var _y := 0.0
var _t := 0.0
var _hull: Node3D


func setup(pts: PackedVector2Array, speed: float, y: float, start: float, hull: Node3D) -> void:
	_pts = pts
	_v = speed
	_y = y
	_hull = hull
	add_child(hull)
	_cum.append(0.0)
	for i in range(1, pts.size() + 1):
		_cum.append(_cum[i - 1] + pts[i % pts.size()].distance_to(pts[i - 1]))
	_len = _cum[_cum.size() - 1]
	_s = start * _len
	_place()


func _at(s: float) -> Vector2:
	s = fposmod(s, maxf(_len, 0.001))
	var i := _cum.bsearch(s) - 1
	i = clampi(i, 0, _pts.size() - 1)
	var a := _pts[i]
	var b := _pts[(i + 1) % _pts.size()]
	return a.lerp(b, clampf((s - _cum[i]) / maxf(_cum[i + 1] - _cum[i], 0.001), 0.0, 1.0))


func _place() -> void:
	# mjuk riktning: titta på punkter en bit fram och bak
	var p := (_at(_s - 3.0) + _at(_s) * 2.0 + _at(_s + 3.0)) * 0.25
	var f := _at(_s + 8.0) - _at(_s - 8.0)
	var yaw := atan2(f.x, f.y)
	var bob := sin(_t * 1.7) * 0.06 + sin(_t * 2.9 + 1.0) * 0.03
	var roll := sin(_t * 1.3) * 0.03
	var pitch := sin(_t * 1.1 + 0.5) * 0.015
	_hull.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, roll), Vector3(p.x, _y + bob, p.y))


func _process(delta: float) -> void:
	_t += delta
	_s += _v * delta
	_place()
