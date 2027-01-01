extends Node
## Skott utifrån, rad för rad på stdin (en skjutbana, en testrigg): spelet vet inget om var skotten kommer ifrån.
## På med --stdin-shots. Protokoll (ASCII, en rad per meddelande):
##   SHOT <t> [ålder_s]             ett skott hördes (för ålder_s sekunder sedan): bilden fryses (allt står still) i
##                                  FREEZE_S sekunder och visar bilden som syntes REWIND_S före skottet, så att den
##                                  som letar efter hålet i duken ser samma bild före och efter skottet (bara hålet skiljer)
##   HIT <x> <y> <w> <h> [id] [sim]  träff i punkten (x, y) på en yta w x h (t.ex. skjutbanans spelyta 760 x 580);
##                                  läggs i kö medan bilden är fryst och skjuts när den släpper
##   FREEZE <s>                     sätter frysningens längd
##   REWIND <s>                     hur långt före skottet den frysta bilden är tagen (0 = bilden när skottet kom fram)
##   BLEND <s>                      frysbilden som medelvärdet av bilderna inom +-s/2 kring REWIND (0 = en bild):
##                                  värdens kamera jämför med flera bilder före skottet (skjutbanan: 3 bilder över
##                                  ca 80 ms); ett medelvärde ligger alltid mellan dem, så en fiende som gick blir
##                                  inget mörkt "hål" i jämförelsen
##   KEY <namn>                     en tangent från värden (LEFT, RIGHT, UP, DOWN, ENTER, SPACE, R, ...), när
##                                  värdens fönster har tangentbordet och WorldScripts fönster bara visar bilden
##   DOT <x> <y> <w> <h> [r] [d]    ett mörkt testhål (värdens projicerade provskott) som ligger kvar överst, över
##                                  frysbilden, som ett hål i duken; r i värdens bildpunkter (2,4), d hur mörkt
##                                  (0-1: andelen svart över bilden, som värdens graderade provhål; utan d helmörkt)
##   DOTS CLEAR                     tar bort testhålen ("lappa tavlan")
##   MISS [id]                      ett skott som inte träffade något av spelets mål (värden avgjorde det, t.ex.
##                                  skjutbanans objektfråga mot REGIONS): spelet räknar en bom, världen skjuts inte
##   LAG <s>                        projektorns visningsfördröjning (0,05): en träff efter SHOT prövas mot spelets läge
##                                  när skottet gick (SHOT:s ålder + LAG), för spel med rörliga mål (spelets intercept)
##   HIT ... near=<mål-id>          (sist på raden) hålet ligger inne i det målets ruta (REGIONS): spelet med
##                                  set_near_target() tar det målet om strålen går nära det
##   MARK x y w h / MARKS CLEAR     hårkors på en punkt (värdens hålkontroll: där kameran ser ett hål i duken)
##   SCAN 1 <frö> / SCAN 0          värden söker hålen (t.ex. skjutbanans grå skanningsrand ovanpå fönstret): den
##                                  frysta bilden blir ett pausat VHS-band (olika för varje frö), en paussymbol i
##                                  högra hörnet och ett lågt knaster; bara utseende, bilden under ändras inte annars
##   HOLD <s>                       frysningen står kvar minst så här länge till (medan värden söker)
##   QUIT                           avslutar
##   LEAN <v>                       skyttens lutning -1..1 (Kinect); [WS] PAUSE board / PATCH light / RESUME board: pausen mellan banorna
## Svar på stdout: "[WS] READY", "[WS] HIT <id> <träffat> <u>,<v>" (punkten som andel av fönstret), "[WS] FROZEN <t>",
## "[WS] THAWED" (fler i docs/host-protocol.md).
## "[WS] REGIONS <w> <h> <n> [<id> <x> <y> <bredd> <höjd>]...": spelets mål som syns och kan träffas nu (spel med
## regions(), t.ex. skjutprylar), i fönstrets bildpunkter (w x h); skrivs när de ändras, n = 0 när inga finns.
## Värden kan låta sin hålsökning leta där först; en träff kommer ändå som HIT.
## Ingen nätverkstrafik: bara processens egna strömmar (kontraktet: inget nätverk i spelaren).

var main: Node = null
var freeze_s := 1.4
## Bilden före skottet (som skjutbanans skyttegrav: REWIND_S 0,28 s, samma som ballongspelets hit_freeze)
var rewind_s := 0.28
## Projektorns visningsfördröjning: skytten siktar på bilden som syns, ritad så här länge före skottet.
var lag_s := 0.05
var _shot_age := 0.0 # senaste SHOT:s ålder (tid från smällen till att den kom fram)
const RING_S := 0.9
const RING_STEP_S := 0.03
var _ring: Array = [] # [klocka, Image, kamerans Transform3D eller null]
var _last_grab := -1.0
var _layer: CanvasLayer = null
var _still: TextureRect = null
var blend_s := 0.0
var _blend: Array[TextureRect] = [] # fler sparade bilder ovanpå _still, med andel 1/(i+1): tillsammans medelvärdet
var _dots: Array[Vector4] = [] # testhål: x, y, värdens bredd, höjd
var _dot_r: Array[float] = []
var _dot_d: Array[float] = [] # hur mörkt (0-1, svart med den andelen över bilden, som värdens); -1 = helmörkt (8, 8, 8)
var _dot_t: Array[float] = [] # när testhålet kom (klockan)
var _marks: Array[Vector4] = [] # hårkors (MARK): x, y, värdens bredd, höjd
## Den frysta bildens äldsta sparade bild (klockan): testhål som fanns då finns redan i den (bildkopian tar hela
## fönstret, testhålen också) och ritas inte en gång till, annars blir ett halvgenomskinligt hål mörkare vid varje
## frysning och ser ut som ett nytt hål (NATTRONDEN 2026-12-30: gamla graderade prickar blev kandidater i varje skott)
var _still_t := -1.0
var _dot_ctl: Control = null
var _slots: Array[RID] = [] # texturer på grafikkortet (ringen)
var _slot_t: Array[float] = []
var _next_slot := 0
var _slot_w := 0
var _slot_h := 0
var grab_ms := 0.0 # senaste bildkopians tid (mätning)
var _thread: Thread = null
var _mutex := Mutex.new()
var _lines: PackedStringArray = []
var _pending: Array = [] # [x, y, w, h, id, sim]
var _frozen_until := -1.0
var _clock := 0.0
var _quit := false
var _said_playable := false
var _regions_line := ""
var _regions_t := 0.0
## Lutning från värden (LEAN v, -1 vänster .. 1 höger; t.ex. Kinect): spelet läser lean och hur färsk den är.
var lean := 0.0
var lean_at := -100.0
## Kamerans läge för varje sparad bild: träffen räknas från där kameran stod när skottet gick (smällens ålder, som
## spelets fiender), inte där den står när träffen kommer (kameran kan röra sig: rälsspel, lutning).
var _slot_cam: Array = []
var _freeze_clock := 0.0
# skanningens utseende (SCAN): VHS-lagret, paussymbolen och knastret
## inget grönt sken (Jimmy 2026-12-30: "räcker med vhs blur och pause"): nästan neutrala toner, lite olika varje gång
const SCAN_TINTS := [Vector3(1.0, 1.0, 1.0), Vector3(0.97, 0.99, 1.04), Vector3(1.04, 1.0, 0.95), Vector3(0.95, 0.95, 0.95)]
var _scan_on := false
var _scan_until := -1.0
var _scan_rng := RandomNumberGenerator.new()
var _fx: ColorRect = null
var _fx_mat: ShaderMaterial = null
var _pause_ctl: Control = null
var _crackle: AudioStreamPlayer = null
var _crackle_pb: AudioStreamGeneratorPlayback = null
var _blip_left := 0
var _blip_f := 1000.0
var _burst := 0.0
var _hiss := 0.0
var scan_db := -20.0


func setup(main_node: Node) -> void:
	main = main_node
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 128 # över färglagret: den sparade bilden har redan färglagret i sig
	_still = TextureRect.new()
	_still.set_anchors_preset(Control.PRESET_FULL_RECT)
	_still.stretch_mode = TextureRect.STRETCH_SCALE
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still.visible = false
	_layer.add_child(_still)
	add_child(_layer)
	var fl := CanvasLayer.new()
	fl.layer = 129 # skanningen: över frysbilden, under testhålen
	_fx = ColorRect.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_mat = ShaderMaterial.new()
	_fx_mat.shader = load("res://engine/presentation/shaders/scan_vhs.gdshader") as Shader
	_fx.material = _fx_mat
	_fx.visible = false
	fl.add_child(_fx)
	_pause_ctl = Control.new()
	_pause_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_ctl.draw.connect(_draw_pause)
	_pause_ctl.visible = false
	fl.add_child(_pause_ctl)
	add_child(fl)
	var dl := CanvasLayer.new()
	dl.layer = 130 # över frysbilden, skanningen och färglagret: ett hål i duken syns alltid
	_dot_ctl = Control.new()
	_dot_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dot_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot_ctl.draw.connect(_draw_dots)
	dl.add_child(_dot_ctl)
	add_child(dl)
	# --still: inga ständiga animationer (tv-bilden, ögon, flytande text) för en värd vars kamera ser rörelse som hål.
	# Standard är levande bild: frysningen med bakåtspolning gör att kameran ser samma bild före och efter skottet.
	RenderingServer.global_shader_parameter_set("ws_still", 1.0 if "--still" in OS.get_cmdline_user_args() else 0.0)
	_thread = Thread.new()
	_thread.start(_read_loop)
	print("[WS] READY")


func _read_loop() -> void:
	var empties := 0
	while not _quit:
		var s := OS.read_string_from_stdin(4096)
		if s == "":
			# läsningen blockerar tills det kommer något: tomt betyder att röret stängts (värden dog, kraschade eller
			# avbröts). Då avslutar vi som vid QUIT, annars blir fönstret (alltid överst, utan ram) kvar över skärmen.
			empties += 1
			if empties >= 3 and OS.get_stdin_type() in [OS.STD_HANDLE_PIPE, OS.STD_HANDLE_FILE]:
				_mutex.lock()
				_lines.append("QUIT")
				_mutex.unlock()
				return
			OS.delay_msec(5)
			continue
		empties = 0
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
	if _scan_on:
		if _clock >= _scan_until:
			_scan(false)
		else:
			_pause_ctl.queue_redraw()
			_feed_crackle()
	if _frozen_until < 0.0 and rewind_s > 0.0 and _clock - _last_grab >= RING_STEP_S and DisplayServer.get_name() != "headless":
		_grab()
	var ready := _playable()
	if ready and not _said_playable:
		_said_playable = true
		print("[WS] PLAYABLE")
	elif not ready:
		_said_playable = false
	if _frozen_until < 0.0 and _clock - _regions_t >= 0.1:
		_regions_t = _clock
		_say_regions()
	# träffar som kommer medan banan laddar (eller byggs om) väntar tills det går att skjuta
	if _frozen_until < 0.0 and not _pending.is_empty() and ready:
		var p: Array = _pending.pop_front()
		_fire(p)


## Spelets mål (regions()) till värden när de ändrats; avrundat till hela bildpunkter så att små skakningar inte
## ger nya rader.
func _say_regions() -> void:
	var g: Node = main.get("game") if main != null else null
	if g == null or not g.has_method("regions"):
		return
	var vs := get_viewport().get_visible_rect().size
	var rs: Array = g.call("regions")
	var parts := PackedStringArray()
	for it: Array in rs:
		var r: Rect2 = it[1]
		parts.append("%s %d %d %d %d" % [String(it[0]).replace(" ", "_"), int(r.position.x), int(r.position.y), int(ceil(r.size.x)), int(ceil(r.size.y))])
	var ln := "%d %d %d %s" % [int(vs.x), int(vs.y), parts.size(), " ".join(parts)]
	if ln != _regions_line:
		_regions_line = ln
		print("[WS] REGIONS " + ln.strip_edges())


## Ett meddelande (även för tester utan stdin).
func handle(ln: String) -> void:
	var a := ln.split(" ", false)
	if a.is_empty():
		return
	match a[0]:
		"SHOT":
			_shot_age = clampf(float(a[2]), 0.0, 0.5) if a.size() > 2 else 0.0
			_freeze(float(a[1]) if a.size() > 1 else 0.0, _shot_age)
		"HIT":
			if a.size() >= 5:
				# hur länge sedan skottet gick när spelet tar träffen (bilden står still under frysningen): bara
				# efter SHOT; en träff utan SHOT (simulerad) gäller spelet som det är
				var age := _shot_age + lag_s if _frozen_until > 0.0 else 0.0
				_pending.append([float(a[1]), float(a[2]), maxf(float(a[3]), 1.0), maxf(float(a[4]), 1.0),
					a[5] if a.size() > 5 else "", a.size() > 6 and a[6] == "1", age, false,
					_cam_at(_freeze_clock - age) if _frozen_until > 0.0 else null,
					_near_arg(a)])
		"MISS":
			# värden vet att skottet gick men att det inte träffade något mål (skjutbanans objektfråga): spelet
			# räknar skottet (en bom) utan att världen skjuts någonstans
			_pending.append([-1.0, -1.0, 1.0, 1.0, a[1] if a.size() > 1 else "", false, 0.0, true])
		"LAG":
			if a.size() > 1:
				lag_s = clampf(float(a[1]), 0.0, 0.5)
		"FREEZE":
			if a.size() > 1:
				freeze_s = clampf(float(a[1]), 0.0, 5.0)
		"BLEND":
			if a.size() > 1:
				blend_s = clampf(float(a[1]), 0.0, 0.3)
		"REWIND":
			if a.size() > 1:
				rewind_s = clampf(float(a[1]), 0.0, RING_S - 0.05)
		"KEY":
			if a.size() > 1:
				_key(a[1])
		"LEAN":
			if a.size() > 1:
				lean = clampf(float(a[1]), -1.0, 1.0)
				lean_at = _clock
		"DOT":
			if a.size() >= 5:
				_dots.append(Vector4(float(a[1]), float(a[2]), maxf(float(a[3]), 1.0), maxf(float(a[4]), 1.0)))
				_dot_r.append(float(a[5]) if a.size() > 5 else 2.4)
				_dot_d.append(clampf(float(a[6]), 0.0, 1.0) if a.size() > 6 else -1.0)
				_dot_t.append(_clock)
				_dot_ctl.queue_redraw()
				print("[WS] DOTS %d" % _dots.size())
		"DOTS":
			_dots.clear()
			_dot_r.clear()
			_dot_d.clear()
			_dot_t.clear()
			_dot_ctl.queue_redraw()
			print("[WS] DOTS 0")
		"MARK":
			if a.size() >= 5:
				_marks.append(Vector4(float(a[1]), float(a[2]), maxf(float(a[3]), 1.0), maxf(float(a[4]), 1.0)))
				_dot_ctl.queue_redraw()
		"MARKS":
			_marks.clear()
			_dot_ctl.queue_redraw()
		"SCAN":
			_scan(a.size() > 1 and a[1] == "1", int(a[2]) if a.size() > 2 else 0)
		"HOLD":
			if a.size() > 1 and _frozen_until > 0.0:
				_frozen_until = maxf(_frozen_until, _clock + clampf(float(a[1]), 0.0, 3.0))
		"QUIT":
			_quit = true
			get_tree().quit()


func _draw_dots() -> void:
	var size := _dot_ctl.size
	for m: Vector4 in _marks:
		var c := Vector2(m.x / m.z * size.x, m.y / m.w * size.y)
		var r := size.y * 0.035
		for col: Array in [[Color(0, 0, 0, 0.9), 5.0], [Color(1.0, 0.15, 0.1), 2.0]]:
			_dot_ctl.draw_line(c - Vector2(r, 0), c - Vector2(r * 0.3, 0), col[0], col[1])
			_dot_ctl.draw_line(c + Vector2(r * 0.3, 0), c + Vector2(r, 0), col[0], col[1])
			_dot_ctl.draw_line(c - Vector2(0, r), c - Vector2(0, r * 0.3), col[0], col[1])
			_dot_ctl.draw_line(c + Vector2(0, r * 0.3), c + Vector2(0, r), col[0], col[1])
			_dot_ctl.draw_arc(c, r * 0.65, 0.0, TAU, 32, col[0], col[1])
	for i: int in _dots.size():
		if _frozen_until > 0.0 and _still_t > -50.0 and _dot_t[i] < _still_t - 0.05:
			continue # finns redan i frysbilden
		var d: Vector4 = _dots[i]
		var k := size.x / d.z
		_dot_ctl.draw_circle(Vector2(d.x / d.z * size.x, d.y / d.w * size.y), maxf(_dot_r[i] * k, 1.0), Color8(8, 8, 8) if _dot_d[i] < 0.0 else Color(0, 0, 0, _dot_d[i]))


## Skanningens utseende på/av. Fröet väljer ton, ränder och oskärpa: olika varje gång, men samma frö = samma bild.
func _scan(on: bool, seed: int = 0) -> void:
	if on:
		_scan_rng.seed = seed
		_fx_mat.set_shader_parameter("seed", float(seed % 1000))
		_fx_mat.set_shader_parameter("tint", SCAN_TINTS[_scan_rng.randi() % SCAN_TINTS.size()])
		_fx_mat.set_shader_parameter("stripes", _scan_rng.randf_range(0.08, 0.3))
		_fx_mat.set_shader_parameter("shift", _scan_rng.randf_range(0.015, 0.06))
		_fx_mat.set_shader_parameter("blur", _scan_rng.randf_range(0.6, 2.0))
		_fx_mat.set_shader_parameter("lines", _scan_rng.randf_range(0.12, 0.35))
		_fx_mat.set_shader_parameter("on", 1.0)
		_scan_until = _clock + 6.0 # värden säger SCAN 0; annars slocknar den själv
		if not _scan_on:
			_start_crackle()
	elif _crackle != null:
		_crackle.stop()
	_scan_on = on
	_fx.visible = on
	_pause_ctl.visible = on


func _draw_pause() -> void:
	var sz := _pause_ctl.size
	var h := sz.y * 0.12
	var w := h * 0.32
	var jx := (_scan_rng.randf() - 0.5) * 3.0 if fmod(_clock, 0.5) < 0.06 else 0.0 # bandet hoppar ibland
	var x := sz.x - h * 0.55 - w * 2.4 + jx
	var y := h * 0.45
	for i: int in 2:
		var r := Rect2(x + i * w * 1.4, y, w, h)
		_pause_ctl.draw_rect(r.grow(3.0), Color(0, 0, 0, 0.85))
		_pause_ctl.draw_rect(r, Color(0.95, 0.97, 0.95))


## Lågt VHS-knaster medan skanningen pågår: sus, mjuka blipp och små sprak (genererat, ingen ljudfil). Inga hårda
## klick: värdens ljudtoppsdetektor ska inte tro att det är ett skott.
func _start_crackle() -> void:
	if _crackle == null:
		_crackle = AudioStreamPlayer.new()
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = 22050.0
		gen.buffer_length = 0.2
		_crackle.stream = gen
		add_child(_crackle)
	_crackle.volume_db = scan_db
	_crackle.play()
	_crackle_pb = _crackle.get_stream_playback() as AudioStreamGeneratorPlayback
	_blip_left = 0
	_burst = 0.0


func _feed_crackle() -> void:
	if _crackle_pb == null or not _crackle.playing:
		return
	var n := _crackle_pb.get_frames_available()
	var sr := 22050.0
	for i: int in n:
		_hiss = _hiss * 0.85 + _scan_rng.randf_range(-1.0, 1.0) * 0.15 # mörkt sus
		var v := _hiss * 0.18
		if _blip_left <= 0 and _scan_rng.randf() < 1.2 / sr:
			_blip_left = int(sr * _scan_rng.randf_range(0.03, 0.07))
			_blip_f = _scan_rng.randf_range(700.0, 1500.0)
		if _blip_left > 0:
			var k := float(_blip_left) / (sr * 0.05)
			v += sin(float(_blip_left) * TAU * _blip_f / sr) * 0.12 * clampf(minf(k, 1.0 - k + 0.4), 0.0, 1.0)
			_blip_left -= 1
		if _scan_rng.randf() < 9.0 / sr:
			_burst = _scan_rng.randf_range(0.1, 0.25)
		if _burst > 0.002:
			v += _scan_rng.randf_range(-1.0, 1.0) * _burst
			_burst *= 0.993
		_crackle_pb.push_frame(Vector2(v, v))


## near=<mål-id> var som helst efter koordinaterna (förr bara som 8:e ord, så id och sim måste ha stått före)
static func _near_arg(a: PackedStringArray) -> String:
	for i in range(5, a.size()):
		if a[i].begins_with("near="):
			return a[i].trim_prefix("near=")
	return ""


func _key(name: String) -> void:
	var names := {"LEFT": KEY_LEFT, "RIGHT": KEY_RIGHT, "UP": KEY_UP, "DOWN": KEY_DOWN, "ENTER": KEY_ENTER,
		"SPACE": KEY_SPACE, "TAB": KEY_TAB, "BACKSPACE": KEY_BACKSPACE}
	var code: int = int(names.get(name.to_upper(), OS.find_keycode_from_string(name)))
	if code == KEY_NONE:
		return
	# trycks nu, släpps nästa bildruta (släpps den i samma bildruta missar is_action_just_pressed den ibland)
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code as Key
		ev.physical_keycode = code as Key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		if pressed:
			# (1/1 kväll) två bildrutor: trycket kom efter spelets _process i den här, annars såg spelet det aldrig
			await get_tree().process_frame
			await get_tree().process_frame


func _playable() -> bool:
	if main == null:
		return false
	var b: Variant = main.get("breakables")
	if b == null or not is_instance_valid(b as Object):
		return false
	return not (b as Object).has_method("is_ready") or bool((b as Object).call("is_ready"))


func _freeze(t: float, age: float = 0.0) -> void:
	if freeze_s <= 0.0:
		return
	if _frozen_until < 0.0:
		get_tree().paused = true
		_freeze_clock = _clock
		var shown := _rewound(_clock - age - rewind_s)
		if _dot_ctl != null:
			_dot_ctl.queue_redraw()
		print("[WS] FROZEN %.3f at %d rewind %.0f ms (bildkopia %.1f ms)" % [t, Time.get_ticks_msec(), shown * 1000.0, grab_ms])
	_frozen_until = _clock + freeze_s


## Visar den sparade bild som är närmast klockslaget; ger hur gammal den är (0 = ingen, levande bild).
func _rewound(at: float) -> float:
	if rewind_s <= 0.0:
		return 0.0
	if not _slots.is_empty():
		var bk := -1
		for i: int in _slots.size():
			if float(_slot_t[i]) > -50.0 and (bk < 0 or absf(float(_slot_t[i]) - at) < absf(float(_slot_t[bk]) - at)):
				bk = i
		if bk < 0:
			return 0.0
		var picks: Array = [bk]
		if blend_s > 0.0:
			picks.clear()
			for i: int in _slots.size():
				if float(_slot_t[i]) > -50.0 and absf(float(_slot_t[i]) - at) <= blend_s * 0.5 + 0.001:
					picks.append(i)
			if picks.is_empty():
				picks = [bk]
		_still_t = 1e9
		for i: int in picks:
			_still_t = minf(_still_t, float(_slot_t[i]))
		var texs: Array = []
		for i: int in picks:
			var t := Texture2DRD.new()
			t.texture_rd_rid = _slots[i]
			texs.append(t)
		_show(texs)
		if OS.has_environment("WS_REWIND_PNG"): # felsökning: den frysta bilden som fil (väntar in kortet)
			var data := RenderingServer.get_rendering_device().texture_get_data(_slots[bk] as RID, 0)
			Image.create_from_data(_slot_w, _slot_h, false, Image.FORMAT_RGBA8, data).save_png(OS.get_environment("WS_REWIND_PNG"))
		return _clock - float(_slot_t[bk])
	if _ring.is_empty():
		return 0.0
	var best: Array = _ring[0]
	for r: Array in _ring:
		if absf(float(r[0]) - at) < absf(float(best[0]) - at):
			best = r
	_still.texture = ImageTexture.create_from_image(best[1] as Image)
	_still_t = float(best[0])
	if OS.has_environment("WS_REWIND_PNG"): # felsökning: den frysta bilden som fil
		(best[1] as Image).save_png(OS.get_environment("WS_REWIND_PNG"))
	_still.visible = true
	return _clock - float(best[0])


## Visar bilderna ovanpå varandra: den första hel, nummer i (från 0) med andelen 1/(i+1), vilket ger medelvärdet.
func _show(texs: Array) -> void:
	_still.texture = texs[0]
	_still.visible = true
	while _blend.size() < texs.size() - 1:
		var tr := TextureRect.new()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_still.add_child(tr)
		_blend.append(tr)
	for i: int in _blend.size():
		var on := i + 1 < texs.size()
		_blend[i].visible = on
		_blend[i].texture = texs[i + 1] if on else null
		_blend[i].modulate = Color(1, 1, 1, 1.0 / float(i + 2))


## Kopierar den visade bilden till ringen (var 30:e ms, 0,9 s bakåt) helt på grafikkortet: en ring av texturer,
## texture_copy på renderingstråden, ingen tillbakaläsning (get_image väntade in kortet, ~17 ms; asynkron
## tillbakaläsning gav ändå ryck). Utan RenderingDevice (OpenGL): get_image.
func _grab() -> void:
	var t0 := Time.get_ticks_usec()
	_last_grab = _clock
	var rd := RenderingServer.get_rendering_device()
	if rd == null:
		var img := get_viewport().get_texture().get_image()
		if img != null:
			_keep(_clock, img, _cam_xf())
		grab_ms = float(Time.get_ticks_usec() - t0) / 1000.0
		return
	var src := RenderingServer.texture_get_rd_texture(get_viewport().get_texture().get_rid())
	if not src.is_valid():
		return
	var fmt: RDTextureFormat = rd.texture_get_format(src)
	if _slots.is_empty() or _slot_w != int(fmt.width) or _slot_h != int(fmt.height):
		_free_slots()
		_slot_w = int(fmt.width)
		_slot_h = int(fmt.height)
		var f := RDTextureFormat.new()
		f.width = fmt.width
		f.height = fmt.height
		f.format = fmt.format
		f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		for i: int in int(ceil(RING_S / RING_STEP_S)) + 2:
			var t := rd.texture_create(f, RDTextureView.new())
			if not t.is_valid():
				_free_slots()
				return
			_slots.append(t)
			_slot_t.append(-100.0)
			_slot_cam.append(null)
	var k := _next_slot
	_next_slot = (_next_slot + 1) % _slots.size()
	_slot_t[k] = _clock
	_slot_cam[k] = _cam_xf()
	RenderingServer.call_on_render_thread(_copy.bind(src, _slots[k] as RID, _slot_w, _slot_h))
	grab_ms = float(Time.get_ticks_usec() - t0) / 1000.0


func _cam_xf() -> Variant:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_transform if cam != null else null


## Kamerans läge vid klockslaget (den sparade bild som är närmast); null utan sparade bilder.
func _cam_at(at: float) -> Variant:
	var best: Variant = null
	var bd := INF
	for i: int in mini(_slot_t.size(), _slot_cam.size()):
		if float(_slot_t[i]) > -50.0 and _slot_cam[i] != null and absf(float(_slot_t[i]) - at) < bd:
			bd = absf(float(_slot_t[i]) - at)
			best = _slot_cam[i]
	for r: Array in _ring:
		if r.size() > 2 and r[2] != null and absf(float(r[0]) - at) < bd:
			bd = absf(float(r[0]) - at)
			best = r[2]
	return best


func _copy(src: RID, dst: RID, w: int, h: int) -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd != null and src.is_valid() and dst.is_valid():
		rd.texture_copy(src, dst, Vector3.ZERO, Vector3.ZERO, Vector3(w, h, 1), 0, 0, 0, 0)


func _free_slots() -> void:
	var rd := RenderingServer.get_rendering_device()
	for t: RID in _slots:
		if rd != null and t.is_valid():
			rd.free_rid(t)
	_slots.clear()
	_slot_t.clear()
	_slot_cam.clear()
	_next_slot = 0


func _keep(at: float, img: Image, xf: Variant = null) -> void:
	_ring.append([at, img, xf])
	while not _ring.is_empty() and _clock - float((_ring[0] as Array)[0]) > RING_S:
		_ring.pop_front()


func _thaw() -> void:
	if _scan_on:
		_scan(false)
	_frozen_until = -1.0
	_still_t = -1.0
	if _dot_ctl != null:
		_dot_ctl.queue_redraw()
	get_tree().paused = false
	_still.visible = false
	_still.texture = null
	for tr: TextureRect in _blend:
		tr.visible = false
		tr.texture = null
	_ring.clear() # bilderna före frysningen hör inte till nästa skott
	for i: int in _slot_t.size():
		_slot_t[i] = -100.0
	print("[WS] THAWED")


func _fire(p: Array) -> void:
	if main == null or not main.has_method("shoot_at"):
		return
	if p.size() > 7 and bool(p[7]):
		# som main.shoot_at: click() bara när spelet säger att det inte går att skjuta nu
		var g: Node = main.get("game")
		if g != null and g.has_method("can_shoot") and not bool(g.call("can_shoot")):
			if g.has_method("click"):
				g.call("click")
		elif g != null and g.has_method("shot"):
			g.call("shot", {})
		print("[WS] MISS %s" % String(p[4]))
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	var screen := Vector2(float(p[0]) / float(p[2]) * size.x, float(p[1]) / float(p[3]) * size.y)
	# kameran där den stod när skottet gick (bara för strålen; spelet flyttar den igen nästa bildruta)
	var cam := get_viewport().get_camera_3d()
	var live: Variant = null
	if cam != null and p.size() > 8 and p[8] != null:
		live = cam.global_transform
		cam.global_transform = p[8]
	# värden vet att hålet ligger inne i ett av spelets mål (REGIONS-id) men punkten kan ligga strax utanför kroppen
	# (hålet syns svagt, målets ruta är större än kroppen): spelet får välja det målet om strålen går nära
	var g2: Node = main.get("game")
	var near := String(p[9]) if p.size() > 9 else ""
	if g2 != null and g2.has_method("set_near_target"):
		g2.call("set_near_target", near)
	# --loud-shots: skottet låter (en visning utan riktigt gevär); annars tyst, det har redan smällt på banan
	var hit: Dictionary = main.call("shoot_at", screen, not OS.get_cmdline_user_args().has("--loud-shots"), float(p[6]) if p.size() > 6 else 0.0)
	if g2 != null and g2.has_method("set_near_target"):
		g2.call("set_near_target", "")
	if live != null:
		cam.global_transform = live
	var what := "-"
	if not hit.is_empty():
		what = "%s/%s" % [String(hit.get("kind", "")), String(hit.get("material", ""))]
	print("[WS] HIT %s %s %.3f,%.3f" % [String(p[4]), what, float(p[0]) / float(p[2]), float(p[1]) / float(p[3])])


func _exit_tree() -> void:
	_quit = true
	if _still != null:
		_still.texture = null # (utan setup(), t.ex. i testerna, finns ingen frysbild)
	_free_slots()
	# tråden kan sitta i ett blockerande läs av stdin; processen avslutas ändå
