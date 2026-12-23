extends RefCounted
## Grusgång: ljust grus med skarp kant mot gräsmattan.


func ground(style: Object, sd: float, w: float, x: float, z: float, base: Color) -> Dictionary:
	var d := absf(sd)
	var hw := w * 0.5
	if d > hw + 0.6:
		return {"color": base}
	var t := 1.0 - smoothstep(hw - 0.12, hw + 0.08, d)
	var grit := 0.5 + 0.5 * sin(x * 7.1 + z * 3.3) * sin(z * 5.7 - x * 1.3)
	var c: Color = style.c("gravel", Color(0.66, 0.62, 0.54)).darkened(0.08 * grit)
	return {"color": base.lerp(c, t), "wild": 1.0 - t, "way": t, "snow": 1.0 - 0.3 * t, "dh": -0.03 * t}
