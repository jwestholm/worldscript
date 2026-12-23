extends RefCounted

const Geo = preload("res://engine/presentation/geo.gd")


func mesh(variant: int, style: Object) -> ArrayMesh:
	var r := Geo.stream(style.mesh_seed("twig", variant))
	var st := Geo.begin()
	var tc: Color = style.c("twig")
	for i in int(r.rng(1.0, 3.5)):
		var a := r.rng(0.0, TAU)
		var d := Vector3(cos(a), 0, sin(a))
		var L := r.rng(0.5, 1.3)
		var s := d * -L * 0.5 + Vector3(0, 0.04, 0)
		var e := d * L * 0.5 + Vector3(0, 0.03, 0)
		var m := s.lerp(e, 0.5) + Vector3(-d.z, 0.02, d.x) * r.rng(-0.08, 0.08)
		var c := tc.lightened(r.rng(-0.1, 0.15))
		var cols := [[c, c, c, c], [c, c, c, c], [c, c, c, c]]
		Geo.tube(st, [s, m, e], [0.025, 0.018, 0.008], 4, cols, 0.0)
		var bd := d.rotated(Vector3.UP, r.rng(0.5, 0.9) * (1.0 if r.f() < 0.5 else -1.0))
		Geo.tube(st, [m, m + bd * L * 0.15 + Vector3(0, 0.01, 0), m + bd * L * 0.3], [0.012, 0.009, 0.005], 4, cols, 0.0)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("twig"))
	return mesh
