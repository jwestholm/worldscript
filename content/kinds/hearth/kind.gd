extends RefCounted
## Eldstäder i prästgården (lokalt -z = väggen, origo på golvet mitt under):
## 0 rund vit kakelugn (~2,3 m): sockel, kakel i rader med speglar, frieser och gesimser, kupol och knopp,
##   mässingsluckor (eldlucka i två flyglar med luftrosetter, asklucka), spjällvred och en eldstadsplåt på golvet.
## 1 rundvälvd öppen spis av gråsten (~1,4 m): kalkputsad natursten, sot ur valvet, svart eldstad med aska,
##   eldbockar och halvbrända vedträn, en stenhäll framför.
## 2 svart gjutjärnsspis (vedspis): spishäll med ringar, eldlucka, asklucka och ugn med termometer,
##   förkromad handduksstång runt, varmhylla bak och rökrör in i väggen.

const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const TILE = preload("res://content/kinds/hearth/tile.gdshader")
const STONE = preload("res://content/kinds/hearth/stone.gdshader")

const R_TILE := 0.36 # kakelugnens kakelradie (kakelbredden räknas på den)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 2)
	var cond := snappedf(clampf(float(p.get("condition", 0.5)), 0.0, 1.0), 0.1)
	var gl: Array = p.get("glaze", [0.93, 0.92, 0.87])
	var glaze := Color(float(gl[0]), float(gl[1]), float(gl[2]))
	var mesh: ArrayMesh = style.cached("hearth:%d:%.1f:%s" % [v, cond, glaze.to_html(false)], func() -> ArrayMesh:
		match v:
			0: return _stove(cond, style, glaze)
			1: return _fireplace(cond, style)
		return _range(cond, style))
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_instance_shader_parameter("seed", float(absi(hash(String(e.get("id", "")))) % 1000) * 0.37)
	root.add_child(mi)
	return root


# ---------------------------------------------------------------- kakelugnen

## Svarvad kakelyta med UV (båglängd, y) och UV2 (läge + radhöjd, radernas början) för tile.gdshader.
static func _tiles(st: SurfaceTool, prof: Array, mode: int, th: float, y0: float, col: Color, seg: int = 56) -> void:
	var n := prof.size()
	var n2: Array = []
	for i in n - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		n2.append(Vector2(float(b[0]) - float(a[0]), -(float(b[1]) - float(a[1]))).normalized())
	var lc := col.srgb_to_linear()
	var uv2 := Vector2(float(mode) + th, y0)
	for i in n - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		var ni: Vector2 = n2[i]
		var na := ni
		var nb := ni
		if i > 0 and (n2[i - 1] as Vector2).dot(ni) > 0.7:
			na = ((n2[i - 1] as Vector2) + ni).normalized()
		if i < n - 2 and (n2[i + 1] as Vector2).dot(ni) > 0.7:
			nb = ((n2[i + 1] as Vector2) + ni).normalized()
		for k in seg:
			var a0 := TAU * float(k) / float(seg)
			var a1 := TAU * float(k + 1) / float(seg)
			var q := [[a0, a, na], [a1, a, na], [a1, b, nb], [a0, a, na], [a1, b, nb], [a0, b, nb]]
			for e: Array in q:
				var ang: float = e[0]
				var pr: Array = e[1]
				var nn: Vector2 = e[2]
				var r := float(pr[1])
				st.set_normal(Vector3(sin(ang) * nn.x, nn.y, -cos(ang) * nn.x))
				st.set_color(lc)
				st.set_uv(Vector2(ang * R_TILE, float(pr[0])))
				st.set_uv2(uv2)
				st.add_vertex(Vector3(sin(ang) * r, float(pr[0]), -cos(ang) * r))


static func _stove(cond: float, style: Object, glaze: Color = Color(0.93, 0.92, 0.87)) -> ArrayMesh:
	var parts := PG.Parts.new()
	var tl := parts.get_st("tile")
	var br := parts.get_st("brass")
	var ir := parts.get_st("iron")
	var white := Color.WHITE
	# NB: i _tiles är profilpunkterna [y, r]
	_tiles(tl, [[0.0, 0.418], [0.075, 0.418], [0.082, 0.41], [0.095, 0.404], [0.108, 0.39], [0.12, 0.375], [0.13, 0.362]], 2, 0.5, 0.0, glaze)
	_tiles(tl, [[0.13, 0.362], [1.05, 0.362]], 0, 0.23, 0.13, glaze)
	_tiles(tl, [[1.05, 0.362], [1.056, 0.374], [1.066, 0.38], [1.075, 0.376]], 2, 0.5, 0.0, glaze)
	_tiles(tl, [[1.075, 0.376], [1.165, 0.376]], 1, 0.09, 1.075, glaze)
	_tiles(tl, [[1.165, 0.376], [1.174, 0.39], [1.188, 0.4], [1.2, 0.406], [1.212, 0.398], [1.222, 0.376], [1.23, 0.352]], 2, 0.5, 0.0, glaze)
	_tiles(tl, [[1.23, 0.352], [1.94, 0.352]], 0, 0.2367, 1.23, glaze)
	_tiles(tl, [[1.94, 0.352], [1.946, 0.364], [1.96, 0.37]], 2, 0.5, 0.0, glaze)
	_tiles(tl, [[1.96, 0.37], [2.04, 0.37]], 1, 0.08, 1.96, glaze)
	_tiles(tl, [[2.04, 0.37], [2.05, 0.385], [2.066, 0.398], [2.085, 0.412], [2.1, 0.428], [2.115, 0.434], [2.128, 0.424], [2.134, 0.402],
		[2.15, 0.392], [2.19, 0.37], [2.23, 0.32], [2.26, 0.24], [2.28, 0.14], [2.287, 0.06], [2.29, 0.0]], 2, 0.5, 0.0, glaze, 56)
	# knoppen överst
	_tiles(tl, [[2.285, 0.0], [2.285, 0.055], [2.3, 0.07], [2.325, 0.06], [2.345, 0.035], [2.355, 0.0]], 2, 0.5, 0.0, glaze, 24)
	var fz := 0.362
	# eldluckan: ram, två flyglar med upphöjd kant, spegel och luftrosett, gångjärn och vred
	_door_frame(br, Vector3(0, 0.7, fz), Vector2(0.168, 0.182), white)
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(sx * 0.079, 0.7, fz + 0.022)
		_door_leaf(br, c, Vector2(0.075, 0.165), white)
		_rosette(br, c + Vector3(0, 0.07, 0.008), 0.035, white)
		PG.lathe(br, [[0.59, 0.006], [0.6, 0.007], [0.8, 0.007], [0.81, 0.006]], white, sx * 0.158, fz + 0.022, 8)
	# vredet på högra flygeln och en regel
	Geo.cylinder(br, Vector3(0.012, 0.66, fz + 0.03), Vector3(0.012, 0.66, fz + 0.05), 0.005, 8, white)
	PG.blob(br, Vector3(0.012, 0.66, fz + 0.056), 0.011, white)
	Geo.box(br, Vector3(-0.02, 0.66, fz + 0.034), Vector3(0.03, 0.006, 0.003), white)
	# askluckan
	_door_frame(br, Vector3(0, 0.26, fz), Vector2(0.12, 0.075), white)
	_door_leaf(br, Vector3(0, 0.26, fz + 0.022), Vector2(0.1, 0.055), white)
	_rosette(br, Vector3(0, 0.26, fz + 0.03), 0.03, white)
	# spjällvred uppe (två mässingsknoppar) och en ventilrosett
	for sx: float in [-1.0, 1.0]:
		var x := sx * 0.09
		var z := sqrt(0.352 * 0.352 - x * x)
		Geo.cylinder(br, Vector3(x, 1.82, z - 0.01), Vector3(x, 1.82, z + 0.035), 0.006, 8, white)
		PG.lathe(br, [[-0.016, 0.0], [-0.014, 0.012], [0.0, 0.017], [0.014, 0.012], [0.016, 0.0]].map(func(q: Array) -> Array: return [1.82 + float(q[0]), q[1]]), white, x, z + 0.045, 10)
		Geo.cylinder(br, Vector3(x, 1.82, z - 0.002), Vector3(x, 1.82, z + 0.004), 0.022, 14, white)
	_rosette(br, Vector3(0, 1.55, 0.352 + 0.004), 0.05, white)
	Geo.cylinder(br, Vector3(0, 1.55, 0.346), Vector3(0, 1.55, 0.358), 0.058, 20, white)
	# eldstadsplåten på golvet: halvrund järnplåt med vulstad kant
	var plate: Array = []
	for k in 21:
		var a := PI * float(k) / 20.0
		plate.append(Vector3(cos(a) * 0.42, 0.004, 0.3 + sin(a) * 0.36))
	for k in 20:
		Geo.tri(ir, Vector3(0, 0.004, 0.3), plate[k], plate[k + 1], Vector3.UP, white)
	var rr: Array = []
	for k in 21:
		rr.append(0.004)
	PG.rod(ir, plate, rr, white, 5)
	var mesh := ArrayMesh.new()
	var tm := ShaderMaterial.new()
	tm.shader = TILE
	tm.set_shader_parameter("tile_w", TAU * R_TILE / 10.0)
	tm.set_shader_parameter("age", 0.3 + cond * 0.6)
	parts.commit(mesh, {"tile": tm, "brass": Wear.material(style, "brass", [0.64, 0.48, 0.24], minf(1.0, 0.25 + cond * 0.8)),
		"iron": Wear.material(style, "iron", [0.18, 0.17, 0.16], minf(1.0, cond + 0.2))})
	return mesh


## Luckans ram: en platta som fyller ut mot den runda ugnen bakom.
static func _door_frame(st: SurfaceTool, c: Vector3, half: Vector2, col: Color) -> void:
	Geo.box(st, c + Vector3(0, 0, -0.02), Vector3(half.x, half.y, 0.032), col)
	# profilerad kant
	for s: float in [-1.0, 1.0]:
		Geo.box(st, c + Vector3(0, s * (half.y - 0.006), 0.014), Vector3(half.x, 0.006, 0.004), col)
		Geo.box(st, c + Vector3(s * (half.x - 0.006), 0, 0.014), Vector3(0.006, half.y, 0.004), col)


## En luckflygel: platta, upphöjd kant och en inre spegel.
static func _door_leaf(st: SurfaceTool, c: Vector3, half: Vector2, col: Color) -> void:
	Geo.box(st, c, Vector3(half.x, half.y, 0.004), col)
	# kraftig rundad kant (rör) runt flygeln, en inre fasad spegel och en pärlrad
	var pts: Array = [c + Vector3(-half.x + 0.006, -half.y + 0.006, 0.005), c + Vector3(half.x - 0.006, -half.y + 0.006, 0.005),
		c + Vector3(half.x - 0.006, half.y - 0.006, 0.005), c + Vector3(-half.x + 0.006, half.y - 0.006, 0.005), c + Vector3(-half.x + 0.006, -half.y + 0.006, 0.005)]
	PG.rod(st, pts, [0.0055, 0.0055, 0.0055, 0.0055, 0.0055], col, 6)
	var pc := c + Vector3(0, -half.y * 0.38, 0.004)
	var ph := Vector2(half.x * 0.62, half.y * 0.3)
	Geo.box(st, pc, Vector3(ph.x, ph.y, 0.002), col)
	Geo.box(st, pc + Vector3(0, 0, 0.003), Vector3(ph.x * 0.75, ph.y * 0.7, 0.002), col)
	for k in 5:
		PG.blob(st, c + Vector3(lerpf(-half.x * 0.6, half.x * 0.6, float(k) / 4.0), half.y * 0.02, 0.006), 0.003, col)


## Luftrosett: rund skiva med slitsar och en knopp i mitten.
static func _rosette(st: SurfaceTool, c: Vector3, r: float, col: Color) -> void:
	Geo.cylinder(st, c, c + Vector3(0, 0, 0.005), r, 20, col)
	for k in 8:
		var a := TAU * float(k) / 8.0
		var d := Vector3(cos(a), sin(a), 0)
		Geo.box(st, c + d * r * 0.58 + Vector3(0, 0, 0.006), Vector3(r * 0.3, r * 0.07, 0.0015), col, Basis(Vector3.BACK, a))
	PG.blob(st, c + Vector3(0, 0, 0.01), r * 0.22, col)


# ---------------------------------------------------------------- öppen spis

const FP_W := 0.62
const FP_H := 1.42
const FP_RC := 0.32
const FP_ZF := 0.2
const FP_ZB := -0.42
const FP_OW := 0.34
const FP_YB := 0.08
const FP_SH := 0.42
const FP_DEPTH := 0.44


## Kontur i xy: N punkter jämnt längs båglängden av en polylinje.
static func _resample(pts: Array, n: int) -> Array:
	var lens: Array = [0.0]
	for i in pts.size() - 1:
		lens.append(float(lens[i]) + (pts[i + 1] as Vector2).distance_to(pts[i]))
	var total: float = lens[lens.size() - 1]
	var out: Array = []
	var j := 0
	for k in n:
		var s := total * float(k) / float(n - 1)
		while j < pts.size() - 2 and float(lens[j + 1]) < s:
			j += 1
		var t := (s - float(lens[j])) / maxf(float(lens[j + 1]) - float(lens[j]), 0.0001)
		out.append((pts[j] as Vector2).lerp(pts[j + 1], clampf(t, 0.0, 1.0)))
	return out


static func _outer_contour() -> Array:
	var pts: Array = [Vector2(-FP_W, 0.0)]
	for k in 9:
		var a := PI - PI * 0.5 * float(k) / 8.0
		pts.append(Vector2(-FP_W + FP_RC, FP_H - FP_RC) + Vector2(cos(a), sin(a)) * FP_RC)
	for k in 9:
		var a := PI * 0.5 - PI * 0.5 * float(k) / 8.0
		pts.append(Vector2(FP_W - FP_RC, FP_H - FP_RC) + Vector2(cos(a), sin(a)) * FP_RC)
	pts.append(Vector2(FP_W, 0.0))
	return pts


static func _inner_contour(scale: float = 1.0) -> Array:
	var ow := FP_OW * scale
	var sh := FP_SH * scale
	var pts: Array = [Vector2(-ow, FP_YB)]
	for k in 17:
		var a := PI - PI * float(k) / 16.0
		pts.append(Vector2(0, FP_YB + sh) + Vector2(cos(a) * ow, sin(a) * ow))
	pts.append(Vector2(ow, FP_YB))
	return pts


## Sot ovanför valvet: tätast mitt över öppningen, glesnar uppåt och åt sidorna.
static func _soot(x: float, y: float) -> float:
	var top := FP_YB + FP_SH + FP_OW
	var dy := y - (FP_YB + FP_SH)
	var r := Vector2(x / (FP_OW * 1.05), maxf(dy, 0.0) / (FP_OW * 1.3 + 0.12)).length()
	var near := 1.0 - smoothstep(0.55, 1.1, r)
	return clampf(near * (0.4 + 0.6 * float(y > top - 0.2)) + (1.0 - smoothstep(0.0, 0.06, absf(Vector2(x, maxf(dy, 0.0)).length() - FP_OW))) * 0.5 * float(dy > -0.1), 0.0, 1.0)


static func _bump(x: float, y: float) -> float:
	return (sin(x * 23.0 + y * 7.0) * 0.5 + sin(y * 31.0 - x * 11.0) * 0.3 + sin((x + y) * 57.0) * 0.2) * 0.006


static func _fireplace(cond: float, style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	var front := parts.get_st("front")
	var st := parts.get_st("stone")
	var wood := parts.get_st("wood")
	var ir := parts.get_st("iron")
	var n := 56
	var outer := _resample(_outer_contour(), n)
	var inner := _resample(_inner_contour(), n)
	var m := 6
	# framsidan: band mellan konturerna, ojämnt (stenarna buktar), mjuka normaler
	var grid: Array = []
	for i in n:
		var row: Array = []
		for k in m + 1:
			var t := float(k) / float(m)
			var q: Vector2 = (inner[i] as Vector2).lerp(outer[i], t)
			var z := FP_ZF + (_bump(q.x, q.y) if k > 0 and k < m else 0.0)
			row.append(Vector3(q.x, q.y, z))
		grid.append(row)
	for i in n - 1:
		for k in m:
			var a: Vector3 = grid[i][k]
			var b: Vector3 = grid[i + 1][k]
			var c: Vector3 = grid[i + 1][k + 1]
			var d: Vector3 = grid[i][k + 1]
			for vv: Vector3 in [a, c, b, a, d, c]:
				front.set_color(Color(_soot(vv.x, vv.y), 0, 0))
				front.set_uv(Vector2(vv.x, vv.y))
				front.add_vertex(vv)
	# hörnen nedtill mellan konturerna och stråket under öppningen
	for vv: Vector3 in [Vector3(-FP_W, 0, FP_ZF), Vector3(-FP_OW, FP_YB, FP_ZF), Vector3(-FP_OW, 0, FP_ZF),
			Vector3(FP_W, 0, FP_ZF), Vector3(FP_OW, 0, FP_ZF), Vector3(FP_OW, FP_YB, FP_ZF),
			Vector3(-FP_OW, 0, FP_ZF), Vector3(FP_OW, FP_YB, FP_ZF), Vector3(FP_OW, 0, FP_ZF),
			Vector3(-FP_OW, 0, FP_ZF), Vector3(-FP_OW, FP_YB, FP_ZF), Vector3(FP_OW, FP_YB, FP_ZF)]:
		front.set_color(Color(0, 0, 0))
		front.set_uv(Vector2(vv.x, vv.y))
		front.add_vertex(vv)
	front.index()
	front.generate_normals()
	# sidor och topp: ytterkonturen bakåt till väggen
	var black := Color(0, 0, 0)
	for i in n - 1:
		var a: Vector2 = outer[i]
		var b: Vector2 = outer[i + 1]
		Geo.face4(st, Vector3(a.x, a.y, FP_ZF), Vector3(b.x, b.y, FP_ZF), Vector3(b.x, b.y, FP_ZB), Vector3(a.x, a.y, FP_ZB), Vector3(0, 0.5, 0), Color(_soot(a.x, a.y) * 0.3, 0, 0))
	# eldstaden: tunnel bakåt som smalnar, bakvägg och golv, allt sotsvart
	var deep := _resample(_inner_contour(0.82), n)
	var zi := FP_ZF - FP_DEPTH
	var inside := Color(0, 1, 0)
	for i in n - 1:
		var a: Vector2 = inner[i]
		var b: Vector2 = inner[i + 1]
		var a2: Vector2 = deep[i]
		var b2: Vector2 = deep[i + 1]
		var ctr := Vector3(0, FP_YB + FP_SH * 0.6, FP_ZF - FP_DEPTH * 0.5)
		# framsidan mot öppningens mitt (inåt)
		var p0 := Vector3(a.x, a.y, FP_ZF)
		var p1 := Vector3(b.x, b.y, FP_ZF)
		var p2 := Vector3(b2.x, b2.y, zi)
		var p3 := Vector3(a2.x, a2.y, zi)
		var nrm := (p1 - p0).cross(p3 - p0).normalized()
		if nrm.dot(ctr - p0) < 0.0:
			nrm = -nrm
		Geo.tri(st, p0, p1, p2, nrm, inside)
		Geo.tri(st, p0, p2, p3, nrm, inside)
	var bc := Vector3(0, FP_YB + FP_SH * 0.5, zi)
	for i in n - 1:
		var a2: Vector2 = deep[i]
		var b2: Vector2 = deep[i + 1]
		Geo.tri(st, bc, Vector3(a2.x, a2.y, zi), Vector3(b2.x, b2.y, zi), Vector3.BACK, inside)
	Geo.tri(st, bc, Vector3((deep[n - 1] as Vector2).x, FP_YB, zi), Vector3((deep[0] as Vector2).x, FP_YB, zi), Vector3.BACK, inside)
	Geo.face4(st, Vector3(-FP_OW, FP_YB, FP_ZF), Vector3(FP_OW, FP_YB, FP_ZF), Vector3(FP_OW * 0.82, FP_YB, zi), Vector3(-FP_OW * 0.82, FP_YB, zi), Vector3(0, 0, 0), inside)
	# stenhällen framför: en tjock platta av skiffer
	Geo.box(st, Vector3(0, FP_YB * 0.5, FP_ZF + 0.2), Vector3(FP_OW + 0.18, FP_YB * 0.5, 0.2), Color(0, 0, 1))
	# askan i en låg hög, eldbockar och halvbrända vedträn
	var ash := Color(0.42, 0.4, 0.38)
	var rs := Geo.stream(4711)
	for k in 7:
		PG.blob(wood, Vector3(rs.rng(-0.18, 0.18), FP_YB + 0.0, FP_ZF - rs.rng(0.12, 0.34)), rs.rng(0.05, 0.09), ash.darkened(rs.rng(0.0, 0.3)))
	for sx: float in [-1.0, 1.0]:
		var x := sx * 0.17
		PG.rod(ir, [Vector3(x, FP_YB + 0.02, FP_ZF - 0.36), Vector3(x, FP_YB + 0.09, FP_ZF - 0.12), Vector3(x, FP_YB + 0.1, FP_ZF - 0.04)], [0.009, 0.009, 0.009], Color.WHITE, 6)
		Geo.cylinder(ir, Vector3(x, FP_YB, FP_ZF - 0.04), Vector3(x, FP_YB + 0.17, FP_ZF - 0.04), 0.012, 8, Color.WHITE)
		PG.blob(ir, Vector3(x, FP_YB + 0.19, FP_ZF - 0.04), 0.022, Color.WHITE)
		for sz: float in [-1.0, 1.0]:
			PG.rod(ir, [Vector3(x, FP_YB + 0.05, FP_ZF - 0.04), Vector3(x + sz * 0.05, FP_YB + 0.002, FP_ZF - 0.04)], [0.008, 0.008], Color.WHITE, 5)
	var char_c := Color(0.08, 0.06, 0.05)
	for k in 3:
		var y := FP_YB + 0.11 + float(k == 2) * 0.06
		var x0 := -0.24 + rs.rng(-0.02, 0.02)
		var z0 := FP_ZF - 0.12 - float(k) * 0.1
		var a := Vector3(x0, y, z0 + rs.rng(-0.05, 0.05))
		var b := Vector3(-x0 * rs.rng(0.8, 1.05), y + rs.rng(-0.01, 0.02), z0 - rs.rng(-0.04, 0.06))
		var r := rs.rng(0.04, 0.055)
		Geo.cylinder(wood, a, b, r, 9, char_c.lerp(Color(0.24, 0.17, 0.11), float(k == 2) * 0.5))
		# den förkolnade änden glöder inte längre, bara grå aska i sprickorna
		Geo.cylinder(wood, b, b + (b - a).normalized() * 0.01, r * 0.9, 9, Color(0.35, 0.33, 0.31))
	var mesh := ArrayMesh.new()
	var sm := ShaderMaterial.new()
	sm.shader = STONE
	sm.set_shader_parameter("limewash", 0.5 - cond * 0.3)
	parts.commit(mesh, {"front": sm, "stone": sm, "wood": style.aged_mat("hearth_wood", 0.95), "iron": Wear.material(style, "iron", [0.1, 0.1, 0.1], 0.8)})
	return mesh


# ---------------------------------------------------------------- vedspisen

static func _range(cond: float, style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	var ir := parts.get_st("iron")
	var top := parts.get_st("top")
	var cr := parts.get_st("chrome")
	var w := Color.WHITE
	var hx := 0.43
	var zb := -0.36
	var zf := 0.2
	var zc := (zb + zf) * 0.5
	var hz := (zf - zb) * 0.5
	# ben: korta, svängda, gjutna
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			PG.lathe(ir, [[0.0, 0.034], [0.012, 0.034], [0.02, 0.022], [0.05, 0.026], [0.085, 0.034], [0.1, 0.044]], w, sx * (hx - 0.04), zc + sz * (hz - 0.04), 10)
	# kroppen med sockellist och en kraftig överkant
	Geo.box(ir, Vector3(0, 0.12, zc), Vector3(hx + 0.012, 0.02, hz + 0.012), w)
	Geo.box(ir, Vector3(0, 0.44, zc), Vector3(hx, 0.31, hz), w)
	Geo.box(ir, Vector3(0, 0.735, zc), Vector3(hx + 0.012, 0.015, hz + 0.012), w)
	# fronten: gjutna ramar och fält (lister), mittpelare mellan eldstad och ugn
	var fz := zf
	Geo.box(ir, Vector3(-0.05, 0.44, fz + 0.006), Vector3(0.012, 0.29, 0.006), w)
	for sy: float in [-1.0, 1.0]:
		Geo.box(ir, Vector3(0, 0.44 + sy * 0.285, fz + 0.006), Vector3(hx - 0.004, 0.01, 0.006), w)
	for sx: float in [-1.0, 1.0]:
		Geo.box(ir, Vector3(sx * (hx - 0.012), 0.44, fz + 0.006), Vector3(0.012, 0.29, 0.006), w)
	# eldluckan med rosett och handtag, askluckan under
	_iron_door(ir, cr, Vector3(-0.245, 0.6, fz + 0.012), Vector2(0.15, 0.09), true)
	_iron_door(ir, cr, Vector3(-0.245, 0.3, fz + 0.012), Vector2(0.15, 0.07), true)
	# ugnsluckan: stor, med kromat handtag och termometer
	_iron_door(ir, cr, Vector3(0.19, 0.44, fz + 0.012), Vector2(0.2, 0.22), false)
	Geo.cylinder(cr, Vector3(0.19, 0.58, fz + 0.03), Vector3(0.19, 0.58, fz + 0.036), 0.04, 18, w)
	Geo.cylinder(top, Vector3(0.19, 0.58, fz + 0.036), Vector3(0.19, 0.58, fz + 0.037), 0.034, 18, Color(0.85, 0.83, 0.76))
	Geo.box(ir, Vector3(0.19 + 0.012, 0.58 + 0.008, fz + 0.039), Vector3(0.0015, 0.022, 0.001), w, Basis(Vector3.BACK, -0.9))
	# sidornas gjutna fält
	for sx: float in [-1.0, 1.0]:
		var x := sx * (hx + 0.004)
		for sy: float in [-1.0, 1.0]:
			Geo.box(ir, Vector3(x, 0.44 + sy * 0.26, zc), Vector3(0.004, 0.012, hz - 0.04), w)
		for sz: float in [-1.0, 1.0]:
			Geo.box(ir, Vector3(x, 0.44, zc + sz * (hz - 0.05)), Vector3(0.004, 0.26, 0.012), w)
		PG.oval_ring(ir, Vector3(x, 0.44, zc), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.12, 0.1, 0.006, w, 24, 5)
		PG.blob(ir, Vector3(x, 0.44, zc), 0.025, w)
	# spishällen: tjock platta, tre hål med ringar (ringarna i olika storlek, lyftskåra)
	Geo.box(top, Vector3(0, 0.765, zc), Vector3(hx + 0.02, 0.015, hz + 0.02), w)
	# förnicklad kant längs hällens framkant och sidor
	PG.rod(cr, [Vector3(-hx - 0.022, 0.765, zb - 0.02), Vector3(-hx - 0.022, 0.765, zf + 0.022), Vector3(hx + 0.022, 0.765, zf + 0.022), Vector3(hx + 0.022, 0.765, zb - 0.02)], [0.009, 0.009, 0.009, 0.009], w, 8)
	for h: Array in [[-0.24, 0.09, 0.11], [0.03, 0.09, 0.11], [-0.11, -0.15, 0.085]]:
		var c := Vector3(float(h[0]), 0.781, float(h[1]))
		var r := float(h[2])
		for k in 3:
			var rr := r * (1.0 - float(k) * 0.33)
			PG.oval_ring(top, c + Vector3(0, 0.002, 0), Vector3.RIGHT, Vector3.BACK, rr, rr, 0.0045, w, 28, 5)
		Geo.box(top, c + Vector3(r * 0.33, 0.002, 0), Vector3(0.012, 0.002, 0.004), Color(0.3, 0.3, 0.3))
		Geo.cylinder(top, c - Vector3(0, 0.001, 0), c + Vector3(0, 0.001, 0), r, 28, w)
	# handduksstången: förkromat rör framtill och längs sidorna, på konsoler
	var ry := 0.7
	var off := 0.06
	var pts: Array = [Vector3(-hx - off, ry, zb + 0.06)]
	for k in 5:
		var a := PI * 0.5 * float(k) / 4.0
		pts.append(Vector3(-hx - off + (1.0 - cos(a)) * 0.05, ry, zf - 0.05 + sin(a) * (off + 0.05) - 0.0))
	for k in 5:
		var a := PI * 0.5 * float(k) / 4.0
		pts.append(Vector3(hx + off - (1.0 - sin(a)) * 0.05, ry, zf - 0.05 + cos(a) * (off + 0.05)))
	pts.append(Vector3(hx + off, ry, zb + 0.06))
	var rad: Array = []
	for i in pts.size():
		rad.append(0.011)
	PG.rod(cr, pts, rad, w, 10)
	for b: Vector3 in [Vector3(-hx, ry, zb + 0.06), Vector3(hx, ry, zb + 0.06), Vector3(-hx + 0.1, ry, zf), Vector3(hx - 0.1, ry, zf)]:
		var out := Vector3(signf(b.x) * off, 0, 0) if b.z < 0.0 else Vector3(0, 0, off)
		Geo.cylinder(cr, b, b + out, 0.007, 8, w)
	# bakkanten: stänkskydd med varmhylla och rökröret in i väggen
	Geo.box(ir, Vector3(0, 0.92, zb + 0.015), Vector3(hx, 0.14, 0.015), w)
	Geo.box(ir, Vector3(0, 1.065, zb + 0.08), Vector3(hx + 0.01, 0.008, 0.085), w)
	for sx: float in [-1.0, 1.0]:
		PG.rod(ir, [Vector3(sx * (hx - 0.02), 0.8, zb + 0.03), Vector3(sx * (hx - 0.02), 0.98, zb + 0.15), Vector3(sx * (hx - 0.02), 1.06, zb + 0.16)], [0.008, 0.008, 0.008], w, 6)
	PG.oval_ring(ir, Vector3(0, 0.93, zb + 0.032), Vector3.RIGHT, Vector3.UP, 0.16, 0.07, 0.006, w, 28, 5)
	var px := 0.26
	PG.rod(ir, [Vector3(px, 1.07, zb + 0.04), Vector3(px, 1.45, zb + 0.04), Vector3(px, 1.52, zb + 0.01), Vector3(px, 1.54, zb - 0.065)], [0.065, 0.065, 0.065, 0.065], w, 16)
	Geo.cylinder(ir, Vector3(px, 1.3, zb + 0.04), Vector3(px, 1.32, zb + 0.04), 0.07, 16, w)
	Geo.cylinder(ir, Vector3(px - 0.07, 1.31, zb + 0.04), Vector3(px + 0.07, 1.31, zb + 0.04), 0.004, 6, w)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, {"iron": Wear.material(style, "iron", [0.13, 0.13, 0.135], cond * 0.45),
		"top": Wear.material(style, "iron", [0.12, 0.115, 0.11], 0.15 + cond * 0.5),
		"chrome": Wear.material(style, "chrome", [0.78, 0.78, 0.76], cond)})
	return mesh


## Gjutjärnslucka med upphöjd ram och ett kromat handtag; small = luftrosett.
static func _iron_door(ir: SurfaceTool, cr: SurfaceTool, c: Vector3, half: Vector2, small: bool) -> void:
	var w := Color.WHITE
	Geo.box(ir, c, Vector3(half.x, half.y, 0.008), w)
	# förnicklad list runt luckan
	var lp: Array = [c + Vector3(-half.x, -half.y, 0.009), c + Vector3(half.x, -half.y, 0.009), c + Vector3(half.x, half.y, 0.009), c + Vector3(-half.x, half.y, 0.009), c + Vector3(-half.x, -half.y, 0.009)]
	PG.rod(cr, lp, [0.004, 0.004, 0.004, 0.004, 0.004], w, 6)
	for s: float in [-1.0, 1.0]:
		Geo.box(ir, c + Vector3(0, s * (half.y - 0.008), 0.01), Vector3(half.x - 0.004, 0.007, 0.004), w)
		Geo.box(ir, c + Vector3(s * (half.x - 0.008), 0, 0.01), Vector3(0.007, half.y - 0.004, 0.004), w)
	if small:
		_rosette(ir, c + Vector3(-half.x * 0.3, 0, 0.008), half.y * 0.55, w)
		Geo.cylinder(cr, c + Vector3(half.x * 0.55, 0, 0.008), c + Vector3(half.x * 0.55, 0, 0.03), 0.006, 8, w)
		Geo.box(cr, c + Vector3(half.x * 0.55 + 0.025, 0, 0.032), Vector3(0.03, 0.007, 0.006), w)
	else:
		# ett gjutet ornament mitt på och handtaget upptill
		PG.oval_ring(ir, c + Vector3(0, -0.04, 0.01), Vector3.RIGHT, Vector3.UP, half.x * 0.55, half.y * 0.38, 0.006, w, 28, 5)
		PG.blob(ir, c + Vector3(0, -0.04, 0.014), 0.02, w)
		for sx: float in [-1.0, 1.0]:
			Geo.cylinder(cr, c + Vector3(sx * half.x * 0.6, half.y - 0.04, 0.008), c + Vector3(sx * half.x * 0.6, half.y - 0.04, 0.035), 0.006, 8, w)
		Geo.cylinder(cr, c + Vector3(-half.x * 0.68, half.y - 0.04, 0.035), c + Vector3(half.x * 0.68, half.y - 0.04, 0.035), 0.009, 10, w)
