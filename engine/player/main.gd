extends Node3D
## Spelaren: läser ett demo-dokument (vyer, tur, världar) och ett världsdokument,
## bygger världen i bakgrunden och låter dig gå runt. Världsdokumentet bevakas:
## spara det så byggs världen om ("game as document"). Inget innehåll är hårdkodat här.

const Catalog = preload("res://engine/core/catalog.gd")
const Schema = preload("res://engine/core/schema.gd")
const Layout = preload("res://engine/core/layout.gd")
const WorldBuilder = preload("res://engine/pipeline/world_builder.gd")
const Style = preload("res://engine/presentation/style.gd")
const SceneBuilder = preload("res://engine/presentation/scene_builder.gd")
const WallCheck = preload("res://engine/presentation/wall_check.gd")
const Structure = preload("res://engine/world/structure.gd")
const Atmosphere = preload("res://engine/presentation/atmosphere.gd")
const Prof = preload("res://engine/core/prof.gd")
const ActorSystem = preload("res://engine/actors/actor_system.gd")
const Rules = preload("res://engine/script/rules.gd")
const Camera = preload("res://engine/player/camera_rig.gd")
const RangeView = preload("res://engine/player/range_view.gd")
const AudioDirector = preload("res://engine/audio/audio_director.gd")
const HauntDirector = preload("res://engine/script/haunt_director.gd")
const Weather = preload("res://engine/presentation/weather.gd")
const Reflections = preload("res://engine/presentation/reflections.gd")
const Avatar = preload("res://engine/player/avatar.gd")
const Painter = preload("res://engine/presentation/painter.gd")
const Dread = preload("res://engine/player/dread.gd")
const Stereo = preload("res://engine/presentation/stereo.gd")
const Mood = preload("res://engine/presentation/mood.gd")
const Grade = preload("res://engine/presentation/grade.gd")
const StartMenu = preload("res://engine/player/start_menu.gd")
const Reader = preload("res://engine/player/reader.gd")
const Breakables = preload("res://engine/damage/breakables.gd")

var demo_path := "res://demos/skogen/demo.json"
var demo: Dictionary = {}
var world_path := ""
var doc: Dictionary = {}
var seed_override := ""
var season_override := ""
var time_override := ""
var weather_override := ""
var quality := 1
var quality_names: Array = []

var ctx: Object = null
var layout: Dictionary = {}
var style: Object = null
var world_root: Node3D
var actors := ActorSystem.new()
var rules := Rules.new()
var audio: Node = null
var haunt: Node = null
var weather: Node = null # regn och blixtar (byggs om med världen)
var _react_t := 0.0 # kvar av en reaktion (kameran vänder sig mot ett ljud och söker med lampan)
var _react_dur := 0.0
var _react_pos := Vector3.ZERO
var _torch_off := 0.0
var _tour_look_d := -1.0 # turens avstånd till det den tittar på (lampan riktas dit)
var _pause_kind := ""
var _bob_d := 0.0 # stegfas: ett heltal per steg (huvudgung och stegljud i takt)
var _tour_base := Vector3.ZERO
var _tour_snap := false
var _fog_base: Array = [] # dimman ute (återställs vid bygge)
var _fog_in := 0.0 # nästa turbild utan utjämning (bilder mitt i turen)
var cam: Camera3D
var _loading: CanvasLayer ## laddningsskärmen (demots loading), borta när världen är klar
var _loading_t := 0.0
var _loading_hold := 2.0
var _drop := {} ## den tappade ficklampan (torch_drop): {t, s, from, land, hit}
var _torch_body: Node3D
var stereo: MeshInstance3D ## 3D-läget (av som standard): demo.stereo {mode, disp_px, zero_m}, --stereo <läge>, tangent 3D = V
var reflections: Node3D # speglar och glas (engine/presentation/reflections.gd)
var breakables: Node3D # saker som går sönder (engine/damage/breakables.gd); på när demot har player.shoot
var _shoot_cfg: Dictionary = {} # demo.player.shoot: musen siktar, vänsterklick skjuter, högerknapp tittar
var _fresh_once := false # nästa ombyggnad återanvänder inget (reset_world)
var game: Node = null # demots spelregler (demo.game: skript med setup(main, breakables, data); frivilligt can_shoot(), click(), shot(träff), intercept(origin, riktning, ålder_s) -> träff som tar skottet före världen)
var avatar: Node3D # spelarens kropp, bara synlig i speglar
var dread: Node # rädsla: hjärta, andning, synfält, bildfel (demo.player.dread)
var _end_card: Control
var _film_seg := -1 # filmens segment (klipp, textkort, entiteter som turen flyttar)
var _film_nodes := {}
var _film_ui: Control
var _end_hold := 0.0
var painter: Node # målar graffiti, skyltar m.m. på grafikkortet efter bygget
var sun: DirectionalLight3D
var env: Environment
var ambient_k := 1.0 ## spelet kan dämpa omgivningsljuset (strömmen går); 1 = som världen säger
var hud: Label
var msg_label: Label
var hud_visible := true

var last_mtime := 0
var poll_t := 0.0
var error_msg := ""
var build_ms := 0
var layout_hash := ""
var _built_doc: Dictionary = {} ## världen som den byggdes (för turens himmel: samma värld, en annan tid på dygnet)
var _sky_style: Object = null ## turens "sky": stilen den tonar mot
var _sky_b := -1.0
var counts := {}
var stats := {}

var yaw := 0.0
var pitch := 0.0
var fly := false
var eye_y := 0.0
var cur_view := 0
var touring := false
var tour_t := 0.0
var react_free := false # true: händelsers reaktioner vänder kameran även i fri gång (verifiering)
var feet_y := 0.0 # spelarens fötter (golv, trappa eller mark)
var _torch_energy := 3.4
var _flicker_t := 40.0
var _flicker_left := 0.0
var door_nodes := {} # dörrbladets id -> Hinge-nod
var dust: GPUParticles3D = null # svävande damm, bara inomhus
var torch: SpotLight3D = null # ficklampan (demo.player.flashlight), L tänder/släcker
var _quality_cli := false # --quality gavs (annars gäller demots player.quality)
var mood_override := "" # stämning (katalogtypen mood) vald i spelet eller med --mood
var mood: Dictionary = {} # stämningen som gäller för den byggda världen
var base_player: Dictionary = {} # demots player före stämningens överskrivningar
var grade: CanvasLayer
var reader: CanvasLayer = null # läsbara föremål (E): tidningar, skyltar, intyg
var _read_hint: Label = null
var start_menu: CanvasLayer = null # demots start_menu, visas när världen är byggd första gången
var tour_name := "" # "" = demots "tour", annars en nyckel i demots "tours"

var cli := {"shot": "", "view": 0, "dump": "", "catalog": "", "bench": 0.0, "tour": false, "tour_name": ""}
var editor: RefCounted
var _edit_original: Dictionary = {}
var _edit_dirty: bool = false
var _job: Thread = null
var _job_again := false
var _stream_job: Thread = null ## laddningszonerna: noderna utanför radien byggs här medan världen visas
var _stream_world: Node3D = null ## världen som de uppskjutna noderna hör till
var menu: PanelContainer
var menu_buttons := {}


func _ready() -> void:
	var profs := Style.load_profiles()
	quality_names = profs["order"]
	quality = maxi(quality_names.find(profs["default"]), 0)
	_parse_args()
	_place_window()
	# --quit-after N: avsluta efter N sekunder (verktyg och listor som annars går tills någon stänger fönstret)
	var qa := OS.get_cmdline_user_args().find("--quit-after")
	if qa >= 0 and qa + 1 < OS.get_cmdline_user_args().size():
		get_tree().create_timer(float(OS.get_cmdline_user_args()[qa + 1]), true, false, true).timeout.connect(get_tree().quit)
	if cli["catalog"] != "":
		_dump_catalog()
		return
	if not _load_demo():
		push_error(error_msg)
		get_tree().quit(1)
		return
	_use_external_worlds()
	# en namngiven tur kan ha en egen stämning ("mood" i turen): natten börjar på natten (om inte --mood säger annat)
	var tl_name := String(cli.get("tour_name", "")) if cli["tour"] else ""
	var tli2 := OS.get_cmdline_user_args().find("--tour-list")
	if tl_name == "" and tli2 >= 0 and tli2 + 1 < OS.get_cmdline_user_args().size():
		tl_name = OS.get_cmdline_user_args()[tli2 + 1]
	if tl_name != "" and mood_override == "":
		mood_override = String(demo.get("tours", {}).get(tl_name, {}).get("mood", ""))
	if cli["dump"] != "":
		_dump_layout()
		return
	_setup_nodes()
	_setup_range_io()
	if not _load_world():
		push_error(error_msg)
		# bilder, mätningar och verktyg utan fönster väntar annars för evigt på en värld som aldrig byggs
		if cli["shot"] != "" or cli["bench"] > 0.0 or DisplayServer.get_name() == "headless":
			get_tree().quit(1)
			return
	_rebuild()
	if cli["shot"] != "":
		_do_shot()
	elif cli["bench"] > 0.0:
		_do_bench()
	elif cli["tour"]:
		_start_tour(cli["tour_name"])


func _parse_args() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		var k: String = a[i]
		var v: String = a[i + 1] if i + 1 < a.size() else ""
		match k:
			"--demo":
				demo_path = v
				i += 1
			"--world":
				world_path = v
				i += 1
			"--seed":
				seed_override = v
				i += 1
			"--time":
				time_override = v
				i += 1
			"--weather":
				weather_override = v
				i += 1
			"--mood":
				mood_override = v
				i += 1
			"--season":
				season_override = v
				i += 1
			"--quality":
				quality = clampi(int(v), 0, quality_names.size() - 1)
				_quality_cli = true
				i += 1
			"--shot":
				cli["shot"] = v
				i += 1
			"--view":
				cli["view"] = maxi(int(v) - 1, 0)
				i += 1
			"--dump-layout":
				cli["dump"] = v
				i += 1
			"--catalog":
				cli["catalog"] = v
				i += 1
			"--tour":
				cli["tour"] = true
				if v != "" and not v.begins_with("--"):
					cli["tour_name"] = v
					i += 1
			"--time-scale":
				Engine.time_scale = float(v)
				i += 1
			"--edit":
				editor = preload("res://engine/player/world_editor.gd").new()
			"--bench":
				cli["bench"] = float(v)
				i += 1
		i += 1


# ---------- dokument ----------

func _load_demo() -> bool:
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(demo_path)) != OK or typeof(j.data) != TYPE_DICTIONARY:
		error_msg = "kan inte läsa demot " + demo_path
		return false
	demo = j.data
	base_player = (demo.get("player", {}) as Dictionary).duplicate(true)
	# demots förvalda kvalitet (t.ex. "Ultra" för ett litet, detaljerat demo); --quality går före
	var dq := quality_names.find(String(base_player.get("quality", "")))
	if dq >= 0 and not _quality_cli:
		quality = dq
	if world_path == "":
		world_path = demo_path.get_base_dir().path_join(demo["worlds_dir"]).path_join(demo["start_world"])
	return true


## I en export är res:// skrivskyddat: världarna läggs ut bredvid programmet första gången.
func _use_external_worlds() -> void:
	if not OS.has_feature("template") or not world_path.begins_with("res://"):
		return
	var src := world_path.get_base_dir()
	var dir := OS.get_executable_path().get_base_dir().path_join("worlds")
	DirAccess.make_dir_recursive_absolute(dir)
	for name in DirAccess.get_files_at(src):
		if not name.ends_with(".json"):
			continue
		var ext := dir.path_join(name)
		if FileAccess.file_exists(ext):
			continue
		var f := FileAccess.open(ext, FileAccess.WRITE)
		if f == null:
			continue
		f.store_string(FileAccess.get_file_as_string(src.path_join(name)))
		f.close()
		print("WORLD skrev ", ext)
	world_path = dir.path_join(world_path.get_file())


func _world_files() -> PackedStringArray:
	var out := PackedStringArray()
	for name in DirAccess.get_files_at(world_path.get_base_dir()):
		if name.ends_with(".json"):
			out.append(name)
	out.sort()
	return out


func _next_world() -> void:
	if _edit_dirty:
		_toast("Spara ändringarna med Ctrl+S först")
		return
	var files := _world_files()
	if files.is_empty():
		return
	var i := files.find(world_path.get_file())
	var prev := world_path
	world_path = world_path.get_base_dir().path_join(files[(i + 1) % files.size()])
	if _load_world():
		seed_override = ""
		season_override = ""
		time_override = ""
		weather_override = ""
		_rebuild()
	else:
		world_path = prev


func _load_world() -> bool:
	if not FileAccess.file_exists(world_path):
		error_msg = "Hittar inte världen: " + world_path
		return false
	last_mtime = FileAccess.get_modified_time(world_path)
	var ld := WorldBuilder.load_doc(world_path)
	if ld[0] == null:
		error_msg = ld[1]
		return false
	var errs := WorldBuilder.validate(ld[0])
	if not errs.is_empty():
		error_msg = "Fel i världen: " + "; ".join(errs)
		return false
	doc = ld[0]
	if editor != null:
		_edit_original = doc.duplicate(true)
		_edit_dirty = false
		editor.reset()
	error_msg = ""
	return true


func _seasons() -> Array:
	var list: Array = Catalog.shared().of_type("season")
	list.sort_custom(func(a, b): return int(a.get("order", 0)) < int(b.get("order", 0)))
	return list


func _shots_dir() -> String:
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir().path_join("shots")
	return ProjectSettings.globalize_path("res://shots")


func _dump_layout() -> void:
	if not _load_world():
		printerr(error_msg)
		get_tree().quit(1)
		return
	var t0 := Time.get_ticks_msec()
	var res := WorldBuilder.build(doc, seed_override)
	var ms := Time.get_ticks_msec() - t0
	var lay: Dictionary = res["layout"]
	var h := Layout.layout_hash(lay)
	var f := FileAccess.open(cli["dump"], FileAccess.WRITE)
	f.store_string(JSON.stringify({"layout_hash": h, "layout": lay}, " ", false))
	f.close()
	print("LAYOUT world=%s seed=%s counts=%s hash=%s ms=%d" % [lay["world_id"], lay["seed"], str(Layout.count_by_kind(lay)), h, ms])
	get_tree().quit()


func _dump_catalog() -> void:
	var cat: Object = Catalog.shared()
	var f := FileAccess.open(cli["catalog"], FileAccess.WRITE)
	f.store_string(JSON.stringify({"catalog": cat.describe(), "world_schema": WorldBuilder.world_schema(),
		"rules": {"events": Rules.EVENTS, "actions": Rules.ACTIONS}}, " ", false))
	f.close()
	print("CATALOG entries=%d errors=%d -> %s" % [cat.entries.size(), cat.errors.size(), cli["catalog"]])
	for e in cat.errors:
		printerr(e)
	get_tree().quit(1 if not cat.errors.is_empty() else 0)


# ---------- scen ----------

## Ficklampa: spotlight med ljuskägla (projektortextur), följer blicken med lite eftersläp.
func _make_torch() -> SpotLight3D:
	var l := SpotLight3D.new()
	l.name = "Torch"
	l.light_color = Color(1.0, 0.93, 0.82)
	l.light_energy = 3.4
	l.spot_range = 24.0
	l.spot_angle = 48.0 # kärnan är smal i ljusbilden; resten är det svaga spillet som en riktig ficklampa har
	l.spot_attenuation = 1.0
	l.spot_angle_attenuation = 1.0
	l.shadow_enabled = true
	l.shadow_blur = 0.6
	l.light_volumetric_fog_energy = 0.6
	# ljusbild: mjuk het kärna, en svag reflektorring, ojämnheter från glaset och lite smuts
	var n := 192
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.05
	for y in n:
		for x in n:
			var r := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
			var core := exp(-pow(r / 0.19, 2.0))
			var spill := 0.34 * exp(-pow(r / 0.42, 2.0))
			var ring := 0.08 * exp(-pow((r - 0.26) / 0.035, 2.0))
			var wide := 0.07 * exp(-pow(r / 0.85, 2.0))
			var v := (core + spill + ring + wide) * (1.0 - smoothstep(0.86, 1.0, r))
			v *= 0.93 + 0.07 * noise.get_noise_2d(x, y)
			img.set_pixel(x, y, Color(v, v, v))
	var tex := ImageTexture.create_from_image(img)
	l.light_projector = tex
	return l


## Turen är en kropp som alla andra: den går inte genom väggar, möbler eller dörrblad.
## Dörrarna knuffas upp en bit före kroppen i rörelseriktningen (inte blickens), så bladen viker undan i tid.
func _tour_collide(prev: Vector3, want: Vector3, dt: float, snap: bool) -> void:
	if ctx.get("structure") == null or ctx.structure.walks.is_empty():
		return
	var fy: float = _tour_base.y - float(demo.get("player", {}).get("eye_m", 1.7))
	var q := Vector2(_tour_base.x, _tour_base.z)
	if not snap:
		var dir2 := Vector2(want.x - prev.x, want.z - prev.z)
		if dir2.length() > 0.02:
			dir2 = dir2.normalized()
			# ända till ~2,2 m före: en dörr som öppnas mot en måste hinna svänga upp innan man är framme
			for k in 6:
				ctx.structure.push_doors(q + dir2 * (0.35 + 0.37 * k), fy, 0.45, dt, false)
			_tour_open_ahead(q, dir2, fy, dt)
	q = ctx.structure.push_out(q, fy, TOUR_R)
	# fastnar kroppen bakom ett dörrblad (en dörr som slagit igen, ett blad som tar i väggen) släpar den efter
	# rutten; efter en stund släpps dörrbladen tills den har hunnit ikapp (aldrig fast i väggen med svart bild)
	var lag := Vector2(want.x - q.x, want.z - q.y).length()
	if lag > 0.6:
		_tour_stuck += dt
	elif _tour_stuck < 0.6 or lag < 0.25:
		_tour_stuck = 0.0 # (släppt: håller tills kroppen är nästan ikapp)
	if not snap and _tour_stuck < 0.6:
		q = ctx.structure.push_doors(q, fy, TOUR_R, dt)
		# aldrig genom en vägg: utjämningen släpar efter rutten och skär hörnet vid en dörrkarm; då kan knuffen
		# trycka ut kroppen på fel sida i ett hopp. Går steget genom en vägg tar vi ruttens egen punkt (den går genom
		# dörröppningen), och går inte heller det står vi kvar ett ögonblick.
		var p0 := Vector2(prev.x, prev.z)
		if _crosses_wall(p0, q, fy):
			var pw: Vector2 = ctx.structure.push_out(Vector2(want.x, want.z), fy, TOUR_R)
			q = pw if not _crosses_wall(p0, pw, fy) else _tour_slide(p0, q, Vector2(want.x, want.z), fy)
	_tour_base.x = q.x
	_tour_base.z = q.y


## Steget p0 -> q skär ett hörn (karmen) och rutten har redan svängt runt det: glid längs väggen mot rutten
## (samma steglängd, vriden lite i taget) i stället för att stå still tills kroppen släpps med ett hopp.
func _tour_slide(p0: Vector2, q: Vector2, goal: Vector2, fy: float) -> Vector2:
	var step := clampf(p0.distance_to(q), 0.01, 0.12)
	var to := goal - p0
	if to.length() < 0.01:
		return p0
	to = to.normalized()
	var d0 := p0.distance_to(goal)
	for a: float in [0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4]:
		var c: Vector2 = ctx.structure.push_out(p0 + to.rotated(a) * step, fy, TOUR_R)
		if c.distance_to(goal) < d0 - 0.002 and not _crosses_wall(p0, c, fy):
			return c
	return p0


const TOUR_R := 0.24
var _tour_calm := 0 ## lugna bilder i rad innan turen börjar (efter laddningen)
var _tour_stuck := 0.0 ## hur länge turens kropp har släpat efter rutten (fast bakom ett dörrblad)


## Turen öppnar dörrarna den ska gå igenom helt i förväg (som med handen), så att kameran aldrig passerar tätt
## intill ett blad som står på glänt (dubbeldörrar till celler såg ut som att man gick igenom dem).
func _tour_open_ahead(q: Vector2, dir2: Vector2, fy: float, dt: float) -> void:
	for d in ctx.structure.doors:
		if d["fixed"] or fy + 1.6 < float(d["y0"]) or fy > float(d["y1"]) or Time.get_ticks_msec() - int(d.get("held_ms", -100000)) < 400:
			continue
		var h: Vector2 = d["hinge"]
		var mid: Vector2 = h + ctx.structure.leaf_dir(d) * float(d["w"]) * 0.5
		var rel := mid - q
		var dist := rel.length()
		if dist > 2.6 or dist < 0.05 or rel.dot(dir2) < dist * 0.5:
			continue
		var th: float = d["theta"]
		var mx: float = d["max"]
		# inte medan kroppen står i det svep bladet har kvar till ändläget (då skulle bladet slå i en); annars
		# mjukt upp mot ändläget. (Förr: inte inom bladets längd från gångjärnet alls; en dörr som öppnas mot en
		# och som man närmar sig snett från gångjärnssidan stannade då på 76° tvärs över vägen.)
		if th < mx - 0.12 and not _in_sweep(d, q, th, mx):
			d["theta"] = move_toward(th, mx - 0.05, dt * 1.6 * (0.3 + 0.7 * sin(clampf((mx - th) / mx, 0.0, 1.0) * PI * 0.5)))
			d["vel"] = 0.0
			d["pushed"] = true


## Står kroppen (radien TOUR_R + lite) i det område bladet sveper över mellan vinklarna th0 och th1?
func _in_sweep(d: Dictionary, q: Vector2, th0: float, th1: float) -> bool:
	var rel: Vector2 = q - (d["hinge"] as Vector2)
	var dist := rel.length()
	var r := TOUR_R + 0.06
	if dist > float(d["w"]) + r:
		return false
	if dist < r:
		return true
	var u: Vector2 = d["u"]
	var n: Vector2 = d["n"]
	var phi := atan2(rel.dot(n), rel.dot(u))
	var off := asin(clampf(r / dist, 0.0, 1.0))
	return phi + off > minf(th0, th1) and phi - off < maxf(th0, th1)


## Går sträckan a-b genom en vägg (vid höjden y + 1 m)? Provar tätt, även korta steg.
func _crosses_wall(a: Vector2, b: Vector2, fy: float) -> bool:
	var n := maxi(3, int(ceilf(a.distance_to(b) / 0.05)))
	for k in range(1, n):
		var p := a.lerp(b, float(k) / n)
		if ctx.structure.push_out(p, fy + 0.5, 0.01, 1.0) != p:
			return true
	return false
var _clip_last := {}


## Utvecklarkontroll (--clip-log): går turen genom en vägg, ett föremål eller ett dörrblad? Skriver tid och plats.
func _clip_check(prev: Vector3) -> void:
	var fy: float = _tour_base.y - float(demo.get("player", {}).get("eye_m", 1.7))
	var a := Vector2(prev.x, prev.z)
	var b := Vector2(_tour_base.x, _tour_base.z)
	var what := ""
	if ctx.structure.push_out(b, fy, 0.12) != b:
		what = "inne i vägg/föremål"
	elif a.distance_to(b) > 0.01 and _crosses_wall(a, b, fy):
		what = "genom vägg"
	else:
		for d in ctx.structure.doors:
			if fy + 1.6 < float(d["y0"]) or fy > float(d["y1"]):
				continue
			var h: Vector2 = d["hinge"]
			var l: Vector2 = ctx.structure.leaf_dir(d)
			var cp := Geometry2D.get_closest_point_to_segment(b, h, h + l * float(d["w"]))
			if cp.distance_to(b) < 0.08:
				what = "i dörrblad %s" % d["id"]
				break
			# kameran (med gungningen) nära bladet: då skär närplanet igenom dörren och det ser ut som att man går igenom
			var cb := Vector2(cam.position.x, cam.position.z)
			if Geometry2D.get_closest_point_to_segment(cb, h, h + l * float(d["w"])).distance_to(cb) < 0.16:
				what = "kameran vid dörrblad %s (vinkel %.2f)" % [d["id"], float(d["theta"])]
				break
	if what == "":
		return
	var key := "%s@%d,%d" % [what, int(b.x), int(b.y)]
	if _clip_last.has(key):
		return
	_clip_last[key] = true
	var rm: Dictionary = ctx.structure.room_at(b.x, b.y, fy)
	print("CLIP t=%.1f %s vid (%.2f, %.2f, %.2f) rum=%s" % [tour_t, what, b.x, fy, b.y, String(rm.get("id", "-"))])


## Inomhus är dimman mörk och tätare: avståndet försvinner i mörker i stället för att bli ljust pastell
## (demo.player.indoor_fog = [r, g, b, täthet]). Övergången går mjukt när man går in eller ut.
func _indoor_fog(inside: bool, dt: float) -> void:
	var f: Array = demo.get("player", {}).get("indoor_fog", [])
	if f.size() < 4 or style == null:
		return
	if _fog_base.is_empty():
		_fog_base = [env.fog_light_color, env.fog_density, env.volumetric_fog_albedo, env.volumetric_fog_density, env.ssao_intensity, env.ssao_radius,
			env.ambient_light_sky_contribution, env.ambient_light_color, env.ambient_light_energy]
	_fog_in = move_toward(_fog_in, 1.0 if inside else 0.0, dt * 0.8) if cli["shot"] == "" else (1.0 if inside else 0.0)
	var k := smoothstep(0.0, 1.0, _fog_in)
	var c := Color(f[0], f[1], f[2])
	env.fog_light_color = (_fog_base[0] as Color).lerp(c, k)
	env.fog_density = lerpf(float(_fog_base[1]), float(f[3]), k)
	# dammig luft (demo.player.indoor_air = [r, g, b, täthet]): den volymetriska dimman sprider ljus, så
	# ficklampans kägla och fönstrens ljus syns i luften; mörkret förblir mörkt (inget omgivningsljus i den)
	var air: Array = demo.get("player", {}).get("indoor_air", [])
	var vc := Color(air[0], air[1], air[2]) if air.size() >= 4 else c
	env.volumetric_fog_albedo = (_fog_base[2] as Color).lerp(vc, k)
	env.volumetric_fog_density = lerpf(float(_fog_base[3]), float(air[3]) if air.size() >= 4 else float(f[3]) * 0.8, k)
	# inne lyser inte himlen: skymningens lila omgivningsljus byts mot ett svagt, neutralt
	# (demo.player.indoor_ambient = [r, g, b, styrka]); rummens prober och lampor står för resten
	var ia: Array = demo.get("player", {}).get("indoor_ambient", [])
	if ia.size() >= 4:
		env.ambient_light_sky_contribution = lerpf(float(_fog_base[6]), 0.0, k)
		env.ambient_light_color = (_fog_base[7] as Color).lerp(Color(ia[0], ia[1], ia[2]), k)
		env.ambient_light_energy = lerpf(float(_fog_base[8]), float(ia[3]), k) * ambient_k
	# inne: tätare kontaktskuggor (möbler står på golvet) och lite mindre färg, tyngre
	env.ssao_intensity = lerpf(float(_fog_base[4]), 2.6, k)
	env.ssao_radius = lerpf(float(_fog_base[5]), 0.9, k)
	env.ssao_detail = lerpf(0.5, 1.2, k)
	env.adjustment_enabled = true
	env.adjustment_saturation = lerpf(1.0, float(demo.get("player", {}).get("indoor_saturation", 1.0)), k)


## Inne syns sol- och månljuset bara genom fönstren i närheten: skuggkartan behöver inte täcka 90 m av världen i
## fyra lager (och kartan ritas om för varje spegel). Inne: kort räckvidd (profilens indoor_shadow_m, 16 m),
## ett lager och en mindre karta (indoor_shadow_size).
var _shadow_inside := -1
func _indoor_shadows(inside: bool) -> void:
	if sun == null or style == null or _shadow_inside == int(inside):
		return
	_shadow_inside = int(inside)
	var p: Dictionary = style.profile
	# skuggkartan (atlasen) töms och ritas för varje vy, även speglarnas: 4096² kostar mest av allt i ett rum med
	# speglar. Inne räcker 2048 gott för 16 m i ett lager; ute profilens storlek
	if inside:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = float(p.get("indoor_shadow_m", 16.0))
		RenderingServer.directional_shadow_atlas_set_size(int(p.get("indoor_shadow_size", 2048)), true)
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if int(p["shadow_splits"]) == 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = float(p["shadow_distance_m"])
		RenderingServer.directional_shadow_atlas_set_size(int(p.get("shadow_size", 4096)), true)
	# demot kan se längre (en drönare över en stad) och ha skuggor längre bort
	var dp: Dictionary = demo.get("player", {})
	cam.far = float(dp.get("view_m", 400.0))
	if not inside and dp.has("shadow_m"):
		sun.directional_shadow_max_distance = float(dp["shadow_m"])


## För händelseregissören: kameran vänder sig mot pos och söker av med lampan i s sekunder (på tur),
## eller ryser till (fri gång: spelaren styr själv, så bara ett ryck).
func react_to(pos: Vector3, s: float) -> void:
	if touring:
		_react_pos = pos
		_react_t = s
		_react_dur = s
	elif react_free:
		# (verifiering) vänd blicken direkt mot ljudet även i fri gång
		var d := pos - cam.global_position
		yaw = atan2(-d.x, -d.z)
		pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.6, 0.5)
		torch_event("flicker", 0.35)
	else:
		# fri gång: spelaren styr själv, så bara lampan fladdrar till
		torch_event("flicker", 0.35)


func torch_event(mode: String, s: float) -> void:
	if torch == null or not torch.visible:
		return
	if mode == "drop":
		torch_drop(s)
		return
	if mode == "off":
		_torch_off = s
	else:
		_flicker_left = s


## Ficklampan tappas (haunt-steget torch mode drop): den faller ur handen, studsar och rullar och blir liggande en
## bit framför en, lysande längs golvet; efter s sekunder tas den upp igen. Ger platsen där den ligger (INF: ingen
## lampa). snd: ljudet när den slår i golvet. Medan den ligger syns lampkroppen (en plåtlampa), annars sitter den utanför bild.
func torch_drop(s: float, snd: String = "") -> Vector3:
	if torch == null or not torch.visible or not _drop.is_empty():
		return Vector3.INF
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.1:
		return Vector3.INF
	f = f.normalized()
	var side := Vector3(-f.z, 0, f.x)
	var land := cam.global_position + f * 0.9 + side * randf_range(-0.1, 0.3)
	land.y = cam.global_position.y - eye_height() + 0.035
	var yaw := atan2(-f.x, -f.z) + randf_range(-0.3, 0.3)
	var lb := Basis.from_euler(Vector3(deg_to_rad(1.5), yaw, 0.0))
	_drop = {"t": 0.0, "s": maxf(s, 1.0), "from": torch.global_transform, "land": Transform3D(lb, land), "hit": false, "snd": snd}
	if snd != "":
		audio.require([snd])
	if _torch_body == null:
		_torch_body = _make_torch_body()
		torch.add_child(_torch_body)
	_torch_body.visible = true
	return land


## Den tappade lampans riktning längs golvet (eller noll).
func torch_beam_dir() -> Vector3:
	if _drop.is_empty():
		return Vector3.ZERO
	var d := -((_drop["land"] as Transform3D).basis.z)
	d.y = 0.0
	return d.normalized()


func _make_torch_body() -> Node3D:
	# en gammal plåtficklampa: matt svart kropp, krom kring glaset (bakåt från ljuset: ljuset lyser längs -z)
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.019
	cm.bottom_radius = 0.019
	cm.height = 0.2
	body.mesh = cm
	body.rotation.x = PI * 0.5
	body.position = Vector3(0, 0, 0.12)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.05, 0.05, 0.05)
	bm.roughness = 0.55
	bm.metallic = 0.4
	body.material_override = bm
	root.add_child(body)
	var head := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.028
	hm.bottom_radius = 0.021
	hm.height = 0.05
	head.mesh = hm
	head.rotation.x = -PI * 0.5
	head.position = Vector3(0, 0, 0.005)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.6, 0.6, 0.58)
	cmat.metallic = 0.9
	cmat.roughness = 0.3
	head.material_override = cmat
	root.add_child(head)
	var lens := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.025
	lm.bottom_radius = 0.025
	lm.height = 0.002
	lens.mesh = lm
	lens.rotation.x = PI * 0.5
	lens.position = Vector3(0, 0, -0.021)
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(1, 0.95, 0.85)
	em.emission_enabled = true
	em.emission = Color(1.0, 0.93, 0.82)
	em.emission_energy_multiplier = 6.0
	lens.material_override = em
	root.add_child(lens)
	for c in root.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## Den tappade lampan: fall (snurrar), studs och skrammel, ligger still, tas upp.
func _drop_step(delta: float) -> void:
	_drop["t"] = float(_drop["t"]) + delta
	var t := float(_drop["t"])
	var fr: Transform3D = _drop["from"]
	var ld: Transform3D = _drop["land"]
	var fall := 0.4
	var s := float(_drop["s"])
	if t < fall:
		var k := t / fall
		var pos := fr.origin.lerp(ld.origin, k)
		pos.y = lerpf(fr.origin.y, ld.origin.y, k * k)
		var spin := Basis(ld.basis.x, 2.6 * (1.0 - k)) * Basis(Vector3.UP, 1.4 * (1.0 - k))
		torch.global_transform = Transform3D(fr.basis.slerp(spin * ld.basis, k).orthonormalized(), pos)
		torch.light_energy = _torch_energy
	elif t < fall + 0.7:
		if not _drop["hit"]:
			_drop["hit"] = true
			if String(_drop["snd"]) != "":
				audio.play(String(_drop["snd"]), [ld.origin.x, ld.origin.y, ld.origin.z], -3.0)
		var k2 := (t - fall) / 0.7
		var hop := 0.07 * absf(sin(k2 * PI * 2.0)) * (1.0 - k2)
		var wob := Basis(Vector3.UP, 0.5 * (1.0 - k2) * sin(k2 * 14.0)) * Basis(ld.basis.x, 0.35 * (1.0 - k2) * sin(k2 * 9.0 + 1.0))
		torch.global_transform = Transform3D((wob * ld.basis).orthonormalized(), ld.origin + Vector3(0, hop, 0))
		# glappkontakten av smällen
		torch.light_energy = _torch_energy * (randf_range(0.0, 0.3) if k2 < 0.35 and randf() < 0.6 else 1.0)
	elif t < s:
		torch.global_transform = ld
		if _torch_off > 0.0:
			_torch_off -= delta
			torch.light_energy = 0.0 if _torch_off > 0.12 else _torch_energy * randf_range(0.3, 1.0)
		else:
			torch.light_energy = _torch_energy
	elif t < s + 0.6:
		var k3 := smoothstep(0.0, 1.0, (t - s) / 0.6)
		var want := cam.global_transform
		want.origin += want.basis.x * 0.22 - want.basis.y * 0.28
		torch.global_transform = Transform3D(ld.basis.slerp(want.basis, k3).orthonormalized(), ld.origin.lerp(want.origin, k3))
		torch.light_energy = _torch_energy
	else:
		_drop = {}
		if _torch_body:
			_torch_body.visible = false


func eye_height() -> float:
	return float(demo.get("player", {}).get("eye_m", 1.65))


## Gångjärnsdörrar svänger vidare efter en knuff. Skjutdörrar känner av kameran och aktörerna.
func _doors_step(dt: float) -> void:
	if ctx.get("structure") == null:
		return
	ctx.structure.step_doors(dt)
	audio.doors_tick(ctx.structure.doors, dt)
	for d in ctx.structure.doors:
		if d["fixed"]:
			continue
		var th: float = d["theta"]
		if d.get("_shown", -99.0) == th:
			continue
		d["_shown"] = th
		var hn: Node3D = door_nodes.get(d["id"])
		if hn:
			hn.rotation.y = float(d["rot_sign"]) * th
	if ctx.structure.sliding_doors.is_empty():
		return
	var points := PackedVector3Array([cam.global_position])
	for actor in actors.actors.values():
		var n: Node3D = actor.node
		if is_instance_valid(n) and n.is_visible_in_tree():
			points.append(n.global_position)
	for n in get_tree().get_nodes_in_group("sliding_door_activators"):
		if n is Node3D and n.is_visible_in_tree() and not n.is_queued_for_deletion():
			points.append(n.global_position)
	for at: Vector3 in ctx.structure.step_sliding_doors(dt, points):
		audio.play_door_chime(at)
	for d: Dictionary in ctx.structure.sliding_doors:
		var door := world_root.get_node_or_null("Objects/" + String(d["id"]).replace("/", "_").replace(":", "_"))
		if door == null:
			continue # en uppskjuten nod synkas när den har laddats in
		for i in 2:
			var leaf := door.get_node_or_null("Slide%d" % i) as Node3D
			if leaf:
				var x := Structure.sliding_leaf_x(float(d["w"]), float(d["open"]), i)
				if not is_equal_approx(leaf.position.x, x):
					leaf.position.x = x


## Svävande damm runt spelaren: syns bara där ljus (ficklampan, fönster) faller.
func _make_dust(amount: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Dust"
	p.amount = int(450 * amount) # glesare: för många korn såg ut som snöfall
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-5, -3, -8), Vector3(10, 6, 12))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3.5, 1.6, 4.5)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.04
	pm.gravity = Vector3(0, -0.004, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 1.8
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.06
	pm.scale_min = 0.5
	pm.scale_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 1))
	fade.add_point(0.8, Color(1, 1, 1, 1))
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.007, 0.007) # små: stora skarpa korn såg ut som snöflingor
	# runda, mjuka korn som bara syns i ljus (dust.gdshader: inget omgivningsljus, glittrar i motljus)
	var m := ShaderMaterial.new()
	m.shader = preload("res://engine/presentation/shaders/dust.gdshader")
	q.material = m
	p.draw_pass_1 = q
	p.position = Vector3(0, 0, -2.5)
	return p


func _torch_step(delta: float) -> void:
	if torch == null:
		return
	if not _drop.is_empty():
		_drop_step(delta)
		return
	var want := cam.global_transform
	var eye := want.origin
	want.origin += want.basis.x * 0.22 - want.basis.y * 0.28
	# lampan riktas mot det man tittar på (inte parallellt med blicken): tittar man ner är det nära (papper på
	# ett bord, golvet), annars längre bort. Annars hamnar ljuset under bordet när man sitter och läser.
	var fwd := -cam.global_transform.basis.z
	var conv := lerpf(5.0, 0.75, smoothstep(0.15, 0.65, -fwd.y))
	if touring and _tour_look_d > 0.0:
		conv = clampf(_tour_look_d, 0.6, 8.0)
	var aim_at := eye + fwd * conv
	if aim_at.distance_to(want.origin) > 0.1:
		want = want.looking_at(aim_at, Vector3.UP)
	var t := torch.global_transform
	var q := t.basis.get_rotation_quaternion().slerp(want.basis.get_rotation_quaternion(), 1.0 - exp(-9.0 * delta))
	var shk: float = dread.shake() if dread != null else 1.0
	var sway := Vector3(sin(Time.get_ticks_msec() * 0.0011) * 0.004 + sin(Time.get_ticks_msec() * 0.019) * 0.0012 * (shk - 1.0), sin(Time.get_ticks_msec() * 0.0017) * 0.003 + sin(Time.get_ticks_msec() * 0.023) * 0.001 * (shk - 1.0), 0)
	torch.global_transform = Transform3D(Basis(q).rotated(want.basis.x, sway.y).rotated(want.basis.y, sway.x), want.origin)
	# en närvaro nära: lampan fladdrar och dör nästan (dread.glitch_mode torch/both)
	var tg: float = dread.torch_glitch() if dread != null else 0.0
	if tg > 0.03 and _torch_off <= 0.0:
		torch.light_energy = _torch_energy * (randf_range(0.0, 0.15) if randf() < tg * 0.5 else randf_range(1.0 - tg * 0.45, 1.0))
		return
	# glappkontakt: då och då fladdrar lampan (demo.player.flashlight_flicker = ungefär antal gånger per minut)
	if _torch_off > 0.0:
		_torch_off -= delta
		torch.light_energy = 0.0 if _torch_off > 0.12 else _torch_energy * randf_range(0.3, 1.0)
		return
	var fl := float(demo.get("player", {}).get("flashlight_flicker", 0.0))
	if fl <= 0.0 or cli["shot"] != "":
		if _flicker_left <= 0.0:
			return
	_flicker_t -= delta
	if fl > 0.0 and _flicker_t <= 0.0 and _flicker_left <= 0.0:
		_flicker_left = randf_range(0.3, 1.1)
		_flicker_t = randf_range(30.0, 90.0) / fl
	if _flicker_left > 0.0:
		_flicker_left -= delta
		var on := randf() > 0.45 or _flicker_left <= 0.0
		torch.light_energy = _torch_energy * (randf_range(0.6, 1.0) if on else randf_range(0.0, 0.08))
	else:
		torch.light_energy = _torch_energy

func _setup_nodes() -> void:
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.1
	cam.far = 400.0
	add_child(cam)
	Reflections.setup_main_camera(cam)
	# 3D-läget: bara huvudkameran ser ytan (speglarnas kameror och proberna hoppar över speglarnas lager)
	stereo = Stereo.new()
	stereo.layers = Reflections.MASK_MIRROR
	cam.add_child(stereo)
	var scfg: Dictionary = (demo.get("stereo", {}) as Dictionary).duplicate()
	var sa := OS.get_cmdline_user_args().find("--stereo")
	if sa >= 0 and sa + 1 < OS.get_cmdline_user_args().size():
		scfg["mode"] = OS.get_cmdline_user_args()[sa + 1]
	stereo.configure(scfg)
	avatar = Avatar.new()
	avatar.name = "Avatar"
	add_child(avatar)
	avatar.build(float(demo.get("player", {}).get("eye_m", 1.65)), bool(demo.get("player", {}).get("flashlight", false)))
	var want_torch := bool(demo.get("player", {}).get("flashlight", false))
	for m: Dictionary in Mood.list(demo.get("moods", [])):
		want_torch = want_torch or bool((m.get("player", {}) as Dictionary).get("flashlight", false))
	if want_torch:
		torch = _make_torch()
		torch.visible = bool(demo.get("player", {}).get("flashlight", false))
		add_child(torch)
	if float(demo.get("player", {}).get("dust", 0.0)) > 0.0:
		dust = _make_dust(float(demo["player"]["dust"]))
		cam.add_child(dust)
	var ll: Dictionary = demo.get("player", {}).get("light_life", {})
	if not ll.is_empty() and DisplayServer.get_name() != "headless":
		var lln: CanvasLayer = load("res://engine/presentation/light_life.gd").new()
		lln.name = "LightLife"
		add_child(lln)
		lln.call("setup", self, ll)
	painter = Painter.new()
	painter.name = "Painter"
	add_child(painter)
	audio = AudioDirector.new()
	var args := OS.get_cmdline_user_args()
	audio.enabled = (not ("--mute" in args or "--shot" in args or "--bench" in args or "--dump-layout" in args) or "--with-audio" in args) and DisplayServer.get_name() != "headless"
	add_child(audio)
	haunt = HauntDirector.new()
	haunt.enabled = audio.enabled or "--haunt-log" in args
	haunt.rate_k = float(demo.get("player", {}).get("haunt_rate", 1.0))
	if "--react" in args:
		react_free = true # (provbilder med --cam --haunt-fire) kameran vänder sig mot händelsen som på turen
	add_child(haunt)
	sun = DirectionalLight3D.new()
	add_child(sun)
	env = Environment.new()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	grade = Grade.new()
	add_child(grade)
	# shaders laddas om när de sparas (inte i bilder, mätningar eller utan fönster)
	if cli["shot"] == "" and cli["bench"] <= 0.0 and DisplayServer.get_name() != "headless" and not "--no-live" in OS.get_cmdline_user_args():
		add_child(preload("res://engine/presentation/live_reload.gd").new())
	var layer := CanvasLayer.new()
	add_child(layer)
	_make_loading()
	hud = Label.new()
	hud.position = Vector2(10, 8)
	hud.add_theme_font_size_override("font_size", 14)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 4)
	layer.add_child(hud)
	msg_label = Label.new()
	msg_label.add_theme_font_size_override("font_size", 20)
	msg_label.add_theme_color_override("font_outline_color", Color.BLACK)
	msg_label.add_theme_constant_override("outline_size", 5)
	msg_label.anchor_left = 0.5
	msg_label.anchor_right = 0.5
	msg_label.anchor_top = 0.8
	msg_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(msg_label)
	_setup_menu(layer)
	if editor != null:
		editor.setup(layer)


func _rebuild() -> void:
	_shadow_inside = -1 # atmosfären sätter solens skuggor på nytt
	if doc.is_empty():
		return
	if _job != null:
		_job_again = true
		return
	var d: Dictionary = doc.duplicate(true)
	# stämningen först (den skriver över tid, väder, ljud, händelser); egna val med K och menyn gäller ovanpå
	mood = Mood.find(mood_override if mood_override != "" else String(d.get("mood", "")))
	d = Mood.apply_doc(d, mood)
	demo["player"] = Mood.apply_player(base_player, mood)
	# demots egna tillägg per stämning ("mood_player": {"night_fear": {"dread": {...}}}): samma stämning
	# kan betyda olika saker i olika demon (rädsla och bildfel bara i det här husets natt)
	var mp_all: Dictionary = demo.get("mood_player", {})
	var mid := String(mood.get("id", "")).trim_prefix("mood.")
	if mp_all.has(mid):
		demo["player"] = Mood.apply_player(demo["player"], {"player": mp_all[mid]})
	if season_override != "":
		d["season"] = season_override
	if time_override != "":
		d["time_of_day"] = time_override
	if weather_override != "":
		d["weather"] = weather_override
	_job = Thread.new()
	_job.start(_build_job.bind({"doc": d, "seed": seed_override, "quality": quality_names[quality], "t0": Time.get_ticks_msec(), "stream": _stream_cfg(),
		"reuse": _reuse_cfg(), "edit": editor != null}))


## Det som kan återanvändas från den nuvarande världen (inkrementell ombyggnad när världsfilen ändras):
## nycklarna på de byggda noderna (scene_builder sätter meta "ws_key") och terrängens signatur och rutnät.
## --no-reuse (eller demots player.reuse = false) bygger alltid allt.
func _reuse_cfg() -> Dictionary:
	if _fresh_once:
		_fresh_once = false
		return {}
	if world_root == null or "--no-reuse" in OS.get_cmdline_user_args() or demo.get("player", {}).get("reuse", true) == false:
		return {}
	var keys := {}
	var terrain: Array = ["", null]
	for nd: Node in world_root.get_children() + (world_root.get_node("Objects").get_children() if world_root.has_node("Objects") else []):
		if not nd.has_meta("ws_key"):
			continue
		var k := String(nd.get_meta("ws_key"))
		keys[k] = int(keys.get(k, 0)) + 1
		if k == "terrain":
			terrain = [String(nd.get_meta("ws_terrain_sig", "")), nd.get_meta("ws_grid", null)]
	return {"style": String(world_root.get_meta("ws_style_sig", "")), "keys": keys, "terrain": terrain}


## Flyttar de återanvända noderna från den gamla världen till den nya (samma nyckel = samma entitet, data
## och stil, så noden blir likadan). Terrängen läggs först, som när den byggs.
func _move_reused(old: Node3D, nw: Node3D, reused: Array) -> void:
	if reused.is_empty():
		return
	var pool := {}
	for nd: Node in old.get_children() + (old.get_node("Objects").get_children() if old.has_node("Objects") else []):
		if nd.has_meta("ws_key"):
			var k := String(nd.get_meta("ws_key"))
			if not pool.has(k):
				pool[k] = []
			(pool[k] as Array).append(nd)
	var objs: Node = nw.get_node_or_null("Objects")
	var moved := 0
	for r: Array in reused:
		var lst: Array = pool.get(r[0], [])
		if lst.is_empty():
			continue
		var nd: Node = lst.pop_back()
		nd.get_parent().remove_child(nd)
		if r[1] == "objects" and objs != null:
			objs.add_child(nd)
		else:
			nw.add_child(nd)
			if r[0] == "terrain":
				nw.move_child(nd, 0)
		moved += 1
	print("REUSE %d av %d noder från förra bygget" % [moved, reused.size()])


## Laddningszoner (demots player.stream_radius_m) under en tur: bara det inom radien från turens första
## kamerapunkt byggs innan världen visas, resten i bakgrunden medan filmen går. Bilder (--shot) bygger allt.
func _stream_cfg() -> Dictionary:
	var r := float(demo.get("player", {}).get("stream_radius_m", 0.0))
	var ua := OS.get_cmdline_user_args()
	if editor != null or r <= 0.0 or not cli["tour"] or cli["shot"] != "" or "--no-stream" in ua or "--frames" in ua:
		return {}
	for sg0 in demo.get("tour", {}).get("segments", []):
		var sg: Dictionary = sg0
		var p0: Variant = sg.get("pos", null)
		if p0 == null and sg.has("keys") and not (sg["keys"] as Array).is_empty():
			p0 = sg["keys"][0][0]
		if p0 is Array:
			return {"focus": Vector2(float(p0[0]), float(p0[2])), "radius": r}
	return {}


## Bakgrundstråd: data, resurser och en fristående nodgren. Rör inte scenträdet.
static func _build_job(p: Dictionary) -> Dictionary:
	var t := Time.get_ticks_msec()
	var res := WorldBuilder.build(p["doc"], p["seed"])
	var c: Object = res["ctx"]
	var ms: Dictionary = c.get_meta("timing", {}).duplicate()
	ms["layout"] = Time.get_ticks_msec() - t
	t = Time.get_ticks_msec()
	var st: Object = Style.make(res["doc"], p["quality"], c.rng.value)
	var scene := SceneBuilder.build(c, res["layout"], st, p.get("stream", {}), p.get("reuse", {}), bool(p.get("edit", false)))
	ms["scene"] = Time.get_ticks_msec() - t
	t = Time.get_ticks_msec()
	var h := Layout.layout_hash(res["layout"])
	ms["hash"] = Time.get_ticks_msec() - t
	ms.merge(scene["stats"].get("ms", {}))
	return {"ctx": c, "layout": res["layout"], "doc": res["doc"], "style": st, "root": scene["root"], "stats": scene["stats"],
		"hash": h, "t0": p["t0"], "ms": ms, "deferred": scene.get("deferred", []), "kinds": scene.get("kinds", {}),
		"stream": p.get("stream", {}), "reused": scene.get("reused", [])}


## Bakgrundstråd: de uppskjutna noderna (laddningszonerna). Rör inte scenträdet.
static func _stream_build(p: Dictionary) -> Dictionary:
	var t := Time.get_ticks_msec()
	var nodes := SceneBuilder.build_deferred(p["jobs"], p["kinds"], p["style"], p["ctx"], p["focus"])
	return {"nodes": nodes, "ms": Time.get_ticks_msec() - t}


func _poll_job() -> void:
	if _stream_job != null and not _stream_job.is_alive():
		var sr: Dictionary = _stream_job.wait_to_finish()
		_stream_job = null
		var objs: Node = _stream_world.get_node_or_null("Objects") if is_instance_valid(_stream_world) else null
		for nd: Node in sr["nodes"]:
			if objs != null:
				objs.add_child(nd)
			else:
				nd.free() # världen byggdes om under tiden
		if objs != null:
			print("STREAM %d noder på %d ms i bakgrunden" % [(sr["nodes"] as Array).size(), int(sr["ms"])])
	if _job == null or _job.is_alive():
		return
	var res: Dictionary = _job.wait_to_finish()
	_job = null
	_apply_build(res)
	if _job_again:
		_job_again = false
		_rebuild()


func _apply_build(res: Dictionary) -> void:
	if editor != null:
		editor.cancel_drag()
	var first := ctx == null
	if world_root:
		remove_child(world_root)
		_move_reused(world_root, res["root"], res.get("reused", []))
		world_root.queue_free()
	world_root = res["root"]
	add_child(world_root)
	_film_nodes.clear() # noderna hörde till den gamla världen
	ctx = res["ctx"]
	if first and (touring or "--tour-list" in OS.get_cmdline_user_args()):
		_print_tour_list()
	layout = res["layout"]
	if editor != null:
		editor.refresh(world_root, layout)
	style = res["style"]
	stats = res["stats"]
	layout_hash = res["hash"]
	counts = Layout.count_by_kind(layout)
	Atmosphere.apply(env, sun, style)
	Mood.apply_globals(mood)
	grade.configure(mood.get("grade", {}))
	if torch:
		torch.visible = bool(demo.get("player", {}).get("flashlight", false))
	_built_doc = res["doc"]
	_sky_style = null
	_sky_b = -1.0
	RenderingServer.global_shader_parameter_set("world_dusk", 0.0)
	# kantutjämning efter profilen (MSAA på geometrikanter, FXAA som komplement)
	var aa := int(demo.get("player", {}).get("msaa", style.profile.get("msaa", 0))) if quality > 0 else 0
	get_viewport().msaa_3d = Viewport.MSAA_4X if aa >= 4 else (Viewport.MSAA_2X if aa >= 2 else Viewport.MSAA_DISABLED)
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if bool(style.profile.get("fxaa", false)) else Viewport.SCREEN_SPACE_AA_DISABLED
	_fog_base = []
	actors.setup(world_root, ctx)
	rules.audio = audio
	rules.setup(res["doc"].get("rules", []), actors, layout["anchors"])
	door_nodes.clear()
	for d in ctx.structure.doors:
		var parts: PackedStringArray = String(d["id"]).split(":")
		var nd := world_root.get_node_or_null("Objects/" + parts[0].replace("/", "_"))
		if nd == null:
			nd = world_root.find_child(parts[0].replace("/", "_"), true, false)
		if nd:
			var hn := nd.get_node_or_null("Hinge" + parts[1])
			if hn:
				door_nodes[d["id"]] = hn
			elif not d["fixed"]:
				push_warning("dörrblad utan nod: %s" % d["id"])
		elif not d["fixed"]:
			push_warning("dörr utan nod: %s" % d["id"])
	_fit_doors.call_deferred()
	if "--wall-check" in OS.get_cmdline_user_args():
		_wall_check.call_deferred()
	if "--geo-stats" in OS.get_cmdline_user_args():
		_geo_stats.call_deferred()
	var lk_i := OS.get_cmdline_user_args().find("--list-kind")
	if lk_i >= 0 and lk_i + 1 < OS.get_cmdline_user_args().size():
		_list_kind.call_deferred(OS.get_cmdline_user_args()[lk_i + 1])
	audio.setup(ctx, style, String(res["doc"].get("soundscape", "")), float(demo.get("player", {}).get("eye_m", 1.65)), hash(String(layout["seed"])))
	haunt.glimpse_default = demo.get("player", {}).get("figure_glimpse", [])
	haunt.rate_k = float(demo.get("player", {}).get("haunt_rate", 1.0))
	# --haunt-seed N: samma spökhändelser varje gång (inspelningar, jämförelser); annars nya varje körning
	var hs_i := OS.get_cmdline_user_args().find("--haunt-seed")
	var hseed := int(OS.get_cmdline_user_args()[hs_i + 1]) if hs_i >= 0 else int(Time.get_ticks_usec() % 100000)
	haunt.setup(ctx, world_root, audio, self, res["doc"].get("haunts", []), hash(String(layout["seed"])) + hseed)
	painter.collect(world_root)
	reflections = Reflections.new()
	reflections.name = "Reflections"
	world_root.add_child(reflections)
	reflections.setup(cam, world_root, ctx, style.profile, torch)
	_shoot_cfg = demo.get("player", {}).get("shoot", {})
	breakables = null
	if not _shoot_cfg.is_empty() or "--breakables" in OS.get_cmdline_user_args():
		breakables = Breakables.new()
		breakables.name = "Breakables"
		world_root.add_child(breakables)
		breakables.setup(ctx, world_root, audio, style.profile)
		if not _shoot_cfg.is_empty() and cli["shot"] == "":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	if demo.has("game") and breakables != null and not "--no-game" in OS.get_cmdline_user_args():
		if game == null:
			var gs: Script = load(String(demo["game"]))
			if gs != null:
				game = gs.new()
				add_child(game)
				_check_game_data(String(demo["game"]), demo.get("game_data", {}))
		if game != null and game.has_method("setup"):
			game.call("setup", self, breakables, demo.get("game_data", {}))
	weather = Weather.new()
	weather.name = "Weather"
	world_root.add_child(weather)
	weather.setup(style, env, audio, hash(String(layout["seed"])) + 77)
	var dcfg: Dictionary = demo.get("player", {}).get("dread", {})
	if dread != null:
		dread.enabled = not dcfg.is_empty() # stämningen kan slå av rädslan (dag) och på (natt)
	if not dcfg.is_empty() and dread == null:
		dread = Dread.new()
		dread.name = "Dread"
		add_child(dread)
		dread.setup(self, haunt, audio, dcfg, hud.get_parent())
		# andedräkten i kylan: ett ångmoln framför ögonen vid varje utandning (bara om demot har kyla)
		if dcfg.has("cold"):
			var bf: Node3D = preload("res://engine/presentation/breath_fog.gd").new()
			bf.name = "BreathFog"
			cam.add_child(bf)
			dread.exhaled.connect(func(c: float): bf.puff(c))
	if haunt.has_method("on_flash"):
		weather.flashed.connect(haunt.on_flash)
	build_ms = Time.get_ticks_msec() - int(res["t0"])
	var ua2 := OS.get_cmdline_user_args()
	# --debug (eller --hud) visar debugtexten även i demon som döljer den
	if "--no-hud" in ua2 or (first and not bool(demo.get("player", {}).get("hud", true)) and not "--hud" in ua2 and not "--debug" in ua2):
		hud_visible = false # rena bilder (filminspelning, skärmdumpar, visning: demots player.hud = false; H visar)
	var hv := ua2.find("--haunt-verify")
	if first and hv >= 0 and hv + 1 < ua2.size():
		hud_visible = false
		var only: Array = []
		var ho := ua2.find("--haunt-only")
		if ho >= 0 and ho + 1 < ua2.size():
			only = Array(ua2[ho + 1].split(","))
		var ver: Node = preload("res://engine/script/haunt_verify.gd").new()
		add_child(ver)
		ver.call_deferred("run", self, haunt, ctx, ua2[hv + 1], only)
	if first:
		_set_view(cli["view"])
		_maybe_start_menu()
	elif not _pending_choice.is_empty():
		var pc := _pending_choice
		_pending_choice = {}
		_begin_choice.call_deferred(pc)
	var dfr: Array = res.get("deferred", [])
	if not dfr.is_empty():
		if _stream_job != null:
			for nd: Node in (_stream_job.wait_to_finish() as Dictionary)["nodes"]:
				nd.free() # hörde till den förra världen
		_stream_world = world_root
		_stream_job = Thread.new()
		_stream_job.start(_stream_build.bind({"jobs": dfr, "kinds": res["kinds"], "style": style, "ctx": ctx, "focus": res["stream"]["focus"]}))
	print("BUILD world=%s seed=%s season=%s quality=%s entities=%d decor=%d ms=%d hash=%s%s" % [layout["world_id"], layout["seed"],
		style.season_id, style.quality, layout["entities"].size(), stats["decor"], build_ms, layout_hash.substr(0, 12),
		(" deferred=%d" % dfr.size()) if not dfr.is_empty() else ""])
	if "--build-profile" in ua2:
		var bms: Dictionary = res.get("ms", {})
		var ks: Array = bms.keys()
		ks.sort_custom(func(a: Variant, b: Variant) -> bool: return int(bms[a]) > int(bms[b]))
		for k in ks:
			if int(bms[k]) >= 20:
				print("  %6d ms  %s" % [int(bms[k]), k])


func _exit_tree() -> void:
	if _stream_job != null:
		for nd: Node in (_stream_job.wait_to_finish() as Dictionary)["nodes"]:
			nd.free()
		_stream_job = null
	if _job != null:
		var res: Dictionary = _job.wait_to_finish()
		_job = null
		(res["root"] as Node).free()


# ---------- vyer och styrning ----------

## Vyerna för världen som visas: demots "views_by_world" (per världsfil) om den finns där, annars "views".
func _views() -> Array:
	var by: Dictionary = demo.get("views_by_world", {})
	var wf := world_path.get_file()
	if by.has(wf):
		return by[wf]
	return demo.get("views", [])


## Världsfilen som visas (namnet i demots worlds_dir).
func world_file() -> String:
	return world_path.get_file()


## Byter till en annan värld i demots worlds_dir och bygger den hel (ett spel med flera banor). Spelet får
## setup() igen när den står klar. false = världen finns inte eller har fel.
func load_world(file: String) -> bool:
	var prev := world_path
	world_path = world_path.get_base_dir().path_join(file)
	if not _load_world():
		world_path = prev
		return false
	seed_override = ""
	season_override = ""
	time_override = ""
	weather_override = ""
	cur_view = 0
	_fresh_once = true
	_rebuild()
	return true


## Vyer som inte går att lösa i den här världen (saknad rutt, entitet ...) hoppas över.
func _set_view(i: int, step: int = 1) -> void:
	if ctx == null or _views().is_empty():
		return
	var n := _views().size()
	for k in n:
		var idx := posmod(i + k * step, n)
		var v: Dictionary = _views()[idx]
		var g := RangeView.for_view(RangeView.geometry(demo), v)
		var rp: Array = []
		if not g.is_empty() and v.has("screen"):
			var sc: Array = v["screen"]
			var fy := 0.0
			if v.has("floor_y"):
				fy = float(v["floor_y"])
			else:
				# golvet mäts på några ställen in i rummet och det lägsta gäller (under duken kan ett element stå);
				# högst 1,5 m in: längre bort kan väggen mitt emot stå, och bakom den marken utanför huset
				var tw: Array = v.get("toward", sc)
				var dv := (Vector2(float(tw[0]), float(tw[1])) - Vector2(float(sc[0]), float(sc[1]))).normalized()
				fy = INF
				for along: float in [0.0, 0.5, 1.0, 1.5]:
					fy = minf(fy, _floor_at(float(sc[0]) + dv.x * along, float(sc[1]) + dv.y * along))
			rp = RangeView.pose(v, g, fy)
		var pose: Array = Camera.view_pose(v, ctx, layout, actors, demo) if rp.is_empty() else [rp[0], rp[1], true]
		if pose.is_empty():
			continue
		if rp.is_empty():
			if not _range.is_empty():
				RangeView.clear(cam)
				if _ear != null:
					_ear.clear_current()
				if audio != null:
					audio.set("ear", null)
			_range = {}
		else:
			_range = g
		cur_view = idx
		cam.position = pose[0]
		eye_y = pose[0].y
		feet_y = eye_y - float(demo.get("player", {}).get("eye_m", 1.7))
		cam.look_at(pose[1], Vector3.UP)
		if not _range.is_empty():
			_apply_range() # efter att kameran står på plats: örat hamnar i dukens plan
		yaw = cam.rotation.y
		pitch = cam.rotation.x
		fly = pose[2]
		return


## E: torka av det man står framför (tavlor och annat i gruppen "wipeable" med wipe(y, dir)).
## E: läs det läsbara föremålet framför en (eller lägg tillbaka det man läser). false = inget att läsa.
func _read_ahead() -> bool:
	if reader == null:
		reader = Reader.new()
		add_child(reader)
	if reader.is_open():
		reader.close()
		return true
	var nd: Node3D = reader.near(get_viewport().get_camera_3d())
	if nd == null:
		return false
	reader.open(nd.get_meta("readable", {}))
	return true


## Ledtext "E: läs" när ett läsbart föremål finns framför en (kollas några gånger i sekunden).
var _hint_t := 0.0
func _update_read_hint(delta: float) -> void:
	_hint_t -= delta
	if _hint_t > 0.0:
		return
	_hint_t = 0.2
	if get_tree().get_nodes_in_group("ws_readable").is_empty() or touring:
		if _read_hint:
			_read_hint.visible = false
		return
	if reader == null:
		reader = Reader.new()
		add_child(reader)
	var nd: Node3D = null if reader.is_open() else reader.near(get_viewport().get_camera_3d())
	if _read_hint == null:
		_read_hint = Label.new()
		_read_hint.add_theme_font_size_override("font_size", 20)
		_read_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_read_hint.add_theme_constant_override("outline_size", 5)
		_read_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_read_hint.position.y -= 90
		_read_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hud.get_parent().add_child(_read_hint)
	_read_hint.visible = nd != null
	if nd != null:
		_read_hint.text = "E: läs  " + String((nd.get_meta("readable", {}) as Dictionary).get("title", ""))
		_read_hint.reset_size()
		_read_hint.position.x = (get_viewport().get_visible_rect().size.x - _read_hint.size.x) * 0.5


func _wipe_ahead() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best: Node3D = null
	var best_d := 1.7
	for n in get_tree().get_nodes_in_group("wipeable"):
		var nd := n as Node3D
		var hang := nd.get_node_or_null("Hang/Canvas") as Node3D
		var at: Vector3 = hang.global_position if hang else nd.global_position
		var to := at - eye
		var d := to.length()
		if d < best_d and to.normalized().dot(fwd) > 0.75:
			best_d = d
			best = nd
	if best and best.has_method("wipe"):
		var side := (best.global_transform.basis.x).dot(fwd.cross(Vector3.UP))
		best.wipe(clampf(0.5 + fwd.y * 0.8, 0.25, 0.75), -1.0 if side > 0.0 else 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if start_menu != null and start_menu.visible:
		return # startmenyns knappar tar emot tangenter och mus själva
	if editor != null and not menu.visible and _edit_input(event):
		return
	if not _shoot_cfg.is_empty() and not menu.visible and _shoot_input(event):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if menu.visible:
			return
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _range.is_empty():
		yaw -= event.relative.x * 0.0025
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.45, 1.45)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if has_node("RemoteShots"):
					get_tree().quit() # ett värdprogram (skjutbanan) styr: ESC går tillbaka dit, ingen meny över banan
				elif reader != null and reader.is_open():
					reader.close()
				else:
					_toggle_menu()
			KEY_R:
				if _load_world():
					_rebuild()
			KEY_N:
				_step_seed(-1 if event.shift_pressed else 1)
			KEY_Q:
				quality = (quality + 1) % quality_names.size()
				_rebuild()
			KEY_Y:
				_next_season()
			KEY_K:
				_next_time()
			KEY_O:
				_next_mood()
			KEY_L:
				if torch:
					torch.visible = not torch.visible
			KEY_M:
				audio.volume_db = 0.0 if audio.volume_db < -50.0 else -80.0
			KEY_F:
				fly = not fly
			KEY_T:
				if touring:
					_stop_tour()
				else:
					_start_tour()
			KEY_G:
				if touring:
					_stop_tour()
				else:
					_start_tour(_first_named_tour())
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				_set_view(event.keycode - KEY_1)
			KEY_H:
				hud_visible = not hud_visible
			KEY_E:
				if not _read_ahead():
					_wipe_ahead()
			KEY_V:
				if stereo:
					_toast("3D: " + {"off": "av", "anaglyph_rg": "röd/grön (grön lins vänster)", "anaglyph_rc": "röd/cyan", "rows": "radvis (polariserad skärm)"}[stereo.cycle()])
			KEY_B:
				if dread:
					_toast("bildfel: " + {"torch": "lampan fladdrar", "stripes": "gröna ränder", "both": "lampa och ränder", "off": "av"}[dread.cycle_glitch_mode()])
			KEY_F11:
				var w := get_window()
				w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			KEY_F12:
				_save_shot("")
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_START:
				_toggle_menu()
			JOY_BUTTON_Y:
				_next_season()
			JOY_BUTTON_X:
				quality = (quality + 1) % quality_names.size()
				_rebuild()
			JOY_BUTTON_BACK:
				fly = not fly
			JOY_BUTTON_DPAD_RIGHT:
				_set_view(cur_view + 1)
			JOY_BUTTON_DPAD_LEFT:
				_set_view(cur_view - 1, -1)


## Skjutläget (demo.player.shoot): pekaren syns och siktar, vänsterklick skjuter dit,
## högerknappen hålls nere för att vrida på huvudet.
func _shoot_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mb.pressed else Input.MOUSE_MODE_VISIBLE
			return true
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				shoot_at(mb.position)
			return true
	return false


## Ett skott genom en punkt på skärmen. Svarar med träffen från breakables ({} = bom).
## Skjutbanans två hjälpare, båda frivilliga och utan att spelet vet om dem:
##   --stdin-shots        skott utifrån på stdin (engine/player/remote_shots.gd: SHOT fryser bilden, HIT skjuter)
##   --colorsafe <förval> färglager så att en kamera ser kulhålen (mild | medium | strong; demots player.colorsafe)
##   --present <läge>     mailbox | off | on: bildkön (kortare väg till duken)
func _setup_range_io() -> void:
	var ua := OS.get_cmdline_user_args()
	var cs := String(demo.get("player", {}).get("colorsafe", "off"))
	var ci := ua.find("--colorsafe")
	if ci >= 0 and ci + 1 < ua.size():
		cs = ua[ci + 1]
	if cs != "off" and cs != "":
		var layer: CanvasLayer = load("res://engine/presentation/colorsafe.gd").new()
		layer.name = "Colorsafe"
		add_child(layer)
		layer.call("setup", cs)
	# --present mailbox|off|on: hur bilden lämnas till skärmen. Standard (vsync) köar bildrutor; för en värd vars kamera
	# ser duken (skjutbanan) betyder varje köad bildruta att frysbilden och allt annat syns senare där.
	var pi := ua.find("--present")
	if pi >= 0 and pi + 1 < ua.size() and DisplayServer.get_name() != "headless":
		var modes := {"mailbox": DisplayServer.VSYNC_MAILBOX, "off": DisplayServer.VSYNC_DISABLED, "on": DisplayServer.VSYNC_ENABLED}
		if modes.has(ua[pi + 1]):
			DisplayServer.window_set_vsync_mode(int(modes[ua[pi + 1]]))
			print("[WS] PRESENT %s (vsync-läge %d)" % [ua[pi + 1], DisplayServer.window_get_vsync_mode()])
	if "--stdin-shots" in ua:
		var rs: Node = load("res://engine/player/remote_shots.gd").new()
		rs.name = "RemoteShots"
		add_child(rs)
		rs.call("setup", self)


## age_s: hur länge sedan skottet gick (skjutbanan: smällen kom fram och bilden frös); spel med rörliga mål prövar
## träffen mot sitt läge då (intercept).
func shoot_at(screen: Vector2, silent: bool = false, age_s: float = 0.0) -> Dictionary:
	if breakables == null or cam == null:
		return {}
	if game != null and game.has_method("can_shoot") and not bool(game.call("can_shoot")):
		if game.has_method("click"):
			game.call("click")
		return {}
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	if not _range.is_empty() and cam.projection == Camera3D.PROJECTION_FRUSTUM:
		# (dukens stråle gäller bara dukens kamera; ett spel som tillfälligt visar en vanlig kamera skjuter längs den)
		var rr: Array = RangeView.ray(cam, _range, screen, get_viewport().get_visible_rect().size)
		o = rr[0]
		d = rr[1]
	if audio != null and not silent: # silent: ett riktigt skott på en skjutbana (det har redan smällt)
		if _range.is_empty():
			audio.play(String(_shoot_cfg.get("sound", "gunshot")), "near", float(_shoot_cfg.get("db", -4.0)))
		else:
			# skjutbanan: skottet går hos skytten framför duken, inte inne i rummet
			audio.play_flat(String(_shoot_cfg.get("sound", "gunshot")), float(_shoot_cfg.get("db", -4.0)))
	# spelet får skottet först (t.ex. fiender som spelet själv flyttar); svarar det med en träff stannar kulan där
	var hit: Dictionary = {}
	if game != null and game.has_method("intercept"):
		hit = game.call("intercept", o, d, age_s)
	if hit.is_empty():
		hit = breakables.shoot(o, d, _shoot_cfg)
	if game != null and game.has_method("shot"):
		game.call("shot", hit)
	return hit


## Spelets game_data mot spelets manifest i katalogen (typen game, params): fel skrivs ut men spelet startar ändå.
func _check_game_data(script_path: String, gd: Dictionary) -> void:
	for m: Dictionary in Catalog.shared().of_type("game"):
		if String(m["_dir"]).path_join(String(m.get("script", ""))) != script_path:
			continue
		var errs := PackedStringArray()
		Schema.validate(gd, m.get("params", {}), "game_data.", errs)
		for e in errs:
			push_error("Fel i demots game_data (%s): %s" % [m["id"], e])


## Ställer kameran i en av demots vyer (för spelskript).
## Bygger om världen från dokumentet utan att återanvända något (ett spel som börjar om: allt som gått
## sönder blir helt igen). Spelet får setup() på nytt när den nya världen står klar.
func reset_world() -> void:
	_fresh_once = true
	_rebuild()


func set_view(i: int) -> void:
	_set_view(i)


## Skjutbanevyn (engine/player/range_view.gd): kameran är skyttens öga genom duken.
var _range := {}
var _ear: AudioListener3D = null


## Golvets höjd under en punkt (dukens plats): marken plus sockel och bjälklag, mätt mot det som syns.
func _floor_at(x: float, z: float) -> float:
	var base: float = ctx.height(x, z)
	if breakables != null and world_root != null:
		var h: Dictionary = breakables.call("pick", Vector3(x, base + 1.2, z), Vector3.DOWN, 3.0)
		if h.has("pos"):
			return (h["pos"] as Vector3).y
	return base


func _apply_range() -> void:
	if _range.is_empty() or cam == null:
		return
	if env != null:
		# luften mellan skytten och duken finns inte i bilden: ingen dimma över de 6 metrarna
		env.fog_enabled = false
		env.volumetric_fog_enabled = false
	var sz := get_viewport().get_visible_rect().size
	RangeView.apply(cam, _range, sz.x / maxf(1.0, sz.y))
	# örat i dukens plan: kameran står bakom väggen, ljuden ska inte låta som genom en vägg
	if _ear == null:
		_ear = AudioListener3D.new()
		_ear.name = "RangeEar"
		add_child(_ear)
	_ear.global_transform = Transform3D(cam.global_transform.basis, cam.global_position - cam.global_transform.basis.z * (cam.near + 0.05))
	_ear.make_current()
	if audio != null:
		audio.set("ear", _ear)
	if not get_viewport().size_changed.is_connected(_apply_range):
		get_viewport().size_changed.connect(_apply_range)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and editor != null:
		editor.cancel_drag()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _edit_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if not editor.is_dragging():
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if event.pressed else Input.MOUSE_MODE_VISIBLE
			return true
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and world_root != null:
				var screen := _edit_screen(event.position)
				editor.pick(world_root, cam, screen, layout)
				if not String(editor.selected).is_empty() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and _job == null:
					editor.begin_drag(cam, screen, Layout.find(layout, editor.selected))
			elif not event.pressed and editor.is_dragging():
				editor.drag(cam, event.position)
				_finish_edit_drag()
			return true
	if event is InputEventMouseMotion and editor.is_dragging():
		editor.drag(cam, event.position)
		return true
	if not (event is InputEventKey and event.pressed):
		return false
	if event.keycode == KEY_S and event.ctrl_pressed:
		if not event.echo:
			if editor.is_dragging():
				_finish_edit_drag()
			_save_edits()
		return true
	if event.keycode in [KEY_Z, KEY_Y] and event.ctrl_pressed:
		if not event.echo:
			editor.cancel_drag()
			var edits: Dictionary = doc.get("edits", {})
			var id: String = editor.history_step(edits, event.keycode == KEY_Y)
			if not id.is_empty():
				editor.selected = id
				_edit_changed(edits)
			else:
				editor.refresh(world_root, layout)
		return true
	if event.keycode == KEY_TAB:
		if not event.echo and world_root != null:
			editor.cancel_drag()
			editor.cycle(world_root, cam, _edit_screen(get_viewport().get_mouse_position()), layout)
		return true
	if event.keycode == KEY_R and _edit_dirty:
		_toast("Spara ändringarna med Ctrl+S först")
		return true
	var step := 0.5 if event.shift_pressed else 0.05
	var turn := 90.0 if event.shift_pressed else 15.0
	var move := Vector3.ZERO
	var rot := 0.0
	match event.keycode:
		KEY_LEFT: move.x = -step
		KEY_RIGHT: move.x = step
		KEY_UP: move.z = -step
		KEY_DOWN: move.z = step
		KEY_PAGEUP: move.y = step
		KEY_PAGEDOWN: move.y = -step
		KEY_Q: rot = turn
		KEY_E: rot = -turn
		_: return false
	editor.cancel_drag()
	_edit_delta(move, rot)
	return true


func _edit_screen(screen: Vector2) -> Vector2:
	return get_viewport().get_visible_rect().get_center() if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else screen


func _finish_edit_drag() -> void:
	var shift: Vector3 = editor.finish_drag()
	if shift == Vector3.ZERO:
		editor.refresh(world_root, layout)
	else:
		_edit_delta(shift, 0.0)


func _edit_delta(move: Vector3, degrees: float) -> void:
	var id: String = editor.selected
	if id.is_empty() or not editor.editable(Layout.find(layout, id)):
		return
	var edits: Dictionary = doc.get("edits", {})
	if editor.record(edits, id, move, degrees):
		_edit_changed(edits)


func _edit_changed(edits: Dictionary) -> void:
	doc["edits"] = edits
	_edit_dirty = edits != _edit_original.get("edits", {})
	_rebuild()


func _save_edits() -> void:
	if not _edit_dirty:
		editor.saved(layout)
		return
	var current := WorldBuilder.load_doc(world_path)
	if current[0] != _edit_original:
		_toast("Världsfilen har ändrats på disk. Ändringarna är kvar i sessionen.")
		return
	# Spara i den aktiva filen och behåll eventuell extends-länk.
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(world_path))
	raw["edits"] = doc["edits"]
	var tmp := world_path + ".edits.tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		_toast("Kunde inte skriva " + tmp)
		return
	file.store_string(JSON.stringify(raw, "  ", false, true) + "\n")
	var err := file.get_error()
	file.close()
	if err == OK:
		err = DirAccess.rename_absolute(tmp, world_path)
	if err != OK:
		_toast("Kunde inte spara världsfilen (%s)" % error_string(err))
		return
	last_mtime = FileAccess.get_modified_time(world_path)
	_edit_original = doc.duplicate(true)
	_edit_dirty = false
	editor.saved(layout)


func _step_seed(d: int) -> void:
	if ctx == null:
		return
	var base := (seed_override if seed_override != "" else String(layout["seed"])).hex_to_int()
	seed_override = "0x%x" % ((base + d) & 0xFFFFFFFF)
	_rebuild()


func _next_time() -> void:
	var list: Array = Catalog.shared().of_type("daytime")
	if list.is_empty() or style == null:
		return
	list.sort_custom(func(a, b): return int(a.get("order", 0)) < int(b.get("order", 0)))
	var i: int = list.map(func(m): return m["id"]).find(style.daytime_id)
	time_override = list[(i + 1) % list.size()]["id"]
	_rebuild()


## Nästa stämning i demots "moods" (eller katalogens). Tid och väder som valts med K/menyn släpps, så att
## stämningen bestämmer helt.
func _next_mood() -> void:
	var list := Mood.list(demo.get("moods", []))
	if list.is_empty():
		return
	var i: int = list.map(func(m: Dictionary) -> String: return String(m["id"])).find(String(mood.get("id", "")))
	mood_override = String(list[(i + 1) % list.size()]["id"])
	time_override = ""
	weather_override = ""
	_toast("Stämning: " + String(list[(i + 1) % list.size()].get("label", mood_override)))
	_rebuild()


## Startmenyn visas när demot har en och spelaren inte redan valt något på kommandoraden (tur, bild, mätning).
func _maybe_start_menu() -> void:
	var sm: Dictionary = demo.get("start_menu", {})
	var ua := OS.get_cmdline_user_args()
	if editor != null or sm.is_empty() or cli["tour"] or cli["shot"] != "" or cli["bench"] > 0.0 or "--no-start-menu" in ua or DisplayServer.get_name() == "headless":
		return
	if start_menu == null:
		start_menu = StartMenu.new()
		add_child(start_menu)
		start_menu.setup(sm)
		start_menu.chosen.connect(_on_start_choice)
	start_menu.open()


## Ett val i startmenyn: byt stämning (bygger om om den skiljer sig), ställ kameran och starta turen eller låt
## spelaren gå själv. Esc-menyn har "Till startmenyn" för att välja igen.
func _on_start_choice(it: Dictionary) -> void:
	var want := String(it.get("mood", ""))
	var cur := String(mood.get("id", ""))
	if touring:
		_stop_tour()
	if want != "" and Mood.find(want).get("id", "") != cur:
		mood_override = want
		time_override = ""
		weather_override = ""
		_pending_choice = it
		_rebuild()
		return
	_begin_choice(it)


var _pending_choice: Dictionary = {}


func _begin_choice(it: Dictionary) -> void:
	if it.has("view"):
		_set_view(int(it["view"]))
	if String(it.get("tour", "")) != "":
		_start_tour(String(it["tour"]))
	else:
		fly = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if String(it.get("toast", "")) != "":
		_toast(String(it["toast"]))


func _next_weather() -> void:
	var list: Array = Catalog.shared().of_type("weather")
	if list.is_empty() or style == null:
		return
	list.sort_custom(func(a, b): return int(a.get("order", 0)) < int(b.get("order", 0)))
	var i: int = list.map(func(m): return m["id"]).find(style.weather_id)
	weather_override = list[(i + 1) % list.size()]["id"]
	_rebuild()


func _next_season() -> void:
	var list: Array = _seasons()
	if list.is_empty() or style == null:
		return
	var i: int = list.map(func(m): return m["id"]).find(style.season_id)
	season_override = list[(i + 1) % list.size()]["id"]
	_rebuild()


var _measure_on := false


## Laddningsskärm (demots loading {title, subtitle, hold_s}): svart med text medan världen byggs, tonas bort när
## den är klar och de första bilderna är målade. Inte i skärmdumpar.
func _make_loading() -> void:
	var ld: Dictionary = demo.get("loading", {})
	var ua := OS.get_cmdline_user_args()
	if ld.is_empty() or cli["shot"] != "" or DisplayServer.get_name() == "headless" or "--haunt-verify" in ua or "--no-loading" in ua:
		return
	_loading = CanvasLayer.new()
	_loading.layer = 100
	add_child(_loading)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	bg.add_child(box)
	for it in [[String(ld.get("title", "")), 44, Color(0.78, 0.76, 0.72)], [String(ld.get("subtitle", "")), 22, Color(0.5, 0.48, 0.45)]]:
		if String(it[0]) == "":
			continue
		var lb := Label.new()
		lb.text = it[0]
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.add_theme_font_size_override("font_size", int(it[1]))
		lb.add_theme_color_override("font_color", it[2])
		box.add_child(lb)
	_loading_hold = float(ld.get("hold_s", 2.0))


func _loading_step(delta: float) -> void:
	if _loading == null:
		return
	if ctx == null or _job != null or (painter != null and painter.pending() > 0):
		return
	_loading_t += delta
	if _loading_t < _loading_hold:
		return
	var a := 1.0 - clampf((_loading_t - _loading_hold) / 2.5, 0.0, 1.0)
	_loading.get_child(0).modulate.a = a
	if a <= 0.0:
		_loading.queue_free()
		_loading = null


## --window x,y,w,h: ett ramlöst fönster med klientytan exakt där (skrivbordets bildpunkter), t.ex. det område på en
## projektor som träffar duken (skjutbanans kalibrerade fönster: 2144,86,800,600).
func _place_window() -> void:
	var ua := OS.get_cmdline_user_args()
	var wi := ua.find("--window")
	if wi < 0 or wi + 1 >= ua.size():
		return
	var v := ua[wi + 1].split(",")
	if v.size() != 4:
		return
	if DisplayServer.get_name() == "headless":
		# utan fönster: rotens vy får ändå fönstrets storlek (1/1: den var 64 x 64 bildpunkter, en zombie 20 m bort
		# blev 3 x 4 punkter, och provkörningarnas skott och REGIONS räknas i bildpunkter: boten bommade)
		get_tree().root.size = Vector2i(int(v[2]), int(v[3]))
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(int(v[2]), int(v[3])))
	DisplayServer.window_set_position(Vector2i(int(v[0]), int(v[1])))
	if ua.has("--stdin-shots"):
		# styrd av en värd (skjutbanan) vars eget fönster ligger under: ett klick där får inte dölja spelet
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	_window_want = Rect2i(int(v[0]), int(v[1]), int(v[2]), int(v[3]))
	_window_checks = 0
	_window_until = Time.get_ticks_msec() + 8000


## Fönsterhanteraren kan behålla fönstrets yttre mått när ramen tas bort (klientytan blev listens höjd, 37 px, för
## hög: bilden sträcktes mot värdens kalibrerade yta). Kontrolleras varje bildruta de första sekunderna och sätts om.
var _window_want := Rect2i()
var _window_checks := -1
var _window_until := 0
var _window_set_at := 0 # bildrutan för senaste omställningen: läget och storleken svarar med det begärda en stund


## (Var 15:e bildruta i högst åtta sekunder: en fönsterhanterare som vägrar ska inte hålla uppe starten. Storleken
## prövas mot det som faktiskt ritas, get_visible_rect: window_get_size svarar med den begärda storleken direkt,
## och ritytan följer efter en stund.)
func _hold_window() -> void:
	if _window_checks < 0:
		return
	_window_checks += 1
	var size := DisplayServer.window_get_size()
	var pos := DisplayServer.window_get_position()
	var drawn := Vector2i(get_viewport().get_visible_rect().size)
	var wrong := size != _window_want.size or pos != _window_want.position or drawn != _window_want.size
	var settled := _window_checks - _window_set_at >= 10
	if not wrong and _window_checks > 30 and settled:
		print("[WS] WINDOW %d,%d %dx%d" % [pos.x, pos.y, drawn.x, drawn.y])
		_window_checks = -1
	elif wrong and Time.get_ticks_msec() > _window_until and _window_checks > 30 and settled:
		# fönsterhanteraren vägrar (en docka eller panel där fönstret skulle ligga): bilden ligger inte där
		# värden tror, och det ska synas i loggen
		print("[WS] WINDOW %d,%d %dx%d FEL: ska vara %d,%d %dx%d (fönsterhanteraren flyttade det)" % [pos.x, pos.y,
			drawn.x, drawn.y, _window_want.position.x, _window_want.position.y, _window_want.size.x, _window_want.size.y])
		_window_checks = -1
	elif wrong and _window_checks - _window_set_at >= 15:
		_window_set_at = _window_checks
		# genom rotfönstret: då följer ritytan med (DisplayServer ändrar fönstret men inte Godots rityta)
		get_window().size = _window_want.size
		get_window().position = _window_want.position
		DisplayServer.window_set_size(_window_want.size)
		DisplayServer.window_set_position(_window_want.position)
		print("[WS] WINDOW sätts om: var %dx%d (ritas %dx%d) vid %d,%d" % [size.x, size.y, drawn.x, drawn.y, pos.x, pos.y])


func _process(delta: float) -> void:
	_hold_window()
	_update_read_hint(delta)
	if Prof.spike_ms <= 0.0 and "--spike-log" in OS.get_cmdline_user_args():
		# bildrutor som tar längre än 26 ms (en tappad vid 60 Hz): vad som tog tiden
		Prof.enabled = true
		Prof.spike_ms = 26.0
		Prof.vp_rid = get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(Prof.vp_rid, true)
	Prof.begin("m.all")
	_process_main(delta)
	Prof.end("m.all")


func _process_main(delta: float) -> void:
	Prof.begin("m.pre")
	_poll_job()
	_loading_step(delta)
	_frames_step(delta)
	Prof.end("m.pre")
	poll_t += delta
	if poll_t > 0.5:
		poll_t = 0.0
		# --no-watch: ingen omladdning när världsfilen ändras (provkörningar medan världen byggs om bredvid)
		if not OS.get_cmdline_user_args().has("--no-watch") and not _edit_dirty and (editor == null or not editor.is_dragging()) and FileAccess.file_exists(world_path) and FileAccess.get_modified_time(world_path) != last_mtime:
			if _load_world():
				seed_override = ""
				_rebuild()
			else:
				last_mtime = FileAccess.get_modified_time(world_path)
	if ctx == null:
		return
	Prof.frame()
	Prof.begin("m.avatar")
	Prof.end("m.avatar")
	Prof.begin("m.tour")
	if touring:
		_tour_step(delta)
	elif cli["bench"] <= 0.0 and not menu.visible and not (start_menu != null and start_menu.visible):
		_move(delta)
	Prof.end("m.tour")
	Prof.begin("m.doors")
	_doors_step(minf(delta, 0.1))
	Prof.end("m.doors")
	if avatar:
		var aim := Vector3.ZERO
		if torch and torch.visible:
			aim = -torch.global_transform.basis.z
		avatar.follow(cam.global_position - Vector3(0, eye_height(), 0), cam.global_rotation.y, cam.global_rotation.x, aim)
	Prof.begin("m.torch")
	_torch_step(minf(delta, 0.1) if Engine.get_frames_drawn() > 2 else 1.0)
	Prof.end("m.torch")
	Prof.begin("m.fog")
	if ctx.get("structure") != null:
		var fp := cam.position - Vector3(0, float(demo.get("player", {}).get("eye_m", 1.7)), 0)
		var inside: bool = not ctx.structure.room_near(fp.x, fp.z, fp.y + 0.9).is_empty()
		if dust != null:
			dust.visible = inside
		_indoor_fog(inside, minf(delta, 0.1))
		_indoor_shadows(inside)
	# långa bildrutor (shaderkompilering efter ett bygge) får inte teleportera aktörer
	Prof.end("m.fog")
	var sim := minf(delta, 0.1)
	Prof.begin("m.actors")
	actors.tick(sim, cam.position)
	rules.tick(sim, cam.position)
	Prof.end("m.actors")
	Prof.begin("m.hud")
	_update_hud()
	Prof.end("m.hud")


func _move(delta: float) -> void:
	if not _range.is_empty():
		return # skytten står still framför duken: vyn får inte vridas eller flyttas
	var pl: Dictionary = demo.get("player", {})
	var mv := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or (editor == null and Input.is_physical_key_pressed(KEY_UP)): mv.y += 1
	if Input.is_physical_key_pressed(KEY_S) and not Input.is_physical_key_pressed(KEY_CTRL) or (editor == null and Input.is_physical_key_pressed(KEY_DOWN)): mv.y -= 1
	if Input.is_physical_key_pressed(KEY_D) or (editor == null and Input.is_physical_key_pressed(KEY_RIGHT)): mv.x += 1
	if Input.is_physical_key_pressed(KEY_A) or (editor == null and Input.is_physical_key_pressed(KEY_LEFT)): mv.x -= 1
	var jl := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if jl.length() > 0.2:
		mv += jl
	var jr := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if jr.length() > 0.2:
		yaw -= jr.x * 2.2 * delta
		pitch = clampf(pitch - jr.y * 1.6 * delta, -1.45, 1.45)
	mv = mv.limit_length(1.0)
	var run := Input.is_physical_key_pressed(KEY_SHIFT) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	var speed := float(pl.get("fly_mps", 15.0) if fly else pl.get("walk_mps", 4.0)) * (2.5 if run else 1.0)
	cam.rotation = Vector3(pitch, yaw, 0)
	var fwd := -cam.global_transform.basis.z
	var right := cam.global_transform.basis.x
	if not fly:
		fwd = Vector3(fwd.x, 0, fwd.z).normalized()
		right = Vector3(right.x, 0, right.z).normalized()
	var p := cam.position + (fwd * mv.y + right * mv.x) * speed * delta
	if not fly:
		p.x = clampf(p.x, 1.0, ctx.size - 1.0)
		p.z = clampf(p.z, 1.0, ctx.size - 1.0)
		var rad := float(pl.get("radius_m", 0.35))
		var q := Camera.push_out(world_root, Vector2(p.x, p.z), rad)
		q = ctx.structure.push_out(q, feet_y, rad)
		q = ctx.structure.push_doors(q, feet_y, rad, delta)
		p.x = q.x
		p.z = q.y
	var ground: float = ctx.ground(p.x, p.z, feet_y)
	if fly:
		if Input.is_physical_key_pressed(KEY_SPACE): p.y += speed * delta
		if Input.is_physical_key_pressed(KEY_C): p.y -= speed * delta
		p.y = maxf(p.y, ground + 1.0)
	else:
		# mjukt i trappor och små kanter, men ett fall (trapphål) går fort
		var k := 10.0 if ground > feet_y - 0.4 else 4.0
		feet_y = lerpf(feet_y, ground, 1.0 - exp(-k * delta)) if absf(ground - feet_y) < 3.0 else ground
		eye_y = feet_y + float(pl.get("eye_m", 1.7))
		p.y = eye_y
		# huvudgung: lite upp och ner i stegtakt, en aning lutning
		var moved := Vector2(p.x - cam.position.x, p.z - cam.position.z).length()
		_gait(moved, delta)
		var bob := float(pl.get("head_bob", 0.0)) * clampf(moved / maxf(delta, 0.001) / 3.0, 0.0, 1.0)
		p.y += -cos(_bob_d * TAU) * 0.03 * bob
		cam.rotation.z = sin(_bob_d * PI) * 0.006 * bob
		p = _under_slope(p, feet_y)
	cam.position = p


func _under_slope(p: Vector3, fy: float) -> Vector3:
	var limit: float = ctx.structure.slope_ceiling_at(Vector2(p.x, p.z), fy)
	p.y = minf(p.y, limit - 0.14)
	return p


## Ett kort meddelande nere i bild som tonar bort (inställningar man växlar med tangenter).
func _toast(text: String) -> void:
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_size_override("font_size", 22)
	lb.add_theme_color_override("font_color", Color(0.85, 0.85, 0.8))
	lb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	lb.position.y -= 80
	lb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud.get_parent().add_child(lb)
	var tw := lb.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(lb, "modulate:a", 0.0, 0.8)
	tw.tween_callback(lb.queue_free)


## Gången: _bob_d är stegfasen (ett heltal per steg). Steglängden växer med farten (försiktigt korta steg
## när man går sakta, långa när man springer). Huvudet är som lägst och stegljudet hörs när fasen passerar
## ett heltal (hälen i golvet).
func _gait(moved: float, delta: float) -> void:
	var spd := moved / maxf(delta, 0.001)
	var stride := clampf(0.42 + 0.2 * spd, 0.5, 1.05)
	_bob_d += moved / stride
	if audio:
		audio.gait_phase = _bob_d
		audio.gait_speed = spd


func _update_hud() -> void:
	var msgs: Array = rules.messages
	msg_label.text = "\n".join(msgs.map(func(m): return m[0]))
	hud.visible = hud_visible
	if not hud_visible:
		return
	var season_label: String = style.season.get("label", style.season_id) if style else "?"
	# dygnstiden nämns bara om den skiljer sig från dagsljus (världens standard: ingen daytime alls)
	if style and not style.daytime.is_empty() and float(style.daytime.get("dark", 0.0)) > 0.0:
		season_label += ", " + String(style.daytime.get("label", style.daytime_id))
	var view_name: String = _views()[cur_view]["name"] if not _views().is_empty() else ""
	var t := "WorldScript  |  %s  |  seed %s  |  %s  |  %s  |  vy: %s%s\n" % [doc.get("title", doc.get("world_id", "")), layout["seed"], season_label,
		quality_names[quality], view_name, (("  |  TUR %s (T/G avbryt)" % tour_name) if touring else ("  |  FLYG" if fly else ""))]
	var parts: Array = []
	for k in counts:
		parts.append("%s %d" % [k, counts[k]])
	t += " · ".join(parts) + " · dekor %d\n" % stats.get("decor", 0)
	t += "bygge %d ms%s · %d fps · layout %s\n" % [build_ms, "  (bygger ny…)" if _job != null else "", Engine.get_frames_per_second(), layout_hash.substr(0, 12)]
	if audio and not audio.scape.is_empty():
		var rn: String = String(audio.room_now.get("name", "ute")) if not audio.room_now.is_empty() else "ute"
		t += "ljud: %s%s · %s · senast: %s%s\n" % [audio.scape_id.get_file(), "" if audio.ready_count() > 0 else " (syntetiserar…)", rn, audio.last_event,
			"  (TYST)" if audio.volume_db < -50.0 else ""]
	t += "värld: %s (sparas -> byggs om)\n" % ProjectSettings.globalize_path(world_path)
	t += "Esc meny · T tur · G flygtur · WASD gå · klick+mus titta · Shift spring · F flyg · Y årstid · K tid på dygnet · N seed · Q kvalitet · 1-%d vyer · L lampa · M ljud · F12 bild · H dölj" % _views().size()
	if error_msg != "":
		t += "\n\n⚠ " + error_msg + "\n(behåller förra fungerande versionen)"
	hud.text = t
	hud.add_theme_color_override("font_color", Color(1, 0.6, 0.5) if error_msg != "" else Color(1, 1, 1))


# ---------- bilder och mätning ----------

var _frames_t := -1.0
var _frames_n := 0

## --frames <katalog> <intervall_s> [från_s]: spara bildrutor under en vanlig körning (för att granska förlopp i
## efterhand), valfritt först från tiden från_s (turens tid, annars spelets klocka). Namnet bär tiden:
## f_0012_t065.4.png.
func _frames_step(delta: float) -> void:
	var ua := OS.get_cmdline_user_args()
	var fi := ua.find("--frames")
	if fi < 0 or fi + 2 >= ua.size() or ctx == null or _job != null:
		return
	if _frames_t < 0.0:
		DirAccess.make_dir_recursive_absolute(ua[fi + 1])
		_frames_t = 0.0
		hud_visible = false
	_frames_t -= delta
	if _frames_t > 0.0:
		return
	# utan tur: spelets klocka (demo.game:s _clock) om den finns, så att bilderna går att para ihop med spelets logg
	var ft := tour_t
	if ft == 0.0 and game != null and game.get("_clock") != null:
		ft = float(game.get("_clock"))
	if fi + 3 < ua.size() and ua[fi + 3].is_valid_float() and ft < float(ua[fi + 3]):
		_frames_t = 0.0 # (före starttiden: prövas igen nästa bildruta, första bilden kommer på tiden)
		return
	_frames_t = float(ua[fi + 2])
	var img := get_viewport().get_texture().get_image()
	img.save_png(ua[fi + 1].path_join("f_%04d_t%05.1f.png" % [_frames_n, ft]))
	_frames_n += 1



func _save_shot(path: String) -> String:
	if path == "":
		DirAccess.make_dir_recursive_absolute(_shots_dir())
		path = _shots_dir().path_join("%s_%s_%s_%d.png" % [layout["seed"], style.season_id, quality_names[quality], Time.get_unix_time_from_system()])
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	var c := get_viewport().get_camera_3d()
	# kamerans läge i --cam-form, så att bilden kan tas om från samma ställe
	print("SHOT %s  --cam %.2f,%.2f,%.2f,%.0f,%.0f%s" % [path, c.global_position.x, c.global_position.y, c.global_position.z, rad_to_deg(c.global_rotation.y), rad_to_deg(c.global_rotation.x), ("  tur %.2f s" % tour_t) if touring else ""])
	return path


func _do_shot() -> void:
	hud_visible = false
	while ctx == null or _job != null:
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	while painter.pending() > 0:
		await get_tree().process_frame
	print("PAINTER målade %d bilder" % int(painter.stats["painted"]))
	var ld := OS.get_cmdline_user_args().find("--look-decal")
	if ld >= 0:
		# utvecklarvy: 1,6 m framför graffitibit nummer N
		var dl := world_root.find_children("*", "Decal", true, false)
		if dl.size() > 0:
			var dd: Decal = dl[int(OS.get_cmdline_user_args()[ld + 1]) % dl.size()]
			var ent: Node3D = dd.get_parent().get_parent()
			var outv: Vector3 = ent.global_transform.basis.z.normalized()
			var c := dd.global_position
			cam.global_position = c + outv * 1.6
			cam.look_at(c, Vector3.UP)
			yaw = cam.rotation.y
			pitch = cam.rotation.x
			eye_y = cam.global_position.y
			feet_y = eye_y - eye_height()
			cli["view"] = -1
			print("LOOK-DECAL ", ent.name, " ", c)
	var ck := OS.get_cmdline_user_args().find("--cam")
	if ck >= 0:
		# utvecklarvy: kameran på en plats "x,y,z,yaw,pitch" (grader; yaw 0 = mot -z)
		var cv: PackedStringArray = OS.get_cmdline_user_args()[ck + 1].split(",")
		cam.global_position = Vector3(float(cv[0]), float(cv[1]), float(cv[2]))
		yaw = deg_to_rad(float(cv[3])) if cv.size() > 3 else 0.0
		pitch = deg_to_rad(float(cv[4])) if cv.size() > 4 else 0.0
		cam.rotation = Vector3(pitch, yaw, 0)
		eye_y = cam.global_position.y
		feet_y = eye_y - eye_height()
		cli["view"] = -1
		# --fly: kameran stannar i luften (annars faller man ner på marken som en gående)
		if "--fly" in OS.get_cmdline_user_args():
			fly = true
		print("CAM ", cam.global_position, " yaw ", rad_to_deg(yaw), " pitch ", rad_to_deg(pitch))
	if "--read" in OS.get_cmdline_user_args():
		# utvecklarvy: öppna det läsbara föremålet framför kameran (för att granska pappret)
		for i in 3:
			await get_tree().process_frame
		print("READ ", _read_ahead())
	var lk := OS.get_cmdline_user_args().find("--look-door")
	if lk >= 0 and not door_nodes.is_empty():
		# utvecklarvy: framför dörr nummer N ("N" eller "N:-1" för andra sidan, "N:1:0.6" = avstånd)
		var spec: PackedStringArray = OS.get_cmdline_user_args()[lk + 1].split(":")
		var keys: Array = door_nodes.keys()
		keys.sort()
		var hn0: Node3D = door_nodes[keys[int(spec[0]) % keys.size()]]
		var droot: Node3D = hn0.get_parent()
		var sd := float(spec[1]) if spec.size() > 1 else 1.0
		var dist := float(spec[2]) if spec.size() > 2 else 1.6
		var bz: Vector3 = droot.global_transform.basis.z.normalized() * sd
		var bx: Vector3 = droot.global_transform.basis.x.normalized()
		var c := droot.global_position + Vector3(0, 1.3, 0)
		cam.global_position = c + bz * dist + bx * 0.35
		cam.look_at(c, Vector3.UP)
		yaw = cam.rotation.y
		pitch = cam.rotation.x
		eye_y = cam.global_position.y
		feet_y = eye_y - eye_height()
		cli["view"] = -1
		print("LOOK-DOOR ", keys[int(spec[0]) % keys.size()], " ", c, " av ", keys.size())
	if "--paint-log" in OS.get_cmdline_user_args():
		var ds := world_root.find_children("*", "Decal", true, false)
		var with_tex := 0
		for dd in ds:
			if (dd as Decal).texture_albedo != null:
				with_tex += 1
		print("PAINTER decals=%d med textur=%d" % [ds.size(), with_tex])
		if ds.size() > 0:
			var d0: Decal = ds[0]
			print("PAINTER första ", d0.get_path(), " ", d0.size, " ", d0.texture_albedo, " ", d0.global_position)
	if int(cli["view"]) >= 0:
		_set_view(cli["view"])
	var ua := OS.get_cmdline_user_args()
	var ti := ua.find("--tour-at")
	if ti >= 0 and ti + 1 < ua.size():
		_start_tour(cli["tour_name"])
		tour_t = float(ua[ti + 1]) - 0.6
		_tour_snap = true
	if "--strike" in ua and weather != null:
		weather.strike(1.0)
		weather.hold = 1.0
		for k in 4:
			await get_tree().process_frame
	var hf := ua.find("--haunt-fire")
	if hf >= 0 and hf + 1 < ua.size():
		# bild av en händelse: utlös den och låt den spelas en stund (först när kameran har kommit på plats)
		for i in 40:
			await get_tree().process_frame
		haunt.enabled = true
		print("HAUNT fire %s -> %s" % [ua[hf + 1], haunt.fire(ua[hf + 1])])
		haunt.enabled = false
		haunt.set_process(true)
	if "--menu" in OS.get_cmdline_user_args():
		_toggle_menu()
	var wait := 40
	if "--wait" in OS.get_cmdline_user_args():
		wait = 200
	for i in wait:
		await get_tree().process_frame
	# --fire "u:v;u:v": skott genom punkter på skärmen (andelar 0..1) med --fire-gap sekunders mellanrum
	var fi := ua.find("--fire")
	if fi >= 0 and fi + 1 < ua.size() and breakables != null:
		var gi := ua.find("--fire-gap")
		var gap := float(ua[gi + 1]) if gi >= 0 else 0.8
		for spec: String in ua[fi + 1].split(";"):
			var uv := spec.split(":")
			if uv.size() < 2:
				continue
			var sp := Vector2(float(uv[0]), float(uv[1])) * get_viewport().get_visible_rect().size
			var hit := shoot_at(sp)
			print("FIRE %s -> %s %s %s broke=%s" % [spec, hit.get("kind", "-"), hit.get("surface", ""), hit.get("material", ""), hit.get("broke", false)])
			await get_tree().create_timer(gap).timeout
	# --wait-s N: vänta N sekunder (spelad tid) till, t.ex. för att fånga en händelse mitt i
	var ws := ua.find("--wait-s")
	if ws >= 0 and ws + 1 < ua.size():
		await get_tree().create_timer(float(ua[ws + 1])).timeout
	# --shot-tour-t T: vänta tills turen kommit till T sekunder (turtid, inte väggklocka: laddningshack i
	# början flyttar annars bilden), så att samma bild blir samma varje gång
	var stt := ua.find("--shot-tour-t")
	if stt >= 0 and stt + 1 < ua.size():
		var guard := 0
		while touring and tour_t < float(ua[stt + 1]) and guard < 100000:
			await get_tree().process_frame
			guard += 1
		# --then-s W: sedan W sekunder till (spelad tid): turen står still medan kameran reagerar på något, så
		# en reaktion fångas inte med turtid
		var ths := ua.find("--then-s")
		if ths >= 0 and ths + 1 < ua.size():
			await get_tree().create_timer(float(ua[ths + 1])).timeout
	_save_shot(cli["shot"])
	get_tree().quit()


## Mät en namngiven tur eller första vyns rutt. Vsync är av om --vsync saknas.
func _do_bench() -> void:
	var dur: float = cli["bench"]
	var vsync := "--vsync" in OS.get_cmdline_user_args()
	if not vsync:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	while ctx == null or _job != null:
		await get_tree().process_frame
	while _loading != null:
		await get_tree().process_frame
	for i: int in 30:
		await get_tree().process_frame
	var measure_tour: bool = cli["tour"]
	if measure_tour:
		_start_tour(cli["tour_name"])
	var times := PackedFloat32Array()
	var draws := 0.0
	var prims := 0.0
	var vram := 0.0
	var t := 0.0
	var route: Object = null
	if not measure_tour and not _views().is_empty():
		route = ctx.route(String(_views()[0].get("route", "")))
	var frame_us := Time.get_ticks_usec()
	while t < dur:
		var dt := get_process_delta_time()
		t += dt
		if route != null:
			var pose := Camera.route_pose(ctx, route, lerpf(0.08, 0.92, t / dur), 8.0, 1.7)
			cam.position = pose[0]
			cam.look_at(pose[1], Vector3.UP)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - frame_us) / 1000.0)
		frame_us = now
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		vram = maxf(vram, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	var n := float(times.size())
	var sorted := times.duplicate()
	sorted.sort()
	var pct := func(q: float) -> float: return sorted[clampi(int(q * (sorted.size() - 1)), 0, sorted.size() - 1)]
	var mean := 0.0
	for v in times:
		mean += v
	mean /= n
	print("BENCH renderer=%s driver=%s gpu=%s tour=%s viewport=%s quality=%s vsync=%s season=%s seed=%s hash=%s entities=%d decor=%d frames=%d avg_fps=%.1f p50=%.3fms p95=%.3fms p99=%.3fms max=%.3fms draw_calls=%.0f primitives=%.0fk vram=%.0fMB ram_static=%.0fMB nodes=%d build=%dms" % [
		RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_name(), tour_name if measure_tour else "-", get_viewport().get_visible_rect().size,
		quality_names[quality], "on" if vsync else "off", style.season_id, layout["seed"], layout_hash.substr(0, 12),
		layout["entities"].size(), stats.get("decor", 0), times.size(), 1000.0 / mean, pct.call(0.5), pct.call(0.95), pct.call(0.99), sorted[sorted.size() - 1],
		draws / n, prims / n / 1000.0, vram / 1048576.0, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), build_ms])
	get_tree().quit()


# ---------- meny (Esc / Start) ----------

func _setup_menu(layer: CanvasLayer) -> void:
	menu = PanelContainer.new()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	menu.add_child(vb)
	var title := Label.new()
	title.text = "WorldScript – meny"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	vb.add_child(title)
	for item in [["resume", "Fortsätt"], ["world", ""], ["mood", ""], ["season", ""], ["time", ""], ["weather", ""], ["quality", ""], ["seed", "Ny seed"], ["view", ""],
			["tour", ""], ["fullscreen", ""], ["screen", ""], ["stereo", ""], ["hud", "Visa/dölj text"], ["start", "Till startmenyn"], ["quit", "Avsluta"]]:
		var b := Button.new()
		b.text = item[1]
		b.custom_minimum_size = Vector2(360, 38)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(_on_menu.bind(item[0]))
		vb.add_child(b)
		menu_buttons[item[0]] = b
	var hint := Label.new()
	hint.text = "piltangenter/styrkors + Enter/A · Esc/Start stänger"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	vb.add_child(hint)
	menu.visible = false
	layer.add_child(menu)


func _toggle_menu() -> void:
	if editor != null and editor.is_dragging():
		editor.cancel_drag()
		editor.refresh(world_root, layout)
	if menu.visible:
		menu.visible = false
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_menu()
	menu.visible = true
	menu.reset_size()
	menu.position = (get_viewport().get_visible_rect().size - menu.size) * 0.5
	(menu_buttons["resume"] as Button).grab_focus()


func _refresh_menu() -> void:
	var w := get_window()
	var files := _world_files()
	menu_buttons["world"].text = "Värld: %s (%d av %d)" % [world_path.get_file(), files.find(world_path.get_file()) + 1, files.size()]
	var sl: String = style.season.get("label", style.season_id) if style else "?"
	menu_buttons["season"].text = "Årstid: %s%s" % [sl, "" if season_override == "" else " (ej sparad i världen)"]
	var tl: String = style.daytime.get("label", style.daytime_id) if style else "?"
	menu_buttons["time"].text = "Tid på dygnet: %s%s" % [tl, "" if time_override == "" else " (ej sparad i världen)"]
	var wl: String = style.weather.get("label", "uppehåll") if style else "?"
	menu_buttons["weather"].text = "Väder: %s%s" % [wl, "" if weather_override == "" else " (ej sparat i världen)"]
	menu_buttons["mood"].text = "Stämning: %s" % String(mood.get("label", "ingen"))
	menu_buttons["start"].visible = not (demo.get("start_menu", {}) as Dictionary).is_empty()
	menu_buttons["mood"].visible = not Mood.list(demo.get("moods", [])).is_empty()
	menu_buttons["quality"].text = "Kvalitet: %s" % quality_names[quality]
	menu_buttons["view"].text = "Vy: %s (%d av %d)" % [_views()[cur_view]["name"] if not _views().is_empty() else "-", cur_view + 1, _views().size()]
	menu_buttons["tour"].text = "Guidad tur: %s" % ("på" if touring else "av")
	menu_buttons["fullscreen"].text = "Helskärm: %s" % ("på" if w.mode == Window.MODE_FULLSCREEN else "av")
	menu_buttons["screen"].text = "Skärm: %d av %d" % [w.current_screen + 1, DisplayServer.get_screen_count()]
	menu_buttons["stereo"].text = "3D: %s" % {"off": "av", "anaglyph_rg": "röd/grön", "anaglyph_rc": "röd/cyan", "rows": "radvis"}[stereo.mode if stereo else "off"]


func _on_menu(id: String) -> void:
	var w := get_window()
	match id:
		"resume":
			menu.visible = false
			return
		"world":
			_next_world()
		"season":
			_next_season()
		"time":
			_next_time()
		"mood":
			_next_mood()
		"weather":
			_next_weather()
		"quality":
			quality = (quality + 1) % quality_names.size()
			_rebuild()
		"seed":
			_step_seed(1)
		"view":
			if touring:
				_stop_tour()
			_set_view(cur_view + 1)
		"tour":
			if touring:
				_stop_tour()
			else:
				_start_tour()
		"stereo":
			if stereo:
				stereo.cycle()
		"fullscreen":
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		"screen":
			var fs := w.mode == Window.MODE_FULLSCREEN
			if fs:
				w.mode = Window.MODE_WINDOWED
			w.current_screen = (w.current_screen + 1) % DisplayServer.get_screen_count()
			if fs:
				w.mode = Window.MODE_FULLSCREEN
		"hud":
			hud_visible = not hud_visible
		"start":
			menu.visible = false
			if touring:
				_stop_tour()
			_maybe_start_menu()
			return
		"quit":
			get_tree().quit()
			return
	_refresh_menu()


# ---------- guidad tur (demots "tour") ----------

func _start_tour(name: String = "") -> void:
	touring = true
	tour_t = 0.0
	var ua := OS.get_cmdline_user_args()
	var tf := ua.find("--tour-from")
	if tf >= 0 and tf + 1 < ua.size():
		tour_t = float(ua[tf + 1])
		_tour_snap = true
	tour_name = name if demo.get("tours", {}).has(name) else ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if ctx != null:
		_print_tour_list()


## Inget genom väggar: dörrbladens svängintervall krymps så att de aldrig går in i en vägg (behöver noderna i trädet).
func _fit_doors() -> void:
	if ctx == null or ctx.get("structure") == null:
		return
	var n := WallCheck.fit_doors(ctx.structure, door_nodes)
	if "--wall-check" in OS.get_cmdline_user_args():
		print("WALLDOORS %d dörrar begränsade" % n)


## Utvecklarhjälp (--list-kind <kind>): var föremålen av en kind står. KIND-rader: id, x y z, vridning (grader)
## och en --cam-sträng som tittar på föremålet från 1.6 m framför (lokalt +z).
func _list_kind(kind: String) -> void:
	var objs := world_root.get_node_or_null("Objects")
	if objs == null:
		return
	var stack: Array = [objs]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c.has_meta("entity"):
				var e: Dictionary = c.get_meta("entity")
				if String(e.get("kind", "")).ends_with(kind):
					var nd := c as Node3D
					var p := nd.global_position
					var f := nd.global_transform.basis.z
					var cp := p + f * 1.6
					var yaw_d := rad_to_deg(atan2(f.x, f.z))
					print("KIND %s %.2f %.2f %.2f rot %.0f  --cam %.2f,%.2f,%.2f,%.0f,0" % [e.get("id", "?"), p.x, p.y, p.z, rad_to_deg(nd.global_rotation.y), cp.x, p.y + 1.6, cp.z, yaw_d])
			elif c.get_child_count() > 0:
				stack.append(c)
	if not cli["tour"] and cli["shot"] == "":
		get_tree().quit() # en lista, inget mer att göra


## Utvecklarkontroll (--geo-stats): var trianglarna finns. Summerar trianglar (multimesh: exemplar × mesh) och
## noder per slag (entity-kind eller nodnamn under världen) och skriver de tyngsta som GEO-rader.
func _geo_stats() -> void:
	var by := {}
	var stack: Array = [[world_root, "-"]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var n: Node = it[0]
		var tag: String = it[1]
		if n.has_meta("entity"):
			tag = String((n.get_meta("entity") as Dictionary).get("kind", tag)).get_file()
		elif n.get_parent() == world_root:
			tag = String(n.name)
		var tris := 0
		var mesh: Mesh = null
		var count := 1
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			mesh = (n as MultiMeshInstance3D).multimesh.mesh
			count = (n as MultiMeshInstance3D).multimesh.instance_count
			tag = String(n.name).get_slice("_", 0) + " (mm)"
		if mesh != null:
			for si in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(si)
				var idx: Variant = arr[Mesh.ARRAY_INDEX]
				var nv: int = (idx as PackedInt32Array).size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				tris += nv / 3
			tris *= count
		if not by.has(tag):
			by[tag] = [0, 0]
		by[tag][0] += tris
		by[tag][1] += 1
		for c in n.get_children():
			stack.append([c, tag])
	var keys := by.keys()
	keys.sort_custom(func(x, y): return int(by[x][0]) > int(by[y][0]))
	var total := 0
	for k in keys:
		total += int(by[k][0])
	print("GEO totalt %dk trianglar" % [total / 1000])
	for k in keys.slice(0, 25):
		print("GEO %-22s %7dk tri %5d noder" % [k, int(by[k][0]) / 1000, int(by[k][1])])
	if not cli["tour"] and cli["shot"] == "":
		get_tree().quit()


## Utvecklarkontroll: föremål vars geometri går in i en vägg (--wall-check). Skriver WALLCLIP-rader.
func _wall_check() -> void:
	for i in 3:
		await get_tree().process_frame
	var objs := world_root.get_node_or_null("Objects")
	if objs == null:
		return
	var skip: Array = demo.get("dev", {}).get("wall_check_skip", ["building_shell", "pipe_run", "graffiti", "window_paint", "perimeter_wall"])
	print("WALLFIT %d föremål flyttade ut ur väggar" % int(stats.get("wall_fit", 0)))
	var hits := WallCheck.check(objs, ctx.structure, skip)
	for h in hits:
		print("WALLCLIP %s %s %.3f m vid %s" % [h["id"], h["kind"], float(h["depth"]), str((h["at"] as Vector3).snapped(Vector3.ONE * 0.01))])
		if "--wall-check-v" in OS.get_cmdline_user_args():
			print("   lokalt %s vägg %s" % [str((h["local"] as Vector3).snapped(Vector3.ONE * 0.005)), str(h["wall"])])
			var nd: Node = objs.get_node_or_null(String(h["id"]).replace("/", "_").replace(":", "_"))
			if nd:
				var e: Dictionary = nd.get_meta("entity")
				var rm: Dictionary = ctx.structure.room_at(float(e["x"]), float(e["z"]), float(e["y"]) + 0.5)
				print("   pos (%.2f, %.2f) rot %.0f° data %s rum %s %s" % [float(e["x"]), float(e["z"]), rad_to_deg(float(e["rot"])), str(e.get("data", {})), rm.get("id", "-"), str(rm.get("rect", ""))])
	print("WALLCHECK %d föremål i väggar" % hits.size())


## Turens längd (och med --tour-list varje segment): skrivs när världen finns (bygget går i en tråd).
func _print_tour_list() -> void:
	# --tour-list <namn>: listan för en namngiven tur (utan att köra den)
	var ua0 := OS.get_cmdline_user_args()
	var tli := ua0.find("--tour-list")
	if not touring and tli >= 0 and tli + 1 < ua0.size() and demo.get("tours", {}).has(ua0[tli + 1]):
		tour_name = ua0[tli + 1]
	var tr: Dictionary = demo.get("tours", {}).get(tour_name, demo.get("tour", {})) if tour_name != "" else demo.get("tour", {})
	print("TOUR %s: %.0f s" % [tour_name if tour_name != "" else "standard", Camera.tour_length(tr, ctx)])
	if "--tour-list" in OS.get_cmdline_user_args():
		var acc := 0.0
		for i in (tr.get("segments", []) as Array).size():
			var sg: Dictionary = tr["segments"][i]
			var du := Camera.seg_duration(sg, ctx)
			print("TOUR %2d %6.1f s  hold från %6.1f s  %s" % [i, acc, acc + du, String(sg.get("do", ""))])
			if i == 0 and "--tour-points" in OS.get_cmdline_user_args():
				for dd in ctx.structure.doors:
					print("DOOR %s hinge=%s w=%.2f max=%.2f theta=%.2f state=%s y0=%.1f stuck=%s" % [dd.get("id", ""), dd["hinge"], float(dd["w"]), float(dd["max"]), float(dd["theta"]), str(dd.get("state", "")), float(dd["y0"]), str(dd.get("stuck", dd.get("fixed", "")))])
			if String(sg.get("do", "")) == "rooms" and "--tour-points" in OS.get_cmdline_user_args():
				print("TOURPTS %d %s" % [i, str(Camera.rooms_points(ctx, sg))])
			acc += du + float(sg.get("hold", 0.0))
		if not cli["tour"] and cli["shot"] == "":
			get_tree().quit() # bara listan


## Filmens delar som turen styr: entiteter som kör (drive-segmentens bil), textkort och textremsor.
func _film_step(info: Dictionary) -> void:
	var mv: Dictionary = info["movers"]
	for id in mv:
		if not _film_nodes.has(id) or not is_instance_valid(_film_nodes[id]):
			_film_nodes[id] = world_root.find_child("*" + String(id).replace("/", "_"), true, false)
		var nd: Node3D = _film_nodes[id]
		if nd == null:
			continue
		var m: Array = mv[id]
		nd.position = m[0]
		nd.rotation.y = float(m[1])
		if nd.has_method("set_speed"):
			nd.call("set_speed", float(m[2]))
	var card: Dictionary = info["card"]
	var cap := String(info["caption"])
	if _film_ui == null:
		if card.is_empty() and cap == "":
			return
		_film_ui = _make_film_ui()
	var bg: ColorRect = _film_ui.get_node("bg")
	var t1: Label = _film_ui.get_node("box/t1")
	var t2: Label = _film_ui.get_node("box/t2")
	var cl: Label = _film_ui.get_node("cap")
	var a := float(card.get("a", 0.0))
	bg.color.a = float(card.get("bg", a))
	t1.text = String(card.get("text", ""))
	t2.text = String(card.get("sub", ""))
	t1.add_theme_font_size_override("font_size", int(card.get("size", 52)))
	t1.modulate.a = a
	t2.modulate.a = a
	cl.text = cap
	cl.visible = cap != ""


func _make_film_ui() -> Control:
	var layer: CanvasLayer = hud.get_parent()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.name = "bg"
	bg.color = Color(0, 0, 0, 0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var box := VBoxContainer.new()
	box.name = "box"
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(box)
	for nm in ["t1", "t2"]:
		var l := Label.new()
		l.name = nm
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 52 if nm == "t1" else 22)
		l.add_theme_color_override("font_color", Color(0.93, 0.91, 0.87))
		box.add_child(l)
	var cap := Label.new()
	cap.name = "cap"
	cap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	cap.offset_top = -92
	cap.offset_bottom = -30
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.add_theme_font_size_override("font_size", 26)
	cap.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	cap.add_theme_color_override("font_outline_color", Color.BLACK)
	cap.add_theme_constant_override("outline_size", 10)
	root.add_child(cap)
	layer.add_child(root)
	return root


## Slutskylten: stor text mitt i bilden som tonar fram över en mörknande bild.
func _show_end_card(endc: Dictionary) -> void:
	var layer: CanvasLayer = hud.get_parent()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(box)
	for part in [[String(endc.get("text", "")), 56], [String(endc.get("sub", "")), 22]]:
		if part[0] == "":
			continue
		var l := Label.new()
		l.text = part[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", int(part[1]))
		l.add_theme_color_override("font_color", Color(0.92, 0.9, 0.86))
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 8)
		box.add_child(l)
	root.modulate = Color(1, 1, 1, 0)
	layer.add_child(root)
	_end_card = root
	var tw := root.create_tween()
	tw.tween_property(root, "modulate:a", 1.0, float(endc.get("fade_s", 2.5)))
	tw.parallel().tween_property(dim, "color:a", float(endc.get("dim", 0.55)), float(endc.get("fade_s", 2.5)))


## Turens himmel ("sky": {time, from_s, to_s, atmosphere}): ljuset tonar från världens tid på dygnet mot en annan
## (t.ex. kvällssol till skymning) mellan from_s och to_s; fönster och lyktor tänds via world_dusk. Utan "sky": inget.
func _sky_step(tour: Dictionary) -> void:
	var sk: Dictionary = tour.get("sky", {}) if touring else {}
	var b := 0.0
	if not sk.is_empty():
		if _sky_style == null:
			var d2: Dictionary = _built_doc.duplicate(true)
			d2["time_of_day"] = String(sk.get("time", "dusk"))
			var atm: Dictionary = d2.get("atmosphere", {})
			for k in sk.get("atmosphere", {}):
				atm[k] = sk["atmosphere"][k]
			d2["atmosphere"] = atm
			_sky_style = Style.make(d2, quality_names[quality], style.seed)
		b = smoothstep(float(sk.get("from_s", 0.0)), float(sk.get("to_s", 1.0)), tour_t)
	if absf(b - _sky_b) < 0.002:
		return
	_sky_b = b
	if _sky_style == null:
		return
	Atmosphere.blend(env, sun, style, _sky_style, b)
	RenderingServer.global_shader_parameter_set("world_dusk", lerpf(0.0, float(_sky_style.dark), b))


func _stop_tour() -> void:
	touring = false
	_sky_step({})
	if haunt:
		haunt.ramp = 1.0 # fri gång: som förr
	fly = false
	eye_y = cam.position.y
	feet_y = eye_y - float(demo.get("player", {}).get("eye_m", 1.7))
	yaw = cam.rotation.y
	pitch = cam.rotation.x


func _first_named_tour() -> String:
	var ts: Dictionary = demo.get("tours", {})
	return ts.keys()[0] if not ts.is_empty() else ""


func _tour_step(delta: float) -> void:
	var tour: Dictionary = demo.get("tours", {}).get(tour_name, demo.get("tour", {})) if tour_name != "" else demo.get("tour", {})
	Prof.begin("t.len")
	var total := Camera.tour_length(tour, ctx)
	Prof.end("t.len")
	if total <= 0.0:
		_stop_tour()
		return
	haunt.ramp = clampf(tour_t / total, 0.0, 1.0)
	# turen står still vid början (men visar redan sin första bild, t.ex. titelkortet) medan laddningsskärmen tonar
	# bort, och tills bildtakten är jämn (20 lugna bilder i rad: i början kompileras shaders och bilderna hackar,
	# annars springer man fram i ryck, som snabbspolat)
	var hold: bool = _loading != null and (_loading.get_child(0) as CanvasItem).modulate.a > 0.5
	if tour_t <= 0.0 and cli["shot"] == "":
		_tour_calm = _tour_calm + 1 if delta < 0.045 else 0
		if _tour_calm < 20:
			hold = true
	if _react_t <= 0.0 and not hold:
		# ett hack (shaderkompilering, laddning) får inte hoppa över en bit av turen: då går turen långsammare en stund
		var dt := minf(delta, 1.0 / 30.0)
		for th in Camera.tour_haunts(tour, ctx):
			if tour_t < float(th[0]) and tour_t + dt >= float(th[0]):
				# turens egna händelser hör till turen: de går även när slumpens händelser är av (bilder utan ljud)
				var was: bool = haunt.enabled
				haunt.enabled = true
				haunt.fire(th[1])
				haunt.enabled = was
		tour_t += dt
	# --tour-until T: avsluta när turen nått T sekunder (korta inspelningar av ett ställe med --tour-from)
	var tu := OS.get_cmdline_user_args().find("--tour-until")
	if tu >= 0 and tour_t >= float(OS.get_cmdline_user_args()[tu + 1]):
		get_tree().quit()
	if "--fps-log" in OS.get_cmdline_user_args() and not _measure_on:
		_measure_on = true
		Prof.enabled = true
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if "--fps-log" in OS.get_cmdline_user_args() and int(tour_t / 10.0) != int((tour_t - delta) / 10.0):
		if Prof.enabled:
			print("PROF " + Prof.report())
			if reflections != null:
				var names: Array = []
				for pp in reflections._pool:
					if pp["owner"] != null and is_instance_valid(pp["owner"]):
						var o: Node = pp["owner"]
						names.append("%s@%s %s" % [o.name, o.get_parent().name, (pp["vp"] as SubViewport).size])
				print("MIRRORS ", names)
		print("FPS t=%.0f %d draws=%d prims=%dk objs=%d gpu_ms=%.1f cpu_ms=%.1f proc_ms=%.1f" % [tour_t, Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
			RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu(),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	# slutskylt (turens "end": {text, sub, at_s, hold_s}): visas när turen är slut, eller at_s sekunder före slutet
	var endc: Dictionary = tour.get("end", {})
	if not endc.is_empty() and _end_card == null and tour_t >= total - float(endc.get("at_s", 0.0)):
		_show_end_card(endc)
	if tour_t >= total:
		if not endc.is_empty() and float(endc.get("hold_s", 0.0)) > 0.0 and _end_hold < float(endc["hold_s"]):
			_end_hold += delta
			tour_t = total - 0.001
			return
		_end_hold = 0.0
		if "--tour-once" in OS.get_cmdline_user_args():
			get_tree().quit() # en varv (filminspelning)
			return
		if _end_card:
			_end_card.queue_free()
			_end_card = null
		tour_t = 0.0
		if tour.get("cycle_seasons", false):
			_next_season()
		if tour.get("cycle_times", false):
			_next_time()
	# dörrar som turen själv öppnar och stänger (titta in): bladen följer manuset, knarr via farten
	Prof.begin("t.doors")
	var tdl: Array = Camera.tour_doors(tour, tour_t, ctx)
	Prof.end("t.doors")
	for dt2 in tdl:
		var dd: Dictionary = ctx.structure.doors[dt2[0]]
		var th_new: float = dt2[1]
		dd["vel"] = (th_new - float(dd["theta"])) / maxf(delta, 0.001)
		dd["theta"] = th_new
		dd["pushed"] = true
		dd["held_ms"] = Time.get_ticks_msec() # manuset styr bladet: kroppens knuffar rör det inte (structure.push_doors)
	Prof.begin("t.pose")
	var pose: Array = Camera.tour_pose(tour, tour_t, ctx, layout, actors, demo)
	Prof.end("t.pose")
	# stopp i promenaden: en rädd blick eller en vändning höjer pulsen, ett snabbt andetag
	Prof.begin("t.pause")
	var pz: Array = Camera.tour_pause(tour, tour_t, ctx)
	Prof.end("t.pause")
	if str(pz[0]) != _pause_kind:
		_pause_kind = str(pz[0])
		if _pause_kind == "listen" and dread:
			dread.hold_breath(2.2)
		if _pause_kind in ["glance", "turn"]:
			if dread:
				dread.bump(0.07)
			# ett andetag när turen stannar och tittar (demots player.breath_sound, om det finns)
			var bs := String(demo.get("player", {}).get("breath_sound", ""))
			if audio and bs != "":
				audio.play(bs, "player", -17.0)
		if "--haunt-log" in OS.get_cmdline_user_args() and _pause_kind != "":
			print("TOUR t=%.1f stopp: %s" % [tour_t, _pause_kind])
	_sky_step(tour)
	var finfo: Dictionary = Camera.tour_info(tour, tour_t, ctx)
	_film_step(finfo)
	if int(finfo["seg"]) != _film_seg:
		if bool(finfo["cut"]):
			_tour_snap = true
		_film_seg = int(finfo["seg"])
	var p: Vector3 = pose[0]
	if ctx.structure.walks.is_empty():
		p.y = maxf(p.y, ctx.height(p.x, p.z) + 1.2)
	var prev := _tour_base
	var snap := tour_t <= 0.1 or _tour_snap
	_tour_base = p if snap or bool(finfo["rigid"]) else _tour_base.lerp(p, 1.0 - exp(-6.0 * delta))
	Prof.begin("t.collide")
	_tour_collide(prev, p, delta, snap)
	Prof.end("t.collide")
	if "--clip-log" in OS.get_cmdline_user_args() and not snap:
		_clip_check(prev)
	if "--door-log" in OS.get_cmdline_user_args() and int(tour_t * 4.0) != int((tour_t - delta) * 4.0):
		for d in ctx.structure.doors:
			if (d["hinge"] as Vector2).distance_to(Vector2(cam.position.x, cam.position.z)) < 2.0 and absf(float(d["y0"]) - (_tour_base.y - 1.7)) < 1.0:
				print("DOORLOG t=%.2f %s theta=%.2f [%.2f..%.2f] cam=(%.2f, %.2f) yaw=%.0f" % [tour_t, d["id"], float(d["theta"]), float(d["min"]), float(d["max"]), cam.position.x, cam.position.z, rad_to_deg(cam.rotation.y)])
	var moved := Vector2(_tour_base.x - prev.x, _tour_base.z - prev.z).length()
	if bool(finfo["rigid"]):
		moved = 0.0 # en kameraåkning går inte: inga steg, ingen huvudgung
	_gait(moved, delta)
	var spd_now := moved / maxf(delta, 0.001)
	# springer man gungar huvudet lite mer (×1,35 vid 3 m/s; mer ser snabbspolat ut); takten följer stegen (samma fas som stegljuden)
	var bobk := float(demo.get("player", {}).get("head_bob", 0.0)) * clampf(spd_now / 1.2, 0.0, 1.0) * (1.0 + 0.35 * clampf((spd_now - 1.3) / 1.7, 0.0, 1.0))
	var bob := Vector3(0, -cos(_bob_d * TAU) * 0.028, 0) + cam.global_transform.basis.x * sin(_bob_d * PI) * 0.018
	var tour_eye := _tour_base + bob * bobk
	cam.position = _under_slope(tour_eye, _tour_base.y - eye_height()) if not bool(finfo["rigid"]) else tour_eye
	if "--pos-log" in OS.get_cmdline_user_args() and int(tour_t * 2.0) != int((tour_t - delta) * 2.0):
		print("POS t=%.1f bas=(%.2f, %.2f, %.2f) mål=(%.2f, %.2f, %.2f) öga_y=%.2f" % [
			tour_t, _tour_base.x, _tour_base.y, _tour_base.z, p.x, p.y, p.z, cam.position.y])
	var look: Vector3 = pose[1]
	var rate := 3.0
	if _react_t > 0.0:
		# reaktion: blixtsnabb vändning mot ljudet, sedan söker lampan av platsen
		_react_t -= delta
		var el := _react_dur - _react_t
		rate = 16.0 if el < 0.45 else 5.0
		var side := cam.global_transform.basis.x
		look = _react_pos + side * sin(el * 2.1) * 1.4 * clampf(el - 0.45, 0.0, 1.0) + Vector3(0, sin(el * 3.3) * 0.35, 0)
	# turen tittar inte brant uppåt (trappor mot ett brandhål i taket) eller rakt ner
	var ld := look - cam.position
	var flat := Vector2(ld.x, ld.z).length()
	if bool(finfo["rigid"]):
		rate = 10.0
	if flat > 0.01 and _react_t <= 0.0 and not bool(finfo["steep"]):
		ld.y = clampf(ld.y, -flat * 0.9, flat * 0.36)
		look = cam.position + ld
	_tour_look_d = look.distance_to(cam.position)
	var want := cam.global_transform.looking_at(look, Vector3.UP).basis.get_rotation_quaternion()
	var have := cam.global_transform.basis.get_rotation_quaternion()
	cam.quaternion = want if snap else have.slerp(want, 1.0 - exp(-rate * delta))
	_tour_snap = false
