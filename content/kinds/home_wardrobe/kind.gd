extends RefCounted
## Garderob för PANG!:s sovrum. Lokalt: ryggen mot väggen (-z), dörrarna mot +z, origo på golvet i mitten.
##   0: vit garderob 100 x 60 x 200 med två dörrar, en hel spegel på vänster dörr, stånghandtag i metall
##   1: garderob i ek 150 x 60 x 200 med tre dörrar och stånghandtag
##   2: skjutdörrsgarderob 150 x 66 x 201: vit stomme, två skjutdörrar i aluminiumram på var sitt spår,
##      den vänstra med vita panelfält och den högra med två spegelfält (mittspröjs)
## Stommen (sidor, topp, botten, sockel, rygg) och varje dörr är egna slutna kroppar. Spegeln är ytan "mirror"
## (krossas), dörrar och stomme "board" eller "wood", handtag och skenor "metal".

const H = preload("res://content/kinds/_shared/home_furn.gd")
const B = preload("res://content/kinds/_shared/bedroom_geo.gd")

const HT := 2.0
const PLINTH := 0.07
const T := 0.018


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 2)
	var mesh: ArrayMesh = style.cached("home_wardrobe:%d" % v, func() -> ArrayMesh: return _build(v, style))
	return H.root_with(mesh)


static func _build(v: int, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	var W: float = 1.0 if v == 0 else 1.5
	var D: float = 0.66 if v == 2 else 0.6
	var ht: float = 2.01 if v == 2 else HT
	var hw: float = W * 0.5
	var hd: float = D * 0.5
	var oak: bool = v == 1
	var body: SurfaceTool = H.st(S, "wood", "oak") if oak else H.st(S, "board", "satin")
	var col: Color = B.OAK if oak else B.WHITE
	var metal: SurfaceTool = H.st(S, "metal", "metal")
	var mirror: SurfaceTool = H.st(S, "mirror", "") if v != 1 else null
	# stommen: dörrarna ligger framför (v0, v1) eller i spår innanför framkanten (v2)
	var cz: float = -0.012 if v != 2 else 0.0
	var chd: float = hd - 0.012 if v != 2 else hd
	for sx: float in [-1.0, 1.0]:
		B.board(body, Vector3(sx * (hw - T * 0.5), ht * 0.5, cz), Vector3(T * 0.5, ht * 0.5, chd), col)
	B.board(body, Vector3(0, ht - T * 0.5, cz), Vector3(hw - T, T * 0.5, chd), col)
	B.board(body, Vector3(0, PLINTH + T * 0.5, cz), Vector3(hw - T, T * 0.5, chd), col)
	B.board(body, Vector3(0, PLINTH * 0.5, cz + chd - 0.03), Vector3(hw - T, PLINTH * 0.5, T * 0.5), col.darkened(0.05))
	B.board(H.st(S, H.key("board", "back"), "matt"), Vector3(0, ht * 0.5, cz - chd + 0.003), Vector3(hw - T, ht * 0.5 - 0.002, 0.0025), col.darkened(0.08), 0.0005)
	var dz: float = cz + chd + 0.0095 # dörrens mitt (v0, v1)
	var door_top: float = ht - 0.003
	var door_bot: float = 0.003
	var dhh: float = (door_top - door_bot) * 0.5
	var dyc: float = (door_top + door_bot) * 0.5
	if v == 2:
		_sliding(S, hw, hd, ht, mirror, metal)
	else:
		var n: int = 2 if v == 0 else 3
		var dw: float = W / float(n)
		var door: SurfaceTool = H.st(S, H.key("wood", "doors"), "oak") if oak else H.st(S, H.key("board", "doors"), "satin")
		for k: int in n:
			var x0: float = -hw + dw * float(k)
			var cx: float = x0 + dw * 0.5
			B.board(door, Vector3(cx, dyc, dz), Vector3(dw * 0.5 - 0.0015, dhh, 0.0095), col.lightened(0.02) if not oak else col, 0.002)
			# handtaget vid dörrens kant mot grannen (mittdörren i v1: mot vänster)
			var hx: float = x0 + dw - 0.04 if k == 0 else x0 + 0.04
			B.bar_handle(metal, Vector3(hx, 1.0, dz + 0.0095 + 0.028), 0.32, Vector3.UP, B.STEEL, 0.028)
			if v == 0 and k == 0:
				# spegeln hålls under 1,4 m (motorn låter större delar vara hela): 1,37 m hög, överkant 1,8 m
				B.mirror(mirror, Vector3(cx - 0.012, 1.115, dz + 0.0095 + 0.0025), Vector3(dw * 0.5 - 0.075, 0.685, 0.0022))
	var mats: Dictionary = {"mirror": B.mirror_mat(style)}
	return B.commit(S, style, mats)


## Två skjutdörrar: vänster vit panel på det främre spåret, höger spegel på det bakre. Aluminiumram runt.
static func _sliding(S: Dictionary, hw: float, hd: float, ht: float, mirror: SurfaceTool, metal: SurfaceTool) -> void:
	var panel: SurfaceTool = H.st(S, H.key("board", "doors"), "satin")
	var alu := Color(0.78, 0.78, 0.77)
	# spår upptill och nertill längs framkanten
	B.board(metal, Vector3(0, ht - 0.025, hd - 0.035), Vector3(hw - T, 0.025, 0.035), alu, 0.002)
	B.board(metal, Vector3(0, PLINTH * 0.5 + 0.01, hd - 0.035), Vector3(hw - T, 0.01, 0.035), alu, 0.002)
	var dw: float = hw - T + 0.015
	var y0: float = PLINTH * 0.5 + 0.022
	var y1: float = ht - 0.052
	var yc: float = (y0 + y1) * 0.5
	var dh: float = (y1 - y0) * 0.5
	var fr: float = 0.025
	for k: int in 2:
		var sx: float = -1.0 if k == 0 else 1.0
		var cx: float = sx * (hw - T - dw * 0.5)
		var z: float = hd - 0.018 if k == 0 else hd - 0.05
		# ramens fyra delar
		for side: float in [-1.0, 1.0]:
			B.board(metal, Vector3(cx + side * (dw * 0.5 - fr * 0.5), yc, z), Vector3(fr * 0.5, dh, 0.011), alu, 0.002)
			B.board(metal, Vector3(cx, yc + side * (dh - fr * 0.5), z), Vector3(dw * 0.5 - fr - 0.001, fr * 0.5, 0.011), alu, 0.002)
		# delad fyllning: en mittspröjs och två fält (varje fält under 1,4 m så att det kan gå sönder)
		B.board(metal, Vector3(cx, yc, z), Vector3(dw * 0.5 - fr - 0.001, 0.008, 0.011), alu, 0.002)
		var ph: float = (dh - fr - 0.008) * 0.5
		for half: float in [-1.0, 1.0]:
			var py: float = yc + half * (0.008 + ph)
			if k == 0:
				B.board(panel, Vector3(cx, py, z), Vector3(dw * 0.5 - fr + 0.002, ph + 0.001, 0.006), B.WHITE.lightened(0.02), 0.001)
			else:
				B.mirror(mirror, Vector3(cx, py, z), Vector3(dw * 0.5 - fr + 0.002, ph + 0.001, 0.0025))
