extends RefCounted
## Lampor i ett modernt hem (PANG!): 0 golvlampa (rund fot och stång i svart metall, cylinderskärm av tyg),
## 1 bordslampa (glaserad keramikfot, skärm av linne), 2 taklampa: svart metallkupa i sladd från en takrosett,
## 3 taklampa med glob av opalglas. Alla har en glödlampa (yta "bulb") och ett varmt rumsljus (OmniLight3D
## "Light") när data.on är sann; motorn släcker ljuset när glödlampan går sönder. Taklamporna hänger i en nod
## "Pendant" vars origo är takpunkten (data.ceiling_h), så att de kan gunga. Origo på golvet (eller bordet:
## data.lift_m) mitt under lampan.

const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")

const SHADES := [Color(0.9, 0.87, 0.8), Color(0.86, 0.82, 0.74), Color(0.08, 0.08, 0.085), Color(0.95, 0.94, 0.92)]
const BLACK := Color(0.07, 0.07, 0.075)
const BRASS := Color(0.78, 0.62, 0.36)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 3)
	var on := bool(p.get("on", true))
	var col: Color = H.color_param(p.get("color", []), SHADES[v])
	var root := Node3D.new()
	var lift := float(p.get("lift_m", 0.0))
	if v < 2:
		var key := "home_lamp:%d:%s:%s" % [v, col.to_html(false), str(on)]
		var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh: return _standing(v, col, on, style))
		root.add_child(H.mi(mesh, Vector3(0, lift, 0)))
		var ly: float = [1.395, 0.42][v]
		root.add_child(H.light(Vector3(0, lift + ly, 0), [1.6, 1.0][v], [5.5, 4.0][v], on))
		return root
	# taklampor: rosetten sitter fast i taket, resten hänger i Pendant
	var ch := clampf(float(p.get("ceiling_h", 2.5)), 2.0, 6.0)
	# över ett bord hänger lampan lågt (ca 0,5–0,6 m över bordet); aldrig lägre än 1,25 m under taket
	var drop := clampf(float(p.get("hang_m", 0.75)), 0.05, maxf(ch - 1.25, 0.05))
	var rk := "home_lamp:rosette"
	var ros: ArrayMesh = style.cached(rk, func() -> ArrayMesh: return _rosette(style))
	root.add_child(H.mi(ros, Vector3(0, ch, 0)))
	var pend := Node3D.new()
	pend.name = "Pendant"
	pend.position = Vector3(0, ch - 0.028, 0)
	root.add_child(pend)
	var key2 := "home_lamp:%d:%s:%s:%.2f" % [v, col.to_html(false), str(on), drop]
	var body: ArrayMesh = style.cached(key2, func() -> ArrayMesh: return _hanging(v, col, on, drop, style))
	pend.add_child(H.mi(body))
	var by := -drop - (0.1 if v == 2 else 0.17)
	pend.add_child(H.light(Vector3(0, by, 0), [1.8, 1.6][v - 2], 6.0, on))
	return root


## Glödlampa (A60, E27) med sockel uppåt, nedre änden i y0 + 0.105. Sluten kropp.
static func _bulb(st: SurfaceTool, base_y: float, r: float = 0.03, up: bool = true) -> void:
	var prof: Array = []
	var pts := [[0.0, 0.0], [0.013, 0.0], [0.014, 0.012], [0.02, 0.03], [0.027, 0.048], [0.03, 0.064], [0.029, 0.08],
		[0.024, 0.093], [0.014, 0.102], [0.0, 0.105]]
	var k := r / 0.03
	for q: Array in pts:
		var y := float(q[1]) * k
		prof.append(Vector2(float(q[0]) * k, base_y + (y if up else -y)))
	if not up:
		# profilen ska gå moturs runt materialet: vänd när lampan hänger nedåt
		prof.reverse()
	H.revolve(st, prof, Color(0.98, 0.97, 0.93), 18)


## Lamphållare (sockel): kort svart cylinder, y0..y1.
static func _socket(st: SurfaceTool, y0: float, y1: float, r: float = 0.017) -> void:
	H.revolve(st, [Vector2(0.0, y0), Vector2(r * 0.9, y0), Vector2(r, y0 + 0.003), Vector2(r, y1 - 0.003), Vector2(r * 0.9, y1), Vector2(0.0, y1)], BLACK, 16)


## Cylinderskärm (sluten tunn ring) med en spindel av tre trådar ner till lamphållaren.
static func _drum(parts: PG.Parts, rb: float, rt: float, y0: float, y1: float, col: Color, hub_y: float, wire: SurfaceTool) -> void:
	var sh := parts.get_st("shade")
	var t := 0.0018
	# tyget: utsidan uppåt, toppkant, insidan ner, nederkant; vita kanter av tejp
	var prof := [Vector2(rb - t, y0), Vector2(rb, y0), Vector2(rt, y1), Vector2(rt - t, y1)]
	var inner := col.lightened(0.25)
	H.revolve(sh, prof, [col.darkened(0.1), col, col.darkened(0.1), inner], 48, Vector3.ZERO, Vector3.UP, true, 20.0)
	# spindeln: ring i toppen och tre ekrar in till navet
	PG.oval_ring(wire, Vector3(0, y1 - 0.004, 0), Vector3.RIGHT, Vector3.BACK, rt - t - 0.002, rt - t - 0.002, 0.0015, BRASS.darkened(0.2), 40, 4)
	for k: int in 3:
		var a := TAU * float(k) / 3.0 + 0.3
		H.tube(wire, [Vector3(cos(a) * 0.014, hub_y, sin(a) * 0.014), Vector3(cos(a) * (rt - t - 0.003), y1 - 0.004, sin(a) * (rt - t - 0.003))], 0.0015, BRASS.darkened(0.2), 4)


static func _standing(v: int, col: Color, on: bool, style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	var mats := {}
	var metal := parts.get_st("metal")
	var bulb := parts.get_st("bulb")
	var sock := parts.get_st("plastic")
	var wire := parts.get_st("steel")
	if v == 0:
		# fot: rund, tung platta med rundad kant; stång 25 mm; skärm 44 cm
		H.revolve(metal, [Vector2(0.0, 0.0), Vector2(0.138, 0.0), Vector2(0.142, 0.004), Vector2(0.142, 0.018), Vector2(0.137, 0.024),
			Vector2(0.02, 0.026), Vector2(0.0, 0.026)], BLACK, 48, Vector3.ZERO, Vector3.UP, false, 35.0)
		H.revolve(metal, [Vector2(0.0, 0.026), Vector2(0.0125, 0.026), Vector2(0.0125, 1.28), Vector2(0.011, 1.29), Vector2(0.0, 1.29)], BLACK, 16)
		_socket(sock, 1.285, 1.335)
		_bulb(bulb, 1.33)
		_drum(parts, 0.22, 0.22, 1.23, 1.53, col, 1.32, wire)
	else:
		# keramikfot: rund kropp med smal hals, blank glasyr; mässingshals, linneskärm som smalnar uppåt
		var cer := parts.get_st("ceramic")
		H.revolve(cer, [Vector2(0.0, 0.0), Vector2(0.06, 0.0), Vector2(0.064, 0.004), Vector2(0.075, 0.03), Vector2(0.088, 0.08),
			Vector2(0.09, 0.12), Vector2(0.083, 0.17), Vector2(0.062, 0.215), Vector2(0.032, 0.245), Vector2(0.024, 0.258),
			Vector2(0.024, 0.27), Vector2(0.0, 0.27)], Color(0.36, 0.45, 0.5), 40, Vector3.ZERO, Vector3.UP, false, 35.0)
		mats["ceramic"] = H.gloss_mat(style, "lamp_glaze", 0.22, 0.5)
		H.revolve(metal, [Vector2(0.0, 0.268), Vector2(0.018, 0.268), Vector2(0.018, 0.28), Vector2(0.008, 0.29), Vector2(0.008, 0.33),
			Vector2(0.0, 0.33)], BRASS, 16)
		_socket(sock, 0.325, 0.37)
		_bulb(bulb, 0.365, 0.028)
		_drum(parts, 0.18, 0.13, 0.3, 0.54, col, 0.36, wire)
	mats["metal"] = H.gloss_mat(style, "black_metal", 0.42, 0.0, 0.35) if v == 0 else H.gloss_mat(style, "brass", 0.3, 0.0, 0.9)
	mats["plastic"] = H.gloss_mat(style, "socket", 0.5)
	mats["steel"] = H.gloss_mat(style, "wire", 0.35, 0.0, 0.8)
	mats["bulb"] = H.bulb_mat(style, on)
	mats["shade"] = H.shade_mat(style, 0.22 if on else 0.0)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh


static func _rosette(style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	var m := parts.get_st("metal")
	H.revolve(m, [Vector2(0.0, -0.028), Vector2(0.02, -0.028), Vector2(0.055, -0.024), Vector2(0.06, -0.018), Vector2(0.06, 0.0),
		Vector2(0.0, 0.0)], BLACK, 32, Vector3.ZERO, Vector3.UP, false, 35.0)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, {"metal": H.gloss_mat(style, "black_metal", 0.42, 0.0, 0.35)})
	return mesh


static func _hanging(v: int, col: Color, on: bool, drop: float, style: Object) -> ArrayMesh:
	var parts := PG.Parts.new()
	var mats := {}
	var cord := parts.get_st("cord")
	var bulb := parts.get_st("bulb")
	var sock := parts.get_st("plastic")
	var metal := parts.get_st("metal")
	# textilsladden från rosetten ner till lampan
	H.tube(cord, [Vector3(0, 0.0, 0), Vector3(0, -drop - 0.01, 0)], 0.0032, Color(0.1, 0.1, 0.1), 8)
	if v == 2:
		# svart metallkupa 40 cm: platt topp med hål för hållaren, rak kant, vit insida, rundad underkant
		var r := 0.2
		var hgt := 0.2
		var t := 0.0012
		var y0 := -drop
		var white := Color(0.92, 0.91, 0.88)
		var prof: Array = [Vector2(0.02, y0 - t), Vector2(r - 0.008, y0 - t), Vector2(r - t, y0 - 0.008), Vector2(r - t, y0 - hgt)]
		prof.append_array(H.lip(Vector2(r - t, y0 - hgt), Vector2(r, y0 - hgt), 4, Vector2(0, -1)))
		prof.append_array([Vector2(r, y0 - hgt), Vector2(r, y0 - 0.007), Vector2(r - 0.007, y0), Vector2(0.02, y0)])
		var cols: Array = []
		for k: int in prof.size():
			# insidan (och undersidan av toppen) vit, utsidan i skärmens färg
			cols.append(white if k < 3 else col)
		H.revolve(metal, prof, cols, 56, Vector3.ZERO, Vector3.UP, true, 30.0)
		_socket(sock, y0 - 0.06, y0 + 0.012, 0.02)
		_bulb(bulb, y0 - 0.055, 0.03, false)
		mats["metal"] = H.gloss_mat(style, "black_metal", 0.42, 0.0, 0.35)
	else:
		# opalglob 30 cm i en liten metallhatt
		var R := 0.15
		var y0 := -drop - 0.03
		_socket(sock, y0 - 0.05, y0 + 0.02, 0.018)
		H.revolve(metal, [Vector2(0.0, y0 - 0.012), Vector2(0.05, y0 - 0.012), Vector2(0.052, y0 - 0.006), Vector2(0.05, y0 + 0.02),
			Vector2(0.03, y0 + 0.032), Vector2(0.0, y0 + 0.032)], Color(0.9, 0.9, 0.88), 32, Vector3.ZERO, Vector3.UP, false, 35.0)
		var outer: Array = []
		var top := y0 - 0.008
		var cy := top - 0.012 - R * cos(asin(0.045 / R))
		for k: int in range(1, 15):
			var ph := lerpf(0.12, PI - asin(0.045 / R), float(k - 1) / 13.0)
			outer.append(Vector2(R * sin(ph), cy - R * cos(ph)))
		outer.append(Vector2(0.045, top))
		var gl := parts.get_st("glass")
		H.revolve(gl, H.vessel_profile(outer, 0.003, cy - R + 0.003, 4), Color.WHITE, 40)
		_bulb(bulb, y0 - 0.045, 0.03, false)
		mats["glass"] = H.opal_mat(style, on)
		mats["metal"] = H.gloss_mat(style, "white_metal", 0.3, 0.3, 0.2)
	mats["cord"] = H.gloss_mat(style, "cord", 0.8)
	mats["plastic"] = H.gloss_mat(style, "socket", 0.5)
	mats["bulb"] = H.bulb_mat(style, on)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh
