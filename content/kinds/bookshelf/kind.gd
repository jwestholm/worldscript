extends RefCounted
## Bokhylla mot väggen (lokalt -z = väggen) med böcker, pärmar och några lösa böcker ("Book0..") längst fram
## som kan falla ut. Varianter: 0 full, 1 halvtom och lutande böcker, 2 nästan tom med en omkullvält hylla.

const Geo = preload("res://engine/presentation/geo.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")

const SPINES := [Color(0.42, 0.12, 0.1), Color(0.15, 0.22, 0.32), Color(0.2, 0.3, 0.18), Color(0.55, 0.45, 0.3),
	Color(0.6, 0.58, 0.5), Color(0.3, 0.2, 0.15), Color(0.12, 0.12, 0.12), Color(0.5, 0.35, 0.15)]


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var rs := Geo.stream(hash(e["id"]))
	var root: Node3D = HauntNode.new()
	var st := Geo.begin()
	var wood := Color(0.42, 0.3, 0.2).darkened(rs.rng(0.0, 0.3))
	var w := 0.45
	var d := 0.16
	var hgt := 1.85
	var z0 := -0.2 + d
	# sidor, rygg, hyllplan
	for sx in [-1.0, 1.0]:
		Geo.box(st, Vector3(sx * w, hgt * 0.5, z0), Vector3(0.015, hgt * 0.5, d), wood)
	Geo.box(st, Vector3(0, hgt * 0.5, z0 - d + 0.006), Vector3(w, hgt * 0.5, 0.006), wood.darkened(0.25))
	var shelves := [0.06, 0.5, 0.94, 1.38, 1.83]
	for k in shelves.size():
		var sy: float = shelves[k]
		var b := Basis()
		if v == 2 and k == 2:
			b = Basis(Vector3.FORWARD, 0.22)
		Geo.box(st, Vector3(0, sy, z0), Vector3(w - 0.015, 0.012, d - 0.005), wood, b)
	var loose: Array = []
	for k in 4:
		var y0: float = float(shelves[k]) + 0.012
		var x := -w + 0.03
		var fill: float = [0.95, 0.55, 0.15][v]
		while x < w - 0.05:
			var bw := rs.rng(0.018, 0.045)
			var bh := rs.rng(0.2, 0.34)
			var bd := rs.rng(0.12, 0.2)
			if rs.f() > fill:
				x += rs.rng(0.05, 0.2)
				continue
			var col: Color = SPINES[int(rs.f() * SPINES.size())].darkened(rs.rng(0.0, 0.3))
			var lean := 0.0
			if v >= 1 and rs.f() < 0.25:
				lean = rs.rng(0.2, 0.5)
			if rs.f() < 0.05 and loose.size() < 3:
				loose.append([Vector3(x + bw, y0 + bh * 0.5, z0 + d - bd * 0.5), Vector3(bw, bh * 0.5, bd * 0.5), col])
			else:
				Geo.box(st, Vector3(x + bw, y0 + bh * 0.5 * cos(lean), z0 + d - bd * 0.5 - 0.01), Vector3(bw, bh * 0.5, bd * 0.5), col, Basis(Vector3.FORWARD, lean))
			x += bw * 2.0 + 0.002 + (bh * sin(lean))
	# några böcker på golvet framför hyllan
	for k2 in int([0, 2, 5][v]):
		Geo.box(st, Vector3(rs.rng(-0.5, 0.5), 0.02 + 0.03 * (k2 % 2), z0 + rs.rng(0.25, 0.7)), Vector3(0.11, 0.018, 0.15), SPINES[int(rs.f() * SPINES.size())], Basis(Vector3.UP, rs.rng(0, TAU)))
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("prop", 0.8))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	if loose.size() < 2 and v < 2:
		loose.append([Vector3(rs.rng(-0.3, 0.3), 1.38 + 0.012 + 0.14, z0 + d - 0.08), Vector3(0.03, 0.14, 0.08), SPINES[0]])
	for li in loose.size():
		var bs := Geo.begin()
		Geo.box(bs, Vector3.ZERO, loose[li][1], loose[li][2])
		var bm := ArrayMesh.new()
		Geo.commit(bs, bm, style.vc_mat("prop", 0.8))
		var bn := MeshInstance3D.new()
		bn.name = "Book%d" % li
		bn.mesh = bm
		bn.position = loose[li][0]
		root.add_child(bn)
	return root
