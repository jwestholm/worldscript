extends RefCounted
## Utanpåliggande elrör (lokalt: längs x, väggen bakom vid z = -0.03, rummet åt +z). Röret går under taket
## (rummets höjd ur strukturen), hålls av klammer, har en fyrkantig kopplingsdosa och därifrån ett lodrätt rör
## ner till en rund vridströmbrytare av bakelit i axelhöjd. Variant 2 och 3: rörets ena ände har lossnat och
## hänger snett ner, och kablarna sticker ut ur röränden.
const Geo = preload("res://engine/presentation/geo.gd")
const Rng = preload("res://engine/core/rng.gd")


func node(e: Dictionary, _p: Dictionary, style: Object, ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var h := 3.0
	if ctx != null and ctx.get("structure") != null:
		var room: Dictionary = ctx.structure.room_at(float(e["x"]), float(e["z"]), float(e["y"]) + 0.9)
		if not room.is_empty():
			h = float(room["h"]) - (0.5 if String(room.get("ceiling", "flat")) == "dropped" else 0.0)
	var hq := snappedf(h, 0.1)
	var root := Node3D.new()
	root.set_meta("wall_fit", false) # sitter på väggen med flit
	var mi := MeshInstance3D.new()
	mi.mesh = style.cached("wall_conduit:%d:%.1f" % [v, hq], func() -> ArrayMesh: return _build(v, hq))
	mi.material_override = style.cached("wall_conduit_mat", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.55
		m.metallic = 0.35
		return m)
	root.add_child(mi)
	return root


static func _build(v: int, h: float) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(911 + v * 53)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var L := 2.4
	var y := h - rs.rng(0.14, 0.22)
	var z := -0.03 + 0.016
	var paint := Color(0.62, 0.62, 0.58).lerp(Color(0.5, 0.52, 0.47), rs.rng(0.0, 1.0))
	var rust := Color(0.38, 0.2, 0.1)
	var loose := v >= 2
	var x_end := L * 0.5
	var x_break := L * rs.rng(0.05, 0.3) if loose else x_end
	# röret: i bitar så att rosten varierar; efter brottet hänger resten snett ner
	var segs := 8
	for i in segs:
		var xa := -L * 0.5 + L * float(i) / segs
		var xb := -L * 0.5 + L * float(i + 1) / segs
		if xa >= x_break:
			break
		xb = minf(xb, x_break)
		var c := paint.lerp(rust, rs.rng(0.0, 0.35))
		Geo.cylinder(st, Vector3(xa, y, z), Vector3(xb, y, z), 0.011, 8, c, false)
	# klammer
	var xc := -L * 0.5 + 0.15
	while xc < x_break - 0.05:
		Geo.box(st, Vector3(xc, y, z - 0.002), Vector3(0.012, 0.016, 0.013), paint.darkened(0.15).lerp(rust, rs.rng(0.0, 0.5)))
		xc += rs.rng(0.5, 0.7)
	if loose:
		# den lossnade biten: vinklad ner från brottet, med kablar ur röränden
		var droop := rs.rng(0.35, 0.9)
		var len2 := x_end - x_break
		var dir := Vector3(cos(droop), -sin(droop), rs.rng(0.05, 0.25)).normalized()
		var a := Vector3(x_break + 0.02, y - 0.01, z)
		var b := a + dir * len2
		Geo.cylinder(st, a, b, 0.011, 8, paint.lerp(rust, 0.45), true)
		# kablarna i brottet och i änden
		for k in 3:
			var col := [Color(0.1, 0.08, 0.07), Color(0.35, 0.22, 0.12), Color(0.5, 0.45, 0.38)][k] as Color
			var off := Vector3(0, rs.rng(-0.004, 0.004), rs.rng(-0.004, 0.004))
			var pts: Array = []
			for q in 9:
				var t := float(q) / 8.0
				pts.append(Vector3(x_break - 0.01, y, z).lerp(a, t) + off + Vector3(0, -0.03 * sin(PI * t), 0))
			Geo.tube(st, pts, _const(pts.size(), 0.0035), 5, _cols(pts.size(), col, 5), 1.0)
			var tip := b + dir * rs.rng(0.04, 0.14) + Vector3(0, -rs.rng(0.0, 0.1), 0)
			Geo.tube(st, [b + off, b.lerp(tip, 0.5) + Vector3(0, -0.02, 0) + off, tip + off], _const(3, 0.0035), 5, _cols(3, col, 5), 1.0)
	# kopplingsdosan och röret ner till strömbrytaren (i den hela änden)
	var xj := -L * 0.5 + rs.rng(0.12, 0.35)
	Geo.box(st, Vector3(xj, y, z + 0.004), Vector3(0.045, 0.045, 0.026), paint.darkened(0.08).lerp(rust, rs.rng(0.0, 0.3)))
	Geo.box(st, Vector3(xj, y, z + 0.031), Vector3(0.048, 0.048, 0.003), paint.darkened(0.2))
	var ys := 1.25 + rs.rng(-0.05, 0.1)
	Geo.cylinder(st, Vector3(xj, ys + 0.04, z), Vector3(xj, y - 0.045, z), 0.009, 8, paint.lerp(rust, rs.rng(0.0, 0.3)), false)
	# vridströmbrytaren: rund bakelitdosa, vredet snett
	var bake := Color(0.14, 0.1, 0.08) if rs.rng(0.0, 1.0) < 0.6 else Color(0.72, 0.68, 0.6)
	Geo.cylinder(st, Vector3(xj, ys, -0.03), Vector3(xj, ys, -0.03 + 0.045), 0.042, 14, bake, true)
	var knob := Basis(Vector3(0, 0, 1), rs.rng(-0.8, 0.8))
	Geo.box(st, Vector3(xj, ys, 0.024), Vector3(0.03, 0.007, 0.01), bake.darkened(0.3), knob)
	return st.commit()


static func _const(n: int, r: float) -> Array:
	var a: Array = []
	for i in n:
		a.append(r)
	return a


static func _cols(n: int, c: Color, sides: int) -> Array:
	var a: Array = []
	for i in n:
		var ring: Array = []
		for j in sides:
			ring.append(c)
		a.append(ring)
	return a
