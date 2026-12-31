extends RefCounted
## Skoltavla (lektionssalen): 0 grön kritttavla, 1 svart kritttavla, 2 whiteboard, 3 x 1,2 m. Träram (whiteboard:
## aluminium), en hylla längs underkanten med kritbitar och en tavelsudd. På tavlan: rader som ser ut som handstil
## (krita: ljust gråvitt; whiteboard: blått tusch), ett uppställt räknetal i ett hörn, ett halvt suddat fält med
## kritdamm, och med data.blood en blodig hand som tagit tag i tavlan och dragits nedåt. Allt är geometri (ingen
## läsbar text). Origo i väggens yta, +z ut i rummet; data.hang_y = tavlans mitt över golvet.
const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const H = preload("res://content/kinds/_shared/home.gd")
const Rng = preload("res://engine/core/rng.gd")

const W := 3.0
const HT := 1.2


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0)) % 3
	var blood := bool(p.get("blood", true))
	var mi := MeshInstance3D.new()
	mi.mesh = style.cached("school_board:%d:%s" % [v, str(blood)], func() -> ArrayMesh: return _build(v, blood, style))
	mi.position = Vector3(0, float(p.get("hang_y", 1.45)), 0)
	var root := Node3D.new()
	root.add_child(mi)
	return root


static func _build(v: int, blood: bool, style: Object) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(6151 + v * 29)
	var parts := PG.Parts.new()
	var mats := {}
	var hw := W * 0.5
	var hh := HT * 0.5
	# skivan
	var bd := parts.get_st("board")
	var face: Color = [Color(0.14, 0.24, 0.19), Color(0.07, 0.075, 0.08), Color(0.9, 0.91, 0.9)][v]
	Geo.box(bd, Vector3(0, 0, 0.012), Vector3(hw, hh, 0.012), face)
	mats["board"] = H.gloss_mat(style, "board_face_%d" % v, 0.85 if v < 2 else 0.25, 0.0 if v < 2 else 0.4)
	# ramen och hyllan
	var fname := "alu" if v == 2 else "frame"
	var fr := parts.get_st(fname)
	var fc := Color(0.7, 0.71, 0.72) if v == 2 else Color(0.5, 0.34, 0.2)
	Geo.box(fr, Vector3(0, hh + 0.025, 0.02), Vector3(hw + 0.05, 0.025, 0.02), fc)
	Geo.box(fr, Vector3(0, -hh - 0.025, 0.02), Vector3(hw + 0.05, 0.025, 0.02), fc)
	for sx: float in [-1.0, 1.0]:
		Geo.box(fr, Vector3(sx * (hw + 0.025), 0, 0.02), Vector3(0.025, hh, 0.02), fc)
	Geo.box(fr, Vector3(0, -hh - 0.055, 0.06), Vector3(hw, 0.008, 0.045), fc.darkened(0.1)) # hyllan
	Geo.box(fr, Vector3(0, -hh - 0.04, 0.1), Vector3(hw, 0.012, 0.005), fc.darkened(0.1))   # hyllans kant
	mats[fname] = H.gloss_mat(style, "board_frame_%s" % fname, 0.35 if v == 2 else 0.6, 0.0, 0.6 if v == 2 else 0.0)
	# skriften: krita (gråvit) eller tusch (blått); "handstil" = korta lutande drag i ord längs rader
	var ink_name := "ink" if v == 2 else "chalk"
	var ink := parts.get_st(ink_name)
	var ic := Color(0.12, 0.22, 0.55) if v == 2 else Color(0.82, 0.83, 0.8)
	var z0 := 0.0245
	var rows := 5
	for r in rows:
		var y := hh - 0.16 - r * 0.17
		var x := -hw + 0.18
		var end := hw * (0.35 if r < 3 else 0.9) - rs.rng(0.0, 0.5)
		while x < end:
			var word := rs.rng(0.12, 0.34)
			var xe := minf(x + word, end)
			var xx := x
			while xx < xe:
				var hgt := rs.rng(0.03, 0.065) if rs.rng(0.0, 1.0) > 0.2 else rs.rng(0.07, 0.1)
				var sl := rs.rng(-0.25, 0.1)
				Geo.box(ink, Vector3(xx, y + hgt * 0.5, z0), Vector3(0.0035, hgt * 0.5, 0.0006), ic, Basis(Vector3.BACK, sl))
				if rs.rng(0.0, 1.0) < 0.5:
					Geo.box(ink, Vector3(xx + 0.012, y + 0.012, z0), Vector3(0.012, 0.003, 0.0006), ic, Basis(Vector3.BACK, rs.rng(-0.3, 0.3)))
				xx += rs.rng(0.018, 0.03)
			x = xe + rs.rng(0.05, 0.09)
	# räknetalet uppe till höger: tre rader siffror (drag), ett streck under, svaret
	for k in 3:
		for d in 4:
			var cx := hw * 0.55 + d * 0.07
			var cy := hh - 0.2 - k * 0.13
			Geo.box(ink, Vector3(cx, cy, z0), Vector3(0.004, 0.04, 0.0006), ic, Basis(Vector3.BACK, rs.rng(-0.4, 0.4)))
			Geo.box(ink, Vector3(cx + 0.015, cy + rs.rng(-0.03, 0.03), z0), Vector3(0.016, 0.004, 0.0006), ic)
	Geo.box(ink, Vector3(hw * 0.55 + 0.1, hh - 0.52, z0), Vector3(0.17, 0.004, 0.0006), ic)
	mats[ink_name] = H.gloss_mat(style, "board_%s" % ink_name, 0.95)
	# ett suddat fält: kritdammet ligger kvar som en ljusare dimma i svepande band
	if v < 2:
		var dust := parts.get_st("dust")
		for b in 5:
			Geo.box(dust, Vector3(hw * 0.12 + rs.rng(-0.1, 0.1), -hh * 0.2 + b * 0.07, z0 - 0.0002),
				Vector3(0.42, 0.04, 0.0004), face.lerp(Color(0.7, 0.72, 0.7), 0.22 + rs.rng(0.0, 0.1)), Basis(Vector3.BACK, rs.rng(-0.12, 0.12)))
		mats["dust"] = H.gloss_mat(style, "board_dust_%d" % v, 0.95)
	# hyllan: kritbitar (eller tuschpennor) och en tavelsudd
	var ch := parts.get_st("chalk" if v < 2 else "ink")
	for k in 4:
		var px := rs.rng(-hw + 0.2, hw - 0.4)
		var cc: Color = Color(0.92, 0.92, 0.88) if v < 2 else [Color(0.1, 0.2, 0.6), Color(0.6, 0.1, 0.1), Color(0.1, 0.1, 0.1), Color(0.1, 0.5, 0.2)][k]
		Geo.box(ch, Vector3(px, -hh - 0.04, 0.07), Vector3(0.03 if v < 2 else 0.06, 0.006, 0.006), cc, Basis(Vector3.UP, rs.rng(-0.5, 0.5)))
	var sp := parts.get_st("sponge")
	Geo.box(sp, Vector3(hw - 0.3, -hh - 0.025, 0.065), Vector3(0.07, 0.022, 0.028), Color(0.55, 0.45, 0.3))
	Geo.box(sp, Vector3(hw - 0.3, -hh - 0.05, 0.065), Vector3(0.068, 0.005, 0.027), Color(0.25, 0.25, 0.27))
	mats["sponge"] = H.gloss_mat(style, "board_sponge", 0.95)
	if blood:
		# en blodig hand har tagit tag i tavlan och dragits nedåt: handflata, fyra fingrar och ränder ner mot hyllan
		var bl := parts.get_st("blood")
		var bc := Color(0.32, 0.03, 0.02)
		var hx := -hw * 0.25
		var hy := hh * 0.35
		Geo.box(bl, Vector3(hx, hy, z0 + 0.0003), Vector3(0.045, 0.05, 0.0005), bc, Basis(Vector3.BACK, 0.1))
		for f in 4:
			Geo.box(bl, Vector3(hx - 0.033 + f * 0.022, hy + 0.08 + (0.012 if f in [1, 2] else 0.0), z0 + 0.0003), Vector3(0.008, 0.035, 0.0005), bc,
				Basis(Vector3.BACK, -0.15 + f * 0.08))
		Geo.box(bl, Vector3(hx + 0.06, hy + 0.0, z0 + 0.0003), Vector3(0.008, 0.028, 0.0005), bc, Basis(Vector3.BACK, -0.7))
		for k in 4:
			var lx := hx - 0.03 + k * 0.02 + rs.rng(-0.005, 0.005)
			var ln := rs.rng(0.15, 0.4)
			Geo.box(bl, Vector3(lx, hy - 0.05 - ln * 0.5, z0 + 0.0003), Vector3(0.004 + rs.rng(0.0, 0.003), ln * 0.5, 0.0005), bc.darkened(0.2))
		mats["blood"] = H.gloss_mat(style, "board_blood", 0.4, 0.3)
	var mesh := ArrayMesh.new()
	parts.commit(mesh, mats)
	return mesh
