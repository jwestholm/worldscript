extends RefCounted
## Procedurella meshar: gran, björk, sten, buske. Allt byggs av matematik, inga filer.
## Färger anges i sRGB och lagras linjärt i vertexfärg; alfa = fladdermask (1 = blad/barr).

const ForestGen = preload("res://generators/forest/forest_gen.gd")


class Rnd:
	const FG = preload("res://generators/forest/forest_gen.gd")
	var s: int

	func _init(seed_value: int) -> void:
		s = seed_value & 0xFFFFFFFF

	func f() -> float:
		s = FG.hash32(s + 0x6D2B79F5)
		return float(s) / 4294967296.0

	func rng(a: float, b: float) -> float:
		return a + (b - a) * f()


static func palette(season: String) -> Dictionary:
	var p := {
		"bark": Color(0.33, 0.24, 0.17), "bark_dark": Color(0.22, 0.16, 0.11),
		"needle_dark": Color(0.07, 0.17, 0.08), "needle_light": Color(0.21, 0.35, 0.15),
		"birch_bark": Color(0.86, 0.85, 0.80), "birch_dark": Color(0.14, 0.13, 0.12),
		"leaf_a": Color(0.38, 0.54, 0.16), "leaf_b": Color(0.24, 0.40, 0.11),
		"bush": Color(0.17, 0.30, 0.10),
		"rock": Color(0.46, 0.46, 0.44), "moss": Color(0.28, 0.38, 0.12),
		"ground_a": Color(0.28, 0.36, 0.13), "ground_b": Color(0.44, 0.47, 0.18),
		"path": Color(0.42, 0.34, 0.24), "litter": Color(0.30, 0.23, 0.13),
		"snow": Color(0.92, 0.94, 0.98),
		"grass": Color(0.42, 0.55, 0.20), "grass_dry": Color(0.62, 0.58, 0.30),
		"fern": Color(0.28, 0.48, 0.14), "twig": Color(0.35, 0.27, 0.19),
		"moss_ground": Color(0.36, 0.56, 0.13), "needle_litter": Color(0.45, 0.32, 0.20), "moss_amount": 0.75,
		"sky_top": Color(0.30, 0.50, 0.82), "sky_horizon": Color(0.74, 0.80, 0.85),
		"fog": Color(0.78, 0.82, 0.84), "sun": Color(1.0, 0.92, 0.78),
		"sun_energy": 2.0, "ambient": 1.1,
	}
	if season == "autumn":
		p["leaf_a"] = Color(0.90, 0.66, 0.12)
		p["leaf_b"] = Color(0.80, 0.36, 0.07)
		p["bush"] = Color(0.50, 0.30, 0.09)
		p["ground_a"] = Color(0.34, 0.27, 0.12)
		p["ground_b"] = Color(0.46, 0.34, 0.13)
		p["litter"] = Color(0.50, 0.30, 0.10)
		p["fog"] = Color(0.76, 0.72, 0.64)
		p["sun"] = Color(1.0, 0.82, 0.58)
		p["sky_horizon"] = Color(0.86, 0.78, 0.64)
		p["grass"] = Color(0.60, 0.55, 0.26)
		p["grass_dry"] = Color(0.74, 0.62, 0.32)
		p["fern"] = Color(0.70, 0.40, 0.12)
		p["moss_ground"] = Color(0.32, 0.38, 0.12)
		p["needle_litter"] = Color(0.56, 0.32, 0.12)
	elif season == "winter":
		p["ground_a"] = Color(0.84, 0.87, 0.93)
		p["ground_b"] = Color(0.93, 0.95, 0.98)
		p["path"] = Color(0.70, 0.71, 0.74)
		p["litter"] = Color(0.78, 0.80, 0.86)
		p["bush"] = Color(0.33, 0.26, 0.19)
		p["moss"] = p["snow"]
		p["fog"] = Color(0.86, 0.86, 0.88)
		p["sky_top"] = Color(0.42, 0.58, 0.82)
		p["sky_horizon"] = Color(0.88, 0.88, 0.90)
		p["sun"] = Color(1.0, 0.86, 0.70)
		p["sun_energy"] = 2.2
		p["ambient"] = 0.7
		p["grass"] = Color(0.72, 0.68, 0.52)
		p["grass_dry"] = Color(0.82, 0.78, 0.64)
		p["needle_litter"] = Color(0.85, 0.87, 0.92)
		p["moss_amount"] = 0.0
	return p


static func lin(c: Color, a: float) -> Color:
	var l := c.srgb_to_linear()
	l.a = a
	return l


static func _v(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, mask: float) -> void:
	st.set_normal(n)
	st.set_color(lin(c, mask))
	st.add_vertex(p)


## Rör längs en polylinje. cols[ring][sida] i sRGB.
static func _tube(st: SurfaceTool, pts: Array, radii: Array, sides: int, cols: Array, mask: float) -> void:
	var count := pts.size()
	var rings: Array = []
	var normals: Array = []
	var u := Vector3.ZERO
	for k in count:
		var d: Vector3
		if k == 0:
			d = (pts[1] as Vector3) - (pts[0] as Vector3)
		elif k == count - 1:
			d = (pts[k] as Vector3) - (pts[k - 1] as Vector3)
		else:
			d = (pts[k + 1] as Vector3) - (pts[k - 1] as Vector3)
		d = d.normalized()
		if k == 0:
			var ref := Vector3.RIGHT if absf(d.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
			u = (ref - d * ref.dot(d)).normalized()
		else:
			u = (u - d * u.dot(d)).normalized()
		var v := u.cross(d)
		var ring: Array = []
		var nr: Array = []
		var rad: float = radii[k]
		for j in sides:
			var a := TAU * float(j) / float(sides)
			var n := u * cos(a) + v * sin(a)
			ring.append((pts[k] as Vector3) + n * rad)
			nr.append(n)
		rings.append(ring)
		normals.append(nr)
	for k in count - 1:
		_strip(st, rings[k], normals[k], cols[k], rings[k + 1], normals[k + 1], cols[k + 1], mask)


## Band mellan två ringar (A = "nedre", B = "övre"), framsidan utåt.
static func _strip(st: SurfaceTool, ra: Array, na: Array, ca: Array, rb: Array, nb: Array, cb: Array, mask: float) -> void:
	var sides := ra.size()
	for j in sides:
		var j2 := (j + 1) % sides
		_v(st, ra[j], na[j], ca[j], mask)
		_v(st, ra[j2], na[j2], ca[j2], mask)
		_v(st, rb[j2], nb[j2], cb[j2], mask)
		_v(st, ra[j], na[j], ca[j], mask)
		_v(st, rb[j2], nb[j2], cb[j2], mask)
		_v(st, rb[j], nb[j], cb[j], mask)


## Topp-fan: ring -> pol ovanför.
static func _cap_top(st: SurfaceTool, ra: Array, na: Array, ca: Array, pole: Vector3, pn: Vector3, pc: Color, mask: float) -> void:
	var sides := ra.size()
	for j in sides:
		var j2 := (j + 1) % sides
		_v(st, ra[j], na[j], ca[j], mask)
		_v(st, ra[j2], na[j2], ca[j2], mask)
		_v(st, pole, pn, pc, mask)


## Botten-fan: pol nedanför -> ring.
static func _cap_bottom(st: SurfaceTool, pole: Vector3, pn: Vector3, pc: Color, rb: Array, nb: Array, cb: Array, mask: float) -> void:
	var sides := rb.size()
	for j in sides:
		var j2 := (j + 1) % sides
		_v(st, pole, pn, pc, mask)
		_v(st, rb[j2], nb[j2], cb[j2], mask)
		_v(st, rb[j], nb[j], cb[j], mask)


## Knölig klump (lövklump, sten, buske). color_fn(normal) -> sRGB-färg.
static func _blob(st: SurfaceTool, c: Vector3, radius: float, squash: float, r: Rnd, color_fn: Callable, mask: float) -> void:
	var lat := 4
	var seg := 7
	var rings: Array = []
	var norms: Array = []
	var cols: Array = []
	for i in lat:
		var phi := PI * (float(i + 1) / float(lat + 1)) - PI / 2.0
		var ring: Array = []
		var nr: Array = []
		var cr: Array = []
		for j in seg:
			var a := TAU * float(j) / float(seg) + float(i) * 0.4
			var dir := Vector3(cos(phi) * cos(a), sin(phi), cos(phi) * sin(a))
			var rr := radius * r.rng(0.78, 1.12)
			ring.append(c + Vector3(dir.x * rr, dir.y * rr * squash, dir.z * rr))
			nr.append(dir)
			cr.append(color_fn.call(dir))
		rings.append(ring)
		norms.append(nr)
		cols.append(cr)
	var bot := c + Vector3(0, -radius * squash * 0.9, 0)
	var top := c + Vector3(0, radius * squash * r.rng(0.9, 1.1), 0)
	_cap_bottom(st, bot, Vector3.DOWN, color_fn.call(Vector3.DOWN), rings[0], norms[0], cols[0], mask)
	for i in lat - 1:
		_strip(st, rings[i], norms[i], cols[i], rings[i + 1], norms[i + 1], cols[i + 1], mask)
	_cap_top(st, rings[lat - 1], norms[lat - 1], cols[lat - 1], top, Vector3.UP, color_fn.call(Vector3.UP), mask)


static func _finish(wood: SurfaceTool, wood_n: int, leaf: SurfaceTool, leaf_n: int, cards: SurfaceTool = null, card_n: int = 0) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if wood_n > 0:
		wood.commit(mesh)
	if leaf_n > 0:
		leaf.commit(mesh)
	if cards != null and card_n > 0:
		cards.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "cards")
	return mesh


## Ett bladkort: fyrhörning runt p med halvaxlar hx (u) och hy (v, v=0 i yttre änden).
static func _card(st: SurfaceTool, p: Vector3, hx: Vector3, hy: Vector3, n: Vector3, c: Color, mask: float) -> void:
	var col := lin(c, mask)
	var q := [[p - hx - hy, Vector2(0, 1)], [p + hx - hy, Vector2(1, 1)], [p + hx + hy, Vector2(1, 0)],
		[p - hx - hy, Vector2(0, 1)], [p + hx + hy, Vector2(1, 0)], [p - hx + hy, Vector2(0, 0)]]
	for e in q:
		st.set_normal(n)
		st.set_color(col)
		st.set_uv(e[1])
		st.add_vertex(e[0])


# ---------- bladkortens texturer (ritas i kod, inga filer) ----------

static func card_texture(kind: String) -> ImageTexture:
	var N := 128
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.8, 0.8, 0.0))
	var r := Rnd.new(0x5EED01 if kind == "birch" else 0x5EED02)
	if kind == "grass":
		for i in 30:
			var bx := r.rng(12.0, 116.0)
			var tipx := bx + r.rng(-24.0, 24.0)
			var top := r.rng(6.0, 60.0)
			var sh := r.rng(0.7, 1.0)
			var prev := Vector2(bx, 127)
			for k in range(1, 13):
				var t := float(k) / 12.0
				var p := Vector2(lerpf(bx, tipx, t * t), lerpf(127.0, top, t))
				var k2 := sh * (0.55 + 0.45 * t)
				_tex_line(img, prev, p, lerpf(2.2, 0.6, t), Color(k2, k2, k2))
				prev = p
	elif kind == "fern":
		var y := 121.0
		while y > 8.0:
			var t := (127.0 - y) / 121.0
			var L := 52.0 * pow(1.0 - t, 0.7) * minf(1.0, 0.45 + t * 3.0)
			for sgn in [-1.0, 1.0]:
				var d := Vector2(sgn * 0.88, -0.48).normalized()
				_tex_leaf(img, Vector2(64, y) + d * L * 0.5, d.angle(), L, L * 0.3, r.rng(0.75, 1.0))
			y -= 5.5
		_tex_line(img, Vector2(64, 127), Vector2(64, 6), 1.3, Color(0.7, 0.7, 0.6))
	elif kind == "birch":
		_tex_line(img, Vector2(64, 127), Vector2(62, 24), 1.4, Color(0.55, 0.45, 0.35))
		for i in 17:
			var c := Vector2(r.rng(24.0, 104.0), r.rng(14.0, 108.0))
			var L := r.rng(15.0, 23.0)
			_tex_leaf(img, c, r.rng(0.0, TAU), L, L * 0.62, r.rng(0.72, 1.0))
	else:
		var stems: Array = [[Vector2(64, 126), Vector2(64, 4), 1.8]]
		for k in 5:
			var y0 := 104.0 - k * 20.0
			var sgn := 1.0 if k % 2 == 0 else -1.0
			var L := 40.0 - k * 5.0
			stems.append([Vector2(64, y0), Vector2(64 + sgn * L, y0 - L * 0.75), 1.2])
			stems.append([Vector2(64, y0 - 9), Vector2(64 - sgn * L * 0.8, y0 - 9 - L * 0.6), 1.1])
		for st in stems:
			var a: Vector2 = st[0]
			var b: Vector2 = st[1]
			var d := (b - a).normalized()
			var count := int(a.distance_to(b) / 3.0)
			for i in count:
				var p := a.lerp(b, float(i) / float(count))
				for sgn in [-1.0, 1.0]:
					var nd := d.rotated(sgn * r.rng(0.8, 1.1))
					var nl := r.rng(7.0, 11.0)
					var sh := r.rng(0.7, 1.0)
					_tex_line(img, p, p + nd * nl, 0.9, Color(sh, sh, sh))
			_tex_line(img, a, b, st[2], Color(0.72, 0.66, 0.55))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _tex_line(img: Image, a: Vector2, b: Vector2, w: float, c: Color) -> void:
	var steps := int(a.distance_to(b)) + 1
	var N := img.get_width()
	for i in steps + 1:
		var p := a.lerp(b, float(i) / float(steps))
		for dx in range(int(floor(-w)), int(ceil(w)) + 1):
			for dy in range(int(floor(-w)), int(ceil(w)) + 1):
				if dx * dx + dy * dy > w * w + 0.5:
					continue
				var x := int(p.x) + dx
				var y := int(p.y) + dy
				if x >= 0 and y >= 0 and x < N and y < N:
					img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))


static func _tex_leaf(img: Image, c: Vector2, ang: float, L: float, W: float, shade: float) -> void:
	var N := img.get_width()
	var dir := Vector2(cos(ang), sin(ang))
	var perp := Vector2(-dir.y, dir.x)
	var ext := int(L * 0.5) + 1
	for x in range(maxi(int(c.x) - ext, 0), mini(int(c.x) + ext + 1, N)):
		for y in range(maxi(int(c.y) - ext, 0), mini(int(c.y) + ext + 1, N)):
			var d := Vector2(x, y) - c
			var u := d.dot(dir) / (L * 0.5)
			var v := d.dot(perp) / (W * 0.5)
			if absf(u) > 1.0:
				continue
			var half := sqrt(maxf(0.0, 1.0 - u * u)) * (1.0 - 0.35 * maxf(u, 0.0))
			if absf(v) > half:
				continue
			var k := shade * (0.82 + 0.18 * (1.0 - absf(v)))
			if absf(v) < 0.08:
				k *= 0.8
			img.set_pixel(x, y, Color(k, k, k, 1.0))


# ---------- arter ----------

static func spruce(seed_value: int, pal: Dictionary, season: String) -> ArrayMesh:
	var r := Rnd.new(seed_value)
	var winter := season == "winter"
	var H := r.rng(14.0, 20.0)
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cards := SurfaceTool.new()
	cards.begin(Mesh.PRIMITIVE_TRIANGLES)
	var card_n := 0

	var base_r := H * 0.016
	var bark: Color = pal["bark"]
	var bark_dark: Color = pal["bark_dark"]
	var tcols: Array = []
	for k in 3:
		var ring: Array = []
		for j in 7:
			ring.append(bark.lerp(bark_dark, r.f()))
		tcols.append(ring)
	_tube(wood, [Vector3.ZERO, Vector3(0, H * 0.3, 0), Vector3(0, H * 0.95, 0)], [base_r, base_r * 0.7, 0.03], 7, tcols, 0.0)

	var n := int(r.rng(17.0, 23.0))
	var R0 := H * r.rng(0.14, 0.17)
	var rot0 := r.rng(0.0, TAU)
	var nd: Color = pal["needle_dark"]
	var nl: Color = pal["needle_light"]
	var snow: Color = pal["snow"]
	var m := 11
	for i in n:
		var t := float(i) / float(n - 1)
		var y := lerpf(H * 0.16, H * 0.97, t)
		var R := R0 * pow(1.0 - t, 0.9) * r.rng(0.85, 1.1) + 0.3
		var droop := R * r.rng(0.7, 0.9)
		var shade := lerpf(0.72, 1.08, t) * r.rng(0.88, 1.08)
		var c_in := nd * shade
		var c_mid := nd.lerp(nl, 0.5) * shade
		var c_rim := nl * shade
		if winter:
			# snö ligger ovanpå grenvåningen, kanten och riset under förblir mörkgröna
			c_in = snow
			c_mid = snow.darkened(0.05)
			c_rim = c_rim.lerp(snow, 0.12)
		var rim: Array = []
		var rim_n: Array = []
		var rim_c: Array = []
		var mid: Array = []
		var mid_n: Array = []
		var mid_c: Array = []
		var off := rot0 + float(i) * 2.4
		for j in m:
			var a := off + TAU * float(j) / float(m) + r.rng(-0.12, 0.12)
			var rr := R * 0.78 * (1.0 if j % 2 == 0 else 0.82) * r.rng(0.8, 1.15)
			var dir := Vector3(cos(a), 0.0, sin(a))
			var nrm := (dir * 0.75 + Vector3.UP * 0.65).normalized()
			mid.append(dir * rr * 0.5 + Vector3(0, y - droop * 0.3, 0))
			mid_n.append(nrm)
			mid_c.append(c_mid)
			rim.append(dir * rr + Vector3(0, y - droop * r.rng(0.85, 1.15), 0))
			rim_n.append(nrm)
			rim_c.append(c_rim)
		_strip(leaf, rim, rim_n, rim_c, mid, mid_n, mid_c, 1.0)
		_cap_top(leaf, mid, mid_n, mid_c, Vector3(0, y + 0.25, 0), Vector3.UP, c_in, 1.0)
		# barrkort längs grenarna, hänger med kjolens lutning
		var nc := int(clampf(R * 5.0, 4.0, 14.0))
		for q in nc:
			var a := off + TAU * (float(q) + 0.5) / float(nc) + r.rng(-0.3, 0.3)
			var dir := Vector3(cos(a), 0.0, sin(a))
			var reach := R * r.rng(0.95, 1.3)
			var side := Vector3(-dir.z, 0.0, dir.x)
			for k in 3:
				var len := clampf(reach * 0.5, 0.7, 1.8)
				var md := reach * (0.36 + 0.31 * float(k))
				var p := dir * md + Vector3(0, y - droop * (md / R) * 0.9 + 0.08, 0)
				var along := (dir - Vector3.UP * (droop / R) * 0.7).normalized()
				var sd := side.rotated(along, r.rng(-0.45, 0.45))
				var cc := nd.lerp(nl, 0.5).lerp(nl, r.rng(0.4, 1.0)) * shade * r.rng(1.0, 1.25)
				if winter and r.f() < 0.3:
					cc = cc.lerp(snow, 0.65)
				_card(cards, p, sd * len * 0.42, along * len * 0.5, (dir * 0.6 + Vector3.UP * 0.8).normalized(), cc, 1.0)
				card_n += 1
	return _finish(wood, 1, leaf, 1, cards, card_n)


static func _along(pts: Array, t: float) -> Vector3:
	var f := t * float(pts.size() - 1)
	var i := clampi(int(floor(f)), 0, pts.size() - 2)
	return (pts[i] as Vector3).lerp(pts[i + 1], f - float(i))


static func birch(seed_value: int, pal: Dictionary, season: String) -> ArrayMesh:
	var r := Rnd.new(seed_value)
	var H := r.rng(11.0, 16.0)
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cards := SurfaceTool.new()
	cards.begin(Mesh.PRIMITIVE_TRIANGLES)
	var card_n := 0
	var bb: Color = pal["birch_bark"]
	var bd: Color = pal["birch_dark"]

	var lean := Vector3(r.rng(-0.5, 0.5), 0, r.rng(-0.5, 0.5))
	var ph := r.rng(0.0, 6.0)
	var segs := 7
	var pts: Array = []
	var radii: Array = []
	var cols: Array = []
	var base_r := H * 0.013 + 0.06
	for k in segs + 1:
		var t := float(k) / float(segs)
		pts.append(Vector3(0, t * H * 0.9, 0) + lean * t * t + Vector3(sin(t * 5.0 + ph) * 0.08, 0, cos(t * 4.0 + ph) * 0.08))
		radii.append(base_r * (1.0 - 0.75 * t) + 0.02)
		var ring: Array = []
		for j in 6:
			ring.append(bd if (r.f() < 0.22 or t < 0.1) else bb.darkened(r.rng(0.0, 0.08)))
		cols.append(ring)
	_tube(wood, pts, radii, 6, cols, 0.0)

	var tips: Array = []
	var nb := int(r.rng(6.0, 10.0))
	for b in nb:
		var t := r.rng(0.42, 0.88)
		var start := _along(pts, t)
		var a := r.rng(0.0, TAU)
		var dir := Vector3(cos(a), r.rng(0.5, 1.0), sin(a)).normalized()
		var L := H * r.rng(0.16, 0.26) * (1.1 - t * 0.5)
		var mid := start + dir * L * 0.5 + Vector3(0, L * 0.08, 0)
		var end := start + dir * L + Vector3(0, -L * 0.05, 0)
		var bc: Array = []
		for k in 3:
			bc.append([bb.darkened(0.15), bb.darkened(0.25), bb.darkened(0.15), bb.darkened(0.3)])
		_tube(wood, [start, mid, end], [0.07, 0.045, 0.02], 4, bc, 0.0)
		tips.append(end)
		tips.append(mid)
	tips.append((pts[pts.size() - 1] as Vector3) + Vector3(0, 0.6, 0))

	var leaf_n := 0
	if season != "winter":
		var la: Color = pal["leaf_a"]
		var lb: Color = pal["leaf_b"]
		for tip in tips:
			var base := la.lerp(lb, r.f())
			var cf := func(n: Vector3) -> Color:
				return base.darkened(0.25).lerp(base.lightened(0.12), clampf(n.y * 0.5 + 0.5, 0.0, 1.0))
			var off := Vector3(r.rng(-0.4, 0.4), r.rng(-0.2, 0.4), r.rng(-0.4, 0.4))
			var ctr := (tip as Vector3) + off
			var rad := r.rng(1.2, 1.9)
			var cf_in := func(n: Vector3) -> Color:
				return base.darkened(0.45)
			_blob(leaf, ctr, rad * 0.55, 0.8, r, cf_in, 1.0)
			leaf_n += 1
			for q in 20:
				var d := Vector3(r.rng(-1.0, 1.0), r.rng(-0.6, 1.0), r.rng(-1.0, 1.0)).normalized()
				var p := ctr + d * rad * r.rng(0.35, 1.0) * Vector3(1.0, 0.8, 1.0)
				var cn := (d + Vector3(r.rng(-0.5, 0.5), r.rng(-0.5, 0.5), r.rng(-0.5, 0.5))).normalized()
				var ref := Vector3.UP if absf(cn.y) < 0.9 else Vector3.RIGHT
				var tx := cn.cross(ref).normalized().rotated(cn, r.rng(0.0, TAU))
				var ty := cn.cross(tx)
				var sz := r.rng(0.55, 0.8)
				var cc := base.darkened(0.2).lerp(base.lightened(0.1), clampf(d.y * 0.5 + 0.5, 0.0, 1.0))
				_card(cards, p, tx * sz, ty * sz, (d * 0.7 + Vector3.UP * 0.3).normalized(), cc, 1.0)
				card_n += 1
	return _finish(wood, 1, leaf, leaf_n, cards, card_n)


static func rock(seed_value: int, pal: Dictionary) -> ArrayMesh:
	var r := Rnd.new(seed_value)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rc: Color = pal["rock"]
	var moss: Color = pal["moss"]
	var tint := r.rng(-0.06, 0.06)
	var cf := func(n: Vector3) -> Color:
		return rc.lightened(tint).lerp(moss, smoothstep(0.45, 0.85, n.y))
	_blob(st, Vector3(0, 0.25, 0), 1.0, 0.65, r, cf, 0.0)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh


static func bush(seed_value: int, pal: Dictionary, season: String) -> ArrayMesh:
	var r := Rnd.new(seed_value)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bc: Color = pal["bush"]
	var snow: Color = pal["snow"]
	var winter := season == "winter"
	var count := int(r.rng(2.0, 4.0))
	for i in count:
		var base := bc.lightened(r.rng(-0.05, 0.12))
		var cf := func(n: Vector3) -> Color:
			var c := base.darkened(0.3).lerp(base, clampf(n.y * 0.5 + 0.5, 0.0, 1.0))
			return c.lerp(snow, smoothstep(0.5, 0.9, n.y)) if winter else c
		var p := Vector3(r.rng(-0.5, 0.5), r.rng(0.3, 0.6), r.rng(-0.5, 0.5))
		_blob(st, p, r.rng(0.4, 0.8), 0.8, r, cf, 1.0)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh



# ---------- markvegetation ----------

## Kort mellan kant a (v = v0) och kant b (v = v1).
static func _card_quad(st: SurfaceTool, a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3, v0: float, v1: float, n: Vector3, c: Color, mask: float) -> void:
	var col := lin(c, mask)
	var q := [[a0, Vector2(0, v0)], [a1, Vector2(1, v0)], [b1, Vector2(1, v1)],
		[a0, Vector2(0, v0)], [b1, Vector2(1, v1)], [b0, Vector2(0, v1)]]
	for e in q:
		st.set_normal(n)
		st.set_color(col)
		st.set_uv(e[1])
		st.add_vertex(e[0])


static func _cards_mesh(st: SurfaceTool) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	mesh.surface_set_name(0, "cards")
	return mesh


static func grass(seed_value: int, pal: Dictionary) -> ArrayMesh:
	var r := Rnd.new(seed_value)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gc: Color = pal["grass"]
	var gd: Color = pal["grass_dry"]
	var H := r.rng(0.35, 0.6)
	var W := r.rng(0.45, 0.7)
	for i in 3:
		var a := PI * float(i) / 3.0 + r.rng(-0.2, 0.2)
		var side := Vector3(cos(a), 0, sin(a)) * W * 0.5
		var lean := Vector3(-side.z, 0, side.x).normalized() * r.rng(-0.12, 0.12) + Vector3(0, H, 0)
		var c := gc.lerp(gd, r.f() * 0.5)
		_card_quad(st, -side, side, -side * 1.25 + lean, side * 1.25 + lean, 1.0, 0.0, Vector3.UP, c, 1.0)
	return _cards_mesh(st)


static func fern(seed_value: int, pal: Dictionary) -> ArrayMesh:
	var r := Rnd.new(seed_value)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fc: Color = pal["fern"]
	var fronds := int(r.rng(7.0, 11.0))
	for i in fronds:
		var a := TAU * float(i) / float(fronds) + r.rng(-0.25, 0.25)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var L := r.rng(0.6, 1.0)
		var rise := r.rng(0.35, 0.65)
		var p0 := dir * 0.05
		var p1 := dir * L * 0.5 + Vector3.UP * L * rise
		var p2 := dir * L + Vector3.UP * L * rise * 0.5
		var hw := L * 0.2
		var n := (Vector3.UP * 0.85 + dir * 0.3).normalized()
		var c := fc.lightened(r.rng(-0.08, 0.1))
		_card_quad(st, p0 - side * hw, p0 + side * hw, p1 - side * hw, p1 + side * hw, 1.0, 0.5, n, c, 1.0)
		_card_quad(st, p1 - side * hw, p1 + side * hw, p2 - side * hw * 0.8, p2 + side * hw * 0.8, 0.5, 0.0, n, c, 1.0)
	return _cards_mesh(st)


static func twig(seed_value: int, pal: Dictionary) -> ArrayMesh:
	var r := Rnd.new(seed_value)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tc: Color = pal["twig"]
	for i in int(r.rng(1.0, 3.5)):
		var a := r.rng(0.0, TAU)
		var d := Vector3(cos(a), 0, sin(a))
		var L := r.rng(0.5, 1.3)
		var s := d * -L * 0.5 + Vector3(0, 0.04, 0)
		var e := d * L * 0.5 + Vector3(0, 0.03, 0)
		var m := s.lerp(e, 0.5) + Vector3(-d.z, 0.02, d.x) * r.rng(-0.08, 0.08)
		var c := tc.lightened(r.rng(-0.1, 0.15))
		var cols := [[c, c, c, c], [c, c, c, c], [c, c, c, c]]
		_tube(st, [s, m, e], [0.025, 0.018, 0.008], 4, cols, 0.0)
		var bd := d.rotated(Vector3.UP, r.rng(0.5, 0.9) * (1.0 if r.f() < 0.5 else -1.0))
		var bs := m
		_tube(st, [bs, bs + bd * L * 0.15 + Vector3(0, 0.01, 0), bs + bd * L * 0.3], [0.012, 0.009, 0.005], 4, cols, 0.0)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh
