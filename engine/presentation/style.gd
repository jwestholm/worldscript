extends RefCounted
## Stil = miljö + årstid + dokumentets atmosfär + kvalitetsprofil. Endast presentation:
## inget här påverkar layouten. Håller också en materialcache för ett bygge.

const Catalog = preload("res://engine/core/catalog.gd")
const Rng = preload("res://engine/core/rng.gd")
const TREE_SHADER = preload("res://engine/presentation/shaders/trees.gdshader")
const CARD_SHADER = preload("res://engine/presentation/shaders/cards.gdshader")
const PROFILES := "res://engine/presentation/profiles.json"

var env: Dictionary
var season: Dictionary
var season_id := ""
var daytime: Dictionary
var daytime_id := ""
var weather: Dictionary = {} # katalogtypen weather (regn, åska); tom = uppehåll
var weather_id := ""
var rain := 0.0       # 0..1 regnmängd
var dark := 0.0      # 0 = dag, 1 = natt (lampor, fönster)
var pal := {}        # namn -> Color (sRGB)
var atm := {}        # ljus, himmel, dimma
var aged := {}       # föremålens skick (världens "aged": {dust, grime}); tomt = materialets standard
var snow_ground := 0.0
var snow_trees := 0.0
var wet := 0.0
var leaf := 1.0
var moss := 1.0
var cover := {}
var road_mode := "gravel"
var wind := 0.4
var profile: Dictionary
var quality := ""
var seed := 0
var ground: Object = null # markrutnät (ground_grid.gd), sätts av terrängbygget
var _mats := {}
var _mats_lock := Mutex.new()
var _tex := {}


static func load_profiles() -> Dictionary:
	var j := JSON.new()
	j.parse(FileAccess.get_file_as_string(PROFILES))
	return j.data


static func make(doc: Dictionary, quality_name: String, seed_value: int) -> RefCounted:
	var s: RefCounted = load("res://engine/presentation/style.gd").new()
	s._setup(doc, quality_name, seed_value)
	return s


func _setup(doc: Dictionary, quality_name: String, seed_value: int) -> void:
	var cat: Catalog = Catalog.shared()
	env = cat.get_entry(cat.resolve(doc["environment"], "environment"))
	season_id = cat.resolve(doc["season"], "season")
	season = cat.get_entry(season_id)
	seed = seed_value
	# världens egen "palette" sist: en värld kan ändra enstaka färger (t.ex. ljus asfalt för en skjutbanekamera)
	for src in [env.get("palette", {}), season.get("palette", {}), doc.get("palette", {})]:
		for k in src:
			var c: Array = src[k]
			pal[k] = Color(c[0], c[1], c[2])
	daytime_id = cat.resolve(doc.get("time_of_day", "day"), "daytime")
	daytime = cat.get_entry(daytime_id) if daytime_id != "" else {}
	dark = float(daytime.get("dark", 0.0))
	for src in [env.get("atmosphere", {}), season.get("atmosphere", {})]:
		for k in src:
			atm[k] = _val(src[k])
	# tid på dygnet: färger blandas mot årstidens (mix), tal ersätts, skalor multipliceras
	var mix := float(daytime.get("mix", 1.0))
	var dt_atm: Dictionary = daytime.get("atmosphere", {})
	for k in dt_atm:
		var v: Variant = _val(dt_atm[k])
		if typeof(v) == TYPE_COLOR and typeof(atm.get(k)) == TYPE_COLOR:
			atm[k] = (atm[k] as Color).lerp(v, mix)
		else:
			atm[k] = v
	var sc: Dictionary = daytime.get("scale", {})
	for k in sc:
		atm[k] = float(atm.get(k, _SCALE_BASE.get(k, 1.0))) * float(sc[k])
	# väder: molntäcke gråar himlen (behåller ljusnivån), skalor multipliceras som för dygnstiden
	weather_id = cat.resolve(doc.get("weather", "clear"), "weather")
	weather = cat.get_entry(weather_id) if weather_id != "" else {}
	var cloud := float(weather.get("cloud", 0.0))
	for ck in ["sky_top", "sky_horizon", "fog_color"]:
		if typeof(atm.get(ck)) == TYPE_COLOR:
			var col: Color = atm[ck]
			var l := col.get_luminance()
			atm[ck] = col.lerp(Color(l, l * 1.02, l * 1.06) * (0.55 if ck != "fog_color" else 0.4), cloud)
	var wsc: Dictionary = weather.get("scale", {})
	for wk in wsc:
		atm[wk] = float(atm.get(wk, _SCALE_BASE.get(wk, 1.0))) * float(wsc[wk])
	rain = float(weather.get("rain", 0.0))
	aged = doc.get("aged", {})
	for k in doc.get("atmosphere", {}):
		atm[k] = _val(doc["atmosphere"][k])
	snow_ground = float(season.get("snow_ground", 0.0))
	snow_trees = float(season.get("snow_trees", 0.0))
	wet = maxf(float(season.get("wet", 0.0)), float(weather.get("wet", 0.0)))
	leaf = float(season.get("leaf", 1.0))
	moss = float(env.get("moss", 1.0)) * float(season.get("moss", 1.0))
	cover = season.get("cover", {})
	road_mode = season.get("road_mode", "gravel")
	wind = float(doc.get("wind", {}).get("strength", 0.4)) * float(weather.get("wind_mul", 1.0))
	var profs := load_profiles()
	quality = quality_name if profs["profiles"].has(quality_name) else profs["default"]
	profile = profs["profiles"][quality]


const _SCALE_BASE := {"sun_energy": 2.0, "ambient": 1.0, "fog_density": 0.006, "sky_energy": 1.0, "stars": 0.0}


static func _val(v: Variant) -> Variant:
	if typeof(v) == TYPE_ARRAY:
		return Color(v[0], v[1], v[2])
	return v


## Ska en lampa lysa? "auto" (standard) = när det är skymning eller mörkare.
func lamp_on(lit: Variant) -> bool:
	if typeof(lit) == TYPE_BOOL:
		return lit
	return dark >= 0.5 if String(lit) == "auto" else String(lit) == "on"


func c(name: String, fallback: Color = Color.MAGENTA) -> Color:
	return pal.get(name, fallback)


func a(name: String, fallback: Variant = null) -> Variant:
	return atm.get(name, fallback)


## Fast frö för en kinds meshvarianter (samma i alla årstider: samma träd, annan dräkt).
func mesh_seed(kind: String, variant: int) -> int:
	return Rng.hash32(seed ^ Rng.hash_str(kind) ^ Rng.mul32(variant + 1, 0x9E3779B1))


# ---------- material ----------

## Trådsäkert (marken byggs i en egen tråd samtidigt som entiteterna); Godots Mutex är rekursiv.
func cached(key: String, make_fn: Callable) -> Variant:
	_mats_lock.lock()
	if not _mats.has(key):
		_mats[key] = make_fn.call()
	var v: Variant = _mats[key]
	_mats_lock.unlock()
	return v


func tree_mat() -> ShaderMaterial:
	return cached("tree", func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = TREE_SHADER
		m.set_shader_parameter("wind_strength", wind)
		return m)


## Bladkort: tex_fn() -> Texture2D ritas en gång per nyckel.
func card_mat(key: String, tex_fn: Callable, wind_mul: float = 1.0, sway_height: float = 16.0, alpha_cut: float = 0.4) -> ShaderMaterial:
	return cached("card:" + key, func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = CARD_SHADER
		m.set_shader_parameter("card_tex", texture(key, tex_fn))
		m.set_shader_parameter("wind_strength", wind * wind_mul)
		m.set_shader_parameter("sway_height", sway_height)
		m.set_shader_parameter("alpha_cut", alpha_cut)
		return m)


func texture(key: String, tex_fn: Callable) -> Texture2D:
	if not _tex.has(key):
		_tex[key] = tex_fn.call()
	return _tex[key]


## Enkelt vertexfärgsmaterial (stenar, kvistar, byggnader). Våt årstid = blankare.
func vc_mat(key: String = "vc", roughness: float = 0.92) -> StandardMaterial3D:
	return cached("vc:%s" % key, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = lerpf(roughness, roughness * 0.6, wet)
		return m)


## Vertexfärg med ålder (damm uppåt, smuts nedtill, fläckar, repor, relief): enkla föremål i övergivna hus.
## Ett material per nyckel; skicket ur stilens "aged" {dust, grime} om den finns.
func aged_mat(key: String = "aged", roughness: float = 0.75) -> ShaderMaterial:
	return cached("aged:%s:%.2f" % [key, roughness], func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = preload("res://engine/presentation/shaders/prop_aged.gdshader")
		m.set_shader_parameter("rough", lerpf(roughness, roughness * 0.6, wet))
		if aged.has("dust"):
			m.set_shader_parameter("dust", float(aged["dust"]))
		if aged.has("grime"):
			m.set_shader_parameter("grime", float(aged["grime"]))
		return m)


## Vertexfärg * textur (t.ex. panel, plåt), textur upprepas i världs-UV.
func tex_mat(key: String, tex_fn: Callable, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	return cached("tex:%s" % key, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = texture(key, tex_fn)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = roughness
		m.metallic = metallic
		return m)
