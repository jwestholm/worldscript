extends RefCounted

const Geo = preload("res://engine/presentation/geo.gd")
const F = preload("res://content/kinds/_shared/furn.gd")
const Clothes = preload("res://content/kinds/clothesline/clothes.gd")


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var line := Clothes.new()
	var length := clampf(float(p.get("length_m", 2.4)), 1.6, 8.0)
	var height := clampf(float(p.get("height_m", 2.2)), 1.2, 5.0)
	var count := clampi(int(p.get("count", 5)), 4, 8)
	line.draft = clampf(float(p.get("draft", 0.2)), 0.0, 1.0)
	var sag := minf(0.13, length * 0.045)
	var s := F.surfaces()
	for i: int in 24:
		var a := length * (float(i) / 24.0 - 0.5)
		var b := a + length / 24.0
		Geo.cylinder(s["cloth"], Vector3(a, _line_y(a, length, height, sag), 0),
			Vector3(b, _line_y(b, length, height, sag), 0), 0.005, 6, Color(0.51, 0.43, 0.29), false)
	for side: float in [-1.0, 1.0]:
		var hook := Vector3(side * length * 0.5, height, 0)
		# Krokens öppning ligger i yz-planet. Den raka skaftet går upp till fästplattan.
		var last := hook + Vector3(0, 0.045, 0.025)
		for i: int in range(1, 10):
			var a := TAU * float(i) / 12.0
			var point := hook + Vector3(0, 0.045 - sin(a) * 0.045, cos(a) * 0.025)
			Geo.cylinder(s["iron"], last, point, 0.006, 6, Color.WHITE)
			last = point
		var mount := hook + Vector3(0, 0.35, 0.025)
		Geo.cylinder(s["iron"], hook + Vector3(0, 0.045, 0.025), mount, 0.007, 6, Color.WHITE)
		Geo.box(s["iron"], mount, Vector3(0.033, 0.006, 0.027), Color.WHITE)
	_add_mesh(line, F.commit(s, style, 0.68))
	var gap := length / float(count)
	for i: int in count:
		var x := gap * (float(i) + 0.5) - length * 0.5
		var garment := MeshInstance3D.new()
		garment.mesh = _garment(i, minf(gap * 0.83, 0.65), style)
		garment.position = Vector3(x, _line_y(x, length, height, sag), 0)
		line.add_child(garment)
		line.garments.append(garment)
	return line


static func _line_y(x: float, length: float, height: float, sag: float) -> float:
	var u := x * 2.0 / length
	return height - sag * (1.0 - u * u)


static func _add_mesh(parent: Node3D, mesh: ArrayMesh) -> void:
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	parent.add_child(shape)


static func _garment(index: int, width: float, style: Object) -> ArrayMesh:
	var s := F.surfaces()
	var forms: Array = [
		[Vector2(0, 1), Vector2(0.06, 1), Vector2(0.96, 0.96), Vector2(1, 0.96)],
		[Vector2(0, 0.64), Vector2(0.23, 1), Vector2(0.31, 1), Vector2(0.32, 0.57), Vector2(1, 0.57)],
		[Vector2(0, 0.44), Vector2(0.27, 0.49), Vector2(0.30, 0.67), Vector2(0.93, 1), Vector2(1, 1)]]
	var lengths: Array[float] = [0.83, 0.66, 0.72]
	var colors: Array[Color] = [Color(0.86, 0.83, 0.74), Color(0.52, 0.63, 0.69), Color(0.62, 0.36, 0.29),
		Color(0.93, 0.89, 0.8), Color(0.65, 0.68, 0.57), Color(0.61, 0.46, 0.43)]
	var form: int = index % forms.size()
	var rows: Array = []
	for section: Vector2 in forms[form]:
		var row: Array = []
		for j: int in 13:
			var u := float(j) / 12.0 - 0.5
			var y := -section.x * lengths[form] + 0.01 * sin(13.0 * u + index) * section.x
			var z := sin(16.0 * u + index + 2.0 * section.x) * (0.008 + 0.028 * section.x)
			row.append(Vector3(u * width * section.y, y, z))
		rows.append(row)
	var col := colors[index % colors.size()]
	F.grid(s["cloth"], rows, F.grid_normals(rows, func(_i: int, _j: int) -> Vector3: return Vector3.BACK),
		func(i: int, j: int) -> Color:
			if j == 0 or j == 11 or i == rows.size() - 2:
				return col.darkened(0.11)
			return col.lightened(0.04) if form == 2 and j % 3 == 0 else col, true)
	# De två trähalvorna klämmer om både tyget och linan.
	var top: float = (forms[form][0] as Vector2).y
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.012, 0.012]:
			Geo.box(s["wood"], Vector3(side * width * top * 0.36, 0.013, z),
				Vector3(0.009, 0.032, 0.005), Color(0.61, 0.45, 0.28))
	return F.commit(s, style, 0.78)
