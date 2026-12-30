extends RefCounted
## Butikshylla (gondol) i en livsmedelsbutik eller ett lager (lokalt: -z mot väggen, +z ut i gången, origo på golvet
## mitt under hyllan). Lackerade stolpar med hålrader, perforerad rygg, fem hyllplan med prislister, varor i rader:
## kartonger (flingor, kex, tvättmedel) i olika färger, burkar, flaskor. Varje vara är en egen del: skjuts hyllan
## flyger de av en och en. Variant 0: torrvaror, 1: burkar och flaskor, 2: plundrad (glest, varor på golvet framför).
## params.double: dubbelsidig (varor åt båda hållen, ryggen i mitten).
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Rng = preload("res://engine/core/rng.gd")

const HW := 0.62
const D := 0.25
const H := 1.85
const LEVELS := [0.12, 0.5, 0.88, 1.26, 1.62]
## varornas färger (kartongernas tryck), en yta per färg
## förpackningarnas färger: dova, blekta av ljus och damm (inte leksaksfärger), plus vanlig kartong
const GOODS := [[0.46, 0.2, 0.16], [0.66, 0.56, 0.32], [0.24, 0.31, 0.42], [0.3, 0.38, 0.27], [0.74, 0.71, 0.64], [0.5, 0.4, 0.28]]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 2)
	var dbl := bool(p.get("double", false))
	var cond := snappedf(clampf(float(p.get("condition", 0.7)), 0.0, 1.0), 0.1)
	var seed_v := absi(hash(String(e.get("id", "")))) % 4
	return Prop.instance_aged(e, style, "store_shelf:%d:%s:%.1f:%d" % [v, dbl, cond, seed_v],
		func() -> ArrayMesh: return _build(v, dbl, cond, seed_v, style))


static func _build(v: int, dbl: bool, cond: float, seed_v: int, style: Object) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(7717 + v * 31 + seed_v * 977 + (5 if dbl else 0))
	var frame := Geo.begin()
	var back := Geo.begin()
	var label := Geo.begin()
	var goods: Array = []
	for _k in GOODS.size():
		goods.append(Geo.begin())
	var cans := Geo.begin()
	var bottles := Geo.begin()
	var W := Color.WHITE
	var z0 := -D if not dbl else -2.0 * D
	var z1 := D
	var zc := (z0 + z1) * 0.5
	var bz := z0 + 0.02 if not dbl else zc
	# stolpar (fyra, med en mörk hålrad framtill), fötter som sticker ut, rygg (perforerad skiva)
	for sx in [-1.0, 1.0]:
		Geo.box(frame, Vector3(sx * (HW - 0.02), H * 0.5, bz), Vector3(0.02, H * 0.5, 0.025), W)
		Geo.box(frame, Vector3(sx * (HW - 0.02), 0.04, zc), Vector3(0.02, 0.04, (z1 - z0) * 0.5), W)
	Geo.box(back, Vector3(0, (H + 0.1) * 0.5, bz), Vector3(HW - 0.04, (H - 0.1) * 0.5, 0.006), W)
	# hyllplanen och prislisterna; åt båda hållen om dubbel
	var sides := [1.0, -1.0] if dbl else [1.0]
	for sd: float in sides:
		var fz0 := bz + sd * 0.01
		var fz1 := z1 if sd > 0.0 else z0
		var mz := (fz0 + fz1) * 0.5
		var hd := absf(fz1 - fz0) * 0.5
		for li in LEVELS.size():
			var y: float = LEVELS[li]
			var depth := hd * (1.0 if li < 2 else 0.85)
			var cz := fz0 + sd * depth
			Geo.box(frame, Vector3(0, y, cz), Vector3(HW - 0.04, 0.012, depth), W)
			Geo.box(label, Vector3(0, y - 0.005, fz0 + sd * (2.0 * depth + 0.004)), Vector3(HW - 0.04, 0.022, 0.004), W)
			# varorna: en rad (eller två) av kartonger, burkar eller flaskor, med luckor; plundrad = glest
			var room: float = (float(LEVELS[li + 1]) if li + 1 < LEVELS.size() else H + 0.1) - y - 0.04
			var x := -HW + 0.06
			var keep := 0.95 if v != 2 else 0.3
			# varorna står i fack: samma vara (färg, storlek) några gånger i rad, sedan nästa
			var run := 0
			var kind := 0
			var col := 0
			var w := 0.08
			var hh := 0.25
			var dd := 0.16
			while x < HW - 0.08:
				if run <= 0:
					run = _ri(rs, 3, 7)
					kind = _ri(rs, 0, 2) if v == 1 else (0 if rs.f() < 0.85 else 1)
					col = _ri(rs, 0, GOODS.size() - 1)
					w = rs.rng(0.06, 0.11) if kind == 0 else (0.085 if kind == 1 else 0.09)
					hh = minf(room - 0.02, rs.rng(0.16, 0.32))
					dd = minf(depth * 1.7, rs.rng(0.14, 0.22))
				run -= 1
				if kind == 0:
					if rs.f() < keep:
						var tip := rs.f() < (0.05 if v != 2 else 0.35)
						var b := Basis(Vector3.UP, rs.rng(-0.04, 0.04))
						var c := Vector3(x + w * 0.5, y + 0.012 + hh * 0.5, fz0 + sd * (dd * 0.5 + 0.02 + rs.rng(0.0, 0.015)))
						if tip:
							b = b * Basis(Vector3.RIGHT, -sd * PI * 0.5)
							c.y = y + 0.012 + dd * 0.5
							c.z = fz0 + sd * (hh * 0.5 + 0.02)
						Geo.box(goods[col], c, Vector3(w * 0.5 - 0.003, hh * 0.5, dd * 0.5), W, b)
				elif kind == 1:
					for row in 2:
						if rs.f() < keep:
							var cz2 := fz0 + sd * (0.06 + row * 0.1)
							Geo.cylinder(cans, Vector3(x + 0.04, y + 0.012, cz2), Vector3(x + 0.04, y + 0.13, cz2), 0.036, 8, W)
							Geo.cylinder(goods[col], Vector3(x + 0.04, y + 0.04, cz2), Vector3(x + 0.04, y + 0.1, cz2), 0.0365, 8, W)
				else:
					if rs.f() < keep:
						var cz3 := fz0 + sd * 0.08
						var bh := minf(room - 0.04, 0.3)
						Geo.cylinder(bottles, Vector3(x + 0.045, y + 0.012, cz3), Vector3(x + 0.045, y + bh * 0.7, cz3), 0.035, 8, W)
						Geo.cylinder(bottles, Vector3(x + 0.045, y + bh * 0.7, cz3), Vector3(x + 0.045, y + bh, cz3), 0.013, 6, W)
						Geo.cylinder(goods[col], Vector3(x + 0.045, y + bh * 0.3, cz3), Vector3(x + 0.045, y + bh * 0.5, cz3), 0.0355, 8, W)
				x += w + rs.rng(0.003, 0.008)
		# plundrad: kartonger och burkar på golvet framför hyllan
		if v == 2:
			for k in 7:
				var gc := Vector3(rs.rng(-HW, HW), 0.0, fz1 + sd * rs.rng(0.08, 0.6))
				var gh := rs.rng(0.05, 0.08)
				Geo.box(goods[k % GOODS.size()], gc + Vector3(0, gh, 0), Vector3(rs.rng(0.05, 0.09), gh, rs.rng(0.07, 0.12)), W,
					Basis(Vector3.UP, rs.rng(0.0, 3.1)))
			for k in 3:
				var cc := Vector3(rs.rng(-HW, HW), 0.036, fz1 + sd * rs.rng(0.1, 0.7))
				var dirv := Vector3(cos(k * 2.1), 0.0, sin(k * 2.1)) * 0.06
				Geo.cylinder(cans, cc - dirv, cc + dirv, 0.036, 8, W)
	var mesh := ArrayMesh.new()
	Geo.commit(frame, mesh, Wear.material(style, "paint", [0.78, 0.78, 0.75], cond, Vector3(0, 0, z1)), "metal_frame")
	Geo.commit(back, mesh, Wear.material(style, "paint", [0.7, 0.7, 0.67], cond), "metal_back")
	Geo.commit(label, mesh, Wear.material(style, "plastic", [0.66, 0.62, 0.36], cond), "plastic_label")
	for k in GOODS.size():
		Geo.commit(goods[k], mesh, Wear.material(style, "paint", GOODS[k], minf(1.0, cond * 0.6)), "cardboard_%d" % k)
	Geo.commit(cans, mesh, Wear.material(style, "chrome", [0.6, 0.6, 0.58], cond * 0.6), "metal_cans")
	Geo.commit(bottles, mesh, Wear.material(style, "plastic", [0.25, 0.38, 0.22], 0.3), "glass_bottles")
	return mesh


static func _ri(rs: Rng.Stream, a: int, b: int) -> int:
	return mini(a + int(rs.f() * float(b - a + 1)), b)
