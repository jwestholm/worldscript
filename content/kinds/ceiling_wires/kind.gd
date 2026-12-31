extends RefCounted
## Elkablar som hänger ur taket (lokalt: taket y = 0, nedåt negativt; data.ceiling_h ger takhöjden).
## En kopplingsdosa av bakelit (ibland bortriven: ett mörkt hål med söndrig puts runt), ur den hänger två-tre
## tygklädda kablar: en i en slinga till ett lossnat fäste en bit bort, en eller två rakt ner med fransiga
## koppartrådar i änden, och ibland en lamphållare utan glödlampa. Kablarna hänger tungt (kedjekurva) och
## har små knyckar där de legat i rör. Allt med vertexfärg; kastar skugga (lampan gör dem långa på väggen).
const Geo = preload("res://engine/presentation/geo.gd")
const Rng = preload("res://engine/core/rng.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.set_meta("ws_no_pick", true) # tunt och hängande: stoppar varken blick eller kula
	mi.mesh = style.cached("ceiling_wires:%d" % v, func() -> ArrayMesh: return _build(v))
	mi.material_override = style.cached("ceiling_wires_mat", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.8
		return m)
	mi.position = Vector3(0.0, float(p.get("ceiling_h", e.get("data", {}).get("ceiling_h", 3.0))) - 0.005, 0.0)
	root.add_child(mi)
	return root


static func _build(v: int) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(733 + v * 131)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var torn := rs.rng(0.0, 1.0) < 0.45
	var bake := Color(0.16, 0.12, 0.09)
	if torn:
		# hålet där dosan satt: mörkt, med en ring av söndrig puts och armering
		Geo.cylinder(st, Vector3(0, -0.004, 0), Vector3(0, 0.0, 0), 0.07, 10, Color(0.04, 0.035, 0.03), true)
		for k in 7:
			var a := TAU * float(k) / 7.0 + rs.rng(-0.3, 0.3)
			var r := rs.rng(0.07, 0.13)
			Geo.box(st, Vector3(cos(a) * r, -0.006, sin(a) * r), Vector3(rs.rng(0.015, 0.035), 0.004, rs.rng(0.01, 0.025)), Color(0.62, 0.6, 0.55).darkened(rs.rng(0.0, 0.3)), Basis(Vector3.UP, a))
	else:
		# kopplingsdosan: rund bakelit med ett lock som hänger snett i en skruv
		Geo.cylinder(st, Vector3(0, -0.035, 0), Vector3(0, 0.0, 0), 0.045, 12, bake, true)
		var lid := Basis(Vector3(1, 0, 0), rs.rng(0.4, 1.1))
		Geo.cylinder(st, Vector3(0.0, -0.04, 0.045) + lid * Vector3(0, 0, -0.045), Vector3(0.0, -0.04, 0.045) + lid * Vector3(0, -0.008, -0.045), 0.046, 12, bake.lightened(0.05), true)
	var cols := [Color(0.08, 0.07, 0.06), Color(0.3, 0.22, 0.14), Color(0.45, 0.42, 0.38), Color(0.12, 0.1, 0.1)]
	var n := 2 + int(rs.rng(0.0, 2.0))
	for i in n:
		var col: Color = cols[int(rs.rng(0.0, 3.99))]
		var start := Vector3(rs.rng(-0.025, 0.025), -0.03, rs.rng(-0.025, 0.025))
		var pts: Array = []
		var kind := i % 3 if v % 2 == 0 else (i + 1) % 3
		if kind == 0:
			# slinga till ett lossnat fäste en bit bort i taket (kedjekurva)
			var a := rs.rng(0.0, TAU)
			var end := Vector3(cos(a), 0.0, sin(a)) * rs.rng(0.5, 1.1) + Vector3(0, -0.012, 0)
			var sag := rs.rng(0.25, 0.7)
			for k in 25:
				var t := float(k) / 24.0
				var q := start.lerp(end, t)
				q.y -= sag * (1.0 - pow(2.0 * t - 1.0, 2.0)) * (cosh(0.0) / cosh(1.6 * (2.0 * t - 1.0))) * 1.6
				pts.append(q)
			Geo.box(st, end + Vector3(0, 0.006, 0), Vector3(0.012, 0.006, 0.02), Color(0.4, 0.4, 0.38), Basis(Vector3.UP, a))
		else:
			# rakt ner, lite i båge, med knyckar
			var L := rs.rng(0.35, 1.3)
			var drift := Vector3(rs.rng(-0.18, 0.18), 0, rs.rng(-0.18, 0.18))
			for k in 21:
				var t2 := float(k) / 20.0
				var q2 := start + Vector3(0, -L * t2, 0) + drift * t2 * t2
				q2 += Vector3(sin(t2 * 9.0 + float(i)), 0, cos(t2 * 7.0 + float(i))) * 0.012 * t2
				pts.append(q2)
			var tip: Vector3 = pts[-1]
			if kind == 1:
				# fransiga koppartrådar i änden
				for f in 4:
					var dirf := Vector3(rs.rng(-0.6, 0.6), -1.0, rs.rng(-0.6, 0.6)).normalized()
					Geo.tube(st, [tip, tip + dirf * rs.rng(0.02, 0.045)], [0.0012, 0.0008], 3, [_ring(Color(0.62, 0.35, 0.18), 3), _ring(Color(0.5, 0.28, 0.14), 3)], 1.0)
			else:
				# lamphållare av bakelit utan glödlampa (eller med en sönderslagen glödlampshals)
				Geo.cylinder(st, tip, tip + Vector3(0, -0.055, 0), 0.019, 10, bake, true)
				Geo.cylinder(st, tip + Vector3(0, -0.055, 0), tip + Vector3(0, -0.07, 0), 0.014, 10, Color(0.55, 0.5, 0.42), true)
				if rs.rng(0.0, 1.0) < 0.5:
					Geo.cylinder(st, tip + Vector3(0, -0.07, 0), tip + Vector3(0, -0.09, 0), 0.012, 8, Color(0.75, 0.75, 0.7), false)
		var radii: Array = []
		var cl: Array = []
		for k in pts.size():
			radii.append(0.0055)
			cl.append(_ring(col.lightened(0.04 * float(k % 3)), 6))
		Geo.tube(st, pts, radii, 6, cl, 1.0)
	st.generate_tangents()
	return st.commit()


static func _ring(c: Color, n: int) -> Array:
	var a: Array = []
	for j in n:
		a.append(c)
	return a
