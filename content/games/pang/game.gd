extends CanvasLayer
## PANG! (spelregler, inte motor): fem skott per rum, gör så dyr skada som möjligt.
## Allt räknas i kronor: det som går sönder ersätts, det som bara skadas lagas, och det
## som faller och går sönder efteråt är kedjereaktioner. Fakturan kommer efter varje rum.
## Reglerna är skjutbanans PANG! (content/games/pang_damage.py där); grafiken är WorldScripts.
##
## Demot: "game": "res://content/games/pang/game.gd", "game_data": {"shots": 5,
##   "rooms": [{"name": "Vardagsrummet", "view": 0, "wall": "Tapet"}, ...]}
## Priser och namn kommer från kindernas "break": value_sek(_by_variant), name(_by_variant).

const RangeView = preload("res://engine/player/range_view.gd")
const REPAIR_SHARE := 0.2   # det som skadas men inte går sönder: lagas för en del av priset
const FALL_SHARE := 0.35    # något som ramlar ner skadas (om det inte går sönder helt)
const NO_REPAIR := ["glass", "mirror", "bulb", "porcelain", "ceramic", "screen", "stone"]
## Tyg, papper och växter får hål: man byter överdraget, inte hela soffan eller sängen.
const TEAR := ["fabric", "cloth", "paper", "plant"]
const TEAR_SHARE := 0.15
## En lös sak som hör till föremålet (en skål på hyllan, en tallrik i diskstället): en del av priset var.
const LOOSE_SHARE := 0.1
## Vattenskada när ett element börjar spruta. En genomsnittlig vattenskada kostar försäkringsbolagen
## 60 000–100 000 kr (branschsiffror 2017–2021); en läcka som stängs av inom någon minut blir mindre:
## golvet runt elementet, torkning och fukt i bjälklaget.
const WATER_SEK := 35000

const Rng = preload("res://engine/core/rng.gd")
## Rikoschetter (spelregel): en 5,56-kula studsar mot hårda ytor när den tar flackt, oftare ju flackare.
## [hur hårt, kritisk vinkel i grader mot ytan]; golvet räknas som betong under mattan/parketten.
const HARD := {"metal": [1.0, 25.0], "stone": [0.9, 22.0], "floor": [0.8, 24.0]}
const MAX_BOUNCES := 2
## Lufttryck: tryckvågen runt en överljudskula rubbar lätta saker som den passerar nära.
const AIR_R := 0.12      # m från kulbanan
const AIR_NS := 0.06     # knuff (Ns) alldeles intill, avtar med avståndet
const COMBO_MIN := 3     # så många saker i ett skott räknas som kombo
## Galen kula: ungefär en gång per tio spel studsar en kula hejvilt, som en flipperkula (--galen-kula tvingar fram den).
const CRAZY_GAMES := 10.0
const CRAZY_BOUNCES := 12
const SOFT := ["fabric", "cloth", "plant", "paper", "soil", "food"]

var main: Node = null
var _hit_kr := {} # entitet -> [skottnummer, det skottet har kostat]
var brk: Node = null
var data: Dictionary = {}
var rooms: Array = []
var room_i := 0
var per_room := 5
var shots := 0
var total := 0
var room_total := 0
var lines: Array = []          # rummets fakturarader {entity, name, kr, note}
var charged := {}              # entitets-id -> kronor hittills
var full := {}                 # entitets-id -> helt ersatt
var _bar: Label
var _feed: Control
var _invoice: PanelContainer
var _invoice_text: RichTextLabel
var _over_t := -1.0
var _walls := 0
var _bar_wait := false
var _recent: Array = [] # [skärmposition, tid] för de senaste siffrorna, så att de inte hamnar på varandra
var _done := false
var _bounces := {}       # skottnummer (motorns) -> antal studsar
var _rico_from := {}     # skottnummer -> djupet där den första studsen skedde
var _air_shot := -1      # skottnummer som redan fått sin "lufttryck"-text
var _combo: Array = []   # entiteter som skottet (och det som föll av det) har kostat
var _combo_shown := 0
var best_combo := 0
var _shot_kr := 0        # vad det senaste skottet (och det som föll av det) har kostat
var best_shot := 0
var ricochets := 0
var game_best_combo := 0
var game_best_shot := 0
var game_ricochets := 0
var _crazy := {}         # skottnummer -> galen kula?
var _last_bounce := {}   # skottnummer -> var den senast studsade
var _first_dir := {}     # skottnummer -> riktningen kulan sköts i
var _crazy_label: Label = null
var _floors := 0
var _resetting := false # lägenheten byggs om (spela igen)
var _started := false
## Banorna (game_data.banor: [{name, world, rooms}]); utan banor är rummen i game_data en enda bana.
var banor: Array = []
var bana_i := 0


func setup(main_node: Node, breakables: Node, game_data: Dictionary) -> void:
	main = main_node
	brk = breakables
	data = game_data
	per_room = int(data.get("shots", 5))
	banor = data.get("banor", [])
	if banor.is_empty():
		banor = [{"name": "", "world": "", "rooms": data.get("rooms", [{"name": "Rummet", "view": 0}])}]
	if not _started:
		# den bana vars värld redan är laddad (--world), annars --bana N (1 = första)
		if main.has_method("world_file"):
			for k: int in banor.size():
				if String((banor[k] as Dictionary).get("world", "")) == String(main.call("world_file")):
					bana_i = k
		var ua := OS.get_cmdline_user_args()
		var bi := ua.find("--bana")
		if bi >= 0 and bi + 1 < ua.size():
			bana_i = clampi(int(ua[bi + 1]) - 1, 0, banor.size() - 1)
	var bana: Dictionary = banor[bana_i]
	rooms = bana.get("rooms", data.get("rooms", []))
	if String(bana.get("world", "")) != "" and main.has_method("world_file") and String(main.call("world_file")) != String(bana["world"]):
		# fel värld laddad: byt, setup() kommer igen när banan står klar
		_resetting = true
		_started = true
		brk = breakables
		main.call("load_world", String(bana["world"]))
		return
	if _bar == null:
		_build_ui()
		_prewarm_fonts()
		_warm_tracer.call_deferred()
	brk.set("deflect", Callable(self, "_deflect"))
	if brk.has_method("require_sounds"):
		brk.call("require_sounds", ["ricochet"])
	for sig: String in ["struck", "broke", "fell", "flew"]:
		var cb := Callable(self, "_on_" + sig)
		if brk.is_connected(sig, cb):
			continue
		brk.connect(sig, cb)
	_resetting = false
	# --view N på kommandoraden börjar i det rum som har den vyn (för att prova ett rum direkt; bara första gången)
	var want := -1
	if "cli" in main and not _started:
		want = int((main.get("cli") as Dictionary).get("view", 0))
	if want > 0:
		for k: int in rooms.size():
			if int((rooms[k] as Dictionary).get("view", -1)) == want:
				room_i = k
	_started = true
	_start_room(room_i)


func can_shoot() -> bool:
	if _resetting:
		return false
	if brk != null and brk.has_method("is_ready") and not bool(brk.call("is_ready")):
		return false
	return shots < per_room and _invoice != null and not _invoice.visible and not _done


## Klick när man inte kan skjuta: vidare från fakturan.
func click() -> void:
	if _resetting:
		return # banan laddar (eller byggs om): skottet gör inget
	if _done:
		_done = false # slutfakturan: ett skott (eller klick) börjar om
		_reset_all()
		return
	if _invoice != null and _invoice.visible:
		_invoice.visible = false
		if room_i + 1 < rooms.size():
			_start_room(room_i + 1)
		else:
			_final()


func shot(_hit: Dictionary) -> void:
	shots += 1
	_shot_kr = 0
	_combo.clear()
	_combo_shown = 0
	_update_bar()
	if shots >= per_room:
		_over_t = 3.2 # låt det som faller hinna landa innan fakturan kommer


func _process(delta: float) -> void:
	if _bar_wait and brk != null and bool(brk.call("is_ready")):
		_bar_wait = false
		_update_bar()
	if _over_t > 0.0:
		_over_t -= delta
		if _over_t <= 0.0:
			_show_invoice()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and banor.size() > 1 and not _resetting:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_LEFT or kc == KEY_RIGHT:
			go_bana(bana_i + (1 if kc == KEY_RIGHT else -1))
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode in [KEY_ENTER, KEY_SPACE] and ((_invoice != null and _invoice.visible) or _done):
		if _done:
			_done = false
			_reset_all()
		else:
			click()


# ------------------------------------------------------------ regler

func _on_struck(info: Dictionary) -> void:
	var liq: Dictionary = info.get("liquid", {})
	if bool(liq.get("jet", false)):
		# ett genomskjutet element sprutar tills någon stänger ventilen: golvet (och grannen under) tar skada
		var room1: Dictionary = rooms[room_i]
		var wd := int(room1.get("water_sek", WATER_SEK))
		_charge("water_" + String(info.get("entity", "")), "Vattenskada (golv och bjälklag)", wd, "läcker", info.get("at", Vector3.ZERO) as Vector3, wd)
	if bool(info.get("broke", false)) or bool(info.get("piece", false)):
		return # räknas i _on_broke; lösa bitar är redan betalda
	var id := String(info.get("entity", ""))
	if String(info.get("kind", "")) == "" or info.get("kind", "") == "building_shell" or id == "":
		var room: Dictionary = rooms[room_i]
		if (info.get("normal", Vector3.ZERO) as Vector3).y > 0.7:
			# kulhål i golvet: spackla och laga parketten/mattan
			_floors += 1
			var fk := int(room.get("floor_sek", 450)) if _floors == 1 else int(room.get("floor_more_sek", 150))
			_charge("floor", String(room.get("floor", "Golvet")), fk, "%d hål" % _floors if _floors > 1 else "hål", info.get("at", Vector3.ZERO) as Vector3)
			return
		_walls += 1
		_charge("wall", String(room.get("wall", "Väggen")), int(room.get("wall_sek", 150)), "%d hål" % _walls if _walls > 1 else "hål", info.get("at", Vector3.ZERO) as Vector3)
		return
	var price := _price(info)
	_charge_hit(info, id, int(round(price * REPAIR_SHARE)), "lagas", price)


func _on_broke(info: Dictionary) -> void:
	var kind0 := String(info.get("kind", ""))
	if String(info.get("material", "")) == "glass" and (kind0 == "" or kind0 == "building_shell"):
		# en fönsterruta: glasmästaren byter rutan (varje ruta för sig)
		var at0: Vector3 = info.get("at", Vector3.ZERO)
		var room0: Dictionary = rooms[room_i]
		var wid := "window_%d_%d_%d" % [roundi(at0.x / 0.3), roundi(at0.y / 0.3), roundi(at0.z / 0.3)]
		var wk := int(room0.get("window_sek", 2200))
		_charge(wid, String(room0.get("window", "Fönsterruta")), wk, "glasmästare", at0, wk)
		return
	var id := String(info.get("entity", ""))
	if id == "":
		return
	var price := _price(info)
	var mat := String(info.get("material", ""))
	var chain := String(info.get("cause", "shot")) != "shot"
	if bool(info.get("loose", false)):
		var lk := maxi(1, int(round(price * LOOSE_SHARE)))
		_charge(id, _name(info), lk, "kedjereaktion" if chain else "ersätts", info.get("at", Vector3.ZERO) as Vector3, price)
		return
	if not chain and mat in TEAR:
		# ett hål i tyget lagas; ett skott genom flera lager (täcke, bäddmadrass, madrass) räknas en gång
		_charge_hit(info, id, maxi(1, int(round(price * TEAR_SHARE))), "lagas", price)
		return
	var share := _part_share(info)
	if share > 0.0 and not chain:
		# en utbytbar del (ugnsluckans glas, vitrinskåpets glasdörr, garderobens spegel): delen byts, inte allt
		_charge_hit(info, id, maxi(1, int(round(price * share))), "ny del", price)
		return
	if chain:
		_charge(id, _name(info), price, "kedjereaktion", info.get("at", Vector3.ZERO) as Vector3, price)
	elif mat in NO_REPAIR:
		_charge_hit(info, id, price, "ersätts", price)
	else:
		_charge_hit(info, id, int(round(price * 0.5)), "lagas", price)


## Ett skott kostar ett föremål en gång: går kulan genom glaset och in i ugnen räknas det dyraste av de två.
func _charge_hit(info: Dictionary, id: String, kr: int, note: String, price: int) -> void:
	var sn := int(info.get("shot", -1))
	if _rico_from.has(sn) and int(info.get("depth", 0)) > int(_rico_from[sn]):
		note += ", rikoschett"
	var prev: Array = _hit_kr.get(id, [-2, 0])
	if int(prev[0]) == sn:
		var extra := kr - int(prev[1])
		_hit_kr[id] = [sn, maxi(kr, int(prev[1]))]
		if extra > 0:
			_charge(id, _name(info), extra, note, info.get("at", Vector3.ZERO) as Vector3, price)
		return
	_hit_kr[id] = [sn, kr]
	_charge(id, _name(info), kr, note, info.get("at", Vector3.ZERO) as Vector3, price)


func _on_fell(info: Dictionary) -> void:
	var id := String(info.get("entity", ""))
	if id == "" or float(info.get("speed", 0.0)) < 1.5:
		return
	var price := _price(info)
	_charge(id, _name(info), int(round(price * FALL_SHARE)), "föll", info.get("at", Vector3.ZERO) as Vector3, price)


## Lägger till på fakturan; ett föremål kostar aldrig mer än att ersätta det.
func _charge(id: String, name: String, kr: int, note: String, at: Vector3, cap: int = -1) -> void:
	if kr <= 0 or bool(full.get(id, false)):
		return
	var before := int(charged.get(id, 0))
	if cap > 0:
		kr = mini(kr, cap - before)
		if before + kr >= cap:
			full[id] = true
	if kr <= 0:
		return
	charged[id] = before + kr
	room_total += kr
	total += kr
	_shot_kr += kr
	best_shot = maxi(best_shot, _shot_kr)
	game_best_shot = maxi(game_best_shot, _shot_kr)
	var merged := false
	for l: Dictionary in lines:
		if l["entity"] == id:
			l["kr"] = int(l["kr"]) + kr
			l["note"] = "ersätts" if bool(full.get(id, false)) and note != "kedjereaktion" else note
			merged = true
	if not merged:
		lines.append({"entity": id, "name": name, "kr": kr, "note": note})
	if not ((id == "wall" or id == "floor") and _crazy_label != null and is_instance_valid(_crazy_label)):
		_pop(at, "+%s kr" % _kr(kr), note)
	_update_bar()
	if id != "wall" and not id in _combo:
		_combo.append(id)
		if _combo.size() >= COMBO_MIN and _combo.size() > _combo_shown:
			_combo_shown = _combo.size()
			best_combo = maxi(best_combo, _combo.size())
			game_best_combo = maxi(game_best_combo, _combo.size())
			_pop_combo(_combo.size())


func _price(info: Dictionary) -> int:
	var b: Dictionary = brk.break_of({"kind": info.get("kind", ""), "variant": info.get("variant", 0)})
	if b.has("value_sek"):
		return int(b["value_sek"])
	# äldre kinder utan "break": priset från demot (game_data.prices), annars ett schablonbelopp
	return int((data.get("prices", {}) as Dictionary).get(String(info.get("kind", "")), 300))


## Andel av priset när just den här ytan går sönder (kindens break.part_share), annars 0.
func _part_share(info: Dictionary) -> float:
	var b: Dictionary = brk.break_of({"kind": info.get("kind", ""), "variant": info.get("variant", 0)})
	return float((b.get("part_share", {}) as Dictionary).get(String(info.get("surface", "")), 0.0))


func _name(info: Dictionary) -> String:
	var b: Dictionary = brk.break_of({"kind": info.get("kind", ""), "variant": info.get("variant", 0)})
	var names: Array = b.get("name_by_variant", [])
	var v := int(info.get("variant", 0))
	if v < names.size():
		return String(names[v])
	if b.has("name"):
		return String(b["name"])
	var dn: Dictionary = data.get("names", {})
	if dn.has(String(info.get("kind", ""))):
		return String(dn[String(info.get("kind", ""))])
	return String(info.get("kind", "sak")).trim_prefix("home_").replace("_", " ").capitalize()


## Motorn frågar vid varje träff om kulan studsar. Flack vinkel mot något hårt: oftast; brant: nästan aldrig.
func _deflect(info: Dictionary) -> Dictionary:
	var sn := int(info.get("shot", 0))
	if not _first_dir.has(sn):
		_first_dir[sn] = info.get("dir", Vector3.FORWARD)
	if not _crazy.has(sn):
		var p_crazy := 1.0 / (CRAZY_GAMES * float(per_room * rooms.size()))
		_crazy[sn] = _roll(sn, 0, 9) < p_crazy or "--galen-kula" in OS.get_cmdline_user_args()
		if bool(_crazy[sn]):
			_start_crazy()
	if bool(_crazy[sn]):
		return _crazy_bounce(info, sn)
	if int(_bounces.get(sn, 0)) >= MAX_BOUNCES:
		return {}
	var mat := String(info.get("material", ""))
	var nrm: Vector3 = info.get("normal", Vector3.UP)
	var dir: Vector3 = info.get("dir", Vector3.FORWARD)
	var kind := String(info.get("kind", ""))
	if (kind == "" or kind == "building_shell") and nrm.y > 0.7:
		mat = "floor"
	if not HARD.has(mat):
		return {}
	if mat != "floor" and bool(info.get("broke", false)) and float(info.get("left", 0.0)) > 0.0:
		return {} # gick sönder och kulan gick igenom
	var hard: Array = HARD[mat]
	var graze := rad_to_deg(asin(clampf(-dir.dot(nrm), 0.0, 1.0)))
	var crit := float(hard[1])
	var p := 0.0
	if graze < crit:
		p = float(hard[0]) * lerpf(0.85, 0.3, graze / crit)
	elif graze < 50.0 and mat == "metal":
		p = 0.05 # ibland, även brant: kulan tar snett på en kant
	var r := _roll(sn, int(info.get("depth", 0)), 1)
	if brk != null and brk.get("log_ms") == true:
		print("  studs? %s %.0f° p=%.2f slump=%.2f" % [mat, graze, p, r])
	if r >= p:
		return {}
	_bounces[sn] = int(_bounces.get(sn, 0)) + 1
	if not _rico_from.has(sn):
		_rico_from[sn] = int(info.get("depth", 0))
	# ut flackare än in, med lite spridning (kulan deformeras och tumlar)
	var out := dir.bounce(nrm)
	out = (out - nrm * out.dot(nrm) * 0.5).normalized()
	var side := nrm.cross(out).normalized()
	out = out.rotated(nrm, deg_to_rad(lerpf(-7.0, 7.0, _roll(sn, int(info.get("depth", 0)), 2))))
	out = out.rotated(side, deg_to_rad(lerpf(-3.0, 5.0, _roll(sn, int(info.get("depth", 0)), 3))))
	if out.dot(nrm) < 0.03:
		out = (out + nrm * 0.05).normalized()
	var keep := lerpf(0.35, 0.65, _roll(sn, int(info.get("depth", 0)), 4)) * (1.0 - graze / 90.0)
	ricochets += 1
	game_ricochets += 1
	_pop(info.get("at", Vector3.ZERO) as Vector3, "RIKOSCHETT!", "studs")
	return {"dir": out, "keep": keep, "sound": "ricochet", "db": -4.0, "sparks": mat != "floor" or graze < 10.0}


## Galen kula: studsar mot nästan allt (inte i mjukt) och behåller farten länge.
func _crazy_bounce(info: Dictionary, sn: int) -> Dictionary:
	var n_b := int(_bounces.get(sn, 0))
	var mat := String(info.get("material", ""))
	if n_b >= CRAZY_BOUNCES or mat in SOFT or not _indoors(info.get("at", Vector3.ZERO) as Vector3):
		return {} # mjukt tar emot; ute (genom ett fönster) syns den inte längre
	var depth := int(info.get("depth", 0))
	if _roll(sn, depth, 6) > 0.92:
		return {}
	_bounces[sn] = n_b + 1
	if not _rico_from.has(sn):
		_rico_from[sn] = depth
	var dir: Vector3 = info.get("dir", Vector3.FORWARD)
	var nrm: Vector3 = info.get("normal", Vector3.UP)
	if nrm.length() < 0.5:
		nrm = -dir
	nrm = nrm.normalized()
	var out := dir.bounce(nrm)
	var side := nrm.cross(out)
	if side.length() < 0.01:
		side = nrm.cross(Vector3.RIGHT if absf(nrm.x) < 0.9 else Vector3.UP)
	side = side.normalized()
	out = out.rotated(nrm, deg_to_rad(lerpf(-30.0, 30.0, _roll(sn, depth, 7))))
	out = out.rotated(side, deg_to_rad(lerpf(-15.0, 15.0, _roll(sn, depth, 8))))
	# håll den i rummet man tittar in i: inte tillbaka ut mot skytten
	var fwd: Vector3 = _first_dir.get(sn, -nrm)
	fwd.y = 0.0
	fwd = fwd.normalized()
	if out.dot(fwd) < -0.35:
		out = (out - fwd * (out.dot(fwd) + 0.35)).normalized() # begränsa, spegla inte (in i väggen)
	# fast i ett hörn (två studsar tätt): ut i rummet i stället
	var at: Vector3 = info.get("at", Vector3.ZERO)
	var last: Variant = _last_bounce.get(sn)
	if last != null and (last as Vector3).distance_to(at) < 0.5:
		out = (out * 0.3 + fwd * 0.5 + nrm * 0.6 + Vector3.UP * 0.25).normalized()
	_last_bounce[sn] = at
	if out.dot(nrm) < 0.15:
		out = (out + nrm * (0.15 - out.dot(nrm) + 0.05)).normalized()
	if _crazy_label != null and is_instance_valid(_crazy_label):
		_crazy_label.text = "GALEN KULA!\nSTUDS ×%d" % (n_b + 1)
	return {"dir": out, "keep": 0.88, "sound": "ricochet", "db": -3.0, "sparks": true}


## Inne i något rum (strukturens rum)? Utan struktur: anta inne.
func _indoors(at: Vector3) -> bool:
	var c: Variant = brk.get("ctx") if brk != null else null
	if c == null or (c as Object).get("structure") == null:
		return true
	var st: Object = (c as Object).get("structure")
	return not (st.call("room_at", at.x, at.z, at.y - 0.4) as Dictionary).is_empty() # under taket räknas också


func _start_crazy() -> void:
	if not is_inside_tree():
		return
	var l := Label.new()
	l.text = "GALEN KULA!"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 48)
	l.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	_feed.add_child(l)
	var vs := get_viewport().get_visible_rect().size
	l.size = Vector2(vs.x, 120)
	l.position = Vector2(0, vs.y * 0.26)
	_crazy_label = l
	Engine.time_scale = 0.35
	get_tree().create_timer(2.4, true, false, true).timeout.connect(func() -> void:
		Engine.time_scale = 1.0
		var tw := l.create_tween()
		tw.tween_property(l, "modulate:a", 0.0, 0.8)
		tw.tween_callback(l.queue_free))


## Spårljusets material ritas en gång när rummet laddas (annars kompileras det vid första studsen).
func _warm_tracer() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var c := RangeView.point(cam, vs * 0.5, vs, cam.near + 0.5) # mitt i bilden även med skjutbanevyns förskjutning
	_tracer(c, c + cam.global_transform.basis.x * 0.0005 + cam.global_transform.basis.x * 0.02)


## Ett spårljus längs en studsande kulas väg, så att man ser vart den tog vägen.
func _tracer(a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 0.02 or brk == null:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.02, 0.02, len)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.45, 0.1, 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(brk as Node).add_child(mi)
	var mid := (a + b) * 0.5
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(b - a, up), mid)
	var tw := mi.create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.9)
	tw.tween_callback(mi.queue_free)


## Kulan for förbi: lätta saker nära banan får en knuff av tryckvågen (och kan välta och gå sönder).
func _on_flew(info: Dictionary) -> void:
	if brk == null or not brk.has_method("near_path"):
		return
	var a: Vector3 = info["from"]
	var b: Vector3 = info["to"]
	var dir: Vector3 = info["dir"]
	if a.distance_to(b) < 0.05:
		return
	var sn0 := int(info.get("shot", 0))
	if _rico_from.has(sn0) and int(info.get("depth", 0)) > int(_rico_from[sn0]):
		_tracer(a, b)
	var moved := false
	var near: Array = brk.call("near_path", a, b, AIR_R)
	var n_done := 0
	for e: Dictionary in near:
		if n_done >= 6:
			break
		var at: Vector3 = e["at"]
		if at.distance_to(b) < 0.03 and bool(info.get("hit", false)):
			continue # det kulan träffar
		var q := Geometry3D.get_closest_point_to_segment(at, a, b)
		var away := at - q
		var push := (away.normalized() * 0.7 + dir * 0.3).normalized() if away.length() > 1e-4 else dir
		var d := float(e["d"])
		var j := AIR_NS * pow(1.0 - clampf(d / AIR_R, 0.0, 1.0), 2.0) * lerpf(0.7, 1.3, _roll(int(info.get("shot", 0)), n_done, 5))
		if j < 0.004:
			continue
		var did := bool(brk.call("nudge", e["node"], push * j, at))
		if brk.get("log_ms") == true:
			print("  lufttryck %s %.0f mm j=%.3f flyttad=%s" % [(e["node"] as Node).name, d * 1000.0, j, did])
		if did:
			moved = true
		n_done += 1
	if moved and _air_shot != int(info.get("shot", 0)):
		_air_shot = int(info.get("shot", 0))
		_pop(b.lerp(a, 0.4), "lufttryck", "")


## Samma slump varje gång för samma skott (0..1).
static func _roll(shot_no: int, depth: int, salt: int) -> float:
	return float(Rng.hash32(shot_no * 7907 + depth * 131 + salt * 1000003) & 0xFFFF) / 65536.0


func _pop_combo(n: int) -> void:
	var l := Label.new()
	l.text = "KOMBO ×%d" % n
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 48) # en storlek (förvärmd); större kombo = större skala
	l.add_theme_color_override("font_color", Color(1.0, 0.55 + 0.04 * mini(n, 8), 0.2))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	_feed.add_child(l)
	var vs := get_viewport().get_visible_rect().size
	l.size = Vector2(vs.x, 80)
	l.position = Vector2(0, vs.y * 0.14)
	l.pivot_offset = Vector2(vs.x * 0.5, 40)
	var big := 1.0 + 0.06 * float(mini(n, 10) - COMBO_MIN)
	l.scale = Vector2.ONE * big * 1.35
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE * big, 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


# ------------------------------------------------------------ rum

func _start_room(i: int) -> void:
	room_i = i
	shots = 0
	room_total = 0
	best_combo = 0
	best_shot = 0
	ricochets = 0
	_walls = 0
	_floors = 0
	lines.clear()
	var room: Dictionary = rooms[i]
	if main != null and main.has_method("set_view"):
		main.call("set_view", int(room.get("view", i)))
	_update_bar()
	_pop_center(String(room.get("name", "")), "%d skott. Gör det dyrt." % per_room)


## Byter bana (vänster/högerpil): räkningen börjar om och banans värld byggs hel.
func go_bana(i: int) -> void:
	if banor.size() <= 1 or main == null or not main.has_method("load_world"):
		return
	bana_i = posmod(i, banor.size())
	_done = false
	_invoice.visible = false
	_over_t = 0.0
	total = 0
	game_best_combo = 0
	game_best_shot = 0
	game_ricochets = 0
	charged.clear()
	_hit_kr.clear()
	full.clear()
	room_i = 0
	shots = 0
	_resetting = true
	if _bar != null:
		_bar.text = "%s   Bana %d/%d: %s   (laddar ...)" % [String(data.get("title", "PANG!")), bana_i + 1, banor.size(), String((banor[bana_i] as Dictionary).get("name", ""))]
	main.call("load_world", String((banor[bana_i] as Dictionary).get("world", "")))


func _reset_all() -> void:
	total = 0
	game_best_combo = 0
	game_best_shot = 0
	game_ricochets = 0
	charged.clear()
	_hit_kr.clear()
	full.clear()
	room_i = 0
	if main != null and main.has_method("reset_world"):
		# lägenheten byggs om hel; setup() kommer igen när den står klar och börjar i första rummet
		_resetting = true
		_invoice.visible = false
		main.call("reset_world")
		return
	_start_room(0)


func _show_invoice() -> void:
	var room: Dictionary = rooms[room_i]
	var t := "[font_size=34][b]FAKTURA[/b][/font_size]\n[font_size=18]%s[/font_size]\n\n" % String(room.get("name", ""))
	var sorted := lines.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["kr"]) > int(b["kr"]))
	if sorted.is_empty():
		t += "[color=#8a8a8a]Inget gick sönder.[/color]\n"
	else:
		t += "[table=2]"
		for l: Dictionary in sorted:
			t += "[cell expand=4]%s  [color=#8a8a8a](%s)[/color][/cell][cell expand=1][right]%s kr[/right][/cell]" % [l["name"], l["note"], _kr(int(l["kr"]))]
		t += "[/table]\n"
	var extra: Array = []
	if best_shot > 0:
		extra.append("Dyraste skottet: %s kr" % _kr(best_shot))
	if best_combo >= COMBO_MIN:
		extra.append("Bästa kombo: %d saker på ett skott" % best_combo)
	if ricochets > 0:
		extra.append("Rikoschetter: %d" % ricochets)
	if not extra.is_empty():
		t += "\n[color=#ffb040]%s[/color]\n" % "\n".join(PackedStringArray(extra))
	t += "\n[b]Summa rummet: %s kr[/b]\nTotalt: %s kr\n\n[color=#9a9a9a]Klicka för %s[/color]" % [_kr(room_total), _kr(total),
		"nästa rum" if room_i + 1 < rooms.size() else "slutsumman"]
	_invoice_text.text = t
	_invoice.visible = true


func _final() -> void:
	var st := "Dyraste skottet: %s kr" % _kr(game_best_shot)
	if game_best_combo >= COMBO_MIN:
		st += "\nBästa kombo: %d saker" % game_best_combo
	if game_ricochets > 0:
		st += "\nRikoschetter: %d" % game_ricochets
	_invoice_text.text = "[font_size=34][b]SLUTFAKTURA[/b][/font_size]\n\n[font_size=26]%s kr[/font_size]\n\n%d rum, %d skott.\n[color=#ffb040]%s[/color]\n\n[color=#9a9a9a]Skjut eller klicka: spela igen · ← → byt bana[/color]" % [_kr(total), rooms.size(), rooms.size() * per_room, st]
	_invoice.visible = true
	_done = true


# ------------------------------------------------------------ skärm

## Tecknen ritas första gången de syns (en bildruta på 25–35 ms per ny storlek och kontur):
## visa alla storlekar och tecken en gång, osynligt, när rummet laddas.
func _prewarm_fonts() -> void:
	var chars := "0123456789 +-.,:!()●○× abcdefghijklmnopqrstuvwxyzåäöABCDEFGHIJKLMNOPQRSTUVWXYZÅÄÖé"
	for spec: Array in [[20, 5], [22, 6], [40, 8], [48, 8], [18, 0], [20, 0], [26, 0], [34, 0]]:
		var l := Label.new()
		l.text = chars
		l.add_theme_font_size_override("font_size", int(spec[0]))
		if int(spec[1]) > 0:
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
			l.add_theme_constant_override("outline_size", int(spec[1]))
		l.modulate.a = 0.01
		_feed.add_child(l)
		get_tree().create_timer(0.5).timeout.connect(l.queue_free)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.custom_minimum_size = Vector2(900, 0)
	r.add_theme_font_size_override("normal_font_size", 18)
	r.add_theme_font_size_override("bold_font_size", 20)
	r.text = "[b]%s[/b] %s [font_size=34][b]%s[/b][/font_size] [font_size=26]%s[/font_size] [font_size=18][b]%s[/b][/font_size]" % [chars, chars, chars, chars, chars]
	r.modulate.a = 0.01
	_feed.add_child(r)
	get_tree().create_timer(0.5).timeout.connect(r.queue_free)


func _build_ui() -> void:
	layer = 5
	_bar = Label.new()
	_bar.position = Vector2(18, 14)
	_bar.add_theme_font_size_override("font_size", 22)
	_bar.add_theme_color_override("font_color", Color(1, 1, 1))
	_bar.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_bar.add_theme_constant_override("outline_size", 6)
	add_child(_bar)
	_feed = Control.new()
	_feed.set_anchors_preset(Control.PRESET_FULL_RECT)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	_invoice = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.96, 0.93, 0.96)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	sb.shadow_size = 18
	sb.shadow_color = Color(0, 0, 0, 0.35)
	_invoice.add_theme_stylebox_override("panel", sb)
	_invoice.set_anchors_preset(Control.PRESET_CENTER)
	_invoice.custom_minimum_size = Vector2(520, 0)
	_invoice_text = RichTextLabel.new()
	_invoice_text.bbcode_enabled = true
	_invoice_text.fit_content = true
	_invoice_text.custom_minimum_size = Vector2(520, 0)
	_invoice_text.add_theme_color_override("default_color", Color(0.12, 0.12, 0.12))
	_invoice_text.add_theme_font_size_override("normal_font_size", 18)
	_invoice_text.add_theme_font_size_override("bold_font_size", 20)
	_invoice_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_invoice.add_child(_invoice_text)
	_invoice.visible = false
	_invoice.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			if _done:
				_done = false
				_invoice.visible = false
				_reset_all()
			else:
				click())
	add_child(_invoice)
	_invoice.resized.connect(func() -> void:
		_invoice.position = (get_viewport().get_visible_rect().size - _invoice.size) * 0.5)


func _update_bar() -> void:
	if _bar == null or rooms.is_empty():
		return
	var room: Dictionary = rooms[room_i]
	var dots := ""
	for k: int in per_room:
		dots += "●" if k >= shots else "○"
	var bn := ""
	if banor.size() > 1:
		bn = "Bana %d/%d: %s · " % [bana_i + 1, banor.size(), String((banor[bana_i] as Dictionary).get("name", ""))]
	_bar.text = "%s   %s%s   %s   Skada: %s kr" % [String(data.get("title", "PANG!")), bn, String(room.get("name", "")), dots, _kr(total)]
	if brk != null and brk.has_method("is_ready") and not bool(brk.call("is_ready")):
		_bar.text += "   (laddar ...)"
		_bar_wait = true


## Flytande "+399 kr" där det gick sönder.
func _pop(at: Vector3, text: String, note: String) -> void:
	if not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(at):
		return
	var l := Label.new()
	l.text = text if note == "" else "%s  %s" % [text, note]
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3) if note != "kedjereaktion" else Color(1.0, 0.5, 0.3))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	_feed.add_child(l)
	var sp := cam.unproject_position(at) + Vector2(-30, -20)
	var now := Time.get_ticks_msec()
	_recent = _recent.filter(func(r: Array) -> bool: return now - int(r[1]) < 900)
	var moved := true
	while moved:
		moved = false
		for r: Array in _recent:
			if (r[0] as Vector2).distance_to(sp) < 26.0:
				sp.y -= 28.0
				moved = true
	_recent.append([sp, now])
	l.position = sp
	var tw := l.create_tween()
	if _calm():
		# skjutbanans kamera ser rörlig text som nya hål: beloppet står still och tonar bort snabbt
		tw.tween_interval(1.2)
		tw.tween_property(l, "modulate:a", 0.0, 0.4)
	else:
		tw.tween_property(l, "position:y", l.position.y - 60.0, 1.6).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(l, "modulate:a", 0.0, 1.6).set_delay(0.6)
	tw.tween_callback(l.queue_free)


## Stillbild (värdens --still): det ska röra sig så lite som möjligt utöver det skotten gör.
func _calm() -> bool:
	return main != null and main.has_node("RemoteShots") and "--still" in OS.get_cmdline_user_args()


func _pop_center(title: String, sub: String) -> void:
	var l := Label.new()
	l.text = title + "\n" + sub
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 8)
	_feed.add_child(l)
	l.size = Vector2(get_viewport().get_visible_rect().size.x, 120)
	l.position = Vector2(0, get_viewport().get_visible_rect().size.y * 0.35)
	var tw := l.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


static func _kr(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	var n := s.length()
	for i: int in n:
		out += s[i]
		var left := n - 1 - i
		if left > 0 and left % 3 == 0:
			out += " "
	return out
