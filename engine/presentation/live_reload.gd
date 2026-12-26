extends Node
## Laddar om shaders medan spelet körs: när en .gdshader eller .gdshaderinc under content/ eller engine/ sparas
## byts koden i den laddade resursen (samma objekt, så alla material som använder den ritas om direkt), utan
## att världen byggs om. Ändras en include laddas alla shaders om (de som inkluderar den kompileras på nytt).
## Världsfilen själv bevakas av spelaren (inkrementell ombyggnad).

const ROOTS := ["res://content", "res://engine"]
const EXT := ["gdshader", "gdshaderinc"]

var interval := 1.0
var _t := 0.0
var _mtimes := {}
var reloads := 0


func _ready() -> void:
	for p: String in _scan():
		_mtimes[p] = FileAccess.get_modified_time(p)


func _process(delta: float) -> void:
	_t += delta
	if _t < interval:
		return
	_t = 0.0
	var changed: Array = []
	for p: String in _scan():
		var m := FileAccess.get_modified_time(p)
		if int(_mtimes.get(p, -1)) != m:
			if _mtimes.has(p):
				changed.append(p)
			_mtimes[p] = m
	if changed.is_empty():
		return
	var include := changed.any(func(p: String) -> bool: return p.ends_with(".gdshaderinc"))
	for p: String in changed:
		_reload(p)
	if include:
		# inkluderande shaders kompileras bara om när deras egen kod sätts
		for p: String in _mtimes:
			if p.ends_with(".gdshader") and ResourceLoader.has_cached(p) and not p in changed:
				var sh: Shader = load(p)
				var code := sh.code
				sh.code = ""
				sh.code = code
	print("LIVE shaders omladdade: ", changed)


func _reload(p: String) -> void:
	if not ResourceLoader.has_cached(p):
		return
	ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_REPLACE)
	reloads += 1


func _scan() -> PackedStringArray:
	var out := PackedStringArray()
	for r: String in ROOTS:
		_walk(r, out)
	return out


func _walk(dir: String, out: PackedStringArray) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.get_extension() in EXT:
			out.append(dir + "/" + f)
	for d: String in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_walk(dir + "/" + d, out)
