extends RefCounted
## Stadens ytor i en ruta (generatorn city.osm): varje yta trianguleras och läggs platt strax över marken i sin färg
## (gräs, skog, vatten, plan).

const Geo = preload("res://engine/presentation/geo.gd")

const COL := {"grass": Color(0.24, 0.32, 0.16), "park": Color(0.22, 0.31, 0.15), "meadow": Color(0.3, 0.34, 0.18),
	"recreation_ground": Color(0.24, 0.33, 0.16), "village_green": Color(0.24, 0.33, 0.16), "forest": Color(0.12, 0.2, 0.1),
	"wood": Color(0.12, 0.2, 0.1), "scrub": Color(0.2, 0.25, 0.13), "water": Color(0.08, 0.12, 0.16), "pitch": Color(0.2, 0.36, 0.16),
	"playground": Color(0.42, 0.36, 0.28), "cemetery": Color(0.2, 0.28, 0.15)}


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var st := Geo.begin()
	var n := 0
	for a in p.get("a", []):
		var flat: Array = a[0]
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
		if pts.size() < 3:
			continue
		var c: Color = COL.get(String(a[1]), Color(0.24, 0.32, 0.16))
		var y := 0.02 if String(a[1]) != "water" else 0.03
		var tri := Geometry2D.triangulate_polygon(pts)
		for k in range(0, tri.size() - 2, 3):
			Geo.tri(st, Vector3(pts[tri[k]].x, y, pts[tri[k]].y), Vector3(pts[tri[k + 1]].x, y, pts[tri[k + 1]].y),
				Vector3(pts[tri[k + 2]].x, y, pts[tri[k + 2]].y), Vector3.UP, c)
			n += 1
	if n > 0:
		var mesh := ArrayMesh.new()
		Geo.commit(st, mesh, style.vc_mat("osm_area", 0.95), "areas")
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root
