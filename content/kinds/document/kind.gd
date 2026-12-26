extends RefCounted
## Läsbart dokument. Noden ligger i gruppen "ws_readable" med meta "readable" (läsaren i spelaren visar texten)
## och "read_at" (punkten man tittar på). Papperet: rubriken med Label3D, brödtexten som grå rader.

const Geo = preload("res://engine/presentation/geo.gd")
const STYLE := ["sign", "news", "certificate", "paper"]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 3)
	var root := Node3D.new()
	var wall := v == 0 or v == 2
	var sz := [Vector2(0.5, 0.66), Vector2(0.42, 0.56), Vector2(0.34, 0.44), Vector2(0.22, 0.3)][v] as Vector2
	if float(p.get("w", 0.0)) > 0.0:
		sz = sz * (float(p["w"]) / sz.x)
	# linjära vertexfärger: gulnat papper
	var paper_c := [Color(0.62, 0.56, 0.42), Color(0.5, 0.46, 0.36), Color(0.66, 0.56, 0.36), Color(0.6, 0.55, 0.42)][v] as Color
	var st := Geo.begin()
	var holder := Node3D.new()
	root.add_child(holder)
	if wall:
		# på väggen: papperet i en ram, framsidan mot +z, hänger på väggen bakom (z = 0 är väggen)
		holder.position = Vector3(0, float(p.get("hang_y", 1.5)), 0.025)
		var fw := 0.035 if v == 0 else 0.028
		var fc := Color(0.12, 0.08, 0.05) if v == 0 else Color(0.55, 0.42, 0.16)
		var hw := sz.x * 0.5
		var hh := sz.y * 0.5
		Geo.box(st, Vector3(0, hh + fw * 0.5, 0), Vector3(hw + fw, fw * 0.5, 0.018), fc)
		Geo.box(st, Vector3(0, -hh - fw * 0.5, 0), Vector3(hw + fw, fw * 0.5, 0.018), fc)
		Geo.box(st, Vector3(-hw - fw * 0.5, 0, 0), Vector3(fw * 0.5, hh, 0.018), fc)
		Geo.box(st, Vector3(hw + fw * 0.5, 0, 0), Vector3(fw * 0.5, hh, 0.018), fc)
		Geo.box(st, Vector3(0, 0, -0.012), Vector3(hw, hh, 0.004), paper_c)
		_lines(st, Vector3(0, hh * 0.3, -0.0075), hw * 0.8, hh * 1.1, 9 if v == 0 else 4, Vector3.UP, Vector3.RIGHT, paper_c.darkened(0.55))
		if v == 2:
			# sigillet: en röd rund vaxklump nere till höger
			Geo.cylinder(st, Vector3(hw * 0.55, -hh * 0.65, -0.008), Vector3(hw * 0.55, -hh * 0.65, -0.002), 0.03, 12, Color(0.45, 0.05, 0.04))
		holder.add_child(_title(String(p.get("title", "")), Vector3(0, hh * 0.9, -0.006), sz.x * 0.86, v))
		root.set_meta("read_at", holder.position)
	else:
		# på bordet: papperet ligger platt (lite snett), +z mot läsaren
		holder.position = Vector3(0, float(p.get("table_h", 0.78)) + 0.003, 0)
		holder.rotation = Vector3(-PI * 0.5, 0, 0)
		var hw2 := sz.x * 0.5
		var hh2 := sz.y * 0.5
		Geo.box(st, Vector3(0, 0, -0.001), Vector3(hw2, hh2, 0.001), paper_c)
		if v == 1:
			# tidningsurklippet: ett vikt hörn och spalter
			Geo.box(st, Vector3(hw2 * 0.85, -hh2 * 0.85, 0.0004), Vector3(hw2 * 0.15, hh2 * 0.12, 0.0006), paper_c.darkened(0.1))
			for col in 3:
				var cx := -hw2 * 0.66 + float(col) * hw2 * 0.66
				_lines(st, Vector3(cx, hh2 * 0.3, 0.0012), hw2 * 0.28, hh2 * 1.15, 14, Vector3.UP, Vector3.RIGHT, paper_c.darkened(0.6))
		else:
			_lines(st, Vector3(0, hh2 * 0.5, 0.0012), hw2 * 0.8, hh2 * 1.35, 10, Vector3.UP, Vector3.RIGHT, Color(0.12, 0.14, 0.3))
		holder.add_child(_title(String(p.get("title", "")), Vector3(0, hh2 * 0.92, 0.0025), sz.x * 0.9, v))
		root.set_meta("read_at", holder.position)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.aged_mat("document", 0.9))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	holder.move_child(mi, 0)
	root.add_to_group("ws_readable")
	root.set_meta("readable", {"title": String(p.get("title", "")), "kicker": String(p.get("kicker", "")), "sub": String(p.get("sub", "")),
		"text": String(p.get("text", "")), "foot": String(p.get("foot", "")), "style": STYLE[v]})
	return root


## Rubriken på papperet: liten tryckt text, skalad så att den ryms på bredden.
static func _title(t: String, at: Vector3, width: float, v: int) -> Label3D:
	var lb := Label3D.new()
	lb.text = t
	lb.position = at
	lb.font_size = 48
	lb.outline_size = 0
	lb.modulate = Color(0.1, 0.08, 0.06) if v != 2 else Color(0.32, 0.2, 0.06)
	# överkanten vid at (texten växer nedåt), liten tryckt stil som ryms på bredden
	var px := [0.0008, 0.00085, 0.0007, 0.0006][v] as float
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	lb.width = width / px
	lb.pixel_size = px
	lb.double_sided = false
	lb.shaded = true
	lb.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	return lb


## Brödtextens rader: tunna mörka streck med ojämn längd (tryck eller handstil antyds).
static func _lines(st: SurfaceTool, top: Vector3, hw: float, h: float, n: int, up: Vector3, right: Vector3, col: Color) -> void:
	var step := h / float(maxi(n, 1))
	for i in n:
		var w := hw * (0.65 + 0.35 * absf(sin(float(i) * 2.7 + 0.5)))
		if i % 5 == 4:
			w *= 0.5
		var c := top - up * step * float(i) + right * (w - hw)
		Geo.box(st, c, (right * w + up * step * 0.18 + Vector3(0, 0, 0.0004)).abs(), col)
