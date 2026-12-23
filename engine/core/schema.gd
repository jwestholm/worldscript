extends RefCounted
## Validering och standardvärden enligt parameterbeskrivningar i manifest.
## En regel är ett objekt med "type" (int, num, string, hex, enum, bool, array, object, any).
## Ett objekt utan "type" är en nästlad grupp av regler.
## Valfria fält i en regel: min, max, values, default, optional, items, doc.


static func validate(obj: Variant, spec: Dictionary, prefix: String, errs: PackedStringArray) -> void:
	if typeof(obj) != TYPE_DICTIONARY:
		errs.append((prefix if prefix != "" else "dokumentet") + " ska vara ett objekt")
		return
	for key in obj.keys():
		if not spec.has(key):
			errs.append("okänt fält: %s%s" % [prefix, key])
	for key in spec.keys():
		var rule: Dictionary = spec[key]
		var path: String = prefix + key
		if not obj.has(key):
			if not rule.has("default") and not rule.get("optional", false) and _is_rule(rule):
				errs.append("saknas: " + path)
			elif not _is_rule(rule) and not _all_defaulted(rule):
				errs.append("saknas: " + path)
			continue
		check_value(obj[key], rule, path, errs)


static func check_value(v: Variant, rule: Dictionary, path: String, errs: PackedStringArray) -> void:
	if not _is_rule(rule):
		validate(v, rule, path + ".", errs)
		return
	var kind: String = rule["type"]
	match kind:
		"any":
			pass
		"string":
			if typeof(v) != TYPE_STRING:
				errs.append(path + " ska vara text")
			elif rule.has("values") and not (v in rule["values"]):
				errs.append("%s måste vara en av %s" % [path, str(rule["values"])])
		"hex":
			if typeof(v) != TYPE_STRING or not String(v).is_valid_hex_number(true):
				errs.append(path + " ska vara en hexsträng, t.ex. \"0x17\"")
		"enum":
			if not (v in rule["values"]):
				errs.append("%s måste vara en av %s" % [path, str(rule["values"])])
		"bool":
			if typeof(v) != TYPE_BOOL:
				errs.append(path + " ska vara true eller false")
		"object":
			if typeof(v) != TYPE_DICTIONARY:
				errs.append(path + " ska vara ett objekt")
			elif rule.has("fields"):
				validate(v, rule["fields"], path + ".", errs)
		"array":
			if typeof(v) != TYPE_ARRAY:
				errs.append(path + " ska vara en lista")
			elif rule.has("items"):
				var items: Dictionary = rule["items"]
				for i in (v as Array).size():
					check_value(v[i], items, "%s[%d]" % [path, i], errs)
		"int", "num":
			if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
				errs.append(path + " ska vara ett tal")
			elif kind == "int" and float(v) != floorf(float(v)):
				errs.append(path + " ska vara ett heltal")
			elif rule.has("min") and float(v) < float(rule["min"]):
				errs.append("%s = %s är mindre än %s" % [path, str(v), str(rule["min"])])
			elif rule.has("max") and float(v) > float(rule["max"]):
				errs.append("%s = %s är större än %s" % [path, str(v), str(rule["max"])])
		_:
			errs.append("%s: okänd regeltyp %s" % [path, kind])


## Fyller i standardvärden. Lager: manifest-default < miljö-default < dokumentets värde.
static func with_defaults(obj: Dictionary, spec: Dictionary) -> Dictionary:
	var out := {}
	for key in spec.keys():
		var rule: Dictionary = spec[key]
		if obj.has(key):
			if not _is_rule(rule) and typeof(obj[key]) == TYPE_DICTIONARY:
				out[key] = with_defaults(obj[key], rule)
			elif _is_rule(rule) and rule["type"] == "object" and rule.has("fields") and typeof(obj[key]) == TYPE_DICTIONARY:
				out[key] = with_defaults(obj[key], rule["fields"])
			else:
				out[key] = obj[key]
		elif _is_rule(rule) and rule.has("default"):
			out[key] = _copy(rule["default"])
		elif not _is_rule(rule):
			out[key] = with_defaults({}, rule)
	return out


## Slår ihop b över a (rekursivt för objekt).
static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = a.duplicate(true)
	for k in b.keys():
		if typeof(b[k]) == TYPE_DICTIONARY and typeof(out.get(k)) == TYPE_DICTIONARY:
			out[k] = merge(out[k], b[k])
		else:
			out[k] = _copy(b[k])
	return out


static func _is_rule(rule: Dictionary) -> bool:
	return rule.has("type") and typeof(rule["type"]) == TYPE_STRING


static func _all_defaulted(group: Dictionary) -> bool:
	for k in group.keys():
		var r: Dictionary = group[k]
		if _is_rule(r):
			if not r.has("default") and not r.get("optional", false):
				return false
		elif not _all_defaulted(r):
			return false
	return true


static func _copy(v: Variant) -> Variant:
	if typeof(v) == TYPE_DICTIONARY or typeof(v) == TYPE_ARRAY:
		return v.duplicate(true)
	return v
