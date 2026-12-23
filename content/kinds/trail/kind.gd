extends RefCounted
## Stig: nedtrampad jord. I snö syns den som en upptrampad, grå fåra.


func ground(style: Object, sd: float, w: float, _x: float, _z: float, base: Color) -> Dictionary:
	var d := absf(sd)
	if d > w * 1.2:
		return {"color": base}
	var t := 1.0 - smoothstep(w * 0.25, w * 0.8, d)
	var sg: float = style.snow_ground
	# i snö: upptrampad fåra, grå-blå och fläckig av fotspår
	var steps := 0.5 + 0.5 * sin(_x * 2.3 + _z * 1.7) * sin(_z * 2.9 - _x * 0.7)
	var c: Color = style.c("path").lerp(style.c("path_snow", Color(0.66, 0.68, 0.74)), sg).darkened(0.08 * steps * sg)
	return {
		"color": base.lerp(c, t),
		"wild": smoothstep(w * 0.3, w * 1.0, d),
		"way": t,
		"snow": 1.0 - 0.75 * t * minf(1.0, sg * 2.0) - 0.45 * t * (1.0 - minf(1.0, sg * 2.0)),
		"dh": -0.1 * t * sg,
	}
