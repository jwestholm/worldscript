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
	var quay := Geo.begin()
	var nq := 0
	var qm: Array = p.get("quay", [])
	for ai in (p.get("areas", []) as Array).size():
		var flat: Array = p["areas"][ai]
		var pts := PackedVector2Array()
		for i in range(0, (flat as Array).size() - 1, 2):
			pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
		if pts.size() < 3:
			continue
		if ai < qm.size() and not (qm[ai] as Array).is_empty():
			nq += _quay(quay, pts, qm[ai], y)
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
			if i > 0 and bool(p.get("quay_rivers", false)) and w >= 2.5:
				# kaj på båda sidor av bandet (vänster kant pl→l utåt +nr, höger kant pr→r utåt -nr)
				nq += _quay(quay, PackedVector2Array([Vector2(pl.x, pl.z), Vector2(l.x, l.z), Vector2(r.x, r.z), Vector2(pr.x, pr.z)]), [1, 0, 1, 0], y)
			if i > 0:
				for v in [[pl, 0.5], [pr, 0.5], [r, 0.5], [pl, 0.5], [r, 0.5], [l, 0.5]]:
					st.set_color(Color(1, 1, 1, float(v[1])))
					st.set_normal(Vector3.UP)
					st.add_vertex(v[0])
				n += 1
			pl = l
			pr = r
	if nq > 0:
		var qmesh := ArrayMesh.new()
		Geo.commit(quay, qmesh, _style.vc_mat("quay", 0.85), "quay")
		var qmi := MeshInstance3D.new()
		qmi.mesh = qmesh
		root.add_child(qmi)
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


## Stenkaj längs strandkanterna (mask: 1 = strand): ett krön 0,8 m brett på land, 0,35 m över marken, och en
## mörk, fuktig mur ner i vattnet. Hörnen gerade så att krönet blir sammanhängande.
static func _quay(st: SurfaceTool, pts: PackedVector2Array, mask: Array, y: float) -> int:
	var n := pts.size()
	var ar := 0.0
	for i in n:
		ar += pts[i].cross(pts[(i + 1) % n])
	var sg := 1.0 if ar > 0.0 else -1.0
	var top := 0.35
	var w := 0.8
	var stone := Color(0.42, 0.41, 0.39)
	var wet := Color(0.16, 0.16, 0.15)
	var cnt := 0
	for i in n:
		if i >= mask.size() or int(mask[i]) == 0:
			continue
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var L := a.distance_to(b)
		if L < 0.2:
			continue
		var d := (b - a) / L
		var out := Vector2(d.y, -d.x) * sg
		var a2 := a + out * w
		var b2 := b + out * w
		var A := Vector3(a.x, top, a.y)
		var B := Vector3(b.x, top, b.y)
		var A2 := Vector3(a2.x, top, a2.y)
		var B2 := Vector3(b2.x, top, b2.y)
		Geo.tri(st, A, B2, B, Vector3.UP, stone)
		Geo.tri(st, A, A2, B2, Vector3.UP, stone)
		var nw := Vector3(-out.x, 0, -out.y)
		var Aw := Vector3(a.x, y - 0.6, a.y)
		var Bw := Vector3(b.x, y - 0.6, b.y)
		Geo.tri(st, A, B, Bw, nw, wet)
		Geo.tri(st, A, Bw, Aw, nw, wet)
		cnt += 1
	return cnt

