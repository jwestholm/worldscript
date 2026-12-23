extends RefCounted
## Former för föremål (motor): rundade rektanglar som lyfts i höjdled. Det är handfat, badkar, toalettstolar,
## hinkar och skålar. Normalerna räknas ur profilen och trianglarna vänds rätt, så samma kod fungerar för ytter-
## och innersidor.

const Geo = preload("res://engine/presentation/geo.gd")


## Ring i xz-planet: rundad rektangel med halvbredd hw (x), halvdjup hd (z), hörnradie r, centrum c.
static func ring(c: Vector3, hw: float, hd: float, r: float, seg: int) -> Array:
	r = clampf(r, 0.001, minf(hw, hd) - 0.0005)
	var pts: Array = []
	var nrm: Array = []
	var corners := [Vector2(hw - r, hd - r), Vector2(-hw + r, hd - r), Vector2(-hw + r, -hd + r), Vector2(hw - r, -hd + r)]
	for k in 4:
		for j in seg + 1:
			var a := (float(k) + float(j) / float(seg)) * PI * 0.5
			var n := Vector2(cos(a), sin(a))
			var q: Vector2 = corners[k] + n * r
			pts.append(c + Vector3(q.x, 0, q.y))
			nrm.append(Vector3(n.x, 0, n.y))
	return [pts, nrm]


## Lyft genom profilen [[y, hw, hd, r], ...] (nerifrån och upp, eller tvärtom). inward: normalerna pekar in
## (insidan av en skål). Ytan blir sluten runt om men öppen i ändarna.
static func lathe(st: SurfaceTool, c: Vector3, profile: Array, inward: bool, seg: int = 4, col := Color.WHITE) -> void:
	var rings: Array = []
	for pr in profile:
		rings.append(ring(c + Vector3(0, pr[0], 0), pr[1], pr[2], pr[3], seg))
	for k in rings.size() - 1:
		var a: Array = rings[k]
		var b: Array = rings[k + 1]
		var n := (a[0] as Array).size()
		for i in n:
			var i2 := (i + 1) % n
			var pa: Vector3 = a[0][i]
			var pb: Vector3 = b[0][i]
			var na := _slope_n(a[1][i], pa, pb, inward)
			var na2 := _slope_n(a[1][i2], a[0][i2], b[0][i2], inward)
			_quad(st, pa, a[0][i2], b[0][i2], pb, na, na2, na2, na, col)


## Platt lock (botten eller topp) över en ring, normal up eller ner.
static func cap(st: SurfaceTool, c: Vector3, pr: Array, up: bool, seg: int = 4, col := Color.WHITE) -> void:
	var rg := ring(c + Vector3(0, pr[0], 0), pr[1], pr[2], pr[3], seg)
	var mid := c + Vector3(0, pr[0], 0)
	var nv := Vector3.UP if up else Vector3.DOWN
	var pts: Array = rg[0]
	for i in pts.size():
		Geo.tri(st, mid, pts[i], pts[(i + 1) % pts.size()], nv, col)


## Plan ring mellan två ringar på samma höjd (en kant, t.ex. handfatets överkant).
static func rim(st: SurfaceTool, c: Vector3, outer: Array, inner: Array, up: bool, seg: int = 4, col := Color.WHITE) -> void:
	var ro := ring(c + Vector3(0, outer[0], 0), outer[1], outer[2], outer[3], seg)
	var ri := ring(c + Vector3(0, inner[0], 0), inner[1], inner[2], inner[3], seg)
	var nv := Vector3.UP if up else Vector3.DOWN
	var n := (ro[0] as Array).size()
	for i in n:
		var i2 := (i + 1) % n
		_quad(st, ro[0][i], ro[0][i2], ri[0][i2], ri[0][i], nv, nv, nv, nv, col)


## Skål: yttre form, kant, insida och botten. outer/inner: profiler nerifrån och upp.
static func basin(st: SurfaceTool, c: Vector3, outer: Array, inner: Array, seg: int = 4, col := Color.WHITE) -> void:
	lathe(st, c, outer, false, seg, col)
	cap(st, c, outer[0], false, seg, col)
	rim(st, c, outer[outer.size() - 1], inner[inner.size() - 1], true, seg, col)
	lathe(st, c, inner, true, seg, col)
	cap(st, c, inner[0], true, seg, col)


static func _slope_n(n0: Vector3, pa: Vector3, pb: Vector3, inward: bool) -> Vector3:
	var d := pb - pa
	var flat := Vector2(d.x, d.z).dot(Vector2(n0.x, n0.z))
	var sy := signf(d.y) if d.y != 0.0 else 1.0
	var n := n0 * maxf(absf(d.y), 0.001) - Vector3(0, flat, 0) * sy
	if n.length() < 0.0001:
		n = n0
	n = n.normalized()
	return -n if inward else n


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, col: Color) -> void:
	var nf := (na + nb + nc + nd)
	var flip := (b - a).cross(c - a).dot(nf) > 0.0
	var tris := [[a, na], [b, nb], [c, nc], [a, na], [c, nc], [d, nd]]
	if flip:
		tris = [[a, na], [c, nc], [b, nb], [a, na], [d, nd], [c, nc]]
	for t in tris:
		Geo.vert(st, t[0], t[1], col, 1.0)
