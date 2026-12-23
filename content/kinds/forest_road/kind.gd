extends RefCounted
## Grusväg. Årstidens road_mode: gravel (hjulspår, grässträng i mitten),
## plowed (packad snö, plogvallar), slush (smutsig slask, mörka våta spår).


func ground(style: Object, sd: float, w: float, _x: float, _z: float, base: Color) -> Dictionary:
	var d := absf(sd)
	var hw := w * 0.5
	if d > hw + 2.0:
		return {"color": base}
	var core := 1.0 - smoothstep(hw - 0.25, hw + 0.35, d)
	var track := (1.0 - smoothstep(0.14, 0.42, absf(d - 0.8))) * core
	var mid := (1.0 - smoothstep(0.18, 0.42, d)) * core
	var bank := smoothstep(hw - 0.1, hw + 0.5, d) * (1.0 - smoothstep(hw + 0.7, hw + 1.9, d))
	var c := base.lerp(style.c("road"), core)
	c = c.lerp(style.c("road_track"), track * 0.8)
	var out := {"wild": 1.0 - core, "way": core}
	match style.road_mode:
		"plowed":
			c = c.lerp(style.c("road_mid"), mid * 0.6)
			out["snow"] = 1.0 - core
			out["dh"] = bank * 0.38 - core * 0.02
		"slush":
			c = c.lerp(style.c("road_mid"), mid * 0.8)
			out["snow"] = (1.0 - core) * 0.9
			out["dh"] = bank * 0.14 - core * 0.03
		_:
			c = c.lerp(style.c("road_mid"), mid * 0.75)
			out["snow"] = 1.0 - core
			out["dh"] = -bank * 0.12 - core * 0.04 + mid * 0.03
	out["color"] = c
	return out
