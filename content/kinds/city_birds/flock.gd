extends Node3D
## En flock: varje fågel följer en egen bana kring flockens mitt (två sinusar per axel med olika takt och fas, och en
## långsam höjdvåg), vänd i flygriktningen och lite lutad i svängarna. Bara presentation.

var _mm: MultiMesh
var _par: Array = [] # per fågel: [ax, bx, fx1, fx2, az, bz, fz1, fz2, ph, hy, fh]
var _t := 0.0
var _r := 60.0
var _h0 := 15.0
var _h1 := 45.0


func setup(mesh: Mesh, mat: Material, n: int, radius: float, h0: float, h1: float, speed: float, flap: float, glide: float, rng: RandomNumberGenerator) -> void:
	_r = radius
	_h0 = h0
	_h1 = h1
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = mesh
	_mm.instance_count = n
	var w := speed / maxf(radius, 1.0)
	for i in n:
		_par.append([rng.randf_range(0.5, 1.0), rng.randf_range(0.1, 0.4), w * rng.randf_range(0.7, 1.2), w * rng.randf_range(1.8, 2.8),
			rng.randf_range(0.5, 1.0), rng.randf_range(0.1, 0.4), w * rng.randf_range(0.7, 1.2), w * rng.randf_range(1.8, 2.8),
			rng.randf() * TAU, rng.randf(), rng.randf_range(0.05, 0.2)])
		_mm.set_instance_custom_data(i, Color(flap * rng.randf_range(0.85, 1.15), glide, 0, rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_t = rng.randf() * 100.0
	_place(0.0)


func _pos(q: Array, t: float) -> Vector3:
	var ph: float = q[8]
	var x: float = (float(q[0]) * sin(float(q[2]) * t + ph) + float(q[1]) * sin(float(q[3]) * t + ph * 1.7)) * _r
	var z: float = (float(q[4]) * cos(float(q[6]) * t + ph) + float(q[5]) * cos(float(q[7]) * t + ph * 2.3)) * _r
	var y := lerpf(_h0, _h1, 0.5 + 0.5 * sin(float(q[10]) * t + ph * 3.1) * 0.8 + (float(q[9]) - 0.5) * 0.2)
	return Vector3(x, y, z)


func _place(dt: float) -> void:
	_t += dt
	for i in _par.size():
		var q: Array = _par[i]
		var a := _pos(q, _t)
		var b := _pos(q, _t + 0.15)
		var fwd := b - a
		if fwd.length() < 0.001:
			fwd = Vector3.FORWARD
		var yaw := atan2(fwd.x, fwd.z)
		var c := _pos(q, _t + 0.3)
		var turn := (Vector2(fwd.x, fwd.z).normalized()).cross(Vector2(c.x - b.x, c.z - b.z).normalized())
		var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, clampf(turn * 3.0, -0.7, 0.7))
		_mm.set_instance_transform(i, Transform3D(bs, a))


func _process(delta: float) -> void:
	_place(minf(delta, 0.1))
