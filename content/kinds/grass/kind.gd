extends RefCounted

const Geo = preload("res://engine/presentation/geo.gd")
const Veg = preload("res://content/kinds/_shared/vegetation.gd")


func mesh(variant: int, style: Object) -> ArrayMesh:
	var r := Geo.stream(style.mesh_seed("grass", variant))
	var st := Geo.begin()
	var gc: Color = style.c("grass")
	var gd: Color = style.c("grass_dry")
	var H := r.rng(0.35, 0.6)
	var W := r.rng(0.45, 0.7)
	for i in 3:
		var a := PI * float(i) / 3.0 + r.rng(-0.2, 0.2)
		var side := Vector3(cos(a), 0, sin(a)) * W * 0.5
		var lean := Vector3(-side.z, 0, side.x).normalized() * r.rng(-0.12, 0.12) + Vector3(0, H, 0)
		var c := gc.lerp(gd, r.f() * 0.5)
		Geo.card_quad(st, -side, side, -side * 1.25 + lean, side * 1.25 + lean, 1.0, 0.0, Vector3.UP, c, 1.0)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.card_mat("grass", func(): return Veg.card_texture("grass"), 0.25, 0.6, 0.45), "cards")
	return mesh
