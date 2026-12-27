extends RefCounted
## Gammal stol eller fåtölj från prästgården (lokalt: ryggen mot -z, sitsen vänd mot +z, origo på golvet).
##   0: pinnstol med medaljongrygg: svarvade framben, oval medaljong med pinnar mellan bakstolparna, brun bets.
##   1: matstol i mahogny med vasformad ryggbricka, snidat krön och rosa stoppad sits med mässingsspik.
##   2: röd sammetsfåtölj, knapptuftad rygg och sits, snidat krön, rullade armstöd, frans och hjul.
##   3: blå öronlappsfåtölj med lös sittdyna och smalnande ben (trettiotal).
##   4: rottingfåtölj med lösa dynor.
##   5: högryggad snidad stol med randig sits.
##   6: böjträstol med ringformad slå och randig sits.
## data.wood och data.seat ([r, g, b] sRGB eller "#rrggbb") byter färg på trä och tyg.
## data.seat_fabric väljer randigt, enfärgat eller damast på stolarna 5 och 6.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const F = preload("res://content/kinds/_shared/furn.gd")
const Cane = preload("res://content/kinds/_shared/cane.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 6)
	if v == 4:
		var cushion: Color = F.color_param(p.get("cushion", []), Cane.CUSHION)
		return Prop.instance_aged(e, style, "old_chair:rotting:%s" % str(cushion), func() -> ArrayMesh:
			var surfaces: Dictionary = F.surfaces()
			Cane.frame(surfaces, 0.73, 0.72, 1, cushion)
			return F.commit(surfaces, style, 0.5))
	var wood_default: Color = Color(0.34, 0.14, 0.08)
	var seat_default: Color = Color(0.62, 0.42, 0.42)
	match v:
		0: wood_default = Color(0.36, 0.22, 0.12)
		5:
			wood_default = Color(0.21, 0.105, 0.064)
			seat_default = Color(0.46, 0.23, 0.15)
		6:
			wood_default = Color(0.55, 0.34, 0.17)
			seat_default = Color(0.53, 0.33, 0.23)
	var wood: Color = F.color_param(p.get("wood", []), wood_default)
	var seat: Color = F.color_param(p.get("seat", []), seat_default)
	var fabric: String = "damask" if v == 1 else ""
	if v >= 5 or v == 0:
		fabric = String(p.get("seat_fabric", "striped"))
	var key: String = "old_chair:%d:%s:%s:%s" % [v, str(wood), str(seat), fabric]
	return Prop.instance_aged(e, style, key, func() -> ArrayMesh: return _build(v, style, wood, seat, fabric))


static func _build(v: int, style: Object, wood: Color = Color(0.36, 0.22, 0.12), seat: Color = Color(0.62, 0.42, 0.42), fabric: String = "striped") -> ArrayMesh:
	var S := F.surfaces()
	match v:
		0:
			_spindle_chair(S, wood, fabric == "woven")
		1:
			_dining_chair(S, wood, seat)
		2:
			var velvet := Color(0.56, 0.05, 0.09)
			F.upholstered(S, {"w": 0.74, "d": 0.78, "sh": 0.45, "y0": 0.15, "bh": 1.0, "ah": 0.64, "arm_w": 0.12,
				"back_t": 0.19, "tilt": -0.17, "col": velvet, "wood": Color(0.27, 0.13, 0.07),
				"col_fn": func(q: Vector3) -> Color: return velvet.lightened(0.06 * sin(q.x * 31.0 + q.y * 17.0) * sin(q.z * 23.0 - q.y * 11.0)),
				"tuft_back": {"axis": 2, "nu": 4, "nv": 3, "depth": 0.04, "sigma": 0.03, "button": velvet.darkened(0.25)},
				"tuft_seat": {"axis": 1, "nu": 3, "nv": 2, "depth": 0.012, "sigma": 0.03, "button": velvet.darkened(0.25)},
				"legs": "turned", "castors": true, "show_wood": true, "fringe": true})
		3:
			var blue := Color(0.25, 0.31, 0.45) # sRGB (furn räknar om): dovt mellanblått
			F.upholstered(S, {"w": 0.8, "d": 0.82, "sh": 0.46, "y0": 0.17, "bh": 1.08, "ah": 0.63, "arm_w": 0.13,
				"back_t": 0.2, "tilt": -0.12, "col": blue, "wood": Color(0.3, 0.18, 0.1),
				"col_fn": func(q: Vector3) -> Color: return _damask(q, blue),
				"loose_seat": true, "wing": true, "legs": "taper"})
		5:
			_dining_chair(S, wood, seat, 1.19, fabric)
		6:
			_bentwood_chair(S, wood, seat, fabric)
	return Geo.with_lods(F.commit(S, style, 0.5))


## Diskret mönstrat tyg: små ljusare romber i rader (vävt mönster).
static func _damask(q: Vector3, base: Color) -> Color:
	var a := posmod(int(floor((q.x + 4.0) / 0.018)), 8) - 4
	var b := posmod(int(floor((q.y + q.z + 4.0) / 0.018)), 8) - 4
	var m := absi(a) + absi(b)
	if m == 3:
		return base.lightened(0.07)
	if m == 0:
		return base.darkened(0.06)
	return base


## Pinnstol: svarvade framben, bakstolpar som lutar bakåt, H-slå, sadelformad sits och en oval medaljong med pinnar.
static func _spindle_chair(S: Dictionary, wood: Color, woven: bool) -> void:
	var st: SurfaceTool = S["wood"]
	var sy := 0.45
	var hw := 0.21
	var fz := 0.19
	var bz := -0.17
	# framben
	for sx: float in [-1.0, 1.0]:
		F.turned_leg(st, Vector3(sx * (hw - 0.025), 0, fz - 0.02), sy - 0.035, 0.021, wood, 0.06)
	# bakstolpar: lutar bakåt ovanför sitsen
	var rake := 0.16
	var top_y := 0.98
	var post := func(sx: float, y: float) -> Vector3:
		var t := maxf(y - sy, 0.0)
		return Vector3(sx * (hw - 0.03 - t * 0.03), y, bz - t * tan(rake) + (0.0 if y > sy else (sy - y) * 0.08))
	for sx: float in [-1.0, 1.0]:
		var pts: Array = []
		for k: int in 13:
			pts.append(post.call(sx, top_y * float(k) / 12.0))
		var rr: Array = []
		var cc: Array = []
		for k: int in 13:
			var y := top_y * float(k) / 12.0
			rr.append(0.019 if y < sy else 0.017 - 0.003 * (y - sy))
			var ring: Array = []
			ring.resize(10)
			ring.fill(wood)
			cc.append(ring)
		Geo.tube(st, pts, rr, 10, cc, 1.0)
		# knopp överst
		var tp: Vector3 = post.call(sx, top_y)
		F.lathe(st, tp, tp + Vector3(0, 0.05, -0.008), [Vector2(0, 0.016), Vector2(0.3, 0.02), Vector2(0.55, 0.012), Vector2(0.8, 0.017), Vector2(1, 0.004)], wood, 10)
	# slåar: framslå, sidoslåar och en mellanslå (H)
	var rung := [Vector2(0, 0.009), Vector2(0.15, 0.011), Vector2(0.5, 0.014), Vector2(0.85, 0.011), Vector2(1, 0.009)]
	for sx: float in [-1.0, 1.0]:
		F.lathe(st, Vector3(sx * (hw - 0.027), 0.17, fz - 0.02), Vector3(sx * (hw - 0.03), 0.17, bz + 0.01), rung, wood, 8, false)
	F.lathe(st, Vector3(-hw + 0.03, 0.17, -0.0), Vector3(hw - 0.03, 0.17, -0.0), rung, wood, 8, false)
	F.lathe(st, Vector3(-hw + 0.025, 0.26, fz - 0.02), Vector3(hw - 0.025, 0.26, fz - 0.02), rung, wood, 8, false)
	# sargen under sitsen
	Geo.box(st, Vector3(0, sy - 0.06, fz - 0.02), Vector3(hw - 0.03, 0.03, 0.012), wood)
	for sx: float in [-1.0, 1.0]:
		Geo.box(st, Vector3(sx * (hw - 0.03), sy - 0.06, (fz + bz) * 0.5), Vector3(0.012, 0.03, (fz - bz) * 0.5 - 0.02), wood)
	Geo.box(st, Vector3(0, sy - 0.06, bz + 0.005), Vector3(hw - 0.03, 0.03, 0.012), wood)
	# sitsen: sadlad skiva med rundad framkant
	if woven:
		var woven_width: float = 0.366
		var woven_depth: float = 0.34
		var plane: Callable = func(u: float, v: float) -> Vector3:
			return Vector3(u - woven_width * 0.5, sy - 0.01, v - 0.16)
		Cane.weave(st, Vector2(woven_width, woven_depth), plane, Vector3.UP, Cane.CANE, 0.021, 0.0017)
		for edge: float in [-1.0, 1.0]:
			Geo.box(st, Vector3(edge * 0.195, sy - 0.015, 0.01), Vector3(0.015, 0.015, 0.185), wood)
			Geo.box(st, Vector3(0, sy - 0.015, 0.01 + edge * 0.185), Vector3(0.21, 0.015, 0.015), wood)
	else:
		F.cushion(st, Vector3(0, sy - 0.016, 0.01), Vector3(hw, 0.017, 0.2), 0.012, {"col": wood.lightened(0.05), "sag": 0.008, "dens": 24.0})
	# medaljongen: oval ring mellan stolparna, med pinnar och en undre ryggslå
	var my := 0.73
	var mc: Vector3 = post.call(0.0, my)
	var bb := Basis(Vector3.RIGHT, -rake)
	var ring_pts: Array = []
	var ax := 0.15
	var ay := 0.17
	for k: int in 33:
		var a := TAU * float(k) / 32.0
		ring_pts.append(mc + bb * Vector3(cos(a) * ax, sin(a) * ay, 0))
	F.rod(st, ring_pts, 0.012, wood, 8)
	F.rod(st, [post.call(-1.0, my), mc + bb * Vector3(-ax, 0, 0)], 0.01, wood, 6)
	F.rod(st, [post.call(1.0, my), mc + bb * Vector3(ax, 0, 0)], 0.01, wood, 6)
	for k: int in 5:
		var x := lerpf(-ax * 0.66, ax * 0.66, float(k) / 4.0)
		var yy := ay * sqrt(1.0 - pow(x / ax, 2.0)) - 0.004
		F.lathe(st, mc + bb * Vector3(x, -yy, 0), mc + bb * Vector3(x, yy, 0), [Vector2(0, 0.006), Vector2(0.2, 0.008), Vector2(0.5, 0.0055), Vector2(0.62, 0.009), Vector2(0.8, 0.0065), Vector2(1, 0.006)], wood, 8, false)
	# krön: böjd ryggslå mellan stolparnas toppar, med en snidad mittknopp
	var cy := top_y - 0.05
	var crest: Array = []
	for k: int in 13:
		var t := float(k) / 12.0
		var p0: Vector3 = post.call(lerpf(-1.0, 1.0, t), cy)
		crest.append(p0 + Vector3(0, 0.025 * sin(PI * t), -0.015 * sin(PI * t)))
	for dy: float in [-0.018, 0.0, 0.018]:
		var row: Array = []
		for p: Vector3 in crest:
			row.append(p + Vector3(0, dy, 0))
		F.rod(st, row, 0.012, wood, 8)
	var lc: Vector3 = post.call(0.0, my - ay - 0.04)
	F.rod(st, [post.call(-1.0, my - ay - 0.04), lc + Vector3(0, 0.0, -0.01), post.call(1.0, my - ay - 0.04)], 0.012, wood, 8)


## Böjträ: samma ämne går från bakben till ryggbåge, med en mindre böj inuti.
static func _bentwood_chair(surfaces: Dictionary, wood: Color, seat: Color, fabric: String) -> void:
	var st: SurfaceTool = surfaces["wood"]
	var outer: Array = [Vector3(-0.2, 0.015, -0.22), Vector3(-0.16, 0.24, -0.162)]
	for i: int in range(25):
		var angle: float = PI * float(i) / 24.0
		outer.append(Vector3(-0.167 * cos(angle), 0.44 + 0.49 * sin(angle), -0.154 - 0.085 * sin(angle)))
	outer.append_array([Vector3(0.16, 0.24, -0.162), Vector3(0.2, 0.015, -0.22)])
	F.rod(st, outer, 0.016, wood, 10)
	var inner: Array = []
	for i: int in range(21):
		var angle: float = PI * float(i) / 20.0
		inner.append(Vector3(0.143 * cos(angle), 0.57 + 0.245 * sin(angle), -0.181 - 0.037 * sin(angle)))
	F.rod(st, inner, 0.012, wood.lightened(0.04), 9)
	for side: float in [-1.0, 1.0]:
		F.rod(st, [Vector3(side * 0.18, 0.017, 0.182), Vector3(side * 0.148, 0.22, 0.137),
			Vector3(side * 0.132, 0.42, 0.138)], 0.016, wood, 10)
	for ring: Vector3 in [Vector3(0.207, 0.412, 0.205), Vector3(0.193, 0.183, 0.193)]:
		var points: Array = []
		for i: int in range(41):
			var angle: float = TAU * float(i) / 40.0
			points.append(Vector3(ring.x * cos(angle), ring.y, ring.z * sin(angle)))
		F.rod(st, points, 0.017 if ring.y > 0.3 else 0.011, wood, 10)
	# Sittdynan överlappar träringens innerkant och lämnar den rundade kanten synlig.
	var radius: float = 0.198
	Geo.blob(surfaces["cloth"], Vector3(0, 0.429, 0), radius, 0.18, Geo.stream(0),
		func(dir: Vector3) -> Color: return _seat_textile(dir * radius, seat, fabric), 1.0, 24, 72, 0.0)


static func _seat_textile(q: Vector3, base: Color, fabric: String) -> Color:
	match fabric:
		"striped":
			var stripe: float = absf(fposmod(q.x + 0.035, 0.07) - 0.035)
			return base.lerp(Color(0.78, 0.65, 0.47), 1.0 - smoothstep(0.008, 0.018, stripe))
		"damask":
			return _damask(q, base)
	return base


## Matstol: svarvade framben, svängda bakben, vasformad ryggbricka, snidat krön, rosa stoppad sits med spik.
static func _dining_chair(S: Dictionary, wood: Color, pink: Color, top_y: float = 0.98, fabric: String = "damask") -> void:
	var st: SurfaceTool = S["wood"]
	var sy := 0.47
	var hw := 0.22
	var fz := 0.2
	var bz := -0.18
	for sx: float in [-1.0, 1.0]:
		F.turned_leg(st, Vector3(sx * (hw - 0.025), 0, fz - 0.025), sy - 0.06, 0.022, wood, 0.08)
	# bakben: svängda (sabelben) nedtill, bakåtlutande stolpe upptill
	var post := func(sx: float, y: float) -> Vector3:
		var z := bz
		if y < sy:
			z = bz - 0.06 * pow(1.0 - y / sy, 2.0)
		else:
			z = bz - (y - sy) * 0.18
		return Vector3(sx * (hw - 0.03), y, z)
	for sx: float in [-1.0, 1.0]:
		var pts: Array = []
		var rr: Array = []
		var cc: Array = []
		for k: int in 17:
			var y := top_y * float(k) / 16.0
			pts.append(post.call(sx, y))
			rr.append(0.02 if y < sy else lerpf(0.019, 0.016, (y - sy) / (top_y - sy)))
			var ring: Array = []
			ring.resize(8)
			ring.fill(wood)
			cc.append(ring)
		Geo.tube(st, pts, rr, 8, cc, 1.0)
	# sarg
	Geo.box(st, Vector3(0, sy - 0.07, fz - 0.025), Vector3(hw - 0.03, 0.04, 0.012), wood)
	for sx: float in [-1.0, 1.0]:
		Geo.box(st, Vector3(sx * (hw - 0.035), sy - 0.07, (fz + bz) * 0.5), Vector3(0.012, 0.04, (fz - bz) * 0.5 - 0.02), wood)
	Geo.box(st, Vector3(0, sy - 0.07, bz), Vector3(hw - 0.03, 0.04, 0.012), wood)
	# stoppad sits med kantband och mässingsspik
	F.cushion(S["cloth"], Vector3(0, sy - 0.005, 0.0), Vector3(hw + 0.005, 0.035, (fz - bz) * 0.5 + 0.01), 0.022,
		{"col": pink, "puff": 0.02, "puff_z": 0.008, "puff_pow": 3.0, "dens3": Vector3(115, 30, 30) if fabric == "striped" else Vector3(30, 30, 30),
		 "col_fn": func(q: Vector3) -> Color: return _seat_textile(q, pink, fabric)})
	for k: int in 23:
		var x := lerpf(-hw, hw, float(k) / 22.0)
		F.ball(S["brass"], Vector3(x, sy - 0.03, fz + 0.016), 0.0045, Color.WHITE, 6)
	for sx: float in [-1.0, 1.0]:
		for k: int in 18:
			var z := lerpf(bz, fz, float(k) / 17.0)
			F.ball(S["brass"], Vector3(sx * (hw + 0.016), sy - 0.03, z), 0.0045, Color.WHITE, 6)
	# ryggen
	var bb := Basis(Vector3.RIGHT, atan(0.18))
	var rc: Vector3 = post.call(0.0, top_y - 0.06)
	# krön: svängd, bred slå med snidning
	for k: int in 10:
		var t0 := float(k) / 10.0
		var t1 := float(k + 1) / 10.0
		var xa := lerpf(-hw - 0.01, hw + 0.01, t0)
		var xb := lerpf(-hw - 0.01, hw + 0.01, t1)
		var za := -0.02 * sin(PI * t0)
		var zb := -0.02 * sin(PI * t1)
		var ha := 0.045 + 0.02 * sin(PI * t0)
		var hb := 0.045 + 0.02 * sin(PI * t1)
		Geo.hull(st, [rc + bb * Vector3(xa, -ha, za - 0.012), rc + bb * Vector3(xb, -hb, zb - 0.012), rc + bb * Vector3(xb, -hb, zb + 0.012), rc + bb * Vector3(xa, -ha, za + 0.012)],
			[rc + bb * Vector3(xa, ha, za - 0.012), rc + bb * Vector3(xb, hb, zb - 0.012), rc + bb * Vector3(xb, hb, zb + 0.012), rc + bb * Vector3(xa, ha, za + 0.012)], wood)
	# snidning på krönet: en rosett och två blad
	F.lathe(st, rc + bb * Vector3(0, 0, 0.0), rc + bb * Vector3(0, 0, 0.026), [Vector2(0, 0.032), Vector2(0.5, 0.03), Vector2(1, 0.012)], wood.lightened(0.04), 12)
	for sx: float in [-1.0, 1.0]:
		F.rod(st, F.spiral(rc + bb * Vector3(sx * 0.07, 0, 0.012), bb * Vector3(-sx, 0, 0), bb * Vector3.UP, 0.0, PI * 1.7, 0.035, 0.01, 12), 0.006, wood.lightened(0.04), 6)
	# vasformad ryggbricka från en nedre slå upp till krönet
	var lo: Vector3 = post.call(0.0, sy + 0.06)
	Geo.box(st, lo, Vector3(hw - 0.03, 0.02, 0.013), wood, bb)
	var n := 14
	for k: int in n:
		var t0 := float(k) / float(n)
		var t1 := float(k + 1) / float(n)
		var w0 := _vase(t0) * 0.085
		var w1 := _vase(t1) * 0.085
		var pa := lo.lerp(rc, t0)
		var pb := lo.lerp(rc, t1)
		var dz0 := -0.012 * sin(PI * t0)
		var dz1 := -0.012 * sin(PI * t1)
		Geo.hull(st, [pa + bb * Vector3(-w0, 0, dz0 - 0.008), pa + bb * Vector3(w0, 0, dz0 - 0.008), pa + bb * Vector3(w0, 0, dz0 + 0.008), pa + bb * Vector3(-w0, 0, dz0 + 0.008)],
			[pb + bb * Vector3(-w1, 0, dz1 - 0.008), pb + bb * Vector3(w1, 0, dz1 - 0.008), pb + bb * Vector3(w1, 0, dz1 + 0.008), pb + bb * Vector3(-w1, 0, dz1 + 0.008)], wood)
	# slåar mellan benen
	var rung := [Vector2(0, 0.009), Vector2(0.5, 0.013), Vector2(1, 0.009)]
	for sx: float in [-1.0, 1.0]:
		F.lathe(st, Vector3(sx * (hw - 0.027), 0.15, fz - 0.025), Vector3(sx * (hw - 0.03), 0.15, bz - 0.025), rung, wood, 8, false)
	F.lathe(st, Vector3(-hw + 0.025, 0.2, fz - 0.025), Vector3(hw - 0.025, 0.2, fz - 0.025), rung, wood, 8, false)


## Ryggbrickans bredd (0..1) längs höjden: smal fot, bred buk, smal hals, utsvängd topp.
static func _vase(t: float) -> float:
	return 0.35 + 0.55 * exp(-pow((t - 0.35) / 0.2, 2.0)) - 0.1 * exp(-pow((t - 0.72) / 0.08, 2.0)) + 0.4 * smoothstep(0.78, 1.0, t)
