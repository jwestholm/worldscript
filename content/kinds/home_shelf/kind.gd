extends RefCounted
## Bokhylla, 80 x 28 x 202 cm (som en Billy). Lokalt: ryggen mot väggen -z, framsidan +z, origo på golvet.
##   0: vit, 1: ek, 2: vit med glasdörrar på övre halvan (glaset i "glass", dörrarnas ramar i "board", knoppar "metal")
## Sidor, topp, sockel, rygg och varje hyllplan är egna lådor. Hyllorna fylls med BÖCKER, en sluten låda per bok i
## ytan "books" (lossnar en och en: manifestets break.loose): olika höjd, tjocklek, färg och stil på ryggen,
## några lutar, en liggande trave, luckor och ett par bokstöd i "metal". data.fill (0..1) = hur full hyllan är.
## Böckerna slumpas ur föremålets id (deterministiskt).

const H = preload("res://content/kinds/_shared/home_furn.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")

const W := 0.8
const D := 0.28
const HT := 2.02
const T := 0.018
const PLINTH := 0.065
## hyllplanens ovansida (det understa ligger på sockeln), sista = toppskivans undersida
const SHELF_Y := [0.083, 0.42, 0.76, 1.1, 1.44, 1.78]
const TOP_UNDER := 2.002

## bokryggar: dämpade moderna färger, några starka, vita och svarta (sRGB)
const SPINES := [
	Color(0.12, 0.13, 0.15), Color(0.9, 0.89, 0.85), Color(0.62, 0.16, 0.13), Color(0.16, 0.25, 0.4),
	Color(0.24, 0.36, 0.3), Color(0.78, 0.6, 0.26), Color(0.55, 0.52, 0.48), Color(0.36, 0.22, 0.16),
	Color(0.85, 0.42, 0.28), Color(0.45, 0.6, 0.7), Color(0.92, 0.8, 0.55), Color(0.3, 0.3, 0.33),
	Color(0.7, 0.75, 0.68), Color(0.52, 0.18, 0.3), Color(0.95, 0.95, 0.93), Color(0.2, 0.45, 0.5)]
const PAGES := Color(0.93, 0.9, 0.82)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 2)
	var fill: float = snappedf(clampf(float(p.get("fill", 0.8)), 0.0, 1.0), 0.05)
	var sid: int = absi(hash(String(e.get("id", ""))))
	var mesh: ArrayMesh = style.cached("home_shelf:%d:%.2f:%d" % [v, fill, sid], func() -> ArrayMesh: return _build(v, fill, sid, style))
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	root.add_child(mi)
	return root


static func _board(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, r: float = 0.002) -> void:
	H.rbox(st, c, h - Vector3(0.0005, 0.0005, 0.0005), r, col, Basis(), 1)


static func _build(v: int, fill: float, sid: int, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	var hw: float = W * 0.5
	var hd: float = D * 0.5
	var col: Color = Color(0.92, 0.92, 0.9) if v != 1 else Color(0.76, 0.61, 0.41)
	var body: SurfaceTool = H.st(S, "board", "satin") if v != 1 else H.st(S, "wood", "oak")
	var back: SurfaceTool = H.st(S, H.key("board", "back"), "matt")
	var books: SurfaceTool = H.st(S, "books", "books")
	var metal: SurfaceTool = H.st(S, "metal", "metal_black")
	# stommen: sidor i full höjd, toppskiva och sockel mellan sidorna, tunn rygg
	for sx: float in [-1.0, 1.0]:
		_board(body, Vector3(sx * (hw - T * 0.5), HT * 0.5, 0), Vector3(T * 0.5, HT * 0.5, hd), col)
	_board(body, Vector3(0, TOP_UNDER + T * 0.5 - 0.002, 0), Vector3(hw - T, T * 0.5, hd), col)
	_board(body, Vector3(0, PLINTH * 0.5, hd - 0.02), Vector3(hw - T, PLINTH * 0.5, T * 0.5), col)
	_board(back, Vector3(0, HT * 0.5, -hd + 0.002), Vector3(hw - T, HT * 0.5 - 0.001, 0.0016), col.darkened(0.06), 0.0005)
	# hyllplanen (det understa vilar på sockeln)
	for k: int in SHELF_Y.size():
		var sy: float = SHELF_Y[k]
		_board(body, Vector3(0, sy - T * 0.5, 0.0), Vector3(hw - T - 0.001, T * 0.5, hd - 0.006), col)
	# böckerna
	var rs := H.Geo.stream(sid * 31 + v)
	var stack_row: int = int(rs.f() * 4.0) + 1
	var end_rows: Array = [int(rs.f() * 5.0), (int(rs.f() * 5.0) + 2) % 5]
	for k: int in SHELF_Y.size():
		var y0: float = SHELF_Y[k]
		var y1: float = SHELF_Y[k + 1] - T if k + 1 < SHELF_Y.size() else TOP_UNDER
		var clear: float = y1 - y0
		if rs.f() > fill + 0.12 and k > 0:
			continue # tomt hyllplan
		_row(books, metal, rs, -hw + T + 0.001, hw - T - 0.001, y0 + 0.001, clear, hd, fill, k == stack_row, end_rows.has(k))
	if v == 2:
		_glass_doors(S, hw, hd, col)
	return H.commit(S, style)


## En rad böcker från x0 till x1 på höjden y0 (ovansidan av hyllplanet), fritt utrymme clear.
static func _row(st: SurfaceTool, metal: SurfaceTool, rs: Object, x0: float, x1: float, y0: float, clear: float, hd: float,
		fill: float, stack: bool, bookend: bool) -> void:
	var length: float = (x1 - x0) * clampf(fill * rs.rng(0.8, 1.15), 0.15, 1.0)
	var x: float = x0 + 0.002
	var prev_h: float = 0.0
	var lean_left: int = 0 # böcker kvar som ska luta åt vänster
	# en liggande trave först eller sist i raden
	var stack_at_start: bool = stack and rs.f() < 0.5
	if stack_at_start:
		x = _stack(st, rs, x, y0, clear, hd) + 0.004
	var end_x: float = x0 + length
	var n: int = 0
	while x < end_x - 0.02:
		var bh: float = minf(rs.rng(0.18, 0.3), clear - 0.012)
		if rs.f() < 0.12:
			bh = minf(rs.rng(0.26, 0.32), clear - 0.012) # större bok
		var bt: float = rs.rng(0.014, 0.045)
		var bd: float = minf(rs.rng(0.13, 0.21) + bh * 0.15, hd * 2.0 - 0.03)
		var colr: Color = _spine(rs)
		var front: float = hd - 0.012 - rs.rng(0.0, 0.015)
		# ett par böcker på slutet av en ofull rad lutar mot grannen
		if lean_left == 0 and x + bt > end_x - 0.06 and end_x < x1 - 0.08 and n > 2 and rs.f() < 0.7:
			lean_left = 1
		if lean_left > 0 and prev_h > 0.0:
			var th: float = rs.rng(0.12, 0.3)
			var xb: float = x + minf(bh * sin(th), prev_h * tan(th)) - 0.001
			var b := Basis(Vector3(0, 0, 1), th)
			var c := Vector3(xb, y0, front - bd * 0.5) + b * Vector3(bt * 0.5, bh * 0.5, 0)
			_book(st, c, Vector3(bt * 0.5, bh * 0.5, bd * 0.5), colr, b)
			x = xb + bt * cos(th) + 0.002
			prev_h = (bh * cos(th)) # nästa lutar mot den här
			lean_left -= 1
			if lean_left == 0:
				break
			continue
		_book(st, Vector3(x + bt * 0.5, y0 + bh * 0.5, front - bd * 0.5), Vector3(bt * 0.5, bh * 0.5, bd * 0.5), colr, Basis())
		x += bt + rs.rng(0.0008, 0.0025)
		prev_h = bh
		n += 1
		# ibland en lucka mitt i raden
		if rs.f() < 0.04 * (1.2 - fill) * 4.0:
			x += rs.rng(0.03, 0.1)
			prev_h = 0.0
	if bookend and lean_left == 0 and x < x1 - 0.06:
		_bookend(metal, x + 0.002, y0, hd)
		x += 0.02
	if stack and not stack_at_start and x < x1 - 0.2:
		_stack(st, rs, maxf(x + 0.02, x1 - 0.3), y0, clear, hd)


## Liggande trave med 3-5 böcker, störst underst. Returnerar travens högra kant.
static func _stack(st: SurfaceTool, rs: Object, x: float, y0: float, clear: float, hd: float) -> float:
	var n: int = 3 + int(rs.f() * 3.0)
	var y: float = y0
	var w: float = rs.rng(0.22, 0.27)
	var right: float = x
	for k: int in n:
		var bt: float = rs.rng(0.018, 0.04)
		if y + bt > y0 + clear - 0.01:
			break
		var bw: float = w - float(k) * rs.rng(0.0, 0.02)
		var bd: float = rs.rng(0.15, 0.2) - float(k) * 0.005
		var dx: float = rs.rng(-0.008, 0.008)
		# boken ligger på sidan: dess höjd längs x, tjocklek uppåt (ryggen fortfarande framåt)
		var b := Basis(Vector3(0, 0, 1), -PI * 0.5) * Basis(Vector3(0, 1, 0), 0.0)
		var c := Vector3(x + bw * 0.5 + dx, y + bt * 0.5, hd - 0.014 - bd * 0.5)
		_book(st, c, Vector3(bt * 0.5, bw * 0.5, bd * 0.5), _spine(rs), b)
		right = maxf(right, x + bw + dx)
		y += bt + 0.001
	return right


## En bok: sluten låda med skarpa kanter. Rygg och pärmar i färgen, sidornas snitt (topp, botten, framkant) i papper.
## Ryggens stil ligger i alfa (home_mat.gdshader läge 5).
static func _book(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, b: Basis) -> void:
	var fn := func(_q: Vector3, n: Vector3) -> Color:
		if absf(n.y) > 0.7 or n.z < -0.7:
			return Color(PAGES.r, PAGES.g, PAGES.b, col.a)
		return col
	H.rbox(st, c, h, 0.0, col, b, 1, [], fn)


static func _spine(rs: Object) -> Color:
	var base: Color = SPINES[int(rs.f() * float(SPINES.size())) % SPINES.size()]
	var c := base.lerp(Color(0.5, 0.5, 0.5), rs.rng(0.0, 0.2)).darkened(rs.rng(-0.05, 0.15))
	c.a = rs.f() # ryggens stil
	return c


## Bokstöd: svart L av plåt, lodrät skiva vid radens slut och en fot åt höger.
static func _bookend(st: SurfaceTool, x: float, y0: float, hd: float) -> void:
	var c := Color(0.1, 0.1, 0.1)
	var z: float = hd - 0.09
	H.rbox(st, Vector3(x + 0.001, y0 + 0.075, z), Vector3(0.0012, 0.075, 0.06), 0.001, c, Basis(), 1)
	H.rbox(st, Vector3(x + 0.05, y0 + 0.0012, z), Vector3(0.048, 0.0012, 0.06), 0.001, c, Basis(), 1)


## Två glasdörrar över övre halvan (från tredje hyllplanet till toppen): vita ramar, glas, små knoppar.
static func _glass_doors(S: Dictionary, hw: float, hd: float, col: Color) -> void:
	var frame: SurfaceTool = H.st(S, H.key("board", "doors"), "satin")
	var glass: SurfaceTool = H.st(S, "glass", "glass")
	var metal: SurfaceTool = H.st(S, "metal", "metal_black")
	var y0: float = float(SHELF_Y[3]) - T - 0.003
	var y1: float = HT - 0.002
	var dh: float = (y1 - y0) * 0.5
	var yc: float = (y0 + y1) * 0.5
	var dw: float = hw * 0.5 - 0.002
	var z: float = hd + 0.0095
	var stile: float = 0.045
	var rail: float = 0.05
	var edge_fn := func(_q: Vector3, n: Vector3) -> Color:
		return Color(0.55, 0.75, 0.68, 0.9) if absf(n.z) < 0.6 else Color(1, 1, 1, 0.22)
	for sx: float in [-1.0, 1.0]:
		var cx: float = sx * hw * 0.5
		# ramens fyra delar (skilda kroppar)
		for side: float in [-1.0, 1.0]:
			_board(frame, Vector3(cx + side * (dw - stile * 0.5), yc, z), Vector3(stile * 0.5, dh, 0.009), col, 0.003)
			_board(frame, Vector3(cx, yc + side * (dh - rail * 0.5), z), Vector3(dw - stile - 0.001, rail * 0.5, 0.009), col, 0.003)
		H.rbox(glass, Vector3(cx, yc, z), Vector3(dw - stile + 0.004, dh - rail + 0.004, 0.002), 0.001, Color.WHITE, Basis(), 1, [], edge_fn)
		# knopp nära mitten
		var knob := Basis(Vector3.RIGHT, PI * 0.5)
		H.rbox(metal, Vector3(cx - sx * (dw - stile * 0.5), y0 + 0.12, z + 0.022), Vector3(0.008, 0.008, 0.013), 0.006, Color(0.12, 0.12, 0.12), knob, 2)
