extends RefCounted
## Stämningar (katalogtypen mood): ett filter ovanpå en värld. Samma hus, samma föremål; stämningen byter
## tid på dygnet, väder, ljudlandskap, händelsebank, globala shaderparametrar (ws_*), färgkorrigering och
## spelarens utrustning. Bara presentation: layouten och dess hash påverkas inte.
##
## Manifest:
##   {"catalog": 1, "type": "mood", "id": "mood.x", "label": "...", "summary": "...", "order": n,
##    "world":  {fält i världsdokumentet som skrivs över: time_of_day, weather, haunts, soundscape, atmosphere},
##    "shader": {ws_age, ws_decay, ws_dark, ws_memory, ws_fear, ws_wet, ws_ghost (0..1), ws_tint [r,g,b]},
##    "grade":  {saturation, contrast, brightness, tint [r,g,b], sepia, grain, vignette, aberration, flicker},
##    "player": {fält i demots player som skrivs över: flashlight, dread, haunt_rate, indoor_fog ...}}
##
## Alla kinds shaders kan läsa ws_* via shaders/ws_mood.gdshaderinc, så att en tapet, ett golv och en
## gestalt beskrivs en gång och reagerar på varje stämning.

const GLOBALS := ["ws_age", "ws_decay", "ws_dark", "ws_memory", "ws_fear", "ws_wet", "ws_ghost"]
const Catalog = preload("res://engine/core/catalog.gd")


static func find(name: String) -> Dictionary:
	if name == "":
		return {}
	var cat: RefCounted = Catalog.shared()
	var id: String = cat.resolve(name, "mood")
	return cat.get_entry(id) if id != "" else {}


## Ordnad lista över stämningar: demots "moods" (id eller kortnamn) eller hela katalogen.
static func list(names: Array) -> Array:
	var out: Array = []
	if names.is_empty():
		out = Catalog.shared().of_type("mood")
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("order", 0)) < int(b.get("order", 0)))
		return out
	for n in names:
		var m := find(String(n))
		if not m.is_empty():
			out.append(m)
	return out


## Världsdokumentet med stämningens överskrivningar (en kopia).
static func apply_doc(doc: Dictionary, mood: Dictionary) -> Dictionary:
	var d := doc.duplicate(true)
	if mood.is_empty():
		return d
	var w: Dictionary = mood.get("world", {})
	for k in w:
		if typeof(w[k]) == TYPE_DICTIONARY and typeof(d.get(k)) == TYPE_DICTIONARY:
			(d[k] as Dictionary).merge(w[k], true)
		else:
			d[k] = w[k]
	d["mood"] = String(mood.get("id", ""))
	return d


## Spelarinställningar: grunden (demots player) med stämningens överskrivningar.
static func apply_player(base: Dictionary, mood: Dictionary) -> Dictionary:
	var p := base.duplicate(true)
	var mp: Dictionary = mood.get("player", {})
	for k in mp:
		p[k] = mp[k]
	return p


## Sätter de globala shaderparametrarna (okända = 0, så att en stämning utan shader-del nollställer).
static func apply_globals(mood: Dictionary) -> void:
	var sh: Dictionary = mood.get("shader", {})
	for g in GLOBALS:
		RenderingServer.global_shader_parameter_set(g, float(sh.get(g, 0.0)))
	var t: Array = sh.get("ws_tint", [1.0, 1.0, 1.0])
	RenderingServer.global_shader_parameter_set("ws_tint", Color(float(t[0]), float(t[1]), float(t[2])))
