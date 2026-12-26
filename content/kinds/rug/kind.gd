extends RefCounted
## Matta: en tunn platta (mönster i rug.gdshader) med fransar i kortändarna. Lokalt: x = längd, z = bredd.

const Geo = preload("res://engine/presentation/geo.gd")
const RUG = preload("res://content/kinds/rug/rug.gdshader")
const BASE := [Color(0.38, 0.08, 0.07), Color(0.55, 0.22, 0.2), Color(0.75, 0.72, 0.62), Color(0.5, 0.52, 0.52), Color(0.4, 0.09, 0.08)]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 4)
	var w := float(p.get("w", 2.0))
	var d := float(p.get("d", 1.4))
	var base: Color = BASE[v]
	var cl: Array = p.get("color", [])
	if cl.size() >= 3:
		base = Color(float(cl[0]), float(cl[1]), float(cl[2]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lc := base.srgb_to_linear()
	lc.a = float(v) / 4.0 # (3 -> 0.75: rölakan, 4 -> 1.0: blommig)
	var y := 0.006 if v != 1 else 0.009
	var corners: Array = [[-w * 0.5, -d * 0.5, 0.0, 0.0], [w * 0.5, -d * 0.5, 1.0, 0.0], [w * 0.5, d * 0.5, 1.0, 1.0], [-w * 0.5, d * 0.5, 0.0, 1.0]]
	for idx: int in [0, 1, 2, 0, 2, 3]:
		var cq: Array = corners[idx]
		st.set_normal(Vector3.UP)
		st.set_color(lc)
		st.set_uv(Vector2(float(cq[2]), float(cq[3])))
		st.add_vertex(Vector3(float(cq[0]), y, float(cq[1])))
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	var m := ShaderMaterial.new()
	m.shader = RUG
	m.set_shader_parameter("size", Vector2(w, d))
	mesh.surface_set_material(0, m)
	if v != 2:
		# kanten (tjocklek) och fransar i kortändarna
		var fr := Geo.begin()
		var fc := Color(0.86, 0.82, 0.72)
		Geo.box(fr, Vector3(0, y * 0.5, d * 0.5), Vector3(w * 0.5, y * 0.5, 0.004), base.darkened(0.3))
		Geo.box(fr, Vector3(0, y * 0.5, -d * 0.5), Vector3(w * 0.5, y * 0.5, 0.004), base.darkened(0.3))
		var rs := Geo.stream(hash(String(e.get("id", ""))))
		for sx: float in [-1.0, 1.0]:
			var nf := int(d / 0.025)
			for i in nf:
				var z := -d * 0.5 + d * (float(i) + 0.5) / nf
				var ln := rs.rng(0.05, 0.08)
				Geo.box(fr, Vector3(sx * (w * 0.5 + ln * 0.5), 0.003, z + rs.rng(-0.004, 0.004)), Vector3(ln * 0.5, 0.002, 0.004), fc.darkened(rs.rng(0.0, 0.2)))
		Geo.commit(fr, mesh, style.vc_mat("fabric", 0.95))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var root := Node3D.new()
	root.add_child(mi)
	return root
