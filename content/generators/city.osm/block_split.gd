extends RefCounted
## Delar en kvartersbyggnad (OSM ritar ofta ett helt innerstadskvarter som ett enda hus) i fastigheter längs gatan:
## ett band med djupet d innanför ytterkanten, kapat vinkelrätt mot gatan var 10–25:e meter, och resten (gården)
## som ett lågt gårdshus eller en öppen gård. Polygonoperationerna (Clipper i Geometry2D) klarar spetsiga hörn,
## avskurna gathörn och korta kanter: varje fasadkant får en remsa mellan hörnens bisektriser, de långa fasaderna
## väljer först och de korta får det som blir över.
## Deterministiskt: allt slumpmässigt kommer ur rng.f(salt, id, k). Används av city.osm; fristående för andra.

const Rng = preload("res://engine/core/rng.gd")


## pts: ytterring [[x, z], ...]; holes: gårdar ur kartan. Ger {"pieces": [{pts, ax: [x, z] (gatans riktning),
## corner: bool}], "inner": pts | [], "d": djup} eller {} när formen inte går att dela.
static func split(pts: Array, holes: Array, id: int, rng: Rng, depth: Array, frontage: Array) -> Dictionary:
	var ring := _simplify(_vec(pts), 4.0)
	if ring.size() < 3:
		return {}
	if _area(ring) < 0.0:
		ring.reverse()
	var hv: Array = []
	for h in holes:
		hv.append(_vec(h))
	var d := lerpf(float(depth[0]), float(depth[1]), rng.f(811, id))
	var inner := PackedVector2Array()
	var best := 0.0
	for poly in Geometry2D.offset_polygon(ring, -d, Geometry2D.JOIN_MITER):
		var a := absf(_area(poly))
		if a > best:
			best = a
			inner = poly
	if best < 30.0:
		return {}
	var n := ring.size()
	# kanterna i längdordning: långa fasader först
	var order: Array = range(n)
	order.sort_custom(func(a: int, b: int) -> bool: return ring[a].distance_squared_to(ring[(a + 1) % n]) > ring[b].distance_squared_to(ring[(b + 1) % n]))
	var taken: Array = []
	var out: Array = []
	for i: int in order:
		var v0 := ring[i]
		var v1 := ring[(i + 1) % n]
		var L := v0.distance_to(v1)
		if L < 0.5:
			continue
		var b := (v1 - v0) / L
		var nb := Vector2(-b.y, b.x)
		var w0 := _miter(ring, i, d)
		var w1 := _miter(ring, (i + 1) % n, d)
		var strip := PackedVector2Array([v0, v1, v1 + w1, v0 + w0])
		if _area(strip) <= 0.0 or Geometry2D.segment_intersects_segment(v0, v0 + w0, v1, v1 + w1) != null:
			# korta kanter mellan spetsiga hörn: bisektriserna korsas, remsan blir en triangel
			var x: Variant = Geometry2D.line_intersects_line(v0, w0, v1, w1)
			if x == null:
				continue
			strip = PackedVector2Array([v0, v1, x as Vector2])
		var region := _cut([strip], [ring], true)
		region = _cut(region, [inner], false)
		for h in hv:
			region = _cut(region, [h], false)
		region = _cut(region, taken, false)
		if region.is_empty():
			continue
		taken.append_array(region)
		# kapen vinkelrätt mot gatan
		var cuts: Array = [-1e4]
		var f := lerpf(float(frontage[0]), float(frontage[1]), rng.f(812, id, i))
		var k := maxi(0, roundi(L / f) - 1)
		for j in k:
			var t := (float(j) + 1.0) / float(k + 1) + (rng.f(813, id, i * 64 + j) - 0.5) * 0.4 / float(k + 1)
			cuts.append(t * L)
		cuts.append(1e4)
		for j in cuts.size() - 1:
			var s0: float = cuts[j]
			var s1: float = cuts[j + 1]
			var far := d * 4.0
			var slab := PackedVector2Array([v0 + b * s0 - nb * far, v0 + b * s1 - nb * far, v0 + b * s1 + nb * far, v0 + b * s0 + nb * far])
			for pc in _cut(region, [slab], true):
				if absf(_area(pc)) > 12.0:
					out.append({"pts": _arr(pc), "ax": [snappedf(b.x, 0.0001), snappedf(b.y, 0.0001)], "corner": j == 0 or j == cuts.size() - 2, "front": L})
	if out.is_empty():
		return {}
	var holes_in := true
	for h in hv:
		for q in (h as PackedVector2Array):
			if not Geometry2D.is_point_in_polygon(q, inner):
				holes_in = false
	return {"pieces": out, "inner": _arr(inner) if holes_in else [], "d": d}


## Hörnets bisektris d meter in (geringen), högst 3d lång så att spetsiga hörn inte skjuter iväg.
static func _miter(ring: PackedVector2Array, i: int, d: float) -> Vector2:
	var n := ring.size()
	var a := (ring[i] - ring[(i - 1 + n) % n]).normalized()
	var b := (ring[(i + 1) % n] - ring[i]).normalized()
	var na := Vector2(-a.y, a.x)
	var nb := Vector2(-b.y, b.x)
	var m := (na + nb) / maxf(1.0 + na.dot(nb), 0.05) * d
	return m.limit_length(d * 3.0)


## Polygonerna i src snittade med (keep) eller utan (not keep) polygonerna i cut. Hål i resultatet (motsatt varv)
## tas bort: bitarna är enkla polygoner.
static func _cut(src: Array, cut: Array, keep: bool) -> Array:
	var cur: Array = src
	for c in cut:
		var nxt: Array = []
		for p in cur:
			var res: Array = Geometry2D.intersect_polygons(p, c) if keep else Geometry2D.clip_polygons(p, c)
			var big := 0.0
			var cw := false
			for r in res:
				var a := absf(_area(r))
				if a > big:
					big = a
					cw = Geometry2D.is_polygon_clockwise(r)
			for r in res:
				var rp: PackedVector2Array = r
				if rp.size() >= 3 and Geometry2D.is_polygon_clockwise(rp) == cw:
					nxt.append(rp)
		cur = nxt
		if cur.is_empty():
			break
	return cur


## Tar bort hörn som nästan inte bryter linjen och mycket korta kanter: minsta triangel först.
static func _simplify(ring: PackedVector2Array, min_tri: float) -> PackedVector2Array:
	var r := PackedVector2Array(ring)
	if r.size() > 1 and r[0].distance_to(r[r.size() - 1]) < 0.05:
		r.remove_at(r.size() - 1)
	while r.size() > 3:
		var best := -1
		var ba := 1e9
		for i in r.size():
			var a := r[(i - 1 + r.size()) % r.size()]
			var c := r[(i + 1) % r.size()]
			var t := absf((r[i] - a).cross(c - a)) * 0.5
			if minf(a.distance_to(r[i]), r[i].distance_to(c)) < 1.5:
				t = 0.0
			if t < ba:
				ba = t
				best = i
		if ba > min_tri:
			break
		r.remove_at(best)
	return r


static func _area(r: PackedVector2Array) -> float:
	var s := 0.0
	for i in r.size():
		s += r[i].cross(r[(i + 1) % r.size()])
	return s * 0.5


static func _vec(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in pts:
		out.append(Vector2(float(q[0]), float(q[1])))
	return out


static func _arr(r: PackedVector2Array) -> Array:
	var out: Array = []
	for q in r:
		out.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01)])
	return out
