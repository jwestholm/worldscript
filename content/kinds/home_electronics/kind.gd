extends RefCounted
## Hemelektronik (PANG!): 0 spelkonsol (vit, svart galler ovanpå) med handkontroll, 1 golvhögtalare (valnöt,
## tyggaller, sockel med spikes), 2 stativhögtalare med synliga element (bas, diskant, basport), 3 bärbar dator
## halvöppen med skärmen på, 4 wifi-router med antenner och lysdioder, 5 retroradio (valnöt, tyggaller,
## skala bakom glas, vred), 6 fjärrkontroll. Ytorna är brottmaterial: plastic, rubber, metal, alu, screen,
## fabric, paper (baselementets kon), board/wood, glass, led, keys. Varje knapp, tangent, element och
## antenn är en egen sluten kropp. Origo mitt under föremålet; data.lift_m lyfter det (bord, hylla).

const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")
const SCREEN = preload("res://content/kinds/home_electronics/screen.gdshader")

const WALNUT := Color(0.4, 0.25, 0.15)
const BLACK := Color(0.045, 0.045, 0.05)
const WHITE := Color(0.93, 0.93, 0.92)
const Z := Vector3.BACK


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 6)
	var on := bool(p.get("on", true))
	var white := String(p.get("finish", "walnut")) == "white"
	var key := "home_electronics:%d:%s:%s" % [v, str(on), str(white)]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(v, on, style, white))
	var root := Node3D.new()
	root.add_child(H.mi(mesh, Vector3(0, float(p.get("lift_m", 0.0)), 0)))
	return root


static func _build(v: int, on: bool, style: Object, white: bool = false) -> ArrayMesh:
	var parts := PG.Parts.new()
	match v:
		0: _console(parts)
		1: _floor_speaker(parts, white)
		2: _shelf_speaker(parts)
		3: _laptop(parts)
		4: _router(parts)
		5: _radio(parts)
		6: _remote(parts)
	var mats := {
		"plastic": H.gloss_mat(style, "el_plastic", 0.28, 0.35),
		"rubber": H.gloss_mat(style, "el_rubber", 0.72),
		"metal": H.gloss_mat(style, "el_metal", 0.3, 0.0, 0.9),
		"alu": H.gloss_mat(style, "el_alu", 0.38, 0.0, 0.85),
		"fabric": H.gloss_mat(style, "el_fabric", 0.96),
		"paper": H.gloss_mat(style, "el_paper", 0.8),
		"board": H.gloss_mat(style, "el_veneer", 0.45, 0.25),
		"wood": H.gloss_mat(style, "el_wood", 0.42, 0.35),
		"keys": H.gloss_mat(style, "el_keys", 0.55),
		"glass": H.glass_mat(style, Color(0.95, 0.96, 0.95), 0.06, 0.6),
		"led": _led_mat(style, on),
	}
	if v == 3:
		var sm := ShaderMaterial.new()
		sm.shader = SCREEN
		sm.set_shader_parameter("on", 1.0 if on else 0.0)
		mats["screen"] = sm
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh


static func _led_mat(style: Object, on: bool) -> Material:
	return style.cached("home_el_led:%s" % str(on), func() -> Material:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.3
		m.emission_enabled = true
		m.emission = Color(0.6, 1.0, 0.7)
		m.emission_energy_multiplier = 2.5 if on else 0.0
		return m)


## Skiva kring z-axeln (knapp, vred, ring): profil (r, z) från axeln bak till axeln fram, vid o.
static func _zdisc(st: SurfaceTool, o: Vector3, prof: Array, col: Variant, seg: int = 20) -> void:
	H.revolve(st, prof, col, seg, o, Z, false, 35.0, Vector3.UP)


static func _yaw(a: float) -> Basis:
	return Basis(Vector3.UP, a)


static func _console(parts: PG.Parts) -> void:
	var pl := parts.get_st("plastic")
	var rb := parts.get_st("rubber")
	# kroppen 28 x 6,5 x 15 cm, liggande, med en indragen svart fot
	H.rbox(pl, Vector3(0, 0.036, 0), Vector3(0.139, 0.032, 0.076), 0.007, WHITE)
	H.rbox(rb, Vector3(0, 0.0025, 0), Vector3(0.125, 0.0025, 0.064), 0.002, BLACK)
	# runt galler ovanpå: koncentriska ringar
	var vp: Array = [Vector2(0.0, 0.0655), Vector2(0.056, 0.0655), Vector2(0.056, 0.0688)]
	var vc: Array = [BLACK, BLACK]
	for k: int in 9:
		var r := 0.056 - 0.006 * float(k + 1)
		vp.append(Vector2(maxf(r, 0.0), 0.0688 - 0.0004 * float(k % 2)))
		vc.append(Color(0.13, 0.13, 0.14) if k % 2 == 0 else BLACK)
	vp.append(Vector2(0.0, 0.0688))
	vc.append(BLACK)
	H.revolve(rb, vp, vc, 40, Vector3(0.068, 0, -0.018), Vector3.UP, false, 80.0)
	# front: strömknapp och en smal springa
	H.rbox(rb, Vector3(-0.09, 0.04, 0.0762), Vector3(0.03, 0.0012, 0.0012), 0.0008, BLACK)
	_zdisc(rb, Vector3(0.115, 0.036, 0.0755), [Vector2(0.0, 0.0), Vector2(0.004, 0.0), Vector2(0.004, 0.0015), Vector2(0.0, 0.0018)], Color(0.2, 0.2, 0.22), 12)
	# handkontrollen framför, lite snett
	var cb := _yaw(0.35)
	var co := Vector3(-0.04, 0.0, 0.17)
	var at := func(p: Vector3) -> Vector3: return co + cb * p
	H.rbox(pl, at.call(Vector3(0, 0.02, -0.004)), Vector3(0.05, 0.014, 0.032), 0.011, WHITE, cb)
	for sx: float in [-1.0, 1.0]:
		var gb := cb * Basis(Vector3.UP, -sx * 0.35) * Basis(Vector3.RIGHT, -0.25)
		H.rbox(pl, at.call(Vector3(sx * 0.047, 0.017, 0.018)), Vector3(0.019, 0.013, 0.036), 0.012, WHITE, gb)
	# styrspakar, knappar och styrkors
	for sx: float in [-1.0, 1.0]:
		var sp: Vector3 = at.call(Vector3(sx * 0.022, 0.034, 0.012 if sx > 0.0 else -0.008))
		H.revolve(rb, [Vector2(0.0, -0.004), Vector2(0.0055, -0.004), Vector2(0.0055, 0.004), Vector2(0.0075, 0.0055), Vector2(0.0072, 0.0075), Vector2(0.0, 0.007)], BLACK, 14, sp)
	var bc := [Color(0.2, 0.7, 0.25), Color(0.8, 0.15, 0.15), Color(0.2, 0.4, 0.85), Color(0.9, 0.75, 0.15)]
	for k: int in 4:
		var a := TAU * float(k) / 4.0
		H.ball(rb, at.call(Vector3(0.05 + cos(a) * 0.009, 0.033, -0.008 + sin(a) * 0.009)), 0.0037, bc[k], 10, 0.6)
	H.rbox(rb, at.call(Vector3(-0.05, 0.033, 0.012)), Vector3(0.0095, 0.0018, 0.003), 0.001, BLACK, cb)
	H.rbox(rb, at.call(Vector3(-0.05, 0.033, 0.012)), Vector3(0.003, 0.0019, 0.0095), 0.001, BLACK, cb)


static func _feet(st: SurfaceTool, hw: float, hd: float, y0: float, y1: float, col: Color) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			H.revolve(st, [Vector2(0.0, y0), Vector2(0.002, y0), Vector2(0.009, y1), Vector2(0.0, y1)], col, 12, Vector3(sx * hw, 0, sz * hd))


static func _floor_speaker(parts: PG.Parts, white: bool = false) -> void:
	var me := parts.get_st("metal")
	var bo := parts.get_st("board")
	var fa := parts.get_st("fabric")
	# spikes, sockel, låda 20 x 98 x 30 cm i valnöt, tyggaller över hela fronten och en liten bricka
	_feet(me, 0.105, 0.14, 0.0, 0.014, Color(0.1, 0.1, 0.1))
	H.rbox(me, Vector3(0, 0.019, 0), Vector3(0.125, 0.005, 0.165), 0.003, Color(0.08, 0.08, 0.085))
	# vitt utförande (finish "white"): vitlackerad låda och ljusgrått galler, som kameran ser
	H.rbox(bo, Vector3(0, 0.514, 0), Vector3(0.1, 0.49, 0.15), 0.012, Color(0.92, 0.92, 0.9) if white else WALNUT)
	H.rbox(fa, Vector3(0, 0.52, 0.153), Vector3(0.096, 0.47, 0.005), 0.004, Color(0.78, 0.78, 0.77) if white else Color(0.14, 0.14, 0.15))
	H.rbox(me, Vector3(0, 0.09, 0.1585), Vector3(0.015, 0.004, 0.0008), 0.0006, Color(0.75, 0.75, 0.76))


static func _shelf_speaker(parts: PG.Parts) -> void:
	var bo := parts.get_st("board")
	var rb := parts.get_st("rubber")
	var pa := parts.get_st("paper")
	var me := parts.get_st("metal")
	# låda 18 x 30 x 24 cm i valnöt med svart front
	H.rbox(bo, Vector3(0, 0.15, 0), Vector3(0.09, 0.15, 0.12), 0.01, WALNUT)
	H.rbox(bo, Vector3(0, 0.15, 0.1225), Vector3(0.086, 0.146, 0.003), 0.002, Color(0.07, 0.07, 0.075))
	var fz := 0.1255
	# baselementet: kantring, gummiupphängning, kon av papper med dammkåpa
	var wc := Vector3(0, 0.11, fz)
	H.revolve(me, [Vector2(0.061, 0.0), Vector2(0.069, 0.0), Vector2(0.0695, 0.002), Vector2(0.0685, 0.0035), Vector2(0.062, 0.0035), Vector2(0.061, 0.002)], Color(0.6, 0.6, 0.62), 48, wc, Z, true, 35.0, Vector3.UP)
	var sur: Array = [Vector2(0.05, -0.001), Vector2(0.061, -0.001)]
	sur.append_array([Vector2(0.06, 0.004), Vector2(0.0555, 0.0075), Vector2(0.051, 0.004)])
	H.revolve(rb, sur, Color(0.08, 0.08, 0.085), 40, wc, Z, true, 35.0, Vector3.UP)
	_zdisc(pa, wc, [Vector2(0.0, -0.02), Vector2(0.051, 0.0005), Vector2(0.0515, 0.0025), Vector2(0.021, -0.0135), Vector2(0.02, -0.0125),
		Vector2(0.016, -0.0055), Vector2(0.009, -0.0015), Vector2(0.0, -0.0005)], Color(0.15, 0.15, 0.16), 36)
	# diskanten: svart vågledare och en metallkalott
	var tc := Vector3(0, 0.236, fz)
	_zdisc(rb, tc, [Vector2(0.0, 0.0), Vector2(0.032, 0.0), Vector2(0.032, 0.003), Vector2(0.026, 0.004), Vector2(0.015, 0.0015), Vector2(0.0, 0.0015)], Color(0.08, 0.08, 0.085), 32)
	_zdisc(me, tc + Vector3(0, 0, 0.0012), [Vector2(0.0, 0.0), Vector2(0.0125, 0.0), Vector2(0.012, 0.004), Vector2(0.008, 0.0095), Vector2(0.0, 0.0115)], Color(0.78, 0.78, 0.8), 24)
	# basporten: en svart trattring
	H.revolve(rb, [Vector2(0.016, -0.03), Vector2(0.018, -0.03), Vector2(0.018, -0.003), Vector2(0.022, 0.001), Vector2(0.0195, 0.0015), Vector2(0.016, -0.003)],
		Color(0.03, 0.03, 0.035), 28, Vector3(0, 0.032, fz), Z, true, 35.0, Vector3.UP)


static func _laptop(parts: PG.Parts) -> void:
	var al := parts.get_st("alu")
	var ky := parts.get_st("keys")
	var sc := parts.get_st("screen")
	var silver := Color(0.74, 0.75, 0.77)
	# underdelen 31 x 1,5 x 21,5 cm
	H.rbox(al, Vector3(0, 0.0085, 0), Vector3(0.155, 0.0075, 0.1075), 0.006, silver)
	# tangentbordet: fem rader tangenter och ett mellanslag (egna kroppar)
	var kc := Color(0.1, 0.1, 0.11)
	var ks := 0.0168
	for row: int in 5:
		var z0 := -0.084 + float(row) * (ks + 0.0026)
		if row < 4:
			for col: int in 13:
				var x := -0.1265 + float(col) * (ks + 0.0025) + 0.004 * float(row % 2)
				H.rbox(ky, Vector3(x + ks * 0.5, 0.0165, z0 + ks * 0.5), Vector3(ks * 0.5, 0.0008, ks * 0.5), 0.0006, kc)
		else:
			for col: int in 4:
				var x := -0.1265 + float(col) * (ks + 0.0025)
				H.rbox(ky, Vector3(x + ks * 0.5, 0.0165, z0 + ks * 0.5), Vector3(ks * 0.5, 0.0008, ks * 0.5), 0.0006, kc)
			H.rbox(ky, Vector3(0.0, 0.0165, z0 + ks * 0.5), Vector3(0.048, 0.0008, ks * 0.5), 0.0006, kc)
			for col: int in 3:
				var x := 0.06 + float(col) * (ks + 0.0025)
				H.rbox(ky, Vector3(x + ks * 0.5, 0.0165, z0 + ks * 0.5), Vector3(ks * 0.5, 0.0008, ks * 0.5), 0.0006, kc)
	# styrplattan
	H.rbox(al, Vector3(0, 0.0161, 0.063), Vector3(0.056, 0.0004, 0.036), 0.0003, silver.darkened(0.08))
	# locket, öppet 110 grader kring gångjärnet bak
	var pivot := Vector3(0, 0.016, -0.104)
	var lb := Basis(Vector3.RIGHT, deg_to_rad(-110.0))
	H.rbox(al, pivot + lb * Vector3(0, 0.0035, 0.1025), Vector3(0.155, 0.003, 0.1025), 0.005, silver, lb)
	# skärmen: tunn platta på lockets insida, framsidan (vit vertexfärg) bär bilden
	var c := pivot + lb * Vector3(0, 0.0002, 0.104)
	var hx := lb.x * 0.15
	var hy := lb.y * 0.0004
	var hz := lb.z * 0.097
	var dark := Color(0.02, 0.02, 0.02)
	Geo.quad(sc, c - hy, -hx, -hz, Color.WHITE)
	Geo.quad(sc, c + hy, hz, hx, dark)
	Geo.quad(sc, c + hx, -hz, hy, dark)
	Geo.quad(sc, c - hx, hz, hy, dark)
	Geo.quad(sc, c + hz, hx, hy, dark)
	Geo.quad(sc, c - hz, -hx, hy, dark)


static func _router(parts: PG.Parts) -> void:
	var pl := parts.get_st("plastic")
	var rb := parts.get_st("rubber")
	var ld := parts.get_st("led")
	H.rbox(pl, Vector3(0, 0.024, 0), Vector3(0.11, 0.02, 0.072), 0.014, WHITE)
	H.rbox(rb, Vector3(0, 0.0018, 0), Vector3(0.095, 0.0018, 0.058), 0.0015, Color(0.2, 0.2, 0.21))
	# lysdioder i fronten
	for k: int in 5:
		var col := Color(0.4, 1.0, 0.5) if k != 2 else Color(0.95, 0.95, 1.0)
		H.rbox(ld, Vector3(-0.04 + 0.02 * float(k), 0.026, 0.0722), Vector3(0.0025, 0.0012, 0.0008), 0.0005, col)
	# antenner: tre svarta, i olika vinklar, på gångjärn bak
	for k: int in 3:
		var x := -0.07 + 0.07 * float(k)
		var tilt: float = [-0.25, 0.08, 0.3][k]
		var b := Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, -0.12)
		var hinge := Vector3(x, 0.03, -0.075)
		H.revolve(rb, [Vector2(0.0, -0.008), Vector2(0.007, -0.008), Vector2(0.007, 0.008), Vector2(0.0, 0.008)], Color(0.08, 0.08, 0.09), 12, hinge, Vector3.RIGHT)
		H.rbox(rb, hinge + b * Vector3(0, 0.075, 0), Vector3(0.0065, 0.07, 0.0045), 0.0035, Color(0.08, 0.08, 0.09), b)


static func _radio(parts: PG.Parts) -> void:
	var wd := parts.get_st("wood")
	var fa := parts.get_st("fabric")
	var gl := parts.get_st("glass")
	var pa := parts.get_st("paper")
	var me := parts.get_st("metal")
	var rb := parts.get_st("rubber")
	# lådan 30 x 18 x 13 cm i valnöt, rundade hörn
	H.rbox(wd, Vector3(0, 0.094, 0), Vector3(0.15, 0.088, 0.065), 0.02, Color(0.45, 0.28, 0.16))
	_feet(rb, 0.12, 0.045, 0.0, 0.006, Color(0.1, 0.1, 0.1))
	# tyggallret till vänster (vävt: små rutor i två toner)
	var gc := Vector3(-0.04, 0.094, 0.0655)
	var gw := 0.092
	var gh := 0.066
	_woven(fa, gc, gw, gh, 0.0025, 0.004, Color(0.56, 0.49, 0.38), Color(0.42, 0.36, 0.27))
	# en mässingslist runt gallret
	for s: float in [-1.0, 1.0]:
		H.rbox(me, gc + Vector3(0, s * (gh + 0.002), 0.001), Vector3(gw + 0.003, 0.0012, 0.0022), 0.0008, Color(0.78, 0.62, 0.36))
	# skalan: krämvitt papper med streck, röd visare, glas framför
	var dc := Vector3(0.105, 0.115, 0.0652)
	H.rbox(pa, dc, Vector3(0.032, 0.036, 0.001), 0.0008, Color(0.93, 0.89, 0.78))
	for k: int in 9:
		var y := -0.028 + 0.007 * float(k)
		Geo.box(pa, dc + Vector3(-0.012, y, 0.0012), Vector3(0.008 if k % 2 == 0 else 0.004, 0.0004, 0.0003), Color(0.15, 0.12, 0.1))
	Geo.box(me, dc + Vector3(0.004, -0.004, 0.0018), Vector3(0.018, 0.0007, 0.0004), Color(0.8, 0.12, 0.08))
	H.rbox(gl, dc + Vector3(0, 0, 0.0035), Vector3(0.034, 0.038, 0.001), 0.0008, Color.WHITE)
	# två vred
	for k: int in 2:
		var kc := Vector3(0.088 + 0.034 * float(k), 0.045, 0.065)
		_zdisc(me, kc, [Vector2(0.0, 0.0), Vector2(0.0125, 0.0), Vector2(0.0125, 0.012), Vector2(0.0115, 0.0155), Vector2(0.0, 0.0155)], Color(0.78, 0.78, 0.79), 24)


static func _remote(parts: PG.Parts) -> void:
	var pl := parts.get_st("plastic")
	var rb := parts.get_st("rubber")
	# 18 x 4,6 x 1,8 cm, liggande längs z
	H.rbox(pl, Vector3(0, 0.0095, 0), Vector3(0.023, 0.0095, 0.09), 0.008, Color(0.06, 0.06, 0.065))
	var top := 0.019
	var grey := Color(0.24, 0.24, 0.26)
	# röd strömknapp, styrring med mittknapp, sifferknappar
	H.revolve(rb, [Vector2(0.0, top - 0.001), Vector2(0.005, top - 0.001), Vector2(0.005, top + 0.0012), Vector2(0.0, top + 0.0015)], Color(0.75, 0.1, 0.08), 14, Vector3(-0.011, 0, -0.072))
	H.revolve(rb, [Vector2(0.009, top - 0.001), Vector2(0.0155, top - 0.001), Vector2(0.0155, top + 0.0012), Vector2(0.009, top + 0.0012)], grey, 28, Vector3(0, 0, -0.035), Vector3.UP, true, 35.0)
	H.revolve(rb, [Vector2(0.0, top - 0.001), Vector2(0.0065, top - 0.001), Vector2(0.0065, top + 0.0013), Vector2(0.0, top + 0.0016)], grey, 16, Vector3(0, 0, -0.035))
	for r: int in 4:
		for c: int in 3:
			H.rbox(rb, Vector3(-0.012 + 0.012 * float(c), top + 0.0002, 0.0 + 0.013 * float(r)), Vector3(0.0045, 0.0013, 0.0038), 0.0012, grey)
	for c: int in 2:
		H.rbox(rb, Vector3(-0.011 + 0.022 * float(c), top + 0.0002, 0.062), Vector3(0.004, 0.0013, 0.012), 0.0012, grey)


## Vävt tyg: tunn platta (centrum c, halva mått hw, hh, djup hd) vars framsida är ett rutnät i två toner
## (inslag och varp). Alla rutor delar hörn, så plattan är en enda sluten kropp.
static func _woven(st: SurfaceTool, c: Vector3, hw: float, hh: float, hd: float, cell: float, c1: Color, c2: Color) -> void:
	var nx := maxi(int(hw * 2.0 / cell), 1)
	var ny := maxi(int(hh * 2.0 / cell), 1)
	var f := Vector3.BACK
	for i: int in nx:
		for j: int in ny:
			var x0 := -hw + 2.0 * hw * float(i) / float(nx)
			var x1 := -hw + 2.0 * hw * float(i + 1) / float(nx)
			var y0 := -hh + 2.0 * hh * float(j) / float(ny)
			var y1 := -hh + 2.0 * hh * float(j + 1) / float(ny)
			var col := c1 if (i + j) % 2 == 0 else c2
			var a := c + Vector3(x0, y0, hd)
			var b := c + Vector3(x1, y0, hd)
			var d := c + Vector3(x1, y1, hd)
			var e := c + Vector3(x0, y1, hd)
			H.tri_n(st, a, b, d, f, f, f, f, col)
			H.tri_n(st, a, d, e, f, f, f, f, col)
	# kanterna och baksidan: hörnen på framsidans kant delas med rutnätet
	for i: int in nx:
		var x0 := -hw + 2.0 * hw * float(i) / float(nx)
		var x1 := -hw + 2.0 * hw * float(i + 1) / float(nx)
		for sy: float in [-1.0, 1.0]:
			var n := Vector3(0, sy, 0)
			H.tri_n(st, c + Vector3(x0, sy * hh, hd), c + Vector3(x1, sy * hh, hd), c + Vector3(x1, sy * hh, -hd), n, n, n, n, c2)
			H.tri_n(st, c + Vector3(x0, sy * hh, hd), c + Vector3(x1, sy * hh, -hd), c + Vector3(x0, sy * hh, -hd), n, n, n, n, c2)
	for j: int in ny:
		var y0 := -hh + 2.0 * hh * float(j) / float(ny)
		var y1 := -hh + 2.0 * hh * float(j + 1) / float(ny)
		for sx: float in [-1.0, 1.0]:
			var n := Vector3(sx, 0, 0)
			H.tri_n(st, c + Vector3(sx * hw, y0, hd), c + Vector3(sx * hw, y1, hd), c + Vector3(sx * hw, y1, -hd), n, n, n, n, c2)
			H.tri_n(st, c + Vector3(sx * hw, y0, hd), c + Vector3(sx * hw, y1, -hd), c + Vector3(sx * hw, y0, -hd), n, n, n, n, c2)
	var bk := Vector3.FORWARD
	H.tri_n(st, c + Vector3(-hw, -hh, -hd), c + Vector3(hw, -hh, -hd), c + Vector3(hw, hh, -hd), bk, bk, bk, bk, c2)
	H.tri_n(st, c + Vector3(-hw, -hh, -hd), c + Vector3(hw, hh, -hd), c + Vector3(-hw, hh, -hd), bk, bk, bk, bk, c2)
