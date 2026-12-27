extends RefCounted
## Kärl och småsaker i ett modernt hem (PANG!): 0 hög klar glasvas med tulpaner, 1 glaserad keramikvas,
## 2 glasskål, 3 dricksglas, 4 vinglas på fot, 5 grön vinflaska med pappersetikett och kork,
## 6 porslinsmugg med öra, 7 trave med tre tallrikar, 8 keramikskål med frukt, 9 glaskaraff,
## 10 terrakottakruka med svärmorstunga, 11 ljuslykta av glas med ett blockljus.
## Glas och porslin är dubbla skal (utsida, insida, rundad kant) så att skärvorna blir rätt; varje tallrik,
## frukt och blad är en egen sluten kropp. Ytnamnen är brottmaterial (glass, porcelain, ceramic, paper,
## food, plant, soil, wax ...). Origo mitt under föremålet; data.lift_m lyfter det (t.ex. 0.75 på ett bord).

const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")

const DEFAULTS := [
	Color(0.9, 0.96, 0.95), Color(0.42, 0.5, 0.45), Color(0.9, 0.95, 0.97), Color(0.93, 0.97, 0.96),
	Color(0.95, 0.97, 0.97), Color(0.55, 0.1, 0.14), Color(0.33, 0.45, 0.58), Color(0.96, 0.95, 0.93),
	Color(0.9, 0.87, 0.8), Color(0.92, 0.97, 0.96), Color(0.74, 0.4, 0.26), Color(0.96, 0.94, 0.88),
]
const WHITE := Color(0.96, 0.955, 0.94)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 11)
	var col: Color = H.color_param(p.get("color", []), DEFAULTS[v])
	var s := snappedf(clampf(float(p.get("size", 1.0)), 0.5, 2.0), 0.05)
	var flowers := bool(p.get("flowers", true))
	var key := "home_vessel:%d:%s:%.2f:%s" % [v, col.to_html(false), s, str(flowers)]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(v, col, s, flowers, style))
	var root := Node3D.new()
	root.add_child(H.mi(mesh, Vector3(0, float(p.get("lift_m", 0.0)), 0)))
	return root


static func _build(v: int, col: Color, s: float, flowers: bool, style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	var mats := {}
	match v:
		0: _vase_glass(parts, mats, col, s, flowers, style)
		1: _vase_ceramic(parts, mats, col, s, style)
		2: _glass(parts, mats, col, s, style, [Vector2(0.035, 0.0), Vector2(0.05, 0.002), Vector2(0.07, 0.012), Vector2(0.09, 0.03),
			Vector2(0.103, 0.055), Vector2(0.108, 0.08), Vector2(0.109, 0.09)], 0.004, 0.008)
		3: _glass(parts, mats, col, s, style, [Vector2(0.03, 0.0), Vector2(0.0325, 0.0015), Vector2(0.0332, 0.006),
			Vector2(0.0345, 0.04), Vector2(0.036, 0.08), Vector2(0.0365, 0.096)], 0.0022, 0.009)
		4: _wine_glass(parts, mats, col, s, style)
		5: _bottle(parts, mats, col, s, style)
		6: _mug(parts, mats, col, s, style)
		7: _plates(parts, mats, col, s, style)
		8: _fruit_bowl(parts, mats, col, s, style)
		9: _glass(parts, mats, col, s, style, [Vector2(0.05, 0.0), Vector2(0.054, 0.002), Vector2(0.0555, 0.008), Vector2(0.056, 0.1),
			Vector2(0.054, 0.13), Vector2(0.045, 0.155), Vector2(0.03, 0.18), Vector2(0.023, 0.2), Vector2(0.022, 0.235),
			Vector2(0.024, 0.248), Vector2(0.027, 0.255)], 0.0025, 0.007)
		10: _pot(parts, mats, col, s, style)
		11: _candle(parts, mats, col, s, style)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh


static func _sc(prof: Array, s: float) -> Array:
	var out: Array = []
	for q: Vector2 in prof:
		out.append(q * s)
	return out


static func _glass_mat(style: Object, tint: Color) -> Material:
	return H.glass_mat(style, tint, 0.1, 0.78)


static func _porc_mat(style: Object) -> Material:
	return H.gloss_mat(style, "porcelain", 0.1, 0.7)


## Ett glaskärl ur en utsideprofil.
static func _glass(parts: PG.Parts, mats: Dictionary, tint: Color, s: float, style: Object, outer: Array, wall: float, base: float) -> void:
	var g := parts.get_st("glass")
	H.revolve(g, H.vessel_profile(_sc(outer, s), wall * s, base * s), Color.WHITE, 40)
	mats["glass"] = _glass_mat(style, tint)


static func _vase_glass(parts: PG.Parts, mats: Dictionary, tint: Color, s: float, flowers: bool, style: Object) -> void:
	# hög cylindrisk vas, 30 cm, tjock botten
	var outer := [Vector2(0.054, 0.0), Vector2(0.058, 0.002), Vector2(0.0598, 0.007), Vector2(0.06, 0.03), Vector2(0.06, 0.3)]
	_glass(parts, mats, tint, s, style, outer, 0.0035, 0.014)
	if not flowers:
		return
	# fem tulpaner: gröna stjälkar som lutar ut över kanten, slutna blommor (egna kroppar)
	var pl := parts.get_st("plant")
	var bl := parts.get_st("petals")
	var green := Color(0.3, 0.46, 0.2)
	var r := Geo.stream(4471)
	for i: int in 5:
		var a := TAU * float(i) / 5.0 + 0.4
		var d := Vector3(cos(a), 0.0, sin(a))
		var lean := 0.25 + r.f() * 0.3
		var ln := 0.38 + r.f() * 0.09
		var pts: Array = []
		for k: int in 9:
			var y := 0.02 + ln * float(k) / 8.0
			var rr := 0.008 + 0.036 * (minf(y, 0.3) - 0.02) / 0.28 + maxf(y - 0.3, 0.0) * lean
			pts.append((d * rr + Vector3(0, y, 0)) * s)
		H.tube(pl, pts, 0.0028 * s, green, 6)
		var top: Vector3 = pts[pts.size() - 1]
		var dirv := ((pts[8] as Vector3) - (pts[7] as Vector3)).normalized()
		# ett långt blad som börjar vid kanten och böjer ut
		PG.leaf(pl, (d * 0.042 + Vector3(0, 0.29, 0)) * s, (Vector3.UP + d * 0.8).normalized(), d.cross(Vector3.UP), 0.13 * s, 0.028 * s, 0.003 * s, green.lightened(0.06))
		# blomman: en sluten kupa (äggform) med sex kronblad antydda i profilen
		var bc := Color(0.86, 0.2, 0.28) if i % 2 == 0 else Color(0.96, 0.72, 0.78)
		var prof: Array = []
		for k: int in 9:
			var t := float(k) / 8.0
			var rr := sin(t * PI * 0.92 + 0.05) * 0.017 * (1.0 - 0.25 * t)
			prof.append(Vector2(rr, t * 0.05) * s)
		prof[0] = Vector2(0.0, 0.0)
		prof[8] = Vector2(0.0, 0.05 * s)
		H.revolve(bl, prof, bc, 12, top - dirv * 0.004 * s, dirv, false, 60.0)
	mats["plant"] = H.gloss_mat(style, "leaf", 0.55)
	mats["petals"] = H.gloss_mat(style, "petal", 0.6)


static func _vase_ceramic(parts: PG.Parts, mats: Dictionary, glaze: Color, s: float, style: Object) -> void:
	# rundad flaskvas (25 cm) med smal hals; glaserad utsida, mörkare lera i botten och insidan
	var c := parts.get_st("ceramic")
	var outer := [Vector2(0.045, 0.0), Vector2(0.05, 0.003), Vector2(0.068, 0.025), Vector2(0.082, 0.07), Vector2(0.084, 0.1),
		Vector2(0.076, 0.145), Vector2(0.056, 0.18), Vector2(0.034, 0.2), Vector2(0.026, 0.215), Vector2(0.025, 0.235), Vector2(0.028, 0.25)]
	var prof := H.vessel_profile(_sc(outer, s), 0.006 * s, 0.008 * s)
	var cols: Array = []
	var clay := Color(0.78, 0.68, 0.56)
	for k: int in prof.size() - 1:
		var q: Vector2 = prof[k]
		var q2: Vector2 = prof[k + 1]
		# bottenringen är oglaserad lera; insidan glasyr som droppat ner, mörkare
		if q.y < 0.004 * s and q2.y < 0.004 * s:
			cols.append(clay)
		elif k > outer.size() + 4:
			cols.append(glaze.darkened(0.35))
		else:
			cols.append(glaze)
	H.revolve(c, prof, cols, 36)
	mats["ceramic"] = H.gloss_mat(style, "glaze_satin", 0.34, 0.25)


static func _wine_glass(parts: PG.Parts, mats: Dictionary, tint: Color, s: float, style: Object) -> void:
	var g := parts.get_st("glass")
	var outer := [Vector2(0.0, 0.0), Vector2(0.037, 0.0), Vector2(0.0382, 0.0012), Vector2(0.037, 0.0028), Vector2(0.022, 0.0055),
		Vector2(0.01, 0.009), Vector2(0.0045, 0.018), Vector2(0.0036, 0.04), Vector2(0.0036, 0.07), Vector2(0.0042, 0.086),
		Vector2(0.0085, 0.095), Vector2(0.02, 0.103), Vector2(0.032, 0.117), Vector2(0.04, 0.135), Vector2(0.0425, 0.155),
		Vector2(0.041, 0.177), Vector2(0.0375, 0.198), Vector2(0.0345, 0.218)]
	var w := 0.0012
	var prof: Array = []
	prof.append_array(outer)
	var inner: Array = []
	for i: int in outer.size():
		var q: Vector2 = outer[i]
		if q.y >= 0.103:
			inner.append(Vector2(q.x - w, q.y))
	var top: Vector2 = outer[outer.size() - 1]
	prof.append_array(H.lip(top, inner[inner.size() - 1], 4))
	inner.reverse()
	prof.append_array(inner)
	prof.append(Vector2(0.012, 0.1035))
	prof.append(Vector2(0.005, 0.1005))
	prof.append(Vector2(0.0, 0.1))
	H.revolve(g, _sc(prof, s), Color.WHITE, 36)
	mats["glass"] = _glass_mat(style, tint)


static func _bottle(parts: PG.Parts, mats: Dictionary, accent: Color, s: float, style: Object) -> void:
	# bordeauxflaska 75 cl: kupad botten (punt), axlar, hals med läppring; 3 mm grönt glas
	var g := parts.get_st("glass")
	var prof := [Vector2(0.0, 0.026), Vector2(0.012, 0.022), Vector2(0.024, 0.01), Vector2(0.03, 0.002), Vector2(0.032, 0.0),
		Vector2(0.0355, 0.002), Vector2(0.0372, 0.01), Vector2(0.0373, 0.2), Vector2(0.0355, 0.214), Vector2(0.03, 0.226),
		Vector2(0.021, 0.238), Vector2(0.016, 0.25), Vector2(0.0148, 0.262), Vector2(0.0146, 0.284), Vector2(0.0168, 0.2855),
		Vector2(0.0168, 0.297), Vector2(0.0155, 0.3), Vector2(0.0125, 0.301), Vector2(0.0098, 0.299),
		Vector2(0.0096, 0.284), Vector2(0.0098, 0.262), Vector2(0.0115, 0.25), Vector2(0.018, 0.236), Vector2(0.027, 0.225),
		Vector2(0.0325, 0.213), Vector2(0.0343, 0.2), Vector2(0.0343, 0.013), Vector2(0.031, 0.007), Vector2(0.027, 0.009),
		Vector2(0.015, 0.026), Vector2(0.0, 0.03)]
	H.revolve(g, _sc(prof, s), Color.WHITE, 32)
	mats["glass"] = H.glass_mat(style, Color(0.16, 0.36, 0.17), 0.62, 0.92)
	# korken: dras upp en bit ur halsen
	var ck := parts.get_st("cork")
	var cork := [Vector2(0.0, 0.272), Vector2(0.0094, 0.272), Vector2(0.0097, 0.276), Vector2(0.0097, 0.31), Vector2(0.0092, 0.3125), Vector2(0.0, 0.3125)]
	H.revolve(ck, _sc(cork, s), Color(0.72, 0.55, 0.36), 16)
	mats["cork"] = H.gloss_mat(style, "cork", 0.9)
	# etiketten: krämvitt papper, en tryckt mörk ruta och ett färgat band (accentfärgen)
	var pa := parts.get_st("paper")
	var r0 := 0.0375
	var r1 := 0.0381
	var cream := Color(0.93, 0.9, 0.82)
	var ink := Color(0.12, 0.11, 0.1)
	var ys := [0.06, 0.075, 0.08, 0.118, 0.123, 0.14, 0.152]
	var bands: Array = [cream, accent, cream, ink, cream, cream]
	var lp: Array = [Vector2(r0, ys[0])]
	var lc: Array = []
	for i: int in ys.size():
		lp.append(Vector2(r1, float(ys[i])))
		if i > 0:
			lc.append(bands[i - 1])
	lp.append(Vector2(r0, ys[ys.size() - 1]))
	# sluten ring: botten (ut), utsidan uppåt i band, toppen (in), insidan ner
	var cols: Array = [cream]
	cols.append_array(lc)
	cols.append(cream)
	cols.append(cream)
	H.revolve(pa, _sc(lp, s), cols, 32, Vector3.ZERO, Vector3.UP, true, 30.0)
	mats["paper"] = H.gloss_mat(style, "label", 0.75)


static func _mug(parts: PG.Parts, mats: Dictionary, glaze: Color, s: float, style: Object) -> void:
	# rak mugg 3 dl: glaserad utsida, vit insida och kant, oglaserad fotring
	var pc := parts.get_st("porcelain")
	var outer := [Vector2(0.036, 0.0), Vector2(0.0395, 0.002), Vector2(0.041, 0.008), Vector2(0.0415, 0.05), Vector2(0.042, 0.095)]
	var prof := H.vessel_profile(_sc(outer, s), 0.0035 * s, 0.007 * s)
	var cols: Array = []
	for k: int in prof.size() - 1:
		var q: Vector2 = prof[k]
		if k == 0:
			cols.append(WHITE)
		elif q.y < 0.001 * s:
			cols.append(Color(0.86, 0.83, 0.77))
		elif k < outer.size():
			cols.append(glaze)
		else:
			cols.append(WHITE)
	H.revolve(pc, prof, cols, 36)
	# örat: en egen kropp (kan gå av), ändarna inne i väggen
	var pts: Array = []
	for k: int in 13:
		var a := lerpf(-PI * 0.5, PI * 0.5, float(k) / 12.0)
		var ca := cos(a)
		pts.append(Vector3(0.0392 + 0.025 * pow(maxf(ca, 0.0), 0.6), 0.052 + 0.029 * sin(a), 0.0) * s)
	H.tube(pc, pts, 0.0055 * s, glaze, 10)
	mats["porcelain"] = _porc_mat(style)


static func _plate_profile(dy: float) -> Array:
	# middagstallrik 27 cm: fotring, plan spegel, uppvikt flagg med rundad kant (4 mm gods)
	var under := [Vector2(0.0, 0.0035), Vector2(0.07, 0.0035), Vector2(0.073, 0.001), Vector2(0.075, 0.0), Vector2(0.081, 0.0),
		Vector2(0.084, 0.002), Vector2(0.095, 0.0055), Vector2(0.115, 0.0125), Vector2(0.128, 0.0185), Vector2(0.1335, 0.0215)]
	var top := [Vector2(0.1325, 0.0248), Vector2(0.127, 0.0222), Vector2(0.114, 0.0162), Vector2(0.094, 0.0095),
		Vector2(0.085, 0.0078), Vector2(0.0, 0.0075)]
	var prof: Array = []
	prof.append_array(under)
	prof.append_array(H.lip(under[under.size() - 1], top[0], 4))
	prof.append_array(top)
	var out: Array = []
	for q: Vector2 in prof:
		out.append(q + Vector2(0, dy))
	return out


static func _plates(parts: PG.Parts, mats: Dictionary, glaze: Color, s: float, style: Object) -> void:
	var pc := parts.get_st("porcelain")
	for i: int in 3:
		var prof := _sc(_plate_profile(0.0082 * float(i)), s)
		var cols: Array = []
		for k: int in prof.size() - 1:
			var q: Vector2 = prof[k]
			# en tunn grå linje runt flaggen, oglaserad fotring
			if q.y - 0.0082 * float(i) * s < 0.0005 * s and q.x > 0.07 * s and q.x < 0.083 * s:
				cols.append(Color(0.84, 0.81, 0.76))
			else:
				cols.append(glaze)
		H.revolve(pc, prof, cols, 48, Vector3.ZERO, Vector3.UP, false, 50.0)
	mats["porcelain"] = _porc_mat(style)


## Skålens insida på radien r (för att lägga frukten på den).
static func _bowl_floor(r: float) -> float:
	var tab := [Vector2(0.0, 0.014), Vector2(0.05, 0.0145), Vector2(0.0785, 0.022), Vector2(0.1035, 0.042), Vector2(0.1215, 0.068), Vector2(0.13, 0.09)]
	for i: int in tab.size() - 1:
		var a: Vector2 = tab[i]
		var b: Vector2 = tab[i + 1]
		if r <= b.x:
			return lerpf(a.y, b.y, clampf((r - a.x) / (b.x - a.x), 0.0, 1.0))
	return 0.09


static func _fruit_bowl(parts: PG.Parts, mats: Dictionary, glaze: Color, s: float, style: Object) -> void:
	# låg skål på fot, 28 cm: glaserad, oglaserad fot
	var c := parts.get_st("ceramic")
	var outer := [Vector2(0.045, 0.0), Vector2(0.05, 0.002), Vector2(0.05, 0.01), Vector2(0.06, 0.012), Vector2(0.085, 0.022),
		Vector2(0.11, 0.042), Vector2(0.128, 0.068), Vector2(0.137, 0.092), Vector2(0.139, 0.1)]
	var prof := H.vessel_profile(_sc(outer, s), 0.0065 * s, 0.014 * s)
	var cols: Array = []
	for k: int in prof.size() - 1:
		var q: Vector2 = prof[k]
		cols.append(Color(0.76, 0.66, 0.54) if q.y < 0.011 * s and k < 4 else glaze)
	H.revolve(c, prof, cols, 48)
	mats["ceramic"] = H.gloss_mat(style, "glaze_bowl", 0.28, 0.3)
	# frukten: varje frukt en egen kropp i ytan food (skaft i plant)
	var fd := parts.get_st("food")
	var pl := parts.get_st("plant")
	var fruit := [
		["apple", Vector2(0.0, 0.0), 0.0, Color(0.7, 0.09, 0.1)],
		["apple", Vector2.from_angle(0.3) * 0.077, 0.7, Color(0.62, 0.72, 0.22)],
		["orange", Vector2.from_angle(0.3 + TAU * 0.2) * 0.077, 0.0, Color(0.95, 0.52, 0.1)],
		["apple", Vector2.from_angle(0.3 + TAU * 0.4) * 0.077, 2.1, Color(0.78, 0.17, 0.12)],
		["lemon", Vector2.from_angle(0.3 + TAU * 0.6) * 0.077, 0.4 + TAU * 0.15, Color(0.96, 0.85, 0.25)],
		["orange", Vector2.from_angle(0.3 + TAU * 0.8) * 0.077, 0.0, Color(0.95, 0.56, 0.12)],
	]
	for f: Array in fruit:
		var xz: Vector2 = f[1]
		var rr: float = 0.037 if f[0] == "apple" else (0.04 if f[0] == "orange" else 0.03)
		var y := _bowl_floor(xz.length() + rr * 0.5) + rr * 0.9
		var cpos := Vector3(xz.x, y, xz.y) * s
		match String(f[0]):
			"apple": _apple(fd, pl, cpos, rr * s, f[3], float(f[2]))
			"orange": H.ball(fd, cpos, rr * s, f[3], 16, 0.95)
			"lemon": H.ball(fd, cpos, rr * s, f[3], 14, 1.35, Vector3(cos(float(f[2])), 0.15, sin(float(f[2]))).normalized())
	# två bananer i en båge över de andra
	for b: int in 2:
		var pts: Array = []
		var rad: Array = []
		for k: int in 9:
			var t := float(k) / 8.0
			var a := lerpf(-1.0, 1.0, t)
			pts.append(Vector3(a * 0.088, 0.104 + 0.028 * (1.0 - a * a) + 0.014 * float(b), 0.01 - 0.03 * (1.0 - a * a) + 0.03 * float(b)) * s)
			rad.append(lerpf(0.004, 0.017, sin(t * PI)) * s)
		H.tube(fd, pts, rad, Color(0.95, 0.82, 0.3), 7)
	mats["food"] = H.gloss_mat(style, "fruit", 0.42, 0.2)
	mats["plant"] = H.gloss_mat(style, "stalk", 0.8)


static func _apple(fd: SurfaceTool, pl: SurfaceTool, c: Vector3, r: float, col: Color, tilt: float) -> void:
	# äpple: grop i toppen och botten, lite bredare upptill
	var prof: Array = [Vector2(0.0, -0.78 * r)]
	for k: int in range(1, 10):
		var t := float(k) / 10.0
		var a := PI * t
		var rr := sin(a) * r * (1.0 + 0.06 * t)
		prof.append(Vector2(rr, -cos(a) * r * 0.92))
	prof.append(Vector2(0.0, 0.78 * r))
	var ax := Vector3(sin(tilt) * 0.15, 1.0, cos(tilt) * 0.15).normalized()
	H.revolve(fd, prof, col, 16, c, ax, false, 70.0)
	H.tube(pl, [c + ax * 0.7 * r, c + ax * 1.05 * r + Vector3(0.004, 0, 0)], 0.0016, Color(0.35, 0.25, 0.14), 5)


static func _pot(parts: PG.Parts, mats: Dictionary, clay: Color, s: float, style: Object) -> void:
	# terrakottakruka 17 cm med valk, på ett fat; jord och en svärmorstunga
	var c := parts.get_st("terracotta")
	var outer := [Vector2(0.058, 0.0058), Vector2(0.062, 0.008), Vector2(0.078, 0.12), Vector2(0.08, 0.121), Vector2(0.088, 0.124),
		Vector2(0.0885, 0.15), Vector2(0.087, 0.152)]
	H.revolve(c, H.vessel_profile(_sc(outer, s), 0.008 * s, 0.022 * s, 4), clay, 36)
	# fatet
	var saucer := [Vector2(0.0, 0.0), Vector2(0.065, 0.0), Vector2(0.075, 0.003), Vector2(0.083, 0.012), Vector2(0.087, 0.0145),
		Vector2(0.084, 0.0155), Vector2(0.077, 0.0085), Vector2(0.068, 0.0055), Vector2(0.0, 0.0055)]
	H.revolve(c, _sc(saucer, s), clay.darkened(0.05), 36)
	mats["terracotta"] = H.gloss_mat(style, "terracotta", 0.88)
	# jorden: en sluten kaka strax under kanten
	var so := parts.get_st("soil")
	var soil := [Vector2(0.0, 0.04), Vector2(0.056, 0.04), Vector2(0.0695, 0.12), Vector2(0.0735, 0.127), Vector2(0.05, 0.131), Vector2(0.0, 0.132)]
	H.revolve(so, _sc(soil, s), Color(0.22, 0.15, 0.1), 24)
	mats["soil"] = H.gloss_mat(style, "soil", 0.98)
	# svärmorstunga: sju upprätta spetsiga blad med tvärränder och gul kant
	var pl := parts.get_st("plant")
	var r := Geo.stream(9133)
	for i: int in 7:
		var a := TAU * float(i) / 7.0 + r.f() * 0.5
		var off := 0.012 + 0.03 * r.f()
		var base := Vector3(cos(a) * off, 0.128, sin(a) * off)
		var lean := Vector3(cos(a), 0, sin(a)) * (0.05 + 0.12 * r.f())
		var ht := 0.32 + 0.2 * r.f()
		_blade(pl, base * s, (Vector3.UP + lean).normalized(), a + PI * 0.5 + (r.f() - 0.5) * 0.6, ht * s, (0.022 + 0.008 * r.f()) * s, int(r.f() * 100.0))
	mats["plant"] = H.gloss_mat(style, "sansevieria", 0.45)


## Ett blad av svärmorstunga: lång, smal, bredast på mitten, spets i toppen, lite vriden och böjd, gul kant och
## vågiga ljusa tvärränder på mörkgrönt. Sluten kropp (fram- och baksida, kanterna delade).
static func _blade(st: SurfaceTool, base: Vector3, up: Vector3, yaw: float, ht: float, wd: float, seed_i: int) -> void:
	var side := Vector3(cos(yaw), 0, sin(yaw))
	side = (side - up * side.dot(up)).normalized()
	var nrm := up.cross(side).normalized()
	var n := 22
	var dark := Color(0.1, 0.22, 0.1)
	var light := Color(0.3, 0.42, 0.25)
	var edge := Color(0.78, 0.72, 0.26)
	var across := [-1.0, -0.82, 0.0, 0.82, 1.0]
	var rows: Array = []
	var norms: Array = []
	for k: int in n + 1:
		var t := float(k) / float(n)
		var w := wd * (0.45 + 0.55 * sin(minf(t * 1.4, 1.0) * PI * 0.5)) * (1.0 - smoothstep(0.62, 1.0, t))
		w = maxf(w, 0.0006)
		var tw := (t - 0.3) * 0.6
		var sd := side.rotated(up, tw)
		var nd := nrm.rotated(up, tw)
		var c := base + up * ht * t + nd * (0.12 * t * t * ht)
		var th := 0.0025 * (1.0 - t * 0.7)
		var front: Array = []
		var back: Array = []
		for x: float in across:
			# tråg: mitten ligger lite bakåt, kanterna fram
			var dip := (1.0 - absf(x)) * w * 0.25
			front.append(c + sd * (w * x) + nd * (th - dip))
			back.append(c + sd * (w * x * 0.98) - nd * (th + dip) if absf(x) < 0.99 else c + sd * (w * x) + nd * (th - dip))
		rows.append([front, back])
		norms.append(nd)
	for k: int in n:
		var fa: Array = rows[k][0]
		var fb: Array = rows[k + 1][0]
		var ba: Array = rows[k][1]
		var bb: Array = rows[k + 1][1]
		var na: Vector3 = norms[k]
		var nb: Vector3 = norms[k + 1]
		for j: int in across.size() - 1:
			var tm := float(k) / float(n)
			var wave := sin(tm * 46.0 + float(j) * 0.9 + float(seed_i) * 0.37) + 0.6 * sin(tm * 97.0 + float(seed_i))
			var col: Color = edge if (j == 0 or j == across.size() - 2) else (light if wave > 0.9 else dark)
			H.tri_n(st, fa[j], fa[j + 1], fb[j + 1], na, na, nb, na, col)
			H.tri_n(st, fa[j], fb[j + 1], fb[j], na, nb, nb, na, col)
			var bc := col.darkened(0.15)
			H.tri_n(st, ba[j], ba[j + 1], bb[j + 1], -na, -na, -nb, -na, bc)
			H.tri_n(st, ba[j], bb[j + 1], bb[j], -na, -nb, -nb, -na, bc)
	# botten
	var f0: Array = rows[0][0]
	var b0: Array = rows[0][1]
	for j: int in across.size() - 1:
		H.tri_n(st, f0[j], f0[j + 1], b0[j + 1], -up, -up, -up, -up, dark)
		H.tri_n(st, f0[j], b0[j + 1], b0[j], -up, -up, -up, -up, dark)


static func _candle(parts: PG.Parts, mats: Dictionary, wax_col: Color, s: float, style: Object) -> void:
	# ljuslykta: tjock glascylinder 11 cm med tung botten, blockljus inuti
	var outer := [Vector2(0.042, 0.0), Vector2(0.045, 0.002), Vector2(0.0465, 0.008), Vector2(0.047, 0.11)]
	_glass(parts, mats, Color(0.92, 0.96, 0.95), s, style, outer, 0.004, 0.012)
	var wx := parts.get_st("wax")
	# blockljuset med en liten grop runt veken
	var cand := [Vector2(0.0, 0.0125), Vector2(0.033, 0.0125), Vector2(0.035, 0.014), Vector2(0.035, 0.078), Vector2(0.033, 0.08),
		Vector2(0.01, 0.0785), Vector2(0.0, 0.075)]
	H.revolve(wx, _sc(cand, s), wax_col, 28)
	mats["wax"] = H.gloss_mat(style, "wax", 0.55)
	var wk := parts.get_st("wick")
	H.tube(wk, [Vector3(0, 0.074, 0) * s, Vector3(0.001, 0.09, 0) * s], 0.0011 * s, Color(0.08, 0.07, 0.06), 5)
	mats["wick"] = H.gloss_mat(style, "wick", 0.9)
