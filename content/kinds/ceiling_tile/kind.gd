extends RefCounted
## En lös takplatta i ett undertak (mineralull, 60 x 60 x 1,5 cm, smutsigt vit med fuktfläckar): den har släppt ur
## skenorna och hänger snett ner, fast i ena kanten. Allt ligger under noden "Hang" vars origo är kanten i taket, så
## att plattan gungar när den träffas och rasar ner (breakables: hang, strength 1). Varianten ger lutningen
## (25-70 grader) och fläckarna. Origo på golvet under plattans fästkant; plattan hänger åt +z. Takhöjden:
## data.ceiling_h (undertaket).
const Geo = preload("res://engine/presentation/geo.gd")
const PG = preload("res://content/kinds/_shared/period_geo.gd")
const Rng = preload("res://engine/core/rng.gd")

const S := 0.6
const T := 0.015


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0)) % 4
	var ch := float(p.get("ceiling_h", e.get("data", {}).get("ceiling_h", 2.6)))
	var root := Node3D.new()
	root.set_meta("wall_fit", false)
	var hang := Node3D.new()
	hang.name = "Hang"
	hang.position = Vector3(0, ch - 0.02, 0)
	root.add_child(hang)
	var mi := MeshInstance3D.new()
	mi.mesh = style.cached("ceiling_tile:%d" % v, func() -> ArrayMesh: return _build(v, style))
	mi.rotation.x = [0.45, 0.8, 1.05, 1.25][v]
	hang.add_child(mi)
	return root


static func _build(v: int, style: Object) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(977 + v * 131)
	var parts := PG.Parts.new()
	var st := parts.get_st("cardboard")
	var base := Color(0.74, 0.72, 0.66).darkened(rs.rng(0.0, 0.15))
	var stain := Color(0.52, 0.43, 0.29)
	# fuktfläckar: en-två runda med mörkare rand (vattenränder), mjukt över ett rutnät med färg per hörn
	var blobs: Array = []
	for b in int(rs.rng(1.0, 2.99)):
		blobs.append([Vector2(rs.rng(-0.2, 0.2), rs.rng(0.1, 0.5)), rs.rng(0.08, 0.2), rs.rng(0.3, 0.7)])
	var n := 12
	var c := S / n
	var col_at := func(x: float, z: float) -> Color:
		var w := 0.0
		for bl: Array in blobs:
			var d := Vector2(x, z).distance_to(bl[0] as Vector2) / float(bl[1])
			var fill := clampf(1.2 - d, 0.0, 1.0) * 0.55
			var ring := exp(-pow((d - 1.0) * 6.0, 2.0))
			w = maxf(w, (fill + ring * 0.8) * float(bl[2]))
		return base.lerp(stain, clampf(w, 0.0, 0.85))
	for side: float in [1.0, -1.0]:
		var yy := T * 0.5 * side
		for i in n:
			for k in n:
				var x0 := -S * 0.5 + i * c
				var z0 := k * c
				var q := [Vector2(x0, z0), Vector2(x0 + c, z0), Vector2(x0 + c, z0 + c), Vector2(x0, z0 + c)]
				var tri := [0, 2, 1, 0, 3, 2] if side < 0.0 else [0, 1, 2, 0, 2, 3]
				for t: int in tri:
					var p2: Vector2 = q[t]
					st.set_normal(Vector3(0, side, 0))
					st.set_uv(p2)
					st.set_color((col_at.call(p2.x, p2.y) as Color) if side < 0.0 else base.lerp(Color(0.5, 0.48, 0.44), 0.4))
					st.add_vertex(Vector3(p2.x, yy, p2.y))
	# kanterna
	var ed := base.darkened(0.1)
	Geo.box(st, Vector3(0, 0, 0.0), Vector3(S * 0.5, T * 0.5, 0.002), ed)
	Geo.box(st, Vector3(0, 0, S), Vector3(S * 0.5, T * 0.5, 0.002), ed)
	Geo.box(st, Vector3(-S * 0.5, 0, S * 0.5), Vector3(0.002, T * 0.5, S * 0.5), ed)
	Geo.box(st, Vector3(S * 0.5, 0, S * 0.5), Vector3(0.002, T * 0.5, S * 0.5), ed)
	var mesh := ArrayMesh.new()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.97
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	parts.commit(mesh, {"cardboard": style.cached("ceiling_tile_mat", func() -> StandardMaterial3D: return m) if style != null and style.has_method("cached") else m})
	return mesh
