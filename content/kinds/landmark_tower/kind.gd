extends RefCounted
## Stadstorn (specialhus i city.osm). Grundplanens omslutande rektangel ger sidan och riktningen; tornet byggs
## av lådor, prismor och pyramider i lager. Allt i vertexfärger (vc_mat); urtavlorna är vita skivor med visare.

const Geo = preload("res://engine/presentation/geo.gd")


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var pts: Array = p.get("pts", [])
	var ax := Vector2.RIGHT
	var side := 10.0
	if pts.size() >= 3:
		var best := 0.0
		for i in pts.size():
			var a := Vector2(float(pts[i][0]), float(pts[i][1]))
			var b := Vector2(float(pts[(i + 1) % pts.size()][0]), float(pts[(i + 1) % pts.size()][1]))
			if a.distance_to(b) > best:
				best = a.distance_to(b)
				ax = (b - a).normalized()
		side = clampf(best, 5.0, 30.0)
	var st := Geo.begin()
	var top := float(p["top_m"])
	var wall: Color = _c(p["wall"])
	var cu: Color = _c(p["copper"])
	var u := Vector3(ax.x, 0, ax.y)
	var v := Vector3(-ax.y, 0, ax.x)
	if float(p.get("side_m", 0.0)) > 0.0:
		side = float(p["side_m"])
	if String(p["style"]) == "campanile":
		_campanile(st, u, v, side, top, wall, cu)
	elif String(p["style"]) == "vasa":
		_vasa(st, u, v, side, top, wall, cu)
	elif String(p["style"]) == "boiler":
		_boiler(st, u, v, side, top, wall)
	elif String(p["style"]) == "hipped":
		_hipped(st, u, v, side, top, wall, _c(p.get("roof", [0.24, 0.25, 0.27])))
	else:
		_cathedral(st, u, v, side, top, wall, cu)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("landmark_tower", 0.8), "tower")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	return root


static func _c(v: Variant) -> Color:
	if v is Color:
		return v
	var a: Array = v
	return Color(float(a[0]), float(a[1]), float(a[2]))


## Låda: botten y0, topp y1, halva sidor hu (längs u) och hv (längs v).
static func _box(st: SurfaceTool, u: Vector3, v: Vector3, hu: float, hv: float, y0: float, y1: float, col: Color, top_cap: bool = true) -> void:
	var hh := (y1 - y0) * 0.5
	var c := Vector3(0, (y0 + y1) * 0.5, 0)
	var up := Vector3(0, hh, 0)
	for sg in [-1.0, 1.0]:
		Geo.quad(st, c + v * hv * sg, u * hu * sg, up, col.darkened(0.05 if sg > 0 else 0.12))
		Geo.quad(st, c + u * hu * sg, -v * hv * sg, up, col.darkened(0.0 if sg > 0 else 0.18))
	if top_cap:
		Geo.quad(st, c + up, u * hu, -v * hv, col.lightened(0.05))


## Pyramid eller stympad pyramid med n sidor (n = 4: fyrkant längs u/v, 8: åttkant).
static func _spire(st: SurfaceTool, u: Vector3, v: Vector3, r0: float, r1: float, y0: float, y1: float, n: int, col: Color) -> void:
	for i in n:
		var a0 := TAU * (float(i) + 0.5) / float(n)
		var a1 := TAU * (float(i) + 1.5) / float(n)
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		if n == 4:
			d0 *= sqrt(2.0)
			d1 *= sqrt(2.0)
		var p0 := d0 * r0 + Vector3(0, y0, 0)
		var p1 := d1 * r0 + Vector3(0, y0, 0)
		var q0 := d0 * r1 + Vector3(0, y1, 0)
		var q1 := d1 * r1 + Vector3(0, y1, 0)
		var nrm := (p1 - p0).cross(q0 - p0).normalized()
		if nrm.dot(d0 + d1) < 0.0:
			nrm = -nrm
		var shade := col.darkened(0.12 * (0.5 + 0.5 * sin(float(i) * 1.7)))
		Geo.tri(st, p0, p1, q1, nrm, shade)
		if r1 > 0.001:
			Geo.tri(st, p0, q1, q0, nrm, shade)


## Klockformad huv (åttkant): profilen buktar ut först och svänger sedan in mot r1 (bulge = hur mycket).
static func _bell(st: SurfaceTool, u: Vector3, v: Vector3, r0: float, r1: float, y0: float, y1: float, col: Color, bulge: float) -> void:
	var n := 7
	var prev_r := r0
	var prev_y := y0
	for k in range(1, n + 1):
		var t := float(k) / float(n)
		var e := t * t * (3.0 - 2.0 * t)
		var r := lerpf(r0, r1, e) + (r0 - r1) * bulge * sin(t * PI) * (1.0 - t)
		var yy := lerpf(y0, y1, t)
		_spire(st, u, v, prev_r, r, prev_y, yy, 8, col.darkened(0.06 * float(k % 2)))
		prev_r = r
		prev_y = yy
	_spire(st, u, v, r1, r1, y1 - 0.01, y1, 8, col) # tak över halsen (syns uppifrån)


## Öppen lanternin (åttkant, radie r): mörk kärna, åtta kolonner, list nertill och upptill.
static func _lantern(st: SurfaceTool, u: Vector3, v: Vector3, r: float, y0: float, y1: float, cu: Color, trim: Color) -> void:
	_spire(st, u, v, r * 1.06, r * 1.06, y0, y0 + 0.35, 8, cu.lightened(0.05))
	_spire(st, u, v, r * 0.7, r * 0.7, y0 + 0.35, y1 - 0.35, 8, Color(0.06, 0.07, 0.07))
	for i in 8:
		var a := TAU * (float(i) + 0.5) / 8.0
		var d := u * cos(a) + v * sin(a)
		var c := d * r * 0.95
		var cb := Basis(d.cross(Vector3.UP).normalized(), Vector3.UP, d)
		Geo.box(st, c + Vector3(0, (y0 + y1) * 0.5, 0), Vector3(r * 0.09, (y1 - y0) * 0.5 - 0.35, r * 0.09), trim.darkened(0.1), cb)
	_spire(st, u, v, r * 1.1, r * 1.1, y1 - 0.35, y1, 8, cu.lightened(0.05))


## Urtavla på varje sida: vit skiva (åttkant), mörk ring, visare.
static func _clocks(st: SurfaceTool, u: Vector3, v: Vector3, half: float, y: float, r: float) -> void:
	for f in [[u, v], [-u, -v], [v, -u], [-v, u]]:
		var n: Vector3 = f[0]
		var t: Vector3 = f[1]
		var c := n * (half + 0.06) + Vector3(0, y, 0)
		for i in 12:
			var a0 := TAU * float(i) / 12.0
			var a1 := TAU * float(i + 1) / 12.0
			Geo.tri(st, c, c + (t * cos(a0) + Vector3.UP * sin(a0)) * r, c + (t * cos(a1) + Vector3.UP * sin(a1)) * r, n, Color(0.95, 0.94, 0.88))
			Geo.tri(st, c + n * 0.01 + (t * cos(a0) + Vector3.UP * sin(a0)) * r, c + n * 0.01 + (t * cos(a0) + Vector3.UP * sin(a0)) * r * 1.12, c + n * 0.01 + (t * cos(a1) + Vector3.UP * sin(a1)) * r * 1.12, n, Color(0.12, 0.12, 0.1))
		# visarna: tio i två
		for hand in [[t * -0.6 + Vector3.UP * 0.45, 0.5, 0.05], [t * 0.35 + Vector3.UP * 0.75, 0.75, 0.035]]:
			var dir: Vector3 = (hand[0] as Vector3).normalized()
			var ln: float = float(hand[1]) * r
			Geo.quad(st, c + n * 0.03 + dir * ln * 0.5, dir * ln * 0.5, n.cross(dir).normalized() * float(hand[2]) * r, Color(0.08, 0.08, 0.08))


func _cathedral(st: SurfaceTool, u: Vector3, v: Vector3, side: float, top: float, wall: Color, cu: Color) -> void:
	var h := side * 0.5
	var shaft := top * 0.5
	_box(st, u, v, h, h, -0.5, shaft, wall)
	# vita blinderingar: höga smala fält på varje sida, i tre våningar
	var white := Color(0.9, 0.88, 0.82)
	for f in [[u, v], [-u, -v], [v, -u], [-v, u]]:
		var n: Vector3 = f[0]
		var t: Vector3 = f[1]
		for row in 3:
			var y0 := shaft * (0.12 + 0.29 * float(row))
			var y1 := y0 + shaft * 0.22
			for k in [-1, 0, 1]:
				var c := n * (h + 0.04) + t * float(k) * side * 0.27 + Vector3(0, (y0 + y1) * 0.5, 0)
				Geo.quad(st, c, t * side * 0.08, Vector3(0, -(y1 - y0) * 0.5, 0), white if row != 2 else Color(0.12, 0.1, 0.1))
	# övergång: listverk, sedan spirans fot (fyrkant i koppar) med urtavlor
	_box(st, u, v, h * 1.06, h * 1.06, shaft, shaft + 0.8, white)
	var b0 := shaft + 0.8
	_box(st, u, v, h * 0.8, h * 0.8, b0, b0 + side * 0.7, cu)
	_clocks(st, u, v, h * 0.8, b0 + side * 0.38, side * 0.2)
	# Tessins spira: klockformad huv, öppen lanternin med kolonner, en mindre huv och lanternin, en liten huv och
	# sedan den smala nålen till globen och korset (andelar av höjden ovanför urtavlorna)
	var y := b0 + side * 0.7
	var S := top - 2.6 - y
	_bell(st, u, v, h * 0.86, h * 0.44, y, y + S * 0.2, cu, 0.35)
	y += S * 0.2
	_lantern(st, u, v, h * 0.44, y, y + S * 0.14, cu, white)
	y += S * 0.14
	_spire(st, u, v, h * 0.52, h * 0.52, y, y + 0.5, 8, cu.lightened(0.08))
	y += 0.5
	_bell(st, u, v, h * 0.5, h * 0.22, y, y + S * 0.15, cu, 0.4)
	y += S * 0.15
	_lantern(st, u, v, h * 0.22, y, y + S * 0.1, cu, white)
	y += S * 0.1
	_bell(st, u, v, h * 0.27, h * 0.09, y, y + S * 0.08, cu, 0.45)
	y += S * 0.08
	_spire(st, u, v, h * 0.09, 0.06, y, top - 2.6, 8, cu)
	# glob och kors i guld
	var gold := Color(0.86, 0.68, 0.26)
	_spire(st, u, v, 0.0, 0.45, top - 2.6, top - 2.2, 8, gold)
	_spire(st, u, v, 0.45, 0.0, top - 2.2, top - 1.8, 8, gold)
	_box(st, u, v, 0.06, 0.06, top - 1.8, top, gold)
	_box(st, u, v, 0.4, 0.06, top - 0.8, top - 0.65, gold)


func _campanile(st: SurfaceTool, u: Vector3, v: Vector3, side: float, top: float, wall: Color, cu: Color) -> void:
	var hu := side * 0.5
	var hv := side * 0.42
	var bell := top - side * 1.6
	_box(st, u, v, hu, hv, -0.5, bell, wall)
	# smala fönsterband
	for f in [[u, v, hu, hv], [-u, -v, hu, hv], [v, -u, hv, hu], [-v, u, hv, hu]]:
		var n: Vector3 = f[0]
		var t: Vector3 = f[1]
		var off: float = f[2]
		var wid: float = f[3]
		var c := n * (off + 0.03) + Vector3(0, bell * 0.5, 0)
		Geo.quad(st, c, t * wid * 0.1, Vector3(0, -bell * 0.42, 0), Color(0.18, 0.2, 0.22))
	# klockvåningen: hörnpelare, höga öppningar (mörka) med klockspelet inuti
	var y0 := bell
	var y1 := top - 1.2
	_box(st, u, v, hu * 0.78, hv * 0.72, y0, y1, Color(0.07, 0.08, 0.09))
	for cu_v in [[1, 1], [1, -1], [-1, 1], [-1, -1]]:
		var c := u * hu * 0.86 * float(cu_v[0]) + v * hv * 0.84 * float(cu_v[1])
		for sg in [-1.0, 1.0]:
			Geo.quad(st, c + v * hv * 0.15 * sg + Vector3(0, (y0 + y1) * 0.5, 0), u * hu * 0.15 * sg, Vector3(0, (y1 - y0) * 0.5, 0), wall.darkened(0.05))
			Geo.quad(st, c + u * hu * 0.15 * sg + Vector3(0, (y0 + y1) * 0.5, 0), -v * hv * 0.15 * sg, Vector3(0, (y1 - y0) * 0.5, 0), wall.darkened(0.15))
	# klockor (gyllene prickar) som syns i öppningarna
	for i in 6:
		var a := float(i) / 6.0
		_box(st, u, v, 0.35, 0.35, y0 + (y1 - y0) * (0.2 + 0.6 * a) - 0.3, y0 + (y1 - y0) * (0.2 + 0.6 * a) + 0.3, Color(0.7, 0.55, 0.25), true)
	_clocks(st, u, v, hu, bell - side * 0.6, side * 0.26)
	# platt kopparhuv med utskjutande kant
	_box(st, u, v, hu * 1.08, hv * 1.08, y1, y1 + 0.5, cu)
	_spire(st, u, v, hu * 0.9, hu * 0.2, y1 + 0.5, top, 4, cu)


## Hörntorn i jugend ("vasatorn"): putsat schakt med fönsterpar och listverk, en klockformad kopparhuv i tre
## avsatser, lanternin och spira med kula.
func _vasa(st: SurfaceTool, u: Vector3, v: Vector3, side: float, top: float, wall: Color, cu: Color) -> void:
	var h := side * 0.5
	var shaft := top * 0.58
	_box(st, u, v, h, h, -0.5, shaft, wall)
	var dark := Color(0.12, 0.13, 0.15)
	var lime := wall.lightened(0.35)
	for f in [[u, v], [-u, -v], [v, -u], [-v, u]]:
		var n: Vector3 = f[0]
		var t: Vector3 = f[1]
		var fl := 4.0
		var y := 4.5
		while y < shaft - 2.5:
			for k in [-1.0, 1.0]:
				Geo.quad(st, n * (h + 0.04) + t * k * side * 0.2 + Vector3(0, y, 0), t * side * 0.11, Vector3(0, -1.1, 0), dark)
			# ljus list under fönstren
			Geo.quad(st, n * (h + 0.05) + Vector3(0, y - 1.35, 0), t * h, Vector3(0, -0.12, 0), lime)
			y += fl
	# kraftig taklist, sedan huven: tre avsatser som smalnar (klockform), lanternin med öppningar, spira
	_box(st, u, v, h * 1.1, h * 1.1, shaft, shaft + 0.9, lime)
	var y0 := shaft + 0.9
	var r := h * 1.02
	var steps := [[0.0, 0.22, 1.0, 0.86], [0.22, 0.4, 0.86, 0.55], [0.4, 0.52, 0.55, 0.62]]
	var hood := (top - y0) * 0.55
	for sp in steps:
		_spire(st, u, v, r * float(sp[2]), r * float(sp[3]), y0 + hood * float(sp[0]) / 0.52, y0 + hood * float(sp[1]) / 0.52, 8, cu)
	var y1 := y0 + hood
	_box(st, u, v, r * 0.42, r * 0.42, y1, y1 + side * 0.4, cu.darkened(0.05))
	_box(st, u, v, r * 0.3, r * 0.44, y1 + side * 0.08, y1 + side * 0.32, dark, false)
	_box(st, u, v, r * 0.44, r * 0.3, y1 + side * 0.08, y1 + side * 0.32, dark, false)
	var y2 := y1 + side * 0.4
	_spire(st, u, v, r * 0.5, r * 0.08, y2, top - 1.0, 8, cu)
	var gold := Color(0.86, 0.68, 0.26)
	_spire(st, u, v, 0.0, 0.35, top - 1.1, top - 0.75, 8, gold)
	_spire(st, u, v, 0.35, 0.0, top - 0.75, top - 0.4, 8, gold)
	_box(st, u, v, 0.04, 0.04, top - 0.4, top, gold)


## Pannhus (kraftverk): högt tegelhus med lisener, höga rundbågade fönsterband och platt tak med kant.
func _boiler(st: SurfaceTool, u: Vector3, v: Vector3, side: float, top: float, wall: Color) -> void:
	var hu := side * 0.5
	var hv := side * 0.36
	_box(st, u, v, hu, hv, -0.5, top, wall)
	var dark := Color(0.1, 0.11, 0.12)
	for f in [[u, v, hu, hv], [-u, -v, hu, hv], [v, -u, hv, hu], [-v, u, hv, hu]]:
		var n: Vector3 = f[0]
		var t: Vector3 = f[1]
		var off: float = f[2]
		var wid: float = f[3]
		var nw := maxi(2, int(wid * 2.0 / 4.0))
		for k in nw:
			var x := -wid + wid * 2.0 * (float(k) + 0.5) / float(nw)
			# högt fönster med rundbåge (en åttahörning i toppen)
			var w2 := wid / float(nw) * 0.55
			Geo.quad(st, n * (off + 0.04) + t * x + Vector3(0, top * 0.5, 0), t * w2, Vector3(0, -top * 0.36, 0), dark)
			for i in 6:
				var a0 := PI * float(i) / 6.0
				var a1 := PI * float(i + 1) / 6.0
				var c := n * (off + 0.04) + t * x + Vector3(0, top * 0.86, 0)
				Geo.tri(st, c, c + (t * cos(a0) + Vector3.UP * sin(a0)) * w2, c + (t * cos(a1) + Vector3.UP * sin(a1)) * w2, n, dark)
			# lisen mellan fönstren
			Geo.quad(st, n * (off + 0.12) + t * (x + wid / float(nw)) + Vector3(0, top * 0.5, 0), t * 0.35, Vector3(0, -top * 0.5, 0), wall.darkened(0.12))
	_box(st, u, v, hu * 1.04, hv * 1.06, top, top + 0.7, wall.darkened(0.2))


## Jugendtorn med valmat skiffertak: kraftigt fyrkantigt schakt i puts, små fönsterpar på några våningar, en
## gördellist och en rad små fönster under takfoten, brant pyramidtak med en gavelkupa mot varje håll och spets.
func _hipped(st: SurfaceTool, u: Vector3, v: Vector3, side: float, top: float, wall: Color, slate: Color) -> void:
	var h := side * 0.5
	var shaft := top * 0.74
	_box(st, u, v, h, h, -0.5, shaft, wall)
	var dark := Color(0.1, 0.1, 0.12)
	var band := wall.darkened(0.12)
	for f in [[u, v], [-u, -v], [v, -u], [-v, u]]:
		var n: Vector3 = f[0]
		var t: Vector3 = f[1]
		# fönsterpar var fjärde meter från 6 m, glesare uppåt
		var y := 7.0
		while y < shaft - 7.0:
			for k in [-1.0, 1.0]:
				Geo.quad(st, n * (h + 0.04) + t * k * side * 0.12 + Vector3(0, y, 0), t * side * 0.06, Vector3(0, -0.8, 0), dark)
			y += 5.5
		# gördellist en bit under toppen och en rad små fönster ovanför den
		Geo.quad(st, n * (h + 0.12) + Vector3(0, shaft - 3.6, 0), t * (h + 0.12), Vector3(0, 0.22, 0), band)
		var nw := 5
		for k in nw:
			var x := (float(k) - float(nw - 1) * 0.5) * side * 0.17
			Geo.quad(st, n * (h + 0.04) + t * x + Vector3(0, shaft - 1.8, 0), t * side * 0.035, Vector3(0, -0.45, 0), dark)
	# takfotslist
	_box(st, u, v, h + 0.35, h + 0.35, shaft, shaft + 0.45, band)
	# pyramidtaket
	var y0 := shaft + 0.45
	var peak := top - 1.2
	_spire(st, u, v, h + 0.4, 0.25, y0, peak, 4, slate)
	# gavelkupor: en på varje sida, en låg triangel med fönster och ett eget litet sadeltak
	for f in [[u, v], [-u, -v], [v, -u], [-v, u]]:
		var n: Vector3 = f[0]
		var t: Vector3 = f[1]
		var gw := side * 0.22
		var gb := y0 + (peak - y0) * 0.12
		var gt := gb + gw * 1.6
		var inset := (h + 0.4) * (1.0 - (gb - y0) / (peak - y0)) - 0.05
		var p0 := n * inset + t * gw + Vector3(0, gb, 0)
		var p1 := n * inset - t * gw + Vector3(0, gb, 0)
		var p2 := n * inset + Vector3(0, gt, 0)
		Geo.tri(st, p0, p1, p2, n, wall)
		Geo.quad(st, n * (inset + 0.03) + Vector3(0, gb + gw * 0.55, 0), t * gw * 0.28, Vector3(0, gw * 0.35, 0), dark)
		var back := n * (inset - gw * 1.6) + Vector3(0, gt, 0)
		for sg in [-1.0, 1.0]:
			var e: Vector3 = n * inset + t * gw * float(sg) + Vector3(0, gb, 0)
			var eb: Vector3 = e - n * gw * 0.9
			var nn: Vector3 = (p2 - e).cross(back - e).normalized()
			if nn.y < 0.0:
				nn = -nn
			Geo.tri(st, e, p2, back, nn, slate.lightened(0.05))
			Geo.tri(st, e, back, eb, nn, slate.lightened(0.05))
	# spets
	_box(st, u, v, 0.08, 0.08, peak, top, Color(0.2, 0.2, 0.22))

