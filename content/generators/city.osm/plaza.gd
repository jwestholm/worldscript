extends RefCounted
## Möblerar ett torg (en polygon) deterministiskt: bänkar, blomlådor, cykelställ och lyktor längs kanten, träd i
## grupper med trädgaller, ett mittstycke (fontän eller skulptur), torghandel i två rader och uteserveringar längs
## de längsta kanterna. Ren geometri, inget OSM-specifikt: generatorn säger vad som är upptaget (blocked).
##
## furnish(pts, id, rng, blocked, cfg) -> {"f": [[k, x, z, vinkel, w, sida]], "trees": [[x, z, art]],
##   "lamps": [[x, z, vinkel, sort]], "cafes": [{at, face, len}]}
## blocked(q: Vector2, r: float) -> bool: true om en sak med radien r inte får stå i q.

const SALT := 900


static func furnish(pts: Array, id: int, rng: Object, blocked: Callable, cfg: Dictionary) -> Dictionary:
	var out := {"f": [], "trees": [], "lamps": [], "cafes": []}
	var poly := PackedVector2Array()
	for q in pts:
		poly.append(Vector2(float(q[0]), float(q[1])))
	if poly.size() < 3:
		return out
	var area := absf(_area(poly))
	if area < float(cfg.get("min_area", 500.0)):
		return out
	var taken: Array = [] # [Vector2, r] som torget självt redan har ställt dit
	var free := func(q: Vector2, r: float) -> bool:
		if not Geometry2D.is_point_in_polygon(q, poly) or blocked.call(q, r):
			return false
		for t: Array in taken:
			if (t[0] as Vector2).distance_to(q) < r + float(t[1]):
				return false
		return true
	var ctr := _centroid(poly)
	var ax := _axis(poly)
	var ay := Vector2(-ax.y, ax.x)
	# mittstycke
	var feat_r := 0.0
	if area >= float(cfg.get("feature_area", 1000.0)):
		var ft: String = "fountain" if rng.f(SALT, id) < float(cfg.get("fountain", 0.5)) else "sculpture"
		var rr: float = 4.0 if ft == "fountain" else 2.0
		if free.call(ctr, rr):
			out["f"].append([ft, ctr.x, ctr.y, rng.f(SALT + 1, id) * TAU, 0.0, 1.0])
			taken.append([ctr, rr + 2.0])
			feat_r = rr
	# torghandel: två rader stånd mittemot varandra, på ena sidan om mittstycket
	if area >= float(cfg.get("market_area", 1400.0)) and rng.f(SALT + 2, id) < float(cfg.get("market", 0.7)):
		var n: int = clampi(int(area / 350.0), 4, 12)
		var side: float = -1.0 if rng.f(SALT + 3, id) < 0.5 else 1.0
		var mc := ctr + ay * side * (feat_r + 9.0)
		var placed := 0
		for row in 2:
			for i in n / 2:
				var u := (float(i) - float(n / 2 - 1) * 0.5) * 3.6
				var q := mc + ax * u + ay * (float(row) - 0.5) * 6.0
				if free.call(q, 1.6):
					# vänd mot gången mellan raderna; w = färgvariant
					var fwd := ay * (1.0 if row == 0 else -1.0)
					out["f"].append(["stall", q.x, q.y, atan2(fwd.x, fwd.y), float(rng.pick(SALT + 4, 6, id, row * 16 + i)), 1.0])
					if rng.f(SALT + 12, id, row * 16 + i) < 0.6:
						var cq: Vector2 = q + fwd * 2.0 + ax * (rng.f(SALT + 13, id, row * 16 + i) - 0.5) * 1.6
						out["f"].append(["group", cq.x, cq.y, atan2(-fwd.x, -fwd.y), float(1 + rng.pick(SALT + 14, 2, id, row * 16 + i)), 1.0])
					taken.append([q, 1.8])
					placed += 1
		if placed > 0:
			taken.append([mc, 3.0]) # gången
	# uteserveringar längs de längsta kanterna (bara om det finns plats och ingen redan står där)
	var cafes := int(cfg.get("cafes", 2))
	if cafes > 0 and area >= 900.0:
		var edges: Array = []
		for i in poly.size():
			edges.append([poly[i].distance_to(poly[(i + 1) % poly.size()]), i])
		edges.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var made := 0
		for e: Array in edges:
			if made >= cafes or float(e[0]) < 14.0:
				break
			var a := poly[int(e[1])]
			var b := poly[(int(e[1]) + 1) % poly.size()]
			var mid := (a + b) * 0.5
			var inward := (ctr - mid).normalized()
			var nrm := Vector2(-(b - a).y, (b - a).x).normalized()
			if nrm.dot(inward) < 0.0:
				nrm = -nrm
			var q := mid + nrm * 4.5
			var ln := minf(float(e[0]) * 0.5, 18.0)
			if rng.f(SALT + 5, id, made) < 0.75 and free.call(q, ln * 0.5) and free.call(q + (b - a).normalized() * ln * 0.45, 2.0) and free.call(q - (b - a).normalized() * ln * 0.45, 2.0):
				out["cafes"].append({"at": [q.x, q.y], "face": [q.x + nrm.x, q.y + nrm.y], "len": ln})
				taken.append([q, ln * 0.5])
				made += 1
	# kantens möbler: var 9-13 m, i en växlande följd
	var ring := Geometry2D.offset_polygon(poly, -2.4, Geometry2D.JOIN_MITER)
	if not ring.is_empty():
		var rp: PackedVector2Array = ring[0]
		var seq := ["bench", "planter", "lamp", "bench", "bike_rack", "lamp", "planter"]
		var k: int = rng.pick(SALT + 6, seq.size(), id)
		var acc: float = rng.f(SALT + 7, id) * 6.0
		for i in rp.size():
			var a := rp[i]
			var b := rp[(i + 1) % rp.size()]
			var L := a.distance_to(b)
			if L < 0.5:
				continue
			var dir := (b - a) / L
			var s: float = 10.0 - acc
			while s < L:
				var q := a + dir * s
				var it: String = String(seq[k % seq.size()])
				var r: float = 0.8 if it == "lamp" else 1.3
				if free.call(q, r):
					if it == "lamp":
						out["lamps"].append([q.x, q.y, atan2(dir.x, dir.y), int(cfg.get("lamp_sort", 0))])
					else:
						out["f"].append([it, q.x, q.y, atan2(dir.x, dir.y), 0.0, 1.0])
						if it == "bench" and rng.f(SALT + 15, id, i * 64 + int(s)) < float(cfg.get("sitting", 0.5)):
							out["f"].append(["sitters", q.x, q.y, atan2(dir.x, dir.y), float(1 + rng.pick(SALT + 16, 3, id, i * 64 + int(s))), 1.0])
					taken.append([q, r])
					k += 1
				s += 7.0 + rng.f(SALT + 8, id, i * 64 + int(s)) * 3.0
			acc = L - (s - (9.0 + 2.0))
			acc = clampf(acc, 0.0, 8.0)
	# människor som står och pratar på öppna ytor: ungefär en grupp per 150 m²
	var ng := int(area / float(cfg.get("group_m2", 150.0)))
	if ng > 0:
		var bb0 := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			bb0 = bb0.expand(q)
		for gi in ng * 2:
			if (out["f"] as Array).filter(func(f: Array) -> bool: return f[0] == "group").size() >= ng + 6:
				break
			var q: Vector2 = bb0.position + Vector2(rng.f(SALT + 17, id, gi), rng.f(SALT + 18, id, gi)) * bb0.size
			if free.call(q, 1.2):
				out["f"].append(["group", q.x, q.y, rng.f(SALT + 19, id, gi) * TAU, float(1 + rng.pick(SALT + 20, 4, id, gi)), 1.0])
				taken.append([q, 1.2])
	# träd i grupper på ett glest rutnät (inte i torghandeln, kring mittstycket eller i kanten)
	var tp := float(cfg.get("trees", 0.22))
	if tp > 0.0:
		var bb := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			bb = bb.expand(q)
		var step := 10.0
		var inner := Geometry2D.offset_polygon(poly, -4.0, Geometry2D.JOIN_MITER)
		if not inner.is_empty():
			var ip: PackedVector2Array = inner[0]
			var gx := int(bb.size.x / step) + 1
			var gz := int(bb.size.y / step) + 1
			for ix in gx:
				for iz in gz:
					if rng.f(SALT + 9, id, ix * 997 + iz) >= tp:
						continue
					var q: Vector2 = bb.position + Vector2((float(ix) + 0.2 + rng.f(SALT + 10, id, ix * 997 + iz) * 0.6) * step,
						(float(iz) + 0.2 + rng.f(SALT + 11, id, ix * 997 + iz) * 0.6) * step)
					if not Geometry2D.is_point_in_polygon(q, ip) or not free.call(q, 2.5):
						continue
					out["trees"].append([q.x, q.y, 2])
					out["f"].append(["tree_grate", q.x, q.y, atan2(ax.x, ax.y), 0.0, 1.0])
					taken.append([q, 3.0])
	return out


static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		s += p[i].cross(p[(i + 1) % p.size()])
	return s * 0.5


static func _centroid(p: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	var a := 0.0
	for i in p.size():
		var cr := p[i].cross(p[(i + 1) % p.size()])
		c += (p[i] + p[(i + 1) % p.size()]) * cr
		a += cr
	if absf(a) < 1e-6:
		for q in p:
			c += q
		return c / float(p.size())
	return c / (3.0 * a)


## Längsta kantens riktning (torgets huvudaxel).
static func _axis(p: PackedVector2Array) -> Vector2:
	var best := Vector2.RIGHT
	var bl := 0.0
	for i in p.size():
		var d := p[(i + 1) % p.size()] - p[i]
		if d.length() > bl:
			bl = d.length()
			best = d / bl
	return best
