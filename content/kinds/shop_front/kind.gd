extends RefCounted
## Skyltfönster i en galleria (sätts i en bred dörröppning, door "gone", w = params.w; lokalt: glaset i z = 0,
## +z ut mot torget, origo på golvet mitt i öppningen). Aluminiumprofiler delar öppningen i fack (högst 1,2 m
## breda), en tvärpost på 1,15 m: varje ruta är en egen del och krossas för sig (man ser och skjuter igenom).
## Ovanför öppningen en skylt med butikens namn (params.sign, params.color; params.lit: tänd, flimrar svagt).
## Variant 0: helt, dörren i mittfacket står öppen (inget glas där); 1: krossat (bara skärvor kvar i ramarna,
## glas på golvet); 2: gallret nere (stängd butik, plåtlameller framför glaset).
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Rng = preload("res://engine/core/rng.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")

const OH := 2.28 # öppningens höjd (planens öppningar är 2,3 m)
const TR := 1.15 # tvärposten
## inredningen ställer föremålet 0,15 m in från väggens mittlinje (halva väggen plus halva djupet): glaset ska
## sitta i väggen, så allt ritas så mycket bakåt
const ZW := -0.15


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 2)
	var w := snappedf(clampf(float(p.get("w", 3.0)), 1.2, 8.0), 0.05)
	var root: Node3D = HauntNode.new()
	if not p.get("sign_only", false):
		var mi := MeshInstance3D.new()
		mi.position.z = ZW
		mi.mesh = style.cached("shop_front:%d:%.2f" % [v, w], func() -> ArrayMesh: return _build(v, w, style))
		root.add_child(mi)
		mi.set_instance_shader_parameter("seed", float(absi(hash(String(e.get("id", "")))) % 1000) * 0.37)
	var text := String(p.get("sign", ""))
	if text != "":
		var col: Array = p.get("color", [0.8, 0.2, 0.15])
		var board := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(minf(w + 0.4, 6.0), 0.5, 0.06)
		board.mesh = bm
		board.position = Vector3(0, OH + 0.42, ZW + 0.13)
		board.material_override = Wear.material(style, "paint", [0.08, 0.08, 0.09], 0.8)
		root.add_child(board)
		var lb := Label3D.new()
		lb.text = text
		lb.font_size = 96
		lb.outline_size = 0
		# texten får plats på skylten (krymps om den är för lång; 1/1, skolskylten gick utanför sin)
		var fnt: Font = lb.font if lb.font != null else ThemeDB.fallback_font
		var tsz := fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96)
		lb.pixel_size = minf(0.0032, minf((bm.size.x - 0.25) / maxf(1.0, tsz.x), 0.44 / maxf(1.0, tsz.y)))
		lb.position = Vector3(0, OH + 0.42, ZW + 0.165)
		lb.modulate = Color(col[0], col[1], col[2])
		var lit := bool(p.get("lit", false))
		lb.shaded = not lit
		if not lit:
			lb.modulate = Color(col[0], col[1], col[2]) * 0.55
		root.add_child(lb)
		if lit:
			var ol := OmniLight3D.new()
			ol.light_color = Color(col[0], col[1], col[2])
			ol.light_energy = 0.5
			ol.omni_range = 3.0
			ol.position = Vector3(0, OH + 0.3, 0.6)
			root.add_child(ol)
	return root


static func _build(v: int, w: float, style: Object) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(4409 + v * 17 + int(w * 20.0))
	var alu := Geo.begin()
	var glass := Geo.begin()
	var shards := Geo.begin()
	var grille := Geo.begin()
	var W := Color.WHITE
	var n := maxi(1, int(ceil(w / 1.2)))
	if v == 0 and n % 2 == 0:
		n += 1
	var bw := w / float(n)
	var t := 0.03
	# karmen: tröskel, överstycke, sidostycken; poster mellan facken; tvärpost (utom i dörrfacket)
	Geo.box(alu, Vector3(0, 0.03, 0), Vector3(w * 0.5, 0.03, 0.05), W)
	Geo.box(alu, Vector3(0, OH - t, 0), Vector3(w * 0.5, t, 0.05), W)
	for k in n + 1:
		var x := -w * 0.5 + bw * float(k)
		Geo.box(alu, Vector3(clampf(x, -w * 0.5 + t, w * 0.5 - t), OH * 0.5, 0), Vector3(t, OH * 0.5, 0.05), W)
	var door := int(n / 2.0) if v == 0 else -1
	for k in n:
		var x0 := -w * 0.5 + bw * float(k) + t
		var x1 := x0 + bw - 2.0 * t
		var cx := (x0 + x1) * 0.5
		var hw := (x1 - x0) * 0.5
		if k == door:
			# dörren står öppen: bladet (glas i aluminiumram) uppvikt mot posten, inåt butiken
			var b := Basis(Vector3.UP, -1.35)
			var piv := Vector3(x0, 0, -0.02)
			for yy in [0.06, 2.1]:
				Geo.box(alu, piv + b * Vector3(hw, yy, 0), Vector3(hw, 0.04, 0.02), W, b)
			for xx in [0.03, 2.0 * hw - 0.03]:
				Geo.box(alu, piv + b * Vector3(xx, 1.08, 0), Vector3(0.03, 1.04, 0.02), W, b)
			Geo.box(glass, piv + b * Vector3(hw, 0.55, 0), Vector3(hw - 0.05, 0.45, 0.004), W, b)
			Geo.box(glass, piv + b * Vector3(hw, 1.6, 0), Vector3(hw - 0.05, 0.46, 0.004), W, b)
			continue
		Geo.box(alu, Vector3(cx, TR, 0), Vector3(hw, 0.025, 0.04), W)
		for row in 2:
			var y0 := 0.06 if row == 0 else TR + 0.025
			var y1 := TR - 0.025 if row == 0 else OH - 2.0 * t
			if v == 1:
				# krossat: en tagg kvar i hörnet av ramen
				var cy := y0 if rs.f() < 0.5 else y1
				var sx := x0 if rs.f() < 0.5 else x1
				var a := Vector3(sx, cy, 0)
				var bb := Vector3(lerpf(sx, cx, rs.rng(0.3, 0.8)), cy, 0)
				var cc := Vector3(sx, lerpf(cy, (y0 + y1) * 0.5, rs.rng(0.3, 0.9)), 0)
				Geo.tri(shards, a, bb, cc, Vector3(0, 0, 1), W)
				Geo.tri(shards, a, cc, bb, Vector3(0, 0, -1), W)
			else:
				Geo.box(glass, Vector3(cx, (y0 + y1) * 0.5, 0), Vector3(hw, (y1 - y0) * 0.5, 0.005), W)
	if v == 1:
		# glaset på golvet, mest på butikssidan
		for k in 26:
			var c2 := Vector3(rs.rng(-w * 0.5, w * 0.5), 0.004, rs.rng(-1.4, 0.6))
			var s2 := rs.rng(0.03, 0.12)
			Geo.box(shards, c2, Vector3(s2, 0.003, s2 * rs.rng(0.4, 1.0)), W, Basis(Vector3.UP, rs.rng(0.0, 3.1)))
	if v == 2:
		# gallret: lameller ända ned framför glaset, styrskenor, låda upptill
		var y := 0.03
		while y < OH - 0.1:
			Geo.box(grille, Vector3(0, y + 0.04, 0.1), Vector3(w * 0.5, 0.035, 0.008), W, Basis(Vector3.RIGHT, 0.12))
			y += 0.085
		for sx in [-1.0, 1.0]:
			Geo.box(alu, Vector3(sx * (w * 0.5 - 0.02), OH * 0.5, 0.1), Vector3(0.025, OH * 0.5, 0.03), W)
		Geo.box(alu, Vector3(0, OH - 0.08, 0.13), Vector3(w * 0.5, 0.1, 0.08), W)
	var mesh := ArrayMesh.new()
	Geo.commit(alu, mesh, Wear.material(style, "chrome", [0.55, 0.56, 0.57], 0.6), "metal_frame")
	Geo.commit(glass, mesh, _glass_mat(style), "glass")
	Geo.commit(shards, mesh, _glass_mat(style), "glass_shards")
	Geo.commit(grille, mesh, Wear.material(style, "zinc", [0.5, 0.5, 0.5], 0.8), "metal_grille")
	return mesh


static func _glass_mat(style: Object) -> Material:
	return style.cached("shop_front_glass", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.55, 0.65, 0.66, 0.16)
		m.roughness = 0.05
		m.metallic_specular = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)
