extends RefCounted
## Stolar i ett modernt svenskt hem (PANG!). Lokalt: origo på golvet under sitsens mitt, framsidan mot +z
## (ryggen mot -z), som stolen "chair".
##   0: pinnstol i ljus ek: rund sits, fyra utåtställda ben, böjt ryggkrön på sju pinnar (sits 0,45 m)
##   1: vit skalstol av plast på fyra ekben med svarta metallstag (sits 0,45 m)
##   2: kontorsstol: grått tyg på sits och rygg, gaskolv och femarmat kryss på hjul (sits 0,48 m)
##   3: barstol i ek med fotstöd och låg rygg (sits 0,65 m)
## Sits, rygg, varje ben, pinne och stag är egna slutna kroppar. Ytor: "wood", "plastic", "fabric", "metal".
## data.color: sitsens färg (1, 2) eller träets (0, 3), sRGB.

const H = preload("res://content/kinds/_shared/home_furn.gd")
const B = preload("res://content/kinds/_shared/bedroom_geo.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 3)
	var d: Dictionary = e.get("data", {})
	var col: Variant = d.get("color", [])
	var key := "home_chair:%d:%s" % [v, str(col)]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(v, col, style))
	return H.root_with(mesh)


static func _build(v: int, col: Variant, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	match v:
		0:
			_spindle(S, B.color(col, B.OAK), 0.45, false)
		1:
			_shell(S, B.color(col, Color(0.95, 0.95, 0.93)))
		2:
			_office(S, B.color(col, Color(0.72, 0.74, 0.74)))
		3:
			_spindle(S, B.color(col, B.OAK), 0.65, true)
	return H.commit(S, style)


static func _splay_leg(st: SurfaceTool, top: Vector3, out: Vector3, h: float, r0: float, r1: float, c: Color) -> void:
	H.rod(st, top + out * 0.04 + Vector3(0, -h + 0.002, 0), top + Vector3(0, -0.004, 0), (r0 + r1) * 0.5, c, 10)


static func _spindle(S: Dictionary, c: Color, seat: float, bar: bool) -> void:
	var w: SurfaceTool = H.st(S, "wood", "oak")
	var r := 0.2 if not bar else 0.18
	H.disc(w, Vector3(0, seat - 0.035, 0), r, 0.035, 0.01, c, 36)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		var d := Vector3(cos(a), 0, sin(a))
		_splay_leg(w, d * (r - 0.05) + Vector3(0, seat - 0.035, 0), d, seat - 0.035, 0.014, 0.018, c.darkened(0.04))
	if bar:
		# fotstöd: en ring av fyra stag
		for k: int in 4:
			var a0: float = TAU * float(k) / 4.0 + PI * 0.25
			var a1: float = TAU * float(k + 1) / 4.0 + PI * 0.25
			var rr := r - 0.02
			H.rod(w, Vector3(cos(a0), 0, sin(a0)) * rr + Vector3(0, 0.24, 0), Vector3(cos(a1), 0, sin(a1)) * rr + Vector3(0, 0.24, 0), 0.011, c.darkened(0.06), 8)
	# rygg: pinnar upp till ett böjt krön
	var n := 7 if not bar else 5
	var back_h := 0.42 if not bar else 0.22
	var arc := 0.85
	var rb := r - 0.03
	for k: int in n:
		var a: float = -PI * 0.5 + (float(k) / float(n - 1) - 0.5) * arc * 2.0
		var p := Vector3(cos(a) * rb, seat, sin(a) * rb)
		H.rod(w, p, p + Vector3(0, back_h - 0.03, -0.03), 0.007, c, 8)
	var prev := Vector3.ZERO
	var segs := 10
	for k: int in segs + 1:
		var a: float = -PI * 0.5 + (float(k) / float(segs) - 0.5) * (arc * 2.0 + 0.2)
		var p := Vector3(cos(a) * (rb + 0.005), seat + back_h, sin(a) * (rb + 0.005) - 0.03)
		if k > 0:
			H.rod(w, prev, p, 0.016, c.darkened(0.02), 8)
		prev = p


static func _shell(S: Dictionary, c: Color) -> void:
	var p: SurfaceTool = H.st(S, "plastic", "plastic")
	var wood: SurfaceTool = H.st(S, "wood", "oak")
	var metal: SurfaceTool = H.st(S, "metal", "metal_black")
	var seat := 0.45
	# skalet: sits och rygg som två rundade, tunna skivor med en lätt vinkel
	H.rbox(p, Vector3(0, seat - 0.01, 0.01), Vector3(0.22, 0.012, 0.21), 0.01, c, Basis(Vector3.RIGHT, -0.06), 2)
	H.rbox(p, Vector3(0, seat + 0.2, -0.225), Vector3(0.21, 0.19, 0.012), 0.012, c, Basis(Vector3.RIGHT, -0.16), 2)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var top := Vector3(sx * 0.1, seat - 0.03, sz * 0.1)
			H.rod(wood, Vector3(sx * 0.19, 0.0, sz * 0.19), top, 0.013, B.OAK, 10)
	var mc := Color(0.12, 0.12, 0.12)
	H.rod(metal, Vector3(-0.15, 0.2, 0.15), Vector3(0.15, 0.2, -0.15), 0.004, mc, 6)
	H.rod(metal, Vector3(0.15, 0.2, 0.15), Vector3(-0.15, 0.2, -0.15), 0.004, mc, 6)


static func _office(S: Dictionary, c: Color) -> void:
	var f: SurfaceTool = H.st(S, "fabric", "fabric")
	var metal: SurfaceTool = H.st(S, "metal", "metal_black")
	var pl: SurfaceTool = H.st(S, "plastic", "plastic_matt")
	var seat := 0.48
	H.rbox(f, Vector3(0, seat - 0.035, 0.02), Vector3(0.24, 0.035, 0.23), 0.03, c, Basis(), 2)
	H.rbox(f, Vector3(0, seat + 0.3, -0.22), Vector3(0.22, 0.24, 0.03), 0.03, c, Basis(Vector3.RIGHT, 0.08), 2)
	var dark := Color(0.14, 0.14, 0.15)
	H.rbox(pl, Vector3(0, seat + 0.06, -0.2), Vector3(0.03, 0.07, 0.015), 0.006, dark, Basis(), 1)
	H.rod(metal, Vector3(0, 0.08, 0), Vector3(0, seat - 0.07, 0), 0.022, Color(0.55, 0.55, 0.56), 12)
	H.rbox(pl, Vector3(0, seat - 0.08, 0), Vector3(0.1, 0.012, 0.1), 0.006, dark, Basis(), 1)
	for k: int in 5:
		var a: float = TAU * float(k) / 5.0 + PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		H.rod(pl, Vector3(0, 0.08, 0), d * 0.3 + Vector3(0, 0.06, 0), 0.016, dark, 8)
		H.disc(pl, d * 0.3 + Vector3(0, 0.0, 0), 0.025, 0.045, 0.01, dark, 12)
