extends RefCounted
## Nött tapet med en tunn genomgående spricka. Lokalt är -z mot väggen.
const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var length: float = clampf(float(p.get("length_m", 0.7)), 0.15, 2.0)
	var spin: float = deg_to_rad(float(p.get("angle_deg", 0.0)))
	var direction: Vector2 = Vector2.UP.rotated(spin) * -1.0
	var lateral: Vector2 = direction.orthogonal()
	var random: Object = Geo.stream(hash(String(e.get("id", ""))))
	var points: Array[Vector2] = []
	var segments: int = maxi(4, ceili(length / 0.065))
	for i: int in range(segments + 1):
		var t: float = float(i) / float(segments)
		var drift: float = float(random.rng(-0.027, 0.027)) * sin(PI * t)
		points.append(direction * (t - 0.5) * length + lateral * drift)
	var st: SurfaceTool = Geo.begin()
	_strip(st, points, 0.0038)
	var branch: Array[Vector2] = []
	var fork: Vector2 = points[floori(float(segments) / 3.0)]
	for i: int in range(5):
		var t: float = float(i) / 4.0
		branch.append(fork + (direction * 0.17 + lateral * 0.09) * (t * length)
			+ lateral * float(random.rng(-0.011, 0.011)) * sin(PI * t))
	_strip(st, branch, 0.0018)
	var mesh: ArrayMesh = ArrayMesh.new()
	Geo.commit(st, mesh, style.aged_mat("prop", 0.92))
	var mark: MeshInstance3D = MeshInstance3D.new()
	mark.mesh = mesh
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var root: Node3D = Node3D.new()
	mark.position = Vector3(0, float(p.get("hang_y", 1.6)), -float(p.get("setback_m", 0.018)))
	root.add_child(mark)
	return root


static func _strip(st: SurfaceTool, points: Array[Vector2], width: float) -> void:
	var normals: Array[Vector2] = []
	for i: int in points.size():
		var a: Vector2 = points[maxi(i - 1, 0)]
		var b: Vector2 = points[mini(i + 1, points.size() - 1)]
		var taper: float = sin(PI * float(i) / (points.size() - 1))
		normals.append((b - a).normalized().orthogonal() * width * maxf(0.08, taper))
	for i: int in range(points.size() - 1):
		var a: Vector2 = points[i] - normals[i]
		var b: Vector2 = points[i + 1] - normals[i + 1]
		var c: Vector2 = points[i + 1] + normals[i + 1]
		var d: Vector2 = points[i] + normals[i]
		Geo.face4(st, Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(c.x, c.y, 0), Vector3(d.x, d.y, 0),
			Vector3.FORWARD, Color(0.14, 0.106, 0.087))
