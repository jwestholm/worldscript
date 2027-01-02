extends CanvasLayer
## NATTRONDEN (spelregler, inte motor): skräck på räls. Kameran går genom byggnaden steg för steg; vid mötena stannar
## den och en zombie i taget kommer emot skytten. Huvudskott dödar direkt, kroppen tål två (tunga: tre), ett benskott
## fäller zombien som kryper vidare, en armträff tar armen. Når en zombie fram greppar den: ett liv borta.
## Inga poäng och ingen text om träffar: den enda texten i bilden är radiomeddelandena (text-stegen, vägvalens och
## slutets). Allt går fortfarande sönder när det skjuts, bara utan poäng.
## Vid vägvalen lutar man sig åt vänster eller höger (Kinect via värdens LEAN, på skärmen muspekaren eller Q/E);
## lutningen flyttar också kameran lite åt sidan, så att man kan kika runt hörn och bakom saker.
##
## Demot: "game": "res://content/games/nattronden/game.gd", "game_data": {"lives": 3, "kind": "zombie",
##   "steps": [...], "branches": {"A": [...], "B": [...]}}. Stegen (i ordning; ett vägval lägger in grenens steg):
##   {"go": [[x, z], ...], "mps": 1.2, "look": [x, z]}   dukens punkt går längs linjen (kameran står bakom duken)
##   {"turn": [x, z]}                                    vänd mot punkten
##   {"wait": s}  {"text": "rad", "s": 2.5, "voice": "lena_01"}   vänta, text mitt i bilden (radion); voice: repliken
##                                                      som ljud, <voice_dir>/<voice>.wav (radion, högtalarna)
##   {"turn": [x, z], "s": 1.2, "pitch": -50}               vänd blicken (pitch: grader upp/ned; gå-stegen rätar upp den)
##   {"scare": "flicker" | "lights_out" | "push" | "figure" | "knock", "at": [x, z], "to": [x, z], "s": 1.0}
##                                                      knock: slag i ett rör vid "at" ("times": sekunder, "y": höjd)
##                                                      horde: stön och vrål från många ("points", "n", "db")
##   {"end": true, "text": ..., "voice": ..., "drop": true}  slutet; drop: hoppet ner (svart på en gång och en duns)
##   {"encounter": [{"at": [x, z], "path": [[x, z], ...], "role": "larare", "time_s": 12, "start": "stand" | "crouch" | "feed" | "crawl" | "burst",
##                   "extra_hits": 0, "delay": 0, "id": "vakt", "face": [x, z], "start_at": [x, z]}]}
##                                                      zombier, en i taget (nästa när förra är nere); start_at: där den
##                                                      står från början om den går dit "at" säger före mötet (figure)
##                                                      burst: bakhåll, bryter igenom det som står vid "burst": [x, z]
##                                                      (en plankdörr, ett skåp) och rusar på en gång, utan förvarning;
##                                                      "tear_s": sekunder den river plankorna först (grymtar, syns)
##                                                      "params": till zombiens kind (t.ex. outfit_mesh)
##   Zombierna finns i byggnaden från början (de dyker aldrig upp ur tomma luften): de står vända mot "face" (stand),
##   hukar (crouch) eller ligger som döda på golvet (crawl) där "at" säger, och vaknar vid sitt möte (eller när de
##   blir skjutna). {"scare": "figure", "zombie": id, "to": [x, z], "s": 3.5} låter en sovande zombie gå någon
##   annanstans (gestalten man skymtar), och mötet tar den sedan där den står.
##   {"choose": {"left": {"label": "...", "branch": "B"}, "right": {...}, "default": "right", "s": 7,
##               "text": "LENA: ...", "voice": "lena_val"}}   vägval: bara pilar i bilden, radion säger vägarna
##   {"kick": [x, z], "n": 4, "gap": 0.75}   sparka sönder plankdörren framför (ingen fot syns; plankorna flyger in)
##   {"hatch_open": [x, z], "s": 1.4}   fäll upp golvluckan närmast punkten (sorten har open(root, f); skrapar i plåt)
##   {"hush": {"s": 7.5, "branch": "STORM", "watch": ["torg_"], "text", "voice"}}   håll tyst: ett skott lägger in grenen
##   banans "crouch_m" / "look_down_deg": trånga banor, ögat lägre och blicken lite ned
##   {"end": true, "text": "LENA: ...", "voice": "lena_slut"}   slut; game_data.lost: {"text", "voice"} när liven är slut
## Skotten tas före världen (intercept), mot där zombierna var när skottet gick (age_s), som i FRAMRYCKNING.
## Skydd är verkligt: kulan går genom papp, glas, tyg, tunt trä och regelväggar (gips) och tar zombien bakom om den har
## energi kvar (breakables.trace); betong, tegel och tjockt trä stoppar. Det den går igenom går sönder som vanligt.
## Mot hårda ytor (betong, sten, plåt, golvet) studsar kulan ibland när den tar snett; en studs kan träffa en zombie.

const RangeView = preload("res://engine/player/range_view.gd")
const HeliCabin = preload("res://content/games/nattronden/heli_cabin.gd")
const HeliModel = preload("res://content/games/nattronden/heli_model.gd")
const Catalog = preload("res://engine/core/catalog.gd")
const CHARGE_M := 3.8 # så nära rusar zombien sista biten (vrål, dubbel fart): zombiefilm, inte stapplande docka
const CHARGE_X := 2.4
const SPOT_M := 7.5 # så nära ser en gående zombie skytten första gången: stannar, vrålar, kommer fortare (31/12)
const SPOT_S := 1.0
const ACTIVE := ["warn", "rise", "walk", "crawl", "grab", "reel", "trip", "tear", "spot", "cgrab"]
const Companions = preload("res://content/games/nattronden/companions.gd")
const KICK_MAX_M := 0.75 # småsaker (fotavtryck högst så stort) sparkas undan när man går
const HIST_S := 1.0
const WARN_S := 2.0 # förvarning (ljuset fladdrar) innan zombien syns
const CHOOSE_HOLD_S := 1.0
const MIN_HIT_J := 40.0 # så lite energi kvar räknas ändå som en träff (kulan tränger in)
## Studsar: [sannolikhet vid helt flack träff, största vinkel mot ytan (grader)]
const HARD := {"concrete": [0.7, 22.0], "brick": [0.5, 18.0], "stone": [0.6, 20.0], "metal": [0.8, 30.0], "floor": [0.5, 14.0],
	"ceramic": [0.3, 12.0], "plaster": [0.25, 10.0]}

var main: Node = null
var brk: Node = null
var data: Dictionary = {}
var lives := 3
var shots := 0
var hits := 0
var heads := 0
var killed := 0
var _steps: Array = []
var _si := 0
var _step_t := 0.0
var _state := "load" # load | play | over | done
var _clock := 0.0
var _started := false
var _root: Node3D = null
var _splats: Array = []   # blodstänken på väggar och golv (de äldsta tas bort)
static var _blood_texs: Array = []
var _kind: Object = null
# kameran
var _sp := Vector2.ZERO # dukens punkt
var _dir := Vector2(0, -1) # blickriktning i planet
var _floor := 0.0
var _go_i := 0
var _turn_from := 0.0
var _turn_to := 0.0
var _lean := 0.0 # utjämnad, -1..1
var _room_l := 9.0 # fritt åt vänster och höger om dukens punkt (kika inte in i väggen)
var _room_r := 9.0
var _room_i := 0 # vilken av de sex strålarna som går nu
var _room_free := 2.0
var _mv_prev := Vector3.ZERO   # rörelsemätning (ryck): förra kamerapos/yaw, fart och vinkelfart
var _mv_v := 0.0
var _mv_w := 0.0
var _mv_yaw := 0.0
var _mv_stops := 0
var _mv_still := 0.0
var _mv_flips := 0
var _peek := 0.0 # kamerans sidoförskjutning just nu (m), glider mot lutningen
var _bob := 0.0
# möten
var zombies: Array = [] # {node, pos, yaw, state, hp, t, speed, target, hist, first, grabbed, role}
var _queue: Array = []
var _by_id := {} # zombiens id -> zombien (alla utplacerade från början)
# vägval
var _choice_hold := 0.0
var _choice_side := 0
var _choice_armed := 0      # sidan man klivit ut åt (väntar på att man kliver tillbaka till skjutplatsen)
var _choice_by_key := false # (1/1 kväll) vald med piltangent: Enter bekräftar (om Kinect inte fungerar)
var _choice_centred := false # har stått i mitten sedan valet började (den som redan står åt sidan väljer inte)
var _brief_pending := false # nästa bana börjar med en paus: briefing på radion, tavlan lappas, Enter/handen upp
var _brief_t := 0.0
var _brief_said := 0.0
var _pause_icon: Control = null
var _patch_icon: Control = null # pausens tavla-ikon (lappa/markera tavlan), syns när Lena sagt sitt
var _brief_hint: Label = null
# bild
var _feed: Control
var _flash: ColorRect
var _meter: Control
var _meter_l: Label
var _meter_r: Label
var _meter_fill: ColorRect
var _meter_c: Label # mitten (skjutplatsen): blinkar när en sida är vald = kliv tillbaka hit
var _shake := 0.0
var _lights_off: Array = []
var _bo_t := 0.0         # mörkerglappet: sekunder kvar (alla ljus släckta, ficklampan också)
var _bo_next := 0.0      # klockan för nästa glapp (game_data.blackout_every: [min, max] s)
var _bo_lights: Array = [] # ljusen som glappet släckte (tänds igen efteråt)
var _bo_rng := RandomNumberGenerator.new()
var _dust: GPUParticles3D = null
var _snaps: Array = []     # bakåtspolningen: [klocka, _sp, _dir, _si, _go_i, _step_t, {zombie-index: [pos, yaw]}] var 0,1 s
var _snap_t := 0.0
var _rw: Dictionary = {}   # pågående bakåtspolning: t, längd, från/till, kameran med eller inte
var _rw_fx: ColorRect = null
var _rw_mat: ShaderMaterial = null
var _rw_icon: Control = null
var _first_dir := {} # skott -> första riktningen (en studs har en annan)
var _kick_t := 0.0
var _vis_turn := 0
var _heart_t := 0.0
## Spelets ljud per roll (game_data.sounds byter ut): zombiernas läten och steg, förvarningen, skrämslarna.
const SND := {"roar": "zombie_roar", "groan": "zombie_groan", "drag": "step_debris", "warn": "floor_creak", "sting": "stinger",
	"heart": "heartbeat", "hit": "soft_splat", "fall": "thud", "grab": "breath", "flicker": "light_hum",
	"out": "bulb_pop", "figure": "far_steps", "knock": "pipe_bang", "burst": "wood_crack", "drop": "thud",
	"death": "zombie_death", "strain": "zombie_groan", "tear": "wood_crack", "hatch": "door_hinge_metal"}
var _voice: AudioStreamPlayer = null
var _black: ColorRect = null
var _pitch := 0.0      # blicken upp/ned (radianer; turn-stegets "pitch" i grader)
var _pitch_from := 0.0
var _near := ""        # set_near_target(): värden såg ett hål inne i det målets ruta
const GO_ACCEL := 0.9     # gången: m/s² (tar fart och bromsar)
const TURN_W := 1.8       # blickens högsta vridfart i gången (rad/s)
const TURN_ACC := 4.0     # och hur fort vridfarten ändras (rad/s²)
const LOOK_LEAD_M := 1.5  # gå-stegets "look": blicken börjar vända dit så här långt före slutet
const LOW_PAD_M := 0.07  # liggande/krypande: så mycket tjockare träffytor
const NEAR_M := 0.3     # så nära kroppen räknas en sådan träff
var _cue_done := {}    # Lenas reaktioner som redan sagts på banan
var _block := {}       # vägspärren som ska skjutas sönder (steget "block")
var _block_hits := 0
var _block_shots := {}
var _block_pre: Array = []
var _block_ray_shot := -1 # skottet som redan räknats som "nära" (samma skott ska inte räknas igen som träff)
var _block_hint_t := 0.0
var _co                # medföljarna (companions.gd): Lena, Emma, mamman (bana 4-6)
var _flags := {}       # banans lägen som händelser satt (power_out: strömmen gick); repliker kan ha "alt" efter dem
var _ev_done := {}     # händelser (on_break) som redan hänt på banan
var _cue_q: Array = []  # [senast, meddelande] som väntar på att radion blir tyst
var _radio_until := 0.0 # klockan när radions replik är slut
var _gate := 1.0       # rutten: 1 = går, 0 = står (glider mjukt, inga ryck när den stannar och går igen)
var _seen_ago := 9.0   # sekunder sedan en vaken zombie senast syntes i bild (hysteres: blicken släpper först efter 1,2 s)
var _spd := 0.0        # gångfarten just nu (m/s): tar fart och bromsar in före stopp
var _wv := 0.0         # blickens vridfart just nu (rad/s), mjuk
var _peek_v := 0.0     # kikandets sidofart (m/s), fjädrande
var _tw := 0.0         # vridfart mot ett hot utanför bild (rad/s), mjuk
var _eyes_t := 0.0     # så länge en vaken zombie syns i bild (s); blicken står still då
var _down := 0.0       # blicken ned mot en krypare nära fötterna (annars är den under bildens nederkant)
var _later: Array = [] # [klocka, roll, punkt, db]: ljud som spelas senare (knackningarna)
var _kicked := {} # entitet -> klockan när den sparkades (sparka inte samma sak varje bildruta)
var _kick_anim := -1.0 # sekunder sedan en spark mot en dörr (kameran rycker fram), -1 = ingen
## Stötar mot en plankdörr, en planka per bildruta: dörrens mesh byggs om när en planka lossnar, så fler stötar i
## samma bildruta träffar ingenting (31/12: bara en planka per spark och per genombrott gick sönder).
## [at, dir, energy, impulse, cause]
var _imp_q: Array = []
var _level := 0        # banan (game_data.levels): skolan, kulverten ...
var _carry := -1       # liven som följer med till nästa bana (-1: ny omgång)
## Hela omgångens räkning (alla banor) till slutkortet: skott, träffar, huvudskott, dödade, sönderskjutna saker, tid
var _run := {}
var _broken := {} # den här banans sönderskjutna föremål (entitet -> true)
var _lvl_clock0 := 0.0
var _card: Control = null
var _base: Dictionary = {}
var _duck := 0.0       # så mycket lägre ögat är just nu (huka under rör: game_data.ducks)
var _hold := 0.0       # paus efter en död (ladda om): rutten står still så här länge # game_data som den kom (data = grunden med banans nycklar)


func setup(main_node: Node, breakables: Node, game_data: Dictionary) -> void:
	main = main_node
	if _co == null:
		_co = Companions.new(self)
	brk = breakables
	data = game_data
	_base = game_data
	# flera banor i följd (game_data.levels: [{world, steps, branches, ...}]): banans nycklar läggs över grunden;
	# fel värld laddad: byt, setup() kommer igen när den står klar
	var levels: Array = game_data.get("levels", [])
	if not levels.is_empty():
		var wf := String(main.call("world_file")) if main.has_method("world_file") else ""
		var ua := OS.get_cmdline_user_args()
		var li := ua.find("--nr-level")
		var lvl_arg := ua[li + 1] if li >= 0 and li + 1 < ua.size() else OS.get_environment("NR_LEVEL") # (skjutbanan: miljön)
		if lvl_arg != "" and _carry < 0 and not has_meta("nr_level_done"):
			set_meta("nr_level_done", true)
			_level = clampi(int(lvl_arg) - 1, 0, levels.size() - 1)
		elif _level >= levels.size() or String((levels[_level] as Dictionary).get("world", "")) != wf:
			# (bana 4 och 5 delar värld: banan man var på, eller nästa, gäller före den första med världen)
			for k: int in levels.size():
				if String((levels[k] as Dictionary).get("world", "")) == wf:
					_level = k
					break
		var lv: Dictionary = levels[_level]
		if String(lv.get("world", "")) != wf and main.has_method("load_world"):
			_state = "wait"
			main.call("load_world", String(lv["world"]))
			return
		data = game_data.duplicate()
		data.merge(lv, true)
	if brk != null:
		brk.set("deflect", Callable(self, "_deflect"))
		if brk.has_signal("flew") and not brk.is_connected("flew", _on_flew):
			brk.connect("flew", _on_flew)
		if brk.has_signal("fell") and not brk.is_connected("fell", _on_fell):
			brk.connect("fell", _on_fell)
		if brk.has_signal("struck") and not brk.is_connected("struck", _on_struck):
			brk.connect("struck", _on_struck)
		if brk.has_signal("broke") and not brk.is_connected("broke", _on_broke):
			brk.connect("broke", _on_broke)
	if _feed == null:
		_build_ui()
	_started = true
	_new_game()


## Liv vid start: banans "lives", eller --nr-lives N (en visning där boten spelar hela spelet som en film)
func _lives0() -> int:
	var ua := OS.get_cmdline_user_args()
	var k := ua.find("--nr-lives")
	if k >= 0 and k + 1 < ua.size():
		return maxi(1, int(ua[k + 1]))
	if OS.has_environment("NR_LIVES"):
		return maxi(1, int(OS.get_environment("NR_LIVES")))
	return int(data.get("lives", 3))


func _new_game() -> void:
	if _carry <= 0:
		# en ny omgång (inte nästa bana): slutkortets räkning börjar om
		_run = {"shots": 0, "hits": 0, "heads": 0, "killed": 0, "broken": 0, "time": 0.0, "lives0": _lives0()}
		_ammo_used = 0
		if _co != null:
			_co.reset_game(_level)
	_broken = {}
	_lvl_clock0 = _clock
	lives = _carry if _carry > 0 else _lives0()
	if data.has("lives_min") and not OS.get_cmdline_user_args().has("--nr-lives"):
		lives = maxi(lives, int(data["lives_min"])) # (bana 4-6: en ny bana börjar med minst så många liv)
	_log("LIVES %d" % lives)
	_carry = -1
	shots = 0
	hits = 0
	heads = 0
	killed = 0
	_assign_ids()
	_steps = (data.get("steps", []) as Array).duplicate(true)
	_si = 0
	_step_t = 0.0
	_state = "load"
	_clear_zombies()


func can_shoot() -> bool:
	if brk != null and brk.has_method("is_ready") and not bool(brk.call("is_ready")):
		return false
	return _state == "play"


var _end_clock := -100.0
const OVER_RETRY_S := 12.0   # (2/1) förlorat: banan börjar om av sig själv (1/1 kväll stod bilden svart i 4,5 min)


## Efter slutet: förlorat -> samma bana om (Enter, ett skott efter 9 s, eller av sig själv efter OVER_RETRY_S);
## vunnet -> slutkortet står kvar tills Enter, som börjar om från bana 1 (ett skott gör inget: 1/1 kväll
## startade ett sent skott om sista banan mitt i slutkortet).
func _end_step() -> void:
	if _state == "over" and _clock - _end_clock > 3.0 and (_key_hit([KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
			or _clock - _end_clock > OVER_RETRY_S):
		_log("RETRY bana %d" % (_level + 1))
		_restart(false)
	elif _state == "done" and _card != null and is_instance_valid(_card) and _clock - _end_clock > 5.0 \
			and _key_hit([KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
		_log("RESTART från bana 1")
		_restart(true)


func _restart(from_first: bool) -> void:
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	_card = null
	_state = "load"
	var levels: Array = _base.get("levels", [])
	if from_first and _level != 0 and levels.size() > 0 and main.has_method("load_world"):
		_level = 0
		_carry = -1
		_clear_zombies()
		main.call("load_world", String((levels[0] as Dictionary).get("world", "")))
	elif main != null and main.has_method("reset_world"):
		main.call("reset_world")


func click() -> void:
	# skjutbanans träff kan komma upp till 8 s efter skottet (skanning, objektfråga): ett skott mot sista zombien får
	# inte starta om spelet, bara ett skott när slutbilden har stått en stund; slutkortet efter vinsten står kvar
	if _state == "done" and _card != null and is_instance_valid(_card):
		return
	if (_state == "over" or _state == "done") and _clock - _end_clock > 9.0:
		if _card != null and is_instance_valid(_card):
			_card.queue_free()
		_card = null
		_state = "load"
		if main != null and main.has_method("reset_world"):
			main.call("reset_world")


var _keys: Array = []        # (1/1 kväll) tangenttryck sedan förra bildrutan (skjutbanans KEY LEFT/RIGHT/ENTER varar en bildruta)


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo:
		_keys.append((ev as InputEventKey).keycode)
		if OS.has_environment("NR_DBG_KEYS"):
			_log("KEY_IN %d" % (ev as InputEventKey).keycode)


var _keys_held := {}
var _keys_frame: Array = []  # de som kom före den här bildrutan (_process tar över dem)


func _key_hit(codes: Array) -> bool:
	for k: Variant in codes:
		if _keys_frame.has(k):
			_keys_frame.erase(k)
			return true
	return false


var _block_shots0 := 0
var _ammo_used := 0          # (1/1 kväll) skott i hela omgången: magasinen i game_data "magazines" (18, 18, 15)
var _reload_at := -1.0       # klockan när magasinpausen ska börja (skottet hinner avgöras först)
var _mag_hint: Label = null


func shot(_hit: Dictionary) -> void:
	if _state == "play":
		shots += 1
		_ammo_used += 1
		var acc := 0
		for m: Variant in _base.get("magazines", []):
			acc += int(m)
			if _ammo_used == acc:
				_reload_at = _clock + 1.2
				_log("MAG tomt efter %d skott" % _ammo_used)
		if _flags.has("lured"):
			_horde_shot()
		_zombie_assist(_hit)


var _za_z: Dictionary = {}   # (2/1) skyddsnätet för zombier: den ensamma zombien man skjuter på, och antal skott utan träff
var _za_n := 0


## (2/1) Skyddsnät som för spärrarna (block_assist): riktiga CO2-hål i tejp syns ibland inte för skjutbanan (1/1 kväll
## fick man skjuta nästan ett magasin på samma zombie). Är det bara EN levande zombie i bild och går zombie_assist skott
## i rad utan zombieträff (skjutbanans MISS eller ett hål bredvid), så faller den ändå. Bara spelet: skjutbanans
## träffdetektion är orörd. 0 stänger av.
func _zombie_assist(hit: Dictionary) -> void:
	var assist := int(_base.get("zombie_assist", 5))
	if assist <= 0 or not _intro.is_empty() or not _block.is_empty():
		_za_z = {}
		_za_n = 0
		return
	if String(hit.get("kind", "")) == "zombie" or String(hit.get("kind", "")) == "companion":
		_za_z = {}
		_za_n = 0
		return
	var cam3 := get_viewport().get_camera_3d()
	if cam3 == null:
		return
	# samma mål som spelet visar skjutbanan (REGIONS: i bild och inte skymda)
	var seen: Array = []
	for i: int in _region_ids:
		if i >= 0 and i < zombies.size() and _alive(zombies[i]):
			seen.append(zombies[i])
	if OS.has_environment("NR_DBG_ZA"):
		_log("ZA seen %d n %d" % [seen.size(), _za_n])
	if seen.size() != 1:
		_za_z = {}
		_za_n = 0
		return
	var zz: Dictionary = seen[0]
	if not is_same(_za_z, zz):
		_za_z = zz
		_za_n = 0
	_za_n += 1
	if _za_n < assist:
		return
	var hp: Vector3 = (_segs_at(zz, 0.0)[0] as Array)[1]
	var dd := (hp - cam3.global_position).normalized()
	_log("ZOMBIE assist zombie/%d efter %d skott utan träff" % [zombies.find(zz), _za_n])
	_za_z = {}
	_za_n = 0
	hits += 1
	zz["hp"] = 1
	_hit(zz, "body", hp - dd * 0.3, dd)


## Horden (banans "horde") är lockad mot räcket: ett skott får den närmaste att vända sig och anfalla (en i taget).
func _horde_shot() -> void:
	var best := {}
	var bd := 14.0
	for hd: Dictionary in data.get("horde", []):
		var z: Dictionary = _by_id.get(String(hd.get("id", "")), {})
		if z.is_empty() or not _alive(z) or not String(z["state"]) in ["dormant", "wander"]:
			continue
		var dz := (z["pos"] as Vector2).distance_to(_sp)
		if dz < bd:
			bd = dz
			best = z
	if not best.is_empty():
		_log("HORDE wakes zombie/%d" % zombies.find(best))
		_wake(best, true)
	

# --- skotten ---

## Spelar en replik (wav i game_data.voice_dir); ger hur lång den är (0 om den saknas).
## Ett radiomeddelande: texten mitt i bilden (den enda text spelet visar) och repliken som ljud.
## Ger hur länge repliken låter (s); steget väntar tills den är klar.
func _radio(s: Dictionary) -> float:
	for a: Dictionary in s.get("alt", []):
		# en annan replik när banan är i ett visst läge (strömmen gick: hon ser inget på skärmarna)
		# "flag": när flaggan är satt; "noflag": när den inte är det (bana 6: mamman utan Emma)
		if _flags.has(String(a.get("flag", ""))) or (a.has("noflag") and not _flags.has(String(a["noflag"]))):
			s = s.duplicate()
			s.merge(a, true)
			break
	if bool(s.get("skip", false)):
		return 0.0 # (alt: "skip": högtalarna har ingen ström)
	if String(s.get("cams", "")) == "off":
		_cams_off() # hon säger att hon inte ser en längre: kamerorna slutar blinka
	var said := _say(String(s.get("voice", "")))
	var from := clampf(float(s.get("from", 0.0)), 0.0, maxf(said - 0.5, 0.0)) # (piloten tar om mitt i repliken)
	if from > 0.0 and _voice != null and _voice.playing:
		_voice.seek(from)
	var rem := said - from
	_subtitles(String(s["text"]), said, maxf(float(s.get("s", 2.5)), rem + 0.5), 26, from)
	_radio_until = _clock + maxf(rem, 1.5)
	return rem


## Röster i världen (banans steg {"cry": röst-id, "at": [x, z] eller [x, y, z], "db": 0}): någon ropar långt bort,
## skriker, viskar eller gråter bakom en dörr. Avståndet, rummet och dörren finns redan i ljudet (wav i voice_dir),
## platsen ger bara riktningen. Steget väntar inte.
func _cry(s: Dictionary) -> void:
	var dir := String(data.get("voice_dir", ""))
	var path := dir.path_join(String(s["cry"]) + ".wav")
	if dir == "" or not FileAccess.file_exists(path) or _root == null:
		return
	var st := AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
	if st == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.name = "Cry"
	p.stream = st
	if AudioServer.get_bus_index("WS_World") >= 0:
		p.bus = "WS_World"
	p.volume_db = float(s.get("db", 0.0))
	p.unit_size = float(s.get("unit_m", 12.0))
	p.max_distance = 90.0
	p.attenuation_filter_db = 0.0
	_root.add_child(p)
	var a: Array = s["at"]
	p.global_position = Vector3(float(a[0]), _floor + 1.5, float(a[1])) if a.size() == 2 \
		else Vector3(float(a[0]), float(a[1]), float(a[2]))
	p.play()
	p.finished.connect(p.queue_free)
	_log("CRY %s" % String(s["cry"]))


# --- introt: helikoptern ---

## Introt (banans första steg {"intro": {...}}, en gång per körning). Helikoptern flyger in över staden och cirklar
## över skolan medan piloten gör genomgången i headsetet. Den svävar över skolgården, och man firar ner sig längs
## repet: repet glider uppåt framför en, man snurrar ett varv och ser staden, skogen och rörelser i mörkret. Sedan
## lyfter helikoptern och försvinner, och rutten börjar. Nycklarna:
##   "heli": [[t, x, y, z, gir°, krängning°], ...] helikopterns väg (mjuk kurva genom punkterna)
##   "look": [[t, x, y, z], ...] vart man tittar inifrån kabinen
##   "lines": [[t, röst, text], ...] radion; var och en när tiden kommit och radion är tyst
##   "hold": [t, ...] där står tiden still (helikoptern svävar) tills replikerna före är sagda
##   "door": t (fram till dörren), "rope": [t0, t1] (nedfirningen), "land": [x, z], "face": [x, z], "s": slut
##   "walkers": [[[x, z], [x, z], roll], ...] gestalter som går i mörkret medan introt pågår
##   "skyline": {...} staden och skogen runt världen (_skyline_build)
##   "sound": "heli", "rope_sound": "rope" (slingor i voice_dir)
static var _intro_played := false
var _intro: Dictionary = {}
var _it := 0.0
var _intro_li := 0
var _heli: Node3D = null
var _heli_rope: MeshInstance3D = null
var _heli_snd: AudioStreamPlayer3D = null
var _rope_snd: AudioStreamPlayer = null
var _heli_beacon: OmniLight3D = null
var _heli_spot: SpotLight3D = null
var _heli_rotor: Node3D = null
var _rope_y := 0.0
var _landed := false
var _intro_far := 0.0
var _intro_torch := false
var _heli_parts: Array = []     # [storlek, mitt] i helikopterns rum (skotten)
var _heli_jolt := 0.0           # träffad: den kränger till och skakar
var _intro_react := ""          # pilotens svar på ett skott (när radion är tyst)
var _intro_resume: Array = []    # [repliken, sekunden] som piloten blev avbruten i (han fortsätter efter skriket)
var _intro_shots := 0
var _intro_exp := 0.0
var _intro_sky: Node3D = null
var _beam: MeshInstance3D = null      # strålkastarens kägla i luften
var _wash: CPUParticles3D = null      # rotorvinden: damm och löv under helikoptern
var _neon: Label3D = null
var _neon_l: OmniLight3D = null
var _exp_tw: Tween = null
var _react_done := {}
const HELI_SEAT := Vector3(0.1, 0.35, 0.15)   # ögat inne i kabinen, vid den öppna dörren (höger sida)
const HELI_DOOR := Vector3(1.15, -0.05, 0.15)  # dörrkanten där man kliver ut
const HELI_ANCHOR := Vector3(1.34, 0.85, -0.25)  # där repet sitter fast: ringen i FRIES-bommens yttre ände


func _intro_step(d: Dictionary, delta: float, first: bool) -> bool:
	if first:
		if _intro_played:
			return true # (en gång: en ny omgång efter att ha dött börjar vid entrén)
		_intro_played = true
		_intro_begin(d)
	var lines: Array = d.get("lines", [])
	var talking := _voice != null and _voice.playing
	if _intro_react == "pilot_traffad" and talking and not _react_done.has(_intro_react):
		if _intro_li > 0 and _intro_resume.is_empty():
			_intro_resume = [_intro_li - 1, _voice.get_playback_position()]
		_voice.stop() # (träffad: han skriker mitt i meningen, sedan tar han om det han höll på att säga)
		talking = false
	if _intro_react != "" and not talking:
		if not _react_done.has(_intro_react):
			_react_done[_intro_react] = true
			_radio({"voice": _intro_react, "text": String(INTRO_REACT.get(_intro_react, "")), "s": 2.5})
			talking = true
		_intro_react = ""
	if _intro_resume.size() == 2 and not talking and _intro_react == "":
		var rl: Array = lines[int(_intro_resume[0])]
		_radio({"voice": String(rl[1]), "text": String(rl[2]), "s": 2.5,
			"from": maxf(float(_intro_resume[1]) - 1.5, 0.0)}) # (lite före stället där han tystnade)
		_intro_resume = []
		talking = true
	if _intro_li < lines.size() and _it >= float((lines[_intro_li] as Array)[0]) and not talking:
		var ln: Array = lines[_intro_li]
		_radio({"voice": String(ln[1]), "text": String(ln[2]), "s": 2.5})
		_intro_li += 1
		talking = true
	var held := false
	for h: Variant in d.get("hold", []):
		var ht := float(h)
		if _it <= ht and _it + delta > ht:
			held = talking
			for k: int in range(_intro_li, lines.size()):
				held = held or float((lines[k] as Array)[0]) < ht
	if not held:
		_it += delta
	_heli_update(d, delta)
	var s_end := float(d.get("s", 40.0))
	if _it >= s_end and ((_intro_li >= lines.size() and _intro_resume.is_empty()) or _it >= s_end + 12.0):
		_intro_end(d) # (pilotens sista replik ska ha börjat: ett skott i luften kunde annars hoppa över den)
		return true
	return false


## Skott i introt: träffar de helikoptern (kabinen, dörrkarmen, rotorn) slår det gnistor, den kränger till och
## piloten blir rasande; annars (ut genom dörren) säger han åt en att spara ammunitionen. En gång var.
const INTRO_REACT := {"pilot_spara": "PILOTEN (radion): Hörru! Spara ammunitionen, du kommer att behöva den där nere!",
	"pilot_arg": "PILOTEN (radion): Vad i helvete gör du?! Skjut inte på helikoptern, din idiot!",
	"pilot_traffad": "PILOTEN (radion): AAH! Jag är träffad! Är du helt jävla dum i huvudet?!"}


func _heli_shot(o: Vector3, d: Vector3) -> Dictionary:
	_intro_shots += 1
	if _heli == null or not is_instance_valid(_heli):
		return {"kind": "air", "position": o + d * 300.0}
	var xf := _heli.global_transform
	var inv := xf.affine_inverse()
	var lo := inv * o
	var ld := (inv.basis * d).normalized()
	var best := INF
	var what := ""
	for p: Array in _heli_parts:
		var t := _ray_box(lo, ld, (p[1] as Vector3) - (p[0] as Vector3) * 0.5, (p[1] as Vector3) + (p[0] as Vector3) * 0.5)
		if t > 0.05 and t < best:
			best = t
			what = "body"
	for pb: Array in PILOT_BOXES:
		var tp := _ray_box(lo, ld, (pb[1] as Vector3) - (pb[0] as Vector3) * 0.5, (pb[1] as Vector3) + (pb[0] as Vector3) * 0.5)
		if tp > 0.05 and tp < best:
			best = tp
			what = "pilot"
	if absf(ld.y) > 1e-4:
		var tr := (1.8 - lo.y) / ld.y
		var pr := lo + ld * tr
		if tr > 0.05 and tr < best and Vector2(pr.x, pr.z - 0.1).length() < 5.6:
			best = tr
			what = "rotor"
	if what == "":
		if _intro_shots == 1 or _intro_shots == 6:
			_intro_react = "pilot_spara"
		# kulan försvinner i mörkret där nere: inget i världen går sönder under introt (gestalterna där nere är
		# bara kulisser, och ett skott genom världen från 60 m höjd river annars i deras mesh)
		return {"kind": "air", "position": o + d * 300.0}
	var at := xf * (lo + ld * best)
	_log("INTRO shot heli %s" % what)
	_heli_jolt = 1.6 if what == "pilot" else (1.0 if what == "rotor" else 0.6)
	_shake = maxf(_shake, 1.2 if what == "pilot" else 0.8)
	if what == "pilot":
		# piloten träffad: han skriker, helikoptern kastar till och han kämpar för att hålla den (och flyger vidare)
		_sfx("hit", [at.x, at.y, at.z], 0.0)
		_intro_react = "pilot_traffad" # (en gång: ett skott till medan han skriker skriver inte över omtagningen)
		return {"position": at, "kind": "pilot", "entity": "piloten", "part": what}
	_sfx("knock", [at.x, at.y, at.z], -4.0) # (metall: ett rörslag)
	_sparks(at)
	if not _intro_react.begins_with("pilot_"):
		_intro_react = "pilot_arg"
	return {"position": at, "kind": "helicopter", "entity": "helikopter", "part": what}


func _ray_box(o: Vector3, d: Vector3, lo: Vector3, hi: Vector3) -> float:
	var t0 := -INF
	var t1 := INF
	for i: int in 3:
		if absf(d[i]) < 1e-6:
			if o[i] < lo[i] or o[i] > hi[i]:
				return -1.0
			continue
		var a := (lo[i] - o[i]) / d[i]
		var b := (hi[i] - o[i]) / d[i]
		t0 = maxf(t0, minf(a, b))
		t1 = minf(t1, maxf(a, b))
	return t0 if t1 >= t0 and t1 > 0.0 else -1.0


## Gnistor där kulan slår i metall: korta ljuspunkter som faller.
func _sparks(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 28
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -9.0, 0)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.025, 0.025)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_color = Color(1.0, 0.8, 0.35)
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = mt
	p.mesh = qm
	_root.add_child(p)
	p.global_position = at
	p.emitting = true
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.75, 0.4)
	lt.light_energy = 3.0
	lt.omni_range = 2.5
	_root.add_child(lt)
	lt.global_position = at
	var tw := lt.create_tween()
	tw.tween_property(lt, "light_energy", 0.0, 0.15)
	tw.tween_callback(lt.queue_free)
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


func _intro_next() -> bool:
	return not _intro_played and _si < _steps.size() and (_steps[_si] as Dictionary).has("intro")


func _intro_begin(d: Dictionary) -> void:
	_intro = d
	_react_done = {}
	_intro_resume = []
	_intro_far = 0.0
	_it = 0.0
	_intro_li = 0
	_landed = false
	_log("INTRO")
	_heli = _heli_build()
	_root.add_child(_heli)
	_beam = _beam_build()
	_heli_spot.add_child(_beam)
	_wash = _wash_build()
	_root.add_child(_wash)
	# natten uppifrån är för mörk på en projektor: ljusare bild under introt (som en filmkamera i mörker)
	var env: Variant = main.get("env")
	if _exp_tw != null and _exp_tw.is_valid():
		_exp_tw.kill()
	if env is Environment:
		_intro_exp = (env as Environment).tonemap_exposure
		(env as Environment).tonemap_exposure = _intro_exp * float(d.get("exposure", 2.6))
	# ingen ficklampa i helikoptern (den satt framför ögat: skjutbanans kamera klipper bort den, introts inte)
	var tn: Variant = main.get("torch")
	if tn is Node3D:
		_intro_torch = (tn as Node3D).visible
		(tn as Node3D).visible = false
	if d.has("skyline"):
		_intro_sky = _skyline_build(d["skyline"] as Dictionary)
		_root.add_child(_intro_sky)
	for w: Array in d.get("walkers", []):
		_figure(_v2(w[0]), _v2(w[1]), float(d.get("s", 40.0)) + 6.0, String(w[2]) if w.size() > 2 else "kund")
	# skolgården vaknar när helikoptern sjunker: de står i mörkret och går sedan mot landningsplatsen (och stannar
	# några meter ifrån, så man hinner in). [från, till, start_s, gångtid_s, roll]
	for w: Array in d.get("rush", []):
		_figure(_v2(w[0]), _v2(w[1]), float(w[3]), String(w[4]), float(w[2]), 40.0)
	var dir := String(data.get("voice_dir", ""))
	_heli_snd = AudioStreamPlayer3D.new()
	_heli_snd.stream = _loop_wav(dir.path_join(String(d.get("sound", "heli")) + ".wav"))
	if AudioServer.get_bus_index("WS_World") >= 0:
		_heli_snd.bus = "WS_World"
	_heli_snd.unit_size = 40.0
	_heli_snd.max_distance = 600.0
	_heli_snd.attenuation_filter_db = 0.0
	_heli_snd.volume_db = -30.0
	_heli.add_child(_heli_snd)
	_heli_snd.position = Vector3(0, 0.8, 0)
	_heli_snd.play()
	var tw := _heli_snd.create_tween()
	tw.tween_property(_heli_snd, "volume_db", 0.0, 2.5) # rotorn kommer upp ur tystnaden med bilden
	_rope_snd = AudioStreamPlayer.new()
	_rope_snd.stream = _loop_wav(dir.path_join(String(d.get("rope_sound", "rope")) + ".wav"))
	_rope_snd.volume_db = -80.0
	add_child(_rope_snd)
	_rope_snd.play()
	if _black != null:
		_black.color.a = 1.0
		_black.create_tween().tween_property(_black, "color:a", 0.0, 2.5)
	_heli_update(d, 0.0)


func _loop_wav(path: String) -> AudioStreamWAV:
	if not FileAccess.file_exists(path):
		return null
	var st := AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
	if st != null:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = int(st.get_length() * st.mix_rate)
	return st


## Värdena i nyckelbilderna [[t, a, b, ...], ...] vid tiden t (Catmull-Rom genom punkterna).
func _keys_at(keys: Array, t: float) -> Array:
	var n := keys.size()
	if n == 0:
		return []
	if t <= float((keys[0] as Array)[0]):
		return (keys[0] as Array).slice(1)
	if t >= float((keys[n - 1] as Array)[0]):
		return (keys[n - 1] as Array).slice(1)
	var i := 0
	while i < n - 2 and t >= float((keys[i + 1] as Array)[0]):
		i += 1
	var a: Array = keys[maxi(i - 1, 0)]
	var b: Array = keys[i]
	var c: Array = keys[i + 1]
	var e: Array = keys[mini(i + 2, n - 1)]
	var u := (t - float(b[0])) / maxf(float(c[0]) - float(b[0]), 0.001)
	var out: Array = []
	for k: int in range(1, b.size()):
		var p0 := float(a[k])
		var p1 := float(b[k])
		var p2 := float(c[k])
		var p3 := float(e[k])
		out.append(0.5 * (2.0 * p1 + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u
			+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * u * u * u))
	return out


func _heli_xf(d: Dictionary, t: float) -> Transform3D:
	var v := _keys_at(d.get("heli", []), t)
	if v.size() < 3:
		return Transform3D()
	var yaw := deg_to_rad(float(v[3])) if v.size() > 3 else 0.0
	var bank := deg_to_rad(float(v[4])) if v.size() > 4 else 0.0
	# krängning: positiv = höger sida ned (svänger höger); den står aldrig helt still i luften
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), -bank) * Basis(Vector3(1, 0, 0), sin(t * 1.1) * 0.012)
	var hov := Vector3(sin(t * 0.9) * 0.16, sin(t * 1.3 + 1.0) * 0.1, sin(t * 0.7 + 2.0) * 0.13)
	if _heli_jolt > 0.0:
		b = b * Basis(Vector3(0, 0, 1), sin(t * 9.0) * 0.09 * _heli_jolt) # träffad: den kränger och skakar
		hov += Vector3(0, -0.6 * _heli_jolt, 0)
	return Transform3D(b, Vector3(float(v[0]), float(v[1]), float(v[2])) + hov)


func _rope_axis(d: Dictionary) -> Vector2:
	var land := _v2(d.get("land", [0, 0]))
	var face := _v2(d.get("face", [land.x + 1.0, land.y]))
	return land + (face - land).normalized() * 0.4


func _heli_update(d: Dictionary, delta: float) -> void:
	if _heli == null or not is_instance_valid(_heli):
		return
	_heli_jolt = move_toward(_heli_jolt, 0.0, 0.5 * delta)
	var xf := _heli_xf(d, _it)
	_heli.global_transform = xf
	if _heli_rotor != null:
		_heli_rotor.rotate_y(delta * 30.0)
	if _heli_beacon != null:
		_heli_beacon.light_energy = 2.5 if fmod(_clock, 1.2) < 0.09 else 0.0
	var land := _v2(d.get("land", [0, 0]))
	var r: Array = d.get("rope", [1e9, 1e9])
	var r0 := float(r[0])
	var r1 := float(r[1])
	# kabinens liv: piloten vrider på huvudet (en blick bakåt när han pratar), klarsignalen blir grön när repet
	# kastas ut
	HeliCabin.animate(_heli, _it, _it > r0 - 2.6, _clock < _radio_until)
	if _heli_spot != null:
		# strålkastaren: framför helikoptern när den flyger, sveper över skolgården när den svävar
		var gt := Vector3(land.x + 7.0 * sin(_it * 0.45), _floor, land.y + 5.0 * sin(_it * 0.31))
		if _it < r0 - 9.0:
			var fw := Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z).normalized()
			gt = Vector3(xf.origin.x, _floor, xf.origin.z) + fw * 26.0 + Vector3(fw.z, 0.0, -fw.x) * 8.0 * sin(_it * 0.5)
		var sd := (gt - _heli_spot.global_position).normalized()
		if absf(sd.y) < 0.999:
			_heli_spot.look_at(gt, Vector3.UP)
		_heli_spot.light_energy = 9.0 * (1.0 - smoothstep(r1 + 1.0, r1 + 3.0, _it))
		if _beam != null:
			(_beam.material_override as ShaderMaterial).set_shader_parameter("power", _heli_spot.light_energy / 9.0)
	if _wash != null and is_instance_valid(_wash):
		var alt := xf.origin.y - _floor
		_wash.emitting = alt < 24.0 and _it < r1 + 2.0
		_wash.global_position = Vector3(xf.origin.x, _floor + 0.15, xf.origin.z)
		_wash.speed_scale = clampf(1.6 - alt / 24.0, 0.5, 1.4)
	if _neon != null and is_instance_valid(_neon):
		# neonskylten: surrar och slår ibland av helt ett ögonblick
		var nf := 0.82 + 0.18 * sin(_clock * 37.0) * sin(_clock * 3.1)
		if fmod(_clock * 0.37, 1.0) > 0.93 or fmod(_clock * 1.7, 1.0) < 0.04:
			nf = 0.12
		# "neon_out": [t, s]: skylten slocknar helt en stund och bara vaktrummets fönster lyser i kvarteret (agy)
		var no: Array = d.get("neon_out", [])
		if no.size() >= 2 and _it >= float(no[0]) and _it < float(no[0]) + float(no[1]):
			nf = 0.0
		_neon.modulate = Color(1.0, 0.25, 0.2, 1.0) * Color(nf, nf, nf, 1.0)
		if _neon_l != null:
			_neon_l.light_energy = 1.5 * nf
	if _heli_rope != null:
		# repet kastas ut (r0 - 2,5) och hänger från dörrens överkant ned till marken; man åker längs det
		var ax := _rope_axis(d)
		var top := xf * HELI_ANCHOR
		var fall := smoothstep(r0 - 2.6, r0 - 1.6, _it)
		var bot := Vector3(ax.x, lerpf(top.y - 0.5, _floor, fall), ax.y)
		var yv := top - bot
		var ln := maxf(yv.length(), 0.05)
		var yn := yv / ln
		var xv := yn.cross(Vector3.FORWARD).normalized() if absf(yn.z) < 0.99 else Vector3.RIGHT
		var zv := xv.cross(yn).normalized()
		_heli_rope.global_transform = Transform3D(Basis(xv, yn * ln, zv), (top + bot) * 0.5)
		(_heli_rope.material_override as StandardMaterial3D).uv1_scale = Vector3(1.0, ln / 0.07, 1.0)
		_heli_rope.visible = _it > r0 - 2.6 and _it < r1 + 1.2
	# ljudet: rotorn tonar bort när man firar ner sig, repets surr tar över (följer farten), en duns vid marken
	if _heli_snd != null and _it > r0:
		_heli_snd.volume_db = lerpf(0.0, -7.0, smoothstep(r0, r0 + 2.5, _it))
	if _rope_snd != null:
		var f := clampf((_it - r0) / maxf(r1 - r0, 0.1), 0.0, 1.0)
		var spd := 6.0 * f * (1.0 - f) if _it > r0 and _it < r1 else 0.0
		_rope_snd.volume_db = linear_to_db(clampf(spd / 1.5, 0.0, 1.0) * 0.9 + 1e-4)
		_rope_snd.pitch_scale = 0.75 + 0.35 * clampf(spd / 1.5, 0.0, 1.0)
	if not _landed and _it >= r1:
		_landed = true
		_sfx("fall", "near", -6.0)
		_log("INTRO landed")


func _intro_cam(cam: Camera3D) -> void:
	var d := _intro
	if cam.projection != Camera3D.PROJECTION_PERSPECTIVE or cam.far < 950.0:
		# en vanlig kamera i introt: skjutbanans klipper bort allt närmare än duken (kabinen, repet framför en)
		if _intro_far <= 0.0 or cam.far < 950.0:
			_intro_far = cam.far # (en gång: ett storleksbyte mitt i introt sätter skjutbanans kamera igen)
		RangeView.clear(cam, 72.0)
		cam.near = 0.03
		cam.far = 950.0 # staden och himlen långt bort syns uppifrån
	var xf := _heli_xf(d, _it)
	var eye := float(data.get("eye_m", 1.65))
	var land := _v2(d.get("land", [0, 0]))
	var face := _v2(d.get("face", [land.x + 1.0, land.y]))
	var fdir := (face - land).normalized()
	var ax := _rope_axis(d)
	var r: Array = d.get("rope", [1e9, 1e9])
	var r0 := float(r[0])
	var r1 := float(r[1])
	var door_t := float(d.get("door", r0 - 2.0))
	var lk := _keys_at(d.get("look", []), _it)
	var inside := Vector3(float(lk[0]), float(lk[1]), float(lk[2])) if lk.size() >= 3 else xf.origin + xf.basis.x * 10.0
	var seat := xf * HELI_SEAT
	var door := xf * HELI_DOOR
	var ck: Array = d.get("cockpit", [])
	if ck.size() >= 2 and _it < float(ck[1]):
		# öppningsbilden: framåt in i cockpit (piloten pratar), sedan vänder man sig mot dörren
		var cf := smoothstep(float(ck[0]), float(ck[1]), _it)
		inside = (xf * Vector3(0.3, 0.32, -3.4)).lerp(inside, cf)
		seat = (xf * Vector3(0.12, 0.42, -1.05)).lerp(seat, cf) # nära skottväggen, sedan tillbaka till dörren
	var outv := Vector3(xf.basis.x.x, 0.0, xf.basis.x.z).normalized()
	var down := door + outv * 4.0 + Vector3.DOWN * 7.0
	var th_end := atan2(fdir.x, fdir.y)
	var pos := seat
	var tgt := inside
	var up := xf.basis.y
	var vib := 1.0 # rotorns skakningar
	if _it >= door_t and _it < r0:
		var f := smoothstep(door_t, r0, _it)
		pos = seat.lerp(door, f)
		tgt = inside.lerp(down, f)
		up = xf.basis.y.lerp(Vector3.UP, f)
	elif _it >= r0 and _it < r1:
		# nedfirningen: man snurrar ett varv runt repet (repet framför en hela tiden), farten störst i mitten
		var f := (_it - r0) / (r1 - r0)
		var g := smoothstep(0.0, 1.0, f)
		var th := th_end - TAU * (1.0 - smoothstep(0.1, 0.9, f))
		var dv := Vector2(sin(th), cos(th))
		var on := Vector3(ax.x - dv.x * 0.4, lerpf(door.y, _floor + eye, g), ax.y - dv.y * 0.4)
		on += Vector3(sin(_it * 2.1), 0.0, cos(_it * 1.7)) * 0.05 * (1.0 - g)
		pos = door.lerp(on, smoothstep(0.0, 0.12, f))
		var pt := lerpf(-0.8, -0.2, smoothstep(0.0, 0.3, f))
		# mitt i firningen: en blick upp längs repet mot helikopterns buk, rotorn och strålkastaren ("rope_look_up",
		# radianer; agy 31/12), sedan ner mot marken igen
		var lu := float(d.get("rope_look_up", 0.0))
		if lu > 0.0:
			pt = lerpf(pt, lu, smoothstep(0.28, 0.4, f) * (1.0 - smoothstep(0.52, 0.66, f)))
		pt = lerpf(pt, -0.04, smoothstep(0.85, 1.0, f))
		tgt = down.lerp(pos + Vector3(dv.x * cos(pt), sin(pt), dv.y * cos(pt)) * 5.0, smoothstep(0.0, 0.15, f))
		up = Vector3.UP
		vib = 0.4 * (1.0 - f)
	elif _it >= r1:
		# nere: knäna tar emot, sedan blicken mot entrén
		var f := clampf((_it - r1) / 0.7, 0.0, 1.0)
		pos = Vector3(ax.x - fdir.x * 0.4, _floor + eye - 0.32 * sin(PI * f), ax.y - fdir.y * 0.4)
		tgt = pos + Vector3(fdir.x, -0.04 * (1.0 - smoothstep(1.0, 3.0, _it - r1)), fdir.y) * 5.0
		up = Vector3.UP
		vib = 0.0
	if vib > 0.0 and not _calm():
		pos += Vector3(sin(_clock * 37.0), sin(_clock * 43.0 + 1.0), sin(_clock * 29.0 + 2.0)) * 0.006 * vib
	cam.global_position = pos
	var lv := (tgt - pos).normalized()
	if absf(lv.dot(up.normalized())) > 0.995:
		up = Vector3(fdir.x, 0.0, fdir.y)
	cam.look_at(tgt, up)
	var ear: Variant = main.get("_ear")
	if ear is Node3D and is_instance_valid(ear):
		(ear as Node3D).global_transform = cam.global_transform # örat följer med (rotorn, repet)


func _intro_end(d: Dictionary) -> void:
	var land := _v2(d.get("land", [0, 0]))
	var face := _v2(d.get("face", [land.x + 1.0, land.y]))
	_dir = (face - land).normalized()
	var rg: Dictionary = main.get("_range") if main.get("_range") != null else {}
	var dist := 0.0 if rg.is_empty() else RangeView._dist(rg)
	_sp = _rope_axis(d) - _dir * 0.4 + _dir * dist # (kameran står dist bakom duken: där man landade)
	_pitch = 0.0
	_intro = {}
	_log("INTRO_END")
	var cam := get_viewport().get_camera_3d()
	if cam != null and _intro_far > 0.0:
		cam.far = _intro_far
	if main.has_method("_apply_range"):
		main.call("_apply_range") # skjutbanans kamera igen
	var tn: Variant = main.get("torch")
	if tn is Node3D and _intro_torch:
		(tn as Node3D).visible = true
	var env: Variant = main.get("env")
	if env is Environment and _intro_exp > 0.0:
		var e := env as Environment
		_exp_tw = create_tween()
		_exp_tw.tween_property(e, "tonemap_exposure", _intro_exp, 4.0) # (ögonen vänjer sig: mörkare igen)
	# staden: ljusen släcks på en gång (bakom en nu), resten tas bort när man är inne
	if _intro_sky != null and is_instance_valid(_intro_sky):
		for l: Node in _intro_sky.find_children("*", "Light3D", true, false):
			(l as Light3D).visible = false
		var wr: WeakRef = weakref(_intro_sky)
		get_tree().create_timer(25.0).timeout.connect(func() -> void:
			var n: Object = wr.get_ref()
			if n != null:
				(n as Node).queue_free())
	_intro_sky = null
	_neon = null
	_neon_l = null
	if _heli_rope != null and is_instance_valid(_heli_rope):
		_heli_rope.queue_free()
	if _wash != null and is_instance_valid(_wash):
		_wash.emitting = false
		var ww: WeakRef = weakref(_wash)
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			var n: Object = ww.get_ref()
			if n != null:
				(n as Node).queue_free())
	_wash = null
	_beam = null
	if _rope_snd != null:
		_rope_snd.queue_free()
		_rope_snd = null
	if _heli != null and is_instance_valid(_heli):
		# helikoptern försvinner bort över skogen; ljudet dör ut
		var h := _heli
		var tw := h.create_tween()
		tw.set_parallel(true)
		tw.tween_property(h, "global_position", h.global_position + Vector3(-170.0, 45.0, -50.0), 10.0)
		if _heli_snd != null:
			tw.tween_property(_heli_snd, "volume_db", -40.0, 10.0)
		tw.chain().tween_callback(h.queue_free)
	_heli = null
	_heli_snd = null
	_heli_rope = null
	_heli_beacon = null
	_heli_spot = null
	_heli_rotor = null


## Pilotens träffytor (cockpit och piloten byggs i heli_cabin.gd; syns genom öppningen i skottväggen i introts början).
const PILOT_BOXES := [[Vector3(0.3, 0.3, 0.3), Vector3(0.45, 0.63, -2.18)],   # hjälmen (codex: en box för hela piloten
	[Vector3(0.46, 0.56, 0.32), Vector3(0.45, 0.2, -2.12)]]                       # täckte tom luft bredvid hjälmen)


## Strålkastarens kägla i luften (damm och fukt som lyses upp): en lång kon från lampan, additiv, mjuk mot kanterna och
## svagare längre bort, med korn som driver. Barn till strålkastaren (pekar längs dess -z).
const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float power = 1.0;
uniform vec3 tint : source_color = vec3(0.85, 0.9, 1.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float along = 1.0 - UV.y;                    // 0 vid lampan, 1 längst bort
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float fade = (1.0 - smoothstep(0.15, 1.0, along)) * smoothstep(0.0, 0.03, along);
	float grain = 0.75 + 0.5 * n(vec2(UV.x * 40.0, UV.y * 30.0 - TIME * 0.6)) * n(vec2(UV.x * 9.0 + TIME * 0.1, UV.y * 6.0));
	// nära kameran tonar käglan bort: på repet strax under lampan blev den ett massivt vitt rör
	float near = smoothstep(2.5, 14.0, length(VERTEX));
	ALBEDO = tint * power * 0.16 * edge * fade * grain * near;
}
"""


func _beam_build() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var ln := 70.0
	cm.height = ln
	cm.top_radius = ln * tan(deg_to_rad(9.0))   # (det vida änden hamnar långt bort, -z)
	cm.bottom_radius = 0.18
	cm.radial_segments = 24
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	m.mesh = cm
	var sh := Shader.new()
	sh.code = BEAM_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, -ln * 0.5))
	return m


## Rotorvinden: damm, gräs och löv som blåser ut från marken under helikoptern när den är låg (lyses upp av
## strålkastaren och lyktorna; i mörker syns de knappt).
func _wash_build() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 220
	p.lifetime = 1.8
	p.emitting = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 6.0
	p.emission_ring_inner_radius = 1.5
	p.emission_ring_height = 0.2
	p.direction = Vector3(1, 0.35, 0)
	p.spread = 180.0
	p.flatness = 0.85
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 11.0
	p.radial_accel_min = 4.0
	p.radial_accel_max = 9.0
	p.gravity = Vector3(0, -2.0, 0)
	p.damping_min = 1.5
	p.damping_max = 3.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 2.6
	p.angle_max = 360.0
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.15, Color(1, 1, 1, 0.55))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	var qm := QuadMesh.new()
	qm.size = Vector2(0.35, 0.35)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 32
	gt.height = 32
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = gt
	mt.albedo_color = Color(0.55, 0.47, 0.36)
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.roughness = 1.0
	qm.material = mt
	p.mesh = qm
	return p


## Introt avbrutet (världen byggs om mitt i det): kameran, ficklampan, exponeringen och ljuden tillbaka, inget
## blir kvar. Nästa start börjar vid entrén (_intro_played).
func _intro_abort() -> void:
	_intro = {}
	_log("INTRO aborted")
	_intro_resume = []
	if _sub_tw != null and _sub_tw.is_valid():
		_sub_tw.kill() # (codex: pilotens undertext kunde annars dyka upp vid entrén efter en omladdning)
	_sub_tw = null
	if _voice != null:
		_voice.stop()
	_radio_until = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam != null and _intro_far > 0.0:
		cam.far = _intro_far
	var tn: Variant = main.get("torch")
	if tn is Node3D and _intro_torch:
		(tn as Node3D).visible = true
	var env: Variant = main.get("env")
	if env is Environment and _intro_exp > 0.0:
		(env as Environment).tonemap_exposure = _intro_exp
	for n: Variant in [_heli, _heli_rope, _rope_snd, _intro_sky, _wash]:
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_heli = null
	_heli_rope = null
	_rope_snd = null
	_intro_sky = null
	_wash = null
	_beam = null
	_neon = null
	_neon_l = null
	_heli_snd = null
	_heli_beacon = null
	_heli_spot = null
	_heli_rotor = null
	if _black != null:
		_black.color.a = 0.0
	if main.has_method("_apply_range"):
		main.call("_apply_range")


## Helikoptern: skalet utanpå av släta ytor (heli_model.gd: kropp, vindruta, kåpor, mederna, fenestron, rotorn),
## kabinen och cockpit inifrån (heli_cabin.gd). Lådorna nedan är bara träffytor för skotten i introt (och de inre
## väggarna bakom kabinens quilt). Ljus i kabinen, blinkande antikollisionsljus, strålkastare under nosen, repet.
func _heli_build() -> Node3D:
	var h := Node3D.new()
	h.name = "Helikopter"
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.07, 0.08, 0.07)
	body.roughness = 0.55
	body.metallic = 0.35
	var inner := StandardMaterial3D.new()
	inner.albedo_color = Color(0.2, 0.19, 0.18)
	inner.roughness = 0.9
	var parts := [
		[Vector3(2.1, 0.08, 3.1), Vector3(0, -0.5, -0.1), inner], [Vector3(2.1, 0.08, 3.1), Vector3(0, 1.12, -0.1), inner],
		[Vector3(0.06, 1.6, 3.1), Vector3(-1.02, 0.31, -0.1), inner], [Vector3(2.1, 1.6, 0.06), Vector3(0, 0.31, 1.42), inner],
		[Vector3(0.8, 1.6, 0.06), Vector3(-0.65, 0.31, -1.62), inner], [Vector3(0.5, 1.6, 0.06), Vector3(0.8, 0.31, -1.62), inner],
		[Vector3(0.8, 0.36, 0.06), Vector3(0.15, 0.93, -1.62), inner], [Vector3(0.8, 0.29, 0.06), Vector3(0.15, -0.345, -1.62), inner],
		[Vector3(0.1, 1.6, 0.62), Vector3(1.02, 0.31, -1.31), body],
		[Vector3(0.1, 1.6, 0.45), Vector3(1.02, 0.31, 1.2), body], [Vector3(0.1, 0.14, 3.1), Vector3(1.02, 1.05, -0.1), body],
		[Vector3(1.9, 0.06, 1.7), Vector3(0, -0.47, -2.5), inner], [Vector3(1.9, 0.06, 1.2), Vector3(0, 0.88, -2.25), body],
		[Vector3(0.06, 0.62, 1.7), Vector3(-0.95, -0.16, -2.5), body], [Vector3(0.06, 0.62, 1.7), Vector3(0.95, -0.16, -2.5), body],
		[Vector3(1.9, 0.5, 0.45), Vector3(0, -0.27, -3.4), body], [Vector3(1.7, 0.3, 0.3), Vector3(0, 0.12, -3.05), inner, true],
		[Vector3(0.06, 0.75, 0.06), Vector3(-0.93, 0.52, -3.25), body], [Vector3(0.06, 0.75, 0.06), Vector3(0.93, 0.52, -3.25), body],
		[Vector3(0.05, 0.62, 0.05), Vector3(0.0, 0.55, -3.3), body], [Vector3(1.9, 0.06, 0.06), Vector3(0, 0.88, -2.9), body],
		[Vector3(2.2, 0.3, 3.3), Vector3(0, -0.72, -0.1), body],
		[Vector3(1.4, 0.5, 2.2), Vector3(0, 1.42, 0.1), body], [Vector3(0.45, 0.45, 5.6), Vector3(0, 0.75, 4.2), body],
		[Vector3(0.08, 1.3, 0.8), Vector3(0, 1.2, 6.9), body],
		[Vector3(0.09, 0.07, 3.6), Vector3(0.95, -1.15, -0.4), body], [Vector3(0.09, 0.07, 3.6), Vector3(-0.95, -1.15, -0.4), body],
		[Vector3(0.06, 0.62, 0.06), Vector3(0.95, -0.82, -1.3), body], [Vector3(0.06, 0.62, 0.06), Vector3(-0.95, -0.82, -1.3), body],
		[Vector3(0.06, 0.62, 0.06), Vector3(0.95, -0.82, 0.6), body], [Vector3(0.06, 0.62, 0.06), Vector3(-0.95, -0.82, 0.6), body],
	]
	_heli_parts = parts
	# inredningen: kabinen och cockpit i detalj (heli_cabin.gd); av lådorna syns bara de inre väggarna
	HeliCabin.build(h, body)
	for p: Array in parts:
		if (p.size() > 3 and bool(p[3])) or p[2] != inner:
			continue # bara träffyta (skalet och instrumentpanelen byggs i heli_model.gd och heli_cabin.gd)
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[0]
		m.mesh = bm
		m.material_override = p[2]
		m.position = p[1]
		h.add_child(m)
	_heli_rotor = Node3D.new()
	_heli_rotor.name = "Rotor"
	_heli_rotor.position = Vector3(0, 1.8, 0.1)
	h.add_child(_heli_rotor)
	var hm := HeliModel.build(h, _heli_rotor)
	var cab := OmniLight3D.new()
	cab.light_color = Color(0.55, 0.72, 0.78)
	cab.light_energy = 0.8
	cab.omni_range = 3.4
	cab.position = Vector3(0, 0.95, 0.2)
	h.add_child(cab)
	_heli_beacon = OmniLight3D.new()
	_heli_beacon.light_color = Color(1.0, 0.1, 0.05)
	_heli_beacon.omni_range = 3.0 # (räckvidd 7 m färgade dörrkarmen och kabinen röda vid varje blink)
	_heli_beacon.position = hm["beacon"] + Vector3(0, 0.12, 0)
	h.add_child(_heli_beacon)
	_heli_spot = SpotLight3D.new()
	_heli_spot.light_color = Color(1.0, 0.97, 0.9)
	_heli_spot.spot_range = 90.0
	_heli_spot.spot_angle = 11.0
	_heli_spot.spot_attenuation = 0.6
	_heli_spot.shadow_enabled = true
	_heli_spot.position = Vector3(0, -0.7, -3.0)
	h.add_child(_heli_spot)
	_heli_rope = MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.014
	rm.bottom_radius = 0.014
	rm.height = 1.0
	rm.radial_segments = 6
	_heli_rope.mesh = rm
	var img := Image.create(2, 16, false, Image.FORMAT_RGB8)
	for y: int in 16:
		var c := Color(0.62, 0.55, 0.4) if (y / 2) % 2 == 0 else Color(0.28, 0.25, 0.19)
		img.set_pixel(0, y, c)
		img.set_pixel(1, (y + 2) % 16, c)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_texture = ImageTexture.create_from_image(img)
	rmat.roughness = 0.95
	_heli_rope.material_override = rmat
	_heli_rope.visible = false
	_root.add_child(_heli_rope)
	return h


## Staden och skogen runt världen, för introts flygning (och nedfirningen): en mörk mark långt ut, skogen som svarta
## granar, staden som svarta hus med några tända fönster, kyrktornet, och en himmel som är ljusare vid horisonten
## så att siluetterna syns. {"center": [x, z], "forest": [r0, r1], "trees": n, "r": [r0, r1], "n": hus,
## "city_deg": [från, till] (staden ligger åt det hållet), "church": [vinkel°, r, höjd], "seed": n}
func _skyline_build(sd: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Stad"
	var rng := RandomNumberGenerator.new()
	rng.seed = int(sd.get("seed", 11))
	var c := _v2(sd.get("center", [45, 45]))
	var mat := func(col: Color, unshaded: bool) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 1.0
		m.disable_fog = true
		if unshaded:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return m
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1600, 1600)
	ground.mesh = pm
	ground.material_override = _ground_mat(Color(0.2, 0.16, 0.07), Color(0.08, 0.095, 0.04), 0.07)
	ground.position = Vector3(c.x, -0.04, c.y) # (strax under världens mark: kanten syns inte uppifrån)
	root.add_child(ground)
	# himlen: en ring långt ut, ljusast vid horisonten (moln som lyses upp av staden), svart uppåt
	var sky := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 640.0
	sc.bottom_radius = 640.0
	sc.height = 320.0
	sc.cap_top = false
	sc.cap_bottom = false
	sky.mesh = sc
	var grad := Gradient.new()
	grad.set_color(0, Color(0.0, 0.0, 0.0))
	grad.set_color(1, Color(0.075, 0.08, 0.1))
	grad.add_point(0.55, Color(0.03, 0.032, 0.045))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 0.62)
	var skm: StandardMaterial3D = mat.call(Color.WHITE, true)
	skm.albedo_texture = gt
	skm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sky.material_override = skm
	sky.position = Vector3(c.x, 110.0, c.y)
	root.add_child(sky)
	_moon_clouds(root, sd, c)
	var trees := int(sd.get("trees", 400))
	var fr: Array = sd.get("forest", [100, 200])
	var tm := MultiMesh.new()
	tm.transform_format = MultiMesh.TRANSFORM_3D
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 6
	tm.mesh = cone
	tm.instance_count = trees
	var town: Dictionary = sd.get("town", {})
	var t_deg := deg_to_rad(float(town.get("deg", 0.0)))
	var t_w := deg_to_rad(float(town.get("w_deg", 0.0)))
	for i: int in trees:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(float(fr[0]), float(fr[1]))
		var ht := rng.randf_range(9.0, 21.0)
		var wd := ht * rng.randf_range(0.32, 0.45)
		if not town.is_empty() and absf(angle_difference(a, t_deg)) < t_w:
			ht = 0.0 # parken och gatan mot Gallerian: ingen skog där (granen göms under marken)
		tm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wd, maxf(ht, 0.01), wd)),
			Vector3(c.x + cos(a) * rr, ht * 0.5 - 0.3 if ht > 0.0 else -5.0, c.y + sin(a) * rr)))
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = tm
	tmi.material_override = mat.call(Color(0.008, 0.014, 0.009), false)
	root.add_child(tmi)
	var n := int(sd.get("n", 90))
	var cr: Array = sd.get("r", [210, 420])
	var deg: Array = sd.get("city_deg", [40, 160])
	var hm := MultiMesh.new()
	hm.transform_format = MultiMesh.TRANSFORM_3D
	hm.mesh = BoxMesh.new()
	hm.instance_count = n
	var wins: Array[Transform3D] = []
	for i: int in n:
		var a := deg_to_rad(rng.randf_range(float(deg[0]), float(deg[1])))
		var rr := rng.randf_range(float(cr[0]), float(cr[1]))
		var p := c + Vector2(cos(a), sin(a)) * rr
		var w := rng.randf_range(14.0, 36.0)
		var dp := rng.randf_range(12.0, 24.0)
		var ht := rng.randf_range(8.0, 24.0) if rng.randf() < 0.82 else rng.randf_range(30.0, 52.0)
		var tw := (c - p).normalized()
		var yaw := atan2(tw.x, tw.y) + rng.randf_range(-0.15, 0.15)
		var bs := Basis(Vector3.UP, yaw)
		hm.set_instance_transform(i, Transform3D(bs * Basis.from_scale(Vector3(w, ht, dp)), Vector3(p.x, ht * 0.5 - 0.35, p.y)))
		# några tända fönster på sidan mot skolan (de flesta är mörka: ingen svarar)
		for k: int in rng.randi_range(0, 7):
			var u := rng.randf_range(-0.42, 0.42) * w
			var v := rng.randf_range(2.0, ht - 1.5)
			var wp := Vector3(p.x, v, p.y) + bs.z * (dp * 0.5 + 0.05) + bs.x * u
			wins.append(Transform3D(bs * Basis.from_scale(Vector3(1.1, 1.4, 0.1)), wp))
	var hmi := MultiMeshInstance3D.new()
	hmi.multimesh = hm
	hmi.material_override = mat.call(Color(0.012, 0.013, 0.017), false)
	root.add_child(hmi)
	var ch: Array = sd.get("church", [])
	if ch.size() >= 3:
		var a := deg_to_rad(float(ch[0]))
		var p := c + Vector2(cos(a), sin(a)) * float(ch[1])
		var hh := float(ch[2])
		for part: Array in [[Vector3(9, hh * 0.6, 9), hh * 0.3], [Vector3(6, hh * 0.1, 6), hh * 0.65]]:
			var tower := MeshInstance3D.new()
			var tb := BoxMesh.new()
			tb.size = part[0]
			tower.mesh = tb
			tower.material_override = hmi.material_override
			tower.position = Vector3(p.x, float(part[1]), p.y)
			root.add_child(tower)
		var spire := MeshInstance3D.new()
		var sp := CylinderMesh.new()
		sp.top_radius = 0.0
		sp.bottom_radius = 3.6
		sp.height = hh * 0.35
		sp.radial_segments = 4
		spire.mesh = sp
		spire.material_override = hmi.material_override
		spire.position = Vector3(p.x, hh * 0.7 + hh * 0.175, p.y)
		root.add_child(spire)
	if not wins.is_empty():
		var wm := MultiMesh.new()
		wm.transform_format = MultiMesh.TRANSFORM_3D
		wm.mesh = BoxMesh.new()
		wm.instance_count = wins.size()
		for i: int in wins.size():
			wm.set_instance_transform(i, wins[i])
		var wmi := MultiMeshInstance3D.new()
		wmi.multimesh = wm
		wmi.material_override = mat.call(Color(0.95, 0.68, 0.36), true)
		root.add_child(wmi)
	if not town.is_empty():
		_town_build(root, town, c, rng, mat)
	return root


## Månen: en skiva med mjuk kant, lite mörkare hav och ett svagt sken runt (billboard, inga texturer).
const MOON_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float disc = 1.0 - smoothstep(0.17, 0.185, r);
	float maria = 0.82 + 0.18 * n(p * 9.0 + 3.0) - 0.12 * smoothstep(0.45, 0.7, n(p * 4.0 + 11.0));
	float limb = 0.85 + 0.15 * sqrt(max(0.0, 1.0 - (r / 0.18) * (r / 0.18)));
	vec3 mc = vec3(0.93, 0.92, 0.86) * maria * limb;
	float glow = exp(-r * 7.0) * 0.55 + exp(-r * 2.6) * 0.12;
	ALBEDO = mix(vec3(0.55, 0.6, 0.7), mc, disc);
	ALPHA = clamp(disc + glow * (1.0 - disc), 0.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, r));
}
"""


## Marken: brus mellan två färger (gräs och jord, asfalt med lagningar, sand), utan texturer.
const GROUND_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 col_a : source_color = vec3(0.16, 0.13, 0.06);
uniform vec3 col_b : source_color = vec3(0.07, 0.09, 0.04);
uniform float scale = 0.12;
uniform float rough = 0.95;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = wp.xz * scale;
	float v = n(q) * 0.55 + n(q * 3.1 + 7.0) * 0.3 + n(q * 11.0 + 3.0) * 0.15;
	ALBEDO = mix(col_a, col_b, smoothstep(0.3, 0.75, v));
	ROUGHNESS = rough;
}
"""


func _ground_mat(a: Color, b: Color, scale: float, rough: float = 0.95) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col_a", a)
	m.set_shader_parameter("col_b", b)
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("rough", rough)
	return m


## Skolgården (bara utseende): asfalt runt huset, vägen och cykelbanan mot staden, parkeringen med bilar som står
## kvar, träd, häckar, lekparken och skolans skylt vid entrén.
func _grounds_build(gd: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Skolgarden"
	var asphalt := _ground_mat(Color(0.075, 0.075, 0.08), Color(0.045, 0.045, 0.05), 0.35, 0.8)
	var bike := _ground_mat(Color(0.11, 0.07, 0.065), Color(0.07, 0.05, 0.05), 0.35, 0.8)
	var sand := _ground_mat(Color(0.3, 0.25, 0.17), Color(0.22, 0.18, 0.12), 0.8)
	var rect := func(r: Array, y: float, m: Material) -> void:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(absf(float(r[2]) - float(r[0])), absf(float(r[3]) - float(r[1])))
		mi.mesh = pm
		mi.material_override = m
		mi.position = Vector3((float(r[0]) + float(r[2])) * 0.5, y, (float(r[1]) + float(r[3])) * 0.5)
		root.add_child(mi)
	var strip := func(a: Vector2, b: Vector2, wd: float, y: float, m: Material) -> void:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(wd, a.distance_to(b) + wd * 0.5)
		mi.mesh = pm
		mi.material_override = m
		var dv := b - a
		mi.transform = Transform3D(Basis(Vector3.UP, atan2(dv.x, dv.y)), Vector3((a.x + b.x) * 0.5, y, (a.y + b.y) * 0.5))
		root.add_child(mi)
	if gd.has("lawn"):
		# gräsmattan över hela världens markruta: samma mark som utanför (rutans kant syntes uppifrån)
		rect.call(gd["lawn"], 0.012, _ground_mat(Color(0.2, 0.16, 0.07), Color(0.08, 0.095, 0.04), 0.07))
	for r: Array in gd.get("asphalt", []):
		rect.call(r, 0.02, asphalt)
	for rd: Array in gd.get("roads", []):
		var pts: Array = rd[0]
		for i: int in pts.size() - 1:
			strip.call(_v2(pts[i]), _v2(pts[i + 1]), float(rd[1]), 0.025 + 0.002 * i, bike if String(rd[2]) == "bike" else asphalt)
	if gd.has("parking"):
		var pk: Array = gd["parking"]
		rect.call(pk, 0.022, asphalt)
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var cols := [Color(0.25, 0.04, 0.03), Color(0.1, 0.12, 0.16), Color(0.45, 0.45, 0.45), Color(0.05, 0.05, 0.05), Color(0.35, 0.33, 0.25)]
		for i: int in int(gd.get("cars", 4)):
			var car := Node3D.new()
			var x := lerpf(float(pk[0]) + 3.0, float(pk[2]) - 3.0, (float(i) + 0.5) / float(gd.get("cars", 4)))
			car.position = Vector3(x, 0.0, (float(pk[1]) + float(pk[3])) * 0.5 + rng.randf_range(-2.0, 2.0))
			car.rotation.y = rng.randf_range(-0.3, 0.3)
			var cm := StandardMaterial3D.new()
			cm.albedo_color = cols[i % cols.size()]
			cm.roughness = 0.45
			cm.metallic = 0.3
			for part: Array in [[Vector3(1.8, 0.75, 4.3), 0.6], [Vector3(1.6, 0.55, 2.3), 1.22]]:
				var b := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = part[0]
				b.mesh = bm
				b.material_override = cm
				b.position = Vector3(0, float(part[1]), -0.2 if float(part[1]) > 1.0 else 0.0)
				car.add_child(b)
			root.add_child(car)
	# träden: stam och krona (MultiMesh), buskarna: tillplattade klot
	var trees: Array = gd.get("trees", [])
	if not trees.is_empty():
		var crowns := MultiMesh.new()
		crowns.transform_format = MultiMesh.TRANSFORM_3D
		var sm := SphereMesh.new()
		sm.radial_segments = 10
		sm.rings = 5
		crowns.mesh = sm
		crowns.instance_count = trees.size() * 2
		var trunks := MultiMesh.new()
		trunks.transform_format = MultiMesh.TRANSFORM_3D
		var cy := CylinderMesh.new()
		cy.top_radius = 0.12
		cy.bottom_radius = 0.2
		cy.height = 1.0
		cy.radial_segments = 6
		trunks.mesh = cy
		trunks.instance_count = trees.size()
		for i: int in trees.size():
			var t: Array = trees[i]
			var k := float(t[2]) if t.size() > 2 else 1.0
			var p := Vector3(float(t[0]), 0.0, float(t[1]))
			trunks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(k, 4.2 * k, k)), p + Vector3(0, 2.1 * k, 0)))
			crowns.set_instance_transform(i * 2, Transform3D(Basis.from_scale(Vector3(5.2, 4.4, 5.2) * k), p + Vector3(0, 5.6 * k, 0)))
			crowns.set_instance_transform(i * 2 + 1, Transform3D(Basis.from_scale(Vector3(3.6, 3.2, 3.6) * k),
				p + Vector3(0.9 * k, 7.4 * k, -0.6 * k)))
		var ci := MultiMeshInstance3D.new()
		ci.multimesh = crowns
		var crm := StandardMaterial3D.new()
		crm.albedo_color = Color(0.12, 0.1, 0.04) # höstlöv i mörkret
		crm.roughness = 1.0
		ci.material_override = crm
		root.add_child(ci)
		var ti := MultiMeshInstance3D.new()
		ti.multimesh = trunks
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(0.07, 0.06, 0.05)
		ti.material_override = tm
		root.add_child(ti)
	var bushes: Array = gd.get("bushes", [])
	if not bushes.is_empty():
		var bm2 := MultiMesh.new()
		bm2.transform_format = MultiMesh.TRANSFORM_3D
		var bs := SphereMesh.new()
		bs.radial_segments = 8
		bs.rings = 4
		bm2.mesh = bs
		bm2.instance_count = bushes.size()
		for i: int in bushes.size():
			var b: Array = bushes[i]
			var k := float(b[2]) if b.size() > 2 else 1.0
			bm2.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1.9, 1.3, 1.9) * k), Vector3(float(b[0]), 0.45 * k, float(b[1]))))
		var bi := MultiMeshInstance3D.new()
		bi.multimesh = bm2
		var bmm := StandardMaterial3D.new()
		bmm.albedo_color = Color(0.05, 0.07, 0.035)
		bmm.roughness = 1.0
		bi.material_override = bmm
		root.add_child(bi)
	for lp: Array in gd.get("lamps", []):
		# gatlyktor som inte lyser längre
		var post := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.06
		pc.bottom_radius = 0.09
		pc.height = 6.5
		post.mesh = pc
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.2, 0.21, 0.22)
		pmat.metallic = 0.5
		post.material_override = pmat
		post.position = Vector3(float(lp[0]), 3.25, float(lp[1]))
		root.add_child(post)
		var head := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.35, 0.18, 0.9)
		head.mesh = hb
		head.material_override = pmat
		head.position = Vector3(float(lp[0]), 6.5, float(lp[1]) - 0.4)
		root.add_child(head)
	if gd.has("playground"):
		root.add_child(_playground_build(gd["playground"] as Array, sand))
	if gd.has("sign"):
		root.add_child(_school_sign(gd["sign"] as Array))
	return root


## Lekparken: sandplan, gungställning (en gunga hänger snett, en kedja av), rutschkana, klätterställning, sandlåda,
## en fjädergunga, staket runt. Färgerna har bleknat.
func _playground_build(pg: Array, sand: Material) -> Node3D:
	var n := Node3D.new()
	n.name = "Lekpark"
	n.position = Vector3(float(pg[0]), 0.0, float(pg[1]))
	n.rotation.y = deg_to_rad(float(pg[2]) if pg.size() > 2 else 0.0)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(18, 13)
	ground.mesh = pm
	ground.material_override = sand
	ground.position.y = 0.03
	n.add_child(ground)
	var paint := func(c: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.7
		return m
	var red: StandardMaterial3D = paint.call(Color(0.45, 0.1, 0.07))
	var yellow: StandardMaterial3D = paint.call(Color(0.55, 0.45, 0.1))
	var blue: StandardMaterial3D = paint.call(Color(0.1, 0.2, 0.35))
	var steel: StandardMaterial3D = paint.call(Color(0.35, 0.35, 0.36))
	steel.metallic = 0.6
	var wood: StandardMaterial3D = paint.call(Color(0.28, 0.2, 0.12))
	var box := func(sz: Vector3, at: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> void:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		b.mesh = bm
		b.material_override = m
		b.position = at
		b.rotation = rot
		n.add_child(b)
	var bar := func(a: Vector3, b: Vector3, r: float, m: Material) -> void:
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = a.distance_to(b)
		cm.radial_segments = 6
		c.mesh = cm
		c.material_override = m
		var y := (b - a).normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		c.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
		n.add_child(c)
	# gungställningen: två A-ben och en bom, två gungor (den ena hänger i en kedja)
	for sx: float in [-3.0, 1.0]:
		bar.call(Vector3(sx, 0, -6.0), Vector3(sx, 2.5, -5.0), 0.05, red)
		bar.call(Vector3(sx, 0, -4.0), Vector3(sx, 2.5, -5.0), 0.05, red)
	bar.call(Vector3(-3.0, 2.5, -5.0), Vector3(1.0, 2.5, -5.0), 0.05, red)
	for g: Array in [[-2.0, 0.0, 0.0], [0.0, 0.5, 0.35]]:
		var gx := float(g[0])
		bar.call(Vector3(gx - 0.25, 2.5, -5.0), Vector3(gx - 0.25 + float(g[2]) * 0.3, 0.55, -5.0 + float(g[1]) * 0.2), 0.008, steel)
		if float(g[2]) == 0.0:
			bar.call(Vector3(gx + 0.25, 2.5, -5.0), Vector3(gx + 0.25, 0.55, -5.0), 0.008, steel)
		box.call(Vector3(0.6, 0.05, 0.22), Vector3(gx + float(g[2]) * 0.2, 0.52 - float(g[2]) * 0.3, -5.0), blue, Vector3(0, 0, float(g[2]) * 1.2))
	# rutschkanan: trappa, plattform, kanan
	box.call(Vector3(1.0, 0.08, 1.0), Vector3(4.5, 1.6, 0.0), wood)
	for cx: float in [4.05, 4.95]:
		for cz: float in [-0.45, 0.45]:
			bar.call(Vector3(cx, 0, cz), Vector3(cx, 2.4, cz), 0.04, yellow)
	for k: int in 5:
		box.call(Vector3(0.6, 0.04, 0.18), Vector3(4.5, 0.3 + 0.3 * k, -0.7 - 0.22 * k * 0.4), wood)
	box.call(Vector3(0.6, 0.06, 3.2), Vector3(4.5, 0.85, 2.0), red, Vector3(deg_to_rad(31.0), 0, 0))
	# klätterställningen
	for cx2: float in [-6.0, -4.0]:
		for cz2: float in [1.0, 3.0]:
			bar.call(Vector3(cx2, 0, cz2), Vector3(cx2, 2.0, cz2), 0.04, blue)
	for yy: float in [0.7, 1.35, 2.0]:
		bar.call(Vector3(-6.0, yy, 1.0), Vector3(-4.0, yy, 1.0), 0.03, steel)
		bar.call(Vector3(-6.0, yy, 3.0), Vector3(-4.0, yy, 3.0), 0.03, steel)
		bar.call(Vector3(-6.0, yy, 1.0), Vector3(-6.0, yy, 3.0), 0.03, steel)
	# sandlådan och en fjädergunga (en häst som lutar)
	for e: Array in [[Vector3(2.4, 0.25, 0.12), Vector3(-1.0, 0.12, 4.0)], [Vector3(2.4, 0.25, 0.12), Vector3(-1.0, 0.12, 5.9)],
			[Vector3(0.12, 0.25, 2.0), Vector3(-2.2, 0.12, 4.95)], [Vector3(0.12, 0.25, 2.0), Vector3(0.2, 0.12, 4.95)]]:
		box.call(e[0], e[1], wood)
	bar.call(Vector3(2.5, 0, 4.5), Vector3(2.6, 0.45, 4.5), 0.06, steel)
	box.call(Vector3(0.3, 0.35, 0.8), Vector3(2.62, 0.62, 4.5), yellow, Vector3(0.25, 0, 0.12))
	# staketet runt
	var posts := MultiMesh.new()
	posts.transform_format = MultiMesh.TRANSFORM_3D
	posts.mesh = BoxMesh.new()
	var pts: Array[Transform3D] = []
	for i: int in 37:
		var u := float(i) / 36.0 * 4.0
		var side := int(u)
		var f := u - float(side)
		var p := Vector3.ZERO
		match side:
			0: p = Vector3(-9 + 18 * f, 0, -6.5)
			1: p = Vector3(9, 0, -6.5 + 13 * f)
			2: p = Vector3(9 - 18 * f, 0, 6.5)
			_: p = Vector3(-9, 0, 6.5 - 13 * f)
		if side == 3 and f > 0.35 and f < 0.65:
			continue # grinden står öppen
		pts.append(Transform3D(Basis.from_scale(Vector3(0.06, 0.9, 0.06)), p + Vector3(0, 0.45, 0)))
	posts.instance_count = pts.size()
	for i: int in pts.size():
		posts.set_instance_transform(i, pts[i])
	var pi := MultiMeshInstance3D.new()
	pi.multimesh = posts
	pi.material_override = steel
	n.add_child(pi)
	return n


## Skolans skylt vid entrén: kommunblå skiva på två stolpar, vit text, lite sned och smutsig.
func _school_sign(sg: Array) -> Node3D:
	var n := Node3D.new()
	n.name = "Skylt"
	n.position = Vector3(float(sg[0]), 0.0, float(sg[1]))
	n.rotation.y = deg_to_rad(float(sg[2]))
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.3, 0.3, 0.32)
	steel.metallic = 0.6
	# (1/1: 2,5 m bred och texten gick utanför: en vanlig skolskylt, 1,7 x 0,56 m på två stolpar)
	var bw := 1.7
	var bh := 0.56
	var by := 1.72
	for sx: float in [-0.68, 0.68]:
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.03
		cm.height = by + bh * 0.5 + 0.02
		post.mesh = cm
		post.material_override = steel
		post.position = Vector3(sx, cm.height * 0.5, -0.04)
		n.add_child(post)
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(bw, bh, 0.04)
	board.mesh = bm
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.06, 0.14, 0.3)
	blue.roughness = 0.6
	board.material_override = blue
	board.position = Vector3(0, by, 0)
	board.rotation.z = deg_to_rad(2.5)
	n.add_child(board)
	# texten belyst som skylten (1/1: oskuggad lyste den vit i mörkret, svävande framför en svart skylt)
	var t := _sign_label(String(sg[3]) if sg.size() > 3 else "SKOLA", 72, bw * 0.86, bh * 0.36, Color(0.88, 0.89, 0.85))
	t.position = Vector3(0, by + bh * 0.1, 0.021)
	t.rotation.z = deg_to_rad(2.5)
	n.add_child(t)
	var sub := _sign_label("F–9   Norrbacka kommun", 32, bw * 0.6, bh * 0.14, Color(0.78, 0.8, 0.77))
	sub.position = Vector3(0.0, by - bh * 0.26, 0.021)
	sub.rotation.z = deg_to_rad(2.5)
	n.add_child(sub)
	# skyltbelysningen: en arm över skylten med en lampa som lyser ned på den (annars syns den inte i natten)
	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.03, 0.03, 0.44)
	arm.mesh = am
	arm.material_override = steel
	arm.position = Vector3(0.0, by + bh * 0.5 + 0.05, 0.2)
	n.add_child(arm)
	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.5, 0.05, 0.09)
	head.mesh = hm
	head.material_override = steel
	head.position = Vector3(0.0, by + bh * 0.5 + 0.05, 0.42)
	n.add_child(head)
	var sl := SpotLight3D.new()
	sl.position = Vector3(0.0, by + bh * 0.5 + 0.02, 0.42)
	sl.light_color = Color(1.0, 0.9, 0.74)
	sl.light_energy = 1.6
	sl.spot_range = 2.2
	sl.spot_angle = 78.0
	sl.spot_attenuation = 0.2
	sl.spot_angle_attenuation = 0.4
	sl.shadow_enabled = false
	n.add_child(sl)
	sl.rotation = Vector3(-deg_to_rad(36.0), 0.0, 0.0) # ljuset går längs -z: ned och bakåt mot skyltens mitt
	return n


## En skylttext som får plats i max_w x max_h meter (bildpunktens storlek ur teckensnittets mått), belyst.
func _sign_label(text: String, fs: int, max_w: float, max_h: float, col: Color) -> Label3D:
	var t := Label3D.new()
	t.text = text
	t.font_size = fs
	t.outline_size = 0
	t.modulate = col
	t.shaded = true
	t.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	var f: Font = t.font if t.font != null else ThemeDB.fallback_font
	var sz := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	t.pixel_size = minf(max_w / maxf(1.0, sz.x), max_h / maxf(1.0, sz.y))
	return t


## Månen över staden (en skiva med sken, MOON_SHADER).
func _moon_clouds(root: Node3D, sd: Dictionary, c: Vector2) -> void:
	var mv: Array = sd.get("moon", [])
	if mv.size() < 2:
		return
	var az := deg_to_rad(float(mv[0]))
	var el := deg_to_rad(float(mv[1]))
	var dir := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
	var mp := Vector3(c.x, 0.0, c.y) + dir * 560.0
	var moon := MeshInstance3D.new()
	var mq := QuadMesh.new()
	mq.size = Vector2(70, 70)
	moon.mesh = mq
	var msh := Shader.new()
	msh.code = MOON_SHADER
	var mmat := ShaderMaterial.new()
	mmat.shader = msh
	moon.material_override = mmat
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moon.position = mp
	root.add_child(moon)


## Vägen till Gallerian, sedd från helikoptern: parken (gräsmatta, lövträd, grusgångar med några lyktor som
## fortfarande lyser), gatan bredvid med gatlyktor, tvärgatan, parkeringen full av dem i natriumljuset och Gallerian
## själv med en neonskylt där en bokstav har slocknat. Allt i en riktning (town.deg) från skolan; bara i introt.
func _town_build(root: Node3D, td: Dictionary, c: Vector2, rng: RandomNumberGenerator, mat: Callable) -> void:
	var a := deg_to_rad(float(td.get("deg", 0.0)))
	var fw := Vector2(cos(a), sin(a))            # från skolan mot Gallerian
	var sd := Vector2(-fw.y, fw.x)               # åt sidan
	var mr := float(td.get("mall_r", 300.0))
	var at := func(f: float, s: float, y: float = 0.0) -> Vector3:
		var p := c + fw * f + sd * s
		return Vector3(p.x, y, p.y)
	var yaw := atan2(fw.x, fw.y)                 # basens +z längs fw
	var bs := Basis(Vector3.UP, yaw)
	var plane := func(f: float, s: float, len_f: float, len_s: float, y: float, col: Color, unshaded: bool) -> void:
		var m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(len_s, len_f)
		m.mesh = pm
		m.material_override = mat.call(col, unshaded)
		root.add_child(m)
		m.transform = Transform3D(bs, at.call(f, s, y))
	var lamp := func(p: Vector3, col: Color, h: float, light: bool, rng_l: float) -> void:
		var head := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.45
		sm.height = 0.9
		sm.radial_segments = 6
		sm.rings = 3
		head.mesh = sm
		var hm: StandardMaterial3D = mat.call(col, true)
		head.material_override = hm
		root.add_child(head)
		head.position = p + Vector3(0, h, 0)
		if light:
			var l := OmniLight3D.new()
			l.light_color = col
			l.light_energy = 2.4
			l.omni_range = rng_l
			l.omni_attenuation = 1.2
			root.add_child(l)
			l.position = p + Vector3(0, h - 0.6, 0)
	# parken: gräsmattan, grusgångarna i kryss, lyktor längs gångarna
	var p0 := float((td.get("park", [70, 240]) as Array)[0])
	var p1 := float((td.get("park", [70, 240]) as Array)[1])
	var pw := float(td.get("park_w", 120.0))
	plane.call((p0 + p1) * 0.5, 0.0, p1 - p0, pw, -0.3, Color(0.07, 0.095, 0.045), false)
	var paths: Array = [[Vector2(p0, -pw * 0.45), Vector2(p1, pw * 0.4)], [Vector2(p0, pw * 0.42), Vector2(p1, -pw * 0.3)],
		[Vector2(p0, 0.0), Vector2(p1, 0.0)]]
	var path_col := Color(0.3, 0.27, 0.22)
	for pth: Array in paths:
		var q0: Vector2 = pth[0]
		var q1: Vector2 = pth[1]
		var mid := (q0 + q1) * 0.5
		var dv := q1 - q0
		var m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(3.0, dv.length())
		m.mesh = pm
		m.material_override = mat.call(path_col, false)
		root.add_child(m)
		var ang := atan2(dv.y, dv.x)          # i (f, s)-planet, från fw mot sd
		m.transform = Transform3D(Basis(Vector3.UP, yaw - ang), at.call(mid.x, mid.y, -0.27))
		for k: int in 3:
			var u := (float(k) + 0.5) / 3.0
			var q := q0 + dv * u
			lamp.call(at.call(q.x, q.y + 2.5), Color(1.0, 0.82, 0.55), 3.6, k != 1 or pth == paths[2], 13.0)
	# lövträden i parken (klot på stammar), inte på gångarna
	var crowns := MultiMesh.new()
	crowns.transform_format = MultiMesh.TRANSFORM_3D
	var cm := SphereMesh.new()
	cm.radial_segments = 8
	cm.rings = 4
	crowns.mesh = cm
	var nt := int(td.get("park_trees", 70))
	crowns.instance_count = nt
	for i: int in nt:
		var f := rng.randf_range(p0 + 6.0, p1 - 6.0)
		var sv := rng.randf_range(-pw * 0.47, pw * 0.47)
		if absf(sv) < 5.0:
			sv += 9.0 * signf(sv + 0.01)
		var r := rng.randf_range(2.0, 3.6)
		crowns.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(r * 2.0, r * 1.7, r * 2.0)),
			at.call(f, sv, r * 1.2 + 2.0)))
	var cmi := MultiMeshInstance3D.new()
	cmi.multimesh = crowns
	cmi.material_override = mat.call(Color(0.035, 0.04, 0.02), false)
	root.add_child(cmi)
	# gatan längs parken och tvärgatan framför Gallerian, gatlyktor (natrium) längs båda
	var road_col := Color(0.045, 0.045, 0.05)
	var rs := pw * 0.5 + 9.0
	plane.call((p0 + mr) * 0.5 - 20.0, rs, mr - p0 - 10.0, 9.0, -0.25, road_col, false)
	var cross_f := mr - 48.0
	plane.call(cross_f, 0.0, 9.0, 340.0, -0.24, road_col, false)
	var sodium := Color(1.0, 0.62, 0.25)
	var f2 := p0
	var li := 0
	while f2 < cross_f - 8.0:
		lamp.call(at.call(f2, rs + 5.5), sodium, 7.5, li % 2 == 0, 20.0)
		f2 += 26.0
		li += 1
	for k: int in 9:
		var s2 := -150.0 + 37.5 * float(k)
		lamp.call(at.call(cross_f - 5.5, s2), sodium, 7.5, k % 3 == 1, 20.0)
	# parkeringen och bilarna (stående kvar sedan den natten, på sned)
	var pk_f := cross_f + 24.0
	plane.call(pk_f, 0.0, 34.0, 150.0, -0.22, Color(0.07, 0.07, 0.075), false)
	var cars := MultiMesh.new()
	cars.transform_format = MultiMesh.TRANSFORM_3D
	cars.use_colors = true
	cars.mesh = BoxMesh.new()
	var ncar := 34
	cars.instance_count = ncar
	var car_cols := [Color(0.25, 0.04, 0.03), Color(0.1, 0.12, 0.16), Color(0.5, 0.5, 0.5), Color(0.05, 0.05, 0.05),
		Color(0.4, 0.4, 0.38), Color(0.08, 0.15, 0.1)]
	for i: int in ncar:
		var row := i % 3
		var f := pk_f - 11.0 + row * 11.0 + rng.randf_range(-1.0, 1.0)
		var sv := -66.0 + float(i / 3) * 11.5 + rng.randf_range(-2.0, 2.0)
		var cb := bs * Basis(Vector3.UP, rng.randf_range(-0.25, 0.25) + (PI * 0.5 if rng.randf() < 0.85 else 0.0))
		cars.set_instance_transform(i, Transform3D(cb * Basis.from_scale(Vector3(1.8, 1.4, 4.4)), at.call(f, sv, 0.45)))
		cars.set_instance_color(i, car_cols[rng.randi() % car_cols.size()])
	var cmi2 := MultiMeshInstance3D.new()
	cmi2.multimesh = cars
	var carm: StandardMaterial3D = mat.call(Color.WHITE, false)
	carm.vertex_color_use_as_albedo = true
	carm.roughness = 0.4
	cmi2.material_override = carm
	root.add_child(cmi2)
	for k: int in 4:
		lamp.call(at.call(pk_f + 4.0, -54.0 + 36.0 * float(k)), sodium, 9.0, true, 42.0)
	var glow := OmniLight3D.new() # skenet över parkeringen (syns långt ifrån: där står de)
	glow.light_color = sodium
	glow.light_energy = 3.0
	glow.omni_range = 70.0
	glow.omni_attenuation = 0.8
	root.add_child(glow)
	glow.position = at.call(pk_f, 0.0, 22.0)
	# Gallerian: ett stort lågt hus, tak, entrén med lite ljus kvar, neonskylten
	var mall_f := mr + 36.0
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(120.0, 14.0, 70.0)
	body.mesh = bm
	body.material_override = mat.call(Color(0.1, 0.095, 0.09), false)
	root.add_child(body)
	body.transform = Transform3D(bs, at.call(mall_f, 0.0, 6.7))
	var roof := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(110.0, 1.2, 60.0)
	roof.mesh = rb
	roof.material_override = mat.call(Color(0.16, 0.16, 0.17), false)
	root.add_child(roof)
	roof.transform = Transform3D(bs, at.call(mall_f + 2.0, 0.0, 14.2))
	var glass := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(24.0, 5.0, 0.3)
	glass.mesh = gb
	glass.material_override = mat.call(Color(0.55, 0.45, 0.3), true)
	root.add_child(glass)
	glass.transform = Transform3D(bs, at.call(mall_f - 35.1, 0.0, 2.5))
	var sign := Label3D.new()
	sign.text = "GALLER AN"                     # I:et har slocknat
	sign.font_size = 160
	sign.pixel_size = 0.075
	sign.outline_size = 0
	sign.modulate = Color(1.0, 0.25, 0.2)
	sign.shaded = false
	sign.double_sided = false
	sign.no_depth_test = false
	root.add_child(sign)
	# texten läses från +z: vänd den mot skolan (-fw)
	sign.transform = Transform3D(Basis(Vector3.UP, yaw + PI), at.call(mall_f - 35.3, 0.0, 10.0))
	var sl := OmniLight3D.new()
	sl.light_color = Color(1.0, 0.3, 0.25)
	sl.light_energy = 1.5
	sl.omni_range = 16.0
	root.add_child(sl)
	sl.position = at.call(mall_f - 38.0, 0.0, 9.0)
	_neon = sign
	_neon_l = sl
	# vaktrummet: ett litet varmt fönster högt upp på Gallerians gavel (där Lena sitter; ingen pekar på det)
	var vw := MeshInstance3D.new()
	var vb := BoxMesh.new()
	vb.size = Vector3(3.2, 1.6, 0.2)
	vw.mesh = vb
	vw.material_override = mat.call(Color(1.0, 0.78, 0.45), true)
	root.add_child(vw)
	vw.transform = Transform3D(bs, at.call(mall_f - 35.1, -44.0, 9.6))
	var vl := OmniLight3D.new()
	vl.light_color = Color(1.0, 0.75, 0.4)
	vl.light_energy = 0.8
	vl.omni_range = 9.0
	root.add_child(vl)
	vl.position = at.call(mall_f - 37.5, -44.0, 9.6)
	# husen runt Gallerian (mörka, några fönster)
	var hm2 := MultiMesh.new()
	hm2.transform_format = MultiMesh.TRANSFORM_3D
	hm2.mesh = BoxMesh.new()
	hm2.instance_count = 14
	for i: int in 14:
		var side := -1.0 if i % 2 == 0 else 1.0
		var f := mall_f + rng.randf_range(-40.0, 90.0)
		var sv := side * rng.randf_range(85.0, 170.0)
		var ht := rng.randf_range(10.0, 28.0)
		hm2.set_instance_transform(i, Transform3D(bs * Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)) *
			Basis.from_scale(Vector3(rng.randf_range(18, 34), ht, rng.randf_range(14, 22))), at.call(f, sv, ht * 0.5 - 0.35)))
	var hmi2 := MultiMeshInstance3D.new()
	hmi2.multimesh = hm2
	hmi2.material_override = mat.call(Color(0.012, 0.013, 0.017), false)
	root.add_child(hmi2)
	# de döda: tätt på parkeringen och vid entrén, glesare på gatan och i parken
	var dead := MultiMesh.new()
	dead.transform_format = MultiMesh.TRANSFORM_3D
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.75
	cap.radial_segments = 6
	cap.rings = 2
	dead.mesh = cap
	var nd := int(td.get("horde", 320))
	dead.instance_count = nd
	for i: int in nd:
		var f: float
		var sv: float
		var u := rng.randf()
		if u < 0.62:
			f = rng.randf_range(cross_f + 4.0, mall_f - 36.0)
			sv = rng.randfn(0.0, 30.0)
		elif u < 0.82:
			f = rng.randf_range(p1 - 40.0, cross_f + 6.0)
			sv = rng.randfn(0.0, 55.0)
		else:
			f = rng.randf_range(p0 + 10.0, p1)
			sv = rng.randf_range(-pw * 0.5, rs + 6.0)
		dead.set_instance_transform(i, Transform3D(Basis(Vector3(1, 0, 0), rng.randf_range(-0.15, 0.15)),
			at.call(f, sv, 0.6)))
	var dmi := MultiMeshInstance3D.new()
	dmi.multimesh = dead
	dmi.material_override = mat.call(Color(0.13, 0.12, 0.11), false)
	root.add_child(dmi)


## Lenas reaktioner (banans "cues": {first_seen, first_charge, first_kill, grabbed: {text, voice, urgent}}): var och
## en en gång per bana. De väntar tills radion är tyst (högst 5 s, sedan är de för sena), "urgent" avbryter.
func _cue(name: String) -> void:
	var cues: Dictionary = data.get("cues", {})
	if not cues.has(name) or _cue_done.has(name):
		return
	_cue_done[name] = true
	var msg: Dictionary = cues[name]
	_log("CUE %s" % name)
	if bool(msg.get("urgent", false)):
		_radio(msg)
	else:
		_cue_q.append([_clock + 5.0, msg])


func _cue_step() -> void:
	if _cue_q.is_empty() or _clock < _radio_until:
		return
	var c: Array = _cue_q.pop_front()
	if _clock <= float(c[0]):
		_radio(c[1])


## Hur lång en replik är (s), utan att spela den.
func _say_len(voice: String) -> float:
	var path := String(data.get("voice_dir", "")).path_join(voice + ".wav")
	if voice == "" or not FileAccess.file_exists(path):
		return 0.0
	var st := AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
	return st.get_length() if st != null else 0.0


func _say(voice: String) -> float:
	if voice == "" or String(data.get("voice_dir", "")) == "":
		return 0.0
	var path := String(data["voice_dir"]).path_join(voice + ".wav")
	if not FileAccess.file_exists(path):
		return 0.0
	var st := AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
	if st == null:
		return 0.0
	_log("SAY %s" % voice)
	if _voice == null:
		_voice = AudioStreamPlayer.new()
		_voice.name = "Radio"
		_voice.volume_db = float(data.get("voice_db", 2.0))
		add_child(_voice)
	_voice.stream = st
	_voice.play()
	# radion ska höras: omgivningen tystnar medan den talar (världens ljud sänks i _duck_step)
	var au := _audio()
	if au != null and au.has_method("hush"):
		au.call("hush", st.get_length() + 0.3, 0.4)
	return st.get_length()


## Världens ljud (stön, steg, brum) sänks 10 dB medan radion talar, och kommer tillbaka mjukt.
var _duck_db := 0.0
func _duck_step(delta: float) -> void:
	var want := -10.0 if _voice != null and _voice.playing else 0.0
	_duck_db = move_toward(_duck_db, want, 30.0 * delta)
	var iw := AudioServer.get_bus_index("WS_World")
	if iw >= 0:
		AudioServer.set_bus_volume_db(iw, _duck_db)


func _audio() -> Node:
	var a: Node = main.get("audio") if main != null else null
	return a if a != null and bool(a.get("enabled")) else null


func _snd(role: String) -> String:
	return String((data.get("sounds", {}) as Dictionary).get(role, SND.get(role, "")))


## Spelar rollens ljud: vid en punkt på golvet (Vector2, höjd y över golvet) eller "near" (i örat).
var _last_roar := -9.0
func _sfx(role: String, where: Variant, db: float = -6.0, y: float = 1.5) -> void:
	var a := _audio()
	if a == null or _snd(role) == "":
		return
	var w: Variant = where
	if where is Vector2:
		w = [(where as Vector2).x, _floor + y, (where as Vector2).y]
	var zv := role == "roar" or role == "groan"
	if role == "roar":
		# (1/1 kväll) för högt och enformigt: lägre, och inte två skrik ovanpå varandra
		if _clock - _last_roar < 0.9:
			return
		_last_roar = _clock
		db -= 4.0
	elif role == "groan":
		db -= 2.0
	var pl: Variant = a.call("play", _snd(role), w, db)
	if zv and pl is AudioStreamPlayer3D:
		(pl as AudioStreamPlayer3D).pitch_scale = randf_range(0.78, 1.2) # olika röster


## Zombiernas ljud: stön med ojämna mellanrum när de går eller kryper, ett släpande steg, svagare stön från dem
## som sover i närheten (man hör att något finns där), hjärtslag när en är nära.
func _zsounds(z: Dictionary, delta: float) -> void:
	var st := String(z["state"])
	var pos: Vector2 = z["pos"]
	var zi := zombies.find(z)
	var n := int(z.get("n_snd", 0))
	z["groan_t"] = float(z.get("groan_t", 1.0 + 2.0 * _roll(zi, 0, 7))) - delta
	if st in ["walk", "crawl", "rise", "reel"]:
		if float(z["groan_t"]) <= 0.0:
			_sfx("groan", pos, -4.0, 0.4 if st == "crawl" else 1.6)
			z["groan_t"] = 2.6 + 3.5 * _roll(zi, n, 11)
			z["n_snd"] = n + 1
		if st == "walk":
			z["drag_t"] = float(z.get("drag_t", 0.5)) - delta
			if float(z["drag_t"]) <= 0.0:
				_sfx("drag", pos, -14.0, 0.05)
				z["drag_t"] = 1.05
	elif st == "dormant" and pos.distance_to(_sp) < 10.0 and float(z["groan_t"]) <= 0.0 and String(z["start"]) != "lunge":
		_sfx("groan", pos, -16.0, 1.0)
		z["groan_t"] = 7.0 + 6.0 * _roll(zi, n, 13)
		z["n_snd"] = n + 1


func _energy() -> float:
	if main != null and main.get("_shoot_cfg") is Dictionary:
		return float((main.get("_shoot_cfg") as Dictionary).get("energy_j", 520.0))
	return 520.0


## Studs mot hårda ytor när kulan tar snett (ingen text: det ska bara hända, som på riktigt).
func _deflect(info: Dictionary) -> Dictionary:
	var mat := String(info.get("material", ""))
	var nrm: Vector3 = info.get("normal", Vector3.UP)
	var dir: Vector3 = info.get("dir", Vector3.FORWARD)
	var kind := String(info.get("kind", ""))
	if (kind == "" or kind == "building_shell") and nrm.y > 0.7:
		mat = "floor"
	if not HARD.has(mat) or (bool(info.get("broke", false)) and float(info.get("left", 0.0)) > 0.0):
		return {}
	var graze := rad_to_deg(asin(clampf(-dir.dot(nrm), 0.0, 1.0)))
	var hard: Array = HARD[mat]
	if graze >= float(hard[1]):
		return {}
	var sn := int(info.get("shot", 0))
	var depth := int(info.get("depth", 0))
	if _roll(sn, depth, 1) >= float(hard[0]) * lerpf(0.9, 0.3, graze / float(hard[1])):
		return {}
	var out := dir.bounce(nrm)
	out = (out - nrm * out.dot(nrm) * 0.5).normalized() # flackare ut än in
	out = out.rotated(nrm, deg_to_rad(lerpf(-7.0, 7.0, _roll(sn, depth, 2))))
	if out.dot(nrm) < 0.03:
		out = (out + nrm * 0.05).normalized()
	_log("RICOCHET %s %.0f°" % [mat, graze])
	return {"dir": out, "keep": lerpf(0.35, 0.6, _roll(sn, depth, 3)) * (1.0 - graze / 90.0), "sound": "ricochet", "db": -6.0,
		"sparks": mat in ["metal", "stone", "concrete", "floor"]}


func _roll(sn: int, depth: int, k: int) -> float:
	return float(hash([sn, depth, k, "nattronden"]) & 0xFFFF) / 65536.0


## En kula som studsat kan träffa en zombie på vägen.
func _on_flew(info: Dictionary) -> void:
	var sn := int(info.get("shot", 0))
	var dir: Vector3 = info.get("dir", Vector3.FORWARD)
	if int(info.get("depth", 0)) == 0:
		_first_dir[sn] = dir
		return
	if _state != "play" or not _first_dir.has(sn) or (_first_dir[sn] as Vector3).dot(dir) > 0.999 or float(info.get("energy", 0.0)) < MIN_HIT_J:
		return
	var o: Vector3 = info["from"]
	var to: Vector3 = info["to"]
	var best_t := o.distance_to(to)
	var best_z: Dictionary = {}
	var zone := ""
	for z: Dictionary in zombies:
		if not _alive(z):
			continue
		for seg: Array in _segs_at(z, 0.0):
			var t := _ray_capsule(o, dir, seg[0], seg[1], float(seg[2]))
			if t < best_t:
				best_t = t
				best_z = z
				zone = String(seg[3])
	if best_z.is_empty():
		return
	hits += 1
	_hit(best_z, zone, o + dir * best_t, dir)
	_log("HIT ricochet zombie/%d %s" % [zombies.find(best_z), zone])

## Något föll och slog i (en nedskjuten taklampa, ett skåp som välte, en hylla): landar det på en zombie träffar det
## den: lätta saker får den att vackla, tunga slår omkull den (den reser sig), riktigt tunga krossar den.
## Höga skåp och hyllor som välter när man skjuter på dem (spelets regel: en kula rubbar inte ett skåp på riktigt,
## men här ska det gå): andra träffen i samma skåp, högt nog, knuffar det över ända åt skottets håll. Faller det på
## en zombie tar _on_fell hand om resten. Skåpen står mot väggar, så de tippar framåt, ut i rummet.
const TOPPLE := {"old_cabinet": 1.0, "bookshelf": 0.8, "kitchen_shelf": 0.8, "locker": 0.9, "home_wardrobe": 1.0, "store_shelf": 0.7}
var _topple_hits := {}


## Sönderskjutet: ett föremål räknas en gång (en tallrik, en ruta, en planka i dörren räknas som dörren)
func _on_broke(info: Dictionary) -> void:
	var id := String(info.get("entity", ""))
	if id != "" and String(info.get("cause", "")) == "shot" and _state == "play":
		_broken[id] = true
	if _state == "play":
		_break_events(info)


## Händelser när något går sönder (banans "on_break"): [{"kind": "fuse_box", "near": [x, z], "r": 2.0, "entity": id,
## "do": {...}}]: kind, near och entity väljer vad (alla som anges måste stämma); var och en händer en gång per bana.
## do: "lights": "off" (strömmen går: allt ljus i banan slocknar för gott, kamerorna också, bara ficklampan kvar),
## "set": "flagga" (repliker med "alt" byter till sin variant), "text"/"voice" (radion, efter "delay_s"), "sfx".
## En replik (steg, cue, händelse) med "cams": "off" släcker kamerorna (hon ser en inte längre).
func _break_events(info: Dictionary) -> void:
	var evs: Array = data.get("on_break", [])
	for i: int in evs.size():
		if _ev_done.has(i):
			continue
		var ev: Dictionary = evs[i]
		if ev.has("entity") and String(ev["entity"]) != String(info.get("entity", "")):
			continue
		if ev.has("kind") and String(ev["kind"]) != String(info.get("kind", "")):
			continue
		if ev.has("near"):
			var at: Vector3 = info.get("at", Vector3.INF)
			if not at.is_finite() or Vector2(at.x, at.z).distance_to(_v2(ev["near"])) > float(ev.get("r", 2.0)):
				continue
		_ev_done[i] = true
		_log("EVENT on_break %d %s" % [i, String(info.get("entity", ""))])
		_do_event(ev.get("do", {}) as Dictionary)


func _do_event(d: Dictionary) -> void:
	if d.has("set"):
		_flags[String(d["set"])] = true
	if String(d.get("lights", "")) == "off":
		_power_out()
	if d.has("sfx"):
		_sfx(String(d["sfx"]), "near", float(d.get("db", -6.0)))
	if d.has("text"):
		var msg := d.duplicate()
		msg.erase("alt")
		var tw := create_tween()
		tw.tween_interval(float(d.get("delay_s", 0.0)))
		tw.tween_callback(func() -> void:
			if _state == "play":
				_radio(msg))


## Strömmen går: lamporna fladdrar och slocknar för gott (glödtrådarna och skärmarna också, kamerornas lampor), det
## svaga ljuset i rummet dämpas. Ficklampan och zombiernas ljus (ficklampan som fångar dem) är kvar.
func _power_out() -> void:
	if _flags.has("_power_out_done"):
		return
	_flags["_power_out_done"] = true
	_flags["power_out"] = true
	_sfx("flicker", "near", -4.0)
	if main.has_method("torch_event"):
		main.call("torch_event", "flicker", 0.6)
	var root: Node = main.get("world_root")
	var tw := create_tween()
	for k: int in 3:
		tw.tween_callback(_power_flick.bind(root, false))
		tw.tween_interval(0.07 + 0.05 * k)
		tw.tween_callback(_power_flick.bind(root, true))
		tw.tween_interval(0.12)
	tw.tween_callback(func() -> void:
		_power_flick(root, false)
		var owners := {}
		for l: Node in (root.find_children("*", "Light3D", true, false) if root != null else []):
			if l.name == "Torch" or l.name == "ZombieLight":
				continue
			var n: Node = l
			while n != null and n != root and not n.has_meta("entity"):
				n = n.get_parent()
			if n != null and n != root and brk != null and brk.has_method("_lights_off"):
				owners[n.get_instance_id()] = n
			(l as Light3D).visible = false
		for n: Node in owners.values():
			brk.call("_lights_off", n)
		_bo_lights = []
		main.set("ambient_k", float(data.get("power_out_ambient", 0.25)))
		# rummens prober: deras eget omgivningsljus och speglingen (infångad med lamporna tända) dämpas också
		for pr: Node in (root.find_children("*", "ReflectionProbe", true, false) if root != null else []):
			(pr as ReflectionProbe).ambient_color_energy *= float(data.get("power_out_ambient", 0.25))
			(pr as ReflectionProbe).intensity *= 0.3
		var env: Environment = main.get("env")
		if env != null and (main.get("demo") as Dictionary).get("player", {}).get("indoor_ambient", []).size() < 4:
			env.ambient_light_energy *= float(data.get("power_out_ambient", 0.25))
		_log("POWER_OUT"))


## Övervakningskamerorna dör (deras lampor slutar blinka): Lena har tappat bilden.
func _cams_off() -> void:
	var root: Node = main.get("world_root") if main != null else null
	if root == null:
		return
	for l: Node in root.find_children("LedLight", "Light3D", true, false):
		(l as Light3D).visible = false
	_log("CAMS_OFF")


func _power_flick(root: Node, on: bool) -> void:
	if root == null:
		return
	for l: Node in root.find_children("*", "Light3D", true, false):
		if l.name != "Torch" and l.name != "ZombieLight":
			if not on:
				l.set_meta("pf_was", (l as Light3D).visible)
				(l as Light3D).visible = false
			elif bool(l.get_meta("pf_was", false)):
				(l as Light3D).visible = true


func _on_struck(info: Dictionary) -> void:
	_block_struck(info)
	var kind := String(info.get("kind", ""))
	if kind == String(data.get("kind", "zombie")) and String(info.get("cause", "")) == "shot" and brk != null:
		_struck_figure(info)
		return
	if not TOPPLE.has(kind) or String(info.get("cause", "")) != "shot" or brk == null:
		return
	# skotten räknas, inte träffarna (en kula genom dörr och bakstycke träffar två gånger)
	var id := String(info.get("entity", ""))
	var seen: Dictionary = _topple_hits.get(id, {})
	seen[int(info.get("shot", 0))] = true
	_topple_hits[id] = seen
	var at: Vector3 = info.get("at", Vector3.ZERO)
	if seen.size() != 2 or at.y < _floor + 0.9 or seen.has(-1):
		return
	seen[-1] = true
	var d: Vector3 = info.get("dir", Vector3.FORWARD)
	var flat := Vector3(d.x, 0.0, d.z).normalized()
	var h: Dictionary = brk.call("pick", at - d * 0.15, d, 0.3)
	var node: Node = h.get("mi") as Node if not h.is_empty() else null
	while node != null and not node.has_meta("entity"):
		node = node.get_parent()
	if node == null or not brk.has_method("promote"):
		return
	var body: RigidBody3D = brk.call("promote", node) as RigidBody3D
	if body == null:
		return
	body.freeze = false
	body.sleeping = false
	# skåpen står mot väggen: skjuts de i sank tippar de framåt, ut i rummet (mot skytten), inte in i väggen.
	# Knuffen räcker för att det ska gå över kanten (rörelsemängd efter massan), högt upp
	var top := Vector3(at.x, maxf(at.y, _floor + 1.5), at.z)
	body.apply_impulse(-flat * body.mass * 1.6 * float(TOPPLE[kind]), top - body.global_position)
	_log("TOPPLE %s %.0f kg" % [id, body.mass])


func _on_fell(info: Dictionary) -> void:
	if _state != "play":
		return
	var at: Vector3 = info.get("at", Vector3.INF)
	if at == Vector3.INF:
		return
	var kind := String(info.get("kind", ""))
	var cat: Object = Catalog.shared()
	var m: Dictionary = cat.call("get_entry", cat.call("resolve", kind, "kind"))
	var brk_m: Dictionary = m.get("break", {})
	var fp: Array = m.get("footprint_m", [0.4, 0.4])
	# massan ur katalogen; annars uppskattad ur måtten (möbel: ca 60 kg/m3 av sin box, ett skåp på 2 m ca 70 kg)
	var est := float(fp[0]) * float(fp[1] if fp.size() > 1 else fp[0]) * float(m.get("height_m", 0.5)) * 60.0
	var mass := float(brk_m.get("mass_kg", maxf(est, 2.0)))
	var byv: Array = brk_m.get("mass_kg_by_variant", [])
	var v := int(info.get("variant", 0))
	if v < byv.size():
		mass = float(byv[v])
	var reach := 0.35 + 0.5 * maxf(float(fp[0]), float(fp[1] if fp.size() > 1 else fp[0]))
	var e := 0.5 * mass * pow(float(info.get("speed", 0.0)), 2.0)
	for z: Dictionary in zombies:
		if not _alive(z) or String(z["state"]) in ["dormant", "wander"] and e < 30.0:
			continue
		var zp: Vector2 = z["pos"]
		if _clock - float(z.get("burst_at", -9.0)) < 1.6:
			continue # bråten den själv slog igenom
		# en liggande zombie (kryper, har snubblat) är lång: det som faller kan träffa benen eller ryggen
		var r_z := reach + (0.7 if String(z["state"]) in ["crawl", "trip"] else 0.0)
		if zp.distance_to(Vector2(at.x, at.z)) > r_z or at.y > _floor + 2.1:
			continue
		var rig: Node3D = z["node"]
		var zi := zombies.find(z)
		_log("FELL_ON zombie/%d %s %.0f kg %.0f J" % [zi, kind, mass, e])
		if String(z["state"]) in ["dormant", "wander"]:
			_wake(z, _clear(zp, _sp))
		if e > 400.0:
			_kill(z, "body", Vector3(zp.x - at.x, 0.0, zp.y - at.z).normalized())
		elif e > 25.0 and not String(z["state"]) in ["crawl", "trip", "grab"]:
			# (1/1: stannade tvärt där den stod och föll rakt ner; nu följer kroppen med framåt i fallet)
			z["trip_v"] = float(z.get("v", 0.0)) if String(z["state"]) == "walk" else 0.0
			z["state"] = "trip"
			z["t"] = 1.8
			rig.call("set_anim", "lie", 0.0)
			_sfx("fall", zp, -2.0, 0.1)
			_sfx("groan", zp, 0.0, 0.5)
		elif rig.has_method("stagger"):
			rig.call("stagger")
			z["slow_t"] = 0.8


## Värden (skjutbanans skanning) såg ett nytt hål inne i det här målets ruta: går strålen nära dess kropp räknas det
## som en träff i den (hålet syns svagt och rutan är större än kroppen). "" = vanlig stråle.
func set_near_target(id: String) -> void:
	_near = id


func intercept(o: Vector3, d: Vector3, age_s: float = 0.0) -> Dictionary:
	if _state != "play":
		return {}
	if not _intro.is_empty():
		return _heli_shot(o, d)
	if not _block.is_empty() and _block.has("ray_r"):
		# vägspärr utan egen modell (hänglåset, gallret): skottet räknas om det går nära punkten
		var ba := _v2(_block["at"])
		var bp := Vector3(ba.x, _floor + float(_block.get("y", 1.0)), ba.y)
		var tb := (bp - o).dot(d)
		if tb > 0.0 and (o + d * tb).distance_to(bp) < float(_block["ray_r"]) and not _block_shots.has(-shots):
			_block_shots[-shots] = true
			_block_ray_shot = shots
			_block_hits += 1
			_block["_near"] = int(_block.get("_near", 0)) + 1
			_log("BLOCK hit %d/%d (skottet nära)" % [_block_hits, int(_block.get("hits", 1))])
	var best_t := INF
	var best_z: Dictionary = {}
	var best_zone := ""
	for z: Dictionary in zombies:
		if not _alive(z) or not (z["node"] as Node3D).visible:
			continue
		# en liggande/krypande kropp är tunn sedd snett uppifrån: kapslarna lite tjockare (LOW_PAD_M)
		var pad := LOW_PAD_M if _is_low(z) else 0.0
		for seg: Array in _segs_at(z, age_s):
			var t := _ray_capsule(o, d, seg[0], seg[1], float(seg[2]) + pad)
			if t < best_t:
				best_t = t
				best_z = z
				best_zone = String(seg[3])
	if best_z.is_empty() and _near.begins_with("zombie/"):
		var zi := int(_near.trim_prefix("zombie/"))
		if zi >= 0 and zi < zombies.size() and _alive(zombies[zi]):
			# närmaste kroppsdel: kapseln uppblåst med NEAR_M
			for seg: Array in _segs_at(zombies[zi], age_s):
				var t := _ray_capsule(o, d, seg[0], seg[1], float(seg[2]) + NEAR_M)
				if t < best_t:
					best_t = t
					best_z = zombies[zi]
					best_zone = String(seg[3])
			if not best_z.is_empty():
				_log("NEAR %s %s" % [_near, best_zone])
	if not _co.list.is_empty():
		# träffar skottet Lena (eller Emma, mamman) före zombien? Hon reagerar, spelet går vidare
		var ct: float = _co.ray(o, d, best_t)
		if ct < INF:
			return {"kind": "companion", "position": o + d * ct, "entity": "companion"}
		if best_z.is_empty():
			_co.near_miss(o, d)
	if best_z.is_empty():
		_log("MISS ray")
		if OS.has_environment("NR_DBG_MISS"):
			for z: Dictionary in zombies:
				if _alive(z):
					var sg: Array = _segs_at(z, age_s)[0]
					var hp: Vector3 = sg[1]
					var tt := (hp - o).dot(d)
					_log("  MISSDBG zombie/%d head %s ray@%s o %s vis %s" % [zombies.find(z), str(hp), str(o + d * tt), str(o), str((z["node"] as Node3D).visible)])
		return {}
	var layers: Array = []
	var t_us := Time.get_ticks_usec()
	if brk != null and brk.has_method("trace"):
		# det som står emellan: går kulan igenom (papplåda, glas, regelvägg) eller stannar den (betong, katedern)?
		var e0 := _energy()
		var tr: Dictionary = brk.call("trace", o, d, best_t - 0.03, e0)
		layers = tr["layers"]
		if float(tr["left"]) < MIN_HIT_J:
			var stop: Dictionary = layers[-1] if not layers.is_empty() else {}
			_log("COVER %s %s at %.2f of %.2f" % [str(stop.get("kind", "?")), str(stop.get("material", "")), o.distance_to(stop.get("at", o)), best_t])
			return {} # världen tar kulan (märken, splitter, studs)
		if not layers.is_empty():
			_log("THROUGH %s, %.0f J kvar" % [", ".join(layers.map(func(l: Dictionary) -> String: return "%s/%s" % [l["kind"], l["material"]])), float(tr["left"])])
			# det kulan gick igenom går sönder (och inget bakom zombien: kulan stannar i den)
			var w: Dictionary = (main.get("_shoot_cfg") as Dictionary).duplicate() if main != null and main.get("_shoot_cfg") is Dictionary else {}
			w["penetration"] = layers.size() - 1
			brk.call("shoot", o, d, w)
	var at := o + d * best_t
	_log("TIME intercept %.1f ms" % ((Time.get_ticks_usec() - t_us) / 1000.0))
	hits += 1
	_hit(best_z, best_zone, at, d)
	_log("HIT %s %s hp %d state %s" % ["zombie/%d" % zombies.find(best_z), best_zone, int(best_z["hp"]), String(best_z["state"])])
	return {"kind": "zombie", "material": best_zone, "entity": "zombie/%d" % zombies.find(best_z), "pos": at, "zone": best_zone}


func _hit(z: Dictionary, zone: String, at: Vector3, d: Vector3) -> void:
	var rig: Node3D = z["node"]
	if String(z["state"]) in ["dormant", "wander"]:
		if _queue.has(z) or _step_has(z):
			_wake(z) # skjuten i sömnen vid sitt möte: vaknar och kommer
		elif _clear(z["pos"], _sp):
			_wake(z, true) # före sitt möte men med fri väg: vaknar och går rakt på skytten
		else:
			_alert(z) # före sitt möte, vägg emellan: reser sig och vänder sig mot skytten
	if zone == "head":
		heads += 1
		z["hp"] = 0
	else:
		z["hp"] = int(z["hp"]) - 1
		if zone == "arm" and rig.has_method("lose_arm"):
			rig.call("lose_arm", "l" if rig.to_local(at).x > 0.0 else "r")
		if zone == "leg" and String(z["state"]) != "crawl" and int(z["hp"]) > 0:
			_start_crawl(z)
		elif int(z["hp"]) > 0:
			if rig.has_method("stagger"):
				rig.call("stagger")
			# knuffas bakåt en bit (ca 0,35 m, mjukt)
			z["push"] = (z.get("push", Vector2.ZERO) as Vector2) + Vector2(d.x, d.z).normalized() * 1.05
	z["first"] = false
	_sfx("hit", Vector2(at.x, at.z), -6.0, at.y - _floor)
	_gore(z, zone, at, d)
	if int(z["hp"]) <= 0:
		_kill(z, zone, d)


## En zombie som står i världen (flocken på skolgården, inte spelets egna): blod, ett sår och ett ryck som vid en
## riktig träff; huvudet eller andra träffen fäller den (1/1: kulan stannade förut i den utan att något hände, och
## innan dess blev det träflisor och träljud). En fallen slutar vara ett mål (träffytan är den stående vilopositionen).
func _struck_figure(info: Dictionary) -> void:
	var at: Vector3 = info.get("at", Vector3.ZERO)
	var d: Vector3 = (info.get("dir", Vector3.FORWARD) as Vector3).normalized()
	var rig := _figure_node(String(info.get("entity", "")), at, d)
	if rig == null:
		return
	var n := int(rig.get_meta("nr_hits", 0)) + 1
	rig.set_meta("nr_hits", n)
	var head := at.y - rig.global_position.y > 1.42
	_blood_puff(at - d * 0.02, -d, 16 if head else 10, 1.6)
	_wound(rig, at, d, 0.055 if head else 0.075)
	_sfx("hit", Vector2(at.x, at.z), -6.0, at.y - _floor)
	if head or n >= 2:
		_blood_puff(at + d * 0.18, d, 24, 3.0)
		_splat_behind(at + d * 0.2, d, 0.45)
		if rig.has_method("die"):
			if brk.has_method("_colliders_near"):
				brk.call("_colliders_near", rig.global_position, 2.5)
			rig.call("die", rig.global_transform.basis.z.dot(d) < 0.0, head, Vector3(d.x, 0.0, d.z).normalized() * (2.6 if head else 1.8))
			_sfx("death", Vector2(rig.global_position.x, rig.global_position.z), -10.0 if head else -3.0, 1.5)
		for mi: Node in rig.find_children("*", "MeshInstance3D", true, false):
			mi.set_meta("ws_no_pick", true)
		_log("FIGURE_DOWN %s" % String(info.get("entity", "")))
	else:
		rig.call("stagger")


## Figuren med entitetens id: först det strålen träffar vid kulan (billigt), annars en sökning i världen (codex 1/1:
## strålen kunde ta ett föremål kulan redan passerat, eller en annan figur bredvid).
func _figure_node(id: String, at: Vector3, d: Vector3) -> Node3D:
	var h: Dictionary = brk.call("pick", at - d * 0.15, d, 0.3)
	var node: Node = h.get("mi") as Node if not h.is_empty() else null
	while node != null and not node.has_meta("entity"):
		node = node.get_parent()
	if node == null or not (node.get_meta("entity") is Dictionary) or String((node.get_meta("entity") as Dictionary).get("id", "")) != id:
		node = null
		var wr: Node = main.get("world_root") if main != null else null
		if wr != null:
			for c: Node in wr.find_children("*", "Node3D", true, false):
				if c.has_meta("entity") and c.get_meta("entity") is Dictionary and String((c.get_meta("entity") as Dictionary).get("id", "")) == id:
					node = c
					break
	if node == null:
		return null
	if node.has_method("stagger"):
		return node as Node3D
	for c: Node in node.find_children("*", "Node3D", true, false):
		if c.has_method("stagger"):
			return c as Node3D
	return null


## Blod där kulan tog (31/12: träffarna syntes inte, zombiefilm): en mörk puff ut ur ingångshålet mot skytten, ett
## sår som sitter kvar på kroppen (följer leden närmast träffen), och vid huvudskott eller dödande skott går kulan
## ut på andra sidan: en puff bakåt och ett stänk på väggen eller golvet bakom.
func _gore(z: Dictionary, zone: String, at: Vector3, d: Vector3) -> void:
	var rig: Node3D = z["node"]
	var dn := d.normalized()
	_blood_puff(at - dn * 0.02, -dn, 16 if zone == "head" else 10, 1.6)
	_wound(rig, at, dn, 0.055 if zone == "head" else 0.075)
	if zone == "head" or int(z["hp"]) <= 0:
		_blood_puff(at + dn * 0.18, dn, 30 if zone == "head" else 18, 3.2)
		_splat_behind(at + dn * 0.2, dn, 0.55 if zone == "head" else 0.38)


func _blood_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.26, 0.015, 0.015)
	m.roughness = 0.35
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	return m


func _blood_puff(at: Vector3, dir: Vector3, n: int, v: float) -> void:
	# dimman: några mjuka klickar som sprids, växer och bleknar (syns på 10 m), sedan dropparna
	var side := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.9 else Vector3.RIGHT
	for i: int in maxi(3, n / 5):
		var k := float(i) * 2.39996 + float(shots)
		var mi := MeshInstance3D.new()
		var q0 := QuadMesh.new()
		q0.size = Vector2(0.18, 0.18)
		mi.mesh = q0
		var mm := StandardMaterial3D.new()
		mm.albedo_texture = _blood_tex(3)
		mm.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mm.billboard_keep_scale = true # (annars växer den inte)
		mm.roughness = 0.6
		mi.material_override = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(mi)
		var off := (dir * (0.6 + 0.4 * sin(k * 1.3)) + side * sin(k) * 0.5 + Vector3.UP * cos(k) * 0.4) * v * 0.09
		mi.global_position = at
		mi.scale = Vector3.ONE * 0.6
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "global_position", at + off, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(mi, "scale", Vector3.ONE * (1.9 + 0.5 * cos(k * 0.7)), 0.45)
		tw.tween_property(mm, "albedo_color:a", 0.0, 0.45).set_delay(0.08)
		tw.chain().tween_callback(mi.queue_free)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = n
	p.lifetime = 0.6
	p.explosiveness = 0.95
	p.direction = dir
	p.spread = 28.0
	p.initial_velocity_min = v * 0.4
	p.initial_velocity_max = v
	p.gravity = Vector3(0, -9.8, 0)
	p.damping_min = 1.5
	p.damping_max = 3.0
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.025)
	p.mesh = q
	p.material_override = _blood_mat()
	p.scale_amount_min = 0.5
	p.scale_amount_max = 2.2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.4).timeout.connect(p.queue_free)


## Basis vars y är y (en decal projicerar längs sin -y), vriden ang runt y. Med ang 0 pekar bildens överkant (lokala
## -z) uppåt, så att det som rinner i bilden rinner nedåt på en vägg eller kropp.
func _decal_basis(y: Vector3, ang: float) -> Basis:
	var yy := y.normalized()
	var x := Vector3.UP.cross(yy).normalized() if absf(yy.y) < 0.9 else Vector3.RIGHT
	var zz := x.cross(yy)
	return Basis(yy, ang) * Basis(x, yy, zz)


## Såret: en decal som bara målar zombiekroppar (riggens lager), under leden närmast träffen.
func _wound(rig: Node3D, at: Vector3, d: Vector3, size: float) -> void:
	var jd: Dictionary = rig.get("j") if rig.get("j") is Dictionary else {}
	var best: Node3D = rig
	var bd := INF
	for n: String in jd:
		var nd := jd[n] as Node3D
		var dd := nd.global_position.distance_squared_to(at)
		if dd < bd:
			bd = dd
			best = nd
	var dc := Decal.new()
	dc.texture_albedo = _blood_tex(1 + shots % 2)
	dc.texture_orm = _wet_orm()
	dc.size = Vector3(size, 0.22, size)
	dc.cull_mask = int(rig.get("BODY_LAYER")) if rig.get("BODY_LAYER") != null else 1 << 3
	dc.albedo_mix = 1.0
	dc.normal_fade = 0.2
	dc.upper_fade = 0.0
	dc.lower_fade = 0.0
	best.add_child(dc)
	dc.global_transform = Transform3D(_decal_basis(-d, sin(float(shots)) * 0.3), at)


## Stänket bakom: på det kulan och blodet når först (vägg, golv, möbel) inom 2,5 m.
func _splat_behind(at: Vector3, d: Vector3, size: float) -> void:
	if brk == null or not brk.has_method("pick"):
		return
	var h: Dictionary = brk.call("pick", at, d, 2.5)
	if h.is_empty() or not h.has("pos"):
		_log("SPLAT inget inom 2,5 m")
		return
	var root: Node = main.get("world_root") if main != null else null
	if root == null:
		return
	var nrm: Vector3 = h.get("normal", -d)
	var dc := Decal.new()
	dc.texture_albedo = _blood_tex(0)
	dc.texture_orm = _wet_orm()
	var dist := at.distance_to(h["pos"] as Vector3)
	var s := size * (0.8 + dist * 0.25)
	dc.size = Vector3(s, 0.3, s)
	dc.cull_mask = 1
	dc.albedo_mix = 1.0
	dc.normal_fade = 0.3
	dc.upper_fade = 0.0
	dc.lower_fade = 0.0
	root.add_child(dc)
	dc.global_transform = Transform3D(_decal_basis(nrm, float(shots) * 2.39996), (h["pos"] as Vector3) + nrm * 0.05)
	_splats.append(dc)
	_log("SPLAT %.2f m %.2f" % [dist, s])
	while _splats.size() > 40:
		var o: Variant = _splats.pop_front()
		if is_instance_valid(o):
			(o as Node).queue_free()


## Blodet som dekor (5 = ett handavtryck, 6 = ett släpspår, en bit som går att lägga i följd, 7 = en hand som dragits
## nedför väggen): fläckigt, inte jämnt blod.
static func _blood_decor_tex(v: int, img: Image) -> void:
	var sz := img.get_width()
	var szh := img.get_height()
	var fingers := [[0.36, 0.43, 0.33, 0.17, 0.042], [0.45, 0.42, 0.44, 0.11, 0.045], [0.55, 0.42, 0.57, 0.13, 0.044],
		[0.64, 0.45, 0.68, 0.22, 0.04], [0.33, 0.62, 0.2, 0.47, 0.05]]
	for y: int in szh:
		for x: int in sz:
			var u := (float(x) + 0.5) / float(sz)
			var w := (float(y) + 0.5) / float(szh)
			var a := 0.0
			var col := Color(0.24, 0.025, 0.02)
			var mot := 0.55 + 0.45 * (0.5 + 0.5 * sin(u * 41.0 + sin(w * 23.0) * 2.0) * sin(w * 37.0 + u * 9.0))
			match v:
				5:
					a = clampf((1.0 - Vector2((u - 0.5) / 0.17, (w - 0.6) / 0.19).length()) * 6.0, 0.0, 1.0)
					for f: Array in fingers:
						var fa := Vector2(float(f[0]), float(f[1]))
						var fb := Vector2(float(f[2]), float(f[3]))
						var t := clampf((Vector2(u, w) - fa).dot(fb - fa) / (fb - fa).length_squared(), 0.0, 1.0)
						a = maxf(a, clampf((1.0 - Vector2(u, w).distance_to(fa.lerp(fb, t)) / float(f[4])) * 5.0, 0.0, 1.0))
					if absf(u - 0.52) < 0.013 and w > 0.75: # en droppe har runnit ned
						a = maxf(a, clampf((0.97 - w) * 8.0, 0.0, 1.0))
					a *= mot * 0.92
				6:
					# kladdigt: tät mörk mitt med strimmor längs släpet, ojämna kanter, tunnare och rödare ut mot dem
					var l := 0.2 + 0.06 * sin(w * TAU * 2.0 + 1.0) + 0.03 * sin(w * TAU * 5.0 + 0.3) + 0.015 * sin(w * TAU * 11.0)
					var r := 0.8 + 0.06 * sin(w * TAU * 3.0 + 2.0) + 0.03 * sin(w * TAU * 7.0 + 1.1) + 0.015 * sin(w * TAU * 13.0)
					var e := minf(u - l, r - u)
					var streak := (0.5 + 0.5 * sin(u * 53.0 + sin(w * TAU * 2.0) * 2.0 + sin(w * TAU * 5.0) * 0.6)) * (0.6 + 0.4 * sin(u * 17.0 + 1.3))
					a = clampf(e * 10.0, 0.0, 1.0) * (0.7 + 0.25 * streak) * (0.82 + 0.18 * sin(w * TAU + u * 3.0))
					col = Color(0.34, 0.045, 0.03).lerp(Color(0.19, 0.016, 0.012), clampf(e * 6.0, 0.0, 1.0))
				7:
					a = clampf((1.0 - Vector2((u - 0.5) / 0.17, (w - 0.15) / 0.09).length()) * 5.0, 0.0, 1.0) * mot
					for i: int in 4:
						if w > 0.1:
							var cx := float([0.37, 0.46, 0.55, 0.63][i]) + 0.022 * sin(w * 7.0 + float(i))
							var wid := 0.034 * (1.0 - 0.5 * w)
							var fade := clampf((1.0 - w) * 1.6, 0.0, 1.0)
							a = maxf(a, clampf((1.0 - absf(u - cx) / wid) * 4.0, 0.0, 1.0) * fade * (0.6 + 0.4 * sin(w * 31.0 + float(i) * 2.0)))
					a *= 0.92
			col.a = clampf(a, 0.0, 1.0)
			img.set_pixel(x, y, col)


## Blod i banan (banans "blood"): släpspår på golvet ("trail": [[x, z], ...], "w" bredd), blodiga handavtryck på en
## vägg ("hand": [x, höjd, z], "dir": [dx, dz] mot väggen, "rot" grader) och händer som dragits nedför väggen
## ("smear", "len"). Dekor: läggs en gång när banan börjar.
func _place_blood(list: Array) -> void:
	var root: Node = main.get("world_root") if main != null else null
	if root == null or list.is_empty():
		return
	var n := 0
	for b: Dictionary in list:
		if b.has("trail"):
			var pts: Array = b["trail"]
			var w := float(b.get("w", 0.45))
			if pts.size() >= 2:
				var p0 := _v2(pts[0])
				var pd := _blood_decal(4, Vector3(w * 1.5, 0.6, w * 1.3))
				root.add_child(pd)
				pd.global_transform = Transform3D(Basis(Vector3.UP, float(n) * 2.39996), Vector3(p0.x, _floor + 0.1, p0.y))
			for i: int in pts.size() - 1:
				var a := _v2(pts[i])
				var c := _v2(pts[i + 1])
				var dv := c - a
				if dv.length() < 0.05:
					continue
				var dc := _blood_decal(6, Vector3(w, 0.6, dv.length() + w * 0.3))
				root.add_child(dc)
				var mid := (a + c) * 0.5
				dc.global_transform = Transform3D(Basis(Vector3.UP, atan2(dv.x, dv.y)), Vector3(mid.x, _floor + 0.1, mid.y))
				n += 1
		elif b.has("hand") or b.has("smear"):
			var hv: Array = b.get("hand", b.get("smear", []))
			var dr := _v2(b.get("dir", [1.0, 0.0])).normalized()
			var d3 := Vector3(dr.x, 0.0, dr.y)
			var from := Vector3(float(hv[0]), _floor + float(hv[1]), float(hv[2])) - d3 * 0.4
			var h: Dictionary = brk.call("pick", from, d3, 2.0) if brk != null and brk.has_method("pick") else {}
			if h.is_empty() or not h.has("pos"):
				_log("BLOOD ingen vägg vid %s" % str(hv))
				continue
			var nrm: Vector3 = h.get("normal", -d3)
			var smear := b.has("smear")
			var size := Vector3(0.36, 0.2, float(b.get("len", 0.9))) if smear else Vector3(0.21, 0.2, 0.21)
			var dc := _blood_decal(7 if smear else 5, size)
			root.add_child(dc)
			var cpos := (h["pos"] as Vector3) + nrm * 0.03
			if smear:
				cpos += Vector3.DOWN * (size.z * 0.5 - 0.1) # handen överst, strecken nedåt
			dc.global_transform = Transform3D(_decal_basis(nrm, deg_to_rad(float(b.get("rot", 0.0)))), cpos)
			n += 1
	_log("BLOOD %d" % n)


func _blood_decal(k: int, size: Vector3) -> Decal:
	var dc := Decal.new()
	dc.texture_albedo = _blood_tex(k)
	dc.texture_orm = _wet_orm()
	dc.size = size
	dc.cull_mask = 1
	dc.albedo_mix = 1.0
	dc.normal_fade = 0.3
	dc.upper_fade = 0.0
	dc.lower_fade = 0.0
	return dc


## Blodets bilder (målas en gång): 0 = stänk på en vägg (en klick med droppar och rännilar utåt), 1-2 = ett sår
## (mörkt hål, blod runt om som rinner nedåt).
func _blood_tex(k: int) -> Texture2D:
	if _blood_texs.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 1931
		for v: int in 8:
			var sz := 64
			var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
			if v >= 5:
				img = Image.create(sz, sz * 2 if v == 6 else sz, false, Image.FORMAT_RGBA8)
				_blood_decor_tex(v, img)
				img.generate_mipmaps()
				_blood_texs.append(ImageTexture.create_from_image(img))
				continue
			if v == 3:
				# dimman: en mjuk rund klick, ljusare röd (fint blod i luften)
				for y3: int in sz:
					for x3: int in sz:
						var rr3 := Vector2((float(x3) + 0.5) / float(sz) - 0.5, (float(y3) + 0.5) / float(sz) - 0.5).length() * 2.0
						var a3 := pow(clampf(1.0 - rr3, 0.0, 1.0), 0.9) * (0.8 + 0.2 * sin(float(x3) * 0.9) * sin(float(y3) * 1.1))
						img.set_pixel(x3, y3, Color(0.48, 0.05, 0.045, clampf(a3, 0.0, 1.0)))
				img.generate_mipmaps()
				_blood_texs.append(ImageTexture.create_from_image(img))
				continue
			if v == 4:
				# pölen: oregelbunden kant (lober), mörk och blank i mitten, tunnare och brunare i kanten
				var lb: Array = []
				for i4: int in 9:
					lb.append(rng.randf_range(0.7, 1.15))
				for y4: int in sz:
					for x4: int in sz:
						var dv := Vector2((float(x4) + 0.5) / float(sz) - 0.5, (float(y4) + 0.5) / float(sz) - 0.5) * 2.0
						var an := (atan2(dv.y, dv.x) + PI) / TAU * 9.0
						var i0 := int(an) % 9
						var lob := lerpf(float(lb[i0]), float(lb[(i0 + 1) % 9]), an - floorf(an))
						var rr4 := dv.length() / (0.9 * lob)
						var a4 := clampf((1.0 - rr4) * 7.0, 0.0, 1.0)
						var col4 := Color(0.17, 0.012, 0.01).lerp(Color(0.3, 0.045, 0.03), clampf(rr4 * rr4, 0.0, 1.0))
						col4.a = a4 * 0.95
						img.set_pixel(x4, y4, col4)
				img.generate_mipmaps()
				_blood_texs.append(ImageTexture.create_from_image(img))
				continue
			var shapes: Array = [] # [cx, cy, rx, ry, rot] i 0..1
			var lobes: Array = []
			for i: int in 7:
				lobes.append(rng.randf_range(0.75, 1.25))
			if v == 0:
				shapes.append([0.5, 0.5, 0.2, 0.2, 0.0])
				for i: int in 14:
					var a := rng.randf() * TAU
					var r := rng.randf_range(0.22, 0.44)
					var dl := rng.randf_range(0.015, 0.045)
					shapes.append([0.5 + cos(a) * r, 0.5 + sin(a) * r, dl * rng.randf_range(1.0, 2.6), dl, a])
			else:
				shapes.append([0.5, 0.5, 0.16, 0.16, 0.0])
				shapes.append([0.5, 0.66, 0.16, 0.05, PI * 0.5]) # rinner nedåt
				for i: int in 5:
					var a2 := rng.randf() * TAU
					shapes.append([0.5 + cos(a2) * 0.22, 0.5 + sin(a2) * 0.22, 0.03, 0.025, a2])
			for y: int in sz:
				for x: int in sz:
					var u := (float(x) + 0.5) / float(sz)
					var w := (float(y) + 0.5) / float(sz)
					var al := 0.0
					for si: int in shapes.size():
						var sh: Array = shapes[si]
						var dx := u - float(sh[0])
						var dy := w - float(sh[1])
						var ca := cos(float(sh[4]))
						var sa := sin(float(sh[4]))
						var lx := (dx * ca + dy * sa) / float(sh[2])
						var ly := (-dx * sa + dy * ca) / float(sh[3])
						var rr := sqrt(lx * lx + ly * ly)
						if si == 0:
							var ang := atan2(dy, dx)
							rr /= lerpf(float(lobes[int((ang + PI) / TAU * 7.0) % 7]), 1.0, 0.3)
						al = maxf(al, clampf((1.0 - rr) * 6.0, 0.0, 1.0))
					var cd := Vector2(u - 0.5, w - 0.5).length()
					var dark := clampf(1.0 - cd * 3.0, 0.0, 1.0)
					var col := Color(0.3, 0.025, 0.02).lerp(Color(0.12, 0.01, 0.01), dark if v > 0 else dark * 0.5)
					col.a = al * (0.95 if v > 0 else 0.9)
					img.set_pixel(x, y, col)
			img.generate_mipmaps()
			_blood_texs.append(ImageTexture.create_from_image(img))
	return _blood_texs[k % _blood_texs.size()]


## Benskottet fäller zombien (slow: den kryper långsammare än den gick); en krypare från början kryper i sin fart.
func _start_crawl(z: Dictionary, slow: bool = true) -> void:
	z["state"] = "crawl"
	if slow:
		z["speed"] = float(z["speed"]) * 0.3
	(z["node"] as Node).call("set_anim", "crawl", 0.6)
	_crawl_light(z["node"] as Node3D)


## En krypare ligger lågt: dess ljus (ficklampan som fångar den) flyttas ner och in över kroppen och lyser lite
## starkare, annars syns den knappt mellan borden (matsalen, 31/12: "svår att se och träffa").
func _crawl_light(rig: Node3D) -> void:
	var l := rig.get_node_or_null("ZombieLight") as OmniLight3D
	if l == null or l.has_meta("crawl"):
		return
	l.set_meta("crawl", true)
	l.position = Vector3(0, 0.6, 0.75)
	l.light_energy *= 1.6
	l.omni_range = 1.8


func _kill(z: Dictionary, zone: String, d: Vector3) -> void:
	# skjuten innan den vaknat/syntes: "vad är det där?" och "skjut!" kommer för sent, bara reaktionen efteråt
	_cue_done["first_seen"] = true
	_cue_done["first_charge"] = true
	_cue("first_kill")
	var rig: Node3D = z["node"]
	rig.remove_from_group("sliding_door_activators")
	var was_crawl := String(z["state"]) in ["crawl", "trip"]
	z["state"] = "down"
	z["down_at"] = _clock
	killed += 1
	# andrum: kameran står kvar en stund efter varje död (skytten laddar om, ser den falla)
	_hold = maxf(_hold, float(data.get("reload_s", 2.5)))
	z["push"] = Vector2.ZERO
	rig.set("look_target", null)
	# dödsvrålet (ett huvudskott tystar den nästan: bara ett kort rossel, lågt), och dunsen när den slår i golvet
	_sfx("death", z["pos"], -10.0 if zone == "head" else -1.0, 1.5)
	var tw := rig.create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(func() -> void: _sfx("fall", z["pos"], -4.0, 0.1))
	# faller på rygg när skottet kom framifrån, på magen om det kom bakifrån; en krypare dör där den ligger (på magen)
	var back := not was_crawl and rig.global_transform.basis.z.dot(d) < 0.0
	if rig.has_method("die"):
		# ragdoll: skottets knuff och den fart den hade (rusade den faller den framåt); möblerna runt omkring får
		# sina krockformer (de byggs annars först när något träffar dem)
		# (1/1: farten den hade tar riggen med själv nu, den verkliga; förut lades spelets fart x 0,6 till här)
		var push := Vector3(d.x, 0.0, d.z).normalized() * (2.6 if zone == "head" else 1.8)
		if brk != null and brk.has_method("_colliders_near"):
			brk.call("_colliders_near", rig.global_position, 2.5)
		rig.call("die", back, zone == "head" or was_crawl, push)
	else:
		rig.call("set_anim", "lie", 0.0)
	var lt := rig.get_node_or_null("ZombieLight") as OmniLight3D
	if lt != null:
		rig.create_tween().tween_property(lt, "light_energy", lt.light_energy * 0.35, 1.5)
	# när kroppen ligger still: blodet breder ut sig under bålen
	# (spelets timer: riggen slutar processa när den ligger still, och dess tweens med den)
	# (svag referens: byts banan innan timern går är riggen borta)
	var wr: WeakRef = weakref(rig)
	get_tree().create_timer(1.6).timeout.connect(func() -> void: _pool(wr.get_ref() as Node3D, 0.95 if zone == "head" else 0.8, 9.0))


## Blankt (låg ytråhet): blod som ficklampan glänser i, så att det syns i mörkret.
static var _orm_tex: Texture2D = null
func _wet_orm() -> Texture2D:
	if _orm_tex == null:
		var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		im.fill(Color(1.0, 0.1, 0.0, 1.0))
		_orm_tex = ImageTexture.create_from_image(im)
	return _orm_tex


## En blodpöl under en död kropp (bålen där den ligger nu) som sakta breder ut sig på golvet.
func _pool(rig: Node3D, size: float, grow_s: float) -> void:
	if rig == null or not is_instance_valid(rig) or _root == null:
		return
	var jd: Dictionary = rig.get("j") if rig.get("j") is Dictionary else {}
	var c := rig.global_position
	if jd.has("chest"):
		c = (jd["chest"] as Node3D).global_position
	var dc := Decal.new()
	dc.texture_albedo = _blood_tex(4)
	dc.texture_orm = _wet_orm()
	dc.size = Vector3(size * 0.25, 0.6, size * 0.25)
	dc.cull_mask = 1
	dc.albedo_mix = 1.0
	dc.normal_fade = 0.5
	dc.upper_fade = 0.0
	dc.lower_fade = 0.0
	_root.add_child(dc)
	dc.global_transform = Transform3D(Basis(Vector3.UP, float(_root.get_child_count()) * 2.39996), Vector3(c.x, _floor + 0.1, c.z))
	var tw := create_tween()
	tw.tween_property(dc, "size", Vector3(size, 0.6, size), grow_s).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)


# --- spelets gång ---

## Felsökning (NR_SHOOT_KIND=kind): skjuter en gång i sekunden mot närmaste synliga föremål av den sorten inom 7 m,
## som om man siktat på det, och loggar vad som hände. Bara för speltest; spelaren har ingen sådan väg.
var _dbg_t := 0.0
func _debug_shoot_kind(kind: String) -> void:
	var world_root: Node = main.get("world_root")
	if _clock - _dbg_t < 1.0 or brk == null or world_root == null:
		return
	_dbg_t = _clock
	var cam := main.get_viewport().get_camera_3d()
	var best: Node3D = null
	var bd := 7.0
	for n: Node in world_root.find_children("*", "Node3D", true, false):
		var e: Variant = n.get_meta("entity", null)
		if e is Dictionary and String((e as Dictionary).get("kind", "")) == kind and (n as Node3D).is_visible_in_tree():
			var c := (n as Node3D).global_position
			for h: Node in n.find_children("Hang", "Node3D", true, false):
				c = (h as Node3D).global_position + Vector3(0, -0.15, 0.2)
			var d := cam.global_position.distance_to(c)
			if d < bd and not cam.is_position_behind(c):
				bd = d
				best = n
	if best == null:
		return
	var aim := best.global_position
	var surf := OS.get_environment("NR_SHOOT_SURF") # en namngiven yta (fuse_box: fuses), annars hela meshens mitt
	for mi: Node in best.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		aim = m3.global_transform * m3.get_aabb().get_center()
		var am := m3.mesh as ArrayMesh
		if surf != "" and am != null:
			for si: int in am.get_surface_count():
				if am.surface_get_name(si) == surf:
					var pts: PackedVector3Array = am.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
					var bb := AABB(pts[0], Vector3.ZERO)
					for q: Vector3 in pts:
						bb = bb.expand(q)
					aim = m3.global_transform * bb.get_center()
	var o := cam.global_position
	var r: Dictionary = brk.call("shoot", o, (aim - o).normalized(), {})
	_log("DBG_SHOT %s at %.1f m -> %s" % [best.name, bd, str(r.get("kind", r.get("entity", "?")))])


func _process(delta: float) -> void:
	_keys_frame = _keys
	_keys = []
	# (headless och skjutbanan) trycket kan komma utan händelse: flanken på tangentens läge räknas också
	for kc: int in [KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		var down := Input.is_physical_key_pressed(kc as Key) or Input.is_key_pressed(kc as Key)
		if down and not _keys_held.has(kc) and not _keys_frame.has(kc):
			_keys_frame.append(kc)
		if down:
			_keys_held[kc] = true
		else:
			_keys_held.erase(kc)
	if main == null:
		return
	_clock += delta
	_end_step()
	_duck_step(delta)
	if OS.has_environment("NR_SHOOT_KIND") and _state == "play":
		_debug_shoot_kind(OS.get_environment("NR_SHOOT_KIND"))
	match _state:
		"load":
			if brk != null and brk.has_method("is_ready") and not bool(brk.call("is_ready")):
				return
			if _brief_pending:
				_brief_start()
				return
			_begin()
		"rewind":
			_rewind_step(delta)
		"brief":
			var was := _brief_t
			_brief_t += delta
			_patch_icon.modulate.a = 0.55 + 0.3 * sin(_brief_t * 2.6)
			_patch_icon.queue_redraw()
			if was < _brief_said + 0.6 and _brief_t >= _brief_said + 0.6:
				# Lena har sagt sitt (texten borta): lapp-ikonen och handen. (1/1 kväll: ingen helvit duk längre,
				# "[WS] PATCH light" skickas inte; bara VHS-skanningen när man faktiskt skjuter)
				if bool(data.get("patch_light", false)):
					print("[WS] PATCH light")
				_patch_icon.visible = true
				_brief_hint.visible = true
			# Enter (värden skickar KEY ENTER, även när Kinect ser en hand upp); inte de första sekunderna
			# utan tangentbord och Kinect (bara geväret) fastnar man annars här: efter 3 min går det vidare av sig självt
			var timeout := _brief_t > _brief_said + float(data.get("brief_timeout_s", 180.0))
			if timeout or _brief_t > 2.0 and (Input.is_action_just_pressed("ui_accept") or Input.is_physical_key_pressed(KEY_ENTER)):
				_brief_pending = false
				_pause_icon.visible = false
				_patch_icon.visible = false
				_brief_hint.visible = false
				for c: Node in _feed.get_children():
					if c.has_meta("center"):
						c.queue_free()
				print("[WS] RESUME board")
				_log("BRIEF_END efter %.1f s" % _brief_t)
				_begin()
		"reload":
			# magasinet tomt: allt står still tills skytten bytt (Enter eller handen upp)
			_brief_t += delta
			if _brief_t > 1.5 and (_key_hit([KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]) or Input.is_physical_key_pressed(KEY_ENTER)):
				_reload_end()
		"play":
			if _reload_at > 0.0 and _clock >= _reload_at and not _frozen_now():
				_reload_start()
				return
			_zlight_step()
			_snap_step(delta)
			_lean_step(delta)
			_blackout_step(delta)
			_life_step(delta)
			_dust_follow()
			_run_steps(delta)
			_kick_step(delta)
			_imp_q_step()
			var near := INF
			var cam := get_viewport().get_camera_3d()
			var zlog := OS.has_environment("NR_ZLOG") # (felsökning: varje zombies läge och pose varje bildruta)
			for z: Dictionary in zombies:
				_zstep(z, delta)
				_remember(z)
				if zlog and _alive(z) and cam != null and String(z["state"]) in ACTIVE:
					var zr: Node3D = z["node"]
					var zj: Dictionary = zr.get("j")
					var hp3: Vector3 = (zj["head"] as Node3D).global_position if zj.has("head") else Vector3.ZERO
					var cp3: Vector3 = (zj["chest"] as Node3D).global_position if zj.has("chest") else Vector3.ZERO
					if cam.global_position.distance_to(zr.global_position) < 16.0:
						_log("ZL %d %.4f %.3f %.3f %.3f %s %s %.2f %.3f %.3f %.3f %.3f %.3f %.3f" % [zombies.find(z), delta,
							zr.global_position.x, zr.global_position.z, zr.rotation.y, String(z["state"]), String(zr.get("zanim")),
							float(zr.get("speed")), hp3.x, hp3.y, hp3.z, cp3.x, cp3.y, cp3.z])
				if _alive(z):
					_zsounds(z, delta)
					_zlook(z, cam)
					_dark_step(z)
					if String(z["state"]) in ["walk", "crawl", "grab"]:
						near = minf(near, (z["pos"] as Vector2).distance_to(_sp))
			if _cue_done.has("first_seen") and (near < 5.5 or _eyes_t > 3.0):
				_cue("first_charge")
			_co.process(delta)
			_lvl_heli_step(delta)
			_cue_step()
			for i: int in range(_later.size() - 1, -1, -1):
				var lt: Array = _later[i]
				if _clock >= float(lt[0]):
					_sfx(String(lt[1]), lt[2], float(lt[3]), float(lt[4]))
					_later.remove_at(i)
			_heart_t -= delta
			if near < 3.5 and _heart_t <= 0.0:
				_sfx("heart", "near", -8.0)
				_heart_t = lerpf(0.55, 0.9, clampf((near - 1.0) / 2.5, 0.0, 1.0))
			_place_camera(delta)
	_shake = move_toward(_shake, 0.0, delta * 2.5)


## Paus mellan banorna: svart bild, Lenas briefing (banans "brief": {voice, text}), tavlan kan lappas. Värden får
## "[WS] PAUSE board" (skott räknas inte; när spelet går vidare: "[WS] RESUME board" = tavlan kan ha ändrats).
func _frozen_now() -> bool:
	var rs: Node = main.get_node_or_null("RemoteShots") if main != null else null
	return rs != null and bool(rs.get("_scan_on"))


func _reload_start() -> void:
	_reload_at = -1.0
	_state = "reload"
	_brief_t = 0.0
	print("[WS] PAUSE board") # värden: handen upp = Enter, skanningen slutar
	_log("RELOAD efter %d skott" % _ammo_used)
	_pause_icon.visible = true
	if _mag_hint == null:
		_mag_hint = _label(24)
		_mag_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_mag_hint.anchor_left = 0.0
		_mag_hint.anchor_right = 1.0
		_mag_hint.anchor_top = 1.0
		_mag_hint.anchor_bottom = 1.0
		_mag_hint.offset_top = -80.0
		_mag_hint.offset_bottom = -40.0
		_mag_hint.modulate = Color(1, 1, 1, 0.8)
		add_child(_mag_hint)
	var left_mags := 0
	var acc := 0
	for m: Variant in _base.get("magazines", []):
		acc += int(m)
		if acc > _ammo_used:
			left_mags += 1
	_mag_hint.text = ("Byt magasin" if left_mags > 0 else "Byt vapen") + " – Enter eller räck upp handen"
	_mag_hint.visible = true
	for z: Dictionary in zombies:
		var nd: Node = z.get("node")
		if nd != null and is_instance_valid(nd):
			nd.process_mode = Node.PROCESS_MODE_DISABLED
	if _co != null:
		for c: Dictionary in _co.list:
			var cn: Node = c.get("node")
			if cn != null and is_instance_valid(cn):
				cn.process_mode = Node.PROCESS_MODE_DISABLED


func _reload_end() -> void:
	_state = "play"
	_pause_icon.visible = false
	if _mag_hint != null:
		_mag_hint.visible = false
	print("[WS] RESUME board")
	_log("RELOAD_END")
	for z: Dictionary in zombies:
		var nd: Node = z.get("node")
		if nd != null and is_instance_valid(nd):
			nd.process_mode = Node.PROCESS_MODE_INHERIT
	if _co != null:
		for c: Dictionary in _co.list:
			var cn: Node = c.get("node")
			if cn != null and is_instance_valid(cn):
				cn.process_mode = Node.PROCESS_MODE_INHERIT


func _brief_start() -> void:
	_state = "brief"
	_brief_t = 0.0
	if _black != null:
		_black.color.a = 1.0
	print("[WS] PAUSE board")
	_log("BRIEF bana %d" % [_level + 1])
	_pause_icon.visible = true
	_brief_said = 0.0
	var b: Dictionary = data.get("brief", {})
	if b.has("text"):
		var said := _say(String(b.get("voice", "")))
		_brief_said = maxf(said, 3.0)
		_pop_center(String(b["text"]), "", 0.0, 26) # 31/12: texten ska stå kvar i pausen (tas bort vid BRIEF_END)


func _begin() -> void:
	if OS.has_environment("NR_DBG_FIND"):
		var tm := Timer.new(); tm.wait_time = float(OS.get_environment("NR_DBG_EVERY")) if OS.has_environment("NR_DBG_EVERY") else 10.0; add_child(tm); tm.start()
		tm.timeout.connect(func() -> void:
			var cpos := get_viewport().get_camera_3d().global_position
			_log("CAMPOS %s fwd %s" % [cpos, -get_viewport().get_camera_3d().global_transform.basis.z])
			if OS.has_environment("NR_DBG_SHOT") and Vector2(cpos.x, cpos.z).distance_to(_v2(str_to_var("[" + OS.get_environment("NR_DBG_NEAR") + "]"))) < 2.5:
				get_viewport().get_texture().get_image().save_png(OS.get_environment("NR_DBG_SHOT") + "/shot_%d.png" % int(_clock))
			var root: Node = main.get("world_root")
			for nd: Node in root.find_children("*" + OS.get_environment("NR_DBG_FIND") + "*", "", true, false):
				if nd is Node3D:
					_log("FIND %s %s vis %s" % [nd.get_path(), (nd as Node3D).global_position, (nd as Node3D).is_visible_in_tree()])
					for mi: Node in nd.get_parent().find_children("*", "", true, false):
						if mi is GeometryInstance3D:
							var gi := mi as GeometryInstance3D
							_log("  MI %s vis %s layers %d vr %.1f-%.1f aabb %s" % [gi.name, gi.is_visible_in_tree(), gi.layers, gi.visibility_range_begin, gi.visibility_range_end, gi.get_aabb()])
						else:
							_log("  N %s %s" % [mi.name, mi.get_class()]))
	if main.has_method("set_view"):
		main.call("set_view", 0)
	var v: Array = data.get("start", [])
	var first := _first_point()
	_sp = first[0]
	_dir = first[1]
	if v.size() >= 2:
		_sp = Vector2(float(v[0]), float(v[1]))
	_floor = float(main.call("_floor_at", _sp.x, _sp.y)) if main.has_method("_floor_at") else 0.0
	if data.has("start_y"):
		_floor = _ground_y(_sp, float(data["start_y"])) # banan börjar på en övervåning
	_clear_zombies()
	if _black != null:
		_black.color.a = 0.0
	_pitch = 0.0
	_down = 0.0
	_eyes_t = 0.0
	_gate = 1.0
	_cue_done = {}
	if main != null and "ambient_k" in main:
		main.set("ambient_k", 1.0)
	_flags = {}
	if not _view.is_empty():
		var tn0: Variant = main.get("torch")
		if tn0 is Node3D:
			(tn0 as Node3D).visible = true # (outrot släckte ficklampan)
	_view = {}
	_lvl_heli = {}
	_block_pre = []
	_block = {} # (codex) en spärr från förra omgången
	_block_ray_shot = -1
	_ev_done = {}
	_cue_q = []
	_bo_t = 0.0
	_bo_next = 0.0
	_snaps = []
	_rw = {}
	if _rw_fx != null:
		_rw_fx.visible = false
		_rw_icon.visible = false
	_bo_lights = []
	_bo_rng.seed = 7919 + _level
	_dust_setup()
	_life_reset()
	_blood_tex(0) # (målas en gång, när banan börjar: inte vid första träffen)
	_splats = []
	_seen_ago = 9.0
	_tw = 0.0
	_spd = 0.0
	_wv = 0.0
	_peek_v = 0.0
	_hold = 0.0
	_later = []
	_topple_hits = {}
	_root = Node3D.new()
	_root.name = "Zombier"
	main.add_child(_root)
	_kind = load("res://content/kinds/%s/kind.gd" % String(data.get("kind", "zombie"))).new()
	if _audio() != null:
		var ids: Array = []
		for r: String in SND:
			ids.append(_snd(r))
		_audio().call("require", ids)
	_place_all()
	_co.begin_level()
	if brk != null and brk.has_method("warm_picks"):
		# träffdata för allt nu, medan bilden är svart: första strålen mot en figurs kropp tog annars 30 ms mitt i
		# spelet (synlighetskontrollen i regions, ett hack när en ny modell syntes)
		var t_w := Time.get_ticks_usec()
		var nw := int(brk.call("warm_picks"))
		_log("WARM %d mesher %.0f ms" % [nw, (Time.get_ticks_usec() - t_w) / 1000.0])
	# skolgården (introts "grounds"): står hela banan, också när man börjar om vid entrén utan intro
	for st0: Variant in _steps:
		var ig: Dictionary = (st0 as Dictionary).get("intro", {})
		if ig.has("grounds"):
			_root.add_child(_grounds_build(ig["grounds"] as Dictionary))
	_si = 0
	_step_t = 0.0
	_go_i = 0
	_state = "play"
	var ua := OS.get_cmdline_user_args()
	var fi := ua.find("--nr-from")
	if fi >= 0 and fi + 1 < ua.size() and not has_meta("nr_from_done"):
		set_meta("nr_from_done", true) # bara första banan (nästa bana börjar från början)
		_skip_to(int(ua[fi + 1]))
	if _black != null:
		_black.color.a = 1.0 if _intro_next() else 0.0
	_place_camera(0.0)


## Felsökning (--nr-from N): hoppar fram till steg N som om stegen före hade gått (vägval: förvalet).
func _skip_to(n: int) -> void:
	while _si < mini(n, _steps.size()):
		var s: Dictionary = _steps[_si]
		if s.has("go") and not (s["go"] as Array).is_empty():
			var pts: Array = s["go"]
			var last := _v2(pts[pts.size() - 1])
			var prev := _v2(pts[pts.size() - 2]) if pts.size() > 1 else _sp
			if last.distance_to(prev) > 0.01:
				_dir = (last - prev).normalized()
			_sp = last
			if s.has("look"):
				_dir = (_v2(s["look"]) - _sp).normalized()
		elif s.has("turn"):
			_dir = (_v2(s["turn"]) - _sp).normalized()
		elif s.has("choose"):
			var c: Dictionary = s["choose"]
			var pick: Dictionary = c.get(String(c.get("default", "right")), {})
			var br: Array = (data.get("branches", {}) as Dictionary).get(String(pick.get("branch", "")), [])
			_steps.remove_at(_si)
			for k: int in br.size():
				_steps.insert(_si + k, (br[k] as Dictionary).duplicate(true))
			continue
		_si += 1
	_log("FROM %d" % _si)


func _first_point() -> Array:
	for s: Dictionary in _steps:
		if s.has("go") and (s["go"] as Array).size() >= 2:
			var a: Array = s["go"][0]
			var b: Array = s["go"][1]
			var pa := Vector2(float(a[0]), float(a[1]))
			return [pa, (Vector2(float(b[0]), float(b[1])) - pa).normalized()]
	return [Vector2.ZERO, Vector2(0, -1)]


func _run_steps(delta: float) -> void:
	if _si >= _steps.size():
		_finish(true, {})
		return
	var s: Dictionary = _steps[_si]
	# en zombie anfaller (utanför sitt möte, t.ex. väckt av ett skott): man stannar och vänder sig mot den
	var th := _threat()
	if not th.is_empty():
		# kommer den inte närmare på 5 s (fast bakom en vägg eller en möbel) går man vidare: rutten får aldrig stå still
		var dth := (th["pos"] as Vector2).distance_to(_sp)
		if dth < float(th.get("threat_best", 1e9)) - 0.3:
			th["threat_best"] = dth
			th["threat_t"] = 0.0
		th["threat_t"] = float(th.get("threat_t", 0.0)) + delta
		if float(th["threat_t"]) > 5.0:
			th["chase"] = false
			_log("THREAT_GIVEUP zombie/%d" % zombies.find(th))
			th = {}
	# en vaken zombie i bild: man står still och blicken vrids inte (den man siktar på får inte glida ur bild,
	# och den ska kunna komma in från sidan). Står den kvar i bild utan att komma (fast) i 6 s går rutten vidare.
	# Hysteres: en zombie som glider ut i bildkanten en stund (den går, man kikar) räknas som kvar i 1,2 s; annars
	# blev det stopp-gå-stopp och blicken ryckte (30/12).
	_seen_ago = 0.0 if _enemy_in_view() else _seen_ago + delta
	if _seen_ago == 0.0:
		_cue("first_seen")
	var eyes := _seen_ago < 1.2
	_eyes_t = _eyes_t + delta if eyes else 0.0
	var moving := s.has("go") or s.has("turn")
	var stop := moving and eyes and _eyes_t < 6.0
	if not th.is_empty() and not eyes and (moving or s.has("wait") or (s.has("encounter") and (String(th.get("victim", "player")) != "player" \
			or bool(th.get("enc", false)) or (th["pos"] as Vector2).distance_to(_sp) < 6.0))):
		# anfaller den utanför bild (bakifrån): man vänder sig bara tills den syns i bildkanten, inte mot den;
		# vridningen tar fart och bromsar in mjukt
		var tp: Vector2 = th["pos"]
		var want := atan2(tp.x - _sp.x, tp.y - _sp.y)
		var diff := wrapf(want - atan2(_dir.x, _dir.y), -PI, PI)
		_tw = move_toward(_tw, signf(diff) * minf(1.8, absf(diff) * 2.5), 4.0 * delta)
		var a := atan2(_dir.x, _dir.y) + _tw * delta
		_dir = Vector2(sin(a), cos(a))
		_gate = move_toward(_gate, 0.0, 2.5 * delta)
		return
	if absf(_tw) > 0.01:
		# bromsar vridningen (hotet syns nu i bild)
		_tw = move_toward(_tw, 0.0, 5.0 * delta)
		var a2 := atan2(_dir.x, _dir.y) + _tw * delta
		_dir = Vector2(sin(a2), cos(a2))
	if _hold > 0.0 and (moving or s.has("encounter") or s.has("choose")):
		_hold -= delta
		stop = stop or moving
		if not moving:
			return
	# rutten saktar in och tar fart (ingen tvärstopp): gång och vridning går med _gate
	_gate = move_toward(_gate, 0.0 if stop else 1.0, (3.0 if stop else 1.5) * delta)
	if moving:
		if _gate <= 0.001:
			return
		delta *= _gate
	var first := _step_t == 0.0
	_step_t += delta
	if s.has("end"):
		# före "text": slutsteget har sin replik, som _finish säger
		_finish(true, s)
	elif s.has("go"):
		_pitch = move_toward(_pitch, 0.0, 0.8 * delta)
		if _go(s, delta, first):
			_next()
	elif s.has("turn"):
		if first:
			var p: Array = s["turn"]
			_turn_from = atan2(_dir.x, _dir.y)
			_turn_to = atan2(float(p[0]) - _sp.x, float(p[1]) - _sp.y)
			_pitch_from = _pitch
		var dur := float(s.get("s", 1.2))
		var f := smoothstep(0.0, 1.0, minf(1.0, _step_t / dur))
		var a := lerp_angle(_turn_from, _turn_to, f)
		_dir = Vector2(sin(a), cos(a))
		_pitch = lerpf(_pitch_from, deg_to_rad(float(s.get("pitch", 0.0))), f)
		if _step_t >= dur:
			_next()
	elif s.has("wait"):
		if _step_t >= float(s["wait"]):
			_next()
	elif s.has("text"):
		if first:
			s["_said"] = _radio(s)
		if bool(s.get("nowait", false)):
			_next() # (radion pratar medan nästa steg går, t.ex. man går fram medan Lena pratar)
		elif _step_t >= maxf(float(s.get("hold", 0.0)), float(s.get("_said", 0.0)) + 0.3):
			_next()
	elif s.has("quiet"):
		# vänta tills radion är tyst (efter en text med "nowait")
		if (_voice == null or not _voice.playing) and _clock >= _radio_until:
			_next()
	elif s.has("cry"):
		_cry(s)
		_next()
	elif s.has("companion"):
		_co.step(s["companion"] as Dictionary)
		_next()
	elif s.has("event"):
		_do_event(s["event"] as Dictionary)
		_next()
	elif s.has("heli"):
		# helikoptern i banan (bana 6: den cirklar över taket och landar på plattan): nycklar [t, x, y, z, yaw, bank]
		# från stegets början, "land": [x, z] (strålkastaren sveper där). "wait": steget väntar tills sista nyckeln
		var hd: Dictionary = s["heli"]
		if first:
			_lvl_heli_start(hd)
		var keys: Array = hd.get("heli", [])
		if not bool(hd.get("wait", false)) or keys.is_empty() or _clock - _lvl_heli_t0 >= float((keys[-1] as Array)[0]):
			_next()
	elif s.has("ending"):
		# {"ending": {"alla": {text, voice}, "emma": ..., "mamma": ..., "ingen": ...}}: repliken efter vilka som kom fram
		if first:
			var ek: String = _co.ending_key()
			_log("ENDING %s" % ek)
			var line: Dictionary = (s["ending"] as Dictionary).get(ek, {})
			s["_len"] = _radio(line) if line.has("text") else 0.0
			s["_hold"] = float(line.get("hold", 2.0))
		if _step_t >= maxf(float(s["_len"]), float(s["_hold"])) + 0.4:
			_next()
	elif s.has("view"):
		# {"view": {"at": [x, z], "y": 0.25, "roll": 12}, "s": 9}: kameran läggs där (en zombie som ligger på taket)
		# och följer helikoptern; steget väntar "s" sekunder. Torchen släcks (den som ligger har ingen lampa)
		if first:
			_view = s["view"]
			_view_look = Vector3.INF
			var tn: Variant = main.get("torch")
			if tn is Node3D:
				(tn as Node3D).visible = false
			_co.hide_all()
			_log("VIEW")
		if _step_t >= float(s.get("s", 8.0)):
			_next()
	elif s.has("lure"):
		# horden går mot ljudet (räcket): var och en till sin "lure_to" på "s" sekunder, sedan står de och tittar ned
		_flags["lured"] = true
		for hd: Dictionary in data.get("horde", []):
			var hz: Dictionary = _by_id.get(String(hd.get("id", "")), {})
			if not hz.is_empty() and _alive(hz) and hd.has("lure_to"):
				_wander(hz, _v2(hd["lure_to"]), float(s["lure"].get("s", 3.0)) * (0.8 + 0.4 * randf()))
		_log("LURE")
		_next()
	elif s.has("block"):
		if _block_step(s["block"] as Dictionary, first):
			_next()
	elif s.has("intro"):
		if _intro_step(s["intro"] as Dictionary, delta, first):
			_next()
	elif s.has("scare"):
		if first:
			_scare(s)
		if _step_t >= float(s.get("hold", 0.0)):
			_next()
	elif s.has("encounter"):
		if first:
			_queue = []
			for zd: Dictionary in s["encounter"]:
				if _by_id.has(String(zd.get("id", ""))):
					_queue.append(_by_id[String(zd["id"])])
					(_by_id[String(zd["id"])] as Dictionary)["enc"] = true # (mötets egen: kameran vänder sig mot den)
			if bool(s.get("all", false)):
				# alla på en gång (en stormning genom fönstren), var och en med sin "delay"
				for z: Dictionary in _queue:
					if _alive(z):
						_wake(z)
				_queue = []
		if _encounter_step():
			_next()
	elif s.has("choose"):
		if _choose(s["choose"] as Dictionary, delta, first):
			_next(false)
	elif s.has("kick"):
		_kick_door_step(s)
	elif s.has("door_open"):
		_door_open_step(s, delta, first)
	elif s.has("hatch_open"):
		_hatch_open_step(s, first)
	elif s.has("hush"):
		# håll tyst: en flock utanför har inte sett en. Ett skott under tiden (eller en av dem som dör) väcker dem:
		# grenen "branch" läggs in (de bryter sig in). Annars går man vidare när tiden gått.
		var hu: Dictionary = s["hush"]
		if first:
			s["_shots"] = shots
			s["_killed"] = killed
			s["_len"] = _say_len(String(hu.get("voice", ""))) # (en gång, inte en wav-läsning per bildruta)
			if hu.has("text") or hu.has("voice"):
				_radio(hu)
		var woke := false
		if first:
			# någon i flocken redan skjuten (före steget, medan man stod vid fönstret): de vet redan. "fresh_s": bara den
			# som dog nyss räknas (en kula som gick genom ett fönster långt innan Lena varnade väcker dem inte)
			var fresh := float(hu.get("fresh_s", 1e9))
			for id: Variant in _by_id:
				for pre: Variant in hu.get("watch", []):
					var wz: Dictionary = _by_id[id]
					if String(id).begins_with(String(pre)) and not _alive(wz) and (fresh >= 1e8 or _clock - float(wz.get("down_at", -1e9)) <= fresh):
						woke = true
		if woke or shots > int(s["_shots"]) or killed > int(s["_killed"]):
			_log("HUSH broken -> %s" % String(hu.get("branch", "")))
			var br: Array = (data.get("branches", {}) as Dictionary).get(String(hu.get("branch", "")), [])
			_steps.remove_at(_si)
			var at := _si
			for st: Variant in br:
				_steps.insert(at, (st as Dictionary).duplicate(true))
				at += 1
			_next(false)
		elif _step_t >= maxf(float(hu.get("s", 8.0)), float(s.get("_len", 0.0)) + 1.0):
			_log("HUSH kept")
			_next()
	else:
		_next()


func _is_low(z: Dictionary) -> bool:
	var st := String(z["state"])
	return st in ["crawl", "trip"] or bool(z.get("crawling", false)) or (st in ["warn", "dormant"] and String(z.get("start", "")) in ["crawl", "lunge"])


## Syns en vaken zombie i bild? (mitten av kroppen inom bilden, inte skymd enligt senaste strålen)
func _enemy_in_view() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var vr := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(-20.0)
	for z: Dictionary in zombies:
		if not _alive(z) or not String(z["state"]) in ACTIVE or not (z["node"] as Node3D).visible:
			continue
		var low := String(z["state"]) in ["crawl", "trip"] or bool(z.get("crawling", false))
		var c := (z["node"] as Node3D).global_position + Vector3.UP * (0.3 if low else 1.1)
		if cam.is_position_behind(c) or not vr.has_point(cam.unproject_position(c)):
			continue
		if bool(z.get("seen", true)):
			return true
	return false


## Närmaste zombie som anfaller men inte hör till stegets möte (den som stegets möte väntar på tar mötet hand om).
func _threat() -> Dictionary:
	var best := {}
	for z: Dictionary in zombies:
		# (bana 4-6) en som går på Lena, Emma eller mamman är också ett hot: man vänder sig mot den
		var on_co := String(z.get("victim", "player")) != "player" and String(z["state"]) in ["walk", "crawl", "cgrab"]
		# (1/1) en mötets zombie som kommer bakifrån nära: annars greps man utan att kameran vände sig
		var close := String(z["state"]) in ["walk", "crawl"] and (bool(z.get("enc", false)) or (z["pos"] as Vector2).distance_to(_sp) < 6.0)
		if _alive(z) and (bool(z.get("chase", false)) or on_co or close) and String(z["state"]) in ACTIVE:
			if best.is_empty() or (z["pos"] as Vector2).distance_to(_sp) < (best["pos"] as Vector2).distance_to(_sp):
				best = z
	return best


var _view := {}               # outrot: kamerans plats (steget "view")
var _view_look := Vector3.INF
var _lvl_heli := {}
var _lvl_heli_t0 := 0.0


func _lvl_heli_start(hd: Dictionary) -> void:
	_lvl_heli = hd
	_lvl_heli_t0 = _clock
	if _heli == null or not is_instance_valid(_heli):
		_heli = _heli_build()
		_root.add_child(_heli)
	_log("HELI %d keys" % (hd.get("heli", []) as Array).size())


func _lvl_heli_step(delta: float) -> void:
	if _lvl_heli.is_empty() or _heli == null or not is_instance_valid(_heli) or not _intro.is_empty():
		return
	var t := _clock - _lvl_heli_t0
	_heli.global_transform = _heli_xf(_lvl_heli, t)
	if _heli_rotor != null:
		_heli_rotor.rotate_y(delta * 30.0)
	if _heli_beacon != null:
		_heli_beacon.light_energy = 2.5 if fmod(_clock, 1.2) < 0.09 else 0.0
	if _heli_spot != null and _lvl_heli.has("land"):
		var land := _v2(_lvl_heli["land"])
		var gt := Vector3(land.x + 4.0 * sin(t * 0.5), _floor, land.y + 3.0 * sin(t * 0.37))
		var sd := (gt - _heli_spot.global_position).normalized()
		if absf(sd.y) < 0.999:
			_heli_spot.look_at(gt, Vector3.UP)


## Gångbar höjd i punkten för den vars fötter är nära y_ref (golv, trappor; banor med våningar).
func _ground_y(p: Vector2, y_ref: float) -> float:
	var ctx: Object = main.get("ctx") if main != null else null
	if ctx == null or not ctx.has_method("ground"):
		return _floor
	return float(ctx.call("ground", p.x, p.y, y_ref + 0.1))


## Närmaste vakna zombie inom r meter från en punkt (Lena tittar på den som kommer).
func _threat_near(p: Vector2, r: float) -> Dictionary:
	var best := {}
	var bd := r
	for z: Dictionary in zombies:
		if _alive(z) and String(z["state"]) in ACTIVE:
			var dz := (z["pos"] as Vector2).distance_to(p)
			if dz < bd:
				bd = dz
				best = z
	return best


## Punkten "gap" meter framför skytten längs rutten (de kommande "go"-stegen); Lena går före dit.
func _route_ahead(gap: float) -> Vector2:
	var prev := _sp
	var acc := 0.0
	for si: int in range(_si, mini(_si + 8, _steps.size())):
		var st: Dictionary = _steps[si]
		if st.has("choose") or st.has("end") or st.has("block"):
			break
		if not st.has("go"):
			continue
		var pts: Array = st["go"]
		for k: int in range(_go_i if si == _si else 0, pts.size()):
			var q := Vector2(float(pts[k][0]), float(pts[k][1]))
			var seg := prev.distance_to(q)
			if acc + seg >= gap and seg > 1e-3:
				return prev.lerp(q, (gap - acc) / seg)
			acc += seg
			prev = q
	return prev


## Något spärrar vägen och måste skjutas sönder (bana 4-6): {"at": [x, z], "r": 1.2, "hits": 1, "kinds": [...],
## "hint": {text, voice}, "hint_s": 8}. Rälsen står kvar tills så många skott träffat något av de slagen inom r
## meter från "at" (breakables struck). Efter hint_s säger Lena var man ska skjuta (en gång, sedan var 12:e s).
func _block_step(b: Dictionary, first: bool) -> bool:
	if first:
		_block = b
		_block_hits = 0
		_block_shots = {}
		for pi: Dictionary in _block_pre:
			_block_struck(pi)
		_block_pre = []
		_block_hint_t = float(b.get("hint_s", 8.0))
		_block_shots0 = shots
		_log("BLOCK %s" % str(b.get("kinds", [])))
	# (2/1) skyddsnät: riktiga CO2-hål i tejp syns ibland inte för skjutbanan (1/1 kväll fick man ta luftgeväret till
	# låset, bommen och kronan). Efter block_assist skott mot spärren (träff eller bom, minst 6 s) faller den ändå.
	var assist := int(_base.get("block_assist", 5))
	if assist > 0 and _block_hits < int(b.get("hits", 1)) and shots - _block_shots0 >= assist and _step_t > 6.0:
		_log("BLOCK assist efter %d skott" % (shots - _block_shots0))
		_block["_near"] = maxi(int(_block.get("_near", 0)), int(b.get("hits", 1)))
		_block_hits = int(b.get("hits", 1))
	if _block_hits >= int(b.get("hits", 1)):
		_log("BLOCK cleared")
		var near := int(_block.get("_near", 0))
		_block = {}
		if near > 0 and brk != null and brk.has_method("shoot") and not "-" in (b.get("kinds", []) as Array):
			# (1/1) skotten räknades som nära, men låset/gallret/bommen satt kvar: det ska falla på riktigt
			var cam3 := get_viewport().get_camera_3d()
			var ba2 := _v2(b["at"])
			var bp2 := Vector3(ba2.x, _floor + float(b.get("y", 1.0)), ba2.y)
			for k: int in maxi(near, int(b.get("hits", 1))):
				brk.call("shoot", cam3.global_position, (bp2 - cam3.global_position).normalized())
		return true
	_block_hint_t -= get_process_delta_time()
	if _block_hint_t <= 0.0 and b.has("hint"):
		_radio(b["hint"] as Dictionary)
		_block_hint_t = 12.0
	return false


## Räknar skotten som träffar vägspärren (ett skott en gång, även om kulan går genom två delar).
func _block_struck(info: Dictionary) -> void:
	if String(info.get("cause", "")) != "shot":
		return
	if _block.is_empty():
		# (codex) spärren kan skjutas innan man kommit fram: träffarna sparas och räknas när steget börjar
		_block_pre.append(info)
		return
	var kinds: Array = _block.get("kinds", [])
	if not kinds.is_empty() and not String(info.get("kind", "")) in kinds:
		return
	var at: Vector3 = info.get("at", Vector3.ZERO)
	var c := _v2(_block["at"])
	if Vector2(at.x, at.z).distance_to(c) > float(_block.get("r", 1.2)):
		return
	var sid := int(info.get("shot", 0))
	if _block_shots.has(sid) or _block_ray_shot == shots:
		return
	_block_shots[sid] = true
	_block_hits += 1
	_log("BLOCK hit %d/%d %s" % [_block_hits, int(_block.get("hits", 1)), String(info.get("kind", ""))])


func _next(advance: bool = true) -> void:
	if advance:
		_si += 1
	if _si < _steps.size():
		_log("STEP %d %s" % [_si, (_steps[_si] as Dictionary).keys()[0]])
	_step_t = 0.0
	_go_i = 0


## Dukens punkt längs linjen; blicken vänds mjukt mot färdriktningen (eller "look" på slutet). true = framme.
func _go(s: Dictionary, delta: float, first: bool) -> bool:
	var pts: Array = s["go"]
	if first:
		_go_i = 0
		if pts.size() > 0:
			var p0 := Vector2(float(pts[0][0]), float(pts[0][1]))
			if p0.distance_to(_sp) < 0.05:
				_go_i = 1
	var mps := float(s.get("mps", data.get("move_mps", 1.2)))
	# mjuk gång: tar fart (ACCEL) och bromsar in före slutet om nästa steg inte är en gång till
	var rem := 0.0
	var prev := _sp
	for k: int in range(_go_i, pts.size()):
		var q := Vector2(float(pts[k][0]), float(pts[k][1]))
		rem += prev.distance_to(q)
		prev = q
	var nxt: Dictionary = _steps[_si + 1] if _si + 1 < _steps.size() else {}
	var cap := mps
	if not nxt.has("go") or s.has("look"):
		cap = minf(mps, sqrt(2.0 * GO_ACCEL * rem) + 0.12)
	_spd = move_toward(_spd, cap, GO_ACCEL * delta) if _spd < cap else cap
	var step := _spd * delta
	while _go_i < pts.size() and step > 0.0:
		var tgt := Vector2(float(pts[_go_i][0]), float(pts[_go_i][1]))
		var to := tgt - _sp
		if to.length() <= step:
			_sp = tgt
			step -= to.length()
			_go_i += 1
		else:
			_sp += to.normalized() * step
			step = 0.0
		if to.length() > 0.01:
			var face := to.normalized()
			if s.has("look") and rem < LOOK_LEAD_M:
				# (1/1) blicken börjar vända mot "look" de sista metrarna: annars gick man de sista stegen rakt mot
				# en vägg (ut ur klassrummet, in i korridoren) och vände sig först när man stod still
				var lk0: Array = s["look"]
				var lw := (Vector2(float(lk0[0]), float(lk0[1])) - _sp).normalized()
				var f := smoothstep(LOOK_LEAD_M, 0.2, rem)
				face = face.rotated(face.angle_to(lw) * f) # (codex 1/1: inget hopp i målet när look ligger bakåt)
			_dir = _turn_smooth(_dir, face, delta)
			_open_doors(_sp, to.normalized(), delta, 0.45, 6)
	_bob += delta * mps * 1.9
	if _go_i >= pts.size():
		if s.has("look"):
			var lk: Array = s["look"]
			var want := (Vector2(float(lk[0]), float(lk[1])) - _sp).normalized()
			_dir = _turn_smooth(_dir, want, delta)
			return absf(_dir.angle_to(want)) < 0.03 and absf(_wv) < 0.15
		return true
	return false


## Vrider blicken mot "to" med en vridfart som tar fart och bromsar (ingen tvär start i hörnen).
func _turn_smooth(from: Vector2, to: Vector2, delta: float) -> Vector2:
	var a := from.angle_to(to)
	var want := clampf(a * 3.0, -TURN_W, TURN_W)
	_wv = move_toward(_wv, want, TURN_ACC * delta)
	var stp := _wv * delta
	if absf(stp) > absf(a):
		stp = a
		_wv = move_toward(_wv, 0.0, TURN_ACC * delta)
	return from.rotated(stp)


func _place_camera(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if not _intro.is_empty():
		_intro_cam(cam)
		return
	if not _view.is_empty():
		# outrot (steget "view"): kameran ligger kvar där den lagts och följer helikoptern med blicken
		var vp := _v2(_view["at"])
		var eye_p := Vector3(vp.x, _floor + float(_view.get("y", 0.25)), vp.y)
		cam.global_position = eye_p
		var tgt := eye_p + Vector3(0, 1, -1)
		if _heli != null and is_instance_valid(_heli):
			tgt = _heli.global_position + Vector3(0, -0.5, 0)
		_view_look = tgt if _view_look == Vector3.INF else _view_look.lerp(tgt, clampf(2.5 * delta, 0.0, 1.0))
		if _view_look.distance_to(eye_p) > 0.1:
			cam.look_at(_view_look, Vector3.UP)
			cam.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(float(_view.get("roll", 0.0))))
		return
	if _intro_next() and _black != null:
		_black.color.a = 1.0 # introt börjar i svart (inte en bild av entrén först)
	if bool(data.get("floors", false)):
		# banor med våningar (bana 4-6): golvet under kameran följer trappor och ramper
		_floor = lerpf(_floor, _ground_y(_sp, _floor), clampf(10.0 * delta, 0.0, 1.0))
	var rg: Dictionary = main.get("_range") if main.get("_range") != null else {}
	var dist := 0.0 if rg.is_empty() else RangeView._dist(rg)
	var eye := float(rg.get("eye", float(data.get("eye_m", 1.65)))) if not rg.is_empty() else float(data.get("eye_m", 1.65))
	var right := Vector2(-_dir.y, _dir.x) # i planet: höger om blicken (x, z)
	# kika bara när kameran står still (i gång skulle duken svepa genom dörrkarmar); mot väggen: bara så långt det går
	var s0: Dictionary = _steps[_si] if _si < _steps.size() else {}
	var still := not (s0.has("go") or s0.has("turn"))
	var want := clampf(_lean * float(data.get("peek_m", 0.7)), -_room_l, _room_r) if still else 0.0
	if _eyes_t > 0.0 and _eyes_t < 6.0:
		want = _peek # man rör sig när man siktar: kikandet står still medan en zombie syns
	# fjädrande (kritiskt dämpad): ingen tvär start när man kliver ut eller tillbaka
	if delta > 0.0:
		_peek_v += (25.0 * (want - _peek) - 10.0 * _peek_v) * delta
		_peek_v = clampf(_peek_v, -1.6, 1.6)
		_peek += _peek_v * delta
	var peek := _peek
	var yaw_off := -(_peek / maxf(float(data.get("peek_m", 0.7)), 0.01)) * deg_to_rad(float(data.get("peek_deg", 7.0)))
	var base := _sp - _dir * dist + right * peek
	var bob := 0.0
	var s: Dictionary = _steps[_si] if _si < _steps.size() else {}
	if s.has("go"):
		bob = sin(_bob * TAU) * 0.018
	var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.05 * _shake if _shake > 0.0 and not _calm() else Vector3.ZERO
	# huka: under låga rör och balkar (ducks: [{at, r, m}]) sjunker ögat mjukt och reser sig efteråt; både duken
	# och kameran ska under, så avståndet räknas till närmaste av dem
	var want_d := 0.0
	for dk: Dictionary in data.get("ducks", []):
		var dp := _v2(dk["at"])
		var dd := minf(dp.distance_to(_sp), dp.distance_to(base))
		var r := float(dk.get("r", 1.2))
		want_d = maxf(want_d, float(dk.get("m", 0.4)) * clampf((r - dd) / 0.7, 0.0, 1.0))
	_duck = move_toward(_duck, want_d, 0.9 * maxf(delta, 0.0)) if delta > 0.0 else want_d
	# trånga banor (kulverten): man går lite hukad och tittar mer ned, så golvet syns och rören inte är i ansiktshöjd
	# (31/12: kryparen var svår att skjuta). Banans "crouch_m" och "look_down_deg".
	var crouch := float(data.get("crouch_m", 0.0))
	var pos := Vector3(base.x, _floor + eye - crouch - _duck + bob, base.y) + shake
	var kdip := 0.0
	if _kick_anim >= 0.0:
		# sparken: tyngden fram (0,13 s), sedan tillbaka; ögat sjunker lite och blicken går ned mot dörren
		_kick_anim += maxf(delta, 0.0)
		var kt := _kick_anim
		var kf := smoothstep(0.0, 0.13, kt) * (1.0 - smoothstep(0.13, 0.6, kt))
		pos += Vector3(_dir.x, 0.0, _dir.y) * 0.16 * kf + Vector3.DOWN * 0.06 * kf
		kdip = 0.09 * kf
		if kt > 0.6:
			_kick_anim = -1.0
	cam.global_position = pos
	# en krypare (eller en som snubblat) som kommer nära framför: man tittar ned mot den, så att den syns och går
	# att skjuta; blicken går upp igen när den är nere
	var want_dn := 0.0
	for z: Dictionary in zombies:
		var zst := String(z["state"])
		var low := zst in ["crawl", "trip"] or (zst in ["grab", "reel"] and bool(z.get("crawling", false))) \
			or (zst == "warn" and String(z.get("start", "")) in ["crawl", "lunge"]) # ligger och väntar: syns redan innan den rör sig
		if not _alive(z) or not low:
			continue
		var zv: Vector2 = (z["pos"] as Vector2) - base
		var ahead := zv.dot(_dir)
		if ahead > 0.3:
			want_dn = maxf(want_dn, clampf((4.0 - ahead) / 2.2, 0.0, 1.0) * 0.42)
	# greppet: man tittar ned på den som hugger (huvudet en halv meter under ögat på armlängds avstånd); fort ned,
	# sakta upp igen
	var grab_dn := 0.0
	for z: Dictionary in zombies:
		if String(z["state"]) != "grab" or bool(z.get("crawling", false)) or not is_instance_valid(z["node"]):
			continue
		var jd: Variant = (z["node"] as Node).get("j")
		if not (jd is Dictionary and (jd as Dictionary).has("head")):
			continue
		var hp3: Vector3 = ((jd as Dictionary)["head"] as Node3D).global_position + Vector3.UP * 0.06
		var hz := Vector2(hp3.x - base.x, hp3.z - base.y).dot(_dir)
		if hz > 0.1:
			grab_dn = maxf(grab_dn, clampf(atan2(_floor + eye - hp3.y, hz) - 0.2, 0.0, 0.5))
	_down = move_toward(_down, maxf(want_dn, grab_dn), (3.0 if grab_dn > _down else 0.7) * maxf(delta, 0.0))
	var pt := _pitch - _down - kdip - deg_to_rad(float(data.get("look_down_deg", 0.0)))
	var look := Vector2(sin(atan2(_dir.x, _dir.y) + yaw_off), cos(atan2(_dir.x, _dir.y) + yaw_off))
	cam.look_at(pos + Vector3(look.x * cos(pt), sin(pt), look.y * cos(pt)), Vector3.UP)
	_measure_motion(pos, atan2(look.x, look.y), delta)
	if delta > 0.0 and main.has_method("_apply_range") and not rg.is_empty() and Engine.get_process_frames() % 30 == 0:
		main.call("_apply_range")


## Ryckmätning: hard = farten eller vridfarten ändras tvärt mellan två bilder (> 0,5 m/s eller > 1 rad/s),
## stutter = kameran stod still kortare än 1 s och gick sedan igen (stopp-gå-stopp).
func _measure_motion(pos: Vector3, yaw: float, delta: float) -> void:
	if delta <= 0.0 or _state != "play" or _shake > 0.0:
		_mv_prev = pos
		_mv_yaw = yaw
		_mv_v = -1.0
		return
	var v := Vector2(pos.x - _mv_prev.x, pos.z - _mv_prev.z).length() / delta
	var w := wrapf(yaw - _mv_yaw, -PI, PI) / delta
	if _mv_v >= 0.0 and (absf(v - _mv_v) > 0.5 or absf(w - _mv_w) > 1.0):
		_mv_stops += 1
		if OS.has_environment("NR_MOTION_LOG"):
			var sk: Dictionary = _steps[_si] if _si < _steps.size() else {}
			_log("HARD v %.2f->%.2f w %.2f->%.2f step %s gate %.2f eyes %.1f tw %.2f" % [_mv_v, v, _mv_w, w, str(sk.keys().slice(0, 1)), _gate, _seen_ago, _tw])
	if v < 0.05 and absf(w) < 0.05:
		_mv_still += delta
	else:
		if _mv_still > 0.05 and _mv_still < 1.0:
			_mv_flips += 1
		_mv_still = 0.0
	_mv_v = v
	_mv_w = w
	_mv_prev = pos
	_mv_yaw = yaw


# --- lutning (Kinect, mus, Q/E) ---

func _lean_step(delta: float) -> void:
	_measure_room()
	var want := 0.0
	var rs: Node = main.get_node_or_null("RemoteShots")
	if rs != null and float(rs.get("_clock")) - float(rs.get("lean_at")) < 1.0:
		want = float(rs.get("lean"))
	elif OS.has_environment("NR_AUTO_LEAN") and _si < _steps.size() and (_steps[_si] as Dictionary).has("choose"):
		# (provkörning på banan utan Kinect) kliver ut åt NR_AUTO_LEAN-hållet när repliken sagts, sedan tillbaka
		var ch: Dictionary = (_steps[_si] as Dictionary)["choose"]
		var t0 := float(ch.get("_said", 0.0)) * 0.6 + 0.6
		if _step_t > t0 and _step_t < t0 + 1.8:
			want = -1.0 if OS.get_environment("NR_AUTO_LEAN") == "left" else 1.0
	elif Input.is_physical_key_pressed(KEY_Q):
		want = -1.0
	elif Input.is_physical_key_pressed(KEY_E):
		want = 1.0
	elif rs == null and DisplayServer.window_is_focused():
		# på skärmen: muspekaren nära kanten lutar (mitten är fri för att sikta)
		var vs := get_viewport().get_visible_rect().size
		var u := get_viewport().get_mouse_position().x / maxf(1.0, vs.x) * 2.0 - 1.0
		want = signf(u) * smoothstep(0.4, 0.8, absf(u)) # 31/12: kanten var för långt ut (svårt att välja väg)
	_lean = lerpf(_lean, clampf(want, -1.0, 1.0), 1.0 - exp(-6.0 * delta))


## Bråte framför fötterna sparkas undan när man går (ingen fot syns: bara saken som far iväg). Fötterna står där
## kameran står (skyttens öga), dukens punkt är en bit framför; strålar lågt över golvet hittar det som ligger i vägen.
func _kick_step(delta: float) -> void:
	_kick_t -= delta
	var s0: Dictionary = _steps[_si] if _si < _steps.size() else {}
	if _kick_t > 0.0 or not s0.has("go") or brk == null or not brk.has_method("entity_at"):
		return
	_kick_t = 0.08
	var rg: Dictionary = main.get("_range") if main.get("_range") != null else {}
	var back := float(rg.get("view_m", 0.68)) if not rg.is_empty() else 0.68
	var feet := _sp - _dir * back
	var d3 := Vector3(_dir.x, 0.0, _dir.y)
	var right := Vector3(-_dir.y, 0.0, _dir.x)
	for side: float in [0.0, -0.18, 0.18]:
		for h: float in [0.08, 0.3]:
			var o := Vector3(feet.x, _floor + h, feet.y) + right * side
			var hit: Dictionary = brk.call("entity_at", o, d3, back + 0.2)
			var id := String(hit.get("entity", ""))
			if id == "" or _clock - float(_kicked.get(id, -9.0)) < 0.6 or not _kickable(String(hit.get("kind", ""))):
				continue
			_kicked[id] = _clock
			# framåt och åt sidan bort från gången, lite uppåt
			var away := right * (signf(side) if side != 0.0 else (1.0 if hash(id) & 1 else -1.0))
			var push := (d3 + away * 0.7 + Vector3.UP * 0.25).normalized()
			brk.call("impact", hit["pos"] as Vector3, push, 30.0, 7.0, "kick")
			_log("KICK %s %s" % [id, String(hit.get("kind", ""))])
			return


## Steg "kick": {"kick": [x, z] (dörren), "n": högst antal sparkar, "gap": s mellan dem}. Man står framför en
## plankdörr och sparkar den sönder: ingen fot syns, kameran rycker fram och ned och plankorna flyger in i rummet,
## de låga först. Sparkar tills ingen planka sitter kvar i öppningen (31/12: "gå nära, plankorna ska flyga iväg").
func _kick_door_step(s: Dictionary) -> void:
	var bp := _v2(s["kick"])
	if not s.has("_k"):
		s["_k"] = 0
		s["_at"] = 0.35
		s["_hit"] = -1.0
	if float(s["_hit"]) >= 0.0 and _step_t >= float(s["_hit"]):
		s["_hit"] = -1.0
		_kick_planks(bp, int(s["_k"]) - 1)
	if _step_t < float(s["_at"]):
		return
	if int(s["_k"]) >= int(s.get("n", 4)) or not _planks_left(bp):
		_log("KICKDOOR klar efter %d" % int(s["_k"]))
		_next()
		return
	s["_k"] = int(s["_k"]) + 1
	_kick_anim = 0.0
	s["_hit"] = _step_t + 0.13
	s["_at"] = _step_t + float(s.get("gap", 0.75))


## Kön av stötar: den första som träffar något verkställs i den här bildrutan, tomma punkter hoppas över.
func _imp_q_step() -> void:
	var tries := 0
	while not _imp_q.is_empty() and tries < 8 and brk != null and brk.has_method("impact"):
		var q: Array = _imp_q.pop_front()
		tries += 1
		var at: Vector3 = q[0]
		var dir: Vector3 = q[1]
		if brk.call("pick", at - dir * 0.3, dir, 0.6).is_empty():
			continue
		brk.call("impact", at, dir, float(q[2]), float(q[3]), String(q[4]))
		return


func _planks_left(bp: Vector2) -> bool:
	if brk == null or not brk.has_method("entity_at"):
		return false
	var d := bp - _sp
	var dist := d.length()
	d = d / maxf(dist, 0.01)
	var across := Vector2(-d.y, d.x)
	for y: float in [0.4, 0.8, 1.2, 1.6]:
		for sx: float in [-0.28, 0.0, 0.28]:
			var o := _sp + across * sx
			var hit: Dictionary = brk.call("entity_at", Vector3(o.x, _floor + y, o.y), Vector3(d.x, 0.0, d.y), dist + 0.3)
			if String(hit.get("kind", "")) == "plank_door":
				return true
	return false


func _kick_planks(bp: Vector2, k: int) -> void:
	var d := (bp - _sp).normalized()
	var across := Vector2(-d.y, d.x)
	var rows: Array = [[0.3, 0.55, 0.8], [0.75, 1.05, 1.35], [1.2, 1.5, 1.8, 0.4, 0.9]][mini(k, 2)]
	if k >= 3:
		rows = [0.3, 0.6, 0.9, 1.2, 1.5, 1.8]
	if brk != null and brk.has_method("impact"):
		for y: float in rows:
			for sx: float in [-0.36, -0.24, -0.12, 0.0, 0.12, 0.24, 0.36]:
				var p := bp + across * sx
				# lagom: plankan lossnar och ramlar, far högst en halvmeter in (31/12: de flög ut genom köksfönstret)
				_imp_q.append([Vector3(p.x, _floor + y, p.y), Vector3(d.x, 0.05, d.y).normalized(), 900.0, 0.9, "kick"])
	_sfx("burst", bp, -1.0, 0.6)
	_sfx("fall", bp, -6.0, 0.3)
	_log("KICKDOOR %d" % k)


func _kickable(kind: String) -> bool:
	if kind == "" or kind == String(data.get("kind", "zombie")):
		return false
	var cat: Object = Catalog.shared()
	var m: Dictionary = cat.call("get_entry", cat.call("resolve", kind, "kind"))
	for tg: String in ["litter", "debris", "rubble", "clutter"]:
		if tg in (m.get("tags", []) as Array):
			return true # skräp på golvet (papper, bråte) oavsett hur stor ytan är
	var fp: Array = m.get("footprint_m", [])
	return not fp.is_empty() and maxf(float(fp[0]), float(fp[1] if fp.size() > 1 else fp[0])) <= KICK_MAX_M


## Så långt kameran får flyttas åt sidan: duken (fönstret i världen, halva bredden plus marginal) ska inte gå in i en
## vägg, annars syns väggen genomskuren.
## En stråle per bildruta, tre på varje sida (1/1: alla sex var 0,15 s, ca 1 ms styck: 6 ms på en bildruta, den
## tappades ibland); sidan uppdateras när dess tre strålar gått.
func _measure_room() -> void:
	if brk == null or not brk.has_method("pick"):
		return
	var rg: Dictionary = main.get("_range") if main.get("_range") != null else {}
	var half := 0.0 if rg.is_empty() else float(rg["w"]) * float(rg.get("scale", 1.0)) * 0.5
	var eye := float(rg.get("eye", 1.65)) if not rg.is_empty() else 1.65
	var o := Vector3(_sp.x, _floor + eye, _sp.y)
	var right := Vector3(-_dir.y, 0.0, _dir.x)
	var side := -1 if _room_i < 3 else 1
	var dy := 0.25 * float(_room_i % 3 - 1)
	if _room_i % 3 == 0:
		_room_free = 2.0
	var h: Dictionary = brk.call("pick", o + Vector3(0, dy, 0), right * float(side), 2.0)
	if h.has("pos"):
		_room_free = minf(_room_free, (o + Vector3(0, dy, 0)).distance_to(h["pos"]))
	if _room_i % 3 == 2:
		var room := maxf(0.0, _room_free - half - 0.12)
		if side < 0:
			_room_l = room
		else:
			_room_r = room
	_room_i = (_room_i + 1) % 6


func _choose(c: Dictionary, delta: float, first: bool) -> bool:
	var left: Dictionary = c.get("left", {})
	var right: Dictionary = c.get("right", {})
	if first:
		_choice_hold = 0.0
		_choice_side = 0
		_choice_armed = 0
		_choice_by_key = false
		_choice_centred = false
		_meter_l.text = "◀"
		_meter_r.text = "▶"
		_meter.visible = true
		if c.has("text"):
			c["_said"] = _radio(c)
	# Valet är ett kliv: ut åt vänster eller höger (hålls CHOOSE_HOLD_S), sedan tillbaka till skjutplatsen, som
	# bekräftar. Det går inte att välja förrän repliken är sagd och man stått i mitten en gång (30/12: "för snabbt,
	# ibland tar den bara en").
	var side := 0
	if _lean < -0.6:
		side = -1
	elif _lean > 0.6:
		side = 1
	var ready := _step_t >= float(c.get("_said", 0.0)) * 0.6
	if absf(_lean) < 0.25:
		_choice_centred = true
	if not _choice_centred or not ready:
		side = 0
	if OS.has_environment("NR_DBG_CHOOSE") and fmod(_step_t, 1.0) < delta:
		_log("CHOOSE_DBG lean %.2f centred %s ready %s hold %.2f" % [_lean, _choice_centred, ready, _choice_hold])
	if side != 0 and side == _choice_side:
		_choice_hold += delta
	else:
		_choice_hold = 0.0
		_choice_side = side
	if side != 0 and _choice_hold >= CHOOSE_HOLD_S and _choice_armed != side:
		_choice_armed = side
		_log("CHOICE_ARMED %s" % ("left" if side < 0 else "right"))
	# tangentbordet (skjutbanan skickar KEY LEFT/RIGHT/ENTER): pilen markerar, Enter bekräftar
	for kk: Array in [[KEY_LEFT, -1], [KEY_RIGHT, 1]]:
		if _key_hit([kk[0]]) and (_choice_armed != int(kk[1]) or not _choice_by_key):
			_choice_armed = int(kk[1])
			_choice_by_key = true
			_log("CHOICE_ARMED %s (tangent)" % ("left" if _choice_armed < 0 else "right"))
	var chosen := ""
	if _choice_armed != 0 and _choice_by_key:
		var blink_k := 1.0 if fmod(_step_t, 0.5) < 0.3 else 0.55
		_draw_meter(_choice_armed, blink_k, true)
		if _key_hit([KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
			chosen = "left" if _choice_armed < 0 else "right"
	elif _choice_armed != 0:
		# utvald sida: pilen fylld och blinkar tills man kliver tillbaka
		var blink := 1.0 if fmod(_step_t, 0.5) < 0.3 else 0.55
		_draw_meter(_choice_armed, blink, true)
		if absf(_lean) < 0.25:
			chosen = "left" if _choice_armed < 0 else "right"
	else:
		_draw_meter(side, _choice_hold / CHOOSE_HOLD_S)
	if chosen != "":
		pass
	elif not bool(data.get("choose_wait", true)) and _step_t >= maxf(float(c.get("s", 7.0)), float(c.get("_said", 0.0)) + 1.0):
		chosen = String(c.get("default", "right"))
	elif bool(data.get("choose_wait", true)) and not bool(c.get("_again", false)) and _step_t >= float(c.get("_said", 0.0)) + 12.0:
		# väntar på att skytten lutar sig (spelet väljer aldrig själv); efter en stund säger Lena det en gång till
		c["_again"] = true
		if c.has("text"):
			_radio(c)
	if chosen == "":
		return false
	_meter.visible = false
	var pick: Dictionary = left if chosen == "left" else right
	_log("CHOSE %s %s" % [chosen, String(pick.get("branch", ""))])
	var br: Array = (data.get("branches", {}) as Dictionary).get(String(pick.get("branch", "")), [])
	_steps.remove_at(_si)
	var at := _si
	for st: Variant in br:
		_steps.insert(at, (st as Dictionary).duplicate(true))
		at += 1
	return true


# --- skrämslar ---

func _scare(s: Dictionary) -> void:
	var kind := String(s["scare"])
	var at := _v2(s.get("at", [_sp.x, _sp.y]))
	match kind:
		"flicker":
			_flicker(at, float(s.get("s", 1.2)), false)
			_sfx("flicker", at, -8.0, 2.6)
		"blackout":
			_blackout(float(s.get("s", 1.2)))
		"lights_out":
			_flicker(at, float(s.get("s", 0.8)), true)
			_sfx("out", at, -3.0, 2.6)
		"push":
			if brk != null and brk.has_method("impact"):
				var to := _v2(s.get("to", [at.x + 1.0, at.y]))
				var dir3 := Vector3(to.x - at.x, 0.15, to.y - at.y).normalized()
				brk.call("impact", Vector3(at.x, _floor + float(s.get("y", 0.8)), at.y), dir3, float(s.get("energy", 60.0)), float(s.get("impulse", 6.0)), "scare")
		"knock":
			# slag i ett rör där nere: tre, en paus, tre till ("times": sekunder efter steget)
			for t: Variant in s.get("times", [0.0, 0.4, 0.8, 1.9, 2.3, 2.7]):
				_later.append([_clock + float(t), "knock", at, float(s.get("db", -4.0)), float(s.get("y", -0.8))])
		"horde":
			# många utanför (torget): stön och vrål från flera håll, utspritt över några sekunder ("points": [[x, z], ...])
			var pts: Array = s.get("points", [[at.x, at.y]])
			for k in int(s.get("n", 9)):
				var hp := _v2(pts[k % pts.size()])
				_later.append([_clock + 0.45 * float(k) + 0.2 * float(k % 3), "roar" if k % 4 == 1 else "groan", hp, float(s.get("db", -6.0)), 1.6])
		"figure":
			_sfx("figure", at, -6.0, 0.1)
			if _by_id.has(String(s.get("zombie", ""))):
				_wander(_by_id[String(s["zombie"])] as Dictionary, _v2(s["to"]), float(s.get("s", 3.0)))
			else:
				_figure(at, _v2(s.get("to", [at.x + 3.0, at.y])), float(s.get("s", 2.5)), String(s.get("role", "personal")))


## Lamporna nära punkten fladdrar (och släcks för gott med off); ficklampan fladdrar också.
## Mörkerglapp: ljuset fladdrar och slocknar helt (taklampor, zombiernas ljus och ficklampan) en kort stund, sedan
## sprakar det igång igen. Som skrämsel ({"scare": "blackout", "s": 1.2}) eller då och då (game_data.blackout_every
## [min, max] s, bara när ingen vaken zombie syns: man ska aldrig bli tagen i mörkret).
func _blackout(dur: float) -> void:
	if _bo_t > 0.0:
		return
	var root: Node = main.get("world_root")
	_bo_lights = []
	_bo_t = dur
	_sfx("flicker", "near", -8.0)
	if main.has_method("torch_event"):
		main.call("torch_event", "flicker", 0.35)
	var tw := create_tween()
	tw.tween_interval(0.3)
	tw.tween_callback(func() -> void:
		if main.has_method("torch_event"):
			main.call("torch_event", "off", maxf(0.2, dur - 0.3))
		var lights: Array = root.find_children("*", "Light3D", true, false) if root != null else []
		if _root != null:
			lights.append_array(_root.find_children("*", "Light3D", true, false))
		for l: Node in lights:
			var lt := l as Light3D
			if lt != null and lt.visible and lt.name != "Torch":
				lt.visible = false
				_bo_lights.append(lt))
	_log("BLACKOUT %.1f s" % dur)


func _blackout_step(delta: float) -> void:
	if _bo_t > 0.0:
		_bo_t -= delta
		if _bo_t <= 0.0:
			for lt: Variant in _bo_lights:
				if is_instance_valid(lt):
					(lt as Light3D).visible = true
			_bo_lights = []
			if main.has_method("torch_event"):
				main.call("torch_event", "flicker", 0.4)
		return
	var every: Array = data.get("blackout_every", [])
	if every.size() < 2 or not _intro.is_empty():
		return # (inga strömavbrott i helikoptern)
	if _bo_next <= 0.0:
		_bo_next = _clock + _bo_rng.randf_range(float(every[0]), float(every[1]))
	if _clock >= _bo_next:
		_bo_next = 0.0
		var awake := false
		for z: Dictionary in zombies:
			if _alive(z) and String(z["state"]) in ACTIVE:
				awake = true
		if _seen_ago > 3.0 and not awake:
			_blackout(_bo_rng.randf_range(0.7, 1.6))


## Damm i luften: små korn som svävar runt skytten och syns där ljuset faller (ficklampan, taklamporna).
# ---------- liv: små händelser som inte är spöken (en råtta, en sten genom ett fönster, en fågel, droppar ...) ----------
## game_data.life = {"every": [min, max] s, "range": m, "events": [{type, at, to, ...}]}: när det är lugnt (ingen vaken
## zombie, ingen setts på 3 s) och ett ställe ligger framför kameran inom range, händer det som står där en gång.
## Punkter: [x, z] på golvet eller [x, y, z] (y över golvet). Typer: rat, stone, bird, drip, steam, moth, lights.
var _life_rng := RandomNumberGenerator.new()
var _life_next := 0.0
var _life_done := {}
var _life_act: Array = [] # [{node, t, dur, step: Callable}]


func _life_reset() -> void:
	for a: Dictionary in _life_act:
		if is_instance_valid(a["node"]):
			(a["node"] as Node).queue_free()
	_life_act = []
	_life_done = {}
	_life_next = 0.0
	_life_rng.seed = 104729 + _level


func _lp(v: Variant, y_default: float = 0.0) -> Vector3:
	var a: Array = v
	if a.size() >= 3:
		return Vector3(float(a[0]), _floor + float(a[1]), float(a[2]))
	return Vector3(float(a[0]), _floor + y_default, float(a[1]))


func _life_step(delta: float) -> void:
	for a: Dictionary in _life_act.duplicate():
		a["t"] = float(a["t"]) + delta
		if not is_instance_valid(a["node"]) or float(a["t"]) >= float(a["dur"]):
			if is_instance_valid(a["node"]):
				(a["node"] as Node).queue_free()
			_life_act.erase(a)
			continue
		(a["step"] as Callable).call(a, delta)
	var life: Dictionary = data.get("life", {})
	var evs: Array = life.get("events", [])
	if evs.is_empty() or _state != "play":
		return
	var every: Array = life.get("every", [14.0, 28.0])
	if _life_next <= 0.0:
		_life_next = _clock + _life_rng.randf_range(float(every[0]) * 0.4, float(every[1]) * 0.6)
	if _clock < _life_next:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or _seen_ago < 3.0 or _bo_t > 0.0:
		return
	for z: Dictionary in zombies:
		if _alive(z) and String(z["state"]) in ACTIVE:
			return
	var fwd := -cam.global_transform.basis.z
	var cands: Array = []
	for i: int in evs.size():
		if _life_done.has(i):
			continue
		var e: Dictionary = evs[i]
		var p := _lp(e["at"], 0.1 if String(e.get("type", "")) == "rat" else 1.0)
		if e.has("to") and String(e.get("type", "")) == "rat":
			p = p.lerp(_lp(e["to"], 0.1), 0.5) # råttans mitt på sträckan ska synas
		var d := cam.global_position.distance_to(p)
		# i bild (inte bara framåt: en råtta på golvet under bildkanten ser ingen), lite innanför kanterna
		var inside := cam.is_position_in_frustum(p) and fwd.dot((p - cam.global_position).normalized()) > 0.6
		if d < float(e.get("range", life.get("range", 10.0))) and d > 1.0 and inside \
				and (String(e.get("type", "")) == "lights" or _life_visible(cam.global_position, p)):
			cands.append(i)
	if cands.is_empty():
		_life_next = _clock + 1.0 # försök igen snart: kanske syns ett ställe om en stund
		return
	var pick: int = cands[_life_rng.randi() % cands.size()]
	_life_done[pick] = true
	_life_next = 0.0
	_life_start(evs[pick] as Dictionary)


## Närmaste fönsterruta längs väggen kring g (dir: från utsidan in genom väggen), inom 2 m åt sidorna och i
## höjderna 1,0-1,95 m; tom Vector3 om ingen. Fönstrens lägen räknas ut av skalet, inte av banan.
func _find_glass(g: Vector3, dir: Vector3) -> Variant:
	if brk == null or not brk.has_method("trace"):
		return null
	var tan := dir.cross(Vector3.UP).normalized()
	for o2: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.0, -2.0]:
		for hy: float in [1.4, 1.1, 1.7, 1.95]:
			var q := Vector3(g.x, _floor + hy, g.z) + tan * o2
			var tr: Dictionary = brk.call("trace", q + dir * 0.8, -dir, 1.6, 100.0)
			var ly: Array = tr.get("layers", [])
			if not ly.is_empty() and "glass" in String((ly[0] as Dictionary).get("material", "")):
				return (ly[0] as Dictionary).get("at", q)
	return null


## Syns stället härifrån? Fritt, eller bara glas emellan (en fågel utanför fönstret, rutan stenen ska krossa).
func _life_visible(from: Vector3, to: Vector3) -> bool:
	if brk == null or not brk.has_method("trace"):
		return true
	var d := from.distance_to(to)
	var tr: Dictionary = brk.call("trace", from, (to - from) / maxf(d, 0.001), maxf(d - 0.3, 0.1), 100.0)
	for l: Dictionary in tr.get("layers", []):
		# det som sitter alldeles vid stället (röret droppen kommer ur, lampan fjärilen fladdrar runt) skymmer inte
		if from.distance_to(l.get("at", to) as Vector3) > d - 0.8:
			continue
		if not "glass" in String(l.get("material", "")):
			return false
	return true


func _sfx_glass(at: Vector3) -> void:
	_life_sfx("glass_break", at, 0.0)


func _life_sfx(id: String, at: Vector3, db: float) -> void:
	var a := _audio()
	if a != null:
		a.call("play", id, [at.x, at.y, at.z], db)


## En nattfjäril (ca 6 cm mellan vingspetsarna): en smal hårig kropp och fram- och bakvingar i grått och brunt med
## mörkare kant och en fläck. Ger vingarnas leder (rotation.z slår vingen, meta side: +1 höger, -1 vänster).
func _moth(parent: Node3D) -> Array:
	var mat := _life_mat(Color(1, 1, 1), 1.0)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := CapsuleMesh.new()
	body.radius = 0.0045
	body.height = 0.024
	var bm := _life_mat(Color(0.34, 0.29, 0.23), 1.0)
	var bmi := _life_mesh(parent, body, bm, Vector3.ZERO)
	bmi.rotation.x = PI * 0.5
	var out: Array = []
	# vingen i sin led: x utåt, z framåt; framvingen (spetsig) och bakvingen (rund), som en solfjäder från kroppen
	var fore := [Vector2(0.0, 0.008), Vector2(0.012, 0.012), Vector2(0.026, 0.009), Vector2(0.032, 0.0), Vector2(0.029, -0.008), Vector2(0.016, -0.011), Vector2(0.0, -0.004)]
	var hind := [Vector2(0.0, -0.002), Vector2(0.012, -0.008), Vector2(0.021, -0.012), Vector2(0.019, -0.019), Vector2(0.009, -0.022), Vector2(0.0, -0.013)]
	for side: float in [1.0, -1.0]:
		var joint := Node3D.new()
		joint.set_meta("side", side)
		parent.add_child(joint)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for shape: Array in [fore, hind]:
			var root := Vector3.ZERO
			for i: int in shape.size() - 1:
				var a2: Vector2 = shape[i]
				var b2: Vector2 = shape[i + 1]
				for pt: Vector2 in [Vector2.ZERO, a2, b2]:
					var edge := clampf(pt.length() / 0.03, 0.0, 1.0)
					var col := Color(0.52, 0.44, 0.33).lerp(Color(0.27, 0.21, 0.15), edge * edge)
					if absf(pt.x - 0.026) < 0.004 and absf(pt.y - 0.009) < 0.004:
						col = Color(0.22, 0.18, 0.15) # fläcken på framvingen
					st.set_color(col)
					st.set_normal(Vector3.UP)
					st.add_vertex(root + Vector3(pt.x * side, 0.0, pt.y))
		var mi := _life_mesh(joint, st.commit(), mat, Vector3.ZERO)
		mi.position = Vector3(0.002 * side, 0.002, 0.0)
		out.append(joint)
	return out


func _life_mat(c: Color, rough: float = 0.8, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _life_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("ws_no_pick", true)
	parent.add_child(mi)
	return mi


func _life_start(e: Dictionary) -> void:
	var root: Node3D = main.get("world_root")
	if root == null:
		return
	var n := Node3D.new()
	root.add_child(n)
	var typ := String(e.get("type", ""))
	var a := {"node": n, "t": 0.0, "dur": 3.0, "e": e}
	_log("LIFE %s" % typ)
	match typ:
		"rat":
			# en råtta kilar längs golvet: kropp, huvud, svans; små skutt och en zickzack, ett pip och krafsande
			var p0 := _lp(e["at"], 0.0)
			var p1 := _lp(e.get("to", e["at"]), 0.0)
			var fur := _life_mat(Color(0.16, 0.13, 0.11), 0.95)
			var sph := SphereMesh.new()
			sph.radius = 0.5
			sph.height = 1.0
			_life_mesh(n, sph, fur, Vector3(0, 0.035, 0), Vector3(0.075, 0.06, 0.16))
			_life_mesh(n, sph, fur, Vector3(0, 0.04, 0.09), Vector3(0.045, 0.04, 0.07))
			var tail := CylinderMesh.new()
			tail.top_radius = 0.002
			tail.bottom_radius = 0.006
			tail.height = 0.17
			var tm := _life_mesh(n, tail, _life_mat(Color(0.45, 0.33, 0.3), 0.6), Vector3(0, 0.02, -0.15))
			tm.rotation.x = PI * 0.5 - 0.15
			n.global_position = p0
			n.look_at(p1, Vector3.UP, true)
			a["dur"] = p0.distance_to(p1) / 2.4
			a["p0"] = p0
			a["p1"] = p1
			a["step"] = func(s: Dictionary, _d: float) -> void:
				var k := float(s["t"]) / float(s["dur"])
				var side := (s["p1"] - s["p0"]).cross(Vector3.UP).normalized() as Vector3
				(s["node"] as Node3D).global_position = (s["p0"] as Vector3).lerp(s["p1"], k) + side * sin(k * 19.0) * 0.05 \
					+ Vector3.UP * absf(sin(k * 60.0)) * 0.012
			_life_sfx("nail_scratch", p0, -20.0)
			_life_sfx("wheel_squeak", p0.lerp(p1, 0.3), -24.0)
		"stone":
			# någon utanför kastar en sten: rutan krossas inåt och stenen studsar över golvet
			var g := _lp(e["at"], 1.4)
			var from := _lp(e.get("from", e["at"]), 1.2)
			var dir := (g - from).normalized()
			# träffa en ruta: leta glas längs väggen kring "at"
			var fg: Variant = _find_glass(g, dir)
			if fg != null:
				g = fg
			else:
				_log("LIFE stone: inget glas nära")
			if brk != null and brk.has_method("impact"):
				brk.call("impact", g, dir, 60.0, 4.0, "scare")
			_life_sfx("glass_break", g, -6.0)
			var rock := SphereMesh.new()
			rock.radius = 0.5
			rock.height = 1.0
			_life_mesh(n, rock, _life_mat(Color(0.4, 0.38, 0.35)), Vector3.ZERO, Vector3(0.06, 0.045, 0.05))
			n.global_position = g
			a["v"] = dir * 5.0 + Vector3.UP * 1.2
			a["bounce"] = 0
			a["dur"] = 2.2
			a["step"] = func(s: Dictionary, d: float) -> void:
				var nd := s["node"] as Node3D
				var v: Vector3 = s["v"]
				v.y -= 9.8 * d
				var p := nd.global_position + v * d
				if p.y < _floor + 0.025 and v.y < 0.0:
					p.y = _floor + 0.025
					v = Vector3(v.x * 0.55, -v.y * 0.35, v.z * 0.55)
					if int(s["bounce"]) < 3:
						_life_sfx("stone_tap", p, -10.0 - 4.0 * int(s["bounce"]))
					s["bounce"] = int(s["bounce"]) + 1
				nd.global_position = p
				nd.rotate_x(d * v.length() * 4.0)
				s["v"] = v
		"bird":
			# en fågel flyger förbi utanför fönstret: mörk siluett med vingslag
			var p0 := _lp(e["at"], 2.5)
			var p1 := _lp(e.get("to", e["at"]), 2.5)
			var dark := _life_mat(Color(0.05, 0.05, 0.06), 1.0)
			var bx := BoxMesh.new()
			_life_mesh(n, bx, dark, Vector3.ZERO, Vector3(0.05, 0.04, 0.16))
			var wl := _life_mesh(n, bx, dark, Vector3(-0.1, 0, 0), Vector3(0.2, 0.008, 0.07))
			var wr := _life_mesh(n, bx, dark, Vector3(0.1, 0, 0), Vector3(0.2, 0.008, 0.07))
			n.global_position = p0
			n.look_at(p1, Vector3.UP, true)
			a["dur"] = p0.distance_to(p1) / float(e.get("speed", 7.0))
			a["p0"] = p0
			a["p1"] = p1
			a["wl"] = wl
			a["wr"] = wr
			a["step"] = func(s: Dictionary, _d: float) -> void:
				var k := float(s["t"]) / float(s["dur"])
				(s["node"] as Node3D).global_position = (s["p0"] as Vector3).lerp(s["p1"], k) + Vector3.UP * sin(k * 5.0) * 0.15
				var f := sin(float(s["t"]) * 26.0) * 0.6
				(s["wl"] as Node3D).rotation.z = f
				(s["wl"] as Node3D).position.y = -f * 0.06
				(s["wr"] as Node3D).rotation.z = -f
				(s["wr"] as Node3D).position.y = -f * 0.06
			_life_sfx(String(e.get("sound", "bird_small")), p0.lerp(p1, 0.4), -14.0)
		"drip":
			# droppar ur ett rör: blänker till i ficklampan och plingar i en pöl
			var top := _lp(e["at"], 2.4)
			var drop := SphereMesh.new()
			drop.radius = 0.5
			drop.height = 1.0
			_life_mesh(n, drop, _life_mat(Color(0.75, 0.8, 0.85, 0.75), 0.05), Vector3.ZERO, Vector3(0.012, 0.02, 0.012))
			n.global_position = top
			a["dur"] = 3.2
			a["top"] = top
			a["step"] = func(s: Dictionary, _d: float) -> void:
				var t := fmod(float(s["t"]), 1.05)
				var fall := sqrt(2.0 * maxf((s["top"] as Vector3).y - _floor, 0.1) / 9.8)
				var nd := s["node"] as Node3D
				nd.visible = t < fall
				nd.global_position = (s["top"] as Vector3) - Vector3.UP * 4.9 * t * t
				if t >= fall and not s.has("pl%d" % int(float(s["t"]) / 1.05)):
					s["pl%d" % int(float(s["t"]) / 1.05)] = true
					_life_sfx("drip", Vector3((s["top"] as Vector3).x, _floor, (s["top"] as Vector3).z), -12.0)
		"steam":
			# en puff ånga ur en rörskarv med ett kort pys
			var at := _lp(e["at"], 2.0)
			var pp := GPUParticles3D.new()
			pp.amount = 60
			pp.lifetime = 1.4
			pp.one_shot = true
			pp.explosiveness = 0.85
			var pm := ParticleProcessMaterial.new()
			var dv: Array = e.get("dir", [0, -1, 0])
			pm.direction = Vector3(float(dv[0]), float(dv[1]), float(dv[2])).normalized()
			pm.spread = 18.0
			pm.initial_velocity_min = 1.2
			pm.initial_velocity_max = 2.4
			pm.gravity = Vector3(0, 0.4, 0)
			pm.damping_min = 1.5
			pm.damping_max = 2.5
			pm.scale_min = 0.6
			pm.scale_max = 1.6
			var grow := Curve.new()
			grow.add_point(Vector2(0, 0.3))
			grow.add_point(Vector2(1, 1.8))
			var gc := CurveTexture.new()
			gc.curve = grow
			pm.scale_curve = gc
			var fade := Gradient.new()
			fade.set_color(0, Color(1, 1, 1, 0.35))
			fade.set_color(1, Color(1, 1, 1, 0.0))
			var ft := GradientTexture1D.new()
			ft.gradient = fade
			pm.color_ramp = ft
			pp.process_material = pm
			var q := QuadMesh.new()
			q.size = Vector2(0.18, 0.18)
			var sm := _life_mat(Color(0.9, 0.9, 0.9, 1.0), 1.0)
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.vertex_color_use_as_albedo = true
			sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			q.material = sm
			pp.draw_pass_1 = q
			pp.fixed_fps = 30
			pp.seed = 77
			n.add_child(pp)
			n.global_position = at
			pp.emitting = true
			a["dur"] = 2.0
			a["step"] = func(_s: Dictionary, _d: float) -> void:
				pass
			_life_sfx("water_spray", at, -14.0)
		"moth":
			# en nattfjäril fladdrar runt lampan och slår mot glaset: kropp och fyra vingar som slår (31/12: inte en vit
			# rektangel), vänd åt det håll den flyger
			var c := _lp(e["at"], 2.2)
			var wings := _moth(n)
			n.global_position = c
			a["dur"] = 4.5
			a["c"] = c
			a["wings"] = wings
			a["step"] = func(s: Dictionary, _d: float) -> void:
				var t := float(s["t"])
				var nd := s["node"] as Node3D
				var p0 := nd.global_position
				nd.global_position = (s["c"] as Vector3) + Vector3(cos(t * 3.1) * 0.22 + sin(t * 11.0) * 0.04,
					sin(t * 7.3) * 0.08, sin(t * 2.6) * 0.22 + cos(t * 13.0) * 0.04)
				var v := nd.global_position - p0
				if Vector2(v.x, v.z).length() > 0.0005:
					nd.rotation.y = lerp_angle(nd.rotation.y, atan2(v.x, v.z), 0.35)
				nd.rotation.x = clampf(-v.y * 30.0, -0.6, 0.6)
				var fl := sin(t * 52.0) * 0.85 + 0.15 # vingarna slår snabbt, mest uppåt
				for w: Node3D in (s["wings"] as Array):
					w.rotation.z = fl * float(w.get_meta("side"))
				var k := int(t / 1.3)
				if fmod(t, 1.3) > 1.2 and not s.has("tk%d" % k):
					s["tk%d" % k] = true
					_life_sfx("glass_tink", s["c"], -26.0)
		"lights":
			# en bil utanför: strålkastarna sveper genom fönstret över väggen medan motorn tonar bort
			var p0 := _lp(e["at"], 1.2)
			var p1 := _lp(e.get("to", e["at"]), 1.2)
			var sp := SpotLight3D.new()
			sp.light_color = Color(1.0, 0.95, 0.82)
			sp.spot_range = 25.0
			sp.spot_angle = 14.0
			sp.shadow_enabled = false
			n.add_child(sp)
			n.global_position = _lp(e.get("src", e["at"]), 1.0)
			a["dur"] = 2.8
			a["p0"] = p0
			a["p1"] = p1
			a["sp"] = sp
			a["step"] = func(s: Dictionary, _d: float) -> void:
				var k := float(s["t"]) / float(s["dur"])
				var tgt := (s["p0"] as Vector3).lerp(s["p1"], k)
				var nd := s["node"] as Node3D
				if nd.global_position.distance_to(tgt) > 0.1:
					nd.look_at(tgt, Vector3.UP)
				(s["sp"] as SpotLight3D).light_energy = 6.0 * sin(k * PI)
			_life_sfx("city_rumble", n.global_position, -14.0)
		_:
			n.queue_free()
			return
	_life_act.append(a)


## game_data.dust: antal korn (0 = inget).
func _dust_setup() -> void:
	var n := int(data.get("dust", 0))
	if _dust != null and is_instance_valid(_dust):
		_dust.queue_free()
	_dust = null
	if n <= 0:
		return
	_dust = GPUParticles3D.new()
	_dust.name = "Damm"
	_dust.amount = n
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.local_coords = false
	_dust.use_fixed_seed = true
	_dust.seed = 1931
	_dust.visibility_aabb = AABB(Vector3(-4, -3, -6), Vector3(8, 6, 10))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(2.2, 1.1, 2.6)
	pm.gravity = Vector3(0, -0.004, 0)
	pm.direction = Vector3(0, 0.2, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.005
	pm.initial_velocity_max = 0.04
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.15
	pm.turbulence_noise_speed = Vector3(0.02, 0.01, 0.02)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	_dust.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.007, 0.007)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.8, 0.78, 0.72, 0.4)
	m.roughness = 1.0
	q.material = m
	_dust.draw_pass_1 = q
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wr: Node = main.get("world_root")
	(wr if wr != null else main).add_child(_dust)


func _dust_follow() -> void:
	if _dust == null or not is_instance_valid(_dust):
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_dust.global_position = cam.global_position - cam.global_transform.basis.z * 2.0


func _flicker(at: Vector2, dur: float, off: bool) -> void:
	if main.has_method("torch_event"):
		main.call("torch_event", "flicker", minf(dur, 0.6))
	var root: Node = main.get("world_root")
	if root == null:
		return
	for l: Node in root.find_children("*", "Light3D", true, false):
		var lt := l as Light3D
		if lt == null or not lt.visible or lt.name == "Torch":
			continue
		var p := lt.global_position
		var cam_r := 4.0 if lt.name == "LedLight" else 0.0 # en kamera i korridorens hörn dör med korridorens lampor
		if Vector2(p.x, p.z).distance_to(at) > float(data.get("light_radius_m", 6.0)) + cam_r:
			continue
		if lt.name == "LedLight":
			# en övervakningskamera (den blinkar själv): dör med lamporna (Lena tappar bilden)
			if off:
				lt.visible = false
			continue
		var e0 := lt.light_energy
		var tw := lt.create_tween()
		var n := int(dur / 0.09)
		for k: int in n:
			tw.tween_property(lt, "light_energy", e0 * (0.05 if k % 2 == 0 else 0.7 + 0.3 * fposmod(k * 0.37, 1.0)), 0.045)
			tw.tween_interval(0.02 + 0.06 * fposmod(k * 0.61, 1.0))
		tw.tween_property(lt, "light_energy", 0.0 if off else e0, 0.05)
		if off:
			_lights_off.append(lt)


func _figure(from: Vector2, to: Vector2, dur: float, role: String, wait: float = 0.0, stay: float = 0.0) -> void:
	if _kind == null:
		return
	var rig: Node3D = _kind.call("node", {"id": "skugga"}, {"role": role}, main.get("style"), main.get("ctx"))
	_root.add_child(rig)
	var v := from.distance_to(to) / maxf(dur, 0.1)
	rig.call("set_anim", "idle" if wait > 0.0 else "shamble", 0.0 if wait > 0.0 else v)
	rig.position = Vector3(from.x, _floor, from.y)
	rig.rotation.y = atan2(to.x - from.x, to.y - from.y)
	var tw := rig.create_tween()
	if wait > 0.0:
		# står och vankar tills något väcker den (helikoptern), sedan går den
		tw.tween_interval(wait)
		tw.tween_callback(func() -> void: rig.call("set_anim", "shamble", v))
	tw.tween_property(rig, "position", Vector3(to.x, _floor, to.y), dur)
	if stay > 0.0:
		tw.tween_callback(func() -> void: rig.call("set_anim", "idle", 0.0))
		tw.tween_interval(stay)
	tw.tween_callback(rig.queue_free)


# --- zombierna ---

## Väcker nästa zombie i kön när ingen är på väg; true när alla är nere.
func _encounter_step() -> bool:
	var dt := get_process_delta_time()
	for z: Dictionary in zombies:
		if _alive(z) and not String(z["state"]) in ["dormant", "wander"]:
			# (1/1) fast bakom något utom synhåll i 10 s: den somnar där, banan får aldrig stå och vänta för evigt
			var dz := (z["pos"] as Vector2).distance_to(_sp)
			if dz < float(z.get("prog_best", 1e9)) - 0.3:
				z["prog_best"] = dz
				z["prog_t"] = 0.0
			z["prog_t"] = float(z.get("prog_t", 0.0)) + dt
			var stuck_t := float(z["prog_t"])
			if String(z["state"]) in ["walk", "crawl", "spot", "warn", "rise", "trip", "reel"] \
					and ((stuck_t > 6.0 and not bool(z.get("seen", false))) or stuck_t > 12.0):
				_log("STUCK_SLEEP zombie/%d" % zombies.find(z))
				z["state"] = "dormant"
				z["chase"] = false
				(z["node"] as Node).call("set_anim", "idle", 0.0)
				continue
			return false
	while not _queue.is_empty():
		var z: Dictionary = _queue.pop_front()
		if _alive(z):
			_wake(z)
			return false
	return true


## Mötenas zombier får id (z0, z1 ...) i banans steg innan stegen kopieras: mötet hittar sin zombie via id.
func _assign_ids() -> void:
	var lists: Array = [data.get("steps", [])]
	for b: Variant in (data.get("branches", {}) as Dictionary).values():
		lists.append(b)
	var n := 0
	for lst: Array in lists:
		for st: Dictionary in lst:
			for zd: Dictionary in st.get("encounter", []):
				if String(zd.get("id", "")) == "":
					zd["id"] = "z%d" % n
				n += 1


## Alla mötenas zombier ställs ut när banan börjar (även grenarnas): de sover där de står tills mötet kommer.
func _place_all() -> void:
	var lists: Array = [data.get("steps", [])]
	for b: Variant in (data.get("branches", {}) as Dictionary).values():
		lists.append(b)
	var n := 0
	for lst: Array in lists:
		for st: Dictionary in lst:
			for zd: Dictionary in st.get("encounter", []):
				if String(zd.get("id", "")) == "":
					zd["id"] = "z%d" % n
				n += 1
				_by_id[String(zd["id"])] = _spawn(zd)
	# horden (bana 5): står still och svajar tills steget "lure" skickar den mot räcket
	var hi := 0
	for hd: Dictionary in data.get("horde", []):
		if String(hd.get("id", "")) == "":
			hd["id"] = "h%d" % hi
		hi += 1
		hd["still"] = true
		_by_id[String(hd["id"])] = _spawn(hd)
	for cd: Dictionary in data.get("dead", []):
		_corpse(cd)
	_place_blood(data.get("blood", []))


## Ett lik (banans "dead": at, face, role, back): en människa som dog här och aldrig reser sig. Ligger bland zombierna
## som spelar döda (31/12: man ska aldrig veta vilken som rör sig). Ligger när banan börjar och sedan still; ingen
## fiende, kulorna går igenom till golvet.
func _corpse(cd: Dictionary) -> void:
	var at := _v2(cd["at"])
	var params: Dictionary = cd.get("params", {}).duplicate()
	params["role"] = String(cd.get("role", "personal"))
	var rig: Node3D = _kind.call("node", {"id": "lik/%d" % _root.get_child_count()}, params, main.get("style"), main.get("ctx"))
	_root.add_child(rig)
	var face := _v2(cd.get("face", [at.x, at.y + 1.0]))
	rig.global_position = Vector3(at.x, _floor, at.y)
	rig.rotation.y = atan2(face.x - at.x, face.y - at.y)
	rig.call("set_anim", "idle", 0.0)
	rig.set("ragdoll", false) # (ingen fysik: den tillagda liggande posen, ingenting som kan fastna i möblerna)
	rig.call("die", bool(cd.get("back", true)), true, Vector3.ZERO)
	var wr: WeakRef = weakref(rig)
	get_tree().create_timer(0.8).timeout.connect(func() -> void: _pool(wr.get_ref() as Node3D, 1.3, 0.01))


func _spawn(zd: Dictionary) -> Dictionary:
	var at := _v2(zd.get("start_at", zd.get("at", [_sp.x + _dir.x * 8.0, _sp.y + _dir.y * 8.0])))
	var params: Dictionary = zd.get("params", {}).duplicate()
	params["role"] = String(zd.get("role", params.get("role", "personal")))
	var rig: Node3D = _kind.call("node", {"id": "zombie/%d" % zombies.size()}, params, main.get("style"), main.get("ctx"))
	rig.add_to_group("sliding_door_activators")
	_root.add_child(rig)
	var face := _v2(zd["face"]) if zd.has("face") else at + Vector2(sin(float(hash(str(zd)) % 628) * 0.01), cos(float(hash(str(zd)) % 628) * 0.01))
	var start := String(zd.get("start", "stand"))
	var z := {"node": rig, "pos": at, "yaw": atan2(face.x - at.x, face.y - at.y), "state": "dormant", "zd": zd,
		"hp": int(data.get("body_hits", 2)) + int(zd.get("extra_hits", 0)), "t": 0.0, "speed": 0.0,
		"target": at, "path": [], "hist": [], "first": true, "grabbed": false, "start": start}
	rig.call("set_anim", {"crouch": "crouch", "crawl": "lie", "lunge": "lie", "feed": "feed"}.get(start, "idle"), 0.0)
	if start == "feed" and zd.has("victim"):
		# äter av ett lik: liket ligger framför den (mötets "victim": at, face, role)
		_corpse(zd["victim"] as Dictionary)
	if not bool(zd.get("dark", false)):
		_light(rig)
	if zd.has("y"):
		z["y"] = float(zd["y"]) # banor med våningar: golvet den står på (annars kamerans när banan börjar)
	_placez(z)
	zombies.append(z)
	return z


## Mötet: zombien vaknar (ljuset fladdrar) och går mot skytten där den står nu.
func _wake(z: Dictionary, chase: bool = false) -> void:
	var zd: Dictionary = z["zd"]
	var at: Vector2 = z["pos"]
	var target := _sp + _dir * float(data.get("grab_m", 0.9))
	var path: Array = []
	z["chase"] = chase
	if chase:
		target = _sp + (at - _sp).normalized() * float(data.get("grab_m", 0.9))
	elif (at - _v2(zd.get("at", [at.x, at.y]))).length() < 1.0: # (den kan ha gått omkring lite där den stod)
		for p: Variant in zd.get("path", []):
			path.append(_v2(p))
	path.append(target)
	var dist := 0.0
	var prev := at
	for p: Vector2 in path:
		dist += prev.distance_to(p)
		prev = p
	var tsec := float(zd.get("time_s", data.get("time_s", 12.0)))
	# bana 4-6: går den på skytten eller på en medföljare (Lena först)?
	z["victim"] = _co.pick_victim(at, String(zd.get("target", "auto"))) if not _co.list.is_empty() and not chase else "player"
	if String(z["victim"]) != "player":
		_log("VICTIM zombie/%d %s" % [zombies.find(z), z["victim"]])
	z["path"] = path
	z["target"] = target
	z["speed"] = dist / maxf(tsec, 2.0)
	z["state"] = "warn"
	z["t"] = WARN_S * 0.6 + float(zd.get("delay", 0.0))
	if String(z["start"]) in ["burst", "lunge"]:
		z["t"] = 0.15 + float(zd.get("delay", 0.0))
	_log("SPAWN zombie/%d %s %.1f m %.1f s" % [zombies.find(z), String(zd.get("role", "")), dist, tsec])
	if bool(zd.get("warn", true)):
		_flicker(at, WARN_S * 0.6, false)
		_sfx("warn", at, -3.0, 0.1)
	z["groan_t"] = WARN_S * 0.6 + 0.4


## Huvudet vrids mot skytten: när zombien är vaken, och när den står och väntar och skytten är nära (den har sett
## dig). En hukande eller liggande (spelar död) tittar inte förrän den vaknar.
func _zlook(z: Dictionary, cam: Camera3D) -> void:
	var rig: Node3D = z["node"]
	if cam == null:
		return
	var st := String(z["state"])
	var near := (z["pos"] as Vector2).distance_to(_sp) < 9.0
	var stands := String(z["start"]) in ["stand", "burst"]
	var still := bool((z["zd"] as Dictionary).get("still", false))
	var on := not st in ["dormant", "wander"] or (near and stands and not still)
	rig.set("look_target", cam.global_position if on else null)


## Väntande zombier (stående, utanför sitt möte) går omkring lite där de är: några steg hit och dit, vänder sig,
## stannar. Aldrig långt (högst 0,8 m från sin plats) och aldrig genom väggar eller möbler.
func _idle_wander(z: Dictionary, delta: float) -> void:
	if String(z["start"]) != "stand" or bool((z["zd"] as Dictionary).get("still", false)):
		return
	if not z.has("home"):
		z["home"] = z["pos"]
		z["idle_t"] = 2.0 + float(absi(hash(str(z["zd"]))) % 50) * 0.1
	z["idle_t"] = float(z["idle_t"]) - delta
	if float(z["idle_t"]) > 0.0:
		return
	var n := int(z.get("idle_n", 0)) + 1
	z["idle_n"] = n
	var h := absi(hash(str(z["zd"].get("id", "")) + ":" + str(n)))
	z["idle_t"] = 3.5 + float(h % 60) * 0.1
	var a := float(h % 628) * 0.01
	var to: Vector2 = (z["home"] as Vector2) + Vector2(sin(a), cos(a)) * (0.3 + float((h >> 8) % 50) * 0.01)
	if _clear(z["pos"], to):
		_wander(z, to, 2.2)


## Bakhåll: zombien bryter igenom dörren eller skåpet vid zd.burst (plankorna flyger mot skytten), vrålar och
## rusar på en gång. Ingen förvarning (skrämseln är poängen); i en sekund klättrar den inte över bråten.
func _burst(z: Dictionary) -> void:
	var zd: Dictionary = z["zd"]
	var rig: Node3D = z["node"]
	if float(zd.get("tear_s", 0.0)) > 0.0 and not bool(z.get("torn", false)):
		# först river den loss plankorna (Romero): står vid dörren, sliter med båda händerna och grymtar av
		# ansträngning; man ser den genom glipan och kan skjuta. Sedan slår den igenom resten och rusar.
		var bp0 := _v2(zd.get("burst", [(z["pos"] as Vector2).x, (z["pos"] as Vector2).y]))
		var dz := ((z["pos"] as Vector2) - bp0)
		var away := dz.normalized() if dz.length() > 0.05 else -(_sp - bp0).normalized()
		# (1/1: den flyttades och vreds dit på en bildruta, ett synligt hopp: nu kliver den dit, se "tear")
		z["tear_pos"] = bp0 + away * 0.42
		z["tear_yaw"] = atan2(-away.x, -away.y)
		z["state"] = "tear"
		z["t"] = float(zd["tear_s"])
		z["tear_k"] = 0
		z["tear_next"] = 0.3
		rig.call("set_anim", "grab", 0.0)
		_sfx("strain", z["pos"], 0.0, 1.5)
		_log("TEAR zombie/%d" % zombies.find(z))
		return
	var bp := _v2(zd.get("burst", [(z["pos"] as Vector2).x, (z["pos"] as Vector2).y]))
	if bool(zd.get("window", false)):
		# genom ett fönster: närmaste ruta i väggen vid "burst"; zombien går in genom den
		var wd3 := Vector3(bp.x - (z["pos"] as Vector2).x, 0.0, bp.y - (z["pos"] as Vector2).y).normalized()
		var fg: Variant = _find_glass(Vector3(bp.x, _floor, bp.y), wd3)
		if fg != null:
			bp = Vector2((fg as Vector3).x, (fg as Vector3).z)
		var pth: Array = z["path"]
		pth.insert(0, bp + Vector2(wd3.x, wd3.z) * 0.6)
		# klättrar/hoppar över bröstningen, inte genom väggen (31/12): bröstningens höjd = lägsta glaset
		var sill := 0.9
		if brk != null and brk.has_method("trace"):
			for k2: int in range(3, 15):
				var hy := k2 * 0.1
				var q := Vector3(bp.x, _floor + hy, bp.y)
				var tr: Dictionary = brk.call("trace", q - wd3 * 0.8, wd3, 1.6, 100.0)
				var ly: Array = tr.get("layers", [])
				if not ly.is_empty() and "glass" in String((ly[0] as Dictionary).get("material", "")):
					sill = hy - 0.05
					break
		z["vault"] = [bp - Vector2(wd3.x, wd3.z) * 0.55, bp + Vector2(wd3.x, wd3.z) * 0.55, sill]
		_sfx_glass(Vector3(bp.x, _floor + 1.4, bp.y))
		# hela bågen rivs ut när kroppen slår igenom (31/12: "det är ju trä kvar"), inte bara glaset och några ribbor
		if brk != null and brk.has_method("tear_out"):
			var side := Vector3(-wd3.z, 0.0, wd3.x)
			var wbox := AABB(Vector3(bp.x, _floor + sill, bp.y), Vector3.ZERO)
			for c3: Vector3 in [side * 0.75 + wd3 * 0.3, -side * 0.75 - wd3 * 0.3]:
				wbox = wbox.expand(Vector3(bp.x, _floor + sill + 1.9, bp.y) + c3)
			var tw2 := create_tween()
			tw2.tween_interval(0.25)
			tw2.tween_callback(func() -> void:
				if _state == "play":
					_log("TEAR_OUT %d" % int(brk.call("tear_out", wbox, Vector3(wd3.x, 0.15, wd3.z).normalized(), 3.5))))
	var dir2 := (_sp - bp).normalized()
	var ys: Array = [0.42, 1.0, 1.55, 1.8, 0.7]
	var sxs: Array = [-0.3, -0.1, 0.1, 0.3]
	var imp_ns := 5.0
	if z.has("vault"):
		# genom ett fönster: in genom rutplanet (inte mot skytten), hela bågen över bröstningen; ribborna är lätta
		var vv: Array = z["vault"]
		dir2 = ((vv[1] as Vector2) - (vv[0] as Vector2)).normalized()
		var sl := float(vv[2])
		ys = [sl + 0.15, sl + 0.45, sl + 0.75, sl + 1.05, sl + 0.3, sl + 0.9]
		sxs = [-0.45, -0.15, 0.15, 0.45]
		imp_ns = 1.0
	if brk != null and brk.has_method("impact"):
		for y: float in ys:
			for sx: float in sxs:
				var p := bp + Vector2(-dir2.y, dir2.x) * sx - dir2 * 0.1
				_imp_q.append([Vector3(p.x, _floor + y, p.y), Vector3(dir2.x, 0.12, dir2.y).normalized(), 700.0, imp_ns, "scare"])
	_sfx("burst", bp, 2.0, 1.2)
	_sfx("sting", "near", -2.0)
	_sfx("roar", z["pos"], 4.0, 1.6)
	_shake = maxf(_shake, 0.6)
	z["state"] = "walk"
	z["charged"] = true
	z["base_speed"] = float(z["speed"])
	z["speed"] = minf(float(z["speed"]) * CHARGE_X, RUN_MAX)
	z["slow_t"] = 0.9 # vinglar ut ur bråten först (man hinner höja vapnet), sedan rusar den
	z["bump_t"] = 1.6 # bråten den slog igenom flyger framför den: snubbla inte på den direkt
	z["burst_at"] = _clock
	z["groan_t"] = 2.5
	rig.set("rage", 1.0)
	rig.call("set_anim", "shamble", float(z["speed"]) * 1.6)
	_log("BURST zombie/%d" % zombies.find(z))


## Dörrblad framför en kropp som går (en zombie, eller skytten längs rutten) knuffas upp innan den är framme:
## ingen går genom en stängd dörr. Låsta dörrar (closed) rör sig inte; dit går ingen väg.
func _open_doors(p: Vector2, dir: Vector2, delta: float, r: float, n: int) -> void:
	var ctx: Object = main.get("ctx") if main != null else null
	if ctx == null or ctx.get("structure") == null:
		return
	for k in n:
		ctx.structure.push_doors(p + dir * (0.3 + 0.36 * float(k)), _floor, r, delta, false)


## Fri väg på golvet mellan två punkter (inga väggar eller höga möbler i knä- till brösthöjd).
## low: en krypare (glider under stolar och bord: bara väggar och det som står tätt vid golvet stoppar).
func _clear(a: Vector2, b: Vector2, low: bool = false) -> bool:
	var ctx: Object = main.get("ctx") if main != null else null
	if ctx == null or ctx.get("structure") == null:
		return true
	return not bool(ctx.structure.call("blocked_line", a, b, _floor + (0.15 if low else 0.9), 0.25 if low else 0.8))


func _step_has(z: Dictionary) -> bool:
	var s0: Dictionary = _steps[_si] if _si < _steps.size() else {}
	for zd: Dictionary in s0.get("encounter", []):
		if String(zd.get("id", "")) == String((z["zd"] as Dictionary).get("id", "?")):
			return true
	return false


func _alert(z: Dictionary) -> void:
	var at: Vector2 = z["pos"]
	z["yaw"] = atan2(_sp.x - at.x, _sp.y - at.y)
	if String(z["start"]) in ["crouch", "feed"]:
		z["start"] = "stand"
		(z["node"] as Node).call("set_anim", "idle", 0.0)


## En sovande zombie går någon annanstans (skymtas) och somnar där igen.
func _wander(z: Dictionary, to: Vector2, dur: float) -> void:
	if not String(z["state"]) in ["dormant", "wander"]:
		return
	z["state"] = "wander"
	z["path"] = [to]
	z["speed"] = (z["pos"] as Vector2).distance_to(to) / maxf(dur, 0.5)
	(z["node"] as Node).call("set_anim", "shamble", float(z["speed"]) * 1.6)


## Ett svagt ljus framför zombien (som när ficklampan fångar den): på skjutbanan måste kameran se kulhålen i den
## (färgguiden), och i mörka rum syns den annars inte.
## Skrämseln: en mörk zombie ("dark": true i mötet) har inget eget ljus, man ser den knappt i gången. När den är
## "dark_m" nära (4 m) tänds ljuset på den på en gång, med ett skrik och ett ryck i bilden.
func _dark_step(z: Dictionary) -> void:
	var zd: Dictionary = z["zd"]
	if not bool(zd.get("dark", false)) or bool(z.get("lit", false)) or not String(z["state"]) in ACTIVE:
		return
	if (z["pos"] as Vector2).distance_to(_sp) > float(zd.get("dark_m", 4.0)):
		return
	z["lit"] = true
	var rig: Node3D = z["node"]
	_light(rig)
	var lt := rig.get_node_or_null("ZombieLight") as OmniLight3D
	if lt != null:
		lt.light_energy *= 1.4
	_sfx("sting", "near", 2.0)
	_sfx("roar", z["pos"], 2.0, 1.6)
	_shake = maxf(_shake, 0.25)
	_log("JUMPSCARE zombie/%d" % zombies.find(z))


## Zombieljuset (skjutbanans kamera ska se kulhålen) ska se ut som ficklampan som fångar dem, inte som en egen lampa
## (Jimmy 31/12): det sitter mellan zombien och kameran, nära kroppen, med kort räckvidd och brant avtagande, så
## att golvet och väggarna runt den inte får en ljuspöl som följer med.
func _zlight_step() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	for z: Dictionary in zombies:
		var rig: Node3D = z["node"]
		if not is_instance_valid(rig):
			continue
		var l := rig.get_node_or_null("ZombieLight") as OmniLight3D
		if l == null:
			continue
		var hy := 0.6 if l.has_meta("crawl") else 1.3
		var c := rig.global_position + Vector3(0, hy, 0)
		var tw := cp - c
		tw.y *= 0.3
		if tw.length() < 0.05:
			continue
		l.global_position = c + tw.normalized() * minf(0.85, tw.length() * 0.5)


func _light(rig: Node3D) -> void:
	var e := float(data.get("zombie_light", 0.9))
	if e <= 0.0:
		return
	var l := OmniLight3D.new()
	l.name = "ZombieLight"
	l.position = Vector3(0, 1.3, 0.85)
	l.omni_range = 2.0
	l.omni_attenuation = 2.2
	l.light_energy = e
	l.light_color = Color(0.9, 0.94, 1.0)
	l.shadow_enabled = false
	rig.add_child(l)


func _alive(z: Dictionary) -> bool:
	return String(z["state"]) != "down" and is_instance_valid(z["node"])


func _zstep(z: Dictionary, delta: float) -> void:
	var rig: Node3D = z["node"]
	if String(z["state"]) == "spot" and float(z.get("v", 0.0)) > 0.01:
		# har sett skytten och stannar: ett par steg till medan den bromsar (1/1: tvärstopp på en bild)
		var sv := move_toward(float(z["v"]), 0.0, 5.0 * delta)
		z["v"] = sv
		var sf: Vector2 = z.get("vdir", Vector2(sin(float(z["yaw"])), cos(float(z["yaw"]))))
		var sp0: Vector2 = z["pos"]
		z["pos"] = _wall_slide(z, sp0, sp0 + sf * sv * delta)
	elif not String(z["state"]) in ["walk", "crawl"]:
		z["v"] = 0.0 # står (eller rör sig på annat sätt): nästa gång den går börjar den från stillastående
	match String(z["state"]):
		"dormant":
			_idle_wander(z, delta)
		"wander":
			var wto: Vector2 = (z["path"] as Array)[0]
			var wv := wto - (z["pos"] as Vector2)
			# kommer igång och bromsar in (1/1: full fart på första bilden och tvärstopp)
			var wsp := minf(float(z["speed"]), sqrt(2.0 * 2.0 * wv.length())) # (codex 1/1: +0,05 gav tvärstopp)
			wsp = move_toward(float(z.get("wv", 0.0)), wsp, 2.0 * delta)
			z["wv"] = wsp
			rig.set("speed", maxf(wsp, 0.2) * 1.6)
			var ws := wsp * delta
			if wv.length() <= maxf(ws, 0.002):
				z["pos"] = wto
				z["state"] = "dormant"
				z["wv"] = 0.0
				rig.call("set_anim", "idle", 0.0)
			else:
				z["pos"] = (z["pos"] as Vector2) + wv.normalized() * ws
				_zturn(z, atan2(wv.x, wv.y), 2.5, delta)
		"warn":
			z["t"] = float(z["t"]) - delta
			if String(rig.get("zanim")) == "shamble":
				# (1/1: väcktes medan den gick omkring: gick på stället, som på ett löpband, tills den fick gå)
				rig.call("set_anim", "idle", 0.0)
			if float(z["t"]) <= 0.0:
				_sfx("sting", "near", -12.0)
				match String(z["start"]):
					"crouch":
						rig.call("set_anim", "crouch", 0.0)
						z["state"] = "rise"
						z["t"] = 1.2
					"feed":
						# slutar äta: lyfter huvudet mot en och vrålar, reser sig, kommer
						rig.call("set_anim", "crouch", 0.0)
						if rig.has_method("roar"):
							rig.call("roar")
						_sfx("roar", z["pos"], 3.0, 1.0)
						z["spotted"] = true
						z["state"] = "rise"
						z["t"] = 1.5
					"crawl":
						_start_crawl(z, false)
					"lunge":
						# låg som ett lik bredvid vägen: kastar sig fram på armarna med ett vrål, snabbare än en krypare
						_start_crawl(z, false)
						z["speed"] = float(z["speed"]) * float((z["zd"] as Dictionary).get("lunge_k", 1.6))
						_sfx("roar", z["pos"], 4.0, 1.4)
						_cue("first_charge")
						_log("LUNGE zombie/%d" % zombies.find(z))
					"burst":
						_burst(z)
					_:
						z["state"] = "walk"
						rig.call("set_anim", "shamble", float(z["speed"]) * 1.6)
		"rise":
			z["t"] = float(z["t"]) - delta
			if float(z["t"]) <= 0.0:
				z["state"] = "walk"
				rig.call("set_anim", "shamble", float(z["speed"]) * 1.6)
		"spot":
			# vrålar mot skytten (står kvar, vänder sig mot en); sedan går den fortare, ivrig (rasar sista biten)
			z["t"] = float(z["t"]) - delta
			var tv := _sp - (z["pos"] as Vector2)
			_zturn(z, atan2(tv.x, tv.y), 3.5, delta)
			if float(z["t"]) <= 0.0:
				z["state"] = "walk"
				z["speed"] = minf(float(z["speed"]) * 1.35, RUN_MAX)
				rig.set("rage", maxf(float(rig.get("rage")), 0.45))
				rig.call("set_anim", "shamble", float(z["speed"]) * 1.6)
		"cgrab":
			pass # håller en medföljare (companions.gd räknar tiden)
		"walk", "crawl":
			var vic := String(z.get("victim", "player"))
			if vic != "player" and (z["path"] as Array).size() <= 1:
				if _co.alive(vic):
					var cp: Vector2 = _co.pos_of(vic)
					# vid hennes sida (sett från skytten), inte bakom henne: skottlinjen mot zombien ska vara fri
					var side := (cp - _sp).normalized().orthogonal()
					if side.dot((z["pos"] as Vector2) - cp) < 0.0:
						side = -side
					z["target"] = cp + side * 0.6
					z["path"] = [z["target"]]
				else:
					z["victim"] = "player"
			if bool(z.get("chase", false)):
				# jagar: målet följer skytten (som står still och vänder sig mot den)
				z["target"] = _sp + ((z["pos"] as Vector2) - _sp).normalized() * float(data.get("grab_m", 0.9))
				z["path"] = [z["target"]]
			var left := _left(z)
			z["calm_t"] = maxf(0.0, float(z.get("calm_t", 0.0)) - delta)
			# ser skytten (fri sikt, nära, inte redan rasande): stannar, vänder sig mot en och vrålar, sedan kommer den
			if String(z["state"]) == "walk" and not bool(z.get("charged", false)) and not bool(z.get("spotted", false)) \
					and left > CHARGE_M + 0.8 and (z["pos"] as Vector2).distance_to(_sp) < SPOT_M and _clear(z["pos"], _sp) \
					and float(z["calm_t"]) <= 0.0 and _vault_t(z) < 0.0:
				z["spotted"] = true
				z["state"] = "spot"
				z["t"] = SPOT_S
				rig.call("set_anim", "idle", 0.0)
				if rig.has_method("roar"):
					rig.call("roar")
				_sfx("roar", z["pos"], 3.0, 1.6)
				z["groan_t"] = 2.5
				_log("SPOT zombie/%d %.1f m" % [zombies.find(z), (z["pos"] as Vector2).distance_to(_sp)])
				# (codex 1/1) bromsningen börjar redan nu, annars stod den still en bild och gled sedan igen
				var sv0 := move_toward(float(z.get("v", 0.0)), 0.0, 5.0 * delta)
				z["v"] = sv0
				var sd0: Vector2 = z.get("vdir", Vector2(sin(float(z["yaw"])), cos(float(z["yaw"]))))
				z["pos"] = _wall_slide(z, z["pos"] as Vector2, (z["pos"] as Vector2) + sd0 * sv0 * delta)
				_placez(z)
				return
			if String(z["state"]) == "walk" and not bool(z.get("charged", false)) and left < CHARGE_M and float(z["calm_t"]) <= 0.0:
				z["charged"] = true
				z["base_speed"] = float(z["speed"])
				z["speed"] = minf(float(z["speed"]) * CHARGE_X, RUN_MAX)
				rig.call("set_anim", "shamble", float(z["speed"]) * 1.6)
				rig.set("rage", 1.0)
				_sfx("roar", z["pos"], 2.0, 1.6)
				z["groan_t"] = 2.5
			if String(z["state"]) == "walk":
				_zbump(z, delta)
				if String(z["state"]) != "walk":
					_placez(z)
					return
			var path: Array = z["path"]
			var target: Vector2 = path[0] if not path.is_empty() else z["target"]
			var pos: Vector2 = z["pos"]
			var to := target - pos
			var gs := float(rig.call("gait_speed")) if rig.has_method("gait_speed") and String(z["state"]) in ["walk", "crawl"] else 1.0
			z["slow_t"] = maxf(0.0, float(z.get("slow_t", 0.0)) - delta)
			# farten byggs upp och tas ner (1/1: förut från stilla till full fart på en bild, från vrålet rakt in i
			# rusningen; fötterna följer den verkliga farten)
			var vt := float(z["speed"]) * (0.45 if float(z["slow_t"]) > 0.0 else 1.0)
			var zv := move_toward(float(z.get("v", 0.0)), vt, (3.5 if vt > float(z.get("v", 0.0)) else 8.0) * delta)
			z["v"] = zv
			rig.set("speed", zv * 1.6)
			# i en sväng saktar den in (går inte i sidled medan kroppen vänder)
			var fd := wrapf(atan2(to.x, to.y) - float(z["yaw"]), -PI, PI) if to.length() > 0.01 else 0.0
			var step := zv * delta * gs * lerpf(0.4, 1.0, clampf(cos(fd), 0.0, 1.0))
			var vt0 := _vault_t(z)
			if vt0 >= 0.0:
				step *= 0.5 # över bröstningen: långsammare (klättrar), sedan rusar den igen
			# på bröstningen: hukar och kravlar över (1/1: gick med gångklippet i luften), sedan springer den igen
			if z.has("vault") and String(z["state"]) == "walk":
				var on_sill := vt0 > 0.12 and vt0 < 0.78
				if on_sill and String(rig.get("zanim")) != "crouch":
					rig.call("set_anim", "crouch", 0.0)
				elif not on_sill and String(rig.get("zanim")) == "crouch":
					rig.call("set_anim", "shamble", float(z["speed"]) * 1.6)
			if to.length() <= step:
				z["pos"] = target
				if path.size() > 1:
					path.pop_front()
				elif String(z.get("victim", "player")) != "player" and _co.alive(String(z["victim"])) and not bool(z.get("chase", false)) \
						and (z["pos"] as Vector2).distance_to(_co.pos_of(String(z["victim"]))) < 1.4 \
						and absf(float(z.get("y", _floor)) - float(_co.get_c(String(z["victim"])).get("y", _floor))) < 1.2:
					_co.grab(String(z["victim"]), z)
					_placez(z)
					return
				elif bool(data.get("floors", false)) and absf(float(z.get("y", _floor)) - _floor) > 1.2:
					pass # (banor med våningar) en våning över eller under: når inte igenom bjälklaget
				elif _clock - _last_grab >= GRAB_GRACE_S:
					_grab(z)
				# (annars: precis greppad av en annan, den här står kvar ett ögonblick: två grepp på under en
				# sekund tog två liv utan att man hann göra något)
			else:
				z["pos"] = _wall_slide(z, pos, pos + to.normalized() * step)
				z["vdir"] = to.normalized() # (gångriktningen: bromsningen och fallet fortsätter åt det hållet)
				_zturn(z, atan2(to.x, to.y), 3.0, delta)
				_open_doors(z["pos"], to.normalized(), delta, 0.32, 3)
		"tear":
			# river plankor: ett ryck i taget, mot sig (bitarna flyger in på dess sida), grymtar mellan rycken
			z["t"] = float(z["t"]) - delta
			if z.has("tear_pos"):
				# kliver fram till plankorna och vänder sig mot dem (mjukt)
				var tto := (z["tear_pos"] as Vector2) - (z["pos"] as Vector2)
				var tvv := (z.get("tear_vv", Vector2.ZERO) as Vector2).move_toward((tto * 6.0).limit_length(1.2), 8.0 * delta)
				z["tear_vv"] = tvv
				z["pos"] = _wall_slide(z, z["pos"] as Vector2, (z["pos"] as Vector2) + tvv * delta)
				_zturn(z, float(z["tear_yaw"]), 4.0, delta)
			z["tear_next"] = float(z["tear_next"]) - delta
			var tzd: Dictionary = z["zd"]
			var bp := _v2(tzd.get("burst", [(z["pos"] as Vector2).x, (z["pos"] as Vector2).y]))
			if float(z["tear_next"]) <= 0.0:
				var k := int(z["tear_k"])
				z["tear_k"] = k + 1
				z["tear_next"] = 0.42
				var across := Vector2(cos(float(z["yaw"])), -sin(float(z["yaw"])))
				var pull := ((z["pos"] as Vector2) - bp).normalized()
				# slåarna först (de håller plankorna), sedan plankorna emellan, växelvis åt sidorna
				var xo := [0.0, -0.25, 0.25, -0.1, 0.15, -0.3, 0.3, 0.05][k % 8] as float
				var yy := [1.0, 1.55, 0.42, 1.3, 0.7, 1.75, 1.0, 0.42][k % 8] as float
				var p := bp + across * xo
				if brk != null and brk.has_method("impact"):
					brk.call("impact", Vector3(p.x, _floor + yy, p.y) - Vector3(pull.x, 0.0, pull.y) * 0.08,
						Vector3(pull.x, 0.1, pull.y).normalized(), 500.0, 3.0, "scare")
				_sfx("tear", p, -3.0, yy)
				if k % 2 == 1:
					_sfx("strain", z["pos"], -2.0, 1.5)
				if rig.has_method("stagger"):
					rig.call("stagger")
			if float(z["t"]) <= 0.0:
				z["torn"] = true
				_burst(z)
		"trip":
			# ramlade över något: ligger, tar sig upp på knä och reser sig, rusar vidare
			z["t"] = float(z["t"]) - delta
			var tv0 := float(z.get("trip_v", 0.0))
			if tv0 > 0.01:
				# farten den hade bär kroppen framåt i fallet (ca en halv meter i rusning), avtar
				var fw: Vector2 = z.get("vdir", Vector2(sin(float(z["yaw"])), cos(float(z["yaw"]))))
				var p0: Vector2 = z["pos"]
				z["pos"] = _wall_slide(z, p0, p0 + fw * tv0 * delta)
				z["trip_v"] = tv0 * exp(-5.0 * delta)
			if float(z["t"]) <= 0.55 and not bool(z.get("kneel", false)):
				z["kneel"] = true
				rig.call("set_anim", "crouch", 0.0)
			if float(z["t"]) <= 0.0:
				z["kneel"] = false
				z["state"] = "walk"
				rig.call("set_anim", "shamble", float(z["speed"]) * 1.6)
				_sfx("roar", z["pos"], 0.0, 1.4)
		"grab":
			z["t"] = float(z["t"]) - delta
			if float(z["t"]) <= 0.0:
				# släpper och raglar bakåt (en knuff som avtar, ingen teleport), kommer igen. Bort från skytten (inte i
				# blickens riktning: den kan ha kommit från sidan); en krypare längre, så att den syns i bilden igen
				# (vid fötterna ligger den under bildkanten)
				if float(data.get("rewind_s", 0.0)) > 0.0 and _state == "play" and lives > 0:
					_rewind_start(z)
					return
				var away := ((z["pos"] as Vector2) - _sp).normalized()
				if away.length() < 0.5:
					away = _dir
				z["push"] = away * (7.5 if bool(z.get("crawling", false)) else 4.5)
				z["state"] = "reel"
				z["t"] = 1.3
				if rig.has_method("stagger"):
					rig.call("stagger")
		"reel":
			z["t"] = float(z["t"]) - delta
			if float(z["t"]) <= 0.0:
				z["path"] = [z["target"]]
				z["charged"] = false
				z["calm_t"] = 2.6 # rusar inte igen på en gång
				z["state"] = "crawl" if bool(z.get("crawling", false)) else "walk"
				if z.has("base_speed"):
					z["speed"] = float(z["base_speed"])
				z["slow_t"] = 1.2 # samlar sig: kommer långsamt först (man hinner skjuta), rusar sedan igen
				rig.set("rage", 0.0)
				rig.call("set_anim", "crawl" if z["state"] == "crawl" else "shamble", float(z["speed"]) * 1.6)
	# knuffar (kroppsträff, greppet släpper): en fart som avtar, så att zombien glider bakåt i stället för att hoppa
	var pv: Vector2 = z.get("push", Vector2.ZERO)
	if pv.length() > 0.01:
		var np: Vector2 = (z["pos"] as Vector2) + pv * delta
		if _clear(z["pos"], np + pv.normalized() * 0.25, String(z["state"]) in ["crawl", "trip"] or bool(z.get("crawling", false))):
			z["pos"] = np
			z["push"] = pv * exp(-3.0 * delta)
		else:
			z["push"] = Vector2.ZERO # mot väggen: stannar där, går inte in i den
			_log("PUSH_BLOCKED zombie/%d" % zombies.find(z))
	_placez(z)


## Ingen går in i en vägg: en zombie som stod fri glider längs väggen i stället för in i den (riktiga väggar, inte
## möbler; inte genom fönstret, där klättrar den). Stod den redan i en vägg (en rutt genom en öppning) rörs den inte.
func _wall_slide(z: Dictionary, from: Vector2, to: Vector2) -> Vector2:
	var ctx: Object = main.get("ctx") if main != null else null
	if ctx == null or ctx.get("structure") == null or _vault_t(z) >= 0.0:
		return to
	var r := 0.22
	if ctx.structure.call("push_out", from, _floor, r, 1.6, 0.08).distance_to(from) > 0.005:
		return to
	var q: Vector2 = ctx.structure.call("push_out", to, _floor, r, 1.6, 0.08)
	if q.distance_to(to) > 0.005 and not bool(z.get("slid", false)):
		z["slid"] = true
		_log("WALL_SLIDE zombie/%d %.2f" % [zombies.find(z), q.distance_to(to)])
	return q


## Hur långt zombien har kvar längs sin väg.
func _left(z: Dictionary) -> float:
	var d := 0.0
	var prev: Vector2 = z["pos"]
	for p: Vector2 in z["path"]:
		d += prev.distance_to(p)
		prev = p
	return d


## Zombien går rakt på småmöbler och skräp (stolar, lådor, bråte): knuffar undan dem och tappar farten en stund;
## i full rusning kan den ramla över dem (trip) och resa sig igen.
## Det zombien inte klättrar över (byggnadens väggar, dörrar och karmar: vägen går genom dem ändå).
const RUN_MAX := 3.0 # m/s: så fort springer en zombie som mest (rusningen och bakhållet)
const NO_CLIMB := ["", "building_shell", "door", "plank_door", "floor_hatch"]


func _zbump(z: Dictionary, delta: float) -> void:
	z["bump_t"] = float(z.get("bump_t", 0.0)) - delta
	if float(z["bump_t"]) > 0.0 or brk == null or not brk.has_method("entity_at"):
		return
	z["bump_t"] = 0.12
	var p: Vector2 = z["pos"]
	var yaw := float(z["yaw"])
	var d3 := Vector3(sin(yaw), 0.0, cos(yaw))
	var bumped: Dictionary = z.get("bumped", {})
	for h: float in [0.15, 0.5]:
		var hit: Dictionary = brk.call("entity_at", Vector3(p.x, _floor + h, p.y), d3, 0.45)
		var id := String(hit.get("entity", ""))
		var hk := String(hit.get("kind", ""))
		if id == "" or bumped.has(id) or hk in NO_CLIMB:
			continue
		if not _kickable(hk):
			# något stort i vägen (ett skåp som vält, en bänk): klättrar över, långsamt och stapplande
			bumped[id] = true
			z["bumped"] = bumped
			z["slow_t"] = 1.4
			var r0: Node3D = z["node"]
			if r0.has_method("stagger"):
				r0.call("stagger")
			_log("CLIMB zombie/%d %s" % [zombies.find(z), id])
			return
		bumped[id] = true
		z["bumped"] = bumped
		var fast := bool(z.get("charged", false))
		brk.call("impact", hit["pos"] as Vector3, (d3 + Vector3.UP * 0.2).normalized(), 60.0 if fast else 35.0, 9.0 if fast else 6.0, "kick")
		var rig: Node3D = z["node"]
		var zi := zombies.find(z)
		if fast and _roll(zi, bumped.size(), 17) < 0.45:
			z["state"] = "trip"
			z["t"] = 1.5
			z["push"] = Vector2(d3.x, d3.z) * 1.6
			rig.call("set_anim", "lie", 0.0)
			_sfx("fall", p, -2.0, 0.1)
			_log("TRIP zombie/%d over %s" % [zi, id])
		else:
			z["slow_t"] = 0.5
			if rig.has_method("stagger"):
				rig.call("stagger")
			_log("BUMP zombie/%d %s" % [zi, id])
		return


const GRAB_GRACE_S := 2.5
var _last_grab := -100.0


func _grab(z: Dictionary) -> void:
	_last_grab = _clock
	var rig: Node3D = z["node"]
	z["crawling"] = String(z["state"]) == "crawl"
	z["state"] = "grab"
	_cue("grabbed")
	z["t"] = 1.1
	z["grabbed"] = true
	rig.call("set_anim", "grab", 0.0)
	_sfx("groan", z["pos"], 0.0, 1.6)
	_sfx("grab", "near", -2.0)
	lives -= 1
	_log("GRAB lives %d" % lives)
	_hurt()
	if lives <= 0:
		_finish(false, data.get("lost", {}))


## Bakåtspolningen (Jimmy 30/12): blir man biten blir bilden ett VHS-band som spolas bakåt (rewind-ikonen uppe till
## höger), och allt hoppar tillbaka game_data.rewind_s sekunder: zombierna glider baklänges dit de var, kameran också
## om den gick på samma sträcka då (annars står den kvar). Livet är förlorat ändå. Rutten (stegen) spolas inte om.
func _snap_step(delta: float) -> void:
	if float(data.get("rewind_s", 0.0)) <= 0.0:
		return
	_snap_t -= delta
	if _snap_t > 0.0:
		return
	_snap_t = 0.1
	var zs := {}
	for i: int in zombies.size():
		var z: Dictionary = zombies[i]
		if _alive(z):
			zs[i] = [z["pos"], float(z["yaw"])]
	_snaps.append([_clock, _sp, _dir, _si, _go_i, _step_t, zs])
	var keep := float(data.get("rewind_s", 4.0)) + 3.0
	while _snaps.size() > 2 and _clock - float(_snaps[0][0]) > keep:
		_snaps.pop_front()


func _rewind_start(z: Dictionary) -> void:
	var back := float(data.get("rewind_s", 4.0))
	# till: bilden före greppet (greppet tog 1,1 s) och back sekunder till
	var want := _clock - 1.1 - back
	var k := 0
	for i: int in _snaps.size():
		if float(_snaps[i][0]) <= want:
			k = i
	if _snaps.is_empty():
		return
	var to: Array = _snaps[k]
	var same := int(to[3]) == _si
	_rw = {"t": 0.0, "dur": 1.2, "from_i": _snaps.size() - 1, "to_i": k, "cam": same, "z": zombies.find(z)}
	z["state"] = "rewind"
	_state = "rewind"
	_shake = 0.0
	_rw_fx.visible = true
	_rw_icon.visible = true
	_rw_mat.set_shader_parameter("seed", float(int(_clock * 10.0) % 1000))
	_log("REWIND %.1f s (kameran %s)" % [_clock - float(to[0]), "med" if same else "står"])


func _rewind_step(delta: float) -> void:
	_rw["t"] = float(_rw["t"]) + delta
	var u := clampf(float(_rw["t"]) / float(_rw["dur"]), 0.0, 1.0)
	# snabbspolning: snabbare i mitten, som ett band som tar fart och bromsar
	var f := smoothstep(0.0, 1.0, u)
	var a: int = _rw["from_i"]
	var b: int = _rw["to_i"]
	var x := lerpf(float(a), float(b), f)
	var i0 := int(floor(x))
	var i1 := mini(i0 + 1, _snaps.size() - 1)
	var w := x - float(i0)
	var s0: Array = _snaps[i0]
	var s1: Array = _snaps[i1]
	if bool(_rw["cam"]):
		_sp = (s0[1] as Vector2).lerp(s1[1], w)
		_dir = (s0[2] as Vector2).lerp(s1[2], w).normalized()
	var z0: Dictionary = s0[6]
	var z1: Dictionary = s1[6]
	for zi: Variant in z0:
		if not z1.has(zi) or int(zi) >= zombies.size():
			continue
		var z: Dictionary = zombies[int(zi)]
		if not _alive(z):
			continue
		z["pos"] = (z0[zi][0] as Vector2).lerp(z1[zi][0], w)
		z["yaw"] = lerp_angle(float(z0[zi][1]), float(z1[zi][1]), w)
		_placez(z)
	_place_camera(delta)
	_rw_mat.set_shader_parameter("on", 1.0)
	_rw_icon.modulate.a = 1.0 if fmod(float(_rw["t"]), 0.5) < 0.32 else 0.35
	if u < 1.0:
		return
	var to: Array = _snaps[b]
	if bool(_rw["cam"]):
		_go_i = int(to[4])
		_step_t = float(to[5])
		_spd = 0.0
		_wv = 0.0
	var zi2: int = _rw["z"]
	if zi2 >= 0 and zi2 < zombies.size():
		var zg: Dictionary = zombies[zi2]
		zg["path"] = [zg["target"]]
		zg["charged"] = false
		zg["calm_t"] = 2.6
		zg["state"] = "crawl" if bool(zg.get("crawling", false)) else "walk"
		if zg.has("base_speed"):
			zg["speed"] = float(zg["base_speed"])
		# (1/1: riggen stod kvar i greppet: den gled fram med armarna uppe och benen stilla efter varje bett)
		var zr: Node3D = zg["node"]
		zr.call("set_anim", "crawl" if bool(zg.get("crawling", false)) else "shamble", float(zg["speed"]) * 1.6)
		zr.set("rage", 0.0)
		zg["v"] = 0.0
	# historiken efter målet gäller inte längre
	_snaps.resize(b + 1)
	_rw = {}
	_last_grab = _clock # (andrummet räknas från när man kan skjuta igen, inte från greppet)
	_rw_fx.visible = false
	_rw_icon.visible = false
	_state = "play"
	_seen_ago = 9.0
	_log("REWIND_END")


func _placez(z: Dictionary) -> void:
	var rig: Node3D = z["node"]
	var p: Vector2 = z["pos"]
	var vt := _vault_t(z)
	var vy := 0.0
	if vt >= 0.0:
		# genom fönstret: upp på bröstningen, framåtlutad, och ned på insidan
		# (1/1: pow(sin, 0,6) lyfte den en tredjedel av höjden på första tjugondelen: ett hopp upp; nu klättrar
		# den upp, över och ner)
		vy = (float((z["vault"] as Array)[2]) + 0.05) * smoothstep(0.0, 0.42, vt) * (1.0 - smoothstep(0.62, 1.0, vt))
		rig.rotation.x = 0.45 * sin(PI * vt)
	elif z.has("vault"):
		rig.rotation.x = 0.0
	var zy := _floor
	if bool(data.get("floors", false)):
		zy = _ground_y(p, float(z.get("y", _floor)))
		z["y"] = zy
	rig.position = Vector3(p.x, zy + vy, p.y)
	rig.rotation.y = float(z["yaw"])
	# greppet: kastar sig fram mot en (ansiktet fyller bilden), drar sig tillbaka när den släpper
	if String(z["state"]) == "grab" and not bool(z.get("crawling", false)):
		var lt := 1.1 - float(z["t"])
		var lg := 0.45 * smoothstep(0.0, 0.18, lt) * (1.0 - smoothstep(0.8, 1.1, lt))
		var tc := (_sp - p).normalized()
		rig.position += Vector3(tc.x, 0.0, tc.y) * lg


## Var i fönsterhoppet zombien är (0..1 längs bröstningen), -1 = inte i fönstret.
func _vault_t(z: Dictionary) -> float:
	if not z.has("vault"):
		return -1.0
	var v: Array = z["vault"]
	var a: Vector2 = v[0]
	var ab: Vector2 = (v[1] as Vector2) - a
	var t := ((z["pos"] as Vector2) - a).dot(ab) / maxf(ab.length_squared(), 0.0001)
	if t < 0.0 or t > 1.0:
		return -1.0
	return t


## Syns punkten från kameran (inget fast emellan: väggar, möbler)? Glas och papp räknas som skymmande också.
func _seen(from: Vector3, to: Vector3) -> bool:
	if brk == null or not brk.has_method("pick"):
		return true
	var d := from.distance_to(to)
	# strålen börjar en bit framför ögat: står kameran tätt intill en vägg eller ett rör (kulvertens hörn) träffar
	# den annars ytan den står i (avstånd 0) och allt räknas som skymt
	var dir := (to - from) / maxf(d, 0.001)
	var skip := minf(0.3, d * 0.5)
	var h: Dictionary = brk.call("pick", from + dir * skip, dir, d - skip)
	var ok := h.is_empty() or from.distance_to(h["pos"] as Vector3) > d - 0.35
	if not ok and OS.has_environment("NR_SEEN_LOG"):
		var mi: Node = h.get("mi")
		_log("BLOCKED by %s at %.2f of %.2f" % [str(mi.get_path()) if mi != null else "?", from.distance_to(h["pos"] as Vector3), d])
	return ok


const REGIONS_BUDGET_US := 2000


var _region_ids: Array = []   # (2/1) zombierna i senaste REGIONS (synliga mål, skymda borträknade): för zombie_assist


func regions() -> Array:
	var t_us := Time.get_ticks_usec()
	var out := _regions()
	_region_ids = []
	for r: Variant in out:
		if r is Array and String(r[0]).begins_with("zombie/"):
			_region_ids.append(int(String(r[0]).trim_prefix("zombie/")))
	var ms := (Time.get_ticks_usec() - t_us) / 1000.0
	if ms > 8.0:
		_log("TIME regions %.1f ms" % ms)
	return out


func _regions() -> Array:
	var out: Array = []
	if _state != "play":
		return out
	_vis_turn += 1
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return out
	var vr := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	if not _intro.is_empty():
		# introt: hela bilden är helikoptern (kabinen runt en, dörrkarmen, rotorn) eller mörkret där nere: värdens
		# objektfråga ska skicka varje skott som HIT, så att _heli_shot avgör (annars blir det MISS och piloten
		# märker aldrig att man skjuter)
		out.append(["helikopter", vr])
		return out
	# första varvet: zombierna i bild och deras boxar; vilka som behöver en ny synlighetskontroll
	var on: Array = []      # [i, box]
	var need: Array = []    # [prioritet, i, box]: lägre först
	var cp := cam.global_position
	for i: int in zombies.size():
		var z: Dictionary = zombies[i]
		if not _alive(z) or not (z["node"] as Node3D).visible or not (z["node"] as Node).has_method("hit_segments"):
			continue
		var box := AABB()
		var first := true
		for seg: Array in (z["node"] as Node).call("hit_segments"):
			for p: Vector3 in [seg[0], seg[1]]:
				var b := AABB(p - Vector3.ONE * float(seg[2]), Vector3.ONE * 2.0 * float(seg[2]))
				box = b if first else box.merge(b)
				first = false
		if first or cam.is_position_behind(box.get_center()):
			continue
		if not vr.grow(40.0).has_point(cam.unproject_position(box.get_center())):
			continue
		on.append([i, box])
		# en ny i bild, en som anfaller men räknades som skymd (kommer fram bakom en vägg), och den vars tur det är
		# (alla i tur och ordning). Närmast först, anfallare före resten (codex: en anfallare fick annars vänta ett
		# helt varv på sin tur, och skjutbanan räknade en träff i den som bom)
		var d := cp.distance_to(box.get_center())
		var active := String(z["state"]) in ACTIVE
		if not z.has("seen"):
			need.append([d, i, box])
		elif not bool(z["seen"]) and active:
			need.append([d, i, box])
		elif i == _vis_turn % zombies.size():
			need.append([d + 100.0, i, box])
	if not _block.is_empty():
		# vägspärren (steget "block") är också ett mål: värdens hålsökning (och provboten) letar där
		var ba := _v2(_block["at"])
		var bp := Vector3(ba.x, _floor + float(_block.get("y", 1.0)), ba.y)
		if not cam.is_position_behind(bp):
			var c2 := cam.unproject_position(bp)
			var px := clampf(900.0 / maxf(cp.distance_to(bp), 1.0), 16.0, 160.0) * vr.size.y / 600.0
			var br := Rect2(c2 - Vector2.ONE * px * 0.5, Vector2.ONE * px).intersection(vr)
			if br.size.x >= 1.0 and br.size.y >= 1.0:
				out.append(["block", br])
	need.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	# andra varvet: strålarna, inom budgeten (en stråle genom skolan tar ca 1-7 ms); de som inte hinns med tas nästa
	# anrop (en ny räknas inte som synlig förrän den kontrollerats)
	var t0 := Time.get_ticks_usec()
	for nd: Array in need:
		if Time.get_ticks_usec() - t0 >= REGIONS_BUDGET_US:
			break
		var z: Dictionary = zombies[int(nd[1])]
		var box: AABB = nd[2]
		# mitten först; en krypare har mitten nära golvet bakom bråte: syns huvudet eller ryggen räknas den också
		var segs: Array = (z["node"] as Node).call("hit_segments")
		var top := box.get_center() + Vector3.UP * box.size.y * 0.4
		z["seen"] = _seen(cp, box.get_center()) or _seen(cp, (segs[0][1] as Vector3)) or _seen(cp, top)
	for ob: Array in on:
		var i := int(ob[0])
		var box: AABB = ob[1]
		if not bool((zombies[i] as Dictionary).get("seen", false)):
			continue
		var r := Rect2()
		for k: int in 8:
			var sp := cam.unproject_position(box.get_endpoint(k))
			r = Rect2(sp, Vector2.ZERO) if k == 0 else r.expand(sp)
		r = r.intersection(vr)
		if r.size.x >= 1.0 and r.size.y >= 1.0:
			out.append(["zombie/%d" % i, r])
	return out


func _remember(z: Dictionary) -> void:
	if not is_instance_valid(z["node"]):
		return
	var h: Array = z["hist"]
	h.append([_clock, (z["node"] as Node).call("hit_segments")])
	while h.size() > 2 and _clock - float(h[0][0]) > HIST_S:
		h.pop_front()


func _segs_at(z: Dictionary, age_s: float) -> Array:
	var h: Array = z["hist"]
	if age_s <= 0.0 or h.is_empty():
		return (z["node"] as Node).call("hit_segments")
	var want := _clock - age_s
	var k := 0
	for i: int in range(h.size() - 1, -1, -1):
		if float(h[i][0]) <= want:
			k = i
			break
	var a: Array = h[k][1]
	if k + 1 >= h.size() or float(h[k][0]) > want:
		return a
	var b: Array = h[k + 1][1]
	if a.size() != b.size():
		return b
	var f := clampf((want - float(h[k][0])) / maxf(float(h[k + 1][0]) - float(h[k][0]), 1e-6), 0.0, 1.0)
	var out: Array = []
	for i: int in a.size():
		out.append([(a[i][0] as Vector3).lerp(b[i][0], f), (a[i][1] as Vector3).lerp(b[i][1], f), a[i][2], a[i][3]])
	return out


## Slutet: inga poäng eller siffror i bilden, bara slutets radiomeddelande (end: {"text", "voice"}; game_data.lost).
func _finish(won: bool, msg: Dictionary) -> void:
	if _state == "done" or _state == "over":
		return
	_state = "done" if won else "over"
	_end_clock = _clock
	_log("MOTION hard %d stutter %d" % [_mv_stops, _mv_flips])
	_log("END %s killed %d heads %d hits %d shots %d lives %d" % ["won" if won else "lost", killed, heads, hits, shots, lives])
	if not _run.is_empty():
		for k: String in ["shots", "hits", "heads", "killed"]:
			_run[k] = int(_run[k]) + int(get(k))
		_run["broken"] = int(_run["broken"]) + _broken.size()
		_run["time"] = float(_run["time"]) + (_clock - _lvl_clock0)
		_broken = {}
	_meter.visible = false
	for z: Dictionary in zombies:
		if _alive(z):
			(z["node"] as Node).call("set_anim", "idle", 0.0)
	var said := 0.0
	if msg.has("endings"):
		# slutet efter vilka som kom fram (companions.gd ending_key): alla, emma, mamma, ingen
		var ek: String = _co.ending_key()
		_log("ENDING %s" % ek)
		msg = msg.duplicate()
		msg.merge((msg["endings"] as Dictionary).get(ek, {}) as Dictionary, true)
	if msg.has("text"):
		said = _radio(msg)
	if msg.has("then"):
		# en replik till efter den första (slutet: piloten är tillbaka när Lena öppnat)
		var nx: Dictionary = msg["then"]
		var t2 := _say_len(String(nx.get("voice", "")))
		var tw2 := create_tween()
		tw2.tween_interval(said + 0.5)
		tw2.tween_callback(func() -> void: _radio(nx))
		said += 0.5 + t2
	# slutet syns: bilden tonar ned i svart när repliken är sagd (skjut eller klicka för att börja om)
	var tw := _black.create_tween()
	tw.tween_interval(said + 0.6)
	if bool(msg.get("victory", false)):
		# sista dörren: man går in i mörkret (som dörrarna i Resident Evil), sedan slutkortet
		tw.tween_property(_black, "color:a", 1.0, 1.6)
		tw.tween_interval(0.8)
		tw.tween_callback(_victory_card)
		return
	if bool(msg.get("drop", false)):
		# hoppet ner genom luckan: svart på en gång, en duns där nere
		tw.tween_property(_black, "color:a", 1.0, 0.35)
		tw.tween_callback(func() -> void: _sfx("drop", "near", 0.0))
	else:
		tw.tween_property(_black, "color:a", 1.0, 2.5)
	var levels: Array = _base.get("levels", [])
	if won and bool(msg.get("next", false)) and _level + 1 < levels.size() and main.has_method("load_world"):
		# nästa bana: samma liv, världen byggs medan bilden är svart
		tw.tween_interval(1.2)
		_log("NEXT bana %d om %.1f s" % [_level + 2, said + 2.2])
		tw.tween_callback(func() -> void:
			_log("LEVEL %d %s" % [_level + 2, String((levels[_level + 1] as Dictionary).get("world", ""))])
			_brief_pending = true
			_carry = lives
			_level += 1
			_state = "wait"
			_clear_zombies()
			main.call("load_world", String((levels[_level] as Dictionary).get("world", ""))))


## Slutkortet efter sista banan: DU ÖVERLEVDE!, omgångens siffror, sedan "Grattis, du vann!". (Spelets enda
## siffror: under spelet finns ingen poäng eller träfftext.) Försvinner när spelet börjar om.
func _victory_card() -> void:
	_log("VICTORY shots %d hits %d heads %d killed %d broken %d time %.0f" % [int(_run.get("shots", shots)), int(_run.get("hits", hits)),
		int(_run.get("heads", heads)), int(_run.get("killed", killed)), int(_run.get("broken", 0)), float(_run.get("time", 0.0))])
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	_card = Control.new()
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var vs := get_viewport().get_visible_rect().size
	var title := _label(int(clampf(vs.y * 0.09, 36.0, 96.0)))
	title.text = "DU ÖVERLEVDE!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))
	title.size = Vector2(vs.x, vs.y * 0.14)
	title.position = Vector2(0, vs.y * 0.12)
	title.modulate.a = 0.0
	_card.add_child(title)
	var sh := int(_run.get("shots", shots))
	var hi := int(_run.get("hits", hits))
	var t := int(float(_run.get("time", 0.0)))
	var bitten := maxi(0, int(_run.get("lives0", 3)) - lives)
	var rows: Array = [
		["Tid", "%d:%02d" % [t / 60, t % 60]],
		["Skott", str(sh)],
		["Träffar", "%d  (%d %%)" % [hi, roundi(100.0 * hi / maxf(1.0, sh))]],
		["Huvudskott", str(int(_run.get("heads", heads)))],
		["Zombier som föll", str(int(_run.get("killed", killed)))],
		["Saker du sköt sönder", str(int(_run.get("broken", 0)))],
		["Bett", str(bitten)],
	]
	var fs := int(clampf(vs.y * 0.038, 18.0, 44.0))
	var y0 := vs.y * 0.32
	for i: int in rows.size():
		var l := _label(fs)
		l.text = String(rows[i][0])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.size = Vector2(vs.x * 0.42, fs * 1.4)
		l.position = Vector2(vs.x * 0.05, y0 + i * fs * 1.45)
		l.modulate = Color(0.8, 0.8, 0.78, 0.0)
		var r := _label(fs)
		r.text = String(rows[i][1])
		r.size = Vector2(vs.x * 0.42, fs * 1.4)
		r.position = Vector2(vs.x * 0.53, y0 + i * fs * 1.45)
		r.modulate.a = 0.0
		_card.add_child(l)
		_card.add_child(r)
		var tw := l.create_tween()
		tw.tween_interval(1.4 + 0.35 * i)
		tw.tween_property(l, "modulate:a", 1.0, 0.4)
		var tw2 := r.create_tween()
		tw2.tween_interval(1.5 + 0.35 * i)
		tw2.tween_property(r, "modulate:a", 1.0, 0.4)
	var win := _label(int(clampf(vs.y * 0.06, 26.0, 64.0)))
	win.text = "Grattis, du vann!"
	win.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	win.size = Vector2(vs.x, vs.y * 0.1)
	win.position = Vector2(0, y0 + rows.size() * fs * 1.45 + vs.y * 0.05)
	win.modulate.a = 0.0
	_card.add_child(win)
	var tw3 := title.create_tween()
	tw3.tween_property(title, "modulate:a", 1.0, 1.0)
	var tw4 := win.create_tween()
	tw4.tween_interval(1.6 + 0.35 * rows.size() + 0.8)
	tw4.tween_property(win, "modulate:a", 1.0, 0.8)
	tw4.tween_property(win, "scale", Vector2(1.04, 1.04), 0.25)
	tw4.tween_property(win, "scale", Vector2.ONE, 0.25)
	print("[WS] VICTORY")


## Steg "door_open": {"door_open": [x, z], "s": 2.2, "deg": 95}: dörren närmast punkten glider upp (knarrar),
## manuset håller bladet. Sedan går man igenom med ett vanligt gå-steg.
func _door_open_step(s: Dictionary, delta: float, first: bool) -> void:
	var ctx: Object = main.get("ctx") if main != null else null
	var dur := float(s.get("s", 2.2))
	if ctx != null and ctx.get("structure") != null:
		var doors: Array = ctx.structure.doors
		if first:
			var at := _v2(s["door_open"])
			var best := -1
			var bd := 3.0
			for i: int in doors.size():
				var d: Dictionary = doors[i]
				var mid: Vector2 = (d["hinge"] as Vector2) + ctx.structure.leaf_dir(d) * float(d["w"]) * 0.5
				if mid.distance_to(at) < bd:
					bd = mid.distance_to(at)
					best = i
			s["_d"] = best
			if best >= 0:
				s["_th0"] = float((doors[best] as Dictionary)["theta"])
			_log("DOOR_OPEN %d" % best)
		var di := int(s.get("_d", -1))
		if di >= 0:
			var dd: Dictionary = doors[di]
			var f := smoothstep(0.0, 1.0, minf(1.0, _step_t / dur))
			f = f * f * (1.15 - 0.15 * f) # tung dörr: långsam start
			var tgt := minf(float(dd["max"]) - 0.05, float(s["_th0"]) + deg_to_rad(float(s.get("deg", 95.0))))
			var th_new := lerpf(float(s["_th0"]), tgt, clampf(f, 0.0, 1.0))
			dd["vel"] = (th_new - float(dd["theta"])) / maxf(delta, 0.001)
			dd["theta"] = th_new
			dd["pushed"] = true
			dd["held_ms"] = Time.get_ticks_msec()
	if _step_t >= dur:
		_next()


## Steg "hatch_open": luckan närmast punkten fälls upp på gångjärnet (långsamt i början, tung plåt). Sorten har
## open(root, f); noden hittas ur världen (meta "entity"). Sedan nästa steg.
func _hatch_open_step(s: Dictionary, first: bool) -> void:
	var dur := float(s.get("s", 1.4))
	if first:
		var at := _v2(s["hatch_open"])
		var best: Node3D = null
		var bd := 2.0
		var world_root: Node = main.get("world_root") if main != null else null
		if world_root != null:
			for n: Node in world_root.find_children("*", "Node3D", true, false):
				if not n.has_meta("entity") or (n as Node3D).get_node_or_null("Hinge") == null:
					continue # (codex 1/1: get_meta med null som standard loggar ett fel för varje nod utan)
				if n.get_meta("entity") is Dictionary:
					var p3 := (n as Node3D).global_position
					var d := Vector2(p3.x, p3.z).distance_to(at)
					if d < bd:
						bd = d
						best = n
		s["_n"] = best
		s["_open"] = Callable()
		if best != null:
			var cat: Object = Catalog.shared()
			var sc: Script = cat.call("script_of", cat.call("resolve", String((best.get_meta("entity") as Dictionary).get("kind", "")), "kind"))
			if sc != null and sc.has_method("open"):
				s["_open"] = Callable(sc, "open")
			_sfx("hatch", at, -8.0, 0.1)
		_log("HATCH_OPEN %s" % (String(best.name) if best != null else "-"))
	var n: Variant = s.get("_n")
	var op: Callable = s.get("_open", Callable())
	if n is Node3D and is_instance_valid(n) and op.is_valid():
		var f := clampf(_step_t / dur, 0.0, 1.0)
		op.call(n, f * f * (3.0 - 2.0 * f))
	if _step_t >= dur:
		_next()


func _clear_zombies() -> void:
	if not _intro.is_empty():
		_intro_abort()
	zombies.clear()
	_imp_q.clear()
	_queue.clear()
	_by_id.clear()
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null


static func _v2(a: Variant) -> Vector2:
	var arr: Array = a
	return Vector2(float(arr[0]), float(arr[1]))


## Zombien vrider sig mot en riktning (1/1: förut med jämn vridfart, 4 rad/s från första bilden, som på en
## skivtallrik): vridfarten växer (16 rad/s²), högst max_w, och planar ut mot riktningen. Ger vinkeln kvar.
func _zturn(z: Dictionary, to: float, max_w: float, delta: float) -> float:
	var yaw := float(z["yaw"])
	var diff := wrapf(to - yaw, -PI, PI)
	var want := clampf(diff * 6.0, -max_w, max_w)
	# (codex 1/1) en fart från förra gången den vred sig (länge sedan) gäller inte
	var wv0 := float(z.get("yaw_v", 0.0)) if _clock - float(z.get("yaw_t", -9.0)) < 0.1 else 0.0
	z["yaw_t"] = _clock
	var wv := move_toward(wv0, want, 16.0 * delta)
	var stp := wv * delta
	if signf(stp) == signf(diff) and absf(stp) >= absf(diff):
		stp = diff
		wv = 0.0 # framme: vrider inte förbi nästa bild
	z["yaw_v"] = wv
	z["yaw"] = wrapf(yaw + stp, -PI, PI)
	return diff


static func _turn(from: float, to: float, step: float) -> float:
	var diff := wrapf(to - from, -PI, PI)
	return wrapf(from + clampf(diff, -step, step), -PI, PI)


static func _ray_capsule(o: Vector3, d: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	var ab := b - a
	var ao := o - a
	var ab2 := ab.dot(ab)
	var abd := ab.dot(d)
	var aoab := ao.dot(ab)
	var denom := ab2 - abd * abd
	var t := 0.0
	if absf(denom) > 1e-9:
		t = (abd * aoab - ab2 * ao.dot(d)) / denom
	t = maxf(t, 0.0)
	var s := clampf((aoab + t * abd) / maxf(ab2, 1e-9), 0.0, 1.0)
	var q := a + ab * s
	t = maxf((q - o).dot(d), 0.0)
	var dist := (o + d * t).distance_to(q)
	if dist > r:
		return INF
	return t - sqrt(maxf(r * r - dist * dist, 0.0))


# --- bild ---

func _log(msg: String) -> void:
	if "--game-log" in OS.get_cmdline_user_args():
		print("[NR] %.2f %s" % [_clock, msg])


func _calm() -> bool:
	return main != null and main.has_node("RemoteShots")


func _build_ui() -> void:
	layer = 20
	_feed = Control.new()
	_feed.set_anchors_preset(Control.PRESET_FULL_RECT)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(0.7, 0.0, 0.0, 0.0)
	add_child(_flash)
	_black = ColorRect.new()
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.color = Color(0, 0, 0, 0)
	if not _intro_played and not OS.get_cmdline_user_args().has("--nr-level") and not OS.get_cmdline_user_args().has("--nr-from"):
		_black.color.a = 1.0 # spelet börjar med introt: i svart redan medan världen laddas (ingen bild av entrén först)
	add_child(_black)
	_meter = Control.new()
	_meter.set_anchors_preset(Control.PRESET_FULL_RECT)
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.visible = false
	add_child(_meter)
	_meter_l = _label(26)
	_meter_r = _label(26)
	_meter.add_child(_meter_l)
	_meter.add_child(_meter_r)
	_meter_fill = ColorRect.new()
	_meter_fill.color = Color(0.95, 0.85, 0.3, 0.85)
	_meter.add_child(_meter_fill)
	_meter_c = _label(26)
	_meter_c.text = "●"
	_meter.add_child(_meter_c)
	# bakåtspolningen: VHS-bandet över hela bilden (samma shader som skjutbanans skanning) och spola-tillbaka-ikonen
	_rw_fx = ColorRect.new()
	_rw_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rw_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rw_mat = ShaderMaterial.new()
	_rw_mat.shader = load("res://engine/presentation/shaders/scan_vhs.gdshader") as Shader
	_rw_mat.set_shader_parameter("stripes", 0.45)
	_rw_mat.set_shader_parameter("shift", 0.06)
	_rw_mat.set_shader_parameter("blur", 1.2)
	_rw_mat.set_shader_parameter("lines", 0.3)
	_rw_fx.material = _rw_mat
	_rw_fx.visible = false
	add_child(_rw_fx)
	_rw_icon = Control.new()
	_rw_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_rw_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rw_icon.visible = false
	add_child(_rw_icon)
	for k: int in 2:
		var tri := Polygon2D.new()
		var x0 := -110.0 + k * 34.0
		tri.polygon = PackedVector2Array([Vector2(x0 + 34, 28), Vector2(x0 + 34, 82), Vector2(x0, 55)])
		tri.color = Color(0.95, 0.95, 0.95, 0.95)
		_rw_icon.add_child(tri)
	# pausen mellan banorna: två feta streck uppe till höger (som skanningens pausikon)
	_pause_icon = Control.new()
	_pause_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_icon.visible = false
	add_child(_pause_icon)
	for k: int in 2:
		var bar := ColorRect.new()
		bar.color = Color(0.92, 0.92, 0.92, 0.9)
		bar.anchor_left = 1.0
		bar.anchor_right = 1.0
		bar.offset_left = -78.0 + k * 30.0
		bar.offset_right = bar.offset_left + 16.0
		bar.offset_top = 28.0
		bar.offset_bottom = 82.0
		_pause_icon.add_child(bar)
	# markera tavlan: en liten tavla med ringar och hål, en lapp som sätts över ett av dem (diskret, under pausikonen)
	_patch_icon = Control.new()
	_patch_icon.anchor_left = 1.0
	_patch_icon.anchor_right = 1.0
	_patch_icon.offset_left = -92.0
	_patch_icon.offset_right = -20.0
	_patch_icon.offset_top = 100.0
	_patch_icon.offset_bottom = 190.0
	_patch_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_patch_icon.visible = false
	_patch_icon.draw.connect(_draw_patch_icon)
	add_child(_patch_icon)
	_brief_hint = _label(20)
	_brief_hint.text = "Fortsätt: Enter eller räck upp handen"
	_brief_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_brief_hint.anchor_left = 0.0
	_brief_hint.anchor_right = 1.0
	_brief_hint.anchor_top = 1.0
	_brief_hint.anchor_bottom = 1.0
	_brief_hint.offset_top = -70.0
	_brief_hint.offset_bottom = -40.0
	_brief_hint.modulate = Color(1, 1, 1, 0.7)
	_brief_hint.visible = false
	add_child(_brief_hint)


func _draw_patch_icon() -> void:
	var c := _patch_icon
	var sz := c.size
	var line := Color(0.92, 0.92, 0.92)
	c.draw_rect(Rect2(Vector2(2, 2), sz - Vector2(4, 4)), Color(0.92, 0.92, 0.92, 0.12), true)
	c.draw_rect(Rect2(Vector2(2, 2), sz - Vector2(4, 4)), line, false, 2.5)
	var mid := sz * 0.5
	for r: float in [sz.x * 0.36, sz.x * 0.24, sz.x * 0.11]:
		c.draw_arc(mid, r, 0.0, TAU, 32, Color(line, 0.8), 1.5)
	for h: Vector2 in [Vector2(-0.18, -0.2), Vector2(0.2, 0.08), Vector2(-0.05, 0.27)]:
		c.draw_circle(mid + h * sz, 2.6, Color(0.05, 0.05, 0.05))
	# lappen på väg över ett hål
	var pc := mid + Vector2(0.2, 0.08) * sz + Vector2(4, -4)
	c.draw_rect(Rect2(pc - Vector2(8, 8), Vector2(16, 16)), Color(0.95, 0.85, 0.3, 0.95), true)
	c.draw_rect(Rect2(pc - Vector2(8, 8), Vector2(16, 16)), Color(0.2, 0.15, 0.0, 0.9), false, 1.0)


func _label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	return l


func _draw_meter(side: int, f: float, armed: bool = false) -> void:
	var vs := get_viewport().get_visible_rect().size
	var y := vs.y * 0.78
	_meter_c.size = Vector2(40, 40)
	_meter_c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meter_c.position = Vector2(vs.x * 0.5 - 20.0, y)
	_meter_c.modulate = Color(1, 0.9, 0.4, f) if armed else Color(1, 1, 1, 0.45)
	_meter_l.position = Vector2(vs.x * 0.06, y)
	_meter_r.size = Vector2(vs.x * 0.4, 40)
	_meter_r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_meter_r.position = Vector2(vs.x * 0.54, y)
	_meter_l.modulate = Color(1, 0.9, 0.4) if side < 0 else Color(1, 1, 1, 0.8)
	_meter_r.modulate = Color(1, 0.9, 0.4) if side > 0 else Color(1, 1, 1, 0.8)
	var w := vs.x * 0.41 * clampf(f, 0.0, 1.0)
	_meter_fill.size = Vector2(w, 10)
	_meter_fill.position = Vector2(vs.x * 0.5 - (w if side < 0 else 0.0), y + 44)
	_meter_fill.visible = side != 0


func _hurt() -> void:
	_shake = 1.0
	var tw := _flash.create_tween()
	tw.tween_property(_flash, "color:a", 0.45, 0.06)
	tw.tween_property(_flash, "color:a", 0.0, 0.9)


## Radions undertext i delar, en eller två meningar i taget i takt med rösten (längden efter antalet tecken), som i en
## film. Hela repliken på en gång täckte halva bilden på projektorn (pilotens genomgång var fem rader över staden).
const SUB_CHARS := 95
var _sub_tw: Tween = null


func _subtitles(text: String, said: float, hold: float, font: int, from: float = 0.0) -> void:
	if _sub_tw != null and _sub_tw.is_valid():
		_sub_tw.kill()
	_sub_tw = null
	var head := ""
	var body := text
	var k := text.find("): ")
	if k > 0 and k < 40:
		head = text.substr(0, k + 3)
		body = text.substr(k + 3)
	var sentences: Array[String] = []
	var start := 0
	for i: int in body.length():
		var ch := body[i]
		if (ch == "." or ch == "!" or ch == "?") and i + 1 < body.length() and body[i + 1] == " ":
			sentences.append(body.substr(start, i + 1 - start))
			start = i + 2
	if start < body.length():
		sentences.append(body.substr(start))
	var parts: Array[String] = []
	var cur := ""
	for snt: String in sentences:
		if cur != "" and cur.length() + 1 + snt.length() > SUB_CHARS:
			parts.append(cur)
			cur = snt
		else:
			cur = snt if cur == "" else cur + " " + snt
	if cur != "":
		parts.append(cur)
	if parts.size() <= 1 or said <= 0.0:
		_pop_center(text, "", hold, font)
		return
	var total := 0
	for p: String in parts:
		total += p.length()
	_sub_tw = create_tween()
	var at := 0.0
	for j: int in parts.size():
		var dur := said * float(parts[j].length()) / float(total)
		var last := j == parts.size() - 1
		at += dur
		if at <= from and not last:
			continue # (redan sagt)
		if at - dur < from:
			dur = at - from
		_sub_tw.tween_callback(_pop_center.bind(head + parts[j], "", maxf(hold - (said - from), 0.0) + dur if last else dur + 0.4, font))
		if not last:
			_sub_tw.tween_interval(dur)


func _pop_center(title: String, sub: String, hold: float = 1.8, font: int = 34) -> void:
	for c: Node in _feed.get_children():
		if c.has_meta("center"):
			c.queue_free()
	var l := _label(font)
	l.set_meta("center", true)
	l.text = title if sub == "" else title + "\n" + sub
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feed.add_child(l)
	var vs := get_viewport().get_visible_rect().size
	l.size = Vector2(vs.x * 0.9, 200)
	l.position = Vector2(vs.x * 0.05, vs.y * 0.28)
	if not _intro.is_empty():
		# introt: texten nertill som i en film (mitt i bilden ligger staden och Gallerian)
		l.size = Vector2(vs.x * 0.9, vs.y * 0.3)
		l.position = Vector2(vs.x * 0.05, vs.y * 0.68)
	if hold > 0.0:
		var tw := l.create_tween()
		tw.tween_interval(hold)
		tw.tween_property(l, "modulate:a", 0.0, 0.6)
		tw.tween_callback(l.queue_free)
