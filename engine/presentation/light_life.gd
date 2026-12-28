extends CanvasLayer
## Levande ljus (presentation, av som standard; demots player.light_life slår på det):
##   clouds: moln som drar förbi: solen och fönsterljuset (gruppen ws_window_light) blir mjukt starkare och
##           svagare med några procent över en halv minut, så att en stillastående vy inte blir en stillbild
##   flare:  linsreflexer från lampor (gruppen ws_lamp_light) och fönster i bild: en mjuk gloria runt ljuskällan och
##           några svaga ringar längs linjen mot bildens mitt; skyms när något står framför (breakables.pick)
## demo.json: "player": {"light_life": {"clouds": 0.12, "flare": 0.5}}
## Med --still (värdens stillbild) står allt still: inga moln, ingen glimt i reflexerna.

const CHECK_S := 0.25   # hur ofta det prövas om en ljuskälla syns (en stråle per källa)
const MAX_SOURCES := 10
const GHOSTS := [[-0.35, 0.22, Color(1.0, 0.85, 0.6)], [0.35, 0.12, Color(0.7, 0.85, 1.0)],
	[0.7, 0.18, Color(1.0, 0.75, 0.85)], [1.25, 0.1, Color(0.8, 1.0, 0.8)]]

var clouds := 0.0
var flare := 0.0
var main: Node = null
var _t := 0.0
var _check := 0.0
var _sun_base := -1.0
var _sun_last := 1.0
var _sources: Array = [] # [skärmpunkt, styrka 0..1 (tonas), mål 0..1, radie px, färg, ljusets id, vikt, världspunkt]
var _seen := {} # ljusets id -> 1 syns, 0 skymt (en stråle per bildruta, i tur och ordning)
var _probe_i := 0
var _ctl: Control = null
var _still := false


func setup(main_node: Node, cfg: Dictionary) -> void:
	main = main_node
	clouds = clampf(float(cfg.get("clouds", 0.0)), 0.0, 0.5)
	flare = clampf(float(cfg.get("flare", 0.0)), 0.0, 1.0)
	_still = "--still" in OS.get_cmdline_user_args()
	layer = 126 # under färglagret (127) och frysbilden (128): frysbilden är en kopia av hela bilden, reflexerna med
	_ctl = Control.new()
	_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_ctl.material = mat
	_ctl.draw.connect(_draw_flares)
	add_child(_ctl)


func _process(delta: float) -> void:
	_t += delta
	if clouds > 0.0 and not _still:
		_clouds()
	if flare > 0.0:
		_check -= delta
		if _check <= 0.0:
			_check = CHECK_S
			_find_sources()
		_probe_one()
		for s: Array in _sources:
			s[2] = float(_seen.get(s[5], 0.0)) * float(s[6])
			s[1] = move_toward(float(s[1]), float(s[2]), delta * 3.0)
		_ctl.queue_redraw()


## Molnfaktorn: mjuk, långsam, aldrig periodisk på ett sätt som syns (tre sinusar med olika perioder).
func cloud_factor(t: float) -> float:
	var n := 0.5 + 0.5 * (0.55 * sin(t * 0.21) + 0.3 * sin(t * 0.077 + 1.3) + 0.15 * sin(t * 0.53 + 0.4))
	return 1.0 - clouds * n


func _clouds() -> void:
	var f := cloud_factor(_t)
	var sun: Variant = main.get("sun")
	if sun != null and is_instance_valid(sun as Object):
		var sl: DirectionalLight3D = sun
		# någon annan (stämningar, väder) kan ha satt solen: då är det den nya grundnivån
		if _sun_base < 0.0 or absf(sl.light_energy - _sun_base * _sun_last) > 0.001:
			_sun_base = sl.light_energy
		sl.light_energy = _sun_base * f
		_sun_last = f
	for n: Node in get_tree().get_nodes_in_group("ws_window_light"):
		var l: Light3D = n
		if not l.has_meta("ws_base_energy"):
			l.set_meta("ws_base_energy", l.light_energy)
		l.light_energy = float(l.get_meta("ws_base_energy")) * f


func _find_sources() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var size := get_viewport().get_visible_rect().size
	var cands: Array = []
	for n: Node in get_tree().get_nodes_in_group("ws_lamp_light"):
		var l: Light3D = n
		if l.is_visible_in_tree():
			cands.append([l.global_position, 1.0, Color(1.0, 0.86, 0.66), l])
	for n: Node in get_tree().get_nodes_in_group("ws_window_light"):
		var l: Light3D = n
		if l.is_visible_in_tree():
			# fönstrets mitt: ljuset sitter strax under överstycket och lyser inåt; glasets mitt ligger bakom och under
			var out := -l.global_transform.basis.z
			out.y = 0.0
			cands.append([l.global_position - out.normalized() * 0.15 + Vector3(0, -0.55, 0), 0.6, Color(0.85, 0.92, 1.0), l])
	var found: Array = []
	for c: Array in cands:
		var p: Vector3 = c[0]
		if cam.is_position_behind(p):
			continue
		var sp := cam.unproject_position(p)
		if sp.x < -40.0 or sp.y < -40.0 or sp.x > size.x + 40.0 or sp.y > size.y + 40.0:
			continue
		var d := cam.global_position.distance_to(p)
		found.append([sp, c, d])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) < float(b[2]))
	var next: Array = []
	for k: int in mini(found.size(), MAX_SOURCES):
		var sp: Vector2 = found[k][0]
		var c: Array = found[k][1]
		var d: float = found[k][2]
		var p: Vector3 = c[0]
		var lid := (c[3] as Object).get_instance_id()
		var r := clampf(260.0 / maxf(d, 0.5), 18.0, 120.0) * float(c[1])
		var prev := 0.0
		for s: Array in _sources:
			if int(s[5]) == lid:
				prev = float(s[1])
		next.append([sp, prev, float(_seen.get(lid, 0.0)) * float(c[1]), r, c[2], lid, float(c[1]), p])
	_sources = next


## Skyms ljuskällan av något? En stråle per bildruta (aldrig alla på en gång), från ljuset mot kameran: börjar
## utanför lampans egen skärm och slutar vid kamerans närplan (på en skjutbana är duken närplanet).
func _probe_one() -> void:
	if _sources.is_empty():
		return
	var brk: Variant = main.get("breakables")
	var cam := get_viewport().get_camera_3d()
	if cam == null or brk == null or not is_instance_valid(brk as Object) or not (brk as Object).has_method("pick"):
		return
	_probe_i = (_probe_i + 1) % _sources.size()
	var s: Array = _sources[_probe_i]
	var p: Vector3 = s[7]
	var d := cam.global_position.distance_to(p)
	var back := (cam.global_position - p).normalized()
	var hit: Dictionary = (brk as Object).call("pick", p + back * 0.35, back, maxf(d - 0.35 - cam.near, 0.05))
	_seen[s[5]] = 0.0 if not hit.is_empty() else 1.0


func _draw_flares() -> void:
	var size := _ctl.size
	var centre := size * 0.5
	for i: int in _sources.size():
		var s: Array = _sources[i]
		var k: float = float(s[1]) * flare
		if k <= 0.01:
			continue
		if not _still:
			k *= 0.9 + 0.1 * sin(_t * 0.8 + float(i) * 1.7)
		var sp: Vector2 = s[0]
		var r: float = s[3]
		var col: Color = s[4]
		# gloria: mjuk, flera lager som tunnas ut utåt
		for j: int in 6:
			var f := float(j) / 6.0
			_ctl.draw_circle(sp, r * (0.25 + f * 1.1), Color(col.r, col.g, col.b, 0.05 * k * (1.0 - f)))
		# en svag stjärnglimt (horisontell strimma), som i en kameralins
		_ctl.draw_line(sp - Vector2(r * 1.8, 0), sp + Vector2(r * 1.8, 0), Color(col.r, col.g, col.b, 0.05 * k), 2.0)
		# ringar längs linjen genom bildens mitt
		var axis := centre - sp
		for g: Array in GHOSTS:
			var gp := sp + axis * (1.0 + float(g[0]))
			var gc: Color = g[2]
			_ctl.draw_circle(gp, r * float(g[1]) * 1.6, Color(gc.r, gc.g, gc.b, 0.035 * k))
