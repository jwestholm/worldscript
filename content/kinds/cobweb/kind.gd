extends RefCounted
## Spindelväv i ett takhörn (lokalt: hörnet i origo, väggarna längs +x och +z, taket y = 0, nedåt negativt).
## Ett gammalt nät spänt snett över hörnet (triangeln mellan de två takkanterna och hörnkanten), sjunket och
## trasigt, med några radiella trådar och lösa trådar som hänger ner. Trådarna är linjer (tunnare än en pixel
## på håll, som riktigt silke), nätet en dubbelsidig yta (web.gdshader). Takhöjden: data.ceiling_h.
const Rng = preload("res://engine/core/rng.gd")
const SHADER = preload("res://content/kinds/cobweb/web.gdshader")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var root := Node3D.new()
	root.set_meta("wall_fit", false) # sitter mot väggarna med flit
	var mi := MeshInstance3D.new()
	mi.mesh = style.cached("cobweb:%d" % v, func() -> ArrayMesh: return _build(v))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# silke: stoppar varken blicken (spelens siktlinje) eller kulan (breakables.pick hoppar över den)
	mi.set_meta("ws_no_pick", true)
	mi.position = Vector3(0.0, float(p.get("ceiling_h", e.get("data", {}).get("ceiling_h", 3.0))) - 0.01, 0.0)
	# data.scale: större nät (ett övergivet hus där ingen städat på länge), 1 = vanligt
	var sc := float(e.get("data", {}).get("scale", p.get("scale", 1.0)))
	if not is_equal_approx(sc, 1.0):
		mi.scale = Vector3.ONE * sc
	root.add_child(mi)
	return root


static func _build(v: int) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(311 + v * 97)
	var mesh := ArrayMesh.new()
	# nätets hörn: på takkanterna (x, z) och nedåt i hörnet (y)
	var ax := rs.rng(0.35, 0.8)
	var az := rs.rng(0.35, 0.8)
	var ay := rs.rng(0.3, 0.65)
	var A := Vector3(ax, 0.0, 0.015)
	var B := Vector3(0.015, 0.0, az)
	var C := Vector3(0.015, -ay, 0.015)
	var sag := rs.rng(0.03, 0.09)
	# ytan: en triangel som sjunker mot mitten (dammet tynger), uppdelad i ett rutnät
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8
	var pts := {}
	for i in n + 1:
		for j in n + 1 - i:
			var u := float(i) / n
			var w := float(j) / n
			var t := 1.0 - u - w
			var pp := A * u + B * w + C * t
			var mid := u * w * t * 27.0 # 1 i mitten, 0 i kanterna
			pp += Vector3(0.35, -1.0, 0.35).normalized() * sag * mid
			pts[Vector2i(i, j)] = pp
	var tear := rs.rng(0.0, 1.0) # en del nät är nästan bortrivna
	for i in n:
		for j in n - i:
			var p0: Vector3 = pts[Vector2i(i, j)]
			var p1: Vector3 = pts[Vector2i(i + 1, j)]
			var p2: Vector3 = pts[Vector2i(i, j + 1)]
			var dens := clampf(1.0 - float(i + j) / n * 0.6 - tear * 0.5 + rs.rng(-0.2, 0.2), 0.0, 1.0)
			for q in [p0, p1, p2]:
				st.set_color(Color(1, 1, 1, dens))
				st.set_normal(Vector3(1, 1, 1).normalized())
				st.add_vertex(q)
			if i + j + 1 < n:
				var p3: Vector3 = pts[Vector2i(i + 1, j + 1)]
				for q in [p1, p3, p2]:
					st.set_color(Color(1, 1, 1, dens))
					st.set_normal(Vector3(1, 1, 1).normalized())
					st.add_vertex(q)
	st.commit(mesh)
	var sm := ShaderMaterial.new()
	sm.shader = SHADER
	mesh.surface_set_material(mesh.get_surface_count() - 1, sm)
	# trådar: kanterna, några radiella från hörnet, och lösa trådar som hänger ner med en dammtuss
	var ln := SurfaceTool.new()
	ln.begin(Mesh.PRIMITIVE_LINES)
	var col := Color(0.7, 0.68, 0.64, 0.4)
	var segs: Array = []
	# kanterna: bara bitvis kvar (avslitna), och de hänger i bågar
	for ed in [[A, B], [B, C], [C, A]]:
		var t0 := rs.rng(0.0, 0.3)
		var t1 := rs.rng(0.6, 1.0)
		if rs.f() < 0.8:
			_sag((ed[0] as Vector3).lerp(ed[1], t0), (ed[0] as Vector3).lerp(ed[1], t1), rs.rng(0.03, 0.08), segs)
	var hub := (A + B + C) / 3.0 + Vector3(0.35, -1.0, 0.35).normalized() * sag
	for k in 7:
		var u2 := rs.rng(0.0, 1.0)
		var w2 := rs.rng(0.0, 1.0 - u2)
		var e0: Vector3 = [A, B, C][k % 3]
		var e1: Vector3 = [B, C, A][k % 3]
		var edge := e0.lerp(e1, rs.rng(0.1, 0.9))
		_sag(Vector3(0.01, -0.005, 0.01).lerp(hub, 0.3), edge, rs.rng(0.02, 0.06), segs)
		if rs.f() < 0.6:
			_sag(hub, A * u2 + B * w2 + C * (1.0 - u2 - w2), rs.rng(0.01, 0.05), segs)
	for k in 2 + int(rs.f() * 4.0):
		var top := A.lerp(B, rs.rng(0.1, 0.9)) * rs.rng(0.4, 1.0)
		var hang := rs.rng(0.15, 0.6)
		var sway := Vector3(rs.rng(-0.04, 0.04), 0.0, rs.rng(-0.04, 0.04))
		# en hängande tråd i några led (den svänger lite, är aldrig helt rak)
		var prev := top
		for s2 in 4:
			var nx: Vector3 = top + Vector3(0, -hang * float(s2 + 1) / 4.0, 0) + sway * float(s2 + 1) / 4.0
			segs.append([prev, nx])
			prev = nx
	for sg in segs:
		for q2 in sg:
			ln.set_color(col)
			ln.set_normal(Vector3(1, 0.3, 1).normalized())
			ln.add_vertex(q2)
	ln.commit(mesh)
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.roughness = 0.6
	mesh.surface_set_material(mesh.get_surface_count() - 1, lm)
	return mesh


## En tråd mellan a och b som hänger ner i en båge (sag = hur djupt i förhållande till längden), i några led.
static func _sag(a: Vector3, b: Vector3, sag: float, segs: Array) -> void:
	var n := 6
	var prev := a
	var L := a.distance_to(b)
	for i in range(1, n + 1):
		var t := float(i) / n
		var q := a.lerp(b, t) + Vector3(0, -4.0 * t * (1.0 - t) * sag * L, 0)
		segs.append([prev, q])
		prev = q
