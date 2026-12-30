extends RefCounted
## Papplåda (wellpapp): flyttkartong, liten låda, två staplade, öppen med flikarna uppe. Kartongen är tunn: en kula går
## rakt igenom (break_materials.json: cardboard), så ingen kan gömma sig bakom den.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const SIZES := [Vector3(0.6, 0.42, 0.4), Vector3(0.36, 0.28, 0.3), Vector3(0.6, 0.42, 0.4), Vector3(0.5, 0.36, 0.36)]


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	return Prop.instance("cardboard_box", e, style, _build)


static func _build(st: SurfaceTool, v: int, rs: Rng.Stream) -> void:
	var s: Vector3 = SIZES[v % SIZES.size()]
	var c := Color(0.62, 0.47, 0.31).darkened(rs.rng(0.0, 0.15))
	_box(st, Vector3.ZERO, s, c, v == 3, rs)
	if v == 2:
		var s2 := Vector3(0.46, 0.32, 0.34)
		_box(st, Vector3(rs.rng(-0.05, 0.05), s.y, rs.rng(-0.03, 0.03)), s2, c.lightened(0.05), false, rs)


static func _box(st: SurfaceTool, at: Vector3, s: Vector3, c: Color, open: bool, rs: Rng.Stream) -> void:
	var tape := Color(0.72, 0.6, 0.42)
	if open:
		# öppen: fyra väggar och botten, flikarna utåt
		var t := 0.006
		_b(st, at + Vector3(0, t * 0.5, 0), Vector3(s.x, t, s.z), c)
		_b(st, at + Vector3(0, s.y * 0.5, s.z * 0.5 - t * 0.5), Vector3(s.x, s.y, t), c)
		_b(st, at + Vector3(0, s.y * 0.5, -s.z * 0.5 + t * 0.5), Vector3(s.x, s.y, t), c)
		_b(st, at + Vector3(s.x * 0.5 - t * 0.5, s.y * 0.5, 0), Vector3(t, s.y, s.z), c)
		_b(st, at + Vector3(-s.x * 0.5 + t * 0.5, s.y * 0.5, 0), Vector3(t, s.y, s.z), c)
		for sg: float in [-1.0, 1.0]:
			var a := rs.rng(0.25, 0.7)
			var fz := Vector3(s.x, t, s.z * 0.5)
			_b(st, at + Vector3(0, s.y + sin(a) * s.z * 0.25, sg * (s.z * 0.5 + cos(a) * s.z * 0.25)), fz, c.darkened(0.06))
	else:
		_b(st, at + Vector3(0, s.y * 0.5, 0), s, c)
		_b(st, at + Vector3(0, s.y + 0.001, 0), Vector3(0.05, 0.002, s.z + 0.004), tape)
		_b(st, at + Vector3(0, s.y * 0.75, s.z * 0.5 + 0.001), Vector3(0.05, s.y * 0.5, 0.002), tape)


## Låda med mitt och hela mått (Geo.box tar halva).
static func _b(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	Geo.box(st, c, size * 0.5, col)
