extends RefCounted
## Köket på väggen (PANG!): 0 väggmonterad köksfläkt i borstat stål (lådformad kåpa, skorsten upp till taket,
## fettfilter och två LED-spotar som lyser på hällen), 1 öppen ekhylla på svarta konsoler med glasburkar
## (pasta, ris, kaffe), en trave skålar, två muggar och en oljeflaska, 2 kakel (stänkskydd) 10x10 cm mellan
## bänkskivan och väggskåpen. Ytnamn = brottmaterial: metal, bulb (spotarna, släcker ljuset), plastic, oak,
## glass, food, porcelain, iron (konsolerna), cork, tile (kaklet, spricker platta för platta), grout (fogen).
## Varje burk, lock, skål och mugg är en egen sluten kropp. Origo på golvet mitt framför väggen,
## baksidan mot väggen vid z = -0.25, +z = framåt.

const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")
const K = preload("res://content/kinds/_shared/kitchen_geo.gd")

const BACK := -0.25


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 2)
	var my := float(p.get("mount_y_m", 0.0))
	my = snappedf(clampf(my if my > 0.0 else [1.55, 1.5, 0.9][v], 0.5, 2.2), 0.01)
	var top := snappedf(clampf(float(p.get("top_m", 2.6)), my + 0.2, 4.0), 0.01)
	var w := float(p.get("width_m", 0.0))
	w = snappedf(clampf(w if w > 0.0 else [0.6, 0.8, 0.6][v], 0.2, 2.4), 0.05)
	var on := bool(p.get("on", true))
	var th := snappedf(clampf(float(p.get("tile_h_m", 0.55)), 0.1, 1.5), 0.01)
	var tc := String(p.get("tile", "white"))
	var key := "kitchen_hood:%d:%.2f:%.2f:%.2f:%s:%.2f:%s" % [v, my, top, w, str(on), th, tc]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _build(v, my, top, w, on, th, tc, style))
	var root := Node3D.new()
	root.add_child(H.mi(mesh))
	if v == 0 and on:
		var sp := SpotLight3D.new()
		sp.name = "Light"
		sp.light_color = Color(1.0, 0.9, 0.78)
		sp.light_energy = 1.6
		sp.spot_range = 1.4
		sp.spot_angle = 55.0
		sp.spot_attenuation = 0.8
		sp.shadow_enabled = false
		sp.position = Vector3(0, my - 0.01, 0.02)
		sp.rotation = Vector3(-PI * 0.5, 0, 0)
		root.add_child(sp)
	return root


static func _build(v: int, my: float, top: float, w: float, on: bool, th: float, tc: String, style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	match v:
		0: _hood(parts, my, top, w)
		1: _shelf(parts, my, w)
		2: _tiles(parts, my, my + th, w, tc)
	var bm := H.bulb_mat(style, on)
	var mats := {
		"metal": K.steel(style),
		"filter": H.gloss_mat(style, "k_filter", 0.5, 0.0, 0.8),
		"bulb": bm,
		"plastic": K.plastic(style),
		"oak": K.oak_mat(style),
		"iron": H.gloss_mat(style, "k_iron_black", 0.55, 0.0, 0.4),
		"glass": K.clear_glass(style),
		"food": K.matte(style, "food"),
		"porcelain": K.porcelain(style),
		"cork": K.matte(style, "cork"),
		"tile": H.gloss_mat(style, "k_tile", 0.12, 0.6),
		"grout": K.matte(style, "grout"),
	}
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh


static func _hood(parts: PG.Parts, my: float, top: float, w: float) -> void:
	var mt := parts.get_st("metal")
	var hw := w * 0.5
	var ch := 0.07
	var d := 0.5
	var zc := BACK + d * 0.5
	# kåpan: platt låda med rundade kanter
	H.rbox(mt, Vector3(0, my + ch * 0.5, zc), Vector3(hw, ch * 0.5, d * 0.5), 0.006, K.STEEL, Basis(), 2, 2)
	# skorstenen: två teleskopdelar upp till taket
	var sw := 0.13
	var sd := 0.125
	var mid := (my + ch + top) * 0.5
	H.rbox(mt, Vector3(0, (my + ch + mid) * 0.5 - 0.002, BACK + sd + 0.002), Vector3(sw, (mid - my - ch) * 0.5, sd), 0.004, K.STEEL, Basis(), 1, 1)
	H.rbox(mt, Vector3(0, (mid + top) * 0.5 - 0.001, BACK + sd - 0.003), Vector3(sw - 0.006, (top - mid) * 0.5 - 0.001, sd - 0.005), 0.004, K.STEEL.darkened(0.04), Basis(), 1, 1)
	# fettfilter under kåpan
	var fl := parts.get_st("filter")
	for sx: float in [-1.0, 1.0]:
		Geo.box(fl, Vector3(sx * hw * 0.48, my - 0.0012, zc - 0.02), Vector3(hw * 0.44, 0.0015, d * 0.36), Color(0.5, 0.5, 0.5))
	# två LED-spotar framtill
	var bl := parts.get_st("bulb")
	for sx: float in [-1.0, 1.0]:
		H.revolve(bl, [Vector2(0.0, -0.003), Vector2(0.022, -0.003), Vector2(0.024, 0.0005), Vector2(0.0, 0.0005)], Color.WHITE, 16,
			Vector3(sx * hw * 0.55, my, zc + d * 0.36))
	# knappar på framkanten
	var pl := parts.get_st("plastic")
	for k: int in 4:
		Geo.box(pl, Vector3(0.06 + float(k) * 0.035, my + ch * 0.5, zc + d * 0.5 + 0.0012), Vector3(0.012, 0.008, 0.0015), Color(0.12, 0.12, 0.13))


static func _shelf(parts: PG.Parts, my: float, w: float) -> void:
	var ok := parts.get_st("oak")
	var oak := Color(0.64, 0.47, 0.3)
	var hw := w * 0.5
	var d := 0.22
	var zc := BACK + d * 0.5
	var t := 0.028
	H.rbox(ok, Vector3(0, my + t * 0.5, zc), Vector3(hw, t * 0.5, d * 0.5), 0.003, oak, Basis(), 1, 1)
	# två svarta vinkelkonsoler under hyllan
	var ir := parts.get_st("iron")
	var blk := Color(0.08, 0.08, 0.085)
	for sx: float in [-1.0, 1.0]:
		var x := sx * (hw - 0.12)
		Geo.box(ir, Vector3(x, my - 0.0025, BACK + 0.09), Vector3(0.012, 0.0025, 0.09), blk)
		Geo.box(ir, Vector3(x, my - 0.09, BACK + 0.0028), Vector3(0.012, 0.09, 0.0025), blk)
	var y := my + t + 0.0005
	var gl := parts.get_st("glass")
	var fd := parts.get_st("food")
	var lid := parts.get_st("oak")
	var jars := [[-hw + 0.08, 0.05, 0.2, Color(0.93, 0.8, 0.45), 0.7], [-hw + 0.19, 0.045, 0.16, Color(0.95, 0.94, 0.9), 0.55],
		[-hw + 0.29, 0.04, 0.13, Color(0.22, 0.12, 0.07), 0.6]]
	for j: Array in jars:
		K.jar(gl, lid, fd, Vector3(float(j[0]), y, zc - 0.005), float(j[1]), float(j[2]), oak.lightened(0.1), j[3], float(j[4]), 24)
	# trave skålar och två muggar
	var por := parts.get_st("porcelain")
	for i: int in 3:
		K.bowl(por, Vector3(0.06, y + float(i) * 0.028, zc), 0.15, 0.06, K.PORC)
	K.mug(por, Vector3(hw - 0.2, y, zc + 0.01), Color(0.3, 0.4, 0.36), 20, Vector3.BACK)
	K.mug(por, Vector3(hw - 0.11, y, zc - 0.02), K.PORC, 20, Vector3.BACK)
	# oljeflaska med kork
	var bt := [Vector2(0.0, 0.004), Vector2(0.026, 0.0), Vector2(0.028, 0.006), Vector2(0.028, 0.17), Vector2(0.012, 0.205), Vector2(0.011, 0.24),
		Vector2(0.008, 0.24), Vector2(0.008, 0.205), Vector2(0.025, 0.17), Vector2(0.025, 0.008), Vector2(0.0, 0.008)]
	H.revolve(gl, bt, Color.WHITE, 20, Vector3(hw - 0.05, y, zc + 0.04))
	H.revolve(fd, [Vector2(0.0, 0.009), Vector2(0.0245, 0.009), Vector2(0.0245, 0.12), Vector2(0.0, 0.12)], Color(0.62, 0.55, 0.12), 16, Vector3(hw - 0.05, y, zc + 0.04))
	H.revolve(parts.get_st("cork"), [Vector2(0.0, 0.225), Vector2(0.0078, 0.225), Vector2(0.0085, 0.255), Vector2(0.0, 0.256)], Color(0.7, 0.55, 0.36), 10, Vector3(hw - 0.05, y, zc + 0.04))


## Kakel: 10x10 cm plattor i rakt förband på en fogbruksskiva, en egen del per platta (spricker en och en).
## Rutnätet börjar i vänstra kanten, så att bitar med bredder i hela decimeter fortsätter mönstret.
static func _tiles(parts: PG.Parts, y0: float, y1: float, w: float, tc: String) -> void:
	var base: Color = {"white": Color(0.94, 0.94, 0.92), "green": Color(0.42, 0.55, 0.48), "black": Color(0.1, 0.1, 0.11)}.get(tc, Color(0.94, 0.94, 0.92))
	Geo.box(parts.get_st("grout"), Vector3(0, (y0 + y1) * 0.5, BACK + 0.001), Vector3(w * 0.5, (y1 - y0) * 0.5, 0.001), Color(0.78, 0.77, 0.74))
	var tl := parts.get_st("tile")
	var s := 0.1
	var g := 0.0015
	var nx := int(ceilf(w / s - 0.001))
	var y := y0
	var row := 0
	while y < y1 - 0.01:
		var yt := minf(y + s, y1)
		for i: int in nx:
			var x0 := -w * 0.5 + float(i) * s
			var x1 := minf(x0 + s, w * 0.5)
			var hv := float(((i * 73856093) ^ (row * 19349663)) & 1023) / 1023.0
			var c := base.lightened(0.04 * hv) if hv > 0.5 else base.darkened(0.04 * (1.0 - hv))
			Geo.box(tl, Vector3((x0 + x1) * 0.5, (y + yt) * 0.5, BACK + 0.006), Vector3((x1 - x0) * 0.5 - g, (yt - y) * 0.5 - g, 0.0035), c)
		y = yt
		row += 1
