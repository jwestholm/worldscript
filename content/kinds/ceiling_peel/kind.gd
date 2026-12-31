extends RefCounted
## Takfärg som släppt i flak (lokalt y = 0 i taket, nedåt negativt): varje flak sitter fast en bit längs taket,
## lossnar och rullar sig nedåt i en spiral med den målade sidan utåt. Några långa, smala som hänger rakt ner.
## Ytan är tunn och dubbelsidig (peel.gdshader: färg på framsidan, puts på baksidan). Takhöjden: data.ceiling_h.
const Rng = preload("res://engine/core/rng.gd")
const SHADER = preload("res://content/kinds/ceiling_peel/peel.gdshader")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.set_meta("ws_no_pick", true) # tunt och hängande: stoppar varken blick eller kula
	var col: Array = p.get("color", [0.5, 0.48, 0.42])
	var c := Color(col[0], col[1], col[2])
	mi.mesh = style.cached("ceiling_peel:%d:%s" % [v, c.to_html(false)], func() -> ArrayMesh: return _build(v, c))
	mi.material_override = style.cached("ceiling_peel_mat", func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = SHADER
		return m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.position.y = float(p.get("ceiling_h", e.get("data", {}).get("ceiling_h", 3.0))) - 0.004
	root.add_child(mi)
	return root


static func _build(v: int, col: Color) -> ArrayMesh:
	var rs: Rng.Stream = Rng.Stream.new(91 + v * 131)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 7 + v % 3 * 4 + int(rs.f() * 4.0)
	var main_a := rs.rng(0.0, TAU)
	for i in n:
		var base := Vector3(rs.rng(-0.32, 0.32), 0.0, rs.rng(-0.32, 0.32))
		var a := main_a + rs.rng(-0.7, 0.7)
		var dirv := Vector3(cos(a), 0.0, sin(a))
		var hang := rs.f() < 0.2 # långa, smala remsor som hänger nästan rakt ner
		var w := rs.rng(0.03, 0.07) if hang else rs.rng(0.07, 0.24) * (1.0 if rs.f() < 0.5 else 0.6)
		var ln := rs.rng(0.3, 0.65) if hang else rs.rng(0.1, 0.4)
		var curl := rs.rng(0.9, 1.6) if hang else rs.rng(2.2, 4.6)
		var flat := ln * rs.rng(0.0, 0.3)
		var twist := rs.rng(-0.8, 0.8)
		var cup := w * rs.rng(0.05, 0.25)
		_strip(st, base, dirv, w, ln, curl, flat, twist, cup, col.darkened(rs.rng(0.0, 0.18)))
	# den kala fläcken i taket som flaken kom ifrån (framsidan nedåt, mot rummet)
	var r := rs.rng(0.45, 0.58)
	var pa := Vector3(-r, -0.002, r)
	var pb := Vector3(-r, -0.002, -r)
	var pc := Vector3(r, -0.002, -r)
	var pd := Vector3(r, -0.002, r)
	var pcol := Color(col.r, col.g, col.b, 0.0)
	for q in [[pa, Vector2(0, 0)], [pc, Vector2(1, 1)], [pb, Vector2(0, 1)], [pa, Vector2(0, 0)], [pd, Vector2(1, 0)], [pc, Vector2(1, 1)]]:
		st.set_color(pcol)
		st.set_uv(q[1])
		st.add_vertex(q[0])
	st.generate_normals()
	var m := ArrayMesh.new()
	st.commit(m)
	return m


## Ett flak: mittlinjen lämnar taket efter "flat" meter och böjer sig nedåt med ökande krökning (spiral).
static func _strip(st: SurfaceTool, base: Vector3, dirv: Vector3, w: float, ln: float, curl: float, flat: float, twist: float, cup: float, col: Color) -> void:
	var seg := 14
	var across := 5
	var pts: Array = []
	var p := base
	var side0 := Vector3.UP.cross(dirv).normalized()
	var ds := ln / seg
	for k in seg + 1:
		var s := k * ds
		var th := 0.0
		if s > flat:
			th = curl * pow((s - flat) / maxf(ln - flat, 0.01), 1.4)
		var tang := dirv * cos(th) + Vector3.DOWN * sin(th)
		var side := side0.rotated(tang.normalized(), twist * s / ln)
		var nrm := tang.cross(side).normalized()
		var row: Array = []
		for j in across:
			var u := float(j) / (across - 1)
			var x := (u - 0.5) * w * (1.0 - 0.35 * s / ln)
			# skålad: kanterna böjer sig mot den omålade sidan
			row.append(p + side * x + nrm * cup * pow(2.0 * u - 1.0, 2.0))
		pts.append(row)
		p += tang * ds
	for k in seg:
		for j in across - 1:
			var a: Vector3 = pts[k][j]
			var b: Vector3 = pts[k][j + 1]
			var c: Vector3 = pts[k + 1][j + 1]
			var d: Vector3 = pts[k + 1][j]
			var ua := Vector2(float(j) / (across - 1), float(k) / seg)
			var ub := Vector2(float(j + 1) / (across - 1), float(k) / seg)
			var uc := Vector2(float(j + 1) / (across - 1), float(k + 1) / seg)
			var ud := Vector2(float(j) / (across - 1), float(k + 1) / seg)
			# framsidan (den målade) vänd nedåt där flaket ligger mot taket
			for q in [[a, ua], [c, uc], [b, ub], [a, ua], [d, ud], [c, uc]]:
				st.set_color(col)
				st.set_uv(q[1])
				st.add_vertex(q[0])
