extends RefCounted
## Små föremål med origo på möbelns ovansida.
const F = preload("res://content/kinds/_shared/furn.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const GLOBE_MAP = preload("res://content/kinds/table_ornament/globe.gdshader")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var variant: int = clampi(int(e.get("variant", 0)), 0, 2)
	var bloom: Color = F.color_param(p.get("flower_color", []), Color(0.82, 0.39, 0.52))
	var key: String = "table_ornament:%d:%s" % [variant, str(bloom) if variant == 0 else ""]
	var root: Node3D = Prop.instance_aged(e, style, key, func() -> ArrayMesh:
		var surfaces: Dictionary = F.surfaces()
		match variant:
			0: _vase(surfaces, bloom)
			1: _stand(surfaces)
			2: _casket(surfaces)
		return F.commit(surfaces, style, 0.48))
	if variant == 1:
		var ball: MeshInstance3D = MeshInstance3D.new()
		ball.name = "Globe"
		ball.mesh = style.cached("table_ornament_ball", func() -> SphereMesh:
			var sphere: SphereMesh = SphereMesh.new()
			sphere.radius = 0.123
			sphere.height = 0.246
			sphere.radial_segments = 48
			sphere.rings = 24
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = GLOBE_MAP
			sphere.material = mat
			return sphere)
		ball.position.y = 0.218
		ball.rotation.z = deg_to_rad(23.4)
		root.add_child(ball)
	return root


static func _vase(s: Dictionary, bloom: Color) -> void:
	var glaze: Color = Color(0.81, 0.86, 0.82)
	PG.lathe(s["gloss"], [[0.0, 0.0], [0.0, 0.037], [0.012, 0.048], [0.045, 0.053], [0.079, 0.041],
		[0.11, 0.022], [0.139, 0.018], [0.151, 0.029], [0.156, 0.03], [0.157, 0.024], [0.138, 0.015]], glaze, 0.0, 0.0, 24)
	var stem: SurfaceTool = s["wood"]
	var tip: Vector3 = Vector3(0.049, 0.337, 0.008)
	var green: Color = Color(0.28, 0.41, 0.17)
	F.rod(stem, [Vector3(0, 0.128, 0), Vector3(0.006, 0.197, 0), Vector3(0.027, 0.26, 0.01), tip], 0.0028, green)
	for i: int in range(3):
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var point: Vector3 = Vector3(0.009 + i * 0.012, 0.192 + i * 0.037, 0.006)
		PG.leaf(stem, point, Vector3(side, 0.72, 0.19).normalized(), Vector3(0, 0, 1),
			0.076 - i * 0.012, 0.028, 0.008, green.lightened(i * 0.04))
	var petals: SurfaceTool = s["cloth"]
	var normal: Vector3 = Vector3(0.08, 0.37, 1.0).normalized()
	var up: Vector3 = normal.cross(Vector3.RIGHT).normalized()
	for ring: int in range(3):
		for i: int in range(7):
			var angle: float = TAU * float(i) / 7.0 + ring * 0.39
			var dir: Vector3 = cos(angle) * Vector3.RIGHT + sin(angle) * up
			var spread: float = 0.044 - ring * 0.01
			var start: Vector3 = tip + normal * (ring * 0.006) + dir * 0.006
			PG.leaf(petals, start, dir, normal.cross(dir), spread, spread * 0.65, 0.008, bloom.lightened(0.07 * ring))
	F.ball(petals, tip + normal * 0.019, 0.008, bloom.darkened(0.23), 12)


static func _stand(s: Dictionary) -> void:
	var brown: Color = Color(0.24, 0.12, 0.07)
	PG.lathe(s["gloss"], [[0.0, 0.0], [0.0, 0.088], [0.012, 0.088], [0.02, 0.075], [0.028, 0.061],
		[0.039, 0.033], [0.05, 0.022], [0.064, 0.026], [0.078, 0.014], [0.09, 0.018]], brown, 0.0, 0.0, 28)
	var axis: Vector3 = Basis(Vector3.BACK, deg_to_rad(23.4)) * Vector3.UP
	var center: Vector3 = Vector3(0, 0.218, 0)
	PG.oval_ring(s["brass"], center, axis, Vector3.RIGHT.rotated(Vector3.BACK, deg_to_rad(23.4)),
		0.134, 0.134, 0.0045, Color.WHITE, 48, 7)
	for side: float in [-1.0, 1.0]:
		F.ball(s["brass"], center + axis * (side * 0.13), 0.008, Color.WHITE, 10)


static func _casket(s: Dictionary) -> void:
	var black: Color = Color(0.062, 0.044, 0.034)
	Geo.box(s["gloss"], Vector3(0, 0.039, 0), Vector3(0.146, 0.039, 0.086), black)
	F.cushion(s["gloss"], Vector3(0, 0.096, 0), Vector3(0.151, 0.018, 0.09), 0.012, {"col": black.lightened(0.04)})
	for x: float in [-0.101, 0.101]:
		Geo.box(s["iron"], Vector3(x, 0.114, 0), Vector3(0.012, 0.0015, 0.081), Color.WHITE)
		Geo.box(s["iron"], Vector3(x, 0.057, 0.087), Vector3(0.012, 0.05, 0.0025), Color.WHITE)
		for y: float in [0.022, 0.052, 0.083]:
			F.ball(s["brass"], Vector3(x, y, 0.091), 0.003, Color.WHITE, 6)
	Geo.box(s["brass"], Vector3(0, 0.063, 0.09), Vector3(0.021, 0.017, 0.002), Color.WHITE)
	Geo.box(s["wood"], Vector3(0, 0.063, 0.093), Vector3(0.003, 0.008, 0.001), black.darkened(0.45))
