extends RefCounted
## Murens mesh: bitar om ~1.5 m som följer marken, plåtkrön. Världskoordinater (noden står i origo).

const Geo = preload("res://engine/presentation/geo.gd")


func node(e: Dictionary, p: Dictionary, style: Object, ctx: Object) -> Node3D:
	var root := Node3D.new()
	var h: float = p["height_m"]
	var t: float = p["thickness_m"]
	var st := Geo.begin()
	var cap := Geo.begin()
	var origin := Vector3(e["x"], e["y"], e["z"])
	for sg in p["segments"]:
		var a := Vector2(sg[0], sg[1])
		var b := Vector2(sg[2], sg[3])
		var len := a.distance_to(b)
		var dir := (b - a) / maxf(len, 0.001)
		var nrm := Vector2(-dir.y, dir.x) * t * 0.5
		var n := maxi(1, int(ceilf(len / 1.5)))
		for i in n:
			var p0 := a.lerp(b, float(i) / n)
			var p1 := a.lerp(b, float(i + 1) / n)
			var g0: float = ctx.height(p0.x, p0.y)
			var g1: float = ctx.height(p1.x, p1.y)
			var top0 := g0 + h
			var top1 := g1 + h
			var bot0 := g0 - 0.4
			var bot1 := g1 - 0.4
			for side in [1.0, -1.0]:
				var o: Vector2 = nrm * side
				var c0 := Vector3(p0.x + o.x, bot0, p0.y + o.y) - origin
				var c1 := Vector3(p1.x + o.x, bot1, p1.y + o.y) - origin
				var c2 := Vector3(p1.x + o.x, top1, p1.y + o.y) - origin
				var c3 := Vector3(p0.x + o.x, top0, p0.y + o.y) - origin
				var inside := Vector3((p0.x + p1.x) * 0.5, (g0 + g1) * 0.5 + h * 0.5, (p0.y + p1.y) * 0.5) - origin
				_face(st, c0, c1, c2, c3, inside, [g0, g1, g1, g0])
			# krön
			var w := nrm * 1.35
			var k0 := Vector3(p0.x, top0, p0.y) - origin
			var k1 := Vector3(p1.x, top1, p1.y) - origin
			var cw := Vector3(w.x, 0, w.y)
			Geo.face4(cap, k0 + cw + Vector3(0, 0.02, 0), k1 + cw + Vector3(0, 0.02, 0), k1 - cw + Vector3(0, 0.02, 0), k0 - cw + Vector3(0, 0.02, 0), k0 - Vector3(0, 1, 0), Color(0.24, 0.24, 0.23))
			for side2 in [1.0, -1.0]:
				var e0: Vector3 = k0 + cw * side2
				var e1: Vector3 = k1 + cw * side2
				Geo.face4(cap, e0 + Vector3(0, 0.02, 0), e1 + Vector3(0, 0.02, 0), e1 - Vector3(0, 0.09, 0), e0 - Vector3(0, 0.09, 0), k0 - cw * side2 * 2.0, Color(0.2, 0.2, 0.19))
		# ändar (vid grindar och slut)
		for end in [[a, -dir], [b, dir]]:
			var ep: Vector2 = end[0]
			var g2: float = ctx.height(ep.x, ep.y)
			var ed: Vector2 = end[1]
			var q0 := Vector3(ep.x + nrm.x, g2 - 0.4, ep.y + nrm.y) - origin
			var q1 := Vector3(ep.x - nrm.x, g2 - 0.4, ep.y - nrm.y) - origin
			var q2 := Vector3(ep.x - nrm.x, g2 + h, ep.y - nrm.y) - origin
			var q3 := Vector3(ep.x + nrm.x, g2 + h, ep.y + nrm.y) - origin
			_face(st, q0, q1, q2, q3, Vector3(ep.x - ed.x, g2 + h * 0.5, ep.y - ed.y) - origin, [g2, g2, g2, g2])
	var mesh := ArrayMesh.new()
	var pc: Array = p["plaster"]
	var mat: ShaderMaterial = style.cached("perimeter_wall:%.2f:%.1f" % [float(p["decay"]), h], func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = preload("res://content/kinds/perimeter_wall/wall.gdshader")
		m.set_shader_parameter("plaster", Color(pc[0], pc[1], pc[2]))
		m.set_shader_parameter("decay", p["decay"])
		m.set_shader_parameter("top_y", h)
		return m)
	Geo.commit(st, mesh, mat)
	Geo.commit(cap, mesh, style.vc_mat("wall_cap", 0.6))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	return root


## Fyrhörning med markhöjden i UV.x (för smuts nedtill).
static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, ground: Array) -> void:
	var n := (b - a).cross(d - a).normalized()
	if n.dot((a + b + c + d) * 0.25 - inside) < 0.0:
		n = -n
	var pts := [a, b, c, d]
	var order := [0, 1, 2, 0, 2, 3] if (b - a).cross(c - a).dot(n) < 0.0 else [0, 2, 1, 0, 3, 2]
	for i in order:
		st.set_normal(n)
		st.set_uv(Vector2(float(ground[i]), 0.0))
		st.add_vertex(pts[i])
