extends RefCounted
## Krukväxt med drejad terrakotta, fat och jord. Stjälkar, blad och blommor
## växer från en egen deterministisk ström per entitet.

const Geo = preload("res://engine/presentation/geo.gd")
const Rng = preload("res://engine/core/rng.gd")
const F = preload("res://content/kinds/_shared/furn.gd")
const Mood = preload("res://engine/presentation/mood.gd")


func node(e: Dictionary, p: Dictionary, style: Object, ctx: Object) -> Node3D:
	var variant := clampi(int(e.get("variant", 0)), 0, 3)
	var dry := float(p.get("wilt", 0.0)) + float(style.dark) * float(p.get("night_wilt", 0.12))
	if ctx != null:
		var mood := Mood.find(String(ctx.doc.get("mood", "")))
		dry += float(mood.get("shader", {}).get("ws_fear", 0.0)) * float(p.get("fear_wilt", 0.45))
	dry = clampf(maxf(dry, 0.88 if variant == 3 else 0.0), 0.0, 1.0)
	var fc: Array = p.get("flower_color", [0.82, 0.18, 0.22])
	var fresh := Color(fc[0], fc[1], fc[2]) if fc.size() == 3 else Color(0.82, 0.18, 0.22)
	var color := fresh.lerp(Color(0.41, 0.25, 0.12), dry)
	var rs := Geo.stream(hash(String(e["id"])))
	var st := Geo.begin()
	_pot(st)
	if variant == 2:
		_cactus(st, color, dry)
	else:
		_foliage(st, rs, color, dry, variant == 1)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.cached("potted_plant_mat", func() -> StandardMaterial3D:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.83
		return mat))
	var plant := MeshInstance3D.new()
	plant.mesh = mesh
	return plant


static func _pot(st: SurfaceTool) -> void:
	var clay := Color(0.62, 0.30, 0.18)
	F.lathe(st, Vector3.ZERO, Vector3.UP * 0.019,
		[Vector2(0, 0.061), Vector2(0.3, 0.074), Vector2(0.82, 0.078), Vector2(1, 0.076)],
		clay.darkened(0.12), 22)
	F.lathe(st, Vector3.UP * 0.012, Vector3.UP * 0.116,
		[Vector2(0, 0.045), Vector2(0.12, 0.051), Vector2(0.76, 0.064), Vector2(0.8, 0.071),
		Vector2(0.98, 0.071), Vector2(1, 0.066), Vector2(1, 0.059)],
		clay, 22, false)
	F.lathe(st, Vector3.UP * 0.095, Vector3.UP * 0.116,
		[Vector2(0, 0.056), Vector2(1, 0.059)], clay.darkened(0.29), 22, false, true)
	Geo.cylinder(st, Vector3.UP * 0.092, Vector3.UP * 0.097, 0.057, 22, Color(0.19, 0.125, 0.08))


static func _foliage(st: SurfaceTool, rs: Rng.Stream, flowers: Color, dry: float, hanging: bool) -> void:
	var leaf := Color(0.25, 0.43, 0.17).lerp(Color(0.48, 0.33, 0.14), dry)
	for i: int in (8 if hanging else 6):
		var angle := TAU * float(i) / (8.0 if hanging else 6.0) + rs.rng(-0.2, 0.2)
		var outward := Vector3(cos(angle), 0, sin(angle))
		var soil := Vector3.UP * 0.097 + outward * 0.018
		var bend := soil + outward * 0.06 + Vector3.UP * lerpf(0.105, 0.035, dry)
		var tip := bend + outward * lerpf(0.025, 0.075, dry) + Vector3.UP * lerpf(0.10, -0.045, dry)
		if hanging:
			tip = bend + outward * 0.078 - Vector3.UP * rs.rng(0.13, 0.28)
		Geo.cylinder(st, soil, bend, 0.0025, 5, leaf.darkened(0.12), false)
		Geo.cylinder(st, bend, tip, 0.002, 5, leaf, false)
		for j: int in 3:
			var start := soil.lerp(bend, 0.8) if j == 0 else bend.lerp(tip, float(j) * 0.36)
			var direction := outward.rotated(Vector3.UP, -0.8 if j % 2 == 0 else 0.8)
			var length := rs.rng(0.045, 0.067) * lerpf(1.0, 0.78, dry)
			_leaf(st, start, direction, length, dry, leaf.lightened(rs.rng(0.0, 0.13)), hanging)
		if i % 2 == 0 and dry < 0.8:
			_bloom(st, tip, flowers, dry)
	if not hanging:
		# pelargonens täta kupol: runda, lite skålade blad på korta skaft runt jorden, tätast i mitten
		for i: int in 22:
			var ang := rs.rng(0.0, TAU)
			var rr := sqrt(rs.rng(0.0, 1.0)) * 0.075
			var out := Vector3(cos(ang), 0, sin(ang))
			var c := Vector3.UP * (0.13 + (0.075 - rr) * lerpf(0.9, 0.3, dry)) + out * rr
			var nrm := (Vector3.UP * 1.4 + out * (rr / 0.075)).normalized()
			if dry > 0.0:
				nrm = nrm.lerp(out - Vector3.UP * 0.6, dry * 0.7).normalized()
			_round_leaf(st, c, nrm, rs.rng(0.022, 0.032) * lerpf(1.0, 0.8, dry), leaf.lightened(rs.rng(-0.04, 0.12)))
			Geo.cylinder(st, Vector3.UP * 0.1 + out * rr * 0.4, c, 0.0015, 4, leaf.darkened(0.15), false)
	if hanging:
		for i: int in 3:
			var a := TAU * float(i) / 3.0
			Geo.cylinder(st, Vector3(cos(a) * 0.067, 0.108, sin(a) * 0.067), Vector3.UP * 0.36,
				0.0015, 5, Color(0.42, 0.34, 0.24), false)


static func _leaf(st: SurfaceTool, origin: Vector3, direction: Vector3, length: float, dry: float, col: Color, hanging: bool) -> void:
	var side := direction.cross(Vector3.UP)
	var tip := origin + direction * length - Vector3.UP * length * (dry * 0.95 + (0.25 if hanging else 0.0))
	var middle := origin.lerp(tip, 0.54) + Vector3.UP * length * 0.13
	var wing := side * length * lerpf(0.38, 0.20, dry)
	var vertices := PackedVector3Array([
		origin, origin.lerp(tip, 0.28) + wing * 0.8, middle + wing, tip,
		middle - wing, origin.lerp(tip, 0.28) - wing * 0.8])
	for i: int in vertices.size():
		var a := vertices[i]
		var b := vertices[(i + 1) % vertices.size()]
		Geo.tri(st, middle, a, b, (b - middle).cross(a - middle).normalized(), col.darkened(0.11 if i >= 3 else 0.0))
	Geo.cylinder(st, origin, middle, 0.0007, 4, col.lightened(0.26), false)


## Runt, lite skålat blad (pelargon): en solfjäder kring mitten c med normalen n, mörkare zon in mot mitten.
static func _round_leaf(st: SurfaceTool, c: Vector3, n: Vector3, r: float, col: Color) -> void:
	var t1 := n.cross(Vector3.FORWARD if absf(n.y) > 0.9 else Vector3.UP).normalized()
	var t2 := n.cross(t1)
	var seg := 9
	for k: int in seg:
		var a0 := TAU * float(k) / float(seg)
		var a1 := TAU * float(k + 1) / float(seg)
		var p0 := c + (t1 * cos(a0) + t2 * sin(a0)) * r * (1.0 + 0.08 * sin(a0 * 5.0)) + n * r * 0.18
		var p1 := c + (t1 * cos(a1) + t2 * sin(a1)) * r * (1.0 + 0.08 * sin(a1 * 5.0)) + n * r * 0.18
		Geo.tri(st, c, p0, p1, n, col.darkened(0.08 if k % 2 == 0 else 0.0))


static func _bloom(st: SurfaceTool, tip: Vector3, col: Color, dry: float) -> void:
	# Tät samling med fem små blommor, var och en med fem kronblad.
	for i: int in 5:
		var a := TAU * float(i) / 5.0
		var c := tip + Vector3(cos(a) * 0.019, 0.008, sin(a) * 0.019)
		var r := lerpf(0.009, 0.0045, dry)
		Geo.cylinder(st, tip, c, 0.0012, 4, Color(0.30, 0.42, 0.18), false)
		for j: int in 5:
			var b := TAU * float(j) / 5.0
			var u := Vector3(cos(b), -dry * 0.45, sin(b)) * r
			var v := Vector3(-sin(b), 0, cos(b)) * r * 0.5
			Geo.quad(st, c + u * 0.85, v, u * 0.70, col.lightened(float(j) * 0.04))
		F.ball(st, c + Vector3.UP * 0.0015, 0.0028, Color(0.85, 0.59, 0.25), 5, 0.5)


static func _cactus(st: SurfaceTool, col: Color, dry: float) -> void:
	var green := Color(0.31, 0.49, 0.29).lerp(Color(0.48, 0.43, 0.23), dry)
	F.ball(st, Vector3(0, 0.180, 0), 0.044, green, 13, lerpf(2.0, 1.75, dry))
	F.ball(st, Vector3(-0.038, 0.159, 0.013), 0.028, green.lightened(0.10), 10, 1.8)
	for rib: int in 10:
		var ang := TAU * float(rib) / 10.0
		var outward := Vector3(cos(ang), 0, sin(ang))
		for row: int in 4:
			var y := 0.135 + float(row) * 0.027
			var radius := 0.044 * sqrt(maxf(0.0, 1.0 - pow((y - 0.18) / lerpf(0.088, 0.077, dry), 2.0)))
			var pt := Vector3.UP * y + outward * radius
			Geo.cylinder(st, pt, pt + outward * 0.008 + Vector3.UP * 0.006, 0.0007, 3, Color(0.69, 0.64, 0.46), false)
	if dry < 0.8:
		_bloom(st, Vector3.UP * lerpf(0.269, 0.258, dry), col, dry)
