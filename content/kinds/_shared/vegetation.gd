extends RefCounted
## Delat för vegetations-kinds: bladkortens texturer (ritas i kod, inga filer).

const Geo = preload("res://engine/presentation/geo.gd")


static func card_texture(kind: String) -> ImageTexture:
	var N := 128
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.8, 0.8, 0.0))
	var r := Geo.stream(0x5EED01 if kind == "birch" else 0x5EED02)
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


