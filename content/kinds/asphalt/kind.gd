extends RefCounted
## Asfalt: mörkgrå, lagningar och sprickor, rå kant mot gräset.


func ground(style: Object, sd: float, w: float, x: float, z: float, base: Color) -> Dictionary:
	var d := absf(sd)
	var hw := w * 0.5
	if d > hw + 0.8:
		return {"color": base}
	var edge := 0.25 * sin(x * 0.7 + z * 0.4) + 0.15 * sin(x * 2.3 - z * 1.1)
	var t := 1.0 - smoothstep(hw - 0.1 + edge, hw + 0.1 + edge, d)
	var patch := 0.5 + 0.5 * sin(x * 0.21 + sin(z * 0.17) * 3.0) * cos(z * 0.23 - x * 0.07)
	var c: Color = style.c("asphalt", Color(0.30, 0.30, 0.31)).lerp(Color(0.22, 0.22, 0.23), smoothstep(0.6, 0.7, patch))
	var crack := 1.0 - smoothstep(0.0, 0.05, absf(sin(x * 0.9 + sin(z * 0.6) * 2.0)))
	c = c.darkened(0.25 * crack)
	return {"color": base.lerp(c, t), "wild": 1.0 - t, "way": t, "snow": 1.0 - 0.6 * t, "dh": -0.02 * t}
