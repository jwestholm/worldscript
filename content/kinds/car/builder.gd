extends RefCounted
## Bilens profiler anges i meter och som andelar av halva längden. Fram är +Z.

const Geo = preload("res://engine/presentation/geo.gd")
const Rng = preload("res://engine/core/rng.gd")
const Car = preload("res://content/kinds/car/car_node.gd")
const PAINT := {
	"dark_blue": Color(0.10, 0.19, 0.35), "black": Color(0.065, 0.067, 0.071),
	"silver": Color(0.62, 0.65, 0.68), "red": Color(0.67, 0.085, 0.10),
	"white": Color(0.91, 0.90, 0.87), "green": Color(0.17, 0.33, 0.24),
	"beige": Color(0.76, 0.67, 0.52),
}
# Mått (bredd, längd, höjd), däckradie, bälteslinje, axlar bak/fram,
# kupéns bak-/framkant vid bältet respektive taket, takets relativa bredd.
const MODELS := {
	"estate": [Vector3(1.86, 4.78, 1.50), 0.34, 0.99, Vector2(-0.61, 0.61), Vector4(-0.91, 0.41, -0.81, 0.03), 0.80],
	"sedan": [Vector3(1.83, 4.68, 1.42), 0.33, 0.94, Vector2(-0.60, 0.62), Vector4(-0.69, 0.43, -0.40, 0.07), 0.77],
	"hatchback": [Vector3(1.77, 4.20, 1.46), 0.31, 0.93, Vector2(-0.65, 0.61), Vector4(-0.92, 0.43, -0.69, 0.06), 0.79],
	"city": [Vector3(1.62, 3.55, 1.49), 0.29, 0.91, Vector2(-0.69, 0.65), Vector4(-0.90, 0.49, -0.70, 0.12), 0.79],
	"suv": [Vector3(1.99, 4.85, 1.80), 0.40, 1.19, Vector2(-0.62, 0.62), Vector4(-0.91, 0.43, -0.77, 0.10), 0.83],
	"van": [Vector3(2.04, 5.26, 2.12), 0.35, 1.16, Vector2(-0.62, 0.67), Vector4(-0.95, 0.61, -0.89, 0.27), 0.88],
}
const DOORS := {"rl": 1.0, "fl": 1.0, "rr": -1.0, "fr": -1.0}

var _car: Car
var _hw: float
var _hl: float
var _height: float
var _belt: float
var _radius: float
var _axles: Vector2
var _cabin: Vector4
var _roof_width: float
var _split: float
var _door_rear: float
var _van: bool
var _style: Object
var _color: Color
var _arch_z: Array[float] = []


func build(id: String, p: Dictionary, style: Object) -> Node3D:
	var model: String = p.get("model", "estate")
	var profile: Array = MODELS.get(model, MODELS["estate"])
	var size: Vector3 = profile[0]
	_hw = size.x * 0.5
	_hl = size.y * 0.5
	_height = size.z
	_radius = profile[1]
	_belt = profile[2]
	_axles = (profile[3] as Vector2) * _hl
	_cabin = (profile[4] as Vector4) * _hl
	_roof_width = profile[5]
	_van = model == "van"
	_door_rear = 0.07 if _van else clampf((_axles.x + _radius * 0.60 - _cabin.x) / (_cabin.y - _cabin.x), 0.06, 0.28)
	_split = 0.65 if _van else 0.55
	_style = style
	_color = _paint_color(p.get("color", "dark_blue"))

	_car = Car.new()
	_car.coach = Node3D.new()
	_car.coach.name = "Kaross"
	_car.add_child(_car.coach)
	_car.dirty = p.get("dirty", false)
	_car.broken_windows = (p.get("broken_windows", []) as Array).duplicate()
	_car.broken_lights = (p.get("broken_lights", []) as Array).duplicate()
	_car.wheel_radius = _radius
	_car.wheel_x = _hw - 0.115
	_car.wheelbase = _axles.y - _axles.x
	_car.set_meta("blocks", {"hw": _hw, "hd": _hl + 0.064})

	for axle: float in [_axles.x, _axles.y]:
		# Tätare sampling i hjulhusets rundning och grövre utefter raka plåtytor.
		for i: int in 13:
			_arch_z.append(axle + cos(PI * (1.0 - i / 12.0)) * _arch_span())

	_body()
	var doors: Dictionary = p.get("doors", {})
	for part: String in DOORS:
		var side: float = DOORS[part]
		_door(part, side, float(doors.get(part, 0.0)))
		_wheel(part, side, part.begins_with("f"))
	for part: String in p.get("flat_tires", []):
		_car.puncture(part)
	_fascias(String(p.get("plate", _default_plate(id))).left(9))
	return _car


func _body() -> void:
	var paint := Geo.begin()
	var dark := Geo.begin()
	var rear: float = lerpf(_cabin.x, _cabin.y, _door_rear)
	var split: float = lerpf(_cabin.x, _cabin.y, _split)
	for side: float in [-1.0, 1.0]:
		_side_panel(paint, side, -_hl, rear, 0.0, 1.0)
		_side_panel(paint, side, rear, split, 0.0, 0.19)
		_side_panel(paint, side, split, _cabin.y, 0.0, 0.19)
		_side_panel(paint, side, _cabin.y, _hl, 0.0, 1.0)
		for axle: float in [_axles.x, _axles.y]:
			_patch(dark, func(u: float, v: float) -> Vector3:
				var z := axle + cos(PI * (1.0 - u)) * _arch_span()
				var edge := _skin(side, z, 0.0)
				edge.x = lerpf(edge.x, side * (_hw - 0.27), v)
				return edge, 12, 1, Vector3.DOWN, false, Color(0.075, 0.071, 0.066))

		var quarter := "ql" if side > 0 else "qr"
		_side_window(_car.coach, paint, dark, side, 0.0, _door_rear, quarter, _van)

	for span: Vector2 in [Vector2(-_hl, _cabin.x), Vector2(_cabin.y, _hl)]:
		_patch(paint, func(u: float, v: float) -> Vector3:
			var z := lerpf(span.x, span.y, v)
			var edge := _skin(1.0, z, 1.0)
			var across := u * 2.0 - 1.0
			return Vector3(edge.x * across, edge.y + _deck_crown(z) * (1.0 - across * across),
				lerpf(z, edge.z, pow(absf(across), 4.0))), 12, 8, Vector3.UP, true)

	# Golv, tak och kupéns inredning är fasta delar. Hela dörröppningen är fri ovan tröskeln.
	_patch(paint, func(u: float, v: float) -> Vector3:
		return _cabin_cross(u, 1.0, v), 12, 10, Vector3.UP, true)
	var trim := Color(0.12, 0.115, 0.109)
	Geo.box(dark, Vector3(0, _radius * 0.77, (_cabin.x + _cabin.y) * 0.5),
		Vector3(_hw * 0.79, 0.05, (_cabin.y - _cabin.x) * 0.5), trim)
	for side: float in [-1.0, 1.0]:
		var seat := Vector3(side * _hw * 0.46, _belt - 0.39, lerpf(_cabin.x, _cabin.y, 0.62))
		Geo.box(dark, seat, Vector3(_hw * 0.23, 0.07, 0.21), trim.lightened(0.07))
		Geo.box(dark, seat + Vector3(0, 0.23, -0.19), Vector3(_hw * 0.23, 0.25, 0.06), trim,
			Basis(Vector3.RIGHT, -0.15))
		Geo.box(dark, seat + Vector3(0, 0.52, -0.22), Vector3(0.10, 0.08, 0.052), trim)
	Geo.box(dark, Vector3(0, _belt - 0.08, _cabin.y + 0.04), Vector3(_hw * 0.81, 0.09, 0.14), trim)
	if not _van:
		var seat_z := lerpf(_cabin.x, _cabin.y, 0.28)
		Geo.box(dark, Vector3(0, _belt - 0.38, seat_z), Vector3(_hw * 0.68, 0.08, 0.20), trim)
		Geo.box(dark, Vector3(0, _belt - 0.18, seat_z - 0.19), Vector3(_hw * 0.68, 0.19, 0.07), trim,
			Basis(Vector3.RIGHT, -0.16))
	var steer := Vector3(_hw * 0.46, _belt - 0.04, _cabin.y - 0.21)
	var ring: Array = []
	for i: int in 17:
		var angle := TAU * i / 16.0
		ring.append(steer + Vector3(cos(angle) * 0.16, sin(angle) * 0.12, sin(angle) * 0.10))
	_tube(dark, ring, 0.014, Color(0.06, 0.06, 0.06))

	for end: float in [0.0, 1.0]:
		var pane_id := "front" if end > 0.0 else "rear"
		var outward := Vector3.BACK if end > 0.0 else Vector3.FORWARD
		var point := func(u: float, v: float) -> Vector3: return _cabin_cross(u, v, end)
		var inset := Rect2(0.033, 0.045, 0.934, 0.91)
		_border(dark, point, inset, outward, Color(0.043, 0.047, 0.051), 12)
		_glass(_car.coach, pane_id, _subpatch(point, inset), outward, 12)
	var mesh := ArrayMesh.new()
	Geo.commit(paint, mesh, _paint(), "metal_body")
	Geo.commit(dark, mesh, _mat("trim", 0.0, 0.8), "plastic_trim")
	_add_mesh(_car.coach, mesh, "Karosskal")


func _door(id: String, side: float, opening: float) -> void:
	var front := id.begins_with("f")
	var u0 := _split if front else _door_rear
	var u1 := 1.0 if front else _split
	var z0 := lerpf(_cabin.x, _cabin.y, u0)
	var z1 := lerpf(_cabin.x, _cabin.y, u1)
	var hinge := Node3D.new()
	hinge.name = "Door_" + id
	hinge.position = _skin(side, z1, 0.65)
	_car.coach.add_child(hinge)
	_car.hinges[id] = hinge

	# Den här noden motförskjuter geometrin i stängt läge; hela dörren svänger runt gångjärnet.
	var parts := Node3D.new()
	parts.name = "Delar"
	parts.position = -hinge.position
	hinge.add_child(parts)
	var paint := Geo.begin()
	var trim := Geo.begin()
	var door_z0 := z0 + 0.007
	var door_z1 := z1 - 0.007
	_side_panel(paint, side, door_z0, door_z1, 0.203, 1.0)
	# Fasad kant och en mörk innerpanel som syns när dörren öppnas.
	var inner := func(u: float, v: float) -> Vector3:
		var z := lerpf(door_z0, door_z1, u)
		return _skin(side, z, lerpf(0.22, 0.97, v)) - Vector3(side * 0.05, 0, 0)
	_patch(trim, inner, 6, 3, Vector3(-side, 0, 0), false, Color(0.13, 0.12, 0.11))
	var edge := func(u: float, v: float) -> Vector3:
		return _skin(side, lerpf(door_z0, door_z1, u), 1.0) - Vector3(side * 0.05 * v, 0, 0)
	_patch(trim, edge, 8, 1, Vector3.UP, false, Color(0.08, 0.08, 0.08))
	_side_window(parts, paint, trim, side, u0 + 0.004, u1 - 0.004, id, _van and not front)

	var handle := _skin(side, lerpf(z0, z1, 0.22), 0.85)
	_tube(trim, [handle + Vector3(0, 0, -0.075), handle + Vector3(side * 0.016, 0, -0.05),
		handle + Vector3(side * 0.017, 0, 0.05), handle + Vector3(0, 0, 0.075)], 0.014, Color(0.16, 0.16, 0.17))
	if front:
		var mirror := _skin(side, z1 - 0.13, 1.0) + Vector3(side * 0.077, 0.07, 0.0)
		_tube(trim, [mirror + Vector3(-side * 0.12, -0.055, 0), mirror], 0.022, Color(0.07, 0.07, 0.075))
		var housing := Geo.begin()
		Geo.loft(housing, [[-0.09, 0.085, -0.044, 0.032, 0.031],
			[-0.065, 0.10, -0.052, 0.042, 0.041], [0.025, 0.093, -0.055, 0.036, 0.04],
			[0.061, 0.058, -0.032, 0.023, 0.022]], _color, 2)
		var mirror_mesh := ArrayMesh.new()
		Geo.commit(housing, mirror_mesh, _paint(), "metal_mirror")
		_add_mesh(parts, mirror_mesh, "Spegel").position = mirror

	var mesh := ArrayMesh.new()
	Geo.commit(paint, mesh, _paint(), "metal_door")
	Geo.commit(trim, mesh, _mat("trim", 0.0, 0.8), "plastic_trim")
	_add_mesh(parts, mesh, "Dorrblad")
	_car.set_door(id, opening, 0.0)


func _side_window(parent: Node3D, paint: SurfaceTool, trim: SurfaceTool, side: float,
		u0: float, u1: float, id: String, blank: bool) -> void:
	var point := func(u: float, v: float) -> Vector3:
		return _cabin_side(side, lerpf(u0, u1, u), v)
	var outward := Vector3(side, 0, 0)
	if blank:
		_patch(paint, point, 6, 5, outward, true)
		return
	var pillar := minf(0.25, 0.016 / (u1 - u0))
	var inset := Rect2(pillar, 0.066, 1.0 - 2.0 * pillar, 0.85)
	_border(trim, point, inset, outward, Color(0.042, 0.047, 0.053), 8)
	_glass(parent, id, _subpatch(point, inset), outward, 8)


func _glass(parent: Node3D, id: String, point: Callable, outward: Vector3, columns: int) -> void:
	if id in _car.broken_windows:
		return
	var glass := Geo.begin()
	_patch(glass, point, columns, 4, outward, false)
	var mesh := ArrayMesh.new()
	var mat: Material = _style.cached("vehicle.window", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.40, 0.51, 0.57, 0.43)
		m.roughness = 0.095
		m.metallic_specular = 0.9
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)
	Geo.commit(glass, mesh, mat, "glass_" + id)
	_add_mesh(parent, mesh, "Ruta_" + id).set_meta("ws_break_max_m", 2.4)


func _fascias(plate: String) -> void:
	for end: float in [-1.0, 1.0]:
		var front := end > 0.0
		var outward := Vector3(0, 0, end)
		var panel := Geo.begin()
		var trim := Geo.begin()
		var chrome := Geo.begin()
		var blue := Geo.begin()
		var point := func(u: float, v: float) -> Vector3: return _fascia_point(end, u, v)
		_patch(panel, point, 12, 5, outward, true)

		_fascia_detail(trim, point, end, Rect2(0.10, 0.08, 0.80, 0.23), Color(0.05, 0.05, 0.052))
		if front:
			_fascia_detail(trim, point, end, Rect2(0.30, 0.45, 0.40, 0.34), Color(0.025, 0.027, 0.03))
			for i: int in 3:
				_fascia_detail(chrome, point, end, Rect2(0.316, 0.50 + i * 0.1, 0.368, 0.023),
					Color(0.39, 0.42, 0.44), 0.024)

		for side: float in [-1.0, 1.0]:
			var id := ("f" if front else "r") + ("l" if side > 0.0 else "r")
			var u := 0.724 if side > 0 else 0.072
			var rect := Rect2(u, 0.60 if front else 0.50, 0.204, 0.27 if front else 0.40)
			_fascia_detail(trim, point, end, rect, Color(0.12, 0.125, 0.13))
			if id in _car.broken_lights:
				continue
			var lens := Geo.begin()
			var inner := rect.grow(-0.012)
			var color := Color(0.80, 0.88, 0.97) if front else Color(0.72, 0.055, 0.07)
			var lens_point := func(a: float, b: float) -> Vector3:
				var inset := 0.12 * pow(absf(b * 2.0 - 1.0), 2)
				return (point.call(inner.position.x + inner.size.x * lerpf(inset, 1.0 - inset, a),
					inner.position.y + inner.size.y * b) as Vector3) + outward * (0.024 + 0.021 * sin(PI * b))
			_patch(lens, lens_point, 6, 3, outward, false, color)
			var mesh := ArrayMesh.new()
			Geo.commit(lens, mesh, _mat("lens", 0.33, 0.19), "lens_" + id)
			_add_mesh(_car.coach, mesh, "Lykta_" + id)

		var pos := _fascia_point(end, 0.5, 0.39) + outward * 0.038
		var white := Color(0.94, 0.94, 0.91)
		Geo.quad(chrome, pos, Vector3(end * 0.26, 0, 0), Vector3(0, 0.055, 0), white)
		Geo.quad(blue, pos + Vector3(-end * 0.237, 0, end * 0.001), Vector3(end * 0.023, 0, 0),
			Vector3(0, 0.055, 0), Color(0.02, 0.23, 0.65))
		var mesh := ArrayMesh.new()
		Geo.commit(panel, mesh, _paint(), "metal_bumper")
		Geo.commit(trim, mesh, _mat("trim", 0.0, 0.8), "plastic_trim")
		Geo.commit(chrome, mesh, _mat("rim", 0.65, 0.32), "metal_detail")
		Geo.commit(blue, mesh, _mat("plate_blue", 0.0, 0.44), "metal_plate")
		_add_mesh(_car.coach, mesh, "Front" if front else "Bakparti")
		_plate_text(plate, pos + Vector3(end * 0.023, -0.002, end * 0.004), end, false)
		_plate_text("S", pos + Vector3(-end * 0.237, -0.026, end * 0.004), end, true)


func _fascia_point(end: float, u: float, v: float) -> Vector3:
	var across := u * 2.0 - 1.0
	var edge := _skin(1.0, end * _hl, v)
	return Vector3(edge.x * across, edge.y + v * _deck_crown(end * _hl) * (1.0 - across * across),
		lerpf(end * _hl, edge.z, pow(absf(across), 4.0)) + end * 0.025 * sin(PI * v))


func _fascia_detail(st: SurfaceTool, point: Callable, end: float, rect: Rect2, color: Color, lift: float = 0.013) -> void:
	var region := _subpatch(point, rect)
	_patch(st, func(u: float, v: float) -> Vector3:
		return (region.call(u, v) as Vector3) + Vector3(0, 0, end * lift),
		6, 2, Vector3(0, 0, end), false, color)


func _plate_text(value: String, pos: Vector3, end: float, country: bool) -> void:
	var label := Label3D.new()
	label.text = value
	label.font_size = 56
	label.pixel_size = 0.00035 if country else 0.00124
	label.modulate = Color.WHITE if country else Color(0.04, 0.04, 0.04)
	label.outline_size = 0
	label.position = pos
	label.rotation.y = PI if end < 0.0 else 0.0
	label.shaded = true
	label.double_sided = false
	_car.coach.add_child(label)


func _wheel(id: String, side: float, front: bool) -> void:
	var hub := Node3D.new()
	hub.name = "Wheel_" + id
	hub.position = Vector3(side * _car.wheel_x, _radius, _axles.y if front else _axles.x)
	hub.rotation.y = PI if side < 0.0 else 0.0
	_car.add_child(hub)
	var tyre := _add_mesh(hub, _tyre(id, false), "Dack")
	var rim := Geo.begin()
	var inner := Geo.begin()
	var alloy := Color(0.63, 0.66, 0.69)
	_radial(rim, [Vector2(0.065, 0.57), Vector2(0.096, 0.55), Vector2(0.128, 0.57),
		Vector2(0.125, 0.64), Vector2(0.104, 0.66)], alloy, false)
	Geo.cylinder(inner, Vector3(-0.077, 0, 0), Vector3(0.066, 0, 0), _radius * 0.62, 20, Color(0.10, 0.10, 0.105))
	Geo.cylinder(rim, Vector3(0.082, 0, 0), Vector3(0.133, 0, 0), _radius * 0.22, 16, alloy)
	Geo.cylinder(inner, Vector3(0.133, 0, 0), Vector3(0.137, 0, 0), _radius * 0.105, 12, Color(0.16, 0.17, 0.18))
	for i: int in 5:
		var angle := TAU * float(i) / 5.0
		var radial := Vector3(0, cos(angle), sin(angle))
		var rotation := Basis(Vector3.RIGHT, angle)
		Geo.box(rim, Vector3(0.109, 0, 0) + radial * (_radius * 0.385),
			Vector3(0.019, _radius * 0.24, _radius * 0.060), alloy, rotation)
		Geo.cylinder(inner, Vector3(0.133, 0, 0) + radial * (_radius * 0.158),
			Vector3(0.138, 0, 0) + radial * (_radius * 0.158), 0.01, 6, Color(0.20, 0.21, 0.22))
	var mesh := ArrayMesh.new()
	Geo.commit(rim, mesh, _mat("rim", 0.65, 0.32), "metal_rim")
	Geo.commit(inner, mesh, _mat("rim_inner", 0.4, 0.56), "metal_hub")
	_add_mesh(hub, mesh, "Falg")
	_car.wheels[id] = {"hub": hub, "tyre": tyre, "flat": false, "deflated": _tyre(id, true)}


func _tyre(id: String, flat: bool) -> ArrayMesh:
	# Bilar med samma hjulmått delar även däckmeshar. Punktering byter mesh på just det hjulet.
	return _style.cached("vehicle.tyre.%s.%d.%d" % [id, roundi(_radius * 1000), int(flat)],
		_make_tyre.bind(id, flat))


func _make_tyre(id: String, flat: bool) -> ArrayMesh:
	# Bred slitbana med två längsgående spår och rundad skuldra.
	var st := Geo.begin()
	_radial(st, [Vector2(0.110, 0.63), Vector2(0.133, 0.77), Vector2(0.137, 0.88),
		Vector2(0.111, 0.96), Vector2(0.075, 1.0), Vector2(0.039, 1.0),
		Vector2(0.032, 0.979), Vector2(0.018, 0.979), Vector2(0.011, 1.0),
		Vector2(-0.011, 1.0), Vector2(-0.018, 0.979), Vector2(-0.032, 0.979),
		Vector2(-0.039, 1.0), Vector2(-0.075, 1.0), Vector2(-0.111, 0.96),
		Vector2(-0.137, 0.88), Vector2(-0.133, 0.77), Vector2(-0.110, 0.63),
		Vector2(0.110, 0.63)], Color(0.085, 0.082, 0.080), flat)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, _mat("rubber", 0.0, 0.89), "tyre_" + id)
	return mesh


func _radial(st: SurfaceTool, profile: Array[Vector2], color: Color, flat: bool) -> void:
	var last := profile.size() - 1
	var old: Array = []
	for i: int in profile.size():
		var p := profile[i]
		var tangent := profile[mini(i + 1, last)] - profile[maxi(i - 1, 0)]
		var rings := [[], [], []]
		for j: int in 20:
			var angle := TAU * j / 20.0
			var dir := Vector3(0, cos(angle), sin(angle))
			var v := Vector3(p.x, 0, 0) + dir * (p.y * _radius)
			if flat:
				var squash := 1.0 - smoothstep(-_radius, -0.47 * _radius, v.y)
				v.y = maxf(v.y, -0.76 * _radius)
				v.x *= 1.0 + squash * 0.13
			rings[0].append(v)
			rings[1].append((Vector3(tangent.y * _radius, 0, 0) - dir * tangent.x).normalized())
			rings[2].append(color.darkened(0.27) if p.y > 0.97 and p.y < 0.99 else color)
		if i > 0:
			Geo.strip(st, old[0], old[1], old[2], rings[0], rings[1], rings[2], 1.0)
		old = rings


func _side_panel(st: SurfaceTool, side: float, z0: float, z1: float, v0: float, v1: float) -> void:
	var cuts: Array[float] = [z0]
	for k: int in ceili((z1 - z0) / 0.19):
		var z := z0 + k * 0.19
		if z > z0:
			cuts.append(z)
	for z: float in _arch_z:
		if z > z0 + 0.001 and z < z1 - 0.001:
			cuts.append(z)
	cuts.append(z1)
	cuts.sort()
	for i: int in cuts.size() - 1:
		var a := cuts[i]
		var b := cuts[i + 1]
		if b - a < 0.0001:
			continue
		_patch(st, func(u: float, v: float) -> Vector3:
			return _skin(side, lerpf(a, b, u), lerpf(v0, v1, v)),
			1, 4 if v1 > 0.25 else 2, Vector3(side, 0, 0), true)


func _skin(side: float, z: float, v: float) -> Vector3:
	var t := z / _hl
	var taper := smoothstep(0.76, 1.0, absf(t))
	var sill := _radius * 0.79
	var bottom := sill + taper * 0.09
	for axle: float in [_axles.x, _axles.y]:
		var dz := absf(z - axle)
		if dz <= _arch_span() + 0.00001:
			bottom = maxf(bottom, _radius + sqrt(pow(_radius + 0.055, 2.0) - dz * dz))
	var top := _belt - 0.15 * smoothstep(0.27, 1.0, t) - 0.09 * smoothstep(0.58, 1.0, -t)
	var width := _hw * (0.926 + 0.074 * sin(PI * v) - 0.11 * taper)
	return Vector3(side * width, lerpf(bottom, top, v), z - signf(z) * smoothstep(0.87, 1.0, absf(t)) * 0.19)


func _arch_span() -> float:
	return sqrt(pow(_radius + 0.055, 2.0) - pow(_radius * 0.21, 2.0))


func _deck_crown(z: float) -> float:
	var t := z / _hl
	return 0.046 + 0.027 * smoothstep(0.0, 0.55, t) * (1.0 - smoothstep(0.6, 1.0, t))


func _cabin_side(side: float, u: float, v: float) -> Vector3:
	var z := lerpf(_cabin.x, _cabin.y, u)
	var base := _skin(side, z, 1.0)
	var roof_z := lerpf(_cabin.z, _cabin.w, u)
	var roof_y := _height - 0.056 - 0.032 * pow(absf(u * 2.0 - 1.0), 2.0)
	var crown := sin(PI * v)
	return Vector3(lerpf(base.x, side * _hw * _roof_width, v) + side * crown * 0.018,
		lerpf(base.y, roof_y, v), lerpf(base.z, roof_z, v) + crown * (2.0 * u - 1.0) * 0.035)


func _cabin_cross(u: float, v: float, end: float) -> Vector3:
	var side := _cabin_side(1.0, end, v)
	var across := u * 2.0 - 1.0
	var crown := 1.0 - across * across
	var base_z := lerpf(_cabin.x, _cabin.y, end)
	var sweep := lerpf(base_z - _skin(1.0, base_z, 1.0).z, (end * 2.0 - 1.0) * 0.075, v)
	return Vector3(side.x * across, side.y + crown * lerpf(_deck_crown(base_z), 0.056, v),
		side.z + (1.0 - pow(absf(across), 4.0)) * sweep)


func _border(st: SurfaceTool, point: Callable, inset: Rect2, outward: Vector3, color: Color, columns: int) -> void:
	for band: Rect2 in [Rect2(0, 0, 1, inset.position.y), Rect2(0, inset.end.y, 1, 1 - inset.end.y),
		Rect2(0, inset.position.y, inset.position.x, inset.size.y),
		Rect2(inset.end.x, inset.position.y, 1 - inset.end.x, inset.size.y)]:
		_patch(st, _subpatch(point, band), columns if band.size.x >= 0.9 else 2, 1 if band.size.x >= 0.9 else 4, outward, false, color)


static func _subpatch(point: Callable, rect: Rect2) -> Callable:
	return func(u: float, v: float) -> Vector3:
		return point.call(rect.position.x + rect.size.x * u, rect.position.y + rect.size.y * v)


func _patch(st: SurfaceTool, point: Callable, columns: int, rows: int, outward: Vector3,
		paint: bool, color: Color = Color.WHITE) -> void:
	var pts: Array[Vector3] = []
	var norms: Array[Vector3] = []
	var colors: Array[Color] = []
	for j: int in rows + 1:
		for i: int in columns + 1:
			var u := float(i) / columns
			var v := float(j) / rows
			var pt: Vector3 = point.call(u, v)
			var du: Vector3 = point.call(u + 0.0003, v) - point.call(u - 0.0003, v)
			var dv: Vector3 = point.call(u, v + 0.0003) - point.call(u, v - 0.0003)
			var normal := du.cross(dv).normalized()
			if normal.dot(outward) < 0.0:
				normal = -normal
			pts.append(pt)
			norms.append(normal if normal != Vector3.ZERO else outward)
			colors.append(_body_color(pt) if paint else color)
	for j: int in rows:
		for i: int in columns:
			var a := j * (columns + 1) + i
			var b := a + 1
			var c := b + columns + 1
			var d := a + columns + 1
			var order := [a, b, c, a, c, d]
			if (pts[b] - pts[a]).cross(pts[d] - pts[a]).dot(outward) >= 0.0:
				order = [a, c, b, a, d, c]
			for k: int in order:
				Geo.vert(st, pts[k], norms[k], colors[k], 1.0)


func _body_color(at: Vector3) -> Color:
	if not _car.dirty:
		return _color
	var axle_dist := minf(absf(at.z - _axles.x), absf(at.z - _axles.y))
	var splash := 0.54 + 0.23 * (1.0 - smoothstep(0.2, 0.69, axle_dist))
	var variation := 0.8 + 0.2 * sin(at.z * 11.0 + at.x * 13.0) * cos(at.y * 19.0 - at.z * 7.0)
	return _color.lerp(Color(0.29, 0.225, 0.157), splash * variation * (1.0 - smoothstep(0.26, _belt, at.y)))


func _paint() -> Material:
	return _style.cached("vehicle.paint", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.metallic = 0.46
		m.roughness = lerpf(0.32, 0.22, _style.wet)
		m.clearcoat_enabled = true
		m.clearcoat = 0.82
		m.clearcoat_roughness = 0.17
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)


func _mat(key: String, metallic: float, roughness: float) -> Material:
	return _style.cached("vehicle." + key, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.metallic = metallic
		m.roughness = roughness
		return m)


static func _add_mesh(parent: Node3D, mesh: ArrayMesh, name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	parent.add_child(mi)
	return mi


static func _tube(st: SurfaceTool, pts: Array, radius: float, color: Color) -> void:
	var radii: Array = []
	var colors: Array = []
	var ring: Array = []
	ring.resize(8)
	ring.fill(color)
	for point: Vector3 in pts:
		radii.append(radius)
		colors.append(ring)
	Geo.tube(st, pts, radii, 8, colors, 1.0)


static func _paint_color(value: Variant) -> Color:
	if value is Array and value.size() == 3:
		for channel: Variant in value:
			if not (channel is float or channel is int) or not is_finite(float(channel)):
				return PAINT["dark_blue"]
		return Color(clampf(value[0], 0.0, 1.0), clampf(value[1], 0.0, 1.0), clampf(value[2], 0.0, 1.0))
	return PAINT.get(value, PAINT["dark_blue"])


static func _default_plate(id: String) -> String:
	var stream := Rng.Stream.new(Rng.hash32(hash(id)))
	const LETTERS := "ABCDEFGHJKLMNOPRSTUVWXYZ"
	var code := ""
	for i: int in 3:
		code += LETTERS[mini(floori(stream.f() * LETTERS.length()), LETTERS.length() - 1)]
	return "%s %03d" % [code, mini(floori(stream.f() * 1000), 999)]
