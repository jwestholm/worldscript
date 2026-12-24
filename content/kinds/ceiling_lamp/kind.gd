extends RefCounted
## Taklampa: takros och en pendel ("Pendant", vridpunkt i taket) med sladd eller kedja och en skärm.
## Varianter: 0 emaljskärm, 1 glasklot, 2 naken glödlampa, 3 nedfallen (skärmen ligger på golvet, sladden hänger).
## data.ceiling_h: rumshöjden (sätts av interior.furnish för place "ceiling").

const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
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
	# emaljskärmen i egna ytor med slitagematerial: utsidan i skärmens färg, insidan vit, mörk kant
	var sh_out := Geo.begin()
	var sh_in := Geo.begin()
	var cond := clampf(float(p.get("condition", 0.85)), 0.0, 1.0)
	var lamp_y := -drop
	if v == 3:
		drop = rs.rng(0.6, 1.2)
		Geo.cylinder(ps, Vector3.ZERO, Vector3(0, -drop, 0), 0.004, 4, Color(0.1, 0.1, 0.1), false)
		# skärmen på golvet
		var fl := Basis(Vector3.RIGHT, PI * 0.55) * Basis(Vector3.UP, rs.rng(0, TAU))
		_shade(null, Vector3(rs.rng(-0.3, 0.3), 0.12, rs.rng(-0.3, 0.3)), shade, fl, sh_out, sh_in)
	else:
		Geo.cylinder(ps, Vector3.ZERO, Vector3(0, lamp_y + 0.1, 0), 0.005, 4, Color(0.12, 0.12, 0.11), false)
		Geo.cylinder(ps, Vector3(0, lamp_y + 0.12, 0), Vector3(0, lamp_y + 0.005, 0), 0.02, 8, Color(0.55, 0.5, 0.4), false)
		match v:
			0:
				_shade(ps, Vector3(0, lamp_y, 0), shade, Basis(), sh_out, sh_in)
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
	if v == 0 or v == 3:
		var sm := ArrayMesh.new()
		Geo.commit(sh_out, sm, Wear.material(style, "enamel", [shade.r, shade.g, shade.b], cond), "shade_out")
		Geo.commit(sh_in, sm, Wear.material(style, "enamel", [0.9, 0.89, 0.84], cond), "shade_in")
		var smi := MeshInstance3D.new()
		smi.mesh = sm
		smi.set_instance_shader_parameter("seed", float(absi(hash(String(e["id"]))) % 1000) * 0.37)
		if v == 3:
			root.add_child(smi)
		else:
			pend.add_child(smi)
	var mesh2 := ArrayMesh.new()
	Geo.commit(fixed, mesh2, style.vc_mat("prop", 0.6))
	var mi2 := MeshInstance3D.new()
	mi2.mesh = mesh2
	root.add_child(mi2)
	return root


## Emaljskärm (klockform, öppning nedåt) med vulstad kant och en glödlampa inuti. Utsidan i out, insidan i inn,
## lamphållare och lampa i st (kan vara null när skärmen ligger på golvet).
const PROFILE := [[0.034, 0.0], [0.055, -0.025], [0.1, -0.065], [0.155, -0.1], [0.19, -0.125], [0.205, -0.138]]


static func _shade(st: SurfaceTool, at: Vector3, col: Color, b: Basis, out: SurfaceTool, inn: SurfaceTool) -> void:
	var n := 20
	var white := Color.WHITE
	for k in n:
		var a0 := float(k) / n * TAU
		var a1 := float(k + 1) / n * TAU
		var am := (a0 + a1) * 0.5
		for j in PROFILE.size() - 1:
			var p0: Array = PROFILE[j]
			var p1: Array = PROFILE[j + 1]
			var t0 := b * Vector3(cos(a0) * p0[0], p0[1], sin(a0) * p0[0]) + at
			var t1 := b * Vector3(cos(a1) * p0[0], p0[1], sin(a1) * p0[0]) + at
			var b0 := b * Vector3(cos(a0) * p1[0], p1[1], sin(a0) * p1[0]) + at
			var b1 := b * Vector3(cos(a1) * p1[0], p1[1], sin(a1) * p1[0]) + at
			var r_out := b * Vector3(cos(am) * 3.0, 1.2, sin(am) * 3.0) + at
			var r_in := b * Vector3(0, -0.4, 0) + at
			# face4 vänder ytan bort från punkten: utsidan bort från axeln, insidan bort från utsidan
			Geo.face4(out, t0, t1, b1, b0, r_in, white)
			Geo.face4(inn, t0, t1, b1, b0, r_out, white)
	# den rullade kanten: ett tunt rör runt öppningen
	var last: Array = PROFILE[PROFILE.size() - 1]
	var ring: Array = []
	for k in n + 1:
		var a := float(k) / n * TAU
		ring.append(b * Vector3(cos(a) * float(last[0]), float(last[1]), sin(a) * float(last[0])) + at)
	var rc: Array = []
	for k in ring.size():
		rc.append([white, white, white, white, white])
	var radii: Array = []
	radii.resize(ring.size())
	radii.fill(0.005)
	Geo.tube(out, ring, radii, 5, rc, 0.0)
	if st != null:
		# lampa: frostad glödlampa i hållaren
		Geo.cylinder(st, b * Vector3(0, -0.005, 0) + at, b * Vector3(0, -0.04, 0) + at, 0.018, 8, Color(0.3, 0.28, 0.24), true)
		Geo.cylinder(st, b * Vector3(0, -0.04, 0) + at, b * Vector3(0, -0.1, 0) + at, 0.03, 8, Color(0.92, 0.9, 0.82), true)
