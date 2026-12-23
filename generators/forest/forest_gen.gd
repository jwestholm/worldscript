extends RefCounted
## Skogsgeneratorn: recept + seed -> logisk layout (ren data, inga Godot-noder).
## Samma recept, seed och generatorversion ger samma layout, oberoende av
## grafikprofil, årstid och i vilken ordning celler byggs.

const GENERATOR_ID := "test.forest"
const GENERATOR_VERSION := "0.1.0"
const RNG_VERSION := "hash32-v1"
const MARGIN := 48.0 # terräng utanför gångbar yta (m)
const BORDER_TREES_M := 28.0 # skogsbryn: träd så här långt utanför kanten
const M32 := 0xFFFFFFFF

const CONTRACT_PATH := "res://generators/forest/generator.json"

var recipe: Dictionary
var seed: int
var seed_text: String
var size: float
var height_m: float
var path_w: float
var clearing_center: Vector2
var clearing_r: float
var path_phase: float
var _n_height: FastNoiseLite
var _n_detail: FastNoiseLite
var _n_density: FastNoiseLite
var _n_birch: FastNoiseLite


func _init(r: Dictionary, seed_override: String = "") -> void:
	recipe = r
	seed_text = seed_override if seed_override != "" else String(r["seed"])
	seed = seed_text.hex_to_int() & M32
	size = float(r["size_m"])
	height_m = float(r["terrain"]["height_m"])
	path_w = float(r["terrain"]["path_width_m"])
	clearing_r = float(r["vegetation"]["clearing_radius_m"])
	_n_height = _make_noise(1, float(r["terrain"]["frequency"]), 4)
	_n_detail = _make_noise(2, 0.08, 2)
	_n_density = _make_noise(3, 0.025, 3)
	_n_birch = _make_noise(4, 0.018, 2)
	path_phase = rand01(11, 0, 0) * TAU
	clearing_center = Vector2(size * (0.3 + 0.4 * rand01(12, 0, 0)), 0.0)
	# Gläntan ligger en bit vid sidan av stigen.
	var side := 1.0 if rand01(13, 0, 0) < 0.5 else -1.0
	clearing_center.y = clampf(path_z(clearing_center.x) + side * (clearing_r + path_w * 2.0 + 4.0), clearing_r, size - clearing_r)


# ---------- deterministisk slump (egen, versionsmärkt: hash32-v1) ----------

static func mul32(a: int, b: int) -> int:
	a &= M32
	b &= M32
	var lo := (a * (b & 0xFFFF)) & M32
	var hi := ((a * (b >> 16)) & 0xFFFF) << 16
	return (lo + hi) & M32


static func hash32(x: int) -> int:
	x &= M32
	x ^= x >> 16
	x = mul32(x, 0x7feb352d)
	x ^= x >> 15
	x = mul32(x, 0x846ca68b)
	x ^= x >> 16
	return x


func rand01(salt: int, a: int, b: int) -> float:
	var h := hash32(seed ^ mul32(salt, 0x9E3779B1))
	h = hash32(h ^ (a & M32))
	h = hash32(h ^ (b & M32))
	return float(h) / 4294967296.0


func _make_noise(salt: int, freq: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = hash32(seed ^ mul32(salt, 0x9E3779B1)) & 0x7FFFFFFF
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n


# ---------- fält som alla delar (höjd, stig, täthet) ----------

func path_z(x: float) -> float:
	return size * 0.5 + size * 0.2 * sin(x * 0.03 + path_phase) + size * 0.05 * sin(x * 0.083 + path_phase * 1.9)


func path_distance(x: float, z: float) -> float:
	return absf(z - path_z(x))


func inside(x: float, z: float) -> bool:
	return x >= 0.0 and z >= 0.0 and x <= size and z <= size


func height(x: float, z: float) -> float:
	var h := _n_height.get_noise_2d(x, z) * height_m
	h += _n_detail.get_noise_2d(x, z) * 0.35
	if path_w > 0.0:
		h -= (1.0 - smoothstep(0.0, path_w, path_distance(x, z))) * 0.12
	var outside := maxf(maxf(-x, x - size), maxf(-z, z - size))
	if outside > 0.0:
		h += smoothstep(0.0, MARGIN, outside) * 16.0
	return h


func ground_variation(x: float, z: float) -> float:
	return 0.5 + 0.5 * _n_detail.get_noise_2d(x * 0.5, z * 0.5)


func density(x: float, z: float) -> float:
	var d := clampf(0.55 + 0.8 * _n_density.get_noise_2d(x, z), 0.03, 1.0)
	if path_w > 0.0:
		d *= smoothstep(path_w * 1.4, path_w * 3.2, path_distance(x, z))
	if clearing_r > 0.0:
		d *= smoothstep(clearing_r * 0.75, clearing_r * 1.25, Vector2(x, z).distance_to(clearing_center))
	return d


# ---------- layout ----------

func generate_layout() -> Dictionary:
	var veg: Dictionary = recipe["vegetation"]
	var variants: int = int(veg["variants_per_species"])
	var trees := _place_trees(veg, variants)
	var rocks := _place_small(veg, int(veg["rocks"]), 7.0, 31, "rock", "r", 4)
	var bushes := _place_small(veg, int(veg["bushes"]), 2.5, 41, "bush", "b", 4)
	return {"trees": trees, "rocks": rocks, "bushes": bushes}


func _place_trees(veg: Dictionary, variants: int) -> Array:
	var s: float = veg["min_spacing_m"]
	var target: int = int(veg["tree_count"])
	var border: float = veg["border_density"]
	var birch_share: float = veg["birch_share"]
	var g0 := int(floor(-MARGIN / s))
	var g1 := int(ceil((size + MARGIN) / s))
	var cand: Array = []
	var sum_in := 0.0
	for gx in range(g0, g1):
		for gz in range(g0, g1):
			var x := (gx + 0.5) * s + (rand01(21, gx, gz) - 0.5) * 0.7 * s
			var z := (gz + 0.5) * s + (rand01(22, gx, gz) - 0.5) * 0.7 * s
			var outside := maxf(maxf(-x, x - size), maxf(-z, z - size))
			if outside > BORDER_TREES_M:
				continue
			var w := density(x, z)
			var is_in := inside(x, z)
			if is_in:
				sum_in += w
			cand.append([gx, gz, x, z, w, is_in])
	var k := 0.0 if sum_in <= 0.0 else float(target) / sum_in
	var out: Array = []
	for c in cand:
		var gx: int = c[0]
		var gz: int = c[1]
		var x: float = c[2]
		var z: float = c[3]
		var w: float = c[4]
		var p := w * k if c[5] else border * (0.35 + 0.65 * w)
		if rand01(23, gx, gz) >= p:
			continue
		var local_birch := birch_share * (0.4 + 1.2 * (0.5 + 0.5 * _n_birch.get_noise_2d(x, z)))
		var kind := "birch" if rand01(24, gx, gz) < local_birch else "spruce"
		out.append({
			"id": "t:%d:%d" % [gx, gz],
			"kind": kind,
			"variant": int(rand01(25, gx, gz) * variants) % variants,
			"x": x, "y": height(x, z), "z": z,
			"scale": 0.75 + 0.5 * rand01(26, gx, gz),
			"rot": rand01(27, gx, gz) * TAU,
		})
	return out


func _place_small(_veg: Dictionary, target: int, s: float, salt: int, kind: String, prefix: String, variants: int) -> Array:
	var out: Array = []
	if target <= 0:
		return out
	var n := int(ceil(size / s))
	var p_base := float(target) / float(n * n)
	for gx in range(0, n):
		for gz in range(0, n):
			var x := (gx + 0.5) * s + (rand01(salt, gx, gz) - 0.5) * 0.8 * s
			var z := (gz + 0.5) * s + (rand01(salt + 1, gx, gz) - 0.5) * 0.8 * s
			if not inside(x, z):
				continue
			if path_w > 0.0 and path_distance(x, z) < path_w * 0.9:
				continue
			var w := density(x, z)
			var f := 1.0
			if kind == "bush":
				f = 0.3 + 1.4 * (1.0 - absf(w - 0.5) * 2.0)
			if rand01(salt + 2, gx, gz) >= p_base * f:
				continue
			var r := rand01(salt + 4, gx, gz)
			out.append({
				"id": "%s:%d:%d" % [prefix, gx, gz],
				"kind": kind,
				"variant": int(rand01(salt + 3, gx, gz) * variants) % variants,
				"x": x, "y": height(x, z), "z": z,
				"scale": (0.4 + 1.4 * r * r) if kind == "rock" else (0.7 + 0.6 * r),
				"rot": rand01(salt + 5, gx, gz) * TAU,
			})
	return out


static func layout_hash(layout: Dictionary) -> String:
	var lines := PackedStringArray()
	for kind in ["trees", "rocks", "bushes"]:
		for e in layout[kind]:
			lines.append("%s|%s|%d|%.2f|%.2f|%.2f|%.3f|%.3f" % [e["id"], e["kind"], e["variant"], e["x"], e["y"], e["z"], e["scale"], e["rot"]])
	lines.sort()
	return "\n".join(lines).sha256_text()


# ---------- validering ----------

## GeneratorContract: generator.json beskriver parametrar och gränser (en källa till sanning).
static func contract() -> Dictionary:
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(CONTRACT_PATH)) != OK:
		return {}
	return j.data


static func validate(r: Variant) -> PackedStringArray:
	var errs := PackedStringArray()
	var c := contract()
	if c.is_empty():
		errs.append("kan inte läsa generatorkontraktet " + CONTRACT_PATH)
		return errs
	if typeof(r) != TYPE_DICTIONARY:
		errs.append("receptet måste vara ett JSON-objekt")
		return errs
	_check(r, c["recipe"], "", errs)
	if errs.is_empty():
		if r["generator"]["id"] != GENERATOR_ID:
			errs.append("generator.id måste vara \"%s\"" % GENERATOR_ID)
		if r["generator"]["rng_version"] != RNG_VERSION:
			errs.append("generator.rng_version måste vara \"%s\"" % RNG_VERSION)
	return errs


static func _check(obj: Dictionary, spec: Dictionary, prefix: String, errs: PackedStringArray) -> void:
	for key in obj.keys():
		if not spec.has(key):
			errs.append("okänt fält: %s%s" % [prefix, key])
	for key in spec.keys():
		var path: String = prefix + key
		if not obj.has(key):
			errs.append("saknas: " + path)
			continue
		var rule: Dictionary = spec[key]
		var v = obj[key]
		if not rule.has("type"):
			if typeof(v) != TYPE_DICTIONARY:
				errs.append(path + " ska vara ett objekt")
			else:
				_check(v, rule, path + ".", errs)
			continue
		var kind: String = rule["type"]
		if kind == "string":
			if typeof(v) != TYPE_STRING:
				errs.append(path + " ska vara text")
		elif kind == "hex":
			if typeof(v) != TYPE_STRING or not String(v).is_valid_hex_number(true):
				errs.append(path + " ska vara en hexsträng, t.ex. \"0x17\"")
		elif kind == "enum":
			if not (v in rule["values"]):
				errs.append("%s måste vara en av %s" % [path, str(rule["values"])])
		else:
			if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
				errs.append(path + " ska vara ett tal")
			elif kind == "int" and float(v) != floorf(float(v)):
				errs.append(path + " ska vara ett heltal")
			elif float(v) < float(rule["min"]) or float(v) > float(rule["max"]):
				errs.append("%s = %s ligger utanför %s–%s" % [path, str(v), str(rule["min"]), str(rule["max"])])
