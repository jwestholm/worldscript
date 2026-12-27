extends RefCounted
## Sängbord för PANG!:s sovrum. Lokalt: baksidan mot väggen (-z), origo på golvet mitt under bordet.
##   0: vitt sängbord 42 x 38 x 55 cm med en låda och en öppen nisch, på fyra smala ekben (skivan på 0,55 m)
##   1: sängbord i ek 45 x 35 x 52 cm med ett öppet hyllplan mitt i (skivan på 0,52 m)
##   2: runt sidobord, ekskiva ø 42 cm på tre svarta metallben med en ring (skivan på 0,5 m)
## Varje skiva, sida, lådfront, ben och knopp är en egen sluten kropp. Ytor: "board" (vitlack), "wood" (ek),
## "metal" (knopp, ben). Ställ en lampa eller småsaker på skivan med y_off = skivans höjd.

const H = preload("res://content/kinds/_shared/home_furn.gd")
const B = preload("res://content/kinds/_shared/bedroom_geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 2)
	var mesh: ArrayMesh = style.cached("home_nightstand:%d" % v, func() -> ArrayMesh: return _build(v, style))
	return H.root_with(mesh)


static func _build(v: int, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	match v:
		0:
			_white(S)
		1:
			_oak(S)
		2:
			_round(S)
	return H.commit(S, style)


static func _white(S: Dictionary) -> void:
	var w: SurfaceTool = H.st(S, "board", "satin")
	var wood: SurfaceTool = H.st(S, "wood", "oak")
	var metal: SurfaceTool = H.st(S, "metal", "metal")
	var c: Color = B.WHITE
	var hw: float = 0.21
	var hd: float = 0.19
	var y0: float = 0.17
	var top: float = 0.55
	var t: float = 0.016
	# stomme: topp, botten, sidor, rygg
	B.board(w, Vector3(0, top - t * 0.5, 0), Vector3(hw, t * 0.5, hd), c, 0.003)
	B.board(w, Vector3(0, y0 + t * 0.5, 0), Vector3(hw, t * 0.5, hd), c, 0.003)
	for sx: float in [-1.0, 1.0]:
		B.board(w, Vector3(sx * (hw - t * 0.5), (y0 + top) * 0.5, 0), Vector3(t * 0.5, (top - y0) * 0.5 - t, hd), c)
	B.board(w, Vector3(0, (y0 + top) * 0.5, -hd + 0.004), Vector3(hw - t, (top - y0) * 0.5 - t, 0.004), c.darkened(0.04))
	# låda överst (front, botten, sidor) och ett skiljeplan under den
	var dh: float = 0.16
	var dy: float = top - t - dh * 0.5 - 0.002
	B.board(w, Vector3(0, dy, hd - 0.009), Vector3(hw - t - 0.002, dh * 0.5 - 0.002, 0.009), c.lightened(0.02), 0.002)
	B.board(w, Vector3(0, top - t - dh - 0.006, 0), Vector3(hw - t, 0.006, hd - 0.02), c)
	B.knob(metal, 0, dy, hd, Color(0.75, 0.72, 0.66))
	# ben
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			B.leg(wood, sx * (hw - 0.035), sz * (hd - 0.035), y0, 0.011, 0.015)


static func _oak(S: Dictionary) -> void:
	var w: SurfaceTool = H.st(S, "wood", "oak")
	var c: Color = B.OAK
	var hw: float = 0.225
	var hd: float = 0.175
	var top: float = 0.52
	var t: float = 0.02
	B.board(w, Vector3(0, top - t * 0.5, 0), Vector3(hw, t * 0.5, hd), c, 0.004)
	for sx: float in [-1.0, 1.0]:
		B.board(w, Vector3(sx * (hw - t * 0.5), (top - t) * 0.5, 0), Vector3(t * 0.5, (top - t) * 0.5, hd), c.darkened(0.03), 0.003)
	# hyllplan mitt i och nere, ingen rygg (öppet), en låg sarg bak under toppen
	B.board(w, Vector3(0, 0.26, 0), Vector3(hw - t, t * 0.5, hd - 0.004), c)
	B.board(w, Vector3(0, 0.05, 0), Vector3(hw - t, t * 0.5, hd - 0.004), c)
	B.board(w, Vector3(0, top - t - 0.04, -hd + 0.01), Vector3(hw - t, 0.04, 0.01), c.darkened(0.06))
	B.board(w, Vector3(0, 0.02, hd - 0.03), Vector3(hw - t, 0.02, 0.01), c.darkened(0.08))


static func _round(S: Dictionary) -> void:
	var w: SurfaceTool = H.st(S, "wood", "oak")
	var metal: SurfaceTool = H.st(S, "metal", "metal_black")
	var top: float = 0.5
	var r: float = 0.21
	H.disc(w, Vector3(0, top - 0.022, 0), r, 0.022, 0.006, B.OAK, 48)
	var mc := Color(0.08, 0.08, 0.08)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		H.rod(metal, d * 0.19 + Vector3(0, 0.002, 0), d * 0.12 + Vector3(0, top - 0.024, 0), 0.009, mc, 10)
	# ring mellan benen (tre raka stag som en triangel)
	for k: int in 3:
		var a0: float = TAU * float(k) / 3.0 + PI * 0.5
		var a1: float = TAU * float(k + 1) / 3.0 + PI * 0.5
		var y: float = 0.18
		var rr: float = 0.19 - (0.19 - 0.12) * (y / top)
		H.rod(metal, Vector3(cos(a0), 0, sin(a0)) * rr + Vector3(0, y, 0), Vector3(cos(a1), 0, sin(a1)) * rr + Vector3(0, y, 0), 0.005, mc, 8)
