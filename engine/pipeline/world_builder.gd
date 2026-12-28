extends RefCounted
## Världsdokument -> (världskontext, layout). Kör dokumentets lager i ordning.
## Varje lager får en egen slumpström härledd ur sitt ID, så ett nytt lager
## ändrar inte de andras resultat.

const Schema = preload("res://engine/core/schema.gd")
const Catalog = preload("res://engine/core/catalog.gd")
const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")
const WorldContext = preload("res://engine/world/world_context.gd")
const Rules = preload("res://engine/script/rules.gd")
const WORLD_SCHEMA := "res://engine/schema/world.json"
const ENGINE_VERSION := "0.3.11"
const EDIT_FIELDS := {
	"move": {"type": "array", "items": {"type": "num"}, "optional": true},
	"rot_deg": {"type": "num", "optional": true},
}


static func world_schema() -> Dictionary:
	var j := JSON.new()
	j.parse(FileAccess.get_file_as_string(WORLD_SCHEMA))
	return j.data


## Läser ett världsdokument. "extends": "<fil>" (relativt dokumentet) = börja från en annan värld och
## skriv över de fält som står här (fält för fält på översta nivån; lager ersätts som helhet). "add_layers": [...]
## lägger lager efter grundvärldens (samma värld med fler saker, t.ex. skydd för ett spel). "layer_params":
## {"<lagrets id>": {...}} ändrar parametrar i grundvärldens lager (ordböcker slås ihop på djupet, annat ersätts).
## -> [dokument, felmeddelande]
static func load_doc(path: String, depth: int = 0) -> Array:
	if not FileAccess.file_exists(path):
		return [null, "Hittar inte världen: " + path]
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		return [null, "JSON-fel i %s rad %d: %s" % [path.get_file(), j.get_error_line(), j.get_error_message()]]
	var d: Variant = j.data
	if d is Dictionary and (d as Dictionary).has("extends"):
		if depth > 4:
			return [null, "extends: för djup kedja i " + path.get_file()]
		var base := load_doc(path.get_base_dir().path_join(String(d["extends"])), depth + 1)
		if base[0] == null:
			return base
		var merged: Dictionary = (base[0] as Dictionary).duplicate(true)
		for k in d:
			if k != "extends" and k != "add_layers" and k != "layer_params":
				merged[k] = d[k]
		if (d as Dictionary).get("layer_params") is Dictionary:
			var patch: Dictionary = d["layer_params"]
			var layers: Array = merged.get("layers", [])
			for L: Variant in layers:
				if L is Dictionary and patch.has(String((L as Dictionary).get("id", ""))):
					L["params"] = _deep_merge((L as Dictionary).get("params", {}), patch[String(L["id"])])
		if (d as Dictionary).get("add_layers") is Array:
			var layers: Array = merged.get("layers", []).duplicate()
			layers.append_array(d["add_layers"])
			merged["layers"] = layers
		d = merged
	return [d, ""]


static func _deep_merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate(true)
	for k: Variant in b:
		if out.get(k) is Dictionary and b[k] is Dictionary:
			out[k] = _deep_merge(out[k], b[k])
		else:
			out[k] = b[k]
	return out


## Fullständig kontroll av ett världsdokument mot schema och katalog.
static func validate(doc: Variant) -> PackedStringArray:
	var errs := PackedStringArray()
	var cat: Catalog = Catalog.shared()
	Schema.validate(doc, world_schema(), "", errs)
	if not errs.is_empty():
		return errs
	if cat.resolve(doc["environment"], "environment") == "":
		errs.append("environment: okänd miljö \"%s\"" % doc["environment"])
	if cat.resolve(doc["season"], "season") == "":
		errs.append("season: okänd årstid \"%s\"" % doc["season"])
	if cat.resolve(doc.get("time_of_day", "day"), "daytime") == "":
		errs.append("time_of_day: okänd tid på dygnet \"%s\"" % doc.get("time_of_day"))
	if cat.resolve(doc.get("weather", "clear"), "weather") == "":
		errs.append("weather: okänt väder \"%s\"" % doc.get("weather"))
	if String(doc.get("soundscape", "")) != "" and cat.resolve(doc["soundscape"], "soundscape") == "":
		errs.append("soundscape: okänt ljudlandskap \"%s\"" % doc["soundscape"])
	for hs in doc.get("haunts", []):
		var hid := String(hs)
		if hid.begins_with("tag:"):
			if cat.find("haunt", [hid.substr(4)]).is_empty():
				errs.append("haunts: inga händelser med taggen \"%s\"" % hid.substr(4))
		elif cat.resolve(hid, "haunt") == "":
			errs.append("haunts: okänd händelse \"%s\"" % hid)
	var seen := {}
	for i in (doc["layers"] as Array).size():
		var layer: Dictionary = doc["layers"][i]
		var lid: String = layer.get("id", layer["use"])
		var gid := cat.resolve(layer["use"], "generator")
		if gid == "":
			errs.append("layers[%d]: okänd generator \"%s\"" % [i, layer["use"]])
			continue
		if seen.has(lid):
			errs.append("layers[%d]: lager-id \"%s\" används redan" % [i, lid])
		seen[lid] = gid
		var m: Dictionary = cat.get_entry(gid)
		var params: Dictionary = layer.get("params", {})
		if typeof(params) != TYPE_DICTIONARY:
			errs.append("layers[%d].params ska vara ett objekt" % i)
			continue
		var p2 := Schema.merge(_env_defaults(doc, gid), params)
		Schema.validate(p2, m.get("params", {}), "%s.params." % lid, errs)
		_check_refs(Schema.with_defaults(p2, m.get("params", {})), m.get("params", {}), lid + ".params.", errs, cat, seen)
	var edits: Dictionary = doc.get("edits", {})
	for id: String in edits:
		var change: Variant = edits[id]
		var prefix := "edits." + id + "."
		Schema.validate(change, EDIT_FIELDS, prefix, errs)
		if change is Dictionary and change.get("move") is Array and change["move"].size() != 3:
			errs.append(prefix + "move ska ha tre koordinater")
	errs.append_array(Rules.validate(doc.get("rules", []), cat))
	return errs


## Kontrollerar parametrar som pekar på katalogen ("ref": typ) eller på tidigare lager ("layer_ref").
static func _check_refs(vals: Dictionary, spec: Dictionary, prefix: String, errs: PackedStringArray, cat: Object, seen: Dictionary) -> void:
	for key in spec.keys():
		if not vals.has(key):
			continue
		var rule: Dictionary = spec[key]
		var v = vals[key]
		# tom sträng = ingen (t.ex. lamp_kind "": inga gatlyktor)
		if rule.has("ref") and typeof(v) == TYPE_STRING and v != "" and cat.resolve(v, rule["ref"]) == "":
			errs.append("%s%s: okänd %s \"%s\"" % [prefix, key, rule["ref"], v])
		if rule.get("layer_ref", false) and typeof(v) == TYPE_STRING and v != "" and not seen.has(v):
			errs.append("%s%s: lagret \"%s\" finns inte före detta lager" % [prefix, key, v])
		if rule.get("type", "") == "array" and rule.has("items") and typeof(v) == TYPE_ARRAY:
			var items: Dictionary = rule["items"]
			if items.get("type", "") == "object" and items.has("fields"):
				for i in (v as Array).size():
					if typeof(v[i]) == TYPE_DICTIONARY:
						_check_refs(v[i], items["fields"], "%s%s[%d]." % [prefix, key, i], errs, cat, seen)


static func _env_defaults(doc: Dictionary, gid: String) -> Dictionary:
	var cat: Catalog = Catalog.shared()
	var env: Dictionary = cat.get_entry(cat.resolve(doc["environment"], "environment"))
	return env.get("layer_defaults", {}).get(gid, {})


## Bygger världen. Förutsätter att validate() gett 0 fel.
static func build(doc_in: Dictionary, seed_override: String = "") -> Dictionary:
	var cat: Catalog = Catalog.shared()
	var doc: Dictionary = Schema.with_defaults(doc_in, world_schema())
	var ctx := WorldContext.new()
	ctx.doc = doc
	ctx.seed_text = seed_override if seed_override != "" else String(doc["seed"])
	ctx.rng = Rng.new(Rng.from_hex(ctx.seed_text))
	ctx.size = float(doc["size_m"])
	ctx.margin = float(doc["margin_m"])
	var entities: Array = []
	var timing := {}
	for layer in doc["layers"]:
		var t0 := Time.get_ticks_usec()
		var gid := cat.resolve(layer["use"], "generator")
		var lid: String = layer.get("id", layer["use"])
		var m: Dictionary = cat.get_entry(gid)
		var params := Schema.with_defaults(Schema.merge(_env_defaults(doc, gid), layer.get("params", {})), m.get("params", {}))
		var gen: Object = cat.instance(gid)
		var out: Array = gen.run(ctx, params, ctx.rng.derive(lid), lid)
		for e in out:
			e["id"] = lid + "/" + String(e["id"])
			entities.append(e)
		timing["gen " + lid] = (Time.get_ticks_usec() - t0) / 1000
	var edits: Dictionary = doc.get("edits", {})
	if not edits.is_empty():
		for e: Dictionary in entities:
			var id: String = e["id"]
			if not edits.has(id):
				continue
			var kind: Dictionary = cat.get_entry(cat.resolve(e["kind"], "kind"))
			if kind.get("editable", true) == false or kind.get("render") == "surface":
				continue
			var change: Dictionary = edits[id]
			var move: Array = change.get("move", [0.0, 0.0, 0.0])
			var rot := deg_to_rad(float(change.get("rot_deg", 0.0)))
			var origin := Vector2(e["x"], e["z"])
			var dxz := Vector2(move[0], move[2])
			var xf := Transform2D(-rot, origin + dxz - origin.rotated(-rot))
			ctx.structure.move_owner(id, xf, float(move[1]), true)
			e["x"] = float(e["x"]) + float(move[0])
			e["y"] = float(e["y"]) + float(move[1])
			e["z"] = float(e["z"]) + float(move[2])
			e["rot"] = float(e["rot"]) + rot
	ctx.set_meta("timing", timing)
	var layout := {
		"world_id": doc["world_id"], "seed": ctx.seed_text, "engine_version": ENGINE_VERSION,
		"rng_version": Rng.VERSION, "entities": entities, "anchors": ctx.anchors_to_dict(),
	}
	return {"ctx": ctx, "layout": layout, "doc": doc}
