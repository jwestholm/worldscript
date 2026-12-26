extends RefCounted
## Möblerar en industrigård (en polygon) deterministiskt: grupper av containrar i staplar, släp i rader,
## grushögar och pallar, ordnade längs ytans huvudaxel. Ren geometri: generatorn säger vad som är upptaget
## (blocked(q, r) -> bool: hus, vägar, träd, andra saker). Samma svar som plaza.gd: {"f", "trees", "lamps", "cafes"}.

const SALT := 1300


static func furnish(pts: Array, id: int, rng: Object, blocked: Callable, cfg: Dictionary) -> Dictionary:
	var out := {"f": [], "trees": [], "lamps": [], "cafes": []}
	var poly := PackedVector2Array()
	for q in pts:
		poly.append(Vector2(float(q[0]), float(q[1])))
	if poly.size() < 3:
		return out
	var area := 0.0
	for i in poly.size():
		area += poly[i].cross(poly[(i + 1) % poly.size()])
	area = absf(area) * 0.5
	if area < float(cfg.get("min_area", 3000.0)):
		return out
	# huvudaxel = längsta kanten
	var ax := Vector2.RIGHT
	var bl := 0.0
	for i in poly.size():
		var d := poly[(i + 1) % poly.size()] - poly[i]
		if d.length() > bl:
			bl = d.length()
			ax = d / bl
	var ay := Vector2(-ax.y, ax.x)
	var taken: Array = []
	# en sak (längd L längs u, bredd W) får stå om hela fotavtrycket är fritt
	var fits := func(c: Vector2, u: Vector2, L: float, W: float) -> bool:
		var v := Vector2(-u.y, u.x)
		for su in [-0.5, 0.0, 0.5]:
			for sv in [-0.5, 0.5]:
				var q: Vector2 = c + u * L * float(su) + v * W * float(sv)
				if not Geometry2D.is_point_in_polygon(q, poly) or blocked.call(q, 1.0):
					return false
		for t: Array in taken:
			if (t[0] as Vector2).distance_to(c) < float(t[1]) + maxf(L, W) * 0.5:
				return false
		return true
	var bb := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		bb = bb.expand(q)
	var step := float(cfg.get("cluster_m", 32.0))
	var dens := float(cfg.get("density", 0.45))
	var gx := int(bb.size.x / step) + 1
	var gz := int(bb.size.y / step) + 1
	for ix in gx:
		for iz in gz:
			var ci := ix * 1009 + iz
			if rng.f(SALT, id, ci) >= dens:
				continue
			var c: Vector2 = bb.position + Vector2((float(ix) + 0.25 + rng.f(SALT + 1, id, ci) * 0.5) * step,
				(float(iz) + 0.25 + rng.f(SALT + 2, id, ci) * 0.5) * step)
			var kind: float = rng.f(SALT + 3, id, ci)
			var ang := atan2(ax.x, ax.y)
			if kind < 0.3:
				# containrar: en rad om 3-6, staplade 1-3 högt, färg per container
				var n: int = 3 + rng.pick(SALT + 4, 4, id, ci)
				for k in n:
					var q: Vector2 = c + ay * (float(k) - float(n - 1) * 0.5) * 2.7
					if fits.call(q, ax, 6.3, 2.6):
						var hgt: int = 1 + rng.pick(SALT + 5, 3, id, ci * 8 + k)
						var col: int = rng.pick(SALT + 6, 8, id, ci * 8 + k)
						out["f"].append(["container", q.x, q.y, ang, float(col + 10 * hgt), 1.0])
						taken.append([q, 3.2])
			elif kind < 0.52:
				# släp i en rad, 3,6 m isär (som vid en lastkaj)
				var n: int = 3 + rng.pick(SALT + 7, 6, id, ci)
				for k in n:
					var q: Vector2 = c + ay * (float(k) - float(n - 1) * 0.5) * 3.6
					if fits.call(q, ax, 13.8, 2.6):
						out["f"].append(["trailer", q.x, q.y, ang, float(rng.pick(SALT + 8, 6, id, ci * 16 + k)), 1.0])
						taken.append([q, 7.0])
			elif kind < 0.78:
				# parkerade bilar: två rader mot varandra, 2,6 m mellan bilarna, en del luckor
				var n: int = 5 + rng.pick(SALT + 12, 8, id, ci)
				for row in 2:
					for k in n:
						if rng.f(SALT + 13, id, ci * 64 + row * 32 + k) < 0.25:
							continue
						var q: Vector2 = c + ay * (float(k) - float(n - 1) * 0.5) * 2.6 + ax * (float(row) - 0.5) * 5.4
						if fits.call(q, ax, 4.6, 1.9):
							out["f"].append(["parked", q.x, q.y, ang + (PI if row == 1 else 0.0), float(rng.pick(SALT + 14, 8, id, ci * 64 + row * 32 + k)), 1.0])
							taken.append([q, 1.4])
			elif kind < 0.88:
				# grus- eller sandhög
				if fits.call(c, ax, 9.0, 9.0):
					out["f"].append(["heap", c.x, c.y, ang, float(rng.pick(SALT + 9, 3, id, ci)), 1.0])
					taken.append([c, 5.5])
			else:
				# pallar i små staplar
				var n: int = 4 + rng.pick(SALT + 10, 6, id, ci)
				for k in n:
					var q: Vector2 = c + ax * (float(k % 3) - 1.0) * 1.6 + ay * (float(k / 3) - 1.0) * 1.6
					if fits.call(q, ax, 1.3, 1.3):
						out["f"].append(["pallets", q.x, q.y, ang, float(1 + rng.pick(SALT + 11, 5, id, ci * 16 + k)), 1.0])
						taken.append([q, 0.9])
	return out
