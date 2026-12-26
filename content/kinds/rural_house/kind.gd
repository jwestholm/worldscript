extends RefCounted
## Svenskt landsbygdshus (bostadshus, ladugård, bod, garage) ur en grundplan. Grundplanens minsta omslutande
## rektangel blir huset: stående panel på väggarna, vita knutbrädor, vindskivor och foder, spröjsade fönster med
## glas (tända när det är mörkt), dörr med trappsten, sadeltak av falsad plåt med undersida och nockplåt,
## stengrund och skorsten. Ladugårdar och bodar får stora portar med vitt kryss och få, små fönster.
## Entitetens y = markens lägsta punkt under huset; grunden går ner i marken på uppsidan.

const Geo = preload("res://engine/presentation/geo.gd")
const SIDING = preload("res://content/kinds/rural_house/siding.gdshader")
const GLASS = preload("res://content/kinds/rural_house/glass.gdshader")
const ROOF = preload("res://content/kinds/building_shell/roof.gdshader")

const FACADES := {"red": Color(0.47, 0.12, 0.08), "white": Color(0.9, 0.89, 0.85), "yellow": Color(0.85, 0.7, 0.42),
	"grey": Color(0.63, 0.65, 0.62), "raw": Color(0.55, 0.53, 0.5)}
const ROOFS := [Color(0.22, 0.23, 0.24), Color(0.36, 0.12, 0.09), Color(0.56, 0.6, 0.58), Color(0.15, 0.15, 0.16)]
const DOORS := [Color(0.24, 0.32, 0.27), Color(0.35, 0.22, 0.14), Color(0.22, 0.3, 0.42), Color(0.9, 0.89, 0.85), Color(0.45, 0.13, 0.1)]
const WHITE := Color(0.92, 0.91, 0.87)
const BARNLIKE := ["barn", "farm_auxiliary", "shed", "garage", "garages", "stable", "cowshed", "sty", "hut", "storage", "outbuilding", "boathouse", "carport"]


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var sw := Geo.begin()
	var st := Geo.begin()
	var sg := Geo.begin()
	var sr := Geo.begin()
	var ss := Geo.begin()
	var dk := float(style.get("dark")) if style.get("dark") != null else 0.0
	for b: Dictionary in p.get("b", []):
		_house(b, sw, st, sg, sr, ss, dk)
	var mesh := ArrayMesh.new()
	var wm := ShaderMaterial.new()
	wm.shader = SIDING
	Geo.commit(sw, mesh, wm, "walls")
	var tm := StandardMaterial3D.new()
	tm.vertex_color_use_as_albedo = true
	tm.roughness = 0.75
	Geo.commit(st, mesh, tm, "trim")
	var gm := ShaderMaterial.new()
	gm.shader = GLASS
	gm.set_shader_parameter("lit_strength", 2.2 * clampf((dk - 0.2) * 1.6, 0.0, 1.0))
	Geo.commit(sg, mesh, gm, "glass")
	var rm := ShaderMaterial.new()
	rm.shader = ROOF
	rm.set_shader_parameter("metal", 1.0)
	Geo.commit(sr, mesh, rm, "roof")
	var sm := StandardMaterial3D.new()
	sm.vertex_color_use_as_albedo = true
	sm.roughness = 0.95
	Geo.commit(ss, mesh, sm, "stone")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var root := Node3D.new()
	root.add_child(mi)
	return root


## Minsta omslutande rektangel: [mitt, långa axelns riktning, halv längd, halv bredd].
static func obb(pts: PackedVector2Array) -> Array:
	var best: Array = []
	var best_a := INF
	for i in pts.size():
		var d := pts[(i + 1) % pts.size()] - pts[i]
		if d.length() < 0.3:
			continue
		var u := d.normalized()
		var v := Vector2(-u.y, u.x)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q in pts:
			var a := Vector2(q.dot(u), q.dot(v))
			lo = Vector2(minf(lo.x, a.x), minf(lo.y, a.y))
			hi = Vector2(maxf(hi.x, a.x), maxf(hi.y, a.y))
		var ar := (hi.x - lo.x) * (hi.y - lo.y)
		if ar < best_a:
			best_a = ar
			var m := (lo + hi) * 0.5
			var hl := (hi.x - lo.x) * 0.5
			var hw := (hi.y - lo.y) * 0.5
			if hw > hl:
				best = [u * m.x + v * m.y, v, hw, hl]
			else:
				best = [u * m.x + v * m.y, u, hl, hw]
	return best


func _house(b: Dictionary, sw: SurfaceTool, st: SurfaceTool, sg: SurfaceTool, sr: SurfaceTool, ss: SurfaceTool, dk: float) -> void:
	var pts := PackedVector2Array()
	var fl: Array = b.get("p", [])
	for qi in range(0, fl.size() - 1, 2):
		pts.append(Vector2(float(fl[qi]), float(fl[qi + 1])))
	if pts.size() < 3:
		return
	var box := obb(pts)
	if box.is_empty():
		return
	var r := Geo.stream(int(b.get("s", 1)) * 7919 + 13)
	var t := String(b.get("t", "house"))
	var hl: float = box[2]
	var hw: float = box[3]
	var barn := t in BARNLIKE
	var big := hl * hw * 4.0 > 90.0
	# färg: given, annars efter hustyp (lador nästan alltid faluröda)
	var fac := String(b.get("facade", ""))
	if fac == "" or not FACADES.has(fac):
		var x := r.f()
		if barn:
			fac = "red" if x < 0.82 else "raw"
		else:
			fac = "red" if x < 0.42 else ("white" if x < 0.68 else ("yellow" if x < 0.86 else "grey"))
	var col: Color = FACADES[fac]
	if b.has("c"):
		col = Color.html(String(b["c"]))
	col.a = 1.0 if fac == "raw" else r.rng(0.0, 0.12)
	var rcol: Color = ROOFS[int(r.f() * ROOFS.size()) % ROOFS.size()]
	if b.has("rc"):
		rcol = Color.html(String(b["rc"]))
	rcol.a = 0.6
	var lv := int(b.get("lv", 1))
	var two := not barn and (lv >= 2 or float(b.get("h", 0.0)) >= 6.0) and hw > 2.8
	var ph := 0.25 if barn else 0.5
	var wh := (5.3 if two else 2.75) if not barn else (4.2 if big else 2.5)
	var top := ph + wh
	var pitch := 0.85 if barn else 0.72
	var rise := hw * pitch
	var f := {"c": box[0], "u": box[1], "v": Vector2(-(box[1] as Vector2).y, (box[1] as Vector2).x)}
	# grund
	Geo.box(ss, _p(f, 0, -0.6 + (ph + 0.6) * 0.5, 0), Vector3(hl + 0.06, (ph + 0.6) * 0.5, hw + 0.06), Color(0.46, 0.45, 0.43), _basis(f))
	# väggar (långsidor och gavlar) och gavelspetsar
	for sgn: float in [-1.0, 1.0]:
		_wall(sw, f, Vector2(0, sgn * hw), Vector2(sgn * 0.0, sgn), hl, ph, top, col)
		_wall(sw, f, Vector2(sgn * hl, 0), Vector2(sgn, 0), hw, ph, top, col)
		var n := _d(f, Vector2(sgn, 0))
		Geo.tri(sw, _p(f, sgn * hl, top, -hw), _p(f, sgn * hl, top, hw), _p(f, sgn * hl, top + rise, 0), n, col, 1.0)
	# knutbrädor
	for sa: float in [-1.0, 1.0]:
		for sb: float in [-1.0, 1.0]:
			Geo.box(st, _p(f, sa * hl, (ph + top) * 0.5, sb * hw), Vector3(0.08, (top - ph) * 0.5, 0.08), WHITE, _basis(f))
	# takfotsbräda och gavlarnas vindskivor
	var oe := 0.45
	var og := 0.35
	for sgn: float in [-1.0, 1.0]:
		Geo.box(st, _p(f, 0, top - 0.12, sgn * (hw + 0.02)), Vector3(hl + 0.04, 0.12, 0.03), WHITE, _basis(f))
		for sb: float in [-1.0, 1.0]:
			var a0 := _p(f, sgn * (hl + og), top - oe * pitch, sb * (hw + oe))
			var a1 := _p(f, sgn * (hl + og), top + rise + 0.02, 0)
			var mid := (a0 + a1) * 0.5
			var dir := (a1 - a0).normalized()
			var side := _d(f, Vector2(sgn, 0))
			Geo.box(st, mid - Vector3(0, 0.08, 0), Vector3(0.025, 0.1, (a1 - a0).length() * 0.5 + 0.05), WHITE, Basis(side, dir.cross(side), dir).orthonormalized())
	# tak: två fall med undersida, nockplåt
	for sgn: float in [-1.0, 1.0]:
		var eave := _p(f, 0, top - oe * pitch, sgn * (hw + oe))
		var ridge := _p(f, 0, top + rise, 0)
		var c := (eave + ridge) * 0.5
		var along := _d(f, Vector2(1, 0)) * (hl + og)
		var up := (ridge - eave) * 0.5
		if along.cross(up).y < 0.0:
			along = -along
		Geo.quad(sr, c + Vector3(0, 0.04, 0), along, up, rcol, 1.0)
		Geo.quad(st, c - Vector3(0, 0.02, 0), -along, up, Color(0.3, 0.27, 0.24), 0.0)
	Geo.box(sr, _p(f, 0, top + rise + 0.05, 0), Vector3(hl + og, 0.05, 0.12), rcol.darkened(0.1), _basis(f))
	# skorsten
	if not barn:
		var ca := r.rng(-hl * 0.35, hl * 0.35)
		var ccol := WHITE.darkened(0.08) if r.f() < 0.6 else Color(0.5, 0.22, 0.16)
		Geo.box(st, _p(f, ca, top + rise + 0.3, 0.0), Vector3(0.28, 1.0, 0.28), ccol, _basis(f))
		Geo.box(st, _p(f, ca, top + rise + 1.34, 0.0), Vector3(0.34, 0.04, 0.34), Color(0.18, 0.18, 0.18), _basis(f))
	# fönster och dörrar
	var front := 1.0 if r.f() < 0.5 else -1.0
	var storeys := 2 if two else 1
	var lit_share := lerpf(0.0, 0.55, clampf(dk, 0.0, 1.0))
	for sgn: float in [-1.0, 1.0]:
		var wl := 2.0 * hl
		var nwin := 0 if barn and not big else int(floor((wl - 1.4) / (3.2 if barn else 2.3)))
		for s: int in storeys:
			var sill := ph + 0.85 + s * 2.65
			for i: int in nwin:
				var a := -hl + wl * (float(i) + 0.5) / float(nwin)
				if s == 0 and sgn == front and not barn and absf(a) < 1.2:
					continue
				if barn:
					_window(st, sg, f, a, ph + wh - 1.2, sgn, hw, 0.7, 0.5, 0.0, false)
				else:
					_window(st, sg, f, a, sill, sgn, hw, 0.95, 1.25, 1.0 if r.f() < lit_share else 0.0, true)
		if not barn:
			# gavlar: ett eller två fönster per våning, ett vindsfönster i spetsen
			var ng := 2 if hw > 3.5 else 1
			for s: int in storeys:
				for i: int in ng:
					var bb := -hw + 2.0 * hw * (float(i) + 0.5) / float(ng)
					_window_g(st, sg, f, bb, ph + 0.85 + s * 2.65, sgn, hl, 0.9, 1.2, 1.0 if r.f() < lit_share else 0.0)
			if rise > 1.6:
				_window_g(st, sg, f, 0.0, top + 0.35, sgn, hl, 0.7, 0.8, 0.0)
	if barn:
		_barn_door(st, f, 0.0, front, hw, ph, minf(wh - 0.4, 3.0), minf(3.2, hl * 1.2), col)
	else:
		_door(st, f, 0.0, front, hw, ph, DOORS[int(r.f() * DOORS.size()) % DOORS.size()])


static func _p(f: Dictionary, a: float, y: float, b: float) -> Vector3:
	var c: Vector2 = f["c"]
	var u: Vector2 = f["u"]
	var v: Vector2 = f["v"]
	var q := c + u * a + v * b
	return Vector3(q.x, y, q.y)


static func _d(f: Dictionary, ab: Vector2) -> Vector3:
	var u: Vector2 = f["u"]
	var v: Vector2 = f["v"]
	var q := u * ab.x + v * ab.y
	return Vector3(q.x, 0, q.y)


static func _basis(f: Dictionary) -> Basis:
	var x := _d(f, Vector2(1, 0))
	var z := _d(f, Vector2(0, 1))
	return Basis(x, Vector3.UP, z)


## En vägg vid läget at (a, b) med utåtriktning n (i husets axlar), halv längd hl.
static func _wall(sw: SurfaceTool, f: Dictionary, at: Vector2, n: Vector2, hlen: float, y0: float, y1: float, col: Color) -> void:
	var nn := _d(f, n)
	var along := Vector3.UP.cross(nn).normalized() * hlen
	Geo.quad(sw, _p(f, at.x, (y0 + y1) * 0.5, at.y), along, Vector3(0, (y1 - y0) * 0.5, 0), col, 1.0)


## Fönster på en långsida (sgn = vilken) vid a, med foder, spröjs, bleck och glas.
static func _window(st: SurfaceTool, sg: SurfaceTool, f: Dictionary, a: float, sill: float, sgn: float, hw: float, w: float, h: float, lit: float, crown: bool) -> void:
	_win_at(st, sg, _p(f, a, sill + h * 0.5, sgn * hw), _d(f, Vector2(0, sgn)), w, h, lit, crown)


static func _window_g(st: SurfaceTool, sg: SurfaceTool, f: Dictionary, bb: float, sill: float, sgn: float, hl: float, w: float, h: float, lit: float) -> void:
	_win_at(st, sg, _p(f, sgn * hl, sill + h * 0.5, bb), _d(f, Vector2(sgn, 0)), w, h, lit, true)


static func _win_at(st: SurfaceTool, sg: SurfaceTool, c: Vector3, n: Vector3, w: float, h: float, lit: float, crown: bool) -> void:
	var side := Vector3.UP.cross(n).normalized()
	var bs := Basis(side, Vector3.UP, n)
	var gc := Color(0.4, 0.45, 0.5, lit)
	Geo.quad(sg, c + n * 0.015, side * (w * 0.5), Vector3(0, h * 0.5, 0), gc)
	var ft := 0.075
	Geo.box(st, c + n * 0.04 + side * (w * 0.5 + ft * 0.5), Vector3(ft * 0.5, h * 0.5 + ft, 0.03), WHITE, bs)
	Geo.box(st, c + n * 0.04 - side * (w * 0.5 + ft * 0.5), Vector3(ft * 0.5, h * 0.5 + ft, 0.03), WHITE, bs)
	Geo.box(st, c + n * 0.04 + Vector3(0, h * 0.5 + ft * 0.5, 0), Vector3(w * 0.5 + ft, ft * 0.5, 0.03), WHITE, bs)
	Geo.box(st, c + n * 0.06 - Vector3(0, h * 0.5 + 0.03, 0), Vector3(w * 0.5 + ft + 0.03, 0.025, 0.07), WHITE, bs) # bleck
	if crown:
		Geo.box(st, c + n * 0.06 + Vector3(0, h * 0.5 + ft + 0.05, 0), Vector3(w * 0.5 + ft + 0.06, 0.035, 0.06), WHITE, bs)
	# bågar: mittpost och spröjs (två lufter, tre rutor höjdled)
	Geo.box(st, c + n * 0.03, Vector3(0.025, h * 0.5, 0.02), WHITE, bs)
	for k: float in [-1.0 / 6.0, 1.0 / 6.0]:
		Geo.box(st, c + n * 0.028 + Vector3(0, h * k * 2.0, 0), Vector3(w * 0.5, 0.012, 0.012), WHITE, bs)


static func _door(st: SurfaceTool, f: Dictionary, a: float, sgn: float, hw: float, ph: float, dcol: Color) -> void:
	var n := _d(f, Vector2(0, sgn))
	var side := Vector3.UP.cross(n).normalized()
	var bs := Basis(side, Vector3.UP, n)
	var c := _p(f, a, ph + 1.03, sgn * hw)
	Geo.box(st, c + n * 0.02, Vector3(0.5, 1.03, 0.03), dcol, bs)
	for k: float in [-1.0, 1.0]:
		Geo.box(st, c + n * 0.04 + side * 0.08 * k + Vector3(0, 0.45, 0), Vector3(0.14, 0.3, 0.012), dcol.lightened(0.08), bs)
		Geo.box(st, c + n * 0.04 + side * 0.08 * k - Vector3(0, 0.4, 0), Vector3(0.14, 0.35, 0.012), dcol.lightened(0.08), bs)
		Geo.box(st, c + n * 0.05 + side * (0.56 * k), Vector3(0.06, 1.1, 0.035), WHITE, bs)
	Geo.box(st, c + n * 0.08 + Vector3(0, 1.16, 0), Vector3(0.7, 0.05, 0.09), WHITE, bs)
	Geo.box(st, c + Vector3(0, -0.06, 0) + Vector3(0, -0.8, 0), Vector3(0.05, 0.05, 0.05), Color(0.2, 0.2, 0.2), bs) # tröskel (gömd)
	# trappa av sten: två steg ner till marken
	var stc := Color(0.5, 0.49, 0.46)
	Geo.box(st, _p(f, a, ph * 0.5 - 0.3, sgn * (hw + 0.45)), Vector3(0.8, ph * 0.5 + 0.3, 0.45), stc, bs)
	Geo.box(st, _p(f, a, ph * 0.25 - 0.3, sgn * (hw + 1.1)), Vector3(0.7, ph * 0.25 + 0.3, 0.25), stc.darkened(0.05), bs)


static func _barn_door(st: SurfaceTool, f: Dictionary, a: float, sgn: float, hw: float, ph: float, h: float, w: float, col: Color) -> void:
	var n := _d(f, Vector2(0, sgn))
	var side := Vector3.UP.cross(n).normalized()
	var bs := Basis(side, Vector3.UP, n)
	var c := _p(f, a, ph + h * 0.5, sgn * hw)
	var dc := col
	dc.a = 1.0
	Geo.box(st, c + n * 0.03, Vector3(w * 0.5, h * 0.5, 0.03), dc.darkened(0.06), bs)
	Geo.box(st, c + n * 0.07, Vector3(0.04, h * 0.5, 0.02), WHITE, bs)
	for k: float in [-1.0, 1.0]:
		Geo.box(st, c + n * 0.07 + side * (w * 0.5 * k), Vector3(0.06, h * 0.5 + 0.06, 0.03), WHITE, bs)
		# vitt kryss i varje dörrhalva
		var hc: Vector3 = c + n * 0.075 + side * (w * 0.25 * k)
		var dl := Vector2(w * 0.5, h).length() * 0.5
		var ang := atan2(h, w * 0.5)
		for sd: float in [-1.0, 1.0]:
			var bx := Basis(n, sd * ang) * bs
			Geo.box(st, hc, Vector3(dl, 0.05, 0.015), WHITE, bx)
	Geo.box(st, c + n * 0.08 + Vector3(0, h * 0.5 + 0.06, 0), Vector3(w * 0.5 + 0.1, 0.06, 0.03), WHITE, bs)
	# ramp av jord och sten
	Geo.box(st, _p(f, a, ph * 0.5 - 0.3, sgn * (hw + 0.7)), Vector3(w * 0.5 + 0.2, ph * 0.5 + 0.3, 0.7), Color(0.42, 0.4, 0.36), bs)
