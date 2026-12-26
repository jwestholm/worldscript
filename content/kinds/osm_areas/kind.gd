extends RefCounted
## Stadens ytor i en ruta (generatorn city.osm): varje yta trianguleras och läggs platt strax över marken. Färg och
## mönster efter klass (area.gdshader); UV längs ytans långa axel så att parkeringsrutor och planlinjer följer ytan.
## Rena markanvändningsytor (bostäder, skolor) ritas inte: där syns marken, trädgårdarna och träden.

const AREA = preload("res://content/kinds/osm_areas/area.gdshader")
const Geo = preload("res://engine/presentation/geo.gd")

# klass -> [färg, slag, höjd]
const CLS := {"grass": [Color(0.3, 0.42, 0.18), 0, 0.03], "village_green": [Color(0.3, 0.42, 0.18), 0, 0.03],
	"flowerbed": [Color(0.42, 0.3, 0.22), 5, 0.035], "garden": [Color(0.3, 0.4, 0.18), 0, 0.028],
	"park": [Color(0.28, 0.4, 0.17), 1, 0.02], "recreation_ground": [Color(0.3, 0.42, 0.18), 1, 0.02],
	"meadow": [Color(0.38, 0.42, 0.2), 1, 0.02], "grassland": [Color(0.38, 0.42, 0.2), 1, 0.02],
	"dog_park": [Color(0.36, 0.38, 0.2), 1, 0.025],
	"forest": [Color(0.14, 0.22, 0.1), 2, 0.015], "wood": [Color(0.14, 0.22, 0.1), 2, 0.015], "scrub": [Color(0.24, 0.3, 0.14), 2, 0.016],
	"wetland": [Color(0.26, 0.3, 0.18), 2, 0.016], "heath": [Color(0.32, 0.32, 0.18), 2, 0.016],
	"parking": [Color(0.28, 0.28, 0.29), 3, 0.05], "pitch": [Color(0.24, 0.44, 0.18), 4, 0.04],
	"sports_centre": [Color(0.32, 0.36, 0.3), 9, 0.025], "playground": [Color(0.62, 0.5, 0.36), 5, 0.04],
	"square": [Color(0.56, 0.55, 0.52), 6, 0.06], "pedestrian": [Color(0.56, 0.55, 0.52), 6, 0.06],
	"platform": [Color(0.62, 0.6, 0.57), 7, 0.5], "pier": [Color(0.5, 0.42, 0.34), 7, 0.4],
	"sand": [Color(0.78, 0.7, 0.54), 8, 0.03], "beach": [Color(0.8, 0.72, 0.56), 8, 0.03],
	"industrial": [Color(0.46, 0.45, 0.43), 9, 0.012], "commercial": [Color(0.42, 0.42, 0.41), 9, 0.01],
	"retail": [Color(0.4, 0.4, 0.4), 9, 0.01], "garages": [Color(0.4, 0.4, 0.4), 9, 0.01],
	"railway": [Color(0.42, 0.4, 0.36), 10, 0.014], "construction": [Color(0.48, 0.4, 0.3), 11, 0.012],
	"brownfield": [Color(0.44, 0.4, 0.32), 11, 0.012], "cemetery": [Color(0.28, 0.38, 0.17), 12, 0.022],
	"allotments": [Color(0.3, 0.38, 0.17), 13, 0.022], "farmland": [Color(0.46, 0.44, 0.26), 13, 0.018],
	"orchard": [Color(0.3, 0.4, 0.18), 1, 0.02], "plant_nursery": [Color(0.3, 0.4, 0.18), 13, 0.02],
	"marina": [Color(0.4, 0.4, 0.38), 7, 0.02], "urban": [Color(0.5, 0.48, 0.46), 15, 0.006],
	"countryside": [Color(0.4, 0.42, 0.24), 16, -0.05], "island": [Color(0.14, 0.22, 0.1), 2, 0.12]}


func node(_e: Dictionary, p: Dictionary, _style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for a in p.get("a", []):
		var cls := String(a[1])
		if not CLS.has(cls):
			continue
		var flat: Array = a[0]
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
		if pts.size() < 3:
			continue
		var spec: Array = CLS[cls]
		var c: Color = (spec[0] as Color).srgb_to_linear()
		c.a = (float(spec[1]) + 0.01) / 16.0
		var y := float(spec[2])
		# ytans axel: längsta kanten; UV i meter kring mitten, UV2 = halva längd och bredd
		var best := 0.0
		var ax := Vector2.RIGHT
		for i in pts.size():
			var e := pts[(i + 1) % pts.size()] - pts[i]
			if e.length() > best:
				best = e.length()
				ax = e.normalized()
		var ay := Vector2(-ax.y, ax.x)
		var mn := Vector2(1e9, 1e9)
		var mx := Vector2(-1e9, -1e9)
		for q in pts:
			var l := Vector2(q.dot(ax), q.dot(ay))
			mn = mn.min(l)
			mx = mx.max(l)
		var cl := (mn + mx) * 0.5
		var he := (mx - mn) * 0.5
		var tri := Geometry2D.triangulate_polygon(pts)
		for k in range(0, tri.size() - 2, 3):
			# framsidan uppåt (Godot: medurs sett framifrån), annars vänds normalen ner och ytan blir svart
			var a0 := pts[tri[k]]
			var a1 := pts[tri[k + 1]]
			var a2 := pts[tri[k + 2]]
			var cr := (a1.x - a0.x) * (a2.y - a0.y) - (a1.y - a0.y) * (a2.x - a0.x)
			var order := [k, k + 1, k + 2] if cr > 0.0 else [k, k + 2, k + 1]
			for kk in order:
				var q: Vector2 = pts[tri[kk]]
				st.set_color(c)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(q.dot(ax) - cl.x, q.dot(ay) - cl.y))
				st.set_uv2(he)
				st.add_vertex(Vector3(q.x, y, q.y))
			n += 1
	if n > 0:
		var mesh := ArrayMesh.new()
		var m := ShaderMaterial.new()
		m.shader = AREA
		Geo.commit(st, mesh, m, "areas")
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root
