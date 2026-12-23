extends RefCounted

const Rng = preload("res://engine/core/rng.gd")

const Layout = preload("res://engine/core/layout.gd")


func run(ctx: Object, p: Dictionary, rng: Rng, _lid: String) -> Array:
	var out: Array = []
	var target := int(p["count"])
	if target <= 0:
		return out
	var s := float(p["spacing_m"])
	var n := int(ceil(ctx.size / s))
	var p_base := float(target) / float(n * n)
	var variants := int(p["variants"])
	for gx in range(0, n):
		for gz in range(0, n):
			var x := (gx + 0.5) * s + (rng.f(1, gx, gz) - 0.5) * 0.8 * s
			var z := (gz + 0.5) * s + (rng.f(2, gx, gz) - 0.5) * 0.8 * s
			if not ctx.inside(x, z) or ctx.blocked(x, z, "objects"):
				continue
			var w: float = ctx.field("canopy", x, z, 0.5)
			var f := 1.0
			match p["prefer"]:
				"mid_canopy":
					f = 0.3 + 1.4 * (1.0 - absf(w - 0.5) * 2.0)
				"open":
					f = 2.0 * (1.0 - w)
				"dense":
					f = 2.0 * w
			if rng.f(3, gx, gz) >= p_base * f:
				continue
			var r := pow(rng.f(5, gx, gz), float(p["scale_pow"]))
			out.append(Layout.entity("o:%d:%d" % [gx, gz], p["kind"], rng.pick(4, variants, gx, gz),
				x, ctx.height(x, z), z, rng.f(6, gx, gz) * TAU, lerpf(float(p["scale_min"]), float(p["scale_max"]), r)))
	return out
