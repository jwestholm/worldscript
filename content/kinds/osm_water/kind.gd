extends RefCounted
## Stadens vatten i en ruta (generatorn city.osm): vattenytor (polygoner, en stor sjö klipps vid världens kant) och
## vattendrag som band med sin bredd. Vattnet ligger lite under marknivån i mitten (strandkanten syns) och speglar.

const WATER = preload("res://content/kinds/osm_water/water.gdshader")
const Geo = preload("res://engine/presentation/geo.gd")


func node(_e: Dictionary, p: Dictionary, _style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	var y := 0.06
	for flat in p.get("areas", []):
		var pts := PackedVector2Array()
		for i in range(0, (flat as Array).size() - 1, 2):
			pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
		if pts.size() < 3:
			continue
		var tri := Geometry2D.triangulate_polygon(pts)
		for k in range(0, tri.size() - 2, 3):
			var a0 := pts[tri[k]]
			var a1 := pts[tri[k + 1]]
			var a2 := pts[tri[k + 2]]
			var cr := (a1.x - a0.x) * (a2.y - a0.y) - (a1.y - a0.y) * (a2.x - a0.x)
			var order := [k, k + 1, k + 2] if cr > 0.0 else [k, k + 2, k + 1]
			for kk in order:
				var q: Vector2 = pts[tri[kk]]
				st.set_color(Color(1, 1, 1, 0.0))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(q.x, y, q.y))
			n += 1
	for rv in p.get("rivers", []):
		var flat: Array = rv[0]
		var w := float(rv[1]) * 0.5
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
		if pts.size() < 2:
			continue
		var pl := Vector3.ZERO
		var pr := Vector3.ZERO
		for i in pts.size():
			var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var nr := Vector2(-t.y, t.x)
			var l := Vector3(pts[i].x + nr.x * w, y + 0.005, pts[i].y + nr.y * w)
			var r := Vector3(pts[i].x - nr.x * w, y + 0.005, pts[i].y - nr.y * w)
			if i > 0:
				for v in [[pl, 0.5], [pr, 0.5], [r, 0.5], [pl, 0.5], [r, 0.5], [l, 0.5]]:
					st.set_color(Color(1, 1, 1, float(v[1])))
					st.set_normal(Vector3.UP)
					st.add_vertex(v[0])
				n += 1
			pl = l
			pr = r
	if n > 0:
		var mesh := ArrayMesh.new()
		var m := ShaderMaterial.new()
		m.shader = WATER
		Geo.commit(st, mesh, m, "water")
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root
