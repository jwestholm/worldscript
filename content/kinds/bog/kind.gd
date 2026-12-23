extends RefCounted
## Myrmark: vitmossa i gulgrönt och rödbrunt, inget förnalager, blöt (pölar även sommartid).


func ground(style: Object, sd: float, _w: float, x: float, z: float, base: Color) -> Dictionary:
	if sd > 5.0:
		return {"color": base}
	var t := 1.0 - smoothstep(-3.0, 5.0, sd)
	var mix := 0.5 + 0.5 * sin(x * 0.37 + sin(z * 0.21) * 2.0) * cos(z * 0.29 + x * 0.05)
	var c: Color = style.c("bog_a", Color(0.52, 0.50, 0.20)).lerp(style.c("bog_b", Color(0.48, 0.24, 0.16)), mix * 0.6)
	return {"color": base.lerp(c, t), "wild": 1.0 - 0.6 * t, "way": t * 0.9, "snow": 1.0}
