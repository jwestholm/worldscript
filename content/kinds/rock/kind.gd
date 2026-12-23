extends RefCounted
## Sten: mossa ovanpå, snöhätta vintertid (sidorna förblir grå).

const Geo = preload("res://engine/presentation/geo.gd")


func mesh(variant: int, style: Object) -> ArrayMesh:
	var r := Geo.stream(style.mesh_seed("rock", variant))
	var st := Geo.begin()
	var rc: Color = style.c("rock")
	var moss: Color = style.c("moss")
	var snow: Color = style.c("snow")
	var sg: float = style.snow_ground
	var mz: float = clampf(style.moss, 0.0, 1.0)
	var tint := r.rng(-0.06, 0.06)
	var wet: float = style.wet
	var cf := func(n: Vector3) -> Color:
		var c := rc.lightened(tint).lerp(moss, smoothstep(0.45, 0.85, n.y) * mz)
		c = c.darkened(0.25 * wet)
		return c.lerp(snow, smoothstep(0.3, 0.65, n.y) * sg)
	Geo.blob(st, Vector3(0, 0.25, 0), 1.0, 0.65, r, cf, 0.0, 7, 12, 0.55)
	var mesh := ArrayMesh.new()
	Geo.commit(st, mesh, style.vc_mat("rock", 0.95))
	return mesh
