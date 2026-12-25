extends RefCounted
## Stadens gator i en ruta (generatorn city.osm): varje väg blir ett band med sin bredd längs linjen (hörnen
## sammanfogade), lite ovanför marken efter klass och lager så att korsningar inte flimrar. road.gdshader ritar
## asfalten och markeringarna.

const ROAD = preload("res://content/kinds/osm_roads/road.gdshader")
const Geo = preload("res://engine/presentation/geo.gd")

# klass -> [färg, markering (0, 0.5, 1), höjd över marken]
const CLS := {
	"motorway": [Color(0.2, 0.2, 0.21), 1.0, 0.09], "motorway_link": [Color(0.21, 0.21, 0.22), 0.0, 0.085],
	"trunk": [Color(0.2, 0.2, 0.21), 1.0, 0.08], "primary": [Color(0.22, 0.22, 0.23), 1.0, 0.075],
	"secondary": [Color(0.23, 0.23, 0.24), 1.0, 0.07], "secondary_link": [Color(0.23, 0.23, 0.24), 0.0, 0.068],
	"tertiary": [Color(0.24, 0.24, 0.25), 0.5, 0.065], "tertiary_link": [Color(0.24, 0.24, 0.25), 0.0, 0.063],
	"residential": [Color(0.26, 0.26, 0.27), 0.0, 0.06], "unclassified": [Color(0.26, 0.26, 0.27), 0.0, 0.06],
	"living_street": [Color(0.3, 0.29, 0.28), 0.0, 0.058], "service": [Color(0.28, 0.28, 0.28), 0.0, 0.055],
	"pedestrian": [Color(0.42, 0.4, 0.37), 0.0, 0.052], "cycleway": [Color(0.3, 0.27, 0.26), 0.0, 0.05],
	"footway": [Color(0.44, 0.42, 0.38), 0.0, 0.045], "path": [Color(0.4, 0.36, 0.3), 0.0, 0.04], "steps": [Color(0.5, 0.48, 0.45), 0.0, 0.045],
}


func node(e: Dictionary, p: Dictionary, _style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for r in p.get("r", []):
		var flat: Array = r[0]
		var pts := PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
		if pts.size() < 2:
			continue
		var w := float(r[1]) * 0.5
		var spec: Array = CLS.get(String(r[2]), [Color(0.26, 0.26, 0.27), 0.0, 0.05])
		var col: Color = spec[0]
		col.a = float(spec[1])
		var y := float(spec[2]) + 0.012 * clampf(float(r[4]), 0.0, 3.0)
		var along := 0.0
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for i in pts.size():
			var t := Vector2.ZERO
			if i == 0:
				t = (pts[1] - pts[0]).normalized()
			elif i == pts.size() - 1:
				t = (pts[i] - pts[i - 1]).normalized()
			else:
				t = ((pts[i] - pts[i - 1]).normalized() + (pts[i + 1] - pts[i]).normalized()).normalized()
				if t.length() < 0.01:
					t = (pts[i + 1] - pts[i]).normalized()
			var nrm := Vector2(-t.y, t.x)
			# hörnen: bredda så att bandet håller sin bredd (inte mer än dubbelt)
			var k := 1.0
			if i > 0 and i < pts.size() - 1:
				var seg_n := Vector2(-(pts[i + 1] - pts[i]).normalized().y, (pts[i + 1] - pts[i]).normalized().x)
				k = clampf(1.0 / maxf(0.5, nrm.dot(seg_n)), 1.0, 2.0)
			var l := Vector3(pts[i].x + nrm.x * w * k, y, pts[i].y + nrm.y * w * k)
			var rr := Vector3(pts[i].x - nrm.x * w * k, y, pts[i].y - nrm.y * w * k)
			if i > 0:
				along += pts[i].distance_to(pts[i - 1])
				var a0 := along - pts[i].distance_to(pts[i - 1])
				var q := [prev_l, prev_r, rr, l]
				var uv := [Vector2(-1, a0), Vector2(1, a0), Vector2(1, along), Vector2(-1, along)]
				for kk in [0, 1, 2, 0, 2, 3]:
					st.set_color(col)
					st.set_normal(Vector3.UP)
					st.set_uv(uv[kk])
					st.add_vertex(q[kk])
				n += 1
			prev_l = l
			prev_r = rr
	if n > 0:
		var mesh := ArrayMesh.new()
		var m := ShaderMaterial.new()
		m.shader = ROAD
		Geo.commit(st, mesh, m, "roads")
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root
