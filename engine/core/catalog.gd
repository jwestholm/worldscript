extends RefCounted
## Katalogen: allt i content/ som har ett manifest ({"catalog": 1, "id", "type", ...}).
## Motorn känner bara till typerna, aldrig till enskilda saker (gran, stuga, jägare).
## Typer: generator, kind, decorator, behavior, season, environment, daytime, sound, soundscape, haunt, weather,
## graffiti_style, mood (stämning: ett filter ovanpå en värld).
## describe() ger en maskinläsbar översikt för framtida skaparverktyg (text -> värld).

const Schema = preload("res://engine/core/schema.gd")
const ROOT := "res://content"
const TYPES := ["generator", "kind", "decorator", "behavior", "season", "environment", "daytime", "sound", "soundscape", "haunt", "weather", "graffiti_style", "mood", "game"]

static var _shared: RefCounted = null

var entries := {}       # id -> manifest (+ "_dir")
var errors := PackedStringArray()
var _scripts := {}


static func shared() -> RefCounted:
	if _shared == null:
		_shared = load("res://engine/core/catalog.gd").new()
		_shared.scan()
	return _shared


func scan() -> void:
	entries.clear()
	errors.clear()
	_scan_dir(ROOT)
	# ladda alla skript i huvudtråden (bakgrundsbyggen använder dem sedan)
	for id in entries:
		var m: Dictionary = entries[id]
		if m.has("script") and ResourceLoader.exists(m["_dir"].path_join(m["script"])):
			script_of(id)


func _scan_dir(dir: String) -> void:
	for name in DirAccess.get_files_at(dir):
		if name.ends_with(".json"):
			_read_manifest(dir.path_join(name))
	for sub in DirAccess.get_directories_at(dir):
		_scan_dir(dir.path_join(sub))


func _read_manifest(path: String) -> void:
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s: JSON-fel rad %d" % [path, j.get_error_line()])
		return
	var m = j.data
	if typeof(m) != TYPE_DICTIONARY or int(m.get("catalog", 0)) != 1:
		return # inte ett manifest (t.ex. data som hör till en kind)
	if m.has("bank"):
		# en bank: många små poster av samma typ i en fil (t.ex. spökhändelser)
		for item in m["bank"]:
			var sub: Dictionary = (item as Dictionary).duplicate(true)
			sub["catalog"] = 1
			sub["type"] = m.get("type", "")
			sub["tags"] = (sub.get("tags", []) as Array) + (m.get("tags", []) as Array)
			_register(sub, path)
		return
	_register(m, path)


func _register(m: Dictionary, path: String) -> void:
	for key in ["id", "type", "summary"]:
		if not m.has(key):
			errors.append("%s: saknar %s" % [path, key])
			return
	if not (m["type"] in TYPES):
		errors.append("%s: okänd typ %s" % [path, m["type"]])
		return
	if entries.has(m["id"]):
		errors.append("%s: id %s finns redan i %s" % [path, m["id"], entries[m["id"]]["_dir"]])
		return
	m["_dir"] = path.get_base_dir()
	m["_file"] = path
	if m.has("script") and not ResourceLoader.exists(m["_dir"].path_join(m["script"])):
		errors.append("%s: skriptet %s finns inte" % [path, m["script"]])
	if m.has("params"):
		var errs := PackedStringArray()
		var defaults := Schema.with_defaults({}, m["params"])
		Schema.validate(defaults, m["params"], m["id"] + ".", errs)
		for e in errs:
			if not e.begins_with("saknas"):
				errors.append("%s: standardvärde ogiltigt: %s" % [path, e])
	entries[m["id"]] = m


func has(id: String) -> bool:
	return entries.has(id)


func get_entry(id: String) -> Dictionary:
	return entries.get(id, {})


## Löser kortnamn: "namn" -> "typ.namn" när typen är känd.
func resolve(name: String, type: String) -> String:
	if entries.has(name) and entries[name]["type"] == type:
		return name
	var full := type + "." + name
	if entries.has(full) and entries[full]["type"] == type:
		return full
	return ""


func of_type(type: String) -> Array:
	var out: Array = []
	for id in entries:
		if entries[id]["type"] == type:
			out.append(entries[id])
	out.sort_custom(func(a, b): return a["id"] < b["id"])
	return out


## Sök på taggar: sorterat efter antal träffar (för skaparverktyg).
func find(type: String, tags: Array) -> Array:
	var scored: Array = []
	for m in of_type(type):
		var hit := 0
		for t in tags:
			if t in m.get("tags", []):
				hit += 1
		if hit > 0:
			scored.append([hit, m])
	scored.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1]["id"] < b[1]["id"]))
	return scored.map(func(x): return x[1])


func script_of(id: String) -> Script:
	if _scripts.has(id):
		return _scripts[id]
	var m: Dictionary = entries.get(id, {})
	if not m.has("script"):
		return null
	var s: Script = load(m["_dir"].path_join(m["script"]))
	_scripts[id] = s
	return s


func instance(id: String) -> Object:
	var s := script_of(id)
	return s.new() if s != null else null


## Kompakt, maskinläsbar beskrivning av hela biblioteket.
func describe() -> Array:
	var out: Array = []
	for t in TYPES:
		for m in of_type(t):
			var d := {}
			for k in m.keys():
				if not String(k).begins_with("_") and k != "catalog":
					d[k] = m[k]
			out.append(d)
	return out
