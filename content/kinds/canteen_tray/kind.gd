extends RefCounted
## Skolmatsalens bricka: brun plast med upphöjd kant, en vit porslinstallrik (flat, med fana), matrester (kokt
## potatis, en sås-smet, ärtor, en kant knäckebröd), ett dricksglas med en skvätt mjölk och kniv och gaffel i
## rostfritt. Varianter: 0 halväten, 1 glaset vält och mjölken utspilld på brickan, 2 tom tallrik med besticken i kors,
## 3 bara tallriken (brickan borta). Origo mitt under brickan på bordsskivan (data.y_off lyfter upp den); brickans
## långsida längs x. Ytorna heter som materialen (porcelain, glass, food, metal, plastic) så att de går sönder var för sig.
const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")
const Rng = preload("res://engine/core/rng.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0)) % 4
	var mi := MeshInstance3D.new()
	mi.mesh = style.cached("canteen_tray:%d" % v, func() -> ArrayMesh: return _build(v, style))
	var root := Node3D.new()
	root.add_child(mi)
	return root


static func _build(v: int, style: Object) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(4211 + v * 17)
	var parts := PG.Parts.new()
	var mats := {}
	var y := 0.0
	if v != 3:
		# brickan: botten och fyra låga kanter
		var pl := parts.get_st("plastic")
		var brown := Color(0.36, 0.24, 0.16)
		Geo.box(pl, Vector3(0, 0.004, 0), Vector3(0.225, 0.004, 0.17), brown)
		for sx: float in [-1.0, 1.0]:
			Geo.box(pl, Vector3(0.22 * sx, 0.012, 0), Vector3(0.006, 0.01, 0.17), brown.darkened(0.1))
			Geo.box(pl, Vector3(0, 0.012, 0.165 * sx), Vector3(0.225, 0.01, 0.006), brown.darkened(0.1))
		mats["plastic"] = H.gloss_mat(style, "tray_plastic", 0.45, 0.1)
		y = 0.008
	# tallriken: flat, svagt upphöjd fana
	var pc := parts.get_st("porcelain")
	var px := -0.05 if v != 3 else 0.0
	var po := Vector3(px, y, 0.0)
	H.revolve(pc, [Vector2(0.0, 0.004), Vector2(0.075, 0.004), Vector2(0.085, 0.012), Vector2(0.115, 0.02), Vector2(0.118, 0.022),
		Vector2(0.112, 0.022), Vector2(0.082, 0.015), Vector2(0.07, 0.009), Vector2(0.0, 0.009)], Color(0.93, 0.92, 0.88), 40, po)
	mats["porcelain"] = H.gloss_mat(style, "plate_porcelain", 0.15, 0.5)
	var fy := y + 0.009
	if v in [0, 1, 3]:
		# matresterna: potatis (tillplattade klot), sås-smet, ärtor, en kant knäckebröd
		var fd := parts.get_st("food")
		for k in 2 + int(rs.rng(0.0, 1.99)):
			var c := po + Vector3(rs.rng(-0.04, 0.04), 0, rs.rng(-0.045, 0.02))
			var r := rs.rng(0.014, 0.022)
			H.revolve(fd, [Vector2(0.0, 0.0), Vector2(r, 0.002), Vector2(r * 0.95, r * 0.7), Vector2(r * 0.5, r * 1.1), Vector2(0.0, r * 1.2)],
				Color(0.86, 0.78, 0.52).darkened(rs.rng(0.0, 0.15)), 10, c + Vector3(0, fy - po.y, 0))
		Geo.box(fd, po + Vector3(0.02, fy - po.y + 0.001, 0.035), Vector3(0.045, 0.0012, 0.022), Color(0.42, 0.24, 0.12),
			Basis(Vector3.UP, rs.rng(-0.6, 0.6)))
		for k in 7:
			var a := rs.rng(0.0, TAU)
			var d := rs.rng(0.0, 0.02)
			Geo.box(fd, po + Vector3(0.045 + cos(a) * d, fy - po.y + 0.004, -0.03 + sin(a) * d), Vector3(0.004, 0.004, 0.004), Color(0.3, 0.5, 0.18))
		Geo.box(fd, po + Vector3(-0.055, fy - po.y + 0.003, 0.04), Vector3(0.035, 0.003, 0.02), Color(0.7, 0.55, 0.32), Basis(Vector3.UP, 0.4))
		mats["food"] = H.gloss_mat(style, "food_leftover", 0.55, 0.0)
	# besticken
	var me := parts.get_st("metal")
	var steel := Color(0.72, 0.72, 0.7)
	var cut_a := [0.15, -0.15] if v == 2 else [0.0, 0.08]
	for k in 2:
		var b := Basis(Vector3.UP, PI * 0.5 + float(cut_a[k]))
		var off := Vector3(0, 0, 0) if v == 2 else Vector3(0.0, 0.0, 0.0)
		var c := po + Vector3(0.0, fy - po.y + 0.003 + 0.002 * k, -0.01 + 0.02 * k) + off if v == 2 \
			else Vector3(px + 0.13 + 0.025 * k, y + 0.002, 0.0)
		if v == 3:
			c = po + Vector3(0.06 * (1 - 2 * k), fy - po.y + 0.003, 0.03)
		Geo.box(me, c, Vector3(0.0045, 0.0015, 0.09), steel, b if v == 2 else Basis())
	mats["metal"] = H.gloss_mat(style, "cutlery", 0.25, 0.0, 0.9)
	if v != 3:
		# dricksglaset, uppe till höger; vält i variant 1 (och mjölken utspilld på brickan)
		var gl := parts.get_st("glass")
		var gp := Vector3(0.13, y, -0.09)
		var prof := [Vector2(0.0, 0.0), Vector2(0.028, 0.0), Vector2(0.033, 0.1), Vector2(0.031, 0.1), Vector2(0.026, 0.004), Vector2(0.0, 0.004)]
		if v == 1:
			H.revolve(gl, prof, Color.WHITE, 24, Vector3(0.1, y + 0.031, -0.07), Vector3(-1, 0, 0.3).normalized())
			var mk := parts.get_st("milk")
			Geo.box(mk, Vector3(0.05, y + 0.001, -0.07), Vector3(0.07, 0.0008, 0.05), Color(0.93, 0.93, 0.9), Basis(Vector3.UP, 0.3))
			mats["milk"] = H.gloss_mat(style, "milk_spill", 0.1, 0.6)
		else:
			H.revolve(gl, prof, Color.WHITE, 24, gp)
			var mk2 := parts.get_st("milk")
			H.revolve(mk2, [Vector2(0.0, 0.005), Vector2(0.026, 0.005), Vector2(0.027, 0.02), Vector2(0.0, 0.02)], Color(0.93, 0.93, 0.9), 20, gp)
			mats["milk"] = H.gloss_mat(style, "milk_spill", 0.3, 0.2)
		mats["glass"] = H.glass_mat(style, Color(0.95, 0.97, 0.98), 0.1, 0.7)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh
