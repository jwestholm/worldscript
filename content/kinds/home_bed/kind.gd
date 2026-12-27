extends RefCounted
## Säng för PANG!:s sovrum. Lokalt: huvudgaveln mot väggen (-z), fotänden mot +z, origo på golvet mitt i
## sängens fotavtryck (gavel + ram).
##   0: dubbelsäng 160 x 200 med klädd huvudgavel (stoppade lodräta kanaler), klädd sängram på avsmalnande ekben,
##      madrass, bäddmadrass, täcke med mjuka veck och nedvikt kant, fyra kuddar (två sovkuddar, två prydnads)
##   1: enkelsäng 90 x 200 med vit ram (gavlar, sidor, ben), madrass, täcke och en kudde
##   2: dubbelsäng 160 x 200 med huvudgavel av ek, ram i ek, täcke, tre kuddar och en stickad pläd över fotänden
## Ytor: "fabric" (gavelns kanaler, ram, madrass, täcke), "cushion" (kuddar, lossnar en och en), "cloth" (pläd),
## "wood" (ben, ek- och vitlackad ram). Varje kudde, kanal, bräda och ben är en egen sluten kropp.
## data.color = gavelns och ramens tyg (0), data.duvet_color = täckets färg.

const H = preload("res://content/kinds/_shared/home_furn.gd")
const B = preload("res://content/kinds/_shared/bedroom_geo.gd")

const HEAD_T := 0.1     # huvudgavelns tjocklek (0)
const LEN := 2.0        # madrassens längd


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 2)
	var col: Color = B.color(p.get("color", []), Color(0.62, 0.6, 0.56))
	var duv: Color = B.color(p.get("duvet_color", []), [Color(0.95, 0.94, 0.91), Color(0.72, 0.78, 0.82), Color(0.9, 0.86, 0.8)][v])
	var key: String = "home_bed:%d:%s:%s" % [v, col.to_html(false), duv.to_html(false)]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(v, col, duv, style))
	return H.root_with(mesh)


static func _build(v: int, col: Color, duv: Color, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	var W: float = 0.9 if v == 1 else 1.6
	var hw: float = W * 0.5
	var zb: float = -(LEN + 0.04 + HEAD_T) * 0.5 # gavelns baksida (mot väggen)
	var z0: float = zb + HEAD_T                   # madrassens huvudände
	var z1: float = z0 + LEN                      # madrassens fotände
	var mat_bot: float = 0.34
	var mat_top: float = 0.56
	match v:
		0:
			_upholstered(S, hw, zb, z0, z1, col)
		1:
			mat_bot = 0.3
			mat_top = 0.5
			_white_frame(S, hw, zb, z0, z1)
		2:
			mat_bot = 0.32
			mat_top = 0.54
			_oak_frame(S, hw, zb, z0, z1)
	# madrass och bäddmadrass (tyg, vit/ljusgrå)
	var fab: SurfaceTool = H.st(S, H.key("fabric", "mattress"), "fabric")
	var mc := Color(0.9, 0.9, 0.88)
	H.rbox(fab, Vector3(0, (mat_bot + mat_top - 0.06) * 0.5, (z0 + z1) * 0.5), Vector3(hw - 0.006, (mat_top - 0.06 - mat_bot) * 0.5, LEN * 0.5 - 0.006), 0.03, mc, Basis(), 2, [0.003, 0.003, 0.006, 0.0, 0.003, 0.003], Callable(), 2)
	H.rbox(fab, Vector3(0, mat_top - 0.03 + 0.001, (z0 + z1) * 0.5), Vector3(hw - 0.004, 0.0295, LEN * 0.5 - 0.004), 0.025, mc.lightened(0.04), Basis(), 2, [0.0, 0.0, 0.008, 0.0, 0.0, 0.0], Callable(), 2)
	# täcke: ligger från strax under kuddarna till fotänden och hänger ner på sidorna och vid foten
	var duvet: SurfaceTool = H.st(S, H.key("fabric", "duvet"), "fabric")
	var dz0: float = z0 + 0.5
	var dz1: float = z1 + 0.03 if v != 1 else z1 - 0.012 # enkelsängen har fotgavel
	var dy0: float = mat_top - 0.2
	var dy1: float = mat_top + 0.05
	B.soft(duvet, Vector3(0, (dy0 + dy1) * 0.5, (dz0 + dz1) * 0.5), Vector3(hw + 0.045, (dy1 - dy0) * 0.5, (dz1 - dz0) * 0.5), 0.05, duv, Basis(), [0.0, 0.0, 0.03, 0.0, 0.0, 0.0], 0.016, 1.9, 11 + v, 1.0, 7)
	# nedvikt kant vid huvudänden (dubbelt lager som ligger ovanpå)
	B.soft(duvet, Vector3(0, dy1 + 0.012, dz0 + 0.16), Vector3(hw + 0.05, 0.022, 0.17), 0.02, duv.darkened(0.03), Basis(Vector3.RIGHT, -0.02), [0.0, 0.0, 0.01, 0.0, 0.004, 0.0], 0.006, 3.0, 23 + v, 1.0, 5)
	# kuddar
	var cush: SurfaceTool = H.st(S, "cushion", "fabric")
	var pc: Color = duv.lightened(0.15) if duv.get_luminance() < 0.8 else duv
	if v == 1:
		_pillow(cush, Vector3(0, mat_top, z0), 0.0, 0.0, pc, 0.34, 0.25, 31)
	else:
		_pillow(cush, Vector3(-hw * 0.5, mat_top, z0), 0.04, 0.0, pc, 0.34, 0.25, 41)
		_pillow(cush, Vector3(hw * 0.5, mat_top, z0), -0.05, 0.0, pc, 0.34, 0.25, 43)
		if v == 0:
			var acc: Color = col.darkened(0.25).lerp(Color(0.38, 0.45, 0.42), 0.6)
			_pillow(cush, Vector3(-0.22, mat_top + 0.02, z0 + 0.2), 0.1, 0.12, acc, 0.2, 0.2, 47)
			_pillow(cush, Vector3(0.24, mat_top + 0.02, z0 + 0.2), -0.12, -0.1, Color(0.82, 0.66, 0.45), 0.2, 0.2, 53)
		else:
			_pillow(cush, Vector3(0.0, mat_top + 0.02, z0 + 0.2), 0.06, 0.0, Color(0.55, 0.36, 0.28), 0.25, 0.18, 59)
			_throw(S, hw, z1, mat_top)
	return H.commit(S, style)


## 0: klädd sängram på ekben och en hög klädd huvudgavel med lodräta stoppade kanaler.
static func _upholstered(S: Dictionary, hw: float, zb: float, z0: float, z1: float, col: Color) -> void:
	var fab: SurfaceTool = H.st(S, "fabric", "fabric")
	var wood: SurfaceTool = H.st(S, "wood", "oak")
	var fw: float = hw + 0.03
	# ramen (sängbotten)
	H.rbox(fab, Vector3(0, 0.22, (z0 + z1) * 0.5 + 0.01), Vector3(fw, 0.12, LEN * 0.5 + 0.02), 0.025, col, Basis(), 2, [0.002, 0.002, 0.0, 0.0, 0.002, 0.0], Callable(), 2)
	for x: float in [-fw + 0.07, fw - 0.07]:
		for z: float in [z0 + 0.08, z1 - 0.05]:
			B.leg(wood, x, z, 0.1, 0.017, 0.024)
	# gaveln: baksida och kanaler
	var top: float = 1.18
	var gw: float = fw + 0.03
	H.rbox(fab, Vector3(0, (0.1 + top) * 0.5, zb + 0.025), Vector3(gw, (top - 0.1) * 0.5, 0.025), 0.02, col.darkened(0.06), Basis(), 2)
	var n: int = 6
	var cw: float = gw * 2.0 / float(n)
	for k: int in n:
		var cx: float = -gw + cw * (float(k) + 0.5)
		B.soft(fab, Vector3(cx, (0.3 + top) * 0.5 + 0.005, zb + 0.05 + 0.035), Vector3(cw * 0.5 - 0.002, (top - 0.3) * 0.5 - 0.005, 0.034), 0.03, col, Basis(), [0.004, 0.004, 0.006, 0.0, 0.016, 0.0], 0.002, 4.0, 70 + k, 0.0, 4)
	# ben under gaveln
	for x: float in [-gw + 0.05, gw - 0.05]:
		B.leg(wood, x, zb + 0.03, 0.1, 0.017, 0.022)


## 1: vit enkelsäng: stolpar, huvud- och fotgavel, sidosarger och ribbor (allt vitlackat trä).
static func _white_frame(S: Dictionary, hw: float, zb: float, z0: float, z1: float) -> void:
	var w: SurfaceTool = H.st(S, H.key("wood", "white"), "satin")
	var c: Color = B.WHITE
	var fw: float = hw + 0.025
	var post: float = 0.025
	for z: float in [zb + post + 0.03, z1 + post]:
		for sx: float in [-1.0, 1.0]:
			var ph: float = 0.92 if z < 0.0 else 0.55
			B.board(w, Vector3(sx * (fw - post), ph * 0.5, z), Vector3(post, ph * 0.5, post), c, 0.006)
	# huvudgavel: hel skiva mellan stolparna, fotgavel lägre
	B.board(w, Vector3(0, 0.6, zb + post + 0.03), Vector3(fw - post * 2.0, 0.28, 0.012), c, 0.004)
	B.board(w, Vector3(0, 0.38, z1 + post), Vector3(fw - post * 2.0, 0.12, 0.012), c, 0.004)
	# sidosarger
	for sx: float in [-1.0, 1.0]:
		B.board(w, Vector3(sx * (fw - 0.012), 0.28, (z0 + z1) * 0.5 + 0.01), Vector3(0.012, 0.07, LEN * 0.5 - 0.03), c, 0.003)
	# ribbor under madrassen (syns i glipan)
	var slat: SurfaceTool = H.st(S, H.key("wood", "slats"), "oak")
	for k: int in 14:
		var z: float = z0 + 0.08 + float(k) * (LEN - 0.16) / 13.0
		B.board(slat, Vector3(0, 0.29, z), Vector3(fw - 0.03, 0.008, 0.03), Color(0.85, 0.74, 0.56))


## 2: ekram: tjock huvudgavel av ek på två stolpar, sidosarger och fotsarg, fyrkantiga ben.
static func _oak_frame(S: Dictionary, hw: float, zb: float, z0: float, z1: float) -> void:
	var w: SurfaceTool = H.st(S, "wood", "oak")
	var c: Color = B.OAK
	var fw: float = hw + 0.03
	# gaveln: en bred skiva och två stolpar
	B.board(w, Vector3(0, 0.66, zb + 0.04), Vector3(fw + 0.02, 0.32, 0.018), c, 0.008)
	for sx: float in [-1.0, 1.0]:
		B.board(w, Vector3(sx * (fw + 0.02 - 0.03), 0.5, zb + 0.075), Vector3(0.03, 0.5, 0.017), c.darkened(0.04), 0.005)
	# sarger
	for sx: float in [-1.0, 1.0]:
		B.board(w, Vector3(sx * (fw - 0.012), 0.24, (z0 + z1) * 0.5 + 0.015), Vector3(0.012, 0.09, LEN * 0.5 + 0.015), c, 0.004)
	B.board(w, Vector3(0, 0.24, z1 + 0.03 - 0.012), Vector3(fw - 0.024, 0.09, 0.012), c, 0.004)
	# ben
	for sx: float in [-1.0, 1.0]:
		B.board(w, Vector3(sx * (fw - 0.035), 0.075, z1 - 0.03), Vector3(0.022, 0.075, 0.022), c.darkened(0.05), 0.004)


## Kudde som ligger lutad mot gaveln: at = (x, sängens ovansida, madrassens huvudände), roll i planet, yaw.
## hw2 = halva bredden, hh = halva höjden (kuddens längd upp mot gaveln).
static func _pillow(st: SurfaceTool, at: Vector3, roll: float, yaw: float, col: Color, hw2: float, hh: float, seed: int) -> void:
	var lean: float = 1.05 # lutning bakåt från lodrätt (radianer); 0 = står rakt upp
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -lean) * Basis(Vector3.FORWARD, roll)
	var t: float = 0.03
	var c := Vector3(at.x, at.y + sin(PI * 0.5 - lean) * hh + 0.045, at.z + 0.04 + cos(PI * 0.5 - lean) * hh)
	B.soft(st, c, Vector3(hw2, hh, t), 0.025, col, b, [0.0, 0.0, 0.0, 0.0, 0.05, 0.04], 0.004, 5.0, seed, 0.0, 5)


## Stickad pläd över fotänden: ligger tvärs över täcket och hänger ner på sidorna; flätor längs sängen.
static func _throw(S: Dictionary, hw: float, z1: float, mat_top: float) -> void:
	var st: SurfaceTool = H.st(S, "cloth", "fabric")
	var base := Color(0.55, 0.6, 0.55)
	var knit := func(q: Vector3, _n: Vector3) -> Color:
		var rib: float = absf(sin(q.x * 70.0))
		var row: float = absf(sin(q.z * 160.0 + q.y * 160.0)) * 0.3
		return base.darkened(0.2 * (1.0 - rib) + 0.06 * row)
	var y0: float = mat_top - 0.24
	var y1: float = mat_top + 0.085
	B.soft(st, Vector3(0, (y0 + y1) * 0.5, z1 - 0.28), Vector3(hw + 0.07, (y1 - y0) * 0.5, 0.33), 0.04, base, Basis(), [0.0, 0.0, 0.012, 0.0, 0.0, 0.0], 0.012, 2.6, 91, 1.0, 8, knit)
