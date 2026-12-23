extends RefCounted

const Rng = preload("res://engine/core/rng.gd")

const Layout = preload("res://engine/core/layout.gd")


func run(ctx: Object, p: Dictionary, rng: Rng, _lid: String) -> Array:
	var out: Array = []
	var line: Object = ctx.route(p["route"]) if p["route"] != "" else null
	for i in int(p["count"]):
		var pos: Vector2
		var start_m := 0.0
		if line != null:
			start_m = line.length * rng.range_f(1, float(p["start_min"]), float(p["start_max"]), i)
			pos = line.point_at(start_m)
		else:
			pos = Vector2(rng.range_f(2, 4.0, ctx.size - 4.0, i), rng.range_f(3, 4.0, ctx.size - 4.0, i))
		var data := {"behavior": p["behavior"], "behavior_params": p["behavior_params"], "route": p["route"],
			"start_m": snappedf(start_m, 0.01), "look": p["look"]}
		out.append(Layout.entity(str(i), p["kind"], 0, pos.x, ctx.height(pos.x, pos.y), pos.y, rng.f(4, i) * TAU, 1.0, data))
	return out
