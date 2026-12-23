extends RefCounted
## Lyktstolpe: fot, stolpe, lykta med glas. lit = varmt sken + ljuskälla.

const Geo = preload("res://engine/presentation/geo.gd")
const IRON := Color(0.06, 0.06, 0.065)


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var h: float = p["height_m"]
	var st := Geo.begin()
	Geo.cylinder(st, Vector3(0, 0, 0), Vector3(0, 0.35, 0), 0.12, 10, IRON)
	Geo.cylinder(st, Vector3(0, 0.35, 0), Vector3(0, h - 0.4, 0), 0.05, 10, IRON)
	Geo.cylinder(st, Vector3(0, h - 0.42, 0), Vector3(0, h - 0.36, 0), 0.16, 10, IRON)
	Geo.cylinder(st, Vector3(0, h + 0.05, 0), Vector3(0, h + 0.12, 0), 0.2, 10, IRON)
	Geo.cylinder(st, Vector3(0, h + 0.12, 0), Vector3(0, h + 0.2, 0), 0.06, 8, IRON)
	var gl := Geo.begin()
	Geo.cylinder(gl, Vector3(0, h - 0.36, 0), Vector3(0, h + 0.05, 0), 0.14, 10, Color(1, 1, 1))
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("iron", 0.45))
	var lit: bool = style.lamp_on(p["lit"])
	Geo.commit(gl, mesh, style.cached("lamp_glass:%s" % lit, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.9, 0.7) if lit else Color(0.75, 0.75, 0.7)
		m.roughness = 0.2
		if lit:
			m.emission_enabled = true
			m.emission = Color(1.0, 0.78, 0.5)
			m.emission_energy_multiplier = 3.0
		return m))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var root := Node3D.new()
	root.add_child(mi)
	if lit:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.5)
		l.light_energy = 1.2 + 1.6 * style.dark
		l.omni_range = 8.0 + 4.0 * style.dark
		l.shadow_enabled = style.dark > 0.5
		l.position = Vector3(0, h - 0.55, 0.0)
		root.add_child(l)
	root.set_meta("blocks", {"hw": 0.15, "hd": 0.15})
	return root
