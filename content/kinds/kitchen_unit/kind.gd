extends RefCounted
## Modernt kök (PANG!), en sektion i köksraden: 0 bänkskåp med tre lådor, 1 diskbänksskåp med diskho i
## borstat stål och krom-kran, 2 bänkskåp med inbyggnadsugn och induktionshäll av svart glas, 3 väggskåp,
## 4 vitrinskåp (väggskåp med glasdörrar) med tallrikar, skålar, dricksglas och vinglas, 5 kyl/frys
## (fristående i rostfritt eller integrerad bakom luckor). Mått som ett IKEA-kök: bänk 90 cm hög och 60 cm
## djup, väggskåpen 35 cm djupa med underkanten på 1,45 m. Ytnamn = brottmaterial: board (luckor, fronter,
## sockel), carcass (stommen), stone/oak (bänkskivan), metal (handtag, ho, ugn, kyl), chrome (kran),
## hob (hällen, spricker), smoked (ugnsluckans rökglas), glass, porcelain, plastic, enamel (ugnens insida).
## Varje lucka, front, skiva, handtag och sak i skåpet är en egen sluten kropp. Origo på golvet mitt i
## sektionen, baksidan mot väggen vid z = -0.30 (så att möbleraren ställer den mot väggen), +z = framåt.

const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")
const K = preload("res://content/kinds/_shared/kitchen_geo.gd")
const HOB = preload("res://content/kinds/kitchen_unit/hob.gdshader")

const BACK := -0.3
const T := 0.018           # skivtjocklek
const GAP := 0.003         # springa mellan luckor
const TOP_Y := 0.86        # bänkskivans underkant
const TOP_H := 0.04
const BASE_FRONT := 0.262  # luckornas baksida (bänkskåp)
const WALL_FRONT := 0.032  # luckornas baksida (väggskåp)
const WALL_H := 0.75
const DOOR_T := 0.019


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 5)
	var w := snappedf(clampf(float(p.get("width_m", 0.6)), 0.3, 1.2), 0.05)
	if v == 2 or v == 5:
		w = maxf(w, 0.6)
	var cname := String(p.get("color", "white"))
	var tname := String(p.get("counter", "white_stone"))
	var top := bool(p.get("worktop", true))
	var endp := String(p.get("end_panel", "none"))
	var fr := String(p.get("fridge", "steel"))
	var my := snappedf(clampf(float(p.get("mount_y_m", 1.45)), 1.2, 1.8), 0.01)
	var on := bool(p.get("on", false))
	var ul := bool(p.get("under_light", true)) and (v == 3 or v == 4)
	var key := "kitchen_unit:%d:%.2f:%s:%s:%s:%s:%s:%.2f:%s:%s" % [v, w, cname, tname, str(top), endp, fr, my, str(on), str(ul)]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(v, w, cname, tname, top, endp, fr, my, on, ul, style))
	var root := Node3D.new()
	root.add_child(H.mi(mesh))
	if ul:
		# bänkbelysningen under väggskåpet: en varm spot utan skugga, släcks när LED-listen skjuts sönder
		var sp := SpotLight3D.new()
		sp.name = "Light"
		sp.light_color = Color(1.0, 0.86, 0.7)
		sp.light_energy = 1.1
		sp.spot_range = 1.1
		sp.spot_angle = 68.0
		sp.spot_attenuation = 0.9
		sp.shadow_enabled = false
		sp.position = Vector3(0, my - 0.02, BACK + 0.1)
		sp.rotation = Vector3(-PI * 0.5 + 0.25, 0, 0)
		root.add_child(sp)
	return root


static func _build(v: int, w: float, cname: String, tname: String, top: bool, endp: String, fr: String, my: float, on: bool, ul: bool,
		style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	var col := K.door_color(cname)
	var tcol := K.counter_color(tname)
	var tsurf := "oak" if tname == "oak" else "stone"
	match v:
		0, 1, 2:
			_plinth(parts, w, col)
			_base_carcass(parts, w, v != 2)
			if top:
				if v == 1:
					_worktop_sink(parts, w, tcol, tsurf)
				else:
					Geo.box(parts.get_st(tsurf), Vector3(0, TOP_Y + TOP_H * 0.5, 0.005), Vector3(w * 0.5, TOP_H * 0.5, 0.305), tcol)
			match v:
				0: _drawers(parts, w, col)
				1: _sink(parts, w, col)
				2: _oven_hob(parts, w, col)
			_end_panels(parts, endp, w, col, 0.0, TOP_Y, BACK, BASE_FRONT + DOOR_T)
		3, 4:
			_wall_cabinet(parts, w, col, my, v == 4)
			if ul:
				# LED-list under skåpets framkant (lyser), i en aluminiumprofil
				Geo.box(parts.get_st("bulb"), Vector3(0, my - 0.004, BACK + 0.1), Vector3(w * 0.5 - 0.04, 0.0025, 0.006), Color.WHITE)
				Geo.box(parts.get_st("metal"), Vector3(0, my - 0.0035, BACK + 0.1), Vector3(w * 0.5 - 0.035, 0.0035, 0.0095), Color(0.75, 0.75, 0.76))
			_end_panels(parts, endp, w, col, my, my + WALL_H, BACK, WALL_FRONT + DOOR_T)
		5:
			if fr == "integrated":
				_tall_integrated(parts, w, col, my)
				_end_panels(parts, endp, w, col, 0.0, my + WALL_H, BACK, BASE_FRONT + DOOR_T)
			else:
				_fridge_steel(parts)
	var mats := {
		"board": K.lacquer(style, cname == "oak"),
		"carcass": K.carcass_mat(style),
		"stone": K.stone(style, tname == "black_stone"),
		"oak": K.oak_mat(style),
		"metal": K.steel(style),
		"chrome": K.chrome(style),
		"enamel": H.gloss_mat(style, "k_enamel", 0.25, 0.4),
		"smoked": H.glass_mat(style, Color(0.06, 0.06, 0.065), 0.82, 0.96),
		"glass": K.clear_glass(style),
		"porcelain": K.porcelain(style),
		"plastic": K.plastic(style),
		"hob": _hob_mat(style, on),
		"bulb": _led_mat(style),
	}
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh


static func _led_mat(style: Object) -> Material:
	return style.cached("kitchen_led_strip", func() -> Material:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.95, 0.88)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.86, 0.68)
		m.emission_energy_multiplier = 3.0
		return m)


static func _hob_mat(style: Object, on: bool) -> Material:
	return style.cached("kitchen_hob:%s" % str(on), func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = HOB
		m.set_shader_parameter("center", Vector2(0.0, 0.0))
		m.set_shader_parameter("on", 1.0 if on else 0.0)
		return m)


# --- bänkskåp -------------------------------------------------------------------------

## Sockeln: indragen 5 cm bakom luckorna, luckornas färg.
static func _plinth(parts: PG.Parts, w: float, col: Color) -> void:
	Geo.box(parts.get_st("board"), Vector3(0, 0.05, 0.204), Vector3(w * 0.5, 0.0495, 0.008), col.darkened(0.06))


## Stommen: sidor, botten, rygg, två överliggare och (med luckor) en hyllplan. Små glapp så att varje skiva
## blir en egen del.
static func _base_carcass(parts: PG.Parts, w: float, shelf: bool) -> void:
	var st := parts.get_st("carcass")
	var c := K.CARCASS
	var hw := w * 0.5
	var zc := (BACK + 0.005 + BASE_FRONT - 0.001) * 0.5
	var hd := (BASE_FRONT - 0.001 - BACK - 0.005) * 0.5
	var y0 := 0.1
	var y1 := TOP_Y - 0.001
	for sx: float in [-1.0, 1.0]:
		Geo.box(st, Vector3(sx * (hw - T * 0.5 - 0.0005), (y0 + y1) * 0.5, zc), Vector3(T * 0.5, (y1 - y0) * 0.5, hd), c)
	var iw := hw - T - 0.0015
	Geo.box(st, Vector3(0, y0 + T * 0.5 + 0.0005, zc + 0.0007), Vector3(iw, T * 0.5, hd - 0.001), c)
	Geo.box(st, Vector3(0, (y0 + y1) * 0.5, BACK + 0.0085), Vector3(iw - 0.0007, (y1 - y0) * 0.5 - 0.0012, 0.0025), c.darkened(0.04))
	Geo.box(st, Vector3(0, y1 - T * 0.5 - 0.0004, BASE_FRONT - 0.052), Vector3(iw - 0.0004, T * 0.5, 0.05), c)
	Geo.box(st, Vector3(0, y1 - T * 0.5 - 0.0004, BACK + 0.062), Vector3(iw - 0.0004, T * 0.5, 0.05), c)
	if shelf:
		Geo.box(st, Vector3(0, 0.47, zc + 0.01), Vector3(iw - 0.0009, T * 0.5, hd - 0.03), c)


## Luckor (1 om smalare än 70 cm, annars 2) mellan y0 och y1 vid z0 (luckans baksida), med handtag.
## handle: "top" (vågrätt överst, lådor), "upper" (lodrätt upptill vid öppningssidan), "lower" (lodrätt nertill).
static func _doors(parts: PG.Parts, w: float, col: Color, y0: float, y1: float, z0: float, handle: String) -> void:
	var n := 1 if w < 0.7 else 2
	var dw := (w - GAP * float(n + 1)) / float(n)
	var bd := parts.get_st("board")
	var mt := parts.get_st("metal")
	for i: int in n:
		var cx := -w * 0.5 + GAP + dw * 0.5 + float(i) * (dw + GAP)
		K.panel(bd, Vector3(cx, (y0 + y1) * 0.5, z0 + DOOR_T * 0.5), Vector3(dw * 0.5, (y1 - y0) * 0.5, DOOR_T * 0.5), col)
		# öppningssidan: höger för en ensam lucka, mot mitten för två
		var side := 1.0 if (n == 1 or i == 0) else -1.0
		var hx := cx + side * (dw * 0.5 - 0.045)
		match handle:
			"upper":
				K.bar_handle(mt, Vector3(hx, y1 - 0.12, 0), 0.128, z0 + DOOR_T, true, K.STEEL)
			"lower":
				K.bar_handle(mt, Vector3(hx, y0 + 0.11, 0), 0.128, z0 + DOOR_T, true, K.STEEL)


static func _drawers(parts: PG.Parts, w: float, col: Color) -> void:
	var bd := parts.get_st("board")
	var mt := parts.get_st("metal")
	var rows := [[0.1, 0.4], [0.4, 0.655], [0.655, 0.858]]
	var hl := minf(0.32, w * 0.55)
	for r: Array in rows:
		var y0 := float(r[0]) + GAP * 0.5
		var y1 := float(r[1]) - GAP * 0.5
		K.panel(bd, Vector3(0, (y0 + y1) * 0.5, BASE_FRONT + DOOR_T * 0.5), Vector3(w * 0.5 - GAP, (y1 - y0) * 0.5, DOOR_T * 0.5), col)
		K.bar_handle(mt, Vector3(0, y1 - 0.045, 0), hl, BASE_FRONT + DOOR_T, false, K.STEEL)
	# lådornas insida syns om fronten skjuts sönder: en låda med bestick-insats i översta raden
	var cs := parts.get_st("carcass")
	var iw := w * 0.5 - T - 0.03
	for r: Array in rows:
		var by := float(r[0]) + 0.03
		var bh := (float(r[1]) - float(r[0])) * 0.55
		Geo.box(cs, Vector3(0, by + 0.006, 0.0), Vector3(iw, 0.006, 0.23), K.CARCASS.darkened(0.03))
		for sx: float in [-1.0, 1.0]:
			Geo.box(cs, Vector3(sx * (iw + 0.008), by + bh * 0.5, 0.0), Vector3(0.006, bh * 0.5, 0.235), Color(0.55, 0.56, 0.57))
		Geo.box(cs, Vector3(0, by + bh * 0.5, -0.236), Vector3(iw + 0.001, bh * 0.5, 0.006), Color(0.55, 0.56, 0.57))


## Bänkskivan med hål för diskhon (en sluten kropp).
static func _worktop_sink(parts: PG.Parts, w: float, tcol: Color, tsurf: String) -> void:
	var ih := _sink_inner(w)
	var core := ih - Vector2(0.03, 0.03)
	var hole := core + Vector2(0.03 + 0.0012 + 0.005, 0.03 + 0.0012 + 0.005)
	K.slab_hole(parts.get_st(tsurf), Vector3(0, TOP_Y + TOP_H * 0.5, 0.005), Vector3(w * 0.5, TOP_H * 0.5, 0.305),
		Vector2(0, 0.02 - 0.005), hole, tcol)


static func _sink_inner(w: float) -> Vector2:
	return Vector2(minf(0.2, w * 0.5 - 0.09), 0.18)


static func _sink(parts: PG.Parts, w: float, col: Color) -> void:
	_doors(parts, w, col, 0.1 + GAP * 0.5, TOP_Y - 0.002, BASE_FRONT, "upper")
	var ih := _sink_inner(w)
	var R := 0.03
	var t := 0.0012
	var yt := TOP_Y + TOP_H
	var yb := yt - 0.19
	var fl := 0.04
	# hon: insida och utsida i ett stycke, med en fläns som vilar på bänkskivan
	var prof := [Vector2(0.0, yb - t), Vector2(R + t - 0.006, yb - t), Vector2(R + t, yb + 0.006), Vector2(R + t, yt),
		Vector2(R + t + fl, yt), Vector2(R + t + fl, yt + 0.0022), Vector2(R + t + fl - 0.002, yt + 0.003), Vector2(R + 0.004, yt + 0.003),
		Vector2(R, yt - 0.002), Vector2(R, yb + 0.008), Vector2(R - 0.008, yb), Vector2(0.0, yb)]
	var core := ih - Vector2(R, R)
	K.rrevolve(parts.get_st("metal"), prof, core, K.STEEL, 3, Vector3(0, 0, 0.02))
	# silen i botten
	var ch := parts.get_st("chrome")
	H.revolve(ch, [Vector2(0.0, yb - 0.001), Vector2(0.036, yb - 0.001), Vector2(0.038, yb + 0.002), Vector2(0.03, yb + 0.003), Vector2(0.0, yb + 0.0015)],
		K.CHROME, 20, Vector3(0, 0, 0.02 + ih.y - 0.09))
	# kranen: hög pip i krom, engreppsblandare på sidan
	var tz := 0.02 - ih.y - R - fl - 0.03
	var base := Vector3(0, yt, tz)
	H.revolve(ch, [Vector2(0.0, 0.0), Vector2(0.026, 0.0), Vector2(0.026, 0.004), Vector2(0.022, 0.01), Vector2(0.02, 0.16), Vector2(0.017, 0.17), Vector2(0.0, 0.172)],
		K.CHROME, 20, base, Vector3.UP, false, 50.0)
	var pts: Array = []
	for k: int in 11:
		var a := PI * float(k) / 10.0
		pts.append(base + Vector3(0, 0.15 + 0.09 * sin(a), 0.075 - 0.075 * cos(a)))
	pts.append(base + Vector3(0, 0.12, 0.15))
	H.tube(ch, pts, 0.0105, K.CHROME, 12)
	H.tube(ch, [base + Vector3(0.018, 0.12, 0), base + Vector3(0.03, 0.13, 0), base + Vector3(0.075, 0.15, -0.01)], 0.0055, K.CHROME, 8)
	# avloppet (syns om luckan skjuts sönder)
	var pl := parts.get_st("plastic")
	var dz := 0.02 + ih.y - 0.09
	var gray := Color(0.8, 0.8, 0.79)
	H.tube(pl, [Vector3(0, yb - 0.01, dz), Vector3(0, yb - 0.16, dz), Vector3(0, yb - 0.22, dz - 0.05), Vector3(0, yb - 0.16, dz - 0.12),
		Vector3(0, yb - 0.12, BACK + 0.06), Vector3(0, yb - 0.12, BACK + 0.012)], 0.02, gray, 12)


# --- ugn och häll -----------------------------------------------------------------------

static func _oven_hob(parts: PG.Parts, w: float, col: Color) -> void:
	var bd := parts.get_st("board")
	var mt := parts.get_st("metal")
	var ch := parts.get_st("chrome")
	# låda under ugnen
	K.panel(bd, Vector3(0, (0.1 + 0.238) * 0.5 + 0.0005, BASE_FRONT + DOOR_T * 0.5), Vector3(w * 0.5 - GAP, (0.238 - 0.1) * 0.5 - GAP * 0.5, DOOR_T * 0.5), col)
	K.bar_handle(mt, Vector3(0, 0.238 - 0.04, 0), minf(0.32, w * 0.55), BASE_FRONT + DOOR_T, false, K.STEEL)
	var ow := 0.297
	var y0 := 0.242
	var y1 := 0.838
	var zf := BASE_FRONT
	# ugnsrummet: emaljerad låda (bak, sidor, tak, botten) bakom luckan
	var en := parts.get_st("enamel")
	var ec := Color(0.13, 0.14, 0.16)
	var cy0 := y0 + 0.03
	var cy1 := y1 - 0.13
	var cw := ow - 0.045
	Geo.box(en, Vector3(0, (cy0 + cy1) * 0.5, -0.24), Vector3(cw, (cy1 - cy0) * 0.5, 0.006), ec)
	for sx: float in [-1.0, 1.0]:
		Geo.box(en, Vector3(sx * (cw + 0.007), (cy0 + cy1) * 0.5, -0.0), Vector3(0.006, (cy1 - cy0) * 0.5 + 0.012, 0.235), ec)
	Geo.box(en, Vector3(0, cy1 + 0.006, 0.0), Vector3(cw - 0.0005, 0.006, 0.234), ec)
	Geo.box(en, Vector3(0, cy0 - 0.006, 0.0), Vector3(cw - 0.0005, 0.006, 0.234), ec)
	# galler och en plåt
	var ry := cy0 + 0.17
	var rack: Array = [Vector3(-cw + 0.01, ry, -0.22), Vector3(cw - 0.01, ry, -0.22), Vector3(cw - 0.01, ry, 0.2), Vector3(-cw + 0.01, ry, 0.2), Vector3(-cw + 0.01, ry, -0.22)]
	H.tube(ch, rack, 0.003, K.CHROME, 6)
	for k: int in 7:
		var x := lerpf(-cw + 0.04, cw - 0.04, float(k) / 6.0)
		H.tube(ch, [Vector3(x, ry + 0.0045, -0.215), Vector3(x, ry + 0.0045, 0.195)], 0.0022, K.CHROME, 5)
	Geo.box(en, Vector3(0, cy0 + 0.08, -0.02), Vector3(cw - 0.012, 0.008, 0.2), Color(0.09, 0.09, 0.1))
	# manöverpanel: borstat stål, två vred och en display
	var py0 := y1 - 0.095
	K.panel(mt, Vector3(0, (py0 + y1) * 0.5, zf + 0.012), Vector3(ow, (y1 - py0) * 0.5, 0.012), K.STEEL, 0.002)
	for sx: float in [-1.0, 1.0]:
		var kp := Vector3(sx * 0.2, (py0 + y1) * 0.5, zf + 0.024)
		H.revolve(ch, [Vector2(0.0, 0.0), Vector2(0.019, 0.0), Vector2(0.02, 0.003), Vector2(0.02, 0.018), Vector2(0.018, 0.021), Vector2(0.0, 0.021)],
			K.CHROME, 18, kp, Vector3.BACK, false, 50.0)
	Geo.box(parts.get_st("hob"), Vector3(0, (py0 + y1) * 0.5, zf + 0.0245), Vector3(0.07, 0.02, 0.0012), K.BLACK)
	# luckan: stålram runt ett fönster, rökglas över hela fronten, handtag tvärs över
	var dy0 := y0 + 0.002
	var dy1 := py0 - 0.003
	var dc := Vector3(0, (dy0 + dy1) * 0.5, zf + 0.011)
	var fb := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
	K.slab_hole(mt, dc, Vector3(ow, 0.011, (dy1 - dy0) * 0.5), Vector2(0, 0.02), Vector2(ow - 0.08, (dy1 - dy0) * 0.5 - 0.1), Color(0.2, 0.2, 0.21), fb)
	Geo.box(parts.get_st("smoked"), Vector3(0, (dy0 + dy1) * 0.5, zf + 0.0255), Vector3(ow - 0.001, (dy1 - dy0) * 0.5 - 0.001, 0.0033), Color.WHITE)
	K.bar_handle(mt, Vector3(0, dy1 - 0.035, 0), ow * 1.6, zf + 0.029, false, K.STEEL, 0.008, 0.045)
	# hällen: svart glas, vilar på bänkskivan
	Geo.box(parts.get_st("hob"), Vector3(0, TOP_Y + TOP_H + 0.003, 0.0), Vector3(0.29, 0.003, 0.26), K.BLACK)


# --- väggskåp -------------------------------------------------------------------------

static func _wall_cabinet(parts: PG.Parts, w: float, col: Color, y0: float, vitrine: bool) -> void:
	var st := parts.get_st("carcass")
	var c := K.CARCASS
	var hw := w * 0.5
	var y1 := y0 + WALL_H
	var zc := (BACK + WALL_FRONT - 0.001) * 0.5
	var hd := (WALL_FRONT - 0.001 - BACK) * 0.5
	for sx: float in [-1.0, 1.0]:
		Geo.box(st, Vector3(sx * (hw - T * 0.5 - 0.0005), (y0 + y1) * 0.5, zc), Vector3(T * 0.5, WALL_H * 0.5, hd), c)
	var iw := hw - T - 0.0015
	Geo.box(st, Vector3(0, y0 + T * 0.5, zc + 0.0007), Vector3(iw, T * 0.5, hd - 0.0005), c)
	Geo.box(st, Vector3(0, y1 - T * 0.5, zc + 0.0007), Vector3(iw, T * 0.5, hd - 0.0005), c)
	var inside := Color(0.88, 0.88, 0.86) if vitrine else c.darkened(0.04)
	Geo.box(st, Vector3(0, (y0 + y1) * 0.5, BACK + 0.0035), Vector3(iw - 0.0007, WALL_H * 0.5 - T - 0.001, 0.0025), inside)
	var shelves: Array = [y0 + 0.25, y0 + 0.5] if vitrine else [y0 + 0.375]
	for sy: float in shelves:
		Geo.box(st, Vector3(0, sy, zc + 0.003), Vector3(iw - 0.0009, T * 0.5, hd - 0.012), c)
	var por := parts.get_st("porcelain")
	var gl := parts.get_st("glass")
	var n_col := maxi(int((w - 0.08) / 0.13), 2)
	var zm := -0.13
	if vitrine:
		_glass_doors(parts, w, col, y0 + GAP, y1 - GAP)
		# nederst: en trave tallrikar och en trave skålar
		for i: int in 6:
			K.plate(por, Vector3(-w * 0.22, y0 + T + 0.0005 + float(i) * 0.0105, zm), 0.25, K.PORC, 0.0, 32)
		for i: int in 3:
			K.bowl(por, Vector3(w * 0.24, y0 + T + 0.0005 + float(i) * 0.03, zm), 0.15, 0.06, K.PORC)
		# mitten: två rader dricksglas
		var gy := y0 + 0.25 + T * 0.5 + 0.0005
		for row: int in 2:
			for i: int in n_col:
				var x := lerpf(-hw + 0.08, hw - 0.08, float(i) / float(n_col - 1))
				K.tumbler(gl, Vector3(x + (0.03 if row == 1 else 0.0), gy, zm - 0.06 + float(row) * 0.11), 0.034, 0.1)
		# överst: vinglas
		var wy := y0 + 0.5 + T * 0.5 + 0.0005
		for i: int in n_col:
			var x2 := lerpf(-hw + 0.09, hw - 0.09, float(i) / float(n_col - 1))
			K.wine_glass(gl, Vector3(x2, wy, zm + 0.02), 0.95)
	else:
		_doors(parts, w, col, y0 + GAP, y1 - GAP, WALL_FRONT, "lower")
		for i: int in 5:
			K.plate(por, Vector3(-w * 0.2, y0 + T + 0.0005 + float(i) * 0.0105, zm), 0.25, K.PORC, 0.0, 28)
		for i: int in 2:
			K.bowl(por, Vector3(w * 0.22, y0 + T + 0.0005 + float(i) * 0.03, zm), 0.15, 0.06, K.PORC)
		for i: int in n_col:
			var x3 := lerpf(-hw + 0.08, hw - 0.08, float(i) / float(n_col - 1))
			K.mug(por, Vector3(x3, y0 + 0.375 + T * 0.5 + 0.0005, zm), [Color(0.95, 0.95, 0.93), Color(0.3, 0.42, 0.55), Color(0.85, 0.6, 0.45)][i % 3], 20, Vector3.RIGHT)


## Glasdörrar: ram (en sluten kropp med hål) i luckans färg och en klar glasruta.
static func _glass_doors(parts: PG.Parts, w: float, col: Color, y0: float, y1: float) -> void:
	var n := 1 if w < 0.7 else 2
	var dw := (w - GAP * float(n + 1)) / float(n)
	var bd := parts.get_st("board")
	var gl := parts.get_st("glass")
	var mt := parts.get_st("metal")
	var fb := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
	var dh := (y1 - y0) * 0.5
	var fw := 0.05
	for i: int in n:
		var cx := -w * 0.5 + GAP + dw * 0.5 + float(i) * (dw + GAP)
		var c := Vector3(cx, (y0 + y1) * 0.5, WALL_FRONT + DOOR_T * 0.5)
		K.slab_hole(bd, c, Vector3(dw * 0.5, DOOR_T * 0.5, dh), Vector2.ZERO, Vector2(dw * 0.5 - fw, dh - fw), col, fb)
		Geo.box(gl, c, Vector3(dw * 0.5 - fw + 0.006, dh - fw + 0.006, 0.002), Color.WHITE)
		var side := 1.0 if (n == 1 or i == 0) else -1.0
		K.bar_handle(mt, Vector3(cx + side * (dw * 0.5 - fw * 0.5), y0 + 0.11, 0), 0.128, WALL_FRONT + DOOR_T, true, K.STEEL, 0.005, 0.026)


# --- kyl/frys ---------------------------------------------------------------------------

## Fristående kyl/frys i rostfritt, 186 cm: grå sidor, två dörrar (frys nertill), långa handtag, galler nertill.
static func _fridge_steel(parts: PG.Parts) -> void:
	var mt := parts.get_st("metal")
	var fw := 0.2975
	var ht := 1.86
	H.rbox(mt, Vector3(0, (0.02 + ht) * 0.5, -0.005), Vector3(fw, (ht - 0.02) * 0.5, 0.29), 0.012, Color(0.6, 0.61, 0.62), Basis(), 2, 2)
	var dz := 0.29 - 0.005 + 0.026
	var doors := [[0.1, 0.79], [0.8, ht - 0.002]]
	for d: Array in doors:
		var y0 := float(d[0])
		var y1 := float(d[1])
		H.rbox(mt, Vector3(0, (y0 + y1) * 0.5, dz), Vector3(fw - 0.001, (y1 - y0) * 0.5, 0.025), 0.012, K.STEEL, Basis(), 2, 2)
	K.bar_handle(mt, Vector3(fw - 0.05, 0.79 - 0.25, 0), 0.4, dz + 0.025, true, Color(0.78, 0.78, 0.77), 0.009, 0.04)
	K.bar_handle(mt, Vector3(fw - 0.05, 0.8 + 0.42, 0), 0.6, dz + 0.025, true, Color(0.78, 0.78, 0.77), 0.009, 0.04)
	# ventilationsgaller och fötter
	var pl := parts.get_st("plastic")
	Geo.box(pl, Vector3(0, 0.055, dz - 0.012), Vector3(fw - 0.004, 0.04, 0.012), K.BLACK)
	for k: int in 18:
		var x := lerpf(-fw + 0.03, fw - 0.03, float(k) / 17.0)
		Geo.box(pl, Vector3(x, 0.055, dz + 0.001), Vector3(0.004, 0.028, 0.0012), Color(0.1, 0.1, 0.11))
	# display i kyldörren
	Geo.box(parts.get_st("hob"), Vector3(0, 1.45, dz + 0.0256), Vector3(0.05, 0.022, 0.0008), K.BLACK)


## Integrerad kyl/frys: högskåp till väggskåpens överkant med två luckor (kyl över, frys under).
static func _tall_integrated(parts: PG.Parts, w: float, col: Color, my: float) -> void:
	var top := my + WALL_H
	_plinth(parts, w, col)
	var st := parts.get_st("carcass")
	var hw := w * 0.5
	var zc := (BACK + 0.005 + BASE_FRONT - 0.001) * 0.5
	var hd := (BASE_FRONT - 0.001 - BACK - 0.005) * 0.5
	for sx: float in [-1.0, 1.0]:
		Geo.box(st, Vector3(sx * (hw - T * 0.5 - 0.0005), (0.1 + top) * 0.5, zc), Vector3(T * 0.5, (top - 0.1) * 0.5, hd), K.CARCASS)
	Geo.box(st, Vector3(0, top - T * 0.5, zc), Vector3(hw - T - 0.0015, T * 0.5, hd - 0.001), K.CARCASS)
	# kylens inre (vit plast) bakom luckorna
	var pl := parts.get_st("plastic")
	Geo.box(pl, Vector3(0, (0.12 + top - 0.05) * 0.5, -0.02), Vector3(hw - T - 0.004, (top - 0.17) * 0.5, 0.26), Color(0.95, 0.95, 0.94))
	var bd := parts.get_st("board")
	var mt := parts.get_st("metal")
	var split := 0.1 + 0.78
	var dz := BASE_FRONT + DOOR_T * 0.5
	K.panel(bd, Vector3(0, (0.1 + GAP + split) * 0.5, dz), Vector3(hw - GAP, (split - 0.1 - GAP) * 0.5, DOOR_T * 0.5), col)
	K.panel(bd, Vector3(0, (split + GAP + top - GAP) * 0.5, dz), Vector3(hw - GAP, (top - split - 2.0 * GAP) * 0.5, DOOR_T * 0.5), col)
	K.bar_handle(mt, Vector3(hw - 0.05, split - 0.16, 0), 0.192, BASE_FRONT + DOOR_T, true, K.STEEL)
	K.bar_handle(mt, Vector3(hw - 0.05, split + 0.16, 0), 0.192, BASE_FRONT + DOOR_T, true, K.STEEL)


## Täcksidor i luckornas färg på den synliga gaveln.
static func _end_panels(parts: PG.Parts, endp: String, w: float, col: Color, y0: float, y1: float, z0: float, z1: float) -> void:
	if endp == "none":
		return
	var bd := parts.get_st("board")
	for sx: float in [-1.0, 1.0]:
		if (sx < 0.0 and endp == "right") or (sx > 0.0 and endp == "left"):
			continue
		K.panel(bd, Vector3(sx * (w * 0.5 + T * 0.5 + 0.0005), (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(T * 0.5, (y1 - y0) * 0.5, (z1 - z0) * 0.5), col, 0.002)
