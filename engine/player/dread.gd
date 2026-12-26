extends Node
const Prof = preload("res://engine/core/prof.gd")
## Rädsla (motor): spelarens tillstånd 0..1. Stiger av händelser, mörker (lampan släckt), rumstyper (källaren)
## och närvaron av gestalter; sjunker långsamt. Ger hjärtslag och andning, ett synfält som drar ihop sig och
## pulserar, en skakigare lampa och bildfel nära en närvaro. Allt ställs in i demons player.dread:
##   {"rooms": {rumstyp: grundnivå}, "floors": {våning: grundnivå}, "event": ökning per händelse, "dark": ökning när lampan är släckt,
##    "figure_m": avstånd där en gestalt känns, "decay": per sekund, "heart": [ljud, nivå där det börjar],
##    "breath": [ljud, nivå], "breath_db": [lugn, rädd], "ring": [ljud, grundnivå där huvudvärken börjar], "glitch_m": avstånd för bildfel,
##    "fov_drop": grader, "glitch_mode": "torch" (lampan fladdrar nära en närvaro) | "stripes" (gröna ränder i bilden) | "both" | "off",
##    "cold": {"rooms": {rumstyp: kyla}, "floors": {våning: kyla}, "outdoor": kyla}: hur kallt det är (0..1); andedräkten syns
##    i kylan (signalen exhaled vid varje utandning). En händelse kan ge en köldknäpp (chill).}

const SHADER := preload("res://engine/presentation/shaders/dread.gdshader")

signal exhaled(cold: float) ## en utandning; cold = hur kallt det är just nu (0..1)

var level := 0.0
var enabled := true
var cfg: Dictionary = {}
var main: Node
var haunt: Object
var audio: Object
var rect: ColorRect
var mat: ShaderMaterial
var _beat_t := 0.0
var _beat := 0.0
var _breath_t := 2.0
var _ring_t := 6.0
var _ache := 0.0 ## sekunder kvar av huvudvärken (suddigt, synfältet drar ihop sig)
var _glitch := 0.0
var _spike := 0.0
var _base_fov := 70.0
var glitch_mode := "torch"
const GLITCH_MODES := ["torch", "stripes", "both", "off"]
var _hold := 0.0 ## håller andan (lyssnar) i så här många sekunder till
var cold := 0.0 ## hur kallt det är just nu (rummet + köldknäppar)
var _chill := 0.0 ## köldknäpp från en händelse (0..1), avtar
var _chill_s := 0.0 ## sekunder kvar av köldknäppen innan den avtar


func setup(main_node: Node, haunt_dir: Object, audio_dir: Object, config: Dictionary, layer: CanvasLayer) -> void:
	main = main_node
	haunt = haunt_dir
	audio = audio_dir
	cfg = config
	glitch_mode = String(cfg.get("glitch_mode", "torch"))
	# under --haunt-verify körs alla händelser i rad: rädslan skulle mörka kontrollbilderna
	if "--haunt-verify" in OS.get_cmdline_user_args():
		enabled = false
	if haunt != null and haunt.has_signal("fired"):
		haunt.fired.connect(_on_fired)
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	# rändernas färg: "glitch_tint": {"mul": [r,g,b], "add": [r,g,b], "cast": [r,g,b]} (standard grönt)
	var gt: Dictionary = cfg.get("glitch_tint", {})
	for k in ["mul", "add", "cast"]:
		if gt.has(k):
			var v: Array = gt[k]
			mat.set_shader_parameter("glitch_" + k, Vector3(float(v[0]), float(v[1]), float(v[2])))
	rect.material = mat
	layer.add_child(rect)
	layer.move_child(rect, 0)
	var snd: Array = []
	for k in ["heart", "breath", "ring"]:
		var v: Array = cfg.get(k, [])
		if not v.is_empty():
			snd.append(String(v[0]))
	if audio != null and not snd.is_empty():
		audio.require(snd)


## Nästa sätt att visa bildfel (tangent B). Returnerar det nya läget.
func cycle_glitch_mode() -> String:
	glitch_mode = GLITCH_MODES[(GLITCH_MODES.find(glitch_mode) + 1) % GLITCH_MODES.size()]
	return glitch_mode


## Hur mycket lampan ska fladdra av en närvaro just nu (0..1), om läget säger lampa.
func torch_glitch() -> float:
	if not enabled or not (glitch_mode in ["torch", "both"]):
		return 0.0
	return _glitch


## Håller andan en stund (stannar och lyssnar): inga andetag, sedan ett tydligare utandning.
func hold_breath(s: float) -> void:
	_hold = s
	_breath_t = s + 0.3


## En köldknäpp (händelsen "cold"): så här kallt i s sekunder, sedan avtar det sakta.
func chill(amount: float, s: float) -> void:
	_chill = maxf(_chill, clampf(amount, 0.0, 1.0))
	_chill_s = maxf(_chill_s, s)


## Något utan händelse (en rädd blick bakåt, ett ljud man inbillar sig): lite mer rädsla.
func bump(x: float) -> void:
	level = minf(1.0, level + x)


func _on_fired(_id: String, h: Dictionary) -> void:
	var band: Array = h.get("intensity", [0.3, 0.6])
	level = minf(1.0, level + float(cfg.get("event", 0.18)) * (0.5 + float(band[0])))
	_spike = 1.0 if float(band[0]) >= 0.85 else _spike


func _process(delta: float) -> void:
	Prof.begin("dread")
	_process_body(delta)
	Prof.end("dread")


func _process_body(delta: float) -> void:
	if main == null or rect == null:
		return
	if not enabled:
		rect.visible = false
		return
	var cam: Camera3D = main.get("cam")
	if cam == null:
		return
	var ctx: Object = main.get("ctx")
	# grundnivå: rummet
	var base := 0.0
	if ctx != null and ctx.get("structure") != null:
		var feet := cam.global_position - Vector3(0, 1.6, 0)
		var room: Dictionary = ctx.structure.room_near(feet.x, feet.z, feet.y + 0.9)
		var cc: Dictionary = cfg.get("cold", {})
		if room.is_empty():
			base = float(cfg.get("outdoor", 0.0))
			cold = float(cc.get("outdoor", 0.0))
		else:
			var fk := floor_key(room.get("floor", ""))
			base = maxf(float((cfg.get("rooms", {}) as Dictionary).get(String(room.get("type", "")), 0.0)),
				float((cfg.get("floors", {}) as Dictionary).get(fk, 0.0)))
			cold = maxf(float((cc.get("rooms", {}) as Dictionary).get(String(room.get("type", "")), 0.0)),
				float((cc.get("floors", {}) as Dictionary).get(fk, 0.0)))
	_chill_s = maxf(0.0, _chill_s - delta)
	if _chill_s <= 0.0:
		_chill = maxf(0.0, _chill - delta * 0.05)
	cold = maxf(cold, _chill)
	var torch: SpotLight3D = main.get("torch")
	if torch != null and torch.light_energy < 0.05:
		base += float(cfg.get("dark", 0.3))
	# gestalter nära: rädsla och bildfel
	var near := 999.0
	var near_pos := Vector3.INF
	if haunt != null and haunt.has_method("figure_positions"):
		for fp in haunt.figure_positions():
			var dd := cam.global_position.distance_to(fp)
			if dd < near:
				near = dd
				near_pos = fp
	var fm := float(cfg.get("figure_m", 10.0))
	if near < fm:
		base += 0.45 * (1.0 - near / fm)
	var target := clampf(base, 0.0, 1.0)
	if level < target:
		level = move_toward(level, target, delta * 0.35)
	else:
		level = move_toward(level, target, delta * float(cfg.get("decay", 0.025)))
	# hjärta: lub-dub, fortare med rädslan
	var heart: Array = cfg.get("heart", [])
	if not heart.is_empty() and level > float(heart[1]) and audio != null:
		_beat_t -= delta
		if _beat_t <= 0.0:
			var bpm := lerpf(70.0, 150.0, level)
			_beat_t = 60.0 / bpm
			var db := lerpf(-26.0, -8.0, level)
			audio.play_flat(String(heart[0]), db, 1.0)
			get_tree().create_timer(0.17).timeout.connect(func(): if audio != null: audio.play_flat(String(heart[0]), db - 5.0, 1.12))
			_beat = 1.0
	_beat = maxf(0.0, _beat - delta * 4.0)
	# andning: alltid svagt (man hör sig själv i tystnaden), tätare och starkare av rädsla; håller andan när man lyssnar
	var br: Array = cfg.get("breath", [])
	var hold_was := _hold
	_hold = maxf(0.0, _hold - delta)
	# (andetagen räknas även utan ljud, så att andedräkten i kylan syns i stillbilder)
	if not br.is_empty() and level >= float(br[1]) and _hold <= 0.0:
		_breath_t -= delta
		if _breath_t <= 0.0:
			_breath_t = lerpf(4.6, 1.4, level) * randf_range(0.85, 1.15)
			var bdb: Array = cfg.get("breath_db", [-24.0, -12.0])
			var release := 4.0 if hold_was > 0.0 or _breath_t < 0.0 else 0.0
			if audio != null:
				audio.play_flat(String(br[0]), lerpf(float(bdb[0]), float(bdb[1]), level) + release, randf_range(0.95, 1.12))
			# utandningen kommer en stund efter inandningens ljud
			if cold > 0.02:
				var c := cold * (1.15 if release > 0.0 else 1.0)
				get_tree().create_timer(0.55).timeout.connect(func(): exhaled.emit(c))
	# huvudvärk: på våningar/rum med hög grundnivå (källaren) ringer det i öronen då och då, och bilden blir suddig
	var rg: Array = cfg.get("ring", [])
	if not rg.is_empty() and base >= float(rg[1]) and audio != null:
		_ring_t -= delta
		if _ring_t <= 0.0:
			_ring_t = randf_range(14.0, 30.0)
			audio.play_flat(String(rg[0]), lerpf(-20.0, -10.0, level), 1.0)
			_ache = 7.0
	_ache = maxf(0.0, _ache - delta)
	# bildfel: nära en närvaro (även den man inte ser), och korta ryck när det är som värst
	var gm := float(cfg.get("glitch_m", 7.0))
	var g := 0.0
	if near < gm:
		g = 1.0 - near / gm
	_spike = maxf(0.0, _spike - delta * 1.6)
	g = maxf(g, _spike * 0.7)
	if level > 0.75 and randf() < delta * 0.4:
		_spike = 0.5
	_glitch = move_toward(_glitch, g, delta * 3.0)
	var stripes := _glitch if glitch_mode in ["stripes", "both"] else 0.0
	var bat := Vector2(0.5, 0.5)
	if near_pos != Vector3.INF and not cam.is_position_behind(near_pos + Vector3(0, 1.3, 0)):
		bat = cam.unproject_position(near_pos + Vector3(0, 1.3, 0)) / Vector2(main.get_viewport().get_visible_rect().size)
	var ache := sin(PI * clampf(1.0 - _ache / 7.0, 0.0, 1.0)) if _ache > 0.0 else 0.0
	mat.set_shader_parameter("ache", ache)
	mat.set_shader_parameter("level", maxf(level, ache * 0.7))
	mat.set_shader_parameter("beat", _beat)
	mat.set_shader_parameter("glitch", stripes)
	mat.set_shader_parameter("seed", float(Time.get_ticks_msec() % 1000))
	mat.set_shader_parameter("blur_at", bat)
	rect.visible = level > 0.01 or stripes > 0.01 or ache > 0.01
	cam.fov = _base_fov - float(cfg.get("fov_drop", 6.0)) * level


## Lampan skakar mer ju räddare man är (läggs på lampans gungning).
func shake() -> float:
	return 1.0 + level * 4.0


## Våningens nyckel i "floors": ett namn ("k") eller ett tal (JSON ger 2.0, nyckeln skrivs "2").
static func floor_key(f: Variant) -> String:
	if typeof(f) == TYPE_FLOAT and is_equal_approx(float(f), roundf(float(f))):
		return str(int(f))
	return str(f)
