extends RefCounted
## Stig: nedtrampad jord. I snö syns den som en upptrampad, grå fåra.


func ground(style: Object, sd: float, w: float, _x: float, _z: float, base: Color) -> Dictionary:
	var d := absf(sd)
	if d > w * 1.2:
		return {"color": base}
	var t := 1.0 - smoothstep(w * 0.25, w * 0.8, d)
	return {
		"color": base.lerp(style.c("path"), t),
		"wild": smoothstep(w * 0.3, w * 1.0, d),
		"way": t,
		"snow": 1.0 - 0.45 * t,
		"dh": -0.04 * t * style.snow_ground,
	}
