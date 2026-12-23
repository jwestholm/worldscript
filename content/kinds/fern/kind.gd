extends RefCounted

const Geo = preload("res://engine/presentation/geo.gd")
const Veg = preload("res://content/kinds/_shared/vegetation.gd")


func mesh(variant: int, style: Object) -> ArrayMesh:
	var r := Geo.stream(style.mesh_seed("fern", variant))
	var st := Geo.begin()
	var fc: Color = style.c("fern")
	var fronds := int(r.rng(7.0, 11.0))
	for i in fronds:
		var a := TAU * float(i) / float(fronds) + r.rng(-0.25, 0.25)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var L := r.rng(0.6, 1.0)
		var rise := r.rng(0.35, 0.65)
		var p0 := dir * 0.05
		var p1 := dir * L * 0.5 + Vector3.UP * L * rise
		var p2 := dir * L + Vector3.UP * L * rise * 0.5
		var hw := L * 0.2
		var n := (Vector3.UP * 0.85 + dir * 0.3).normalized()
		var c := fc.lightened(r.rng(-0.08, 0.1))
		Geo.card_quad(st, p0 - side * hw, p0 + side * hw, p1 - side * hw, p1 + side * hw, 1.0, 0.5, n, c, 1.0)
		Geo.card_quad(st, p1 - side * hw, p1 + side * hw, p2 - side * hw * 0.8, p2 + side * hw * 0.8, 0.5, 0.0, n, c, 1.0)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.card_mat("fern", func(): return Veg.card_texture("fern"), 0.12, 1.0, 0.45), "cards")
	return mesh
