extends RefCounted
## Verklig terräng: bilinjär interpolation i ett höjdrutnät (tools/dem.py), små ojämnheter av brus ovanpå och
## plana platser (pads) där hus och gårdar står. Samma gränssnitt som terrain.heightfield (height_base,
## height_smooth), så allt som följer marken fungerar som vanligt.

const Rng = preload("res://engine/core/rng.gd")


class Grid:
	var x0 := 0.0
	var z0 := 0.0
	var step := 5.0
	var nx := 0
	var nz := 0
	var h := PackedFloat32Array()
	var zero := 0.0
	var vert := 1.0
	var n_d: FastNoiseLite
	var dm := 0.3
	var pads: Array = [] # [x, z, r, soft, y]

	func raw(x: float, z: float) -> float:
		if nx < 2:
			return 0.0
		var fi := clampf((x - x0) / step, 0.0, float(nx - 1) - 0.001)
		var fj := clampf((z - z0) / step, 0.0, float(nz - 1) - 0.001)
		var i := int(fi)
		var j := int(fj)
		var u := fi - float(i)
		var v := fj - float(j)
		var a := h[j * nx + i]
		var b := h[j * nx + i + 1]
		var c := h[(j + 1) * nx + i]
		var d := h[(j + 1) * nx + i + 1]
		return ((a * (1.0 - u) + b * u) * (1.0 - v) + (c * (1.0 - u) + d * u) * v - zero) * vert

	func height_smooth(x: float, z: float) -> float:
		var y := raw(x, z)
		for p: Array in pads:
			var dd := Vector2(x - float(p[0]), z - float(p[1])).length()
			var k := 1.0 - smoothstep(float(p[2]), float(p[2]) + float(p[3]), dd)
			if k > 0.0:
				y = lerpf(y, float(p[4]), k)
		return y

	func height_base(x: float, z: float) -> float:
		var y := height_smooth(x, z)
		var flat := 1.0
		for p: Array in pads:
			var dd := Vector2(x - float(p[0]), z - float(p[1])).length()
			flat = minf(flat, smoothstep(float(p[2]) * 0.8, float(p[2]) + float(p[3]), dd))
		return y + n_d.get_noise_2d(x, z) * dm * flat


static func load_grid(path: String) -> Dictionary:
	var j := JSON.new()
	if path == "" or j.parse(FileAccess.get_file_as_string(path)) != OK or typeof(j.data) != TYPE_DICTIONARY:
		push_error("terrain.dem: kan inte läsa %s" % path)
		return {}
	return j.data


func run(ctx: Object, p: Dictionary, rng: Rng, _lid: String) -> Array:
	var g := Grid.new()
	var d := load_grid(String(p["data"]))
	if not d.is_empty():
		g.x0 = float(d["origin"][0])
		g.z0 = float(d["origin"][1])
		g.step = float(d["step_m"])
		g.nx = int(d["nx"])
		g.nz = int(d["nz"])
		var base := float(d["base_m"])
		var arr: Array = d["h_dm"]
		g.h.resize(arr.size())
		for i in arr.size():
			g.h[i] = base + float(arr[i]) * 0.1
	g.vert = float(p["vertical"])
	if p.get("zero_m") != null:
		g.zero = float(p["zero_m"])
	elif p.get("zero_at") != null:
		var za: Array = p["zero_at"]
		g.zero = 0.0
		var v0 := g.vert
		g.vert = 1.0
		g.zero = g.raw(float(za[0]), float(za[1]))
		g.vert = v0
	else:
		g.zero = float(d.get("base_m", 0.0))
	g.n_d = FastNoiseLite.new()
	g.n_d.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	g.n_d.seed = rng.noise_seed(2)
	g.n_d.frequency = 0.08
	g.n_d.fractal_octaves = 2
	g.dm = float(p["detail_m"])
	for pd: Array in p["pads"]:
		g.pads.append([float(pd[0]), float(pd[1]), float(pd[2]), float(pd[3]) if pd.size() > 3 else 8.0, g.raw(float(pd[0]), float(pd[1]))])
	ctx.terrain = g
	var nd := g.n_d
	ctx.fields["ground_variation"] = func(x: float, z: float) -> float: return 0.5 + 0.5 * nd.get_noise_2d(x * 0.5, z * 0.5)
	ctx.fields["slope"] = func(x: float, z: float) -> float:
		var e := 2.0
		return Vector2(g.height_smooth(x + e, z) - g.height_smooth(x - e, z), g.height_smooth(x, z + e) - g.height_smooth(x, z - e)).length() / (2.0 * e)
	return []
