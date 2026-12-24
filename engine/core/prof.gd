extends RefCounted
## Enkel tidtagning av kodavsnitt (motor): Prof.begin("namn") ... Prof.end("namn"); Prof.report() ger
## millisekunder per bildruta i snitt sedan förra rapporten, störst först. Kostar nästan inget när det är av.

static var enabled := false
static var _t := {}
static var _acc := {}
static var _frames := 0


static func begin(name: String) -> void:
	if enabled:
		_t[name] = Time.get_ticks_usec()


static func end(name: String) -> void:
	if enabled and _t.has(name):
		_acc[name] = float(_acc.get(name, 0.0)) + float(Time.get_ticks_usec() - int(_t[name]))


static func frame() -> void:
	if enabled:
		_frames += 1


static func report() -> String:
	var keys := _acc.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return float(_acc[a]) > float(_acc[b]))
	var parts: Array = []
	for k in keys:
		parts.append("%s=%.1f" % [k, float(_acc[k]) / 1000.0 / maxf(1.0, _frames)])
	_acc.clear()
	_frames = 0
	return " ".join(parts)
