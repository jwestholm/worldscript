extends RefCounted
## Låg tv-bänk (lokalt: framsidan mot +z, ryggen mot väggen -z, origo på golvet i mitten).
##   0: vit högglans, 1,8 m, två dörrar och ett öppet mittfack med spelkonsol och router, låga fötter
##   1: ek, 1,6 m, tre lådor på fyra avsmalnande ekben
##   2: svart matt, 1,7 m, på en ram av svart fyrkantsrör; öppet fack till vänster (konsol, router), två dörrar
## Varje bräda (sidor, topp, botten, rygg, mellanväggar, hyllplan, dörrar, lådfronter) är en egen låda i ytan
## "board" (ek: "wood"); handtag och ram i "metal"; konsol och router i "plastic".

const H = preload("res://content/kinds/_shared/home_furn.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")

## [bredd, djup, stommens höjd, benhöjd]
const DIMS := [[1.8, 0.42, 0.39, 0.06], [1.6, 0.42, 0.32, 0.16], [1.7, 0.4, 0.36, 0.12]]
const T := 0.018 # skivtjocklek


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 2)
	var mesh: ArrayMesh = style.cached("home_media_bench:%d" % v, func() -> ArrayMesh: return _build(v, style))
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	root.add_child(mi)
	return root


## En skiva: rundad låda krympt en halv millimeter (grannar delar aldrig hörn och svetsas inte ihop).
static func _board(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, r: float = 0.0025) -> void:
	H.rbox(st, c, h - Vector3(0.0005, 0.0005, 0.0005), r, col, Basis(), 1)


static func _build(v: int, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	var dm: Array = DIMS[v]
	var W: float = dm[0]
	var D: float = dm[1]
	var BH: float = dm[2]
	var LH: float = dm[3]
	var hw: float = W * 0.5
	var hd: float = D * 0.5
	var y0: float = LH
	var y1: float = LH + BH
	var body_col: Color
	var front_col: Color
	var surf_name: String = "board"
	var look: String = "lacquer"
	match v:
		0:
			body_col = Color(0.9, 0.9, 0.88)
			front_col = Color(0.93, 0.93, 0.91)
		1:
			body_col = Color(0.75, 0.6, 0.4)
			front_col = Color(0.78, 0.63, 0.42)
			surf_name = "wood"
			look = "oak"
		_:
			body_col = Color(0.075, 0.075, 0.08)
			front_col = Color(0.085, 0.085, 0.09)
			look = "matt"
	var body: SurfaceTool = H.st(S, H.key(surf_name, look), look)
	var back: SurfaceTool = H.st(S, H.key("board", "back"), "matt")
	var metal: SurfaceTool = H.st(S, "metal", "metal" if v != 2 else "metal_black")
	var plastic: SurfaceTool = H.st(S, "plastic", "plastic")
	var plastic_gloss: SurfaceTool = H.st(S, H.key("plastic", "plastic_gloss"), "plastic_gloss")
	# stommen: topp, botten, sidor, rygg
	_board(body, Vector3(0, y1 - T * 0.5, 0), Vector3(hw, T * 0.5, hd), body_col, 0.003)
	_board(body, Vector3(0, y0 + T * 0.5, 0), Vector3(hw - T, T * 0.5, hd - 0.002), body_col)
	for sx: float in [-1.0, 1.0]:
		_board(body, Vector3(sx * (hw - T * 0.5), (y0 + y1 - T) * 0.5, 0), Vector3(T * 0.5, (BH - T) * 0.5, hd), body_col)
	_board(back, Vector3(0, (y0 + y1 - T) * 0.5, -hd + 0.004), Vector3(hw - T, (BH - T) * 0.5, 0.004), body_col.darkened(0.1), 0.001)
	var fz: float = hd + 0.0095 # dörrar och lådfronter ligger framför stommen
	var gap: float = 0.003
	match v:
		0:
			# tre fack: dörr, öppet mittfack med hyllplan, dörr
			var sec: float = W / 3.0
			for sx: float in [-1.0, 1.0]:
				_board(body, Vector3(sx * sec * 0.5, (y0 + y1) * 0.5, 0), Vector3(T * 0.5, BH * 0.5 - T, hd - 0.01), body_col)
			var shelf_y: float = y0 + BH * 0.5 - 0.01
			_board(body, Vector3(0, shelf_y, -0.01), Vector3(sec * 0.5 - T * 0.5 - 0.001, T * 0.4, hd - 0.03), body_col)
			for sx: float in [-1.0, 1.0]:
				var cx: float = sx * sec
				var dw: float = sec * 0.5 - gap
				_board(body, Vector3(cx + sx * 0.0, (y0 + y1) * 0.5 + 0.004, fz), Vector3(dw, BH * 0.5 - 0.002, 0.0095), front_col, 0.003)
				# smalt liggande handtag nära mittfacket
				var hx: float = cx - sx * (dw - 0.07)
				H.rbox(metal, Vector3(hx, y1 - 0.07, fz + 0.016), Vector3(0.04, 0.005, 0.005), 0.0035, Color(0.72, 0.72, 0.73), Basis(), 2)
				for k: float in [-1.0, 1.0]:
					H.rbox(metal, Vector3(hx + k * 0.032, y1 - 0.07, fz + 0.0105), Vector3(0.004, 0.004, 0.0035), 0.002, Color(0.72, 0.72, 0.73), Basis(), 1)
			_feet(metal, hw, hd, y0, false)
			_console(plastic, plastic_gloss, Vector3(-0.07, y0 + T + 0.001, 0.02))
			_router(plastic, Vector3(0.12, shelf_y + T * 0.4 + 0.001, -0.02))
		1:
			# tre lådor sida vid sida
			var dw3: float = W / 3.0
			for k: int in 2:
				var x: float = -hw + dw3 * float(k + 1)
				_board(body, Vector3(x, (y0 + y1) * 0.5, 0), Vector3(T * 0.5, BH * 0.5 - T, hd - 0.01), body_col)
			for k: int in 3:
				var cx: float = -hw + dw3 * (float(k) + 0.5)
				_board(body, Vector3(cx, (y0 + y1) * 0.5 - 0.002, fz), Vector3(dw3 * 0.5 - gap, BH * 0.5 - 0.006, 0.0095), front_col, 0.003)
				# mässingsfärgad greppist upptill
				H.rbox(metal, Vector3(cx, y1 - 0.045, fz + 0.0145), Vector3(0.06, 0.006, 0.006), 0.004, Color(0.78, 0.66, 0.42), Basis(), 2)
				for sx: float in [-1.0, 1.0]:
					H.rbox(metal, Vector3(cx + sx * 0.05, y1 - 0.045, fz + 0.0105), Vector3(0.004, 0.004, 0.003), 0.002, Color(0.78, 0.66, 0.42), Basis(), 1)
			var legs: SurfaceTool = H.st(S, H.key("wood", "legs"), "oak")
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var lp := Vector3(sx * (hw - 0.06), 0.0, sz * (hd - 0.05))
					H.lathe_y(legs, lp, [Vector2(0, 0), Vector2(0.013, 0), Vector2(0.015, 0.004), Vector2(0.021, LH - 0.002), Vector2(0, LH - 0.002)], body_col.darkened(0.04), 16)
		_:
			# öppet fack till vänster, två dörrar till höger
			var open_w: float = W * 0.36
			var xd: float = -hw + open_w
			_board(body, Vector3(xd, (y0 + y1) * 0.5, 0), Vector3(T * 0.5, BH * 0.5 - T, hd - 0.01), body_col)
			var rest: float = W - open_w
			for k: int in 2:
				var cx: float = xd + rest * (float(k) + 0.5) * 0.5
				_board(body, Vector3(cx, (y0 + y1) * 0.5, fz), Vector3(rest * 0.25 - gap, BH * 0.5 - 0.004, 0.0095), front_col, 0.003)
				# lodrätt svart handtag vid dörrarnas möte
				var hx: float = cx + (rest * 0.25 - 0.04) * (1.0 if k == 0 else -1.0)
				H.rbox(metal, Vector3(hx, (y0 + y1) * 0.5, fz + 0.016), Vector3(0.005, 0.05, 0.005), 0.0035, Color(0.1, 0.1, 0.1), Basis(), 2)
				for sy: float in [-1.0, 1.0]:
					H.rbox(metal, Vector3(hx, (y0 + y1) * 0.5 + sy * 0.04, fz + 0.0105), Vector3(0.004, 0.004, 0.0035), 0.002, Color(0.1, 0.1, 0.1), Basis(), 1)
			_frame(metal, hw, hd, LH)
			_console(plastic, plastic_gloss, Vector3(-hw + T + 0.15, y0 + T + 0.001, 0.02))
			_router(plastic, Vector3(xd - T - 0.1, y0 + T + 0.001, -0.06), true)
	return H.commit(S, style)


## Låga fötter (variant 0): fyra små cylindrar under stommen.
static func _feet(st: SurfaceTool, hw: float, hd: float, y0: float, _tall: bool) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			H.disc(st, Vector3(sx * (hw - 0.05), 0.0, sz * (hd - 0.05)), 0.018, y0 - 0.0015, 0.003, Color(0.72, 0.72, 0.73), 16)


## Ram av fyrkantsrör (variant 2): en U-gavel under var kortsida och två långa reglar.
static func _frame(st: SurfaceTool, hw: float, hd: float, lh: float) -> void:
	var c := Color(0.09, 0.09, 0.095)
	var t: float = 0.012
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * (hw - 0.07)
		for sz: float in [-1.0, 1.0]:
			H.rbox(st, Vector3(x, lh * 0.5, sz * (hd - 0.03)), Vector3(t, lh * 0.5 - 0.0005, t), 0.003, c, Basis(), 1)
		H.rbox(st, Vector3(x, lh - t, 0), Vector3(t, t - 0.0005, hd - 0.03 - t - 0.001), 0.003, c, Basis(), 1)
	for sz: float in [-1.0, 1.0]:
		H.rbox(st, Vector3(0, lh - t, sz * (hd - 0.03)), Vector3(hw - 0.07 - t - 0.001, t - 0.0005, t * 0.8), 0.003, c, Basis(), 1)


## Spelkonsol liggande: vitt skal i två halvor kring en svart blank mittdel, liten blå lampa. y = undersidan.
static func _console(st: SurfaceTool, gloss: SurfaceTool, at: Vector3) -> void:
	var white := Color(0.93, 0.93, 0.94)
	var hw: float = 0.13
	var hd: float = 0.15
	# två vita skal (över och under) och den svarta kärnan emellan
	H.rbox(st, at + Vector3(0, 0.013, 0), Vector3(hw, 0.013, hd), 0.008, white, Basis(), 2)
	H.rbox(st, at + Vector3(0, 0.064, 0), Vector3(hw - 0.004, 0.012, hd - 0.004), 0.008, white, Basis(), 2)
	H.rbox(gloss, at + Vector3(0, 0.039, 0.001), Vector3(hw - 0.012, 0.0125, hd - 0.01), 0.004, Color(0.03, 0.03, 0.035), Basis(), 1)
	# fötter och en lysande remsa
	H.rbox(st, at + Vector3(0.05, 0.0275, hd - 0.008), Vector3(0.03, 0.0015, 0.0015), 0.0006, Color(0.35, 0.6, 1.0), Basis(), 1)


## Router: vit låda med tre antenner och gröna lampor. y = undersidan. flat: antennerna fällda bakåt.
static func _router(st: SurfaceTool, at: Vector3, flat: bool = false) -> void:
	var white := Color(0.9, 0.9, 0.9)
	H.rbox(st, at + Vector3(0, 0.018, 0), Vector3(0.09, 0.018, 0.065), 0.01, white, Basis(), 2)
	for k: int in 3:
		var x: float = (float(k) - 1.0) * 0.06
		var b := Basis(Vector3.RIGHT, -0.15 if not flat else -1.2) * Basis(Vector3.FORWARD, (float(k) - 1.0) * 0.18)
		var base := at + Vector3(x, 0.03, -0.068)
		H.rbox(st, base + b * Vector3(0, 0.055, 0), Vector3(0.006, 0.055, 0.004), 0.003, Color(0.88, 0.88, 0.88), b, 1)
	for k: int in 4:
		H.rbox(st, at + Vector3(-0.05 + float(k) * 0.02, 0.026, 0.0655), Vector3(0.003, 0.0015, 0.0008), 0.0005, Color(0.3, 0.95, 0.45), Basis(), 1)
