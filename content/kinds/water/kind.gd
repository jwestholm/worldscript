extends RefCounted


func ground(_style: Object, sd: float, _w: float, _x: float, _z: float, base: Color) -> Dictionary:
	var t := 1.0 - smoothstep(-1.2, -0.2, sd)
	return {"color": base.lerp(Color(0.16, 0.13, 0.08), t), "wild": 1.0 - t, "way": t, "snow": 1.0}
