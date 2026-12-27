extends RefCounted
## Byrå för PANG!:s sovrum. Lokalt: ryggen mot väggen (-z), lådorna mot +z, origo på golvet i mitten.
##   0: vit byrå 120 x 48 x 78 med sex lådor (två kolumner, tre rader) och stånghandtag i metall
##   1: byrå i ek 80 x 45 x 90 med fyra lådor och en spegel i ekram som står på skivan (överkant 1,7 m)
## Varje lådfront, skiva, sida och handtag är en egen sluten kropp; spegeln är ytan "mirror" (krossas).
## Skivans ovansida: 0,78 m (0) och 0,9 m (1): ställ småsaker där med y_off.

const H = preload("res://content/kinds/_shared/home_furn.gd")
const B = preload("res://content/kinds/_shared/bedroom_geo.gd")

const T := 0.018


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 1)
	var mesh: ArrayMesh = style.cached("home_dresser:%d" % v, func() -> ArrayMesh: return _build(v, style))
	return H.root_with(mesh)


static func _build(v: int, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	var oak: bool = v == 1
	var W: float = 1.2 if v == 0 else 0.8
	var D: float = 0.48 if v == 0 else 0.45
	var top: float = 0.78 if v == 0 else 0.9
	var hw: float = W * 0.5
	var hd: float = D * 0.5
	var col: Color = B.OAK if oak else B.WHITE
	var body: SurfaceTool = H.st(S, "wood", "oak") if oak else H.st(S, "board", "satin")
	var fronts: SurfaceTool = H.st(S, H.key("wood", "fronts"), "oak") if oak else H.st(S, H.key("board", "fronts"), "satin")
	var metal: SurfaceTool = H.st(S, "metal", "metal")
	var base: float = 0.1 if oak else 0.05
	var cz: float = -0.01
	var chd: float = hd - 0.01
	# skiva (lite tjockare, sticker ut en aning), sidor, botten, rygg
	B.board(body, Vector3(0, top - 0.011, 0.002), Vector3(hw + 0.004, 0.011, hd + 0.002), col, 0.004)
	for sx: float in [-1.0, 1.0]:
		B.board(body, Vector3(sx * (hw - T * 0.5), (base + top - 0.022) * 0.5, cz), Vector3(T * 0.5, (top - 0.022 - base) * 0.5, chd), col.darkened(0.02))
	B.board(body, Vector3(0, base + T * 0.5, cz), Vector3(hw - T, T * 0.5, chd), col)
	B.board(H.st(S, H.key("board", "back"), "matt"), Vector3(0, (base + top) * 0.5, cz - chd + 0.003), Vector3(hw - T, (top - base) * 0.5 - 0.012, 0.0025), col.darkened(0.08), 0.0005)
	if oak:
		var wood: SurfaceTool = H.st(S, H.key("wood", "legs"), "oak")
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				B.leg(wood, sx * (hw - 0.045), sz * (hd - 0.05), base, 0.014, 0.02)
	else:
		B.board(body, Vector3(0, base * 0.5, hd - 0.04), Vector3(hw - T - 0.01, base * 0.5, T * 0.5), col.darkened(0.06))
	# lådfronter
	var cols: int = 2 if v == 0 else 1
	var rows: int = 3 if v == 0 else 4
	var fz: float = cz + chd + 0.009
	var fy0: float = base + 0.004
	var fy1: float = top - 0.025
	var rh: float = (fy1 - fy0) / float(rows)
	var cw: float = (W - 0.004) / float(cols)
	for r: int in rows:
		for c: int in cols:
			var cx: float = -hw + 0.002 + cw * (float(c) + 0.5)
			var cy: float = fy0 + rh * (float(r) + 0.5)
			B.board(fronts, Vector3(cx, cy, fz), Vector3(cw * 0.5 - 0.0015, rh * 0.5 - 0.0015, 0.009), col.lightened(0.02) if not oak else col, 0.002)
			B.bar_handle(metal, Vector3(cx, cy + rh * 0.18, fz + 0.009 + 0.026), 0.16 if v == 0 else 0.22, Vector3.RIGHT, B.STEEL, 0.026)
	if oak:
		_mirror(S, top, hd, style)
	return B.commit(S, style, {"mirror": B.mirror_mat(style)})


## Spegel i ekram (fyra ribbor) som står på skivan på en liten fot, lätt bakåtlutad.
static func _mirror(S: Dictionary, top: float, hd: float, _style: Object) -> void:
	var frame: SurfaceTool = H.st(S, H.key("wood", "frame"), "oak")
	var mirror: SurfaceTool = H.st(S, "mirror", "")
	var c: Color = B.OAK.darkened(0.03)
	var mw: float = 0.3   # halva bredden
	var mh: float = 0.36  # halva höjden
	var fr: float = 0.035
	var tilt: float = 0.08
	var b := Basis(Vector3.RIGHT, -tilt)
	var base := Vector3(0, top + 0.03, -hd + 0.09)
	var cc: Vector3 = base + b * Vector3(0, mh, 0)
	# fot på skivan
	B.board(frame, Vector3(0, top + 0.015, -hd + 0.1), Vector3(mw * 0.7, 0.015, 0.05), c)
	for side: float in [-1.0, 1.0]:
		H.rbox(frame, cc + b * Vector3(side * (mw - fr * 0.5), 0, 0), Vector3(fr * 0.5, mh, 0.012), 0.003, c, b, 1)
		H.rbox(frame, cc + b * Vector3(0, side * (mh - fr * 0.5), 0), Vector3(mw - fr - 0.001, fr * 0.5, 0.012), 0.003, c, b, 1)
	B.mirror(mirror, cc + b * Vector3(0, 0, 0.002), Vector3(mw - fr + 0.004, mh - fr + 0.004, 0.0025), b)
