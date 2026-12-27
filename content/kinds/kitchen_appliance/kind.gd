extends RefCounted
## Saker på köksbänken (PANG!): 0 mikrovågsugn, 1 vattenkokare, 2 brödrost, 3 kaffebryggare med glaskanna,
## 4 köksmaskin med skål, 5 knivblock med knivar, 6 skärbräda med bröd, 7 kryddhylla med glasburkar,
## 8 diskställ med tallrikar, glas och mugg, 9 hushållspappershållare. Ytnamn = brottmaterial: metal, enamel
## (lackerad plåt), chrome, plastic, rubber, glass, window (mikrons fönster, glas), tank (vattentank, plast),
## screen (displayer), oak, food, paper, porcelain, knife (knivskaft). Varje kniv, burk, lock, tallrik och glas
## är en egen sluten kropp. Origo mitt under saken på bänken; data.lift_m lyfter den (bänken = 0.9).

const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")
const K = preload("res://content/kinds/_shared/kitchen_geo.gd")

const DEFAULTS := [
	Color(0.72, 0.72, 0.71), Color(0.75, 0.75, 0.74), Color(0.86, 0.84, 0.78), Color(0.7, 0.71, 0.72), Color(0.72, 0.1, 0.1),
	Color(0.62, 0.46, 0.3), Color(0.64, 0.47, 0.3), Color(0.62, 0.46, 0.3), Color(0.93, 0.93, 0.92), Color(0.64, 0.47, 0.3),
]
const DARK := Color(0.07, 0.07, 0.075)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 9)
	var col: Color = H.color_param(p.get("color", []), DEFAULTS[v])
	var on := bool(p.get("on", false))
	var key := "kitchen_appliance:%d:%s:%s" % [v, col.to_html(false), str(on)]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(v, col, on, style))
	var root := Node3D.new()
	root.add_child(H.mi(mesh, Vector3(0, float(p.get("lift_m", 0.0)), 0)))
	return root


static func _build(v: int, col: Color, on: bool, style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	match v:
		0: _microwave(parts, col)
		1: _kettle(parts, col)
		2: _toaster(parts, col)
		3: _coffee(parts, col)
		4: _mixer(parts, col)
		5: _knife_block(parts, col)
		6: _cutting_board(parts, col)
		7: _spice_rack(parts, col)
		8: _dish_rack(parts, col)
		9: _towel_holder(parts, col)
	var mats := {
		"metal": K.steel(style),
		"enamel": H.gloss_mat(style, "k_enamel_paint", 0.22, 0.6, 0.15),
		"chrome": K.chrome(style),
		"plastic": K.plastic(style),
		"knife": H.gloss_mat(style, "k_knife", 0.3, 0.4),
		"rubber": K.rubber(style),
		"glass": K.clear_glass(style),
		"window": H.glass_mat(style, Color(0.05, 0.05, 0.055), 0.72, 0.95),
		"tank": H.glass_mat(style, Color(0.8, 0.84, 0.85), 0.35, 0.8),
		"screen": _display_mat(style, on),
		"oak": K.oak_mat(style),
		"food": K.matte(style, "food"),
		"paper": K.matte(style, "paper"),
		"porcelain": K.porcelain(style),
	}
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh


static func _display_mat(style: Object, on: bool) -> Material:
	return style.cached("k_display:%s" % str(on), func() -> Material:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.1
		m.clearcoat_enabled = true
		m.clearcoat = 0.8
		m.emission_enabled = on
		m.emission = Color(0.3, 0.9, 0.55)
		m.emission_energy_multiplier = 0.6
		return m)


static func _feet(parts: PG.Parts, xs: float, zs: float, r: float = 0.008, h: float = 0.008) -> void:
	var rb := parts.get_st("rubber")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			H.revolve(rb, [Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r, h + 0.001), Vector2(0.0, h + 0.001)], DARK, 10, Vector3(sx * xs, 0, sz * zs))


# --- 0 mikrovågsugn ---------------------------------------------------------------------

static func _microwave(parts: PG.Parts, col: Color) -> void:
	var mt := parts.get_st("metal")
	var pl := parts.get_st("plastic")
	var hw := 0.23
	var hh := 0.13
	var hd := 0.17
	var y0 := 0.008
	_feet(parts, hw - 0.04, hd - 0.04)
	H.rbox(mt, Vector3(0, y0 + hh, -0.01), Vector3(hw, hh, hd), 0.012, col, Basis(), 2, 2)
	var zf := -0.01 + hd
	# luckan: svart ram med ett mörkt fönster, handtagsfåra i högerkanten
	var fb := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
	var dx0 := -hw + 0.008
	var dx1 := 0.1
	var dc := Vector3((dx0 + dx1) * 0.5, y0 + hh, zf + 0.008)
	var dhw := (dx1 - dx0) * 0.5
	K.slab_hole(pl, dc, Vector3(dhw, 0.008, hh - 0.012), Vector2(-0.01, 0.0), Vector2(dhw - 0.045, hh - 0.05), DARK, fb)
	Geo.box(parts.get_st("window"), dc + Vector3(-0.01, 0, 0.0), Vector3(dhw - 0.04, hh - 0.045, 0.0025), Color.WHITE)
	# kaviteten bakom fönstret: ljusgrå insida med en glastallrik
	Geo.box(parts.get_st("enamel"), dc + Vector3(-0.01, 0, -0.0125), Vector3(dhw - 0.044, hh - 0.049, 0.004), Color(0.55, 0.55, 0.53))
	# manöverpanelen: display, vred och öppningsknapp
	var px := (dx1 + hw) * 0.5 + 0.002
	K.panel(pl, Vector3(px, y0 + hh, zf + 0.005), Vector3((hw - dx1) * 0.5 - 0.01, hh - 0.012, 0.005), Color(0.12, 0.12, 0.13), 0.003)
	Geo.box(parts.get_st("screen"), Vector3(px, y0 + hh * 2.0 - 0.05, zf + 0.0105), Vector3(0.04, 0.014, 0.0008), Color(0.03, 0.04, 0.035))
	H.revolve(parts.get_st("chrome"), [Vector2(0.0, 0.0), Vector2(0.022, 0.0), Vector2(0.023, 0.004), Vector2(0.023, 0.016), Vector2(0.02, 0.019), Vector2(0.0, 0.019)],
		K.CHROME, 20, Vector3(px, y0 + hh + 0.01, zf + 0.01), Vector3.BACK, false, 50.0)
	K.panel(pl, Vector3(px, y0 + 0.05, zf + 0.012), Vector3(0.04, 0.014, 0.004), Color(0.2, 0.2, 0.21), 0.003)


# --- 1 vattenkokare ---------------------------------------------------------------------

static func _kettle(parts: PG.Parts, col: Color) -> void:
	var pl := parts.get_st("plastic")
	var mt := parts.get_st("metal")
	# sockeln med sladd
	H.revolve(pl, [Vector2(0.0, 0.0), Vector2(0.088, 0.0), Vector2(0.09, 0.004), Vector2(0.088, 0.016), Vector2(0.0, 0.018)], DARK, 28)
	# kroppen (rostfri), avsmalnande mot locket
	var body := [Vector2(0.0, 0.019), Vector2(0.074, 0.019), Vector2(0.078, 0.024), Vector2(0.079, 0.04), Vector2(0.076, 0.15),
		Vector2(0.068, 0.205), Vector2(0.058, 0.226), Vector2(0.0, 0.228)]
	H.revolve(mt, body, col, 32, Vector3.ZERO, Vector3.UP, false, 35.0)
	# locket och knappen
	H.revolve(pl, [Vector2(0.0, 0.224), Vector2(0.06, 0.224), Vector2(0.058, 0.232), Vector2(0.045, 0.24), Vector2(0.0, 0.242)], DARK, 24)
	# pipen framåt (+x) och handtaget bakåt (-x)
	H.revolve(mt, [Vector2(0.0, 0.0), Vector2(0.026, 0.0), Vector2(0.016, 0.06), Vector2(0.0, 0.062)], col, 14,
		Vector3(0.05, 0.17, 0.0), Vector3(0.85, 0.53, 0.0).normalized(), false, 50.0)
	var hp: Array = []
	for k: int in 9:
		var a := lerpf(-PI * 0.45, PI * 0.5, float(k) / 8.0)
		hp.append(Vector3(-0.07 - 0.055 * cos(a), 0.13 + 0.085 * sin(a), 0.0))
	H.tube(pl, hp, 0.013, DARK, 10)
	# vattenmätare: en smal mörk ruta på sidan
	Geo.box(parts.get_st("window"), Vector3(-0.03, 0.1, 0.0735), Vector3(0.008, 0.05, 0.003), Color.WHITE, Basis(Vector3.UP, -0.4))


# --- 2 brödrost -------------------------------------------------------------------------

static func _toaster(parts: PG.Parts, col: Color) -> void:
	var pl := parts.get_st("plastic")
	var en := parts.get_st("enamel")
	H.rbox(pl, Vector3(0, 0.009, 0), Vector3(0.15, 0.009, 0.08), 0.006, DARK, Basis(), 2, 1)
	var prof := [Vector2(0.0, 0.016), Vector2(0.024, 0.016), Vector2(0.03, 0.024), Vector2(0.032, 0.05), Vector2(0.032, 0.16),
		Vector2(0.028, 0.177), Vector2(0.018, 0.186), Vector2(0.0, 0.188)]
	K.rrevolve(en, prof, Vector2(0.11, 0.035), col, 4)
	# två brödspringor (mörka) ovanpå
	for sz: float in [-1.0, 1.0]:
		Geo.box(pl, Vector3(0, 0.1885, sz * 0.025), Vector3(0.105, 0.0012, 0.012), Color(0.03, 0.03, 0.03))
	# spak och vred på gaveln (+x)
	K.panel(pl, Vector3(0.147, 0.14, 0.0), Vector3(0.012, 0.009, 0.02), DARK, 0.004)
	H.revolve(parts.get_st("chrome"), [Vector2(0.0, 0.0), Vector2(0.015, 0.0), Vector2(0.016, 0.012), Vector2(0.0, 0.014)], K.CHROME, 16,
		Vector3(0.14, 0.06, 0.0), Vector3.RIGHT, false, 50.0)


# --- 3 kaffebryggare --------------------------------------------------------------------

static func _coffee(parts: PG.Parts, col: Color) -> void:
	var mt := parts.get_st("metal")
	var pl := parts.get_st("plastic")
	# fot med värmeplatta
	H.rbox(mt, Vector3(0, 0.022, 0), Vector3(0.155, 0.022, 0.09), 0.01, col, Basis(), 2, 2)
	H.revolve(pl, [Vector2(0.0, 0.044), Vector2(0.07, 0.044), Vector2(0.07, 0.048), Vector2(0.0, 0.048)], DARK, 24, Vector3(-0.045, 0, 0.0))
	# pelaren till höger med strömbrytare och tanken ovanpå
	H.rbox(mt, Vector3(0.11, 0.2, -0.01), Vector3(0.04, 0.16, 0.06), 0.012, col, Basis(), 2, 2)
	H.revolve(pl, [Vector2(0.0, 0.0), Vector2(0.01, 0.0), Vector2(0.01, 0.006), Vector2(0.0, 0.006)], Color(0.75, 0.1, 0.08), 12,
		Vector3(0.11, 0.08, 0.05), Vector3.BACK)
	var tank := [Vector2(0.0, 0.36), Vector2(0.06, 0.36), Vector2(0.065, 0.37), Vector2(0.068, 0.5), Vector2(0.0, 0.5)]
	H.revolve(parts.get_st("tank"), tank, Color.WHITE, 24, Vector3(0.09, 0, -0.01))
	H.revolve(pl, [Vector2(0.0, 0.498), Vector2(0.07, 0.498), Vector2(0.071, 0.51), Vector2(0.0, 0.512)], DARK, 24, Vector3(0.09, 0, -0.01))
	# arm och filterhållare över kannan
	H.rbox(mt, Vector3(0.03, 0.33, -0.01), Vector3(0.06, 0.012, 0.03), 0.008, col, Basis(), 2, 1)
	H.revolve(pl, [Vector2(0.0, 0.245), Vector2(0.025, 0.245), Vector2(0.06, 0.315), Vector2(0.062, 0.322), Vector2(0.0, 0.322)], DARK, 24, Vector3(-0.045, 0, 0.0))
	# glaskannan med kaffe, lock och handtag
	var jc := Vector3(-0.045, 0.048, 0.0)
	var outer := [Vector2(0.06, 0.0), Vector2(0.066, 0.003), Vector2(0.072, 0.02), Vector2(0.074, 0.06), Vector2(0.066, 0.13),
		Vector2(0.055, 0.165), Vector2(0.056, 0.18)]
	H.revolve(parts.get_st("glass"), H.vessel_profile(outer, 0.002, 0.005, 3), Color.WHITE, 28, jc)
	H.revolve(parts.get_st("food"), [Vector2(0.0, 0.006), Vector2(0.06, 0.006), Vector2(0.069, 0.02), Vector2(0.071, 0.07), Vector2(0.0, 0.072)],
		Color(0.16, 0.08, 0.04), 24, jc)
	H.revolve(pl, [Vector2(0.0, 0.17), Vector2(0.058, 0.17), Vector2(0.06, 0.185), Vector2(0.05, 0.195), Vector2(0.0, 0.197)], DARK, 24, jc)
	H.tube(pl, [jc + Vector3(-0.055, 0.16, 0.0), jc + Vector3(-0.095, 0.15, 0.0), jc + Vector3(-0.1, 0.06, 0.0), jc + Vector3(-0.07, 0.04, 0.0)], 0.009, DARK, 8)


# --- 4 köksmaskin -----------------------------------------------------------------------

static func _mixer(parts: PG.Parts, col: Color) -> void:
	var en := parts.get_st("enamel")
	var mt := parts.get_st("metal")
	var ch := parts.get_st("chrome")
	# fot (ovalt rundad rektangel) och pelaren baktill
	K.rrevolve(en, [Vector2(0.0, 0.0), Vector2(0.05, 0.0), Vector2(0.055, 0.01), Vector2(0.055, 0.03), Vector2(0.045, 0.045), Vector2(0.0, 0.046)],
		Vector2(0.06, 0.13), col, 4)
	H.rbox(en, Vector3(0, 0.17, -0.13), Vector3(0.06, 0.14, 0.05), 0.04, col, Basis(), 3, 3)
	# huvudet: liggande svarvad kropp längs z
	var head := [Vector2(0.0, 0.0), Vector2(0.055, 0.004), Vector2(0.074, 0.03), Vector2(0.078, 0.07), Vector2(0.077, 0.18),
		Vector2(0.066, 0.23), Vector2(0.045, 0.255), Vector2(0.0, 0.262)]
	H.revolve(en, head, col, 28, Vector3(0, 0.33, -0.17), Vector3.BACK, false, 40.0, Vector3.UP)
	# navkåpa fram och hastighetsreglage
	H.revolve(ch, [Vector2(0.0, 0.0), Vector2(0.03, 0.0), Vector2(0.031, 0.01), Vector2(0.0, 0.014)], K.CHROME, 18, Vector3(0, 0.33, 0.088), Vector3.BACK)
	H.tube(ch, [Vector3(0.07, 0.34, -0.1), Vector3(0.09, 0.345, -0.1)], 0.006, K.CHROME, 8)
	# skålen i stål på fästet, med visp
	var bc := Vector3(0, 0.05, 0.035)
	H.revolve(mt, [Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.078, 0.008), Vector2(0.0, 0.01)], K.STEEL, 24, bc)
	var bowl := [Vector2(0.05, 0.008), Vector2(0.06, 0.012), Vector2(0.085, 0.04), Vector2(0.1, 0.09), Vector2(0.105, 0.15), Vector2(0.108, 0.17)]
	H.revolve(mt, H.vessel_profile(bowl, 0.0015, 0.012, 3), K.STEEL, 32, bc)
	var wp: Array = []
	for k: int in 13:
		var a := PI * float(k) / 12.0
		wp.append(Vector3(0.045 * cos(a), 0.29 - 0.17 * sin(a), 0.035))
	H.tube(ch, wp, 0.004, K.CHROME, 6)
	H.tube(ch, [Vector3(0, 0.27, 0.035), Vector3(0, 0.33, 0.035)], 0.007, K.CHROME, 8)


# --- 5 knivblock ------------------------------------------------------------------------

static func _knife_block(parts: PG.Parts, col: Color) -> void:
	var ok := parts.get_st("oak")
	var b := [Vector3(-0.055, 0, -0.06), Vector3(0.055, 0, -0.06), Vector3(0.055, 0, 0.08), Vector3(-0.055, 0, 0.08)]
	var t := [Vector3(-0.055, 0.25, -0.15), Vector3(0.055, 0.25, -0.15), Vector3(0.055, 0.21, -0.03), Vector3(-0.055, 0.21, -0.03)]
	Geo.hull(ok, b, t, col)
	# knivarna lutar som blocket; skaften sticker upp ur toppen
	var up := (Vector3(0, 0.23, -0.09) - Vector3(0, 0, 0.01)).normalized()
	var ry := Basis(Vector3.RIGHT, -acos(up.dot(Vector3.UP)))
	var kn := parts.get_st("knife")
	var slots := [Vector2(-0.03, -0.11), Vector2(0.0, -0.115), Vector2(0.03, -0.11), Vector2(-0.018, -0.06), Vector2(0.018, -0.06)]
	var lens := [0.12, 0.125, 0.11, 0.1, 0.095]
	for i: int in slots.size():
		var s: Vector2 = slots[i]
		var topy := 0.25 + (s.y + 0.15) / 0.12 * (0.21 - 0.25)
		var base := Vector3(s.x, topy - 0.01, s.y)
		var ln: float = lens[i]
		H.rbox(kn, base + up * (ln * 0.5), Vector3(0.0095, ln * 0.5, 0.013), 0.006, Color(0.06, 0.06, 0.065) if i != 1 else Color(0.25, 0.17, 0.11), ry, 2, 2)
		# nitar i skaftet
		H.revolve(parts.get_st("chrome"), [Vector2(0.0, 0.0), Vector2(0.003, 0.0), Vector2(0.003, 0.0205), Vector2(0.0, 0.0205)], K.CHROME, 8,
			base + up * (ln * 0.6) + Vector3(-0.01025, 0, 0), Vector3.RIGHT)


# --- 6 skärbräda med bröd ---------------------------------------------------------------

static func _cutting_board(parts: PG.Parts, col: Color) -> void:
	var ok := parts.get_st("oak")
	H.rbox(ok, Vector3(0, 0.0125, 0), Vector3(0.2, 0.0125, 0.13), 0.008, col, Basis(), 3, 2)
	var fd := parts.get_st("food")
	var crust := Color(0.6, 0.38, 0.18)
	var crumb := Color(0.9, 0.82, 0.62)
	# limpa: rundad kupol
	var prof := [Vector2(0.0, 0.025), Vector2(0.03, 0.025), Vector2(0.045, 0.04), Vector2(0.05, 0.07), Vector2(0.04, 0.1), Vector2(0.02, 0.112), Vector2(0.0, 0.115)]
	K.rrevolve(fd, prof, Vector2(0.05, 0.01), crust, 4, Vector3(-0.06, 0, -0.01))
	# två skivor som ligger omlott framför limpan
	for i: int in 2:
		var bb := Basis(Vector3.BACK, 0.1 + 0.08 * float(i)) * Basis(Vector3.UP, 0.15 * float(i))
		H.rbox(fd, Vector3(0.06 + 0.045 * float(i), 0.025 + 0.007 + 0.006 * float(i), 0.015), Vector3(0.045, 0.006, 0.042), 0.005, crumb, bb, 2, 1)


# --- 7 kryddhylla -----------------------------------------------------------------------

static func _spice_rack(parts: PG.Parts, col: Color) -> void:
	var ok := parts.get_st("oak")
	var hw := 0.17
	Geo.box(ok, Vector3(0, 0.006, 0), Vector3(hw, 0.006, 0.055), col)
	Geo.box(ok, Vector3(0, 0.12, -0.05), Vector3(hw - 0.012, 0.11, 0.005), col.darkened(0.04))
	for sx: float in [-1.0, 1.0]:
		Geo.box(ok, Vector3(sx * (hw - 0.006), 0.12, 0.0), Vector3(0.006, 0.108, 0.055), col)
	Geo.box(ok, Vector3(0, 0.125, -0.02), Vector3(hw - 0.0125, 0.005, 0.03), col)
	# relingar framför burkarna
	var ch := parts.get_st("chrome")
	for ry: float in [0.04, 0.16]:
		H.tube(ch, [Vector3(-hw + 0.012, ry, 0.045), Vector3(hw - 0.012, ry, 0.045)], 0.0025, K.CHROME, 6)
	var fills := [Color(0.72, 0.16, 0.08), Color(0.9, 0.66, 0.12), Color(0.36, 0.42, 0.2), Color(0.12, 0.1, 0.09),
		Color(0.5, 0.28, 0.14), Color(0.95, 0.94, 0.92), Color(0.62, 0.1, 0.06), Color(0.82, 0.55, 0.15)]
	var gl := parts.get_st("glass")
	var lid := parts.get_st("metal")
	var fd := parts.get_st("food")
	for i: int in 8:
		var row := i / 4
		var x := -0.12 + float(i % 4) * 0.08
		var y := 0.012 if row == 0 else 0.13
		var z := 0.01 if row == 0 else -0.018
		K.jar(gl, lid, fd, Vector3(x, y, z), 0.021, 0.075, Color(0.15, 0.15, 0.16), fills[i], 0.62, 18)


# --- 8 diskställ ------------------------------------------------------------------------

static func _dish_rack(parts: PG.Parts, col: Color) -> void:
	var pl := parts.get_st("plastic")
	# droppbricka
	var tray := [Vector2(0.0, 0.0), Vector2(0.02, 0.0), Vector2(0.026, 0.006), Vector2(0.028, 0.02), Vector2(0.026, 0.021),
		Vector2(0.022, 0.006), Vector2(0.0, 0.004)]
	K.rrevolve(pl, tray, Vector2(0.19, 0.135), col, 3)
	# trådställ: två ramar och pinnar för tallrikarna
	var ch := parts.get_st("chrome")
	var hx := 0.19
	var hz := 0.13
	for ry: float in [0.03, 0.12]:
		H.tube(ch, [Vector3(-hx, ry, -hz), Vector3(hx, ry, -hz), Vector3(hx, ry, hz), Vector3(-hx, ry, hz), Vector3(-hx, ry, -hz)], 0.0022, K.CHROME, 5)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			H.tube(ch, [Vector3(sx * hx, 0.008, sz * hz), Vector3(sx * hx, 0.12, sz * hz)], 0.0022, K.CHROME, 5)
	for k: int in 6:
		var x := -0.17 + float(k) * 0.035
		for sz: float in [-0.08, 0.08]:
			H.tube(ch, [Vector3(x, 0.03, sz), Vector3(x, 0.1, sz)], 0.002, K.CHROME, 5)
	# fyra tallrikar på högkant mellan pinnarna
	var por := parts.get_st("porcelain")
	for k: int in 4:
		var x := -0.155 + float(k) * 0.035
		var ax := Vector3(1.0, 0.0, 0.0).rotated(Vector3.BACK, 0.12)
		K.plate(por, Vector3(x, 0.135 - 0.01, 0.0), 0.24, K.PORC, 0.0, 28, ax)
	# två glas upp och ner och en mugg
	var gl := parts.get_st("glass")
	K.tumbler(gl, Vector3(0.07, 0.133, -0.06), 0.034, 0.1, 24, Vector3.DOWN)
	K.tumbler(gl, Vector3(0.07, 0.133, 0.05), 0.034, 0.1, 24, Vector3.DOWN)
	K.mug(por, Vector3(0.145, 0.033, 0.0), Color(0.3, 0.42, 0.55), 20, Vector3.BACK)


# --- 9 hushållspappershållare -----------------------------------------------------------

static func _towel_holder(parts: PG.Parts, col: Color) -> void:
	var ok := parts.get_st("oak")
	H.revolve(ok, [Vector2(0.0, 0.0), Vector2(0.072, 0.0), Vector2(0.075, 0.004), Vector2(0.075, 0.014), Vector2(0.071, 0.018), Vector2(0.0, 0.018)], col, 28)
	var ch := parts.get_st("chrome")
	H.tube(ch, [Vector3(0, 0.016, 0), Vector3(0, 0.31, 0)], 0.0065, K.CHROME, 10)
	H.ball(ch, Vector3(0, 0.315, 0), 0.011, K.CHROME, 12)
	var pa := parts.get_st("paper")
	H.revolve(pa, H.band_profile(0.021, 0.058, 0.022, 0.262), Color(0.97, 0.97, 0.95), 32, Vector3.ZERO, Vector3.UP, true)
	H.revolve(pa, H.band_profile(0.0185, 0.0208, 0.022, 0.262), Color(0.62, 0.48, 0.32), 16, Vector3.ZERO, Vector3.UP, true)
	# ett ark som lossnat från rullen (tangent framtill)
	Geo.box(pa, Vector3(0.055, 0.142, 0.0592), Vector3(0.055, 0.1195, 0.0008), Color(0.97, 0.97, 0.95))
