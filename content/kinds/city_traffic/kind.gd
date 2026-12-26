extends RefCounted
## Stadens liv (generatorn city.osm lägger en entitet med hela näten). Bygger meshar för bil, gående och hund och
## lämnar rörelsen åt traffic.gd (en nod som flyttar instanserna varje bildruta). Parkerade bilar står i
## parkeringsytornas rutor (samma rutnät som osm_areas ritar: 2,5 m breda, rader om 16 m).

const BAND = preload("res://content/kinds/city_traffic/band.gdshader")
const HALO = preload("res://engine/presentation/shaders/light_halo.gdshader")
const Geo = preload("res://engine/presentation/geo.gd")
const Traffic = preload("res://content/kinds/city_traffic/traffic.gd")
const WALKER = preload("res://content/kinds/city_traffic/walker.gdshader")
const BIKE = preload("res://content/kinds/city_traffic/bike.gdshader")

const CAR_COLORS := [[Color(0.92, 0.92, 0.9), 25], [Color(0.06, 0.06, 0.07), 20], [Color(0.62, 0.64, 0.66), 18],
	[Color(0.36, 0.37, 0.39), 14], [Color(0.12, 0.2, 0.4), 8], [Color(0.55, 0.06, 0.05), 7], [Color(0.1, 0.25, 0.2), 3],
	[Color(0.5, 0.42, 0.3), 3], [Color(0.85, 0.6, 0.1), 2]]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(e.get("id", "trafik")))
	var car_mesh: Mesh = style.cached("city_car", func() -> Mesh: return car_mesh())
	# parkerade bilar
	var parked := _parked(p.get("lots", []), int(p["parked"]), rng)
	if not parked.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = car_mesh
		mm.instance_count = parked.size()
		for i in parked.size():
			mm.set_instance_transform(i, parked[i])
			mm.set_instance_color(i, car_color(rng))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.name = "Parked"
		root.add_child(mi)
	var t := Traffic.new()
	t.name = "Traffic"
	var bus: Mesh = style.cached("city_bus", func() -> Mesh: return bus_mesh())
	var bike: Mesh = style.cached("city_bike", func() -> Mesh: return bike_mesh())
	t.setup(p, car_mesh, person_mesh(), dog_mesh(), WALKER, rng.randi(), bus, bike)
	root.add_child(t)
	return root


static func car_color(rng: RandomNumberGenerator) -> Color:
	var total := 0
	for c in CAR_COLORS:
		total += int(c[1])
	var r := rng.randi_range(0, total - 1)
	for c in CAR_COLORS:
		r -= int(c[1])
		if r < 0:
			return (c[0] as Color).srgb_to_linear()
	return Color.WHITE


## Parkeringsrutor: samma ram som osm_areas (längsta kanten = axeln, mitten av den omslutande rektangeln).
static func _parked(lots: Array, cap: int, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for flat in lots:
		var pts := PackedVector2Array()
		for i in range(0, (flat as Array).size() - 1, 2):
			pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
		if pts.size() < 3:
			continue
		var best := 0.0
		var ax := Vector2.RIGHT
		for i in pts.size():
			var ed := pts[(i + 1) % pts.size()] - pts[i]
			if ed.length() > best:
				best = ed.length()
				ax = ed.normalized()
		var ay := Vector2(-ax.y, ax.x)
		var mn := Vector2(1e9, 1e9)
		var mx := Vector2(-1e9, -1e9)
		for q in pts:
			var l := Vector2(q.dot(ax), q.dot(ay))
			mn = mn.min(l)
			mx = mx.max(l)
		var cl := (mn + mx) * 0.5
		var he := (mx - mn) * 0.5
		var fill := rng.randf_range(0.35, 0.85)
		var u := -he.x + 1.25
		while u < he.x - 1.0:
			var su := floorf(u / 2.5) * 2.5 + 1.25
			var m := floorf((-he.y) / 16.0) - 1.0
			while m * 16.0 < he.y + 16.0:
				for rv in [m * 16.0 + 2.5, m * 16.0 + 13.5]:
					var v := float(rv)
					if absf(v) + 2.6 > he.y or absf(su) + 1.4 > he.x:
						continue
					if rng.randf() > fill:
						continue
					var c2 := ax * (su + cl.x) + ay * (v + cl.y)
					if not Geometry2D.is_point_in_polygon(c2, pts):
						continue
					# vänd mot körgången
					var face := ay if fmod(absf(v), 16.0) < 8.0 else -ay
					if v < 0.0:
						face = -face if fmod(absf(v), 16.0) >= 8.0 else face
					var yaw := atan2(face.x, face.y) + (PI if rng.randf() < 0.25 else 0.0)
					out.append(Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.04, 0.04)), Vector3(c2.x, 0.05, c2.y)))
				m += 1.0
			u += 2.5
	# fler platser än bilar: välj jämnt över alla parkeringar (inte de första fulla och resten tomma)
	if out.size() > cap and cap > 0:
		var picked: Array = []
		var stepf := float(out.size()) / float(cap)
		for i in cap:
			picked.append(out[int(float(i) * stepf)])
		return picked
	return out


## Bil (front = +Z, 4,4 × 1,8 m): kaross i instansens färg, rutor mörka, hjul, lyktor (egen yta som lyser).
static func car_mesh() -> Mesh:
	var st := Geo.begin()
	var body := Color(1, 1, 1)
	var glass := Color(0.04, 0.05, 0.06)
	var tire := Color(0.05, 0.05, 0.05)
	_boxc(st, Vector3(0, 0.58, 0), Vector3(0.9, 0.27, 2.2), body)
	# huv och baklucka sluttar lite: en tunnare låda överst
	_boxc(st, Vector3(0, 0.9, -0.25), Vector3(0.84, 0.06, 1.75), body)
	# kupén: rutor runt om, tak i karossfärg
	var y0 := 0.96
	var y1 := 1.42
	var zf0 := 0.95
	var zf1 := 0.35
	var zb0 := -1.75
	var zb1 := -1.35
	var w0 := 0.84
	var w1 := 0.72
	var f0l := Vector3(-w0, y0, zf0)
	var f0r := Vector3(w0, y0, zf0)
	var b0l := Vector3(-w0, y0, zb0)
	var b0r := Vector3(w0, y0, zb0)
	var f1l := Vector3(-w1, y1, zf1)
	var f1r := Vector3(w1, y1, zf1)
	var b1l := Vector3(-w1, y1, zb1)
	var b1r := Vector3(w1, y1, zb1)
	_q(st, f0l, f0r, f1r, f1l, glass) # vindruta
	_q(st, b0r, b0l, b1l, b1r, glass) # bakruta
	_q(st, b0l, f0l, f1l, b1l, glass) # vänster sida
	_q(st, f0r, b0r, b1r, f1r, glass)
	_q(st, f1l, f1r, b1r, b1l, body) # tak
	# hjulen: mörka lådor som sticker ut lite under karossen
	for zx in [[1.35, 1.0], [-1.35, 1.0], [1.35, -1.0], [-1.35, -1.0]]:
		_boxc(st, Vector3(0.84 * float(zx[1]), 0.32, float(zx[0])), Vector3(0.12, 0.32, 0.34), tire)
	var mesh := ArrayMesh.new()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.35
	m.metallic = 0.3
	Geo.commit(st, mesh, m, "car")
	var ls := Geo.begin()
	for sx in [-0.62, 0.62]:
		Geo.quad(ls, Vector3(sx, 0.68, 2.205), Vector3(-0.18, 0, 0), Vector3(0, 0.07, 0), Color(1, 0.95, 0.85))
		Geo.quad(ls, Vector3(sx, 0.72, -2.205), Vector3(0.2, 0, 0), Vector3(0, 0.06, 0), Color(0.9, 0.05, 0.03))
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.emission_enabled = true
	lm.emission = Color(1, 1, 1)
	lm.emission_energy_multiplier = 2.5
	lm.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Geo.commit(ls, mesh, lm, "lights")
	_halos(mesh, 2.3, 0.7, 0.62)
	return mesh


## Strålkastare fram och baklyktor bak som glorior (tänds i skymningen, se light_halo.gdshader).
static func _halos(mesh: ArrayMesh, hz: float, y: float, sx: float) -> void:
	var gm := ShaderMaterial.new()
	gm.shader = HALO
	gm.set_shader_parameter("threshold", 0.2)
	gm.set_shader_parameter("stagger", 0.15)
	gm.set_shader_parameter("size_k", 0.003)
	gm.set_shader_parameter("size_min", 0.6)
	gm.set_shader_parameter("size_max", 2.5)
	var pts: Array = []
	for s in [-sx, sx]:
		pts.append([Vector3(s, y, hz), Color(1.0, 0.95, 0.85)])
		pts.append([Vector3(s, y + 0.04, -hz), Color(1.0, 0.08, 0.04)])
	Geo.halo_surface(mesh, pts, gm)


## Stadsbuss (12 m, front = +Z): vit kaross, ett band i instansens färg längs nederkanten och fram, mörka
## rutor, dörrar, lysande destinationsskylt fram;
## bandet har eget material som tar färgen ur instansens custom data.
static func bus_mesh() -> Mesh:
	var st := Geo.begin()
	var white := Color(0.93, 0.93, 0.92)
	var glass := Color(0.05, 0.06, 0.08)
	var tire := Color(0.05, 0.05, 0.05)
	var hz := 6.0
	_boxc(st, Vector3(0, 1.75, 0), Vector3(1.25, 1.35, hz), white)
	# rutband längs sidorna, vindruta och bakruta
	for sx in [-1.0, 1.0]:
		_boxc(st, Vector3(1.26 * sx, 2.15, -0.2), Vector3(0.01, 0.55, hz - 0.9), glass)
		for dz in [3.6, -0.8]:
			_boxc(st, Vector3(1.265 * sx, 1.55, dz), Vector3(0.01, 1.05, 0.6), glass) # dörrar
	_boxc(st, Vector3(0, 2.0, hz + 0.01), Vector3(1.15, 0.85, 0.01), glass)
	_boxc(st, Vector3(0, 2.3, -hz - 0.01), Vector3(1.0, 0.45, 0.01), glass)
	_boxc(st, Vector3(0, 3.15, 0), Vector3(1.05, 0.08, hz * 0.7), Color(0.7, 0.7, 0.7)) # takutrustning
	for zx in [[4.2, 1.0], [4.2, -1.0], [-3.0, 1.0], [-3.0, -1.0]]:
		_boxc(st, Vector3(1.18 * float(zx[1]), 0.5, float(zx[0])), Vector3(0.12, 0.5, 0.5), tire)
	var mesh := ArrayMesh.new()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.4
	Geo.commit(st, mesh, m, "bus")
	# bandet (tar instansens färg): nederkant och runt fronten
	var bs := Geo.begin()
	for sx in [-1.0, 1.0]:
		_boxc(bs, Vector3(1.27 * sx, 0.85, 0), Vector3(0.01, 0.38, hz - 0.2), Color(1, 1, 1))
	_boxc(bs, Vector3(0, 0.85, hz + 0.015), Vector3(1.2, 0.38, 0.01), Color(1, 1, 1))
	var bm := ShaderMaterial.new()
	bm.shader = BAND
	Geo.commit(bs, mesh, bm, "band")
	var ls := Geo.begin()
	_boxc(ls, Vector3(0, 2.95, hz + 0.02), Vector3(0.9, 0.12, 0.01), Color(1.0, 0.6, 0.1))
	for sx in [-0.95, 0.95]:
		Geo.quad(ls, Vector3(sx, 0.75, hz + 0.03), Vector3(-0.15, 0, 0), Vector3(0, 0.08, 0), Color(1, 0.95, 0.85))
		Geo.quad(ls, Vector3(sx, 0.85, -hz - 0.03), Vector3(0.15, 0, 0), Vector3(0, 0.12, 0), Color(0.9, 0.05, 0.03))
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Geo.commit(ls, mesh, lm, "lights")
	_halos(mesh, hz + 0.1, 0.8, 0.95)
	return mesh


## Cyklist (front = +Z): hjul (åttkantiga ringar), ram, styre, sadel, förare med jacka (COLOR.a = 0 → instansens
## färg i bike.gdshader), mörka byxor (ben: UV2 = (1, fas) så att shadern trampar), hjälm.
static func bike_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color(0.08, 0.08, 0.09)
	var frame_c := Color(0.15, 0.15, 0.16)
	# hjulen: ringar av tunna lådor
	for wz in [0.52, -0.52]:
		for i in 8:
			var a0 := TAU * float(i) / 8.0
			var c := Vector3(0, 0.34 + cos(a0) * 0.32, wz + sin(a0) * 0.32)
			_bbox(st, c, Vector3(0.025, 0.03, 0.13), dark, Basis(Vector3.RIGHT, a0), Vector2.ZERO)
	# ram: sadelrör, överrör, framgaffel, styre, sadel
	_bbox(st, Vector3(0, 0.62, -0.12), Vector3(0.02, 0.3, 0.02), frame_c, Basis(Vector3.RIGHT, -0.3), Vector2.ZERO)
	_bbox(st, Vector3(0, 0.8, 0.12), Vector3(0.02, 0.02, 0.34), frame_c, Basis(), Vector2.ZERO)
	_bbox(st, Vector3(0, 0.62, 0.48), Vector3(0.02, 0.3, 0.02), frame_c, Basis(Vector3.RIGHT, 0.25), Vector2.ZERO)
	_bbox(st, Vector3(0, 0.98, 0.42), Vector3(0.25, 0.02, 0.02), dark, Basis(), Vector2.ZERO)
	_bbox(st, Vector3(0, 0.93, -0.22), Vector3(0.07, 0.03, 0.12), dark, Basis(), Vector2.ZERO)
	# föraren: ben (trampar), bål framåtlutad (jacka), armar mot styret, huvud och hjälm
	var pants := Color(0.12, 0.13, 0.18)
	for sx in [-1.0, 1.0]:
		_bbox(st, Vector3(0.1 * sx, 0.62, -0.08), Vector3(0.06, 0.3, 0.07), pants, Basis(Vector3.RIGHT, 0.35), Vector2(1.0, 0.5 + 0.5 * sx))
	var jk := Color(0.5, 0.5, 0.5, 0.0)
	_bbox(st, Vector3(0, 1.22, -0.05), Vector3(0.17, 0.3, 0.1), jk, Basis(Vector3.RIGHT, 0.45), Vector2.ZERO)
	for sx in [-1.0, 1.0]:
		_bbox(st, Vector3(0.17 * sx, 1.2, 0.22), Vector3(0.04, 0.04, 0.24), jk, Basis(Vector3.RIGHT, -0.5), Vector2.ZERO)
	_bbox(st, Vector3(0, 1.58, 0.12), Vector3(0.09, 0.11, 0.1), Color(0.85, 0.66, 0.55), Basis(), Vector2.ZERO)
	_bbox(st, Vector3(0, 1.69, 0.1), Vector3(0.11, 0.06, 0.14), Color(0.9, 0.9, 0.92), Basis(), Vector2.ZERO)
	st.generate_normals()
	var mesh := st.commit()
	var m := ShaderMaterial.new()
	m.shader = BIKE
	mesh.surface_set_material(0, m)
	return mesh


static func _bbox(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, b: Basis, uv2: Vector2) -> void:
	var lc := Color(col.r, col.g, col.b, col.a).srgb_to_linear()
	lc.a = col.a
	var corners: Array = []
	for i in 8:
		corners.append(c + b * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	for f in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(lc)
			st.set_uv2(uv2)
			st.add_vertex(corners[f[k]])


## Gående (1,75 m, front = +Z): ben, kropp, armar och huvud; leder i UV2 för walker.gdshader.
static func person_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skin := Color(0.85, 0.66, 0.52)
	var shirt := Color(1, 1, 1, 1)
	var pants := Color(0.2, 0.2, 0.25, 0.5)
	var hair := Color(0.25, 0.18, 0.12, 0.0)
	skin.a = 0.0
	_boxj(st, Vector3(-0.1, 0.45, 0), Vector3(0.075, 0.45, 0.09), pants, 1, 0.9)
	_boxj(st, Vector3(0.1, 0.45, 0), Vector3(0.075, 0.45, 0.09), pants, 2, 0.9)
	_boxj(st, Vector3(0, 1.18, 0), Vector3(0.2, 0.3, 0.12), shirt, 0, 0.0)
	_boxj(st, Vector3(-0.26, 1.15, 0), Vector3(0.055, 0.3, 0.06), shirt, 3, 1.44)
	_boxj(st, Vector3(0.26, 1.15, 0), Vector3(0.055, 0.3, 0.06), shirt, 4, 1.44)
	_boxj(st, Vector3(0, 1.6, 0.01), Vector3(0.1, 0.12, 0.11), skin, 0, 0.0)
	_boxj(st, Vector3(0, 1.71, -0.01), Vector3(0.105, 0.035, 0.115), hair, 0, 0.0)
	return st.commit()


## Hund (en labrador-storlek, front = +Z): kropp, huvud, svans, fyra ben som svänger (leder 1-4).
static func dog_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fur := Color(0.55, 0.4, 0.22, 0.0)
	_boxj(st, Vector3(0, 0.45, 0), Vector3(0.13, 0.12, 0.38), fur, 0, 0.0)
	_boxj(st, Vector3(0, 0.62, 0.42), Vector3(0.09, 0.09, 0.12), fur, 0, 0.0)
	_boxj(st, Vector3(0, 0.58, 0.56), Vector3(0.05, 0.05, 0.06), fur.darkened(0.3), 0, 0.0)
	_boxj(st, Vector3(0, 0.55, -0.45), Vector3(0.025, 0.025, 0.12), fur, 0, 0.0)
	for lg in [[-0.08, 0.28, 1], [0.08, 0.28, 2], [-0.08, -0.28, 2], [0.08, -0.28, 1]]:
		_boxj(st, Vector3(float(lg[0]), 0.18, float(lg[1])), Vector3(0.035, 0.18, 0.035), fur, int(lg[2]), 0.36)
	return st.commit()


static func _q(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	Geo.tri(st, a, b, c, n, col)
	Geo.tri(st, a, c, d, n, col)


## Låda kring c med halva sidor h (vertexfärg via Geo: linjär).
static func _boxc(st: SurfaceTool, c: Vector3, h: Vector3, col: Color) -> void:
	Geo.quad(st, c + Vector3(0, h.y, 0), Vector3(h.x, 0, 0), Vector3(0, 0, -h.z), col)
	Geo.quad(st, c - Vector3(0, h.y, 0), Vector3(h.x, 0, 0), Vector3(0, 0, h.z), col.darkened(0.3))
	Geo.quad(st, c + Vector3(h.x, 0, 0), Vector3(0, 0, -h.z), Vector3(0, h.y, 0), col.darkened(0.08))
	Geo.quad(st, c - Vector3(h.x, 0, 0), Vector3(0, 0, h.z), Vector3(0, h.y, 0), col.darkened(0.08))
	Geo.quad(st, c + Vector3(0, 0, h.z), Vector3(h.x, 0, 0), Vector3(0, h.y, 0), col.darkened(0.04))
	Geo.quad(st, c - Vector3(0, 0, h.z), Vector3(-h.x, 0, 0), Vector3(0, h.y, 0), col.darkened(0.04))


## Låda med led (UV2 = led, pivothöjd) och rå vertexfärg (alfa = mask för walker.gdshader).
static func _boxj(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, joint: int, pivot: float) -> void:
	var faces := [[Vector3.UP, Vector3(h.x, 0, 0), Vector3(0, 0, -h.z), h.y], [Vector3.DOWN, Vector3(h.x, 0, 0), Vector3(0, 0, h.z), h.y],
		[Vector3.RIGHT, Vector3(0, 0, -h.z), Vector3(0, h.y, 0), h.x], [Vector3.LEFT, Vector3(0, 0, h.z), Vector3(0, h.y, 0), h.x],
		[Vector3.BACK, Vector3(h.x, 0, 0), Vector3(0, h.y, 0), h.z], [Vector3.FORWARD, Vector3(-h.x, 0, 0), Vector3(0, h.y, 0), h.z]]
	var lc := Color(col.r, col.g, col.b).srgb_to_linear()
	lc.a = col.a
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var cc: Vector3 = c + n * float(f[3])
		var p := [cc - u - v, cc + u - v, cc + u + v, cc - u + v]
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.set_color(lc)
			st.set_uv2(Vector2(float(joint), pivot))
			st.add_vertex(p[i])
