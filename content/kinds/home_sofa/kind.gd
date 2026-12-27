extends RefCounted
## Modern soffa (lokalt: sitsen mot +z, ryggen mot väggen -z, origo på golvet i mitten av ryggens bredd).
##   0: tresitssoffa 2,2 m på ekben
##   1: hörnsoffa med schäslong till höger (sett framifrån), 2,6 m och 1,6 m djup schäslong, svarta klossfötter
##   2: tvåsitssoffa 1,7 m på ekben
## Stommen (sockel, armstöd, ryggstomme) är tyg; sittdynor, ryggdynor och prydnadskuddar är egna slutna,
## mjukt rundade kroppar i ytan "fabric" (motorn river hål i dem en och en). Fötterna är "wood" eller "metal".
## data.color = tygets färg, data.accent = prydnadskuddarnas färg.

const H = preload("res://content/kinds/_shared/home_furn.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")

const FOOT := 0.1     # fötternas höjd
const BASE_TOP := 0.3 # sockelns ovansida, sittdynorna börjar här
const SEAT_T := 0.15  # sittdynornas tjocklek
const BACK_T := 0.17  # ryggstommens tjocklek
const ARM_W := 0.15
const ARM_H := 0.62


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 2)
	var col: Color = H.color_param(p.get("color", []), Color(0.56, 0.56, 0.54))
	var acc: Color = H.color_param(p.get("accent", []), Color(0.78, 0.58, 0.24))
	var key: String = "home_sofa:%d:%s:%s" % [v, col.to_html(false), acc.to_html(false)]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(v, col, acc, style))
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	root.add_child(mi)
	return root


static func _build(v: int, col: Color, acc: Color, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	var fab: SurfaceTool = H.st(S, "fabric", "fabric")
	var feet: SurfaceTool
	var W: float = [2.2, 2.6, 1.7][v]
	var D: float = 0.92
	var hw: float = W * 0.5
	var hd: float = D * 0.5
	var frame_col: Color = col.darkened(0.04)
	var zb: float = -hd                 # baksidan
	var zs: float = -hd + BACK_T        # ryggstommens framsida
	var zf: float = hd                  # framkanten
	var xi0: float = -hw + ARM_W        # innanför vänster armstöd
	var xi1: float = hw - ARM_W         # innanför höger armstöd
	var chaise_w: float = 0.95
	var chaise_d: float = 1.6
	if v == 1:
		# schäslongen: egen sockel och dyna till höger, armstöd på utsidan längs hela djupet
		var xc: float = hw - chaise_w
		_frame_box(fab, Vector3(xc + (chaise_w - ARM_W) * 0.5, (FOOT + BASE_TOP) * 0.5, zb + chaise_d * 0.5 + BACK_T * 0.5), Vector3((chaise_w - ARM_W) * 0.5, (BASE_TOP - FOOT) * 0.5, (chaise_d - BACK_T) * 0.5), frame_col, 0.03)
		_frame_box(fab, Vector3((-hw + ARM_W + xc) * 0.5, (FOOT + BASE_TOP) * 0.5, (zs + zf) * 0.5), Vector3((xc - (-hw + ARM_W)) * 0.5, (BASE_TOP - FOOT) * 0.5, (zf - zs) * 0.5), frame_col, 0.03)
		_arm(fab, -hw + ARM_W * 0.5, zb, zf, frame_col)
		_arm(fab, hw - ARM_W * 0.5, zb, zb + chaise_d, frame_col)
		_back_frame(fab, -hw + ARM_W, hw - ARM_W, zb, frame_col)
		# dynor: två sittdynor i huvuddelen, en lång i schäslongen
		var mw: float = (xc - xi0) * 0.5
		for k: int in 2:
			_seat(fab, xi0 + mw * (float(k) + 0.5), mw * 0.5, zs, zf, col)
		_seat(fab, xc + (xi1 - xc) * 0.5, (xi1 - xc) * 0.5, zs, zb + chaise_d, col)
		for k: int in 2:
			_back_cushion(fab, xi0 + mw * (float(k) + 0.5), mw * 0.5, zs, col)
		_back_cushion(fab, xc + (xi1 - xc) * 0.5, (xi1 - xc) * 0.5, zs, col)
		_pillow(fab, Vector3(xi0 + 0.24, 0.0, zs), 0.2, -1.0, acc)
		_pillow(fab, Vector3(xi1 - 0.26, 0.0, zs), -0.15, 1.0, acc.lerp(Color(0.92, 0.9, 0.85), 0.75))
		feet = H.st(S, "metal", "metal_black")
		var fpts: Array = [Vector3(-hw + 0.08, 0, zb + 0.08), Vector3(-hw + 0.08, 0, zf - 0.08), Vector3(hw - 0.08, 0, zb + 0.08),
			Vector3(hw - 0.08, 0, zb + chaise_d - 0.08), Vector3(xc - 0.05, 0, zf - 0.08), Vector3(xc + 0.08, 0, zb + chaise_d - 0.08),
			Vector3(0, 0, zb + 0.08)]
		for fp: Vector3 in fpts:
			H.rbox(feet, fp + Vector3(0, FOOT * 0.5, 0), Vector3(0.03, FOOT * 0.5 - 0.0005, 0.03), 0.004, Color(0.07, 0.07, 0.07), Basis(), 1)
		return H.commit(S, style)
	# rak soffa: sockel, två armstöd, ryggstomme, n sitt- och ryggdynor
	var n: int = 3 if v == 0 else 2
	_frame_box(fab, Vector3(0, (FOOT + BASE_TOP) * 0.5, (zs + zf) * 0.5), Vector3((xi1 - xi0) * 0.5, (BASE_TOP - FOOT) * 0.5, (zf - zs) * 0.5), frame_col, 0.03)
	_arm(fab, -hw + ARM_W * 0.5, zb, zf, frame_col)
	_arm(fab, hw - ARM_W * 0.5, zb, zf, frame_col)
	_back_frame(fab, xi0, xi1, zb, frame_col)
	var cw: float = (xi1 - xi0) / float(n) * 0.5
	for k: int in n:
		var cx: float = xi0 + cw * (2.0 * float(k) + 1.0)
		_seat(fab, cx, cw, zs, zf, col)
		_back_cushion(fab, cx, cw, zs, col)
	_pillow(fab, Vector3(xi0 + 0.22, 0.0, zs), 0.22, -1.0, acc)
	if v == 0:
		_pillow(fab, Vector3(xi1 - 0.22, 0.0, zs), -0.18, 1.0, acc.lerp(Color(0.92, 0.9, 0.85), 0.75))
	feet = H.st(S, "wood", "oak")
	var oak := Color(0.66, 0.5, 0.33)
	var xs: Array = [-hw + 0.1, hw - 0.1]
	if v == 0:
		xs.append(0.0)
	for x: float in xs:
		for z: float in [zb + 0.08, zf - 0.08]:
			if x == 0.0 and z > 0.0:
				continue
			H.lathe_y(feet, Vector3(x, 0, z), [Vector2(0, 0), Vector2(0.014, 0), Vector2(0.016, 0.004), Vector2(0.022, FOOT - 0.001), Vector2(0, FOOT - 0.001)], oak, 14)
	return H.commit(S, style)


## Stommens delar: rundade, krympta en halv millimeter så att grannar aldrig delar hörn.
static func _frame_box(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, r: float) -> void:
	H.rbox(st, c, h - Vector3(0.0005, 0.0005, 0.0005), r, col, Basis(), 2)


## Armstöd: från foten till ARM_H, mjukt rundad överkant som buktar lite.
static func _arm(st: SurfaceTool, x: float, z0: float, z1: float, col: Color) -> void:
	var h := Vector3(ARM_W * 0.5 - 0.0005, (ARM_H - FOOT) * 0.5, (z1 - z0) * 0.5)
	H.rbox(st, Vector3(x, (FOOT + ARM_H) * 0.5, (z0 + z1) * 0.5), h, 0.055, col, Basis(), 3, [0.004, 0.004, 0.012, 0.0, 0.006, 0.0], Callable(), 2)


## Ryggstomme längs baksidan mellan armstöden.
static func _back_frame(st: SurfaceTool, x0: float, x1: float, zb: float, col: Color) -> void:
	var top: float = 0.7
	H.rbox(st, Vector3((x0 + x1) * 0.5, (FOOT + top) * 0.5, zb + BACK_T * 0.5), Vector3((x1 - x0) * 0.5 - 0.001, (top - FOOT) * 0.5, BACK_T * 0.5 - 0.0005), 0.05, col, Basis(), 3, [0.0, 0.0, 0.01, 0.0, 0.0, 0.0], Callable(), 2)


## Sittdyna: från ryggstommen till framkanten, kullrig ovansida och lite rundad framkant.
static func _seat(st: SurfaceTool, cx: float, hw: float, z0: float, z1: float, col: Color) -> void:
	var h := Vector3(hw - 0.004, SEAT_T * 0.5, (z1 - z0) * 0.5 + 0.005)
	H.rbox(st, Vector3(cx, BASE_TOP + SEAT_T * 0.5 + 0.001, (z0 + z1) * 0.5 + 0.008), h, 0.04, col, Basis(), 3, [0.006, 0.006, 0.02, 0.0, 0.012, 0.0], Callable(), 3)


## Ryggdyna: lutar bakåt mot ryggstommen, står på sittdynans bakre del. Kullrig framsida.
static func _back_cushion(st: SurfaceTool, cx: float, hw: float, zs: float, col: Color) -> void:
	var t: float = 0.19
	var hh: float = 0.22
	var tilt: float = 0.2
	var b := Basis(Vector3.RIGHT, -tilt)
	var y0: float = BASE_TOP + SEAT_T + 0.004
	var c := Vector3(cx, y0, zs + 0.012) + b * Vector3(0, hh, t * 0.5)
	H.rbox(st, c, Vector3(hw - 0.006, hh, t * 0.5), 0.07, col, b, 3, [0.01, 0.01, 0.012, 0.0, 0.035, 0.0], Callable(), 3)


## Prydnadskudde: lutad mot ryggdynan i ett hörn, kullrig på båda sidor. side = -1 vänster, 1 höger.
static func _pillow(st: SurfaceTool, at: Vector3, roll: float, side: float, col: Color) -> void:
	var s: float = 0.22
	var b := Basis(Vector3.UP, -side * 0.25) * Basis(Vector3.RIGHT, -0.42) * Basis(Vector3.FORWARD, roll)
	var c := Vector3(at.x, BASE_TOP + SEAT_T + s * 0.92, at.z + 0.27)
	# tunn i sömmen runt kanten, tjock på mitten
	H.rbox(st, c, Vector3(s, s, 0.022), 0.02, col, b, 3, [0.0, 0.0, 0.0, 0.0, 0.055, 0.055], Callable(), 5)
