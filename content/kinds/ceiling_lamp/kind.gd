extends RefCounted
## Taklampa: takros och en pendel ("Pendant", vridpunkt i taket) med sladd eller kedja och en skärm.
## Varianter: 0 emaljskärm, 1 glasklot, 2 naken glödlampa, 3 nedfallen (skärmen ligger på golvet, sladden hänger).
## data.ceiling_h: rumshöjden (sätts av interior.furnish för place "ceiling").

const Geo = preload("res://engine/presentation/geo.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var h: float = p.get("ceiling_h", 3.0)
	var rs := Geo.stream(hash(e["id"]))
	var drop: float = clampf(h - 2.35, 0.35, 1.4) * rs.rng(0.7, 1.0)
	var root: Node3D = HauntNode.new()
	var fixed := Geo.begin()
	Geo.cylinder(fixed, Vector3(0, h - 0.04, 0), Vector3(0, h, 0), 0.07, 10, Color(0.8, 0.79, 0.74), true)
	var pend := Node3D.new()
	pend.name = "Pendant"
	pend.position = Vector3(0, h - 0.04, 0)
	root.add_child(pend)
	var ps := Geo.begin()
	var shade := Color(0.85, 0.86, 0.8).darkened(rs.rng(0.0, 0.25)) if rs.f() < 0.7 else Color(0.38, 0.45, 0.38)
	var lamp_y := -drop
	if v == 3:
		drop = rs.rng(0.6, 1.2)
		Geo.cylinder(ps, Vector3.ZERO, Vector3(0, -drop, 0), 0.004, 4, Color(0.1, 0.1, 0.1), false)
		# skärmen på golvet
		var fl := Basis(Vector3.RIGHT, PI * 0.55) * Basis(Vector3.UP, rs.rng(0, TAU))
		_shade(fixed, Vector3(rs.rng(-0.3, 0.3), 0.12, rs.rng(-0.3, 0.3)), shade, fl)
	else:
		Geo.cylinder(ps, Vector3.ZERO, Vector3(0, lamp_y + 0.1, 0), 0.005, 4, Color(0.12, 0.12, 0.11), false)
		Geo.cylinder(ps, Vector3(0, lamp_y + 0.12, 0), Vector3(0, lamp_y + 0.04, 0), 0.02, 8, Color(0.55, 0.5, 0.4), false)
		match v:
			0:
				_shade(ps, Vector3(0, lamp_y, 0), shade, Basis())
			1:
				for k in 6:
					var a := float(k) / 6.0 * TAU
					Geo.box(ps, Vector3(cos(a) * 0.11, lamp_y - 0.1, sin(a) * 0.11), Vector3(0.05, 0.12, 0.01), Color(0.78, 0.76, 0.66), Basis(Vector3.UP, -a + PI * 0.5))
				Geo.cylinder(ps, Vector3(0, lamp_y - 0.22, 0), Vector3(0, lamp_y - 0.21, 0), 0.08, 8, Color(0.7, 0.68, 0.6), true)
			_:
				Geo.cylinder(ps, Vector3(0, lamp_y + 0.04, 0), Vector3(0, lamp_y - 0.04, 0), 0.03, 8, Color(0.55, 0.5, 0.42), true)
	var mesh := ArrayMesh.new()
	Geo.commit(ps, mesh, style.vc_mat("prop", 0.6))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	pend.add_child(mi)
	var mesh2 := ArrayMesh.new()
	Geo.commit(fixed, mesh2, style.vc_mat("prop", 0.6))
	var mi2 := MeshInstance3D.new()
	mi2.mesh = mesh2
	root.add_child(mi2)
	return root


## Emaljskärm som en låg kon, öppning nedåt.
static func _shade(st: SurfaceTool, at: Vector3, col: Color, b: Basis) -> void:
	var n := 12
	for k in n:
		var a0 := float(k) / n * TAU
		var a1 := float(k + 1) / n * TAU
		var t0 := b * Vector3(cos(a0) * 0.04, 0.0, sin(a0) * 0.04) + at
		var t1 := b * Vector3(cos(a1) * 0.04, 0.0, sin(a1) * 0.04) + at
		var b0 := b * Vector3(cos(a0) * 0.2, -0.13, sin(a0) * 0.2) + at
		var b1 := b * Vector3(cos(a1) * 0.2, -0.13, sin(a1) * 0.2) + at
		var axis_pt := b * Vector3(0, -0.06, 0) + at
		var far_pt := b * Vector3(cos((a0 + a1) * 0.5) * 2.0, 0.6, sin((a0 + a1) * 0.5) * 2.0) + at
		Geo.face4(st, t0, t1, b1, b0, axis_pt, col)
		Geo.face4(st, t0, t1, b1, b0, far_pt, col.darkened(0.45))
