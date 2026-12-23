extends RefCounted
## Gårdsplan: grusad/nött mitt som tunnar ut mot kanten; plogad vintertid (snövall runt).


func ground(style: Object, sd: float, w: float, x: float, z: float, base: Color) -> Dictionary:
	if sd > 3.0:
		return {"color": base}
	var inner := 1.0 - smoothstep(-w * 0.55, -w * 0.25, sd)
	var patchy := 0.5 + 0.5 * sin(x * 0.9 + sin(z * 0.6) * 2.0) * cos(z * 0.8 - x * 0.3)
	var plowed: bool = style.road_mode != "gravel"
	var t := inner * (1.0 if plowed else clampf(0.35 + 0.65 * patchy, 0.0, 1.0) * 0.8)
	var c: Color = style.c("yard", style.c("road"))
	var out := {"color": base.lerp(c, t), "wild": 1.0 - t, "way": t * 0.6}
	if plowed:
		var bank := smoothstep(-w * 0.32, -w * 0.18, sd) * (1.0 - smoothstep(-w * 0.12, 0.0, sd))
		out["snow"] = 1.0 - inner * 0.9
		out["dh"] = bank * 0.32
	else:
		out["snow"] = 1.0 - inner * 0.6
	return out
