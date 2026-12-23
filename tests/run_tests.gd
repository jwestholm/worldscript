extends SceneTree
## WorldScript E0-tester (utan fönster):
##   godot4 --headless --path . --script res://tests/run_tests.gd
##   ... -- --update-fixtures   skriver om facit (bara när generatorn medvetet ändrats)

const ForestGen = preload("res://generators/forest/forest_gen.gd")
const RECIPE := "res://recipes/forest.json"
const FIXTURE := "res://tests/fixtures/layout_hashes.json"
const SEEDS := ["0x17", "0x2a", "0xbeef"]

var passed := 0
var failed := 0


func _init() -> void:
	var update := "--update-fixtures" in OS.get_cmdline_user_args()
	var recipe: Dictionary = _read_json(RECIPE)

	print("== kontrakt och recept")
	var c := ForestGen.contract()
	_ok(not c.is_empty(), "generator.json går att läsa")
	_ok(c.get("id") == ForestGen.GENERATOR_ID, "kontraktets id stämmer med koden")
	_ok(c.get("version") == ForestGen.GENERATOR_VERSION, "kontraktets version stämmer med koden")
	_ok(c.get("rng_version") == ForestGen.RNG_VERSION, "kontraktets rng_version stämmer med koden")
	_ok(ForestGen.validate(recipe).is_empty(), "standardreceptet är giltigt " + str(ForestGen.validate(recipe)))

	print("== alla recept i recipes/")
	for name in DirAccess.get_files_at("res://recipes"):
		if name.ends_with(".json"):
			var errs := ForestGen.validate(_read_json("res://recipes/" + name))
			_ok(errs.is_empty(), "%s är giltigt %s" % [name, str(errs)])
	var winter: Dictionary = _read_json("res://recipes/forest-winter.json")
	if not winter.is_empty():
		_ok(ForestGen.layout_hash(ForestGen.new(winter).generate_layout()) == ForestGen.layout_hash(ForestGen.new(recipe).generate_layout()),
			"forest-winter.json har samma layout som forest.json (bara stilen skiljer)")

	print("== determinism")
	var results := {}
	for sd in SEEDS:
		var a := ForestGen.new(recipe, sd).generate_layout()
		var b := ForestGen.new(recipe, sd).generate_layout()
		var ha := ForestGen.layout_hash(a)
		_ok(ha == ForestGen.layout_hash(b), "seed %s: två körningar ger samma hash" % sd)
		_ok(_ids_unique(a), "seed %s: alla ID:n är unika" % sd)
		results[sd] = {"hash": ha, "trees": a["trees"].size(), "rocks": a["rocks"].size(), "bushes": a["bushes"].size()}
	_ok(results["0x17"]["hash"] != results["0x2a"]["hash"] and results["0x2a"]["hash"] != results["0xbeef"]["hash"], "olika seeds ger olika layout")

	print("== presentation påverkar inte layouten")
	var r2: Dictionary = recipe.duplicate(true)
	r2["style"]["season"] = "winter"
	r2["style"]["fog_density"] = 0.05
	r2["style"]["sun_elevation_deg"] = 10
	r2["wind"]["strength"] = 1.5
	r2["cell_size_m"] = 16
	var h2 := ForestGen.layout_hash(ForestGen.new(r2, "0x17").generate_layout())
	_ok(h2 == results["0x17"]["hash"], "årstid, dimma, sol, vind och cellstorlek ändrar inte layout-hashen")

	print("== facit (%s)" % FIXTURE)
	if update:
		var f := FileAccess.open(FIXTURE, FileAccess.WRITE)
		f.store_string(JSON.stringify({
			"generator": ForestGen.GENERATOR_ID, "generator_version": ForestGen.GENERATOR_VERSION,
			"rng_version": ForestGen.RNG_VERSION, "recipe": RECIPE, "seeds": results}, "  ", false))
		f.close()
		print("  facit uppdaterat")
	else:
		var fx: Dictionary = _read_json(FIXTURE)
		_ok(not fx.is_empty(), "facit finns")
		if not fx.is_empty():
			_ok(fx["generator_version"] == ForestGen.GENERATOR_VERSION, "facit gäller samma generatorversion")
			for sd in SEEDS:
				_ok(fx["seeds"].has(sd) and fx["seeds"][sd]["hash"] == results[sd]["hash"], "seed %s matchar facit" % sd)

	print("== felaktiga recept avvisas")
	_bad(recipe, func(r): r["extra"] = 1, "okänt fält")
	_bad(recipe, func(r): r.erase("seed"), "saknad seed")
	_bad(recipe, func(r): r["seed"] = 23, "seed som tal i stället för hexsträng")
	_bad(recipe, func(r): r["vegetation"]["tree_count"] = 99999, "tree_count utanför gränsen")
	_bad(recipe, func(r): r["vegetation"]["tree_count"] = 12.5, "tree_count som decimaltal")
	_bad(recipe, func(r): r["vegetation"]["birch_share"] = "mycket", "birch_share som text")
	_bad(recipe, func(r): r["style"]["season"] = "spring", "okänd årstid")
	_bad(recipe, func(r): r["generator"]["id"] = "other.forest", "fel generator-id")
	_bad(recipe, func(r): r["terrain"] = 5, "sektion som inte är ett objekt")

	print("\n%d ok, %d fel" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _bad(base: Dictionary, mutate: Callable, what: String) -> void:
	var r: Dictionary = base.duplicate(true)
	mutate.call(r)
	var errs := ForestGen.validate(r)
	_ok(not errs.is_empty(), "avvisar %s  %s" % [what, str(errs)])


func _ids_unique(layout: Dictionary) -> bool:
	var seen := {}
	for kind in ["trees", "rocks", "bushes"]:
		for e in layout[kind]:
			if seen.has(e["id"]):
				return false
			seen[e["id"]] = true
	return true


func _ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
		print("  ok   " + what)
	else:
		failed += 1
		print("  FEL  " + what)


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {}
	return j.data
