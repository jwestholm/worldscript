extends RefCounted
## Polylinje i markplanet (x, z) med rutnätsindex för snabba avståndsfrågor.
## Används för stigar, vägar, rutter och reserverade ytor.

const CELL := 8.0

var pts: PackedVector2Array
var cum: PackedFloat32Array # kumulativ längd
var length := 0.0
var reach := 0.0
var _grid := {}
var _min := Vector2.ZERO
var _max := Vector2.ZERO


func _init(points: PackedVector2Array, query_reach: float = 12.0) -> void:
	pts = points
	reach = query_reach
	cum.resize(pts.size())
	var acc := 0.0
	for i in pts.size():
		if i > 0:
			acc += pts[i].distance_to(pts[i - 1])
		cum[i] = acc
	length = acc
	if pts.is_empty():
		return
	_min = pts[0]
	_max = pts[0]
	for p in pts:
		_min = _min.min(p)
		_max = _max.max(p)
	for i in pts.size() - 1:
		var a := pts[i].min(pts[i + 1]) - Vector2(reach, reach)
		var b := pts[i].max(pts[i + 1]) + Vector2(reach, reach)
		for cx in range(int(floor(a.x / CELL)), int(floor(b.x / CELL)) + 1):
			for cz in range(int(floor(a.y / CELL)), int(floor(b.y / CELL)) + 1):
				var key := Vector2i(cx, cz)
				if not _grid.has(key):
					_grid[key] = PackedInt32Array()
				_grid[key].append(i)


## Signerat avstånd till linjen (positivt till vänster om färdriktningen).
## Returnerar 1e6 om längre bort än reach.
func signed_distance(x: float, z: float) -> float:
	var key := Vector2i(int(floor(x / CELL)), int(floor(z / CELL)))
	if not _grid.has(key):
		return 1e6
	var p := Vector2(x, z)
	var best := 1e6
	var sgn := 1.0
	for i in _grid[key]:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var l2 := ab.length_squared()
		var t := 0.0 if l2 <= 0.0 else clampf((p - a).dot(ab) / l2, 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
			var c := ab.cross(p - a)
			sgn = -1.0 if c < 0.0 else 1.0
	return best * sgn


func distance(x: float, z: float) -> float:
	return absf(signed_distance(x, z))


func point_at(dist: float) -> Vector2:
	if pts.size() < 2:
		return pts[0] if pts.size() == 1 else Vector2.ZERO
	dist = clampf(dist, 0.0, length)
	var i := cum.bsearch(dist)
	i = clampi(i, 1, pts.size() - 1)
	var seg := cum[i] - cum[i - 1]
	var t := 0.0 if seg <= 0.0 else (dist - cum[i - 1]) / seg
	return pts[i - 1].lerp(pts[i], t)


func tangent_at(dist: float) -> Vector2:
	var a := point_at(dist - 0.5)
	var b := point_at(dist + 0.5)
	return (b - a).normalized()


## Närmaste punkts sträcka längs linjen.
func project(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1e9
	var best_d := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var l2 := ab.length_squared()
		var t := 0.0 if l2 <= 0.0 else clampf((p - a).dot(ab) / l2, 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
			best_d = cum[i] + sqrt(l2) * t
	return best_d


func to_array() -> Array:
	var out: Array = []
	for p in pts:
		out.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
	return out
