extends Node
## Skott utifrån, rad för rad på stdin (en skjutbana, en testrigg): spelet vet inget om var skotten kommer ifrån.
## På med --stdin-shots. Protokoll (ASCII, en rad per meddelande):
##   SHOT <t>                       ett skott hördes: bilden fryses (allt står still) i FREEZE_S sekunder, så att den
##                                  som letar efter hålet i duken inte ser rörelser som nya hål
##   HIT <x> <y> <w> <h> [id] [sim]  träff i punkten (x, y) på en yta w x h (t.ex. skjutbanans spelyta 760 x 580);
##                                  läggs i kö medan bilden är fryst och skjuts när den släpper
##   FREEZE <s>                     sätter frysningens längd
##   QUIT                           avslutar
## Svar på stdout: "[WS] READY", "[WS] HIT <id> <träffat> <kronor>", "[WS] FROZEN <t>", "[WS] THAWED".
## Ingen nätverkstrafik: bara processens egna strömmar (kontraktet: inget nätverk i spelaren).

var main: Node = null
var freeze_s := 1.4
var _thread: Thread = null
var _mutex := Mutex.new()
var _lines: PackedStringArray = []
var _pending: Array = [] # [x, y, w, h, id, sim]
var _frozen_until := -1.0
var _clock := 0.0
var _quit := false
var _said_playable := false


func setup(main_node: Node) -> void:
	main = main_node
	process_mode = Node.PROCESS_MODE_ALWAYS
	_thread = Thread.new()
	_thread.start(_read_loop)
	print("[WS] READY")


func _read_loop() -> void:
	while not _quit:
		var s := OS.read_string_from_stdin(4096)
		if s == "":
			OS.delay_msec(5)
			continue
		_mutex.lock()
		for ln: String in s.split("\n", false):
			_lines.append(ln.strip_edges())
		_mutex.unlock()


func _process(delta: float) -> void:
	_clock += delta
	_mutex.lock()
	var lines := _lines
	_lines = PackedStringArray()
	_mutex.unlock()
	for ln: String in lines:
		handle(ln)
	if _frozen_until > 0.0 and _clock >= _frozen_until:
		_thaw()
	var ready := _playable()
	if ready and not _said_playable:
		_said_playable = true
		print("[WS] PLAYABLE")
	elif not ready:
		_said_playable = false
	# träffar som kommer medan banan laddar (eller byggs om) väntar tills det går att skjuta
	if _frozen_until < 0.0 and not _pending.is_empty() and ready:
		var p: Array = _pending.pop_front()
		_fire(p)


## Ett meddelande (även för tester utan stdin).
func handle(ln: String) -> void:
	var a := ln.split(" ", false)
	if a.is_empty():
		return
	match a[0]:
		"SHOT":
			_freeze(float(a[1]) if a.size() > 1 else 0.0)
		"HIT":
			if a.size() >= 5:
				_pending.append([float(a[1]), float(a[2]), maxf(float(a[3]), 1.0), maxf(float(a[4]), 1.0),
					a[5] if a.size() > 5 else "", a.size() > 6 and a[6] == "1"])
		"FREEZE":
			if a.size() > 1:
				freeze_s = clampf(float(a[1]), 0.0, 5.0)
		"QUIT":
			_quit = true
			get_tree().quit()


func _playable() -> bool:
	if main == null:
		return false
	var b: Variant = main.get("breakables")
	if b == null or not is_instance_valid(b as Object):
		return false
	return not (b as Object).has_method("is_ready") or bool((b as Object).call("is_ready"))


func _freeze(t: float) -> void:
	if freeze_s <= 0.0:
		return
	if _frozen_until < 0.0:
		get_tree().paused = true
		print("[WS] FROZEN %.3f at %d" % [t, Time.get_ticks_msec()])
	_frozen_until = _clock + freeze_s


func _thaw() -> void:
	_frozen_until = -1.0
	get_tree().paused = false
	print("[WS] THAWED")


func _fire(p: Array) -> void:
	if main == null or not main.has_method("shoot_at"):
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	var screen := Vector2(float(p[0]) / float(p[2]) * size.x, float(p[1]) / float(p[3]) * size.y)
	var hit: Dictionary = main.call("shoot_at", screen, true)
	var what := "-"
	if not hit.is_empty():
		what = "%s/%s" % [String(hit.get("kind", "")), String(hit.get("material", ""))]
	print("[WS] HIT %s %s %.3f,%.3f" % [String(p[4]), what, float(p[0]) / float(p[2]), float(p[1]) / float(p[3])])


func _exit_tree() -> void:
	_quit = true
	# tråden kan sitta i ett blockerande läs av stdin; processen avslutas ändå
