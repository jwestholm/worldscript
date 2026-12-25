extends Node3D
## Tågets gång: fram och tillbaka längs banan, mjuk in- och utbromsning i ändarna och vid stationerna, varje vagn
## på sin plats längs spåret (vriden efter spårets riktning mellan vagnens boggier). Bara presentation.

var _pts := PackedVector3Array()
var _cum := PackedFloat32Array()
var _len := 0.0
var _cars: Array = []
var _gap := 26.8
var _v := 22.0
var _stops: Array = []
var _s := 0.0
var _dir := 1.0
var _wait := 0.0


func setup(pts: PackedVector3Array, cars: Array, gap: float, speed: float, stops: Array, phase: float) -> void:
	_pts = pts
	_cars = cars
	_gap = gap
	_v = speed
	_stops = stops
	_cum.append(0.0)
	for i in range(1, pts.size()):
		_cum.append(_cum[i - 1] + Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length())
	_len = _cum[_cum.size() - 1]
	var train_len := gap * float(cars.size())
	_s = lerpf(train_len, _len, phase)
	_place()


func _at(s: float) -> Vector3:
	s = clampf(s, 0.0, _len)
	var i := clampi(_cum.bsearch(s) - 1, 0, _pts.size() - 2)
	return _pts[i].lerp(_pts[i + 1], clampf((s - _cum[i]) / maxf(_cum[i + 1] - _cum[i], 0.001), 0.0, 1.0))


func _place() -> void:
	# _s = tågets främre ände i färdriktningen; vagn 0 är alltid nosen åt +z i sin mesh: vänd efter riktningen
	var n := _cars.size()
	for k in n:
		var mid := _s - _dir * _gap * (float(k) + 0.5)
		var a := _at(mid - _dir * 9.5)
		var b := _at(mid + _dir * 9.5)
		var c := (a + b) * 0.5
		var f := b - a
		var yaw := atan2(f.x, f.z)
		var pitch := -atan2(f.y, Vector2(f.x, f.z).length())
		var car: Node3D = _cars[k] if _dir > 0.0 else _cars[n - 1 - k]
		var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		if _dir < 0.0:
			bs = Basis(Vector3.UP, yaw + PI) * Basis(Vector3.RIGHT, -pitch)
		car.transform = Transform3D(bs, c)


func _speed_at(s: float) -> float:
	# bromsa in mot ändarna och stationerna (a = 0,7 m/s²)
	var dist := (_len - s) if _dir > 0.0 else s
	for st in _stops:
		var d := (float(st) - s) * _dir
		if d > 0.0:
			dist = minf(dist, d)
	return clampf(sqrt(maxf(2.0 * 0.7 * dist, 0.0)) + 0.3, 0.0, _v)


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		return
	var v := _speed_at(_s)
	var ns := _s + _dir * v * delta
	var hit := false
	for st in _stops:
		if (float(st) - _s) * _dir > 0.0 and (float(st) - ns) * _dir <= 0.0:
			ns = float(st)
			hit = true
	if (_dir > 0.0 and ns >= _len) or (_dir < 0.0 and ns <= 0.0):
		ns = clampf(ns, 0.0, _len)
		# vänd: tågets främre ände blir den andra änden
		_s = ns - _dir * _gap * float(_cars.size())
		_dir = -_dir
		_wait = 25.0
	else:
		_s = ns
		if hit:
			_wait = 40.0
	_place()
