extends RefCounted
## Bord i ett modernt svenskt hem (PANG!). Lokalt: origo på golvet mitt under skivan, långsidan längs x.
##   0: matbord i ljus ek 180 x 90 cm med sarg och fyra avsmalnande ben (skivan på 0,74 m)
##   1: runt matbord ø 110 cm, vit skiva på en vit pelarfot med rund fotplatta (0,74 m)
##   2: skrivbord 140 x 65 cm, vit skiva på ekben med en vit lådhurts med tre lådor till höger (0,74 m)
##   3: kafébord ø 70 cm med ekskiva på en svart pelarfot med korsfot (0,74 m)
## Skivan, varje ben, sarg, lådfront och foten är egna slutna kroppar (ett ben som skjuts av fäller bordet).
## Ytor: "wood" (ek), "board" (vitlack), "metal" (fot, knoppar). data.color: skivans färg (sRGB).

const H = preload("res://content/kinds/_shared/home_furn.gd")
const B = preload("res://content/kinds/_shared/bedroom_geo.gd")

const TOP := 0.74


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 3)
	var d: Dictionary = e.get("data", {})
	var col: Variant = d.get("color", [])
	var key := "home_table:%d:%s" % [v, str(col)]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(v, col, style))
	return H.root_with(mesh)


static func _build(v: int, col: Variant, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	match v:
		0:
			_dining(S, B.color(col, B.OAK))
		1:
			_round(S, B.color(col, B.WHITE))
		2:
			_desk(S, B.color(col, B.WHITE))
		3:
			_cafe(S, B.color(col, B.OAK))
	return H.commit(S, style)


static func _dining(S: Dictionary, c: Color) -> void:
	var w: SurfaceTool = H.st(S, "wood", "oak")
	var hw := 0.9
	var hd := 0.45
	var t := 0.028
	B.board(w, Vector3(0, TOP - t * 0.5, 0), Vector3(hw, t * 0.5, hd), c, 0.004)
	# sarg: fyra brädor under skivan, indragna så att benen sitter i hörnen
	var ay := TOP - t - 0.045
	B.board(w, Vector3(0, ay, hd - 0.07), Vector3(hw - 0.12, 0.045, 0.01), c.darkened(0.06))
	B.board(w, Vector3(0, ay, -hd + 0.07), Vector3(hw - 0.12, 0.045, 0.01), c.darkened(0.06))
	for sx: float in [-1.0, 1.0]:
		B.board(w, Vector3(sx * (hw - 0.1), ay, 0), Vector3(0.01, 0.045, hd - 0.1), c.darkened(0.06))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			B.leg(w, sx * (hw - 0.085), sz * (hd - 0.07), TOP - t - 0.002, 0.018, 0.026, c.darkened(0.03))


static func _round(S: Dictionary, c: Color) -> void:
	var w: SurfaceTool = H.st(S, "board", "satin")
	var r := 0.55
	H.disc(w, Vector3(0, TOP - 0.026, 0), r, 0.026, 0.008, c, 56)
	# undersida: en kryssram som bär skivan, pelaren och fotplattan
	B.board(w, Vector3(0, TOP - 0.05, 0), Vector3(0.36, 0.022, 0.03), c.darkened(0.05))
	B.board(w, Vector3(0, TOP - 0.05, 0), Vector3(0.03, 0.022, 0.36), c.darkened(0.05))
	H.lathe_y(w, Vector3(0, 0.04, 0), [Vector2(0, 0), Vector2(0.075, 0), Vector2(0.06, 0.12), Vector2(0.05, 0.6),
		Vector2(0.06, TOP - 0.112), Vector2(0, TOP - 0.112)], c.darkened(0.02), 28)
	H.disc(w, Vector3(0, 0.0, 0), 0.25, 0.04, 0.012, c.darkened(0.04), 48)


static func _desk(S: Dictionary, c: Color) -> void:
	var w: SurfaceTool = H.st(S, "board", "satin")
	var wood: SurfaceTool = H.st(S, "wood", "oak")
	var metal: SurfaceTool = H.st(S, "metal", "metal")
	var hw := 0.7
	var hd := 0.325
	var t := 0.025
	B.board(w, Vector3(0, TOP - t * 0.5, 0), Vector3(hw, t * 0.5, hd), c, 0.003)
	# två ekben till vänster
	for sz: float in [-1.0, 1.0]:
		B.leg(wood, -hw + 0.06, sz * (hd - 0.06), TOP - t - 0.002, 0.016, 0.022)
	# lådhurts till höger: stomme och tre lådfronter
	var cx := hw - 0.22
	var chw := 0.2
	var y0 := 0.02
	var y1 := TOP - t - 0.006
	B.board(w, Vector3(cx, (y0 + y1) * 0.5, -0.01), Vector3(chw, (y1 - y0) * 0.5, hd - 0.03), c.darkened(0.03))
	var fh := (y1 - y0) / 3.0
	for k: int in 3:
		var fy := y0 + fh * (float(k) + 0.5)
		B.board(w, Vector3(cx, fy, hd - 0.03 + 0.008), Vector3(chw - 0.004, fh * 0.5 - 0.004, 0.008), c.lightened(0.02), 0.002)
		B.knob(metal, cx, fy + fh * 0.25, hd - 0.014, Color(0.75, 0.72, 0.66))
	# en låg ryggbräda mellan benen och hurtsen (stadga)
	B.board(w, Vector3(-0.1, TOP - t - 0.06, -hd + 0.03), Vector3(0.48, 0.05, 0.008), c.darkened(0.06))


static func _cafe(S: Dictionary, c: Color) -> void:
	var w: SurfaceTool = H.st(S, "wood", "oak")
	var metal: SurfaceTool = H.st(S, "metal", "metal_black")
	H.disc(w, Vector3(0, TOP - 0.024, 0), 0.35, 0.024, 0.006, c, 48)
	var mc := Color(0.1, 0.1, 0.1)
	H.rod(metal, Vector3(0, 0.03, 0), Vector3(0, TOP - 0.024, 0), 0.025, mc, 14)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		var d := Vector3(cos(a), 0, sin(a))
		H.rod(metal, Vector3(0, 0.02, 0), d * 0.28 + Vector3(0, 0.02, 0), 0.016, mc, 8)
