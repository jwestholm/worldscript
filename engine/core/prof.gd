extends RefCounted
## Enkel tidtagning av kodavsnitt (motor): Prof.begin("namn") ... Prof.end("namn"); Prof.report() ger
## millisekunder per bildruta i snitt sedan förra rapporten, störst först. Kostar nästan inget när det är av.
## spike_ms > 0 (spelarens --spike-log): varje bildruta som tar längre skrivs ut med avsnitten över 1 ms och
## renderingens tid (vp_rid), så att det som hackar syns (avsnitten räknas då per bildruta, inte i snitt).

static var enabled := false
static var spike_ms := 0.0
static var vp_rid := RID()
static var _last := 0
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
		if spike_ms > 0.0:
			_spike()


static func _spike() -> void:
	var now := Time.get_ticks_usec()
	if _last > 0 and now - _last > int(spike_ms * 1000.0):
		var parts: Array = []
		for k: Variant in _acc:
			if float(_acc[k]) > 1000.0:
				parts.append("%s=%.1f" % [k, float(_acc[k]) / 1000.0])
		var rc := RenderingServer.viewport_get_measured_render_time_cpu(vp_rid) if vp_rid.is_valid() else -1.0
		var rg := RenderingServer.viewport_get_measured_render_time_gpu(vp_rid) if vp_rid.is_valid() else -1.0
		print("SPIKE %.1f ms  process %.1f physics %.1f  rendering cpu %.1f gpu %.1f  %s" % [(now - _last) / 1000.0,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			rc, rg, " ".join(parts)])
	_acc.clear()
	_last = now


static func report() -> String:
	var keys := _acc.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return float(_acc[a]) > float(_acc[b]))
	var parts: Array = []
	for k in keys:
		parts.append("%s=%.1f" % [k, float(_acc[k]) / 1000.0 / maxf(1.0, _frames)])
	_acc.clear()
	_frames = 0
	return " ".join(parts)
