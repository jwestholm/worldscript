extends RefCounted
## Gravar: sten, smideskors, träkors, familjegrav med ram, gammal lutande sten. Lokalt: framsidan mot +Z, y = mark.
## Stenen sjunker 0.15 m ner i marken (ingen glipa i sluttningar). Ingen text: raderna är ingraverade spår.

const Geo = preload("res://engine/presentation/geo.gd")
const GRANITE := [Color(0.42, 0.42, 0.41), Color(0.2, 0.2, 0.21), Color(0.52, 0.47, 0.42)]
const IRON := Color(0.05, 0.05, 0.05)
const GILT := Color(0.62, 0.5, 0.24)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 4)
	var h := absi(hash(String(e.get("id", ""))))
	var rs := Geo.stream(h)
	var st := Geo.begin()
	var dk := float(style.get("dark")) if style != null and style.get("dark") != null else 0.0
	match v:
		0:
			var g: Color = GRANITE[h % 3]
			var hh := rs.rng(0.7, 0.95)
			var hw := rs.rng(0.25, 0.34)
			Geo.box(st, Vector3(0, 0.04, 0), Vector3(hw + 0.07, 0.19, 0.16), g.darkened(0.1))
			Geo.loft(st, [[-0.07, hw, 0.1, 0.1 + hh, 0.12], [0.07, hw, 0.1, 0.1 + hh, 0.12]], g, 4)
			_lines(st, Vector3(0, 0.1 + hh * 0.72, 0.071), hw, 3 + h % 2, GILT if h % 2 == 0 else g.darkened(0.6))
		1:
			Geo.box(st, Vector3(0, 0.05, 0), Vector3(0.22, 0.2, 0.18), Color(0.45, 0.45, 0.43))
			var hgt := 1.05
			Geo.box(st, Vector3(0, 0.25 + hgt * 0.5, 0), Vector3(0.025, hgt * 0.5, 0.02), IRON)
			Geo.box(st, Vector3(0, 0.25 + hgt * 0.72, 0), Vector3(0.3, 0.022, 0.02), IRON)
			# klöverbladsändar och en ring runt korsningen
			for q: Vector3 in [Vector3(0, 0.25 + hgt, 0), Vector3(-0.3, 0.25 + hgt * 0.72, 0), Vector3(0.3, 0.25 + hgt * 0.72, 0)]:
				for k in 3:
					var a := float(k) * TAU / 3.0 + PI * 0.5
					Geo.box(st, q + Vector3(cos(a), sin(a), 0) * 0.035, Vector3(0.025, 0.025, 0.018), IRON, Basis(Vector3.BACK, a))
			var cc := Vector3(0, 0.25 + hgt * 0.72, 0)
			for k in 16:
				var a2 := float(k) * TAU / 16.0
				Geo.box(st, cc + Vector3(cos(a2), sin(a2), 0) * 0.16, Vector3(0.034, 0.008, 0.012), IRON, Basis(Vector3.BACK, a2 + PI * 0.5))
			Geo.box(st, cc + Vector3(0, 0, 0.03), Vector3(0.07, 0.05, 0.006), Color(0.75, 0.72, 0.62))
		2:
			var wc := Color(0.86, 0.85, 0.8).darkened(rs.rng(0.0, 0.25))
			Geo.box(st, Vector3(0, 0.45, 0), Vector3(0.04, 0.6, 0.035), wc)
			Geo.box(st, Vector3(0, 0.82, 0), Vector3(0.27, 0.035, 0.03), wc)
			# ett litet sadeltak över korsningen, som på gamla norrländska träkors
			Geo.box(st, Vector3(-0.05, 1.08, 0), Vector3(0.09, 0.012, 0.07), wc.darkened(0.2), Basis(Vector3.BACK, 0.6))
			Geo.box(st, Vector3(0.05, 1.08, 0), Vector3(0.09, 0.012, 0.07), wc.darkened(0.2), Basis(Vector3.BACK, -0.6))
			Geo.box(st, Vector3(0, 0.82, 0.032), Vector3(0.1, 0.03, 0.004), Color(0.12, 0.12, 0.12))
		3:
			var g3: Color = GRANITE[(h + 1) % 3]
			var hw3 := rs.rng(0.5, 0.7)
			Geo.loft(st, [[-0.1, hw3, -0.15, 0.62, 0.05], [0.1, hw3, -0.15, 0.62, 0.05]], g3, 3)
			_lines(st, Vector3(0, 0.48, 0.101), hw3 * 0.7, 2, GILT)
			# ramen runt graven och grus
			var fw := hw3 + 0.15
			var fd := 1.9
			for sx: float in [-fw, fw]:
				Geo.box(st, Vector3(sx, 0.02, fd * 0.5 - 0.1), Vector3(0.06, 0.1, fd * 0.5), g3.darkened(0.15))
			Geo.box(st, Vector3(0, 0.02, fd - 0.1), Vector3(fw + 0.06, 0.1, 0.06), g3.darkened(0.15))
			Geo.box(st, Vector3(0, 0.03, fd * 0.5 - 0.05), Vector3(fw - 0.06, 0.03, fd * 0.5 - 0.1), Color(0.62, 0.58, 0.52))
		4:
			var g4 := Color(0.36, 0.37, 0.33)
			var hh4 := rs.rng(0.55, 0.75)
			Geo.loft(st, [[-0.08, 0.27, -0.15, hh4, 0.2], [0.08, 0.26, -0.15, hh4 - 0.02, 0.2]], g4, 5)
			# mossa och lav: gröngula fläckar nedtill och på krönet
			for k in 9:
				var mp := Vector3(rs.rng(-0.22, 0.22), rs.rng(-0.05, hh4 - 0.05), 0.082)
				var mc := Color(0.3, 0.38, 0.16) if rs.f() < 0.6 else Color(0.62, 0.62, 0.38)
				Geo.box(st, mp, Vector3(rs.rng(0.03, 0.08), rs.rng(0.02, 0.05), 0.004), mc)
			Geo.box(st, Vector3(0, hh4 - 0.03, 0), Vector3(0.18, 0.025, 0.085), Color(0.28, 0.36, 0.14))
	if bool(p.get("flowers", false)):
		var fz := 0.35 if v != 3 else 0.9
		Geo.cylinder(st, Vector3(0.12, 0.0, fz), Vector3(0.12, 0.13, fz), 0.07, 8, Color(0.5, 0.26, 0.16))
		for k in 7:
			var fc := [Color(0.8, 0.15, 0.2), Color(0.95, 0.85, 0.3), Color(0.9, 0.9, 0.95)][k % 3] as Color
			Geo.box(st, Vector3(0.12 + rs.rng(-0.05, 0.05), 0.18 + rs.rng(0.0, 0.06), fz + rs.rng(-0.05, 0.05)), Vector3(0.025, 0.02, 0.025), fc)
		Geo.box(st, Vector3(0.12, 0.15, fz), Vector3(0.06, 0.03, 0.06), Color(0.18, 0.32, 0.12))
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.aged_mat("grave", 0.85))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var root := Node3D.new()
	var lean := float(p.get("lean_deg", 0.0))
	if lean == 0.0:
		lean = rs.rng(-2.5, 2.5) if v != 4 else rs.rng(6.0, 13.0) * (1.0 if h % 2 == 0 else -1.0)
	mi.rotation = Vector3(deg_to_rad(lean) * (0.4 if v != 4 else 1.0), 0, deg_to_rad(lean) * 0.6)
	root.add_child(mi)
	if bool(p.get("lantern", false)):
		root.add_child(_lantern(Vector3(-0.16, 0.0, 0.3 if v != 3 else 0.6), dk, style))
	root.set_meta("blocks", {"hw": 0.35, "hd": 0.2})
	return root


## Ingraverade rader (namn och årtal antyds, ingen läsbar text).
static func _lines(st: SurfaceTool, top: Vector3, hw: float, n: int, col: Color) -> void:
	for i in n:
		var w := hw * (0.75 if i == 0 else 0.5 - 0.06 * i)
		Geo.box(st, top + Vector3(0, -0.075 * i, 0), Vector3(w, 0.012 if i == 0 else 0.008, 0.003), col)


## Gravlykta: svart plåt med glasruta och ett ljus; lågan lyser efter mörkret, ett litet ljus utan skugga.
static func _lantern(at: Vector3, dk: float, style: Object) -> Node3D:
	var n := Node3D.new()
	n.position = at
	var st := Geo.begin()
	Geo.box(st, Vector3(0, 0.01, 0), Vector3(0.06, 0.01, 0.06), IRON)
	for sx: float in [-0.055, 0.055]:
		for sz: float in [-0.055, 0.055]:
			Geo.box(st, Vector3(sx, 0.1, sz), Vector3(0.006, 0.09, 0.006), IRON)
	Geo.box(st, Vector3(0, 0.2, 0), Vector3(0.065, 0.012, 0.065), IRON)
	Geo.box(st, Vector3(0, 0.23, 0), Vector3(0.03, 0.02, 0.03), IRON)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("grave_lantern", 0.5))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	n.add_child(mi)
	# glaset (rött) och lågan
	var gl := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.1, 0.16, 0.1)
	gl.mesh = bx
	gl.position = Vector3(0, 0.1, 0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.7, 0.12, 0.08, 0.55)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.35, 0.12)
	gm.emission_energy_multiplier = 0.2 + 2.5 * dk
	gl.material_override = gm
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(gl)
	if dk > 0.3:
		var lt := OmniLight3D.new()
		lt.position = Vector3(0, 0.12, 0)
		lt.light_color = Color(1.0, 0.45, 0.2)
		lt.omni_range = 1.8
		lt.light_energy = 0.6 * dk
		lt.shadow_enabled = false
		n.add_child(lt)
	return n
