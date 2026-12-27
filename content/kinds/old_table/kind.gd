extends RefCounted
## Gammalt bord från prästgården (lokalt: origo på golvet mitt under bordet, +z = ut i rummet, -z = väggen).
##   0: runt bord med en lång rosa duk nästan ner till golvet och en vit spetsduk (fyrkantig, diagonalt lagd,
##      hörnen hänger ner); pelarfoten skymtar under.
##   1: ovalt pelarbord i mörkt trä med profilerad kant, snidad sarg och fyra svängda ben med lejonfötter.
##   2: matbord i mahogny, 1,6 x 0,9 m, svarvade ben och profilerad sarg.
##   3: skrivbord med två lådhurtsar och mittlåda, grön skrivunderlägg, mässingslampa, bläckhorn.
##   4: nattduksbord med låda, skåplucka och en liten bordslampa med veckad tygskärm.
## data.cloth = dukens färg i variant 0 ([r, g, b] eller "#rrggbb"); i variant 2 (matbordet) läggs en duk med
## spetsduk på bara om cloth är satt.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const F = preload("res://content/kinds/_shared/furn.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 4)
	var cloth := F.color_param(p.get("cloth", []), Color(0.9, 0.55, 0.6))
	# matbordet (2) får duk bara om data.cloth är satt
	var cl_v: Variant = p.get("cloth", [])
	var clothed := v == 0 or (v == 2 and ((cl_v is Array and (cl_v as Array).size() >= 3) or (cl_v is String and String(cl_v) != "")))
	var glass: Color = F.color_param(p.get("desk_glass", []), Color.TRANSPARENT) if v == 3 else Color.TRANSPARENT
	var key: String = "old_table:%d:%s:%s" % [v, cloth.to_html(false) if clothed else "", str(glass)]
	return Prop.instance_aged(e, style, key, func() -> ArrayMesh: return _build(v, cloth, style, clothed, glass))


static func _build(v: int, cloth: Color, style: Object, clothed: bool = false, glass: Color = Color.TRANSPARENT) -> ArrayMesh:
	var S := F.surfaces()
	match v:
		0:
			_round_clothed(S, cloth)
		1:
			_oval_lion(S)
		2:
			_dining(S)
			if clothed:
				_dining_cloth(S, cloth)
		3:
			_desk(S, glass.a > 0.0)
		4:
			_nightstand(S)
	var mesh: ArrayMesh = F.commit(S, style, 0.5)
	if v == 3 and glass.a > 0.0:
		for i: int in mesh.get_surface_count():
			if mesh.surface_get_name(i) == "porc":
				var glass_material: StandardMaterial3D = style.cached("desk_glass:%s" % str(glass), func() -> StandardMaterial3D:
					var material: StandardMaterial3D = StandardMaterial3D.new()
					material.albedo_color = Color(glass.r, glass.g, glass.b, 0.87)
					material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					material.roughness = 0.27
					material.metallic_specular = 0.8
					return material)
				mesh.surface_set_material(i, glass_material)
	return mesh


## Duk över ett runt bord: rund (rosa) eller fyrkantig och diagonalt lagd (spets). Veckens fas följer vinkeln,
## så att båda dukarna veckar sig lika och spetsen ligger utanpå.
static func _cloth_pos(r: float, th: float, top: float, Rt: float, out_add: float) -> Vector3:
	var R := 0.02
	var arc := R * PI * 0.5
	if r <= Rt:
		return Vector3(cos(th) * r, top + 0.003 * sin(r * 30.0 + th * 3.0), sin(th) * r)
	var d := r - Rt
	var out := 0.0
	var down := 0.0
	if d <= arc:
		out = R * sin(d / R)
		down = R * (1.0 - cos(d / R))
	else:
		var hang := d - arc
		out = R + hang * 0.1
		down = R + hang
		var amp := minf(hang, 0.35) * 0.12
		out += amp * (0.55 * sin(th * 11.0) + 0.3 * sin(th * 23.0 + 1.1) + 0.15 * sin(th * 5.0 + 2.0)) + amp * 0.6
	out += out_add * clampf(d / arc, 0.0, 1.0)
	var dir := Vector3(cos(th), 0, sin(th))
	return Vector3(0, top - R, 0) + dir * (Rt + out) + Vector3(0, R - down, 0)


static func _round_clothed(S: Dictionary, pink: Color) -> void:
	var wd: SurfaceTool = S["wood"]
	var wood := Color(0.3, 0.17, 0.09)
	var top := 0.75
	var Rt := 0.46
	# bordet under duken: skiva, pelare och tre fötter (skymtar nedtill)
	F.oval(wd, Vector3(0, top - 0.03, 0), Rt, Rt, [Vector2(0, 0.0), Vector2(0.028, 0.0)], wood, 40)
	F.lathe(wd, Vector3(0, 0.06, 0), Vector3(0, top - 0.03, 0), [Vector2(0, 0.06), Vector2(0.1, 0.05), Vector2(0.3, 0.04), Vector2(0.5, 0.055), Vector2(0.75, 0.035), Vector2(1, 0.04)], wood, 14)
	for k in 3:
		var a := TAU * float(k) / 3.0 + 0.3
		var dir := Vector3(cos(a), 0, sin(a))
		var pts: Array = []
		for t in 7:
			var f := float(t) / 6.0
			pts.append(dir * (0.04 + f * 0.26) + Vector3(0, 0.16 - 0.13 * sqrt(f), 0))
		F.rod(wd, pts, 0.022, wood, 8)
		F.ball(wd, dir * 0.31 + Vector3(0, 0.025, 0), 0.025, wood, 8)
	# den rosa duken: rund, nästan till golvet
	var st: SurfaceTool = S["cloth"]
	var drop := 0.64
	var Rmax := Rt + 0.031 + drop
	F.sheet(st, func(u: float, w: float) -> Vector3: return _cloth_pos(u * Rmax, w * TAU, top + 0.002, Rt, 0.0),
		40, 120, func(u: float, w: float) -> Color:
			# vävd botten med en diskret bård längs fållen
			var r := u * Rmax
			if r > Rmax - 0.06 and r < Rmax - 0.035:
				return pink.darkened(0.12)
			var pc := pink.darkened(0.03 * float(int(w * 240.0) % 2))
			if r < Rt:
				pc.a = 0.7 # på skivan syns bara ovansidan
			return pc,
		func(_u: float, w: float) -> Vector3: return Vector3(cos(w * TAU), 1.0, sin(w * TAU)).normalized(), true)
	# spetsduken: fyrkantig, diagonalt, med filéhål och en tandad kant
	var lace := Color(0.94, 0.93, 0.88)
	var a2 := 0.6
	var cell := 0.016
	var n := int(a2 * 2.0 / cell)
	F.sheet(st, func(u: float, w: float) -> Vector3:
		var X := lerpf(-a2, a2, u)
		var Z := lerpf(-a2, a2, w)
		var p := Vector2(X, Z).rotated(PI * 0.25)
		return _cloth_pos(p.length(), atan2(p.y, p.x), top + 0.006, Rt, 0.014),
		n, n, func(u: float, w: float) -> Color:
			var ci := int(u * float(n))
			var cj := int(w * float(n))
			var e := mini(mini(ci, cj), mini(n - 1 - ci, n - 1 - cj))
			# kanten: tänder
			if e == 0 and (ci + cj) % 3 != 0:
				return Color(0, 0, 0, 0)
			if e == 1 and (ci + cj) % 2 == 0:
				return Color(0, 0, 0, 0)
			# bård av hål och rosetter i mitten (koncentriska ringar)
			if e == 4 or (e == 7 and (ci + cj) % 2 == 0):
				return Color(0, 0, 0, 0)
			var a := ci - n / 2
			var b := cj - n / 2
			var rr := int(sqrt(float(a * a + b * b)))
			if rr % 7 == 3 or (rr % 7 == 5 and (a + b) % 2 == 0):
				return Color(0, 0, 0, 0)
			var mm := posmod(a, 10) - 5
			var nn := posmod(b, 10) - 5
			if e > 8 and absi(mm) + absi(nn) == 3 and rr > 20:
				return Color(0, 0, 0, 0)
			var lc := lace.darkened(0.04 * float(posmod(ci * 5 + cj * 3, 3)))
			if Vector2(float(a), float(b)).length() * cell < Rt - 0.02:
				lc.a = 0.7
			return lc,
		func(_u: float, _w: float) -> Vector3: return Vector3.UP, true)
	# en liten vas mitt på
	F.lathe(S["porc"], Vector3(0, top + 0.008, 0), Vector3(0, top + 0.2, 0), [Vector2(0, 0.035), Vector2(0.05, 0.045), Vector2(0.35, 0.06),
		Vector2(0.6, 0.045), Vector2(0.8, 0.025), Vector2(0.92, 0.024), Vector2(1, 0.034)], Color.WHITE, 16)


## Ovalt pelarbord med lejonfötter.
static func _oval_lion(S: Dictionary) -> void:
	var wd: SurfaceTool = S["gloss"]
	var wood := Color(0.3, 0.14, 0.07)
	var top := 0.76
	var ax := 0.6
	var az := 0.42
	# skivan: profilerad kant (kvartsrundel, hålkäl, fas)
	F.oval(wd, Vector3(0, top - 0.04, 0), ax, az, [Vector2(0.0, 0.012), Vector2(0.006, 0.002), Vector2(0.014, 0.0),
		Vector2(0.024, 0.0), Vector2(0.03, 0.004), Vector2(0.034, 0.01), Vector2(0.038, 0.016), Vector2(0.04, 0.024)], wood, 64)
	# sargen: en lägre oval med en snidad, bågformad underkant (tunga ner mitt på långsidorna)
	var sarg := Geo.begin()
	var seg := 64
	for j in seg:
		var a0 := TAU * float(j) / float(seg)
		var a1 := TAU * float(j + 1) / float(seg)
		var drop0 := 0.05 + 0.03 * pow(absf(sin(a0)), 6.0) + 0.012 * absf(sin(a0 * 8.0))
		var drop1 := 0.05 + 0.03 * pow(absf(sin(a1)), 6.0) + 0.012 * absf(sin(a1 * 8.0))
		var p0 := Vector3(cos(a0) * (ax - 0.05), top - 0.04, sin(a0) * (az - 0.05))
		var p1 := Vector3(cos(a1) * (ax - 0.05), top - 0.04, sin(a1) * (az - 0.05))
		var n := Vector3(cos((a0 + a1) * 0.5) / ax, 0, sin((a0 + a1) * 0.5) / az).normalized()
		Geo.face4(wd, p0, p1, p1 - Vector3(0, drop1, 0), p0 - Vector3(0, drop0, 0), Vector3(0, top - 0.06, 0), wood.darkened(0.05))
		Geo.face4(wd, p0 - n * 0.018, p1 - n * 0.018, p1 - n * 0.018 - Vector3(0, drop1, 0), p0 - n * 0.018 - Vector3(0, drop0, 0), Vector3(0, top - 0.06, 0) + n * 2.0, wood.darkened(0.2))
	var _s := sarg
	# en rundstav under skivans kant
	F.oval(wd, Vector3(0, top - 0.052, 0), ax - 0.035, az - 0.035, [Vector2(0, 0.012), Vector2(0.006, 0.0), Vector2(0.012, 0.012)], wood.lightened(0.04), 64)
	# pelaren: kraftig baluster med ringar och en blomkalk upptill
	F.lathe(wd, Vector3(0, 0.2, 0), Vector3(0, top - 0.08, 0), [Vector2(0, 0.09), Vector2(0.04, 0.1), Vector2(0.08, 0.075),
		Vector2(0.15, 0.07), Vector2(0.3, 0.11), Vector2(0.42, 0.12), Vector2(0.52, 0.1), Vector2(0.6, 0.065), Vector2(0.7, 0.05),
		Vector2(0.74, 0.07), Vector2(0.78, 0.05), Vector2(0.88, 0.045), Vector2(0.94, 0.07), Vector2(1, 0.08)], wood, 18)
	F.oval(wd, Vector3(0, top - 0.1, 0), 0.16, 0.16, [Vector2(0, 0.06), Vector2(0.02, 0.0), Vector2(0.03, 0.0)], wood, 20)
	# fyra svängda ben med lejonfötter
	F.lathe(wd, Vector3(0, 0.14, 0), Vector3(0, 0.22, 0), [Vector2(0, 0.1), Vector2(0.5, 0.12), Vector2(1, 0.095)], wood, 18)
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI * 0.25
		var dir := Vector3(cos(a) * 1.15, 0, sin(a) * 0.85).normalized()
		var pts: Array = []
		var radii: Array = []
		var cols: Array = []
		for t in 11:
			var f := float(t) / 10.0
			# S-sväng: ut och ner, med knä
			var out := 0.08 + f * 0.3
			var y := 0.2 - 0.12 * f + 0.06 * sin(f * PI) * (1.0 - f)
			pts.append(dir * out + Vector3(0, y, 0))
			radii.append(lerpf(0.045, 0.026, f))
			var ring: Array = []
			ring.resize(10)
			ring.fill(wood)
			cols.append(ring)
		Geo.tube(wd, pts, radii, 10, cols, 1.0)
		# bladsnidning ovanpå knät
		var knee: Vector3 = pts[2]
		F.rod(wd, F.spiral(knee + Vector3(0, 0.035, 0), dir, Vector3.UP, PI * 0.5, PI * 2.2, 0.04, 0.012, 12), 0.009, wood, 6)
		F.claw_foot(wd, dir * 0.4 + Vector3(0, 0.0, 0), 0.05, dir, wood)


## Matbord i mahogny med svarvade ben.
static func _dining(S: Dictionary) -> void:
	var wd: SurfaceTool = S["gloss"]
	var wood := Color(0.3, 0.13, 0.07) # sRGB (furn räknar om): mahogny
	var hw := 0.8
	var hd := 0.45
	var top := 0.755
	# skiva med rundad kant och en list under
	F.cushion(wd, Vector3(0, top - 0.016, 0), Vector3(hw, 0.016, hd), 0.008, {"col": wood, "dens": 6.0})
	Geo.box(wd, Vector3(0, top - 0.036, 0), Vector3(hw - 0.025, 0.006, hd - 0.025), wood.darkened(0.08))
	# sarg med profilerad underkant
	var ay := top - 0.085
	for sz: float in [-1.0, 1.0]:
		Geo.box(wd, Vector3(0, ay, sz * (hd - 0.07)), Vector3(hw - 0.07, 0.045, 0.012), wood)
		Geo.box(wd, Vector3(0, ay - 0.042, sz * (hd - 0.062)), Vector3(hw - 0.07, 0.006, 0.01), wood.darkened(0.1))
		# en låda på ena långsidan, med mässingsknopp
		if sz > 0.0:
			Geo.box(wd, Vector3(0, ay, hd - 0.055), Vector3(0.2, 0.034, 0.004), wood.lightened(0.04))
			F.ball(S["brass"], Vector3(0, ay, hd - 0.045), 0.011, Color.WHITE, 10)
	for sx: float in [-1.0, 1.0]:
		Geo.box(wd, Vector3(sx * (hw - 0.07), ay, 0), Vector3(0.012, 0.045, hd - 0.07), wood)
	# svarvade ben
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var b := Vector3(sx * (hw - 0.075), 0, sz * (hd - 0.075))
			F.lathe(wd, b, b + Vector3(0, top - 0.13, 0), [Vector2(0, 0.022), Vector2(0.03, 0.03), Vector2(0.06, 0.024), Vector2(0.1, 0.026),
				Vector2(0.25, 0.032), Vector2(0.4, 0.046), Vector2(0.5, 0.05), Vector2(0.58, 0.042), Vector2(0.66, 0.03), Vector2(0.72, 0.035),
				Vector2(0.75, 0.044), Vector2(0.78, 0.033), Vector2(0.84, 0.036), Vector2(0.86, 0.042), Vector2(0.88, 0.035), Vector2(1, 0.035)], wood, 16)
			Geo.box(wd, b + Vector3(0, top - 0.085, 0), Vector3(0.036, 0.05, 0.036), wood)


## Duk över matbordet (Stora salen: rödviolett): skivan täckt, kanterna hänger ned 18 cm och veckar sig lite,
## en vit spetsduk mitt på.
static func _dining_cloth(S: Dictionary, col: Color) -> void:
	var st: SurfaceTool = S["cloth"]
	var hw := 0.8 + 0.012
	var hd := 0.45 + 0.012
	var top := 0.755 + 0.002
	var drop := 0.18
	Geo.box(st, Vector3(0, top, 0), Vector3(hw, 0.002, hd), col)
	# hängande kanter: veck som en sinus längs kanten, lite utåt nedtill
	var n := 40
	for side in 4:
		var along_x := side < 2
		var sg := 1.0 if side % 2 == 0 else -1.0
		var L := hw if along_x else hd
		for i in n:
			var t0 := -1.0 + 2.0 * float(i) / float(n)
			var t1 := -1.0 + 2.0 * float(i + 1) / float(n)
			var w0 := 0.012 * sin(t0 * L * 22.0)
			var w1 := 0.012 * sin(t1 * L * 22.0)
			var a: Vector3
			var b: Vector3
			var c: Vector3
			var d: Vector3
			if along_x:
				a = Vector3(t0 * hw, top, sg * hd)
				b = Vector3(t1 * hw, top, sg * hd)
				c = Vector3(t1 * hw * 1.01, top - drop, sg * (hd + 0.02 + w1))
				d = Vector3(t0 * hw * 1.01, top - drop, sg * (hd + 0.02 + w0))
			else:
				a = Vector3(sg * hw, top, t0 * hd)
				b = Vector3(sg * hw, top, t1 * hd)
				c = Vector3(sg * (hw + 0.02 + w1), top - drop, t1 * hd * 1.01)
				d = Vector3(sg * (hw + 0.02 + w0), top - drop, t0 * hd * 1.01)
			var shade := col.darkened(0.12 + 0.12 * (0.5 + 0.5 * sin(t0 * L * 22.0)))
			Geo.face4(st, a, b, c, d, Vector3(0, top - drop * 0.5, 0), shade)
			Geo.face4(st, a, b, c, d, Vector3(0, top - drop * 0.5, 0) + (a - Vector3(0, top, 0)) * 3.0, shade.darkened(0.3))
	# spetsduken mitt på: oval, vit, med en rad hål (mörka prickar) runt kanten
	F.oval(st, Vector3(0, top + 0.002, 0), 0.24, 0.16, [Vector2(0.0, 0.0), Vector2(0.0015, 0.0), Vector2(0.0015, 0.158)], Color(0.9, 0.88, 0.82), 40)


## Skrivbord med lådhurtsar, mittlåda, skrivunderlägg, mässingslampa och bläckhorn.
static func _desk(S: Dictionary, glass: bool) -> void:
	var wd: SurfaceTool = S["gloss"]
	var wood := Color(0.3, 0.17, 0.09)
	var hw := 0.6
	var hd := 0.33
	var top := 0.76
	F.cushion(wd, Vector3(0, top - 0.015, 0), Vector3(hw + 0.02, 0.015, hd + 0.02), 0.006, {"col": wood, "dens": 6.0})
	# skrivunderlägg av grönt läder med mörkare kant
	Geo.box(S["cloth"], Vector3(0, top + 0.002, 0.04), Vector3(0.3, 0.0025, 0.2), Color(0.2, 0.32, 0.22))
	for sx: float in [-1.0, 1.0]:
		Geo.box(S["cloth"], Vector3(sx * 0.3, top + 0.004, 0.04), Vector3(0.025, 0.004, 0.205), Color(0.22, 0.12, 0.07))
	var pw := 0.2
	for sx: float in [-1.0, 1.0]:
		var px := sx * (hw - pw)
		# hurts: stomme, sockel, tre lådor med fyllningar och mässingshandtag
		Geo.box(wd, Vector3(px, (top - 0.03) * 0.5 + 0.04, 0), Vector3(pw, (top - 0.03) * 0.5 - 0.04, hd), wood)
		Geo.box(wd, Vector3(px, 0.03, 0), Vector3(pw + 0.012, 0.03, hd + 0.012), wood.darkened(0.15))
		for k in 3:
			var y0 := 0.08 + float(k) * 0.205
			var dc := Vector3(px, y0 + 0.095, hd + 0.004)
			F.panel(wd, dc, pw - 0.02, 0.09, wood.lightened(0.03), 0.025, 0.006)
			_ring_pull(S, dc + Vector3(0, 0.02, 0.015))
		# sidorna: fyllning
		for side: float in [-1.0, 1.0]:
			var sxp := px + side * pw
			if side * sx < 0.0:
				continue
			var bas := Basis(Vector3.UP, side * PI * 0.5)
			var c := Vector3(sxp + side * 0.004, top * 0.5, 0)
			var pnl := Geo.begin()
			F.panel(pnl, Vector3.ZERO, hd - 0.03, top * 0.5 - 0.1, wood.lightened(0.03), 0.05, 0.008)
			var arr := pnl.commit_to_arrays()
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var colsv: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			for i in verts.size():
				wd.set_normal(bas * norms[i])
				wd.set_color(colsv[i])
				wd.set_uv(Vector2(verts[i].x, verts[i].y))
				wd.add_vertex(c + bas * verts[i])
	# mittlåda
	Geo.box(wd, Vector3(0, top - 0.07, 0), Vector3(hw - 2.0 * pw, 0.04, hd), wood)
	F.panel(wd, Vector3(0, top - 0.07, hd + 0.004), hw - 2.0 * pw - 0.02, 0.035, wood.lightened(0.03), 0.015, 0.004)
	F.ball(S["brass"], Vector3(0, top - 0.07, hd + 0.02), 0.01, Color.WHITE, 8)
	# ryggpanel mellan hurtsarna (knäutrymmet)
	Geo.box(wd, Vector3(0, top * 0.5, -hd + 0.01), Vector3(hw - 2.0 * pw, top * 0.5 - 0.06, 0.008), wood.darkened(0.1))
	# mässingslampa: rund fot, böjd hals, klockformad skärm
	var br: SurfaceTool = S["brass"]
	var W := Color.WHITE
	var lb := Vector3(-0.36, top, -0.14)
	F.lathe(br, lb, lb + Vector3(0, 0.04, 0), [Vector2(0, 0.085), Vector2(0.2, 0.088), Vector2(0.4, 0.07), Vector2(0.7, 0.03), Vector2(1, 0.016)], W, 22)
	var neck: Array = []
	for k in 9:
		var t := float(k) / 8.0
		neck.append(lb + Vector3(sin(t * 1.4) * 0.12, 0.04 + t * 0.34 - t * t * 0.04, sin(t * 1.4) * 0.04))
	F.rod(br, neck, 0.008, W, 8)
	var hc: Vector3 = neck[8]
	F.ball(br, hc, 0.016, W, 10)
	var sc := hc + Vector3(0.06, -0.06, 0.03)
	if glass:
		F.lathe(br, sc + Vector3(0, 0.02, 0), sc + Vector3(0, 0.055, 0),
			[Vector2(0, 0.022), Vector2(0.7, 0.021), Vector2(1, 0.011)], W, 18)
		F.lathe(S["porc"], sc + Vector3(0, -0.068, 0), sc + Vector3(0, 0.025, 0),
			[Vector2(0, 0.11), Vector2(0.14, 0.108), Vector2(0.37, 0.085), Vector2(0.72, 0.048), Vector2(1, 0.018)], W, 28, false, false)
	else:
		F.lathe(br, sc + Vector3(0, -0.07, 0), sc + Vector3(0, 0.05, 0), [Vector2(0, 0.11), Vector2(0.08, 0.108), Vector2(0.4, 0.075), Vector2(0.75, 0.04), Vector2(0.9, 0.022), Vector2(1, 0.012)], W, 24, false)
		F.lathe(S["porc"], sc + Vector3(0, -0.068, 0), sc + Vector3(0, 0.045, 0), [Vector2(0, 0.105), Vector2(0.4, 0.07), Vector2(0.75, 0.036), Vector2(1, 0.015)], W, 24, false, true)
	F.rod(br, [hc, sc + Vector3(0, 0.05, 0)], 0.006, W, 6)
	F.ball(S["gloss"] if glass else S["porc"], sc + Vector3(0, -0.03, 0), 0.028, Color(0.97, 0.92, 0.8) if glass else W, 10)
	# bläckhorn i glas och en penna, ett papper på underlägget
	F.lathe(S["gloss"], Vector3(0.38, top, -0.15), Vector3(0.38, top + 0.06, -0.15), [Vector2(0, 0.04), Vector2(0.7, 0.04), Vector2(0.8, 0.02), Vector2(1, 0.018)], Color(0.15, 0.18, 0.2), 6)
	F.ball(br, Vector3(0.38, top + 0.065, -0.15), 0.02, W, 10, 0.5)
	F.rod(wd, [Vector3(0.3, top + 0.008, 0.0), Vector3(0.44, top + 0.008, -0.05)], 0.004, Color(0.05, 0.05, 0.05), 6)
	Geo.box(S["cloth"], Vector3(0.05, top + 0.006, 0.06), Vector3(0.105, 0.0008, 0.148), Color(0.9, 0.87, 0.78), Basis(Vector3.UP, 0.15))


## Mässingshandtag: rosett och en hängande bygel.
static func _ring_pull(S: Dictionary, c: Vector3) -> void:
	var br: SurfaceTool = S["brass"]
	F.lathe(br, c + Vector3(0, 0, -0.012), c + Vector3(0, 0, -0.004), [Vector2(0, 0.022), Vector2(1, 0.015)], Color.WHITE, 12)
	var pts: Array = []
	for k in 9:
		var a := PI * float(k) / 8.0
		pts.append(c + Vector3(-cos(a) * 0.035, -sin(a) * 0.028, -0.002))
	F.rod(br, pts, 0.0035, Color.WHITE, 6)
	for sx: float in [-1.0, 1.0]:
		F.ball(br, c + Vector3(sx * 0.035, 0, -0.006), 0.006, Color.WHITE, 6)


## Nattduksbord: låda, lucka, öppen hylla, svarvade ben och en bordslampa med veckad skärm.
static func _nightstand(S: Dictionary) -> void:
	var wd: SurfaceTool = S["gloss"]
	var wood := Color(0.42, 0.25, 0.12)
	var hw := 0.21
	var hd := 0.18
	var top := 0.72
	F.cushion(wd, Vector3(0, top - 0.012, 0), Vector3(hw + 0.015, 0.012, hd + 0.015), 0.005, {"col": wood, "dens": 6.0})
	# stomme
	var y0 := 0.16
	Geo.box(wd, Vector3(0, (top - 0.024 + y0) * 0.5, 0), Vector3(hw, (top - 0.024 - y0) * 0.5, hd), wood)
	Geo.box(wd, Vector3(0, y0 - 0.008, 0), Vector3(hw + 0.008, 0.01, hd + 0.008), wood.darkened(0.1))
	# låda överst, lucka under
	F.panel(wd, Vector3(0, top - 0.08, hd + 0.003), hw - 0.015, 0.045, wood.lightened(0.04), 0.012, 0.004)
	F.ball(S["brass"], Vector3(0, top - 0.08, hd + 0.016), 0.009, Color.WHITE, 8)
	F.panel(wd, Vector3(0, (top - 0.14 + y0) * 0.5, hd + 0.003), hw - 0.015, (top - 0.14 - y0) * 0.5 - 0.01, wood.lightened(0.04), 0.04, 0.008)
	F.lathe(wd, Vector3(hw - 0.05, 0.38, hd + 0.003), Vector3(hw - 0.05, 0.38, hd + 0.025), [Vector2(0, 0.006), Vector2(0.5, 0.005), Vector2(0.8, 0.011), Vector2(1, 0.008)], wood.darkened(0.15), 10)
	# nyckelskylt
	Geo.box(S["brass"], Vector3(hw - 0.05, 0.42, hd + 0.005), Vector3(0.008, 0.014, 0.002), Color.WHITE)
	# svarvade ben
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var b := Vector3(sx * (hw - 0.02), 0, sz * (hd - 0.02))
			F.lathe(wd, b, b + Vector3(0, y0 - 0.015, 0), [Vector2(0, 0.012), Vector2(0.2, 0.016), Vector2(0.4, 0.022), Vector2(0.6, 0.016), Vector2(0.8, 0.02), Vector2(1, 0.02)], wood, 10)
	# en duk under lampan
	var lace := Color(0.93, 0.91, 0.85)
	F.sheet(S["cloth"], func(u: float, w: float) -> Vector3:
		var r := u * 0.13
		return Vector3(cos(w * TAU) * r, top + 0.002, sin(w * TAU) * r + 0.0),
		10, 48, func(u: float, w: float) -> Color:
			var ri := int(u * 10.0)
			var ai := int(w * 48.0)
			if ri == 9 and ai % 2 == 0:
				return Color(0, 0, 0, 0)
			if (ri == 6 or ri == 3) and ai % 3 == 0:
				return Color(0, 0, 0, 0)
			return lace,
		func(_u: float, _w: float) -> Vector3: return Vector3.UP)
	# bordslampa: porslinsfot med blommålning, mässingshals, veckad skärm med frans
	var lc := Vector3(0.02, top + 0.004, -0.03)
	F.lathe(S["porc"], lc, lc + Vector3(0, 0.2, 0), [Vector2(0, 0.055), Vector2(0.06, 0.06), Vector2(0.12, 0.045), Vector2(0.3, 0.06),
		Vector2(0.55, 0.075), Vector2(0.75, 0.06), Vector2(0.9, 0.025), Vector2(1, 0.018)], Color.WHITE, 18)
	var br: SurfaceTool = S["brass"]
	F.lathe(br, lc + Vector3(0, 0.2, 0), lc + Vector3(0, 0.3, 0), [Vector2(0, 0.016), Vector2(0.2, 0.01), Vector2(0.8, 0.008), Vector2(1, 0.014)], Color.WHITE, 10)
	F.ball(S["porc"], lc + Vector3(0, 0.33, 0), 0.028, Color.WHITE, 10)
	var shade := Color(0.9, 0.78, 0.66)
	F.pleated_shade(S["cloth"], lc + Vector3(0, 0.25, 0), 0.17, 0.16, 0.08, 20, 0.035, shade, shade.lightened(0.15))
	var fr: Array = []
	for k in 41:
		var a := TAU * float(k) / 40.0
		fr.append(lc + Vector3(cos(a) * 0.162, 0.255, sin(a) * 0.162))
	for k in 40:
		F.fringe(S["cloth"], fr[k], fr[k + 1], Vector3.ZERO, 0.035, shade.darkened(0.1), 4)
