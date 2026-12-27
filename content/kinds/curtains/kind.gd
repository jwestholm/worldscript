extends RefCounted
## Gardiner: två veckade längder (sinusveck) som hänger på var sida om fönstret och en spetskappa över
## fönstrets överkant, på en tunn stång. Lokalt: origo på golvet vid fönstret, +z = in i rummet.

const Geo = preload("res://engine/presentation/geo.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")
const LACE = preload("res://content/kinds/curtains/lace.gdshader")
const COLORS := [Color(0.72, 0.16, 0.34), Color(0.4, 0.55, 0.78), Color(0.93, 0.92, 0.88)]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 2)
	var col: Color = COLORS[v]
	var cl: Array = p.get("color", [])
	if cl.size() >= 3:
		col = Color(float(cl[0]), float(cl[1]), float(cl[2]))
	var ww := float(p.get("win_w", 1.25))
	var y0 := float(p.get("win_y0", 0.95))
	var y1 := float(p.get("win_y1", 2.45))
	var drop := float(p.get("drop", 0.0))
	var fabric := bool(p.get("fabric", false))
	var valance := bool(p.get("valance", true))
	var bottom := drop if drop > 0.0 else y0 - 0.05
	var top := y1 + 0.12
	var key := "curtains:%d:%s:%.2f:%.2f:%.2f:%.2f:%s:%s" % [v, col.to_html(), ww, y0, y1, drop, fabric, valance]
	var mesh: ArrayMesh = style.cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rod := Geo.begin()
		var lace_col := Color(0.95, 0.94, 0.9)
		var panel_w := clampf(ww * 0.3, 0.3, 0.5)
		for sx: float in [-1.0, 1.0]:
			# längden hänger utanför fönsterkanten och en bit in över glaset
			var x0 := sx * (ww * 0.5 + 0.18)
			var x1 := sx * (ww * 0.5 + 0.18 - panel_w)
			_folds(st, x0, x1, top - 0.03, bottom, 0.1, 7, col, 0.0 if fabric else 1.0, 0.09)
		# spetskappa: kort, tätt veckad, över hela bredden
		if valance:
			_folds(st, -(ww * 0.5 + 0.22), ww * 0.5 + 0.22, top, top - 0.32, 0.12, 22, lace_col if v < 2 else col, 1.0, 0.03)
		var m := ArrayMesh.new()
		var lm := ShaderMaterial.new()
		lm.shader = LACE
		st.generate_normals()
		st.commit(m)
		m.surface_set_material(0, lm)
		m.surface_set_name(0, "fabric") # ytnamnen läses av breakables (tyget rivs, stången bucklas)
		Geo.cylinder(rod, Vector3(-(ww * 0.5 + 0.28), top + 0.02, 0.1), Vector3(ww * 0.5 + 0.28, top + 0.02, 0.1), 0.012, 8, Color(0.62, 0.5, 0.3), true)
		for sx2: float in [-1.0, 1.0]:
			Geo.cylinder(rod, Vector3(sx2 * (ww * 0.5 + 0.28), top + 0.02, 0.1), Vector3(sx2 * (ww * 0.5 + 0.32), top + 0.02, 0.1), 0.022, 8, Color(0.62, 0.5, 0.3), true)
		Geo.commit(rod, m, style.vc_mat("prop", 0.5))
		m.surface_set_name(m.get_surface_count() - 1, "rod")
		return m)
	var root: Node3D = HauntNode.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)
	return root


## Veckad längd mellan x0 och x1 från y_top ner till y_bot, z = z0 + veck (sinus, djup amp).
## UV i meter längs tyget; COLOR.a = spets.
static func _folds(st: SurfaceTool, x0: float, x1: float, y_top: float, y_bot: float, z0: float, n_folds: int, col: Color, lace: float, amp: float) -> void:
	var seg := n_folds * 4
	var rows := 6
	var lc := col.srgb_to_linear()
	lc.a = lace
	var wlen := absf(x1 - x0)
	for i in seg:
		for j in rows:
			var quad: Array = []
			for k: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var u := float(i + int(k[0])) / seg
				var t := float(j + int(k[1])) / rows
				var x := lerpf(x0, x1, u)
				# vecken blir djupare och friare nedåt
				var z := z0 + amp * (0.6 + 0.6 * t) * sin(u * float(n_folds) * TAU)
				var y := lerpf(y_top, y_bot, t)
				quad.append([Vector3(x, y, z), Vector2(u * wlen * 1.6, t * (y_top - y_bot))])
			for idx: int in [0, 1, 2, 0, 2, 3]:
				var q: Array = quad[idx]
				st.set_color(lc)
				st.set_uv(q[1])
				st.add_vertex(q[0])
