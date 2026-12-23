extends RefCounted

const Rng = preload("res://engine/core/rng.gd")

const Layout = preload("res://engine/core/layout.gd")
const Terrain = preload("res://content/generators/terrain.heightfield/generator.gd")


func run(ctx: Object, p: Dictionary, rng: Rng, _lid: String) -> Array:
	var n_den := Terrain.noise(rng.noise_seed(3), float(p["density_frequency"]), 3)
	var n_patch := Terrain.noise(rng.noise_seed(4), 0.018, 2)
	var canopy := func(x: float, z: float) -> float:
		return clampf(0.55 + 0.8 * n_den.get_noise_2d(x, z), 0.03, 1.0) * ctx.clearance(x, z)
	ctx.fields["canopy"] = canopy
	var species: Array = p["species"]
	var s := float(p["min_spacing_m"])
	var size: float = ctx.size
	var border_m := float(p["border_m"])
	var g0 := int(floor(-ctx.margin / s))
	var g1 := int(ceil((size + ctx.margin) / s))
	var cand: Array = []
	var sum_in := 0.0
	for gx in range(g0, g1):
		for gz in range(g0, g1):
			var x := (gx + 0.5) * s + (rng.f(21, gx, gz) - 0.5) * 0.7 * s
			var z := (gz + 0.5) * s + (rng.f(22, gx, gz) - 0.5) * 0.7 * s
			if ctx.outside(x, z) > border_m:
				continue
			var w: float = canopy.call(x, z)
			var is_in: bool = ctx.inside(x, z)
			if is_in:
				sum_in += w
			cand.append([gx, gz, x, z, w, is_in])
	var k := 0.0 if sum_in <= 0.0 else float(p["tree_count"]) / sum_in
	var border := float(p["border_density"])
	var variants := int(p["variants"])
	var out: Array = []
	for c in cand:
		var gx: int = c[0]
		var gz: int = c[1]
		var x: float = c[2]
		var z: float = c[3]
		var w: float = c[4]
		var prob: float = w * k if c[5] else border * (0.35 + 0.65 * w) * ctx.clearance(x, z)
		if rng.f(23, gx, gz) >= prob:
			continue
		var kind := _pick_species(species, n_patch, x, z, rng.f(24, gx, gz))
		if kind == "":
			continue
		out.append(Layout.entity("t:%d:%d" % [gx, gz], kind, rng.pick(25, variants, gx, gz),
			x, ctx.height(x, z), z, rng.f(27, gx, gz) * TAU, 0.75 + 0.5 * rng.f(26, gx, gz)))
	return out


static func _pick_species(species: Array, n_patch: FastNoiseLite, x: float, z: float, r: float) -> String:
	var weights: Array = []
	var total := 0.0
	var pn := 0.4 + 1.2 * (0.5 + 0.5 * n_patch.get_noise_2d(x, z))
	for sp in species:
		var patch: float = sp.get("patch", 0.0)
		var wgt: float = float(sp["share"]) * lerpf(1.0, pn, patch)
		weights.append(wgt)
		total += wgt
	if total <= 0.0:
		return ""
	var acc := 0.0
	for i in species.size():
		acc += weights[i] / total
		if r < acc:
			return species[i]["kind"]
	return species[species.size() - 1]["kind"]
