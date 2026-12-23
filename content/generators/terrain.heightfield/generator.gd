extends RefCounted

const Rng = preload("res://engine/core/rng.gd")


class Terrain:
	var n_h: FastNoiseLite
	var n_d: FastNoiseLite
	var hm := 5.0
	var dm := 0.35

	func height_base(x: float, z: float) -> float:
		return n_h.get_noise_2d(x, z) * hm + n_d.get_noise_2d(x, z) * dm

	func height_smooth(x: float, z: float) -> float:
		return n_h.get_noise_2d(x, z) * hm


class EdgeRise:
	var rise := 16.0
	var margin := 48.0

	func modify(ctx: Object, x: float, z: float, h: float) -> float:
		var o: float = ctx.outside(x, z)
		return h + smoothstep(0.0, margin, o) * rise if o > 0.0 else h


static func noise(seed_value: int, freq: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = seed_value
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n


func run(ctx: Object, p: Dictionary, rng: Rng, _lid: String) -> Array:
	var t := Terrain.new()
	t.n_h = noise(rng.noise_seed(1), float(p["frequency"]), 4)
	t.n_d = noise(rng.noise_seed(2), 0.08, 2)
	t.hm = float(p["height_m"])
	t.dm = float(p["detail_m"])
	ctx.terrain = t
	var e := EdgeRise.new()
	e.rise = float(p["edge_rise_m"])
	e.margin = maxf(ctx.margin, 1.0)
	ctx.height_mods.append(e)
	var nd := t.n_d
	ctx.fields["ground_variation"] = func(x: float, z: float) -> float: return 0.5 + 0.5 * nd.get_noise_2d(x * 0.5, z * 0.5)
	return []
