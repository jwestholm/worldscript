extends RefCounted
## Buske av lövklumpar; snö ovanpå vintertid.

const Geo = preload("res://engine/presentation/geo.gd")


func mesh(variant: int, style: Object) -> ArrayMesh:
	var r := Geo.stream(style.mesh_seed("bush", variant))
	var st := Geo.begin()
	var bc: Color = style.c("bush")
	var snow: Color = style.c("snow")
	var sn: float = maxf(style.snow_trees, style.snow_ground * 0.8)
	var count := int(r.rng(2.0, 4.0))
	for i in count:
		var base := bc.lightened(r.rng(-0.05, 0.12))
		var cf := func(n: Vector3) -> Color:
			var c := base.darkened(0.3).lerp(base, clampf(n.y * 0.5 + 0.5, 0.0, 1.0))
			return c.lerp(snow, smoothstep(0.5, 0.9, n.y) * sn)
		var p := Vector3(r.rng(-0.5, 0.5), r.rng(0.3, 0.6), r.rng(-0.5, 0.5))
		Geo.blob(st, p, r.rng(0.4, 0.8), 0.8, r, cf, 1.0)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.tree_mat())
	return mesh
