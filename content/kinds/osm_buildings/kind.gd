extends RefCounted
## Stadens hus i en ruta (generatorn city.osm): varje grundplan blir väggar (fönsterrader i facade.gdshader) och ett
## platt tak; låga hus (radhus och villor) får sadeltak av betongpannor längs sin längsta sida. Färgen efter hustyp
## och ett frö. Lokalt: grundplanen i meter kring entitetens punkt.

const FACADE = preload("res://content/kinds/osm_buildings/facade.gdshader")
const Geo = preload("res://engine/presentation/geo.gd")

const PAL_CITY := [Color(0.82, 0.74, 0.6), Color(0.78, 0.64, 0.5), Color(0.86, 0.82, 0.72), Color(0.7, 0.48, 0.36), Color(0.62, 0.62, 0.6), Color(0.84, 0.78, 0.62)]
const PAL_LOW := [Color(0.62, 0.32, 0.24), Color(0.82, 0.8, 0.74), Color(0.5, 0.42, 0.32), Color(0.74, 0.7, 0.6), Color(0.56, 0.24, 0.18)]
const PAL_IND := [Color(0.62, 0.64, 0.66), Color(0.55, 0.58, 0.6), Color(0.7, 0.68, 0.62)]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roofs := Geo.begin()
	var n_w := 0
	for b in p.get("b", []):
		var flat: Array = b[0]
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
		if pts.size() < 3:
			continue
		# medurs/moturs: väggarna ska vända utåt
		if _signed_area(pts) < 0.0:
			pts.reverse()
		var h := float(b[1])
		var typ := String(b[2])
		var lv := maxi(1, int(b[3]))
		var sd := int(b[4])
		var low := int(b[5]) == 1 or typ in ["house", "detached", "terrace", "semidetached_house", "garage", "garages", "shed"]
		var pal: Array = PAL_LOW if low else (PAL_IND if typ in ["industrial", "warehouse", "retail", "commercial", "garages", "roof"] else PAL_CITY)
		var col: Color = pal[sd % pal.size()]
		var eave := h if not low else h - 0.0
		var fh := eave / float(lv)
		var u := 0.0
		for i in pts.size():
			var a := pts[i]
			var c := pts[(i + 1) % pts.size()]
			var L := a.distance_to(c)
			if L < 0.05:
				continue
			var d := (c - a) / L
			var nrm := Vector3(d.y, 0, -d.x) # utåt för moturs ordning i x/z
			var q := [Vector3(a.x, 0, a.y), Vector3(c.x, 0, c.y), Vector3(c.x, eave, c.y), Vector3(a.x, eave, a.y)]
			var uvs := [Vector2(u, 0), Vector2(u + L, 0), Vector2(u + L, eave), Vector2(u, eave)]
			for k in [0, 1, 2, 0, 2, 3]:
				walls.set_color(col)
				walls.set_normal(nrm)
				walls.set_uv(uvs[k])
				walls.set_uv2(Vector2(float(sd), fh))
				walls.add_vertex(q[k])
			u += L
			n_w += 1
		if low and pts.size() >= 4:
			_gable(roofs, pts, eave, sd)
		else:
			var tri := Geometry2D.triangulate_polygon(pts)
			var rc := Color(0.2, 0.2, 0.21).lerp(Color(0.32, 0.3, 0.28), float(sd % 7) / 7.0)
			for k in range(0, tri.size() - 2, 3):
				Geo.tri(roofs, Vector3(pts[tri[k]].x, eave, pts[tri[k]].y), Vector3(pts[tri[k + 1]].x, eave, pts[tri[k + 1]].y),
					Vector3(pts[tri[k + 2]].x, eave, pts[tri[k + 2]].y), Vector3.UP, rc)
	var mesh := ArrayMesh.new()
	if n_w > 0:
		var fm := ShaderMaterial.new()
		fm.shader = FACADE
		Geo.commit(walls, mesh, fm, "walls")
	Geo.commit(roofs, mesh, style.vc_mat("osm_roof", 0.85), "roofs")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	return root


## Sadeltak över grundplanens omslutande rektangel längs den längsta sidan (radhuslängor, villor): två takfall,
## gavlar, takfot som sticker ut lite. Betongpannor i rött, brunt eller svart.
static func _gable(st: SurfaceTool, pts: PackedVector2Array, eave: float, sd: int) -> void:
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
	var o := 0.35
	mn -= Vector2(o, o)
	mx += Vector2(o, o)
	var w := mx.y - mn.y
	var rise := clampf(w * 0.28, 0.8, 3.2)
	var cols := [Color(0.42, 0.16, 0.12), Color(0.18, 0.17, 0.17), Color(0.35, 0.24, 0.18)]
	var rc: Color = cols[sd % cols.size()]
	var midy := (mn.y + mx.y) * 0.5
	var P := func(lx: float, ly: float, y: float) -> Vector3:
		var v := ax * lx + ay * ly
		return Vector3(v.x, y, v.y)
	var e0: Vector3 = P.call(mn.x, mn.y, eave - 0.1)
	var e1: Vector3 = P.call(mx.x, mn.y, eave - 0.1)
	var r0: Vector3 = P.call(mn.x, midy, eave + rise)
	var r1: Vector3 = P.call(mx.x, midy, eave + rise)
	var f0: Vector3 = P.call(mn.x, mx.y, eave - 0.1)
	var f1: Vector3 = P.call(mx.x, mx.y, eave - 0.1)
	var n1 := (e1 - e0).cross(r0 - e0).normalized()
	if n1.y < 0.0:
		n1 = -n1
	Geo.tri(st, e0, e1, r1, n1, rc)
	Geo.tri(st, e0, r1, r0, n1, rc)
	var n2 := (f0 - f1).cross(r1 - f1).normalized()
	if n2.y < 0.0:
		n2 = -n2
	Geo.tri(st, f1, f0, r0, n2, rc.darkened(0.12))
	Geo.tri(st, f1, r0, r1, n2, rc.darkened(0.12))
	# gavlarna (trekanter i väggfärg-grått)
	var gc := Color(0.55, 0.5, 0.45)
	var g0: Vector3 = P.call(mn.x, mn.y, eave)
	var g1: Vector3 = P.call(mn.x, mx.y, eave)
	Geo.tri(st, g0, g1, r0, -Vector3(ax.x, 0, ax.y), gc)
	var g2: Vector3 = P.call(mx.x, mn.y, eave)
	var g3: Vector3 = P.call(mx.x, mx.y, eave)
	Geo.tri(st, g2, g3, r1, Vector3(ax.x, 0, ax.y), gc)


static func _signed_area(pts: PackedVector2Array) -> float:
	var s := 0.0
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5
