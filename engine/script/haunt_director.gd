extends Node
const Prof = preload("res://engine/core/prof.gd")

signal fired(id: String, haunt: Dictionary) ## en händelse har börjat (rädsla, statistik)
## Händelseregissören: en bank av spökhändelser (katalogtypen "haunt") som slumpas under spelets gång.
## En intensitet vandrar mellan lugn, oro, aktivitet och storm, så ibland händer inget och ibland mycket.
## En händelse har krav (inne/ute, mål i närheten: en kran, en spegel, en dörr, ett fönster, en trappa ...,
## i synfältet eller bakom) och en tidslinje av steg. Stegen är motorns vokabulär:
##   sound {sound, at: target|behind|near|far_room|above|below|outside|player, db}
##   effect {name}            målnodens haunt(name, env) (kranen rinner, lampan gungar, boken faller ...)
##   door {vel}               knuffar måldörren (positivt öppnar, negativt stänger)
##   torch {mode: flicker|off, s}
##   figure {path: window|cross|stairs_down|stand|outside_run|corner|charge, s, speed, chase?, keep_m?}
##   clear: alla figurer försvinner
##   figure {mirror_only: true}: syns bara i speglar och glas; {vanish_turn: true}: borta när man vänder sig om
##   figurvägen "behind": står bakom en, vänd mot en
##   debris {at: ahead|target, n}: puts faller från taket
##   strike {near, if_storm}: blixt via vädret (om det finns åska, eller alltid med if_storm: false)
##   react {s}                kameran (på tur) vänder sig snabbt mot händelsen och söker av med lampan
##   glass_write {text: [..], mirror, reach_m, fog_s, write_s, hold_s}: imma växer på en hel glasruta framför
##     en och ett finger skriver i den (spegelvänt = från utsidan); sätter platsen "spot" för följande ljud
##   sound {at: "spot"}: där förra steget hände (rutan, avtrycken, texten)
##   wall_write {text: [..], style, size, at: behind|ahead, reach_m}: en text målas på väggen bakom en (eller framför,
##     om man inte ser dit) med klottrets bokstäver; ligger kvar. Sätter "spot".
##   footprints {from_m, stop_m, every, sound, db: [långt, nära], dry_after, dry_s}: våta fotspår av bara fötter
##     kommer gående mot en (i blickens riktning, på fritt golv) och stannar framför en; torkar bort. Sätter "spot".
##   creep {s, gap, step_m, stop_m, sound, db, face}: målet (en stol) flyttas närmare bara när man inte ser det
##   face_all {name, radius, same_room}: alla föremål med effekten name som man inte ser vänds mot en
##   in_wall {s, every, lead_m, sound, thump, knock, db}: något kravlar inuti väggen intill, längs väggen mot en
##     och uppåt; sist ett knack vid huvudet. Sätter "spot".
##   under_door {s, walk_s, light, sound, db}: ljus under måldörren (target {door, closed}); fötternas skuggor
##     kommer och stannar bakom den; ljuset slocknar tvärt. Sätter "spot".
##   hush {s, fade}: omgivningens ljud dör bort (bara andningen kvar)
##   prints_around {count, cluster, tint}: handavtryck på väggarna runt en
## Ett steg som inte kan göras där man står (ingen vägg, ruta, dörr eller golv) avbryter resten av händelsen.
## Inga händelser är skrivna i motorn: allt står i content/haunts/*.json, även ljuden (inga standardljud).

const Reflections = preload("res://engine/presentation/reflections.gd")
const Catalog = preload("res://engine/core/catalog.gd")

const HANDPRINT = preload("res://engine/presentation/shaders/handprint.gdshader")
const UNDER_DOOR = preload("res://engine/presentation/shaders/under_door.gdshader")
const FOOTPRINT = preload("res://engine/presentation/shaders/footprint.gdshader")
const GLASS_FOG = preload("res://engine/presentation/shaders/glass_fog.gdshader")
const Lettering = preload("res://engine/presentation/lettering.gd")
var _graffiti_at: Array = [] ## klottrets platser, för att inte skriva ovanpå
var _walks: Array = [] ## osynliga gångare som lämnar våta fotspår: {pts, i, next, every, sound, db0, db1}
var _creeps: Array = [] ## föremål som kryper närmare när man inte ser: {node, until, next, step, stop, sound, db, moves}
var _doorlights: Array = [] ## ljus under en stängd dörr med fötter som kommer: {mat, mi, t, s, side, ...}
var _crawls: Array = [] ## något som kravlar inuti väggen bredvid en: {left, until, s, next, every, sound, thump, db}
var _wet: Array = [] ## våta fotspår som torkar: [material, ålder, börjar torka, torkar på]
var aborted_count := {} ## id -> hur många gånger händelsen avbrutits (verifieringen rapporterar det)
var _abort := false ## ett steg som inte kunde göras (ingen vägg, ingen ruta): resten av händelsen hoppas över
var _spot := Vector3.INF ## där senaste platssteget hände (imman på glaset ...), för ljud med at "spot"
var enabled := true
## glimt för alla gestalter som inte själva säger något (bankens "figure_glimpse"): [syns, borta min, borta max] s
var glimpse_default: Array = []
var presence_count := {} ## närvaro -> hur många gånger den har visat sig
var seen_doors := {} ## dörrindex -> [tid man såg den, läge då]
var _seen_tick := 0.0
var _stand_d := 0.0
var auto := true # false: inga slumpade händelser (bara fire(id)), t.ex. vid verifiering
var ctx: Object = null
var audio: Object = null
var player: Object = null # main: react_to(pos, s), torch_event(mode, s), eye_height()
var world_root: Node3D = null
var haunts: Array = []
var targets := {} # effektnamn -> Array[Node3D]
var tension := 0.0
var mode := "lugnt"
var hlog := "--haunt-log" in OS.get_cmdline_user_args()
var storm := "--haunt-storm" in OS.get_cmdline_user_args() # test: alltid storm
var last := ""
var fired_count := {}
var _cool := {}
var _mode_left := 0.0
var _target_tension := 0.0
var _active: Array = [] # {"h", "t", "steps_done", "pos", "target"}
var _figures: Array = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _since := 0.0
var _figure_script: Script = null
var _forcing := false
var force_target: Dictionary = {}
var _last_snd := Vector3.INF # där händelsens senaste ljud spelades (react vänder sig dit)
var _last_snd_t := -99.0 # framtvingat mål för fire(id) (verifiering): annars väljs ett slumpat giltigt

const MODES := {
	"lugnt": [0.0, 0.15, 50.0, 120.0],
	"oroligt": [0.25, 0.45, 40.0, 90.0],
	"aktivt": [0.55, 0.8, 30.0, 70.0],
	"storm": [0.9, 1.0, 20.0, 40.0],
}


func setup(world_ctx: Object, root: Node3D, audio_dir: Object, main: Object, ids: Array, seed_value: int) -> void:
	ctx = world_ctx
	world_root = root
	audio = audio_dir
	player = main
	_rng.seed = seed_value
	haunts.clear()
	targets.clear()
	_active.clear()
	for f in _figures:
		(f["node"] as Node).queue_free()
	_figures.clear()
	var cat: Object = Catalog.shared()
	var all: Array = cat.of_type("haunt")
	for h in all:
		if ids.is_empty() or _matches(h, ids):
			haunts.append(h)
	_collect(root, cat)
	if audio and audio.has_method("require"):
		var sids := {}
		for hh in haunts:
			# alla ljud som ett steg nämner (sound, thump, knock, step_sound ...): värden som är ljud-id
			for st in hh.get("steps", []):
				for key in st:
					if st[key] is String and (st[key] as String).begins_with("sound."):
						sids[st[key]] = true
		# föremålens effekter: skriptets konstant SOUNDS (motorn känner inte till innehållets skript)
		for lst in targets.values():
			for nd in lst:
				# skriptet och dess basskript: SOUNDS (gemensamma) och SOUNDS_EXTRA (det egna föremålets)
				var scr: Script = (nd as Object).get_script()
				while scr:
					var cm: Dictionary = scr.get_script_constant_map()
					for sx in cm.get("SOUNDS", []) + cm.get("SOUNDS_EXTRA", []):
						sids[sx] = true
					scr = scr.get_base_script()
				break
		audio.require(sids.keys())
	_figure_script = load("res://content/kinds/shadow_figure/figure.gd") if ResourceLoader.exists("res://content/kinds/shadow_figure/figure.gd") else null
	mode = "lugnt"
	_mode_left = _rng.randf_range(25.0, 45.0)
	_target_tension = 0.05
	if hlog:
		var counts := {}
		for k in targets:
			counts[k] = (targets[k] as Array).size()
		print("HAUNT %d händelser, mål %s" % [haunts.size(), counts])


## ids: katalog-id eller taggar ("tag:asylum") som väljer händelser ur banken.
static func _matches(h: Dictionary, ids: Array) -> bool:
	for i in ids:
		var s := String(i)
		if s.begins_with("tag:") and s.substr(4) in h.get("tags", []):
			return true
		if s == h["id"] or "haunt." + s == h["id"]:
			return true
	return false


func _collect(n: Node, cat: Object) -> void:
	for c in n.get_children():
		if c.has_meta("entity") and c.has_method("haunt"):
			var e: Dictionary = c.get_meta("entity")
			var m: Dictionary = cat.get_entry(cat.resolve(e["kind"], "kind"))
			c.set_meta("haunt_manifest", m)
			for eff in m.get("haunt", []):
				if not targets.has(eff):
					targets[eff] = []
				targets[eff].append(c)
		if c.get_child_count() > 0 and not c.has_meta("entity"):
			_collect(c, cat)


func _process(delta: float) -> void:
	Prof.begin("haunt")
	_process_body(delta)
	Prof.end("haunt")


func _process_body(delta: float) -> void:
	if ctx == null or haunts.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# pågående händelser och figurer spelas klart även när slumpen är avstängd (bilder, --haunt-fire)
	_run_active(delta, cam)
	_move_figures(delta, cam)
	if not _walks.is_empty() or not _wet.is_empty():
		_walk_prints(delta)
	if not _creeps.is_empty():
		_creep(delta, cam)
	if not _crawls.is_empty():
		_crawl(delta, cam)
	if not _doorlights.is_empty():
		_door_light(delta)
	if not enabled:
		return
	_t += delta
	_remember_seen(delta, cam)
	if not auto:
		return
	_since += delta
	_update_tension(delta)
	# hur ofta: nästan aldrig i lugnet, tätt i stormen
	var per_min := 0.25 + 7.0 * tension * tension
	if _t > (2.0 if storm else 15.0) and _rng.randf() < per_min / 60.0 * delta and _since > 4.0:
		_try_fire(cam)


## Minnet av vad man har sett: dörrar i synfältet (nära) med läge och tid, så att något kan ha ändrats när man
## kommer tillbaka (target {"door": true, "seen_ago": [min s, max s]}, steg door med "set": "flip").
func _remember_seen(delta: float, cam: Camera3D) -> void:
	_seen_tick -= delta
	if _seen_tick > 0.0 or ctx.get("structure") == null:
		return
	_seen_tick = 0.5
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	for i in ctx.structure.doors.size():
		var d: Dictionary = ctx.structure.doors[i]
		if d["fixed"]:
			continue
		var hp: Vector2 = d["hinge"]
		var p := Vector3(hp.x, float(d["y0"]) + 1.2, hp.y)
		if p.distance_to(eye) > 9.0 or absf(p.y - eye.y) > 1.6:
			continue
		if fwd.dot((p - eye).normalized()) < 0.6:
			continue
		if ctx.structure.blocked_line(Vector2(eye.x, eye.z), Vector2(p.x, p.z), eye.y - 0.2, 0.3):
			continue
		seen_doors[i] = [_t, float(d["theta"])]


func _update_tension(delta: float) -> void:
	_mode_left -= delta
	if storm:
		mode = "storm"
		_target_tension = 1.0
		tension = 1.0
		return
	if _mode_left <= 0.0:
		var r := _rng.randf()
		mode = "lugnt" if r < 0.38 else ("oroligt" if r < 0.7 else ("aktivt" if r < 0.92 else "storm"))
		var md: Array = MODES[mode]
		_target_tension = _rng.randf_range(md[0], md[1])
		_mode_left = _rng.randf_range(md[2], md[3])
		if hlog:
			print("HAUNT läge %s (%.2f) i %.0f s" % [mode, _target_tension, _mode_left])
	tension = lerpf(tension, _target_tension, 1.0 - exp(-delta * 0.3))


## Tvingar fram en händelse (regler, test): id eller tom för valfri.
func fire(id: String = "") -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or not enabled:
		return false
	_forcing = id != ""
	var ok := _try_fire(cam, id)
	_forcing = false
	return ok


func _try_fire(cam: Camera3D, only: String = "") -> bool:
	var eye := cam.global_position
	var feet: Vector3 = eye - Vector3(0, player.eye_height() if player else 1.65, 0)
	var room: Dictionary = ctx.structure.room_at(feet.x, feet.z, feet.y + 0.9) if ctx.get("structure") != null else {}
	var cands: Array = []
	var weights: Array = []
	for h in haunts:
		if only != "" and h["id"] != only and "haunt." + only != h["id"]:
			continue
		var band: Array = h.get("intensity", [0.0, 1.0])
		if only == "" and (tension < float(band[0]) - 0.05 or tension > float(band[1]) + 0.05):
			continue
		if only == "" and _t < float(_cool.get(h["id"], -1e9)):
			continue
		if only == "" and int(fired_count.get(h["id"], 0)) >= int(h.get("max_per_run", 99)):
			continue
		var wh: String = h.get("where", "any")
		if wh == "indoor" and room.is_empty() or wh == "outdoor" and not room.is_empty():
			continue
		var fl: Array = h.get("floors", [])
		if not fl.is_empty() and (room.is_empty() or not (String(room.get("floor", "")) in fl)):
			continue
		var nfl: Array = h.get("not_floors", [])
		if not nfl.is_empty() and not room.is_empty() and String(room.get("floor", "")) in nfl:
			continue
		var rt: Array = h.get("room_types", [])
		if not rt.is_empty() and (room.is_empty() or not (room.get("type", "") in rt)):
			continue
		var tg := _pick_target(h, cam, feet)
		if tg.is_empty() and h.has("target"):
			continue
		cands.append([h, tg])
		weights.append(float(h.get("weight", 1.0)))
	if cands.is_empty():
		return false
	var total := 0.0
	for w in weights:
		total += w
	var r := _rng.randf() * total
	var pick: Array = cands[0]
	for i in cands.size():
		r -= weights[i]
		if r <= 0.0:
			pick = cands[i]
			break
	var hh: Dictionary = pick[0]
	_cool[hh["id"]] = _t + float(hh.get("cooldown_s", 90.0))
	fired_count[hh["id"]] = int(fired_count.get(hh["id"], 0)) + 1
	fired.emit(String(hh["id"]), hh)
	_since = 0.0
	_spot = Vector3.INF # platsen hör till händelsen: en gammal plats får inte återanvändas
	_active.append({"h": hh, "t": 0.0, "done": 0, "target": pick[1]})
	last = String(hh["id"]).get_file()
	if hlog:
		print("HAUNT t=%.0f %s [%s %.2f] mål %s" % [_t, hh["id"], mode, tension, (pick[1] as Dictionary).get("pos", "-")])
	return true


## Mål: {"pos": Vector3, "node"?, "door"?, "window"?, "stair"?}
func _pick_target(h: Dictionary, cam: Camera3D, feet: Vector3) -> Dictionary:
	if not h.has("target"):
		return {}
	if _forcing and not force_target.is_empty():
		return force_target
	var tdef: Dictionary = h["target"]
	var dist: Array = h.get("distance", [1.5, 12.0])
	var want_view: Variant = h.get("in_view", null)
	var list: Array = target_list(h, feet)
	var ok: Array = []
	var near_ok: Array = []
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	for c2 in list:
		var p: Vector3 = c2["pos"]
		var d2 := Vector2(p.x - feet.x, p.z - feet.z).length()
		if d2 < float(dist[0]) or d2 > float(dist[1]):
			continue
		if h.get("same_floor", true) and absf(p.y - (feet.y + 1.2)) > 2.2 and not tdef.has("stairs"):
			continue
		near_ok.append(c2)
		if want_view != null:
			var dirv := (p - eye).normalized()
			# sikt i ögonhöjd (smalt band), så att ett fönsterbräde eller en säng inte räknas som vägg
			var seen: bool = fwd.dot(dirv) > 0.8 and not ctx.structure.blocked_line(Vector2(eye.x, eye.z), Vector2(p.x, p.z), (eye.y + p.y) * 0.5, 0.3)
			if bool(want_view) != seen:
				continue
		ok.append(c2)
	# framtvingad: ta närmaste även om den inte syns (men aldrig för något som ska ha ändrats utom synhåll)
	if ok.is_empty() and _forcing and want_view != null and not tdef.has("seen_ago"):
		# framtvingad: ta närmaste även om den inte syns
		var best := 1e9
		for c3 in near_ok:
			var dd := (c3["pos"] as Vector3).distance_to(eye)
			if dd < best:
				best = dd
				ok = [c3]
	if ok.is_empty():
		return {}
	return ok[_rng.randi() % ok.size()]


## Alla tänkbara mål för en händelse (utan avstånds- och siktkrav). feet: för mål som beror på var man står.
func target_list(h: Dictionary, feet: Vector3) -> Array:
	var tdef: Dictionary = h.get("target", {})
	var list: Array = []
	if tdef.has("effect"):
		for nd in targets.get(tdef["effect"], []):
			if is_instance_valid(nd):
				var pend := (nd as Node).get_node_or_null("Pendant") as Node3D
				var tp: Vector3 = pend.global_position - Vector3(0, 0.6, 0) if pend else (nd as Node3D).global_position + Vector3(0, float(tdef.get("lift", 1.0)), 0)
				list.append({"pos": tp, "node": nd})
	elif tdef.has("door"):
		# dörrar som kan röra sig åt det håll händelsen vill (inte stänga en stängd dörr)
		var want_vel := 0.0
		for st0 in h.get("steps", []):
			if st0.get("do", "") == "door":
				want_vel = float(st0.get("vel", 0.0))
				break
		for i in ctx.structure.doors.size():
			var d: Dictionary = ctx.structure.doors[i]
			if d["fixed"]:
				continue
			if want_vel < 0.0 and float(d["theta"]) < float(d["min"]) + 0.3:
				continue
			if tdef.get("closed", false) and absf(float(d["theta"]) - float(d["min"])) > 0.05:
				continue
			if want_vel > 0.0 and float(d["theta"]) > float(d["max"]) - 0.3:
				continue
			var sa: Array = tdef.get("seen_ago", [])
			if not sa.is_empty():
				var sd: Array = seen_doors.get(i, [])
				if sd.is_empty() or _t - float(sd[0]) < float(sa[0]) or _t - float(sd[0]) > float(sa[1]):
					continue
				# bara om den då stod tydligt öppen eller stängd (annars märks ingen skillnad)
				var mid := (float(d["min"]) + float(d["max"])) * 0.5
				if absf(float(sd[1]) - mid) < (float(d["max"]) - float(d["min"])) * 0.25:
					continue
			var hp: Vector2 = d["hinge"]
			list.append({"pos": Vector3(hp.x, float(d["y0"]) + 1.2, hp.y), "door": i})
	elif tdef.has("locked"):
		# låsta dörrar med titthål: målet är fönstret (man står och lyser in)
		for b in ctx.structure.buildings.values():
			for lk in b.get("locked", []):
				list.append({"pos": lk["pos"], "locked": lk})
	elif tdef.has("window"):
		for b in ctx.structure.buildings.values():
			for w in b.get("windows", []):
				var c: Vector2 = w["c"]
				# källarfönster tittar rakt in i marken: där syns ingen utanför
				if float(w["y0"]) < ctx.height(c.x, c.y) + 0.2:
					continue
				list.append({"pos": Vector3(c.x, (float(w["y0"]) + float(w["y1"])) * 0.5, c.y), "window": w})
	elif tdef.has("stairs"):
		for b2 in ctx.structure.buildings.values():
			for s in b2.get("stairs", []):
				# trappans överkant (där gestalten börjar springa ner), inte trapphusets mitt: där står mellanväggen
				var lanes: Array = s.get("lanes", [])
				var head: Vector3
				if lanes.size() >= 2:
					head = _lane_pt(lanes[1], true)
				else:
					var sr: Rect2 = s["rect"]
					head = Vector3(sr.get_center().x, 0, sr.get_center().y)
				list.append({"pos": Vector3(head.x, float(s["y1"]) + 1.0, head.z), "stair": s})
	elif tdef.has("room"):
		var r0: Dictionary = ctx.structure.room_at(feet.x, feet.z, feet.y + 0.3)
		if not r0.is_empty():
			var rc: Rect2 = r0["rect"]
			list.append({"pos": Vector3(rc.get_center().x, float(r0["y"]) + 1.2, rc.get_center().y), "room": r0})
	return list


func _run_active(delta: float, cam: Camera3D) -> void:
	for a in _active:
		a["t"] = float(a["t"]) + delta
		var steps: Array = a["h"].get("steps", [])
		while int(a["done"]) < steps.size() and float(steps[int(a["done"])].get("t", 0.0)) <= float(a["t"]):
			_step(steps[int(a["done"])], a["target"], cam)
			a["done"] = int(a["done"]) + 1
			if _abort:
				_abort = false
				a["done"] = steps.size()
				var aid := String(a["h"].get("id", ""))
				aborted_count[aid] = int(aborted_count.get(aid, 0)) + 1
				# en tystnad som händelsen började med släpps (annars blir det tyst för ingenting)
				if audio and audio.has_method("hush"):
					for st0 in steps:
						if st0.get("do", "") == "hush":
							audio.hush(0.0, 3.0)
							break
				if hlog:
					print("HAUNT %s avbruten" % a["h"].get("id", ""))
	_active = _active.filter(func(a): return int(a["done"]) < (a["h"].get("steps", []) as Array).size())


func _step(st: Dictionary, tg: Dictionary, cam: Camera3D) -> void:
	var pos: Vector3 = tg.get("pos", cam.global_position)
	match st.get("do", ""):
		"sound":
			var at: Variant = st.get("at", "target")
			if at is String and at == "target":
				at = [pos.x, pos.y, pos.z]
			elif at is String and at == "spot":
				if _spot == Vector3.INF:
					return
				at = [_spot.x, _spot.y, _spot.z]
			if audio:
				var pl: Variant = audio.play(st["sound"], at, float(st.get("db", -6.0)))
				if pl != null and is_instance_valid(pl):
					_last_snd = (pl as Node3D).global_position
					_last_snd_t = _t
		"effect":
			var nd: Node = tg.get("node")
			if nd and is_instance_valid(nd):
				nd.haunt(st["name"], {"audio": audio, "rng": _rng, "ctx": ctx, "cam": cam, "manifest": nd.get_meta("haunt_manifest", {})})
		"effect_all":
			# samma effekt på alla föremål som har den, inom radius från kameran (huvudströmbrytaren)
			var rad := float(st.get("radius", 30.0))
			for nd2 in targets.get(st["name"], []):
				if is_instance_valid(nd2) and (nd2 as Node3D).global_position.distance_to(cam.global_position) < rad:
					var env2 := {"audio": audio, "rng": _rng, "ctx": ctx, "cam": cam, "manifest": (nd2 as Node).get_meta("haunt_manifest", {}), "hold_s": float(st.get("hold_s", 1.4))}
					(nd2 as Node).set("busy", false)
					nd2.haunt(st["name"], env2)
		"door":
			if tg.has("door") and String(st.get("set", "")) != "":
				# tyst och direkt: den som var öppen är stängd, den stängda står öppen (bara när man inte ser)
				var dd: Dictionary = ctx.structure.doors[int(tg["door"])]
				var was: float = (seen_doors.get(int(tg["door"]), [0.0, float(dd["theta"])]) as Array)[1]
				var mid := (float(dd["min"]) + float(dd["max"])) * 0.5
				var to := float(dd["min"]) if String(st["set"]) == "close" or (String(st["set"]) == "flip" and was > mid) else float(dd["max"]) * 0.85
				dd["theta"] = to
				dd["vel"] = 0.0
				if hlog:
					print("HAUNT ändrad dörr %s: %.2f -> %.2f" % [dd["id"], was, to])
			elif tg.has("door"):
				ctx.structure.nudge_door(int(tg["door"]), float(st.get("vel", -1.2)))
		"torch":
			if player and player.has_method("torch_event"):
				player.torch_event(st.get("mode", "flicker"), float(st.get("s", 1.0)))
		"react":
			if player and player.has_method("react_to"):
				# mot ljudet om det nyss hördes någon annanstans (andning bakom en), annars mot målet
				var rp := pos
				if st.get("at", "sound") == "sound" and _last_snd != Vector3.INF and _t - _last_snd_t < 3.0:
					rp = _last_snd
				player.react_to(rp, float(st.get("s", 3.0)))
		"figure":
			_spawn_figure(st, tg, cam)
		"hush":
			# allt ljud från omgivningen dör bort (vind, surr, droppar): bara andningen kvar
			if audio and audio.has_method("hush"):
				audio.hush(float(st.get("s", 8.0)), float(st.get("fade", 1.5)))
		"prints_around":
			_prints_around(st, cam)
		"footprints":
			_footprints(st, cam)
		"under_door":
			if tg.has("door"):
				_under_door(st, int(tg["door"]), cam)
			else:
				_abort = true
		"in_wall":
			_crawls.append({"left": float(st.get("s", 8.0)), "s": float(st.get("s", 8.0)), "next": 0.0, "every": float(st.get("every", 0.5)),
				"sound": String(st.get("sound", "")), "thump": String(st.get("thump", "")), "knock": String(st.get("knock", "")),
				"db": float(st.get("db", -8.0)), "lead": float(st.get("lead_m", 3.0)), "side": 0.0})
		"face_all":
			# alla föremål med effekten inom radius som man inte ser vänds mot en (stolarna i rummet)
			_face_all(st, cam)
		"creep":
			# målet (en stol, en rullstol) kryper närmare, bara när man inte ser det
			var cn: Node = tg.get("node")
			if cn and is_instance_valid(cn) and cn is Node3D:
				_creeps.append({"node": cn, "until": _t + float(st.get("s", 60.0)), "next": float(st.get("gap", 2.0)), "gap": float(st.get("gap", 2.0)),
					"step": float(st.get("step_m", 0.55)), "stop": float(st.get("stop_m", 1.2)), "sound": String(st.get("sound", "")),
					"db": float(st.get("db", -16.0)), "face": bool(st.get("face", true)), "moves": 0})
		"glass_write":
			_glass_write(st, cam)
		"wall_write":
			_wall_write(st, cam)
		"debris":
			_debris(st, tg, cam)
		"print":
			# ett handavtryck på insidan av glaset i en låst dörr (blir kvar)
			if tg.has("locked") and world_root != null:
				var lk: Dictionary = tg["locked"]
				var n3 := Vector3((lk["n"] as Vector2).x, 0, (lk["n"] as Vector2).y)
				var al := Vector3(-n3.z, 0, n3.x)
				var mi := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2(0.14, 0.24) * _rng.randf_range(0.9, 1.08)
				mi.mesh = qm
				var sm := ShaderMaterial.new()
				sm.shader = HANDPRINT
				sm.set_shader_parameter("size", qm.size)
				sm.set_shader_parameter("seed", _rng.randf() * 50.0)
				sm.set_shader_parameter("smear", _rng.randf_range(0.2, 0.7))
				var tint: Array = st.get("tint", [0.36, 0.34, 0.3, 0.55])
				sm.set_shader_parameter("tint", Color(tint[0], tint[1], tint[2], tint[3]))
				mi.material_override = sm
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				world_root.add_child(mi)
				var c: Vector3 = (lk["glass"] as Vector3) - n3 * 0.012 + al * _rng.randf_range(-0.06, 0.06) + Vector3(0, _rng.randf_range(-0.05, 0.05), 0)
				mi.global_position = c
				mi.look_at(c - n3, Vector3.UP)
				mi.rotate_object_local(Vector3(0, 0, 1), _rng.randf_range(-0.5, 0.5))
				if hlog:
					print("HAUNT handavtryck vid %s" % c)
		"clear":
			# alla figurer borta (t.ex. i ett blixtsken)
			for f in _figures:
				if is_instance_valid(f["node"]):
					(f["node"] as Node).queue_free()
				f["dead"] = true
		"strike":
			# en blixt (om vädret har åska eller inte: händelsen bestämmer)
			var wth: Variant = player.get("weather") if player else null
			if wth != null and (wth as Object).has_method("strike") and (not st.get("if_storm", true) or float((wth as Object).get("per_min")) > 0.0):
				(wth as Object).strike(float(st.get("near", 1.0)))


## Handavtryck på väggarna runt en (som om något gått runt en i mörkret och tagit i väggarna): letar väggar
## inom 2 m i alla riktningar och sätter count avtryck på dem, i ögonhöjd och lägre, våta och mörka.
## En text på väggen bakom en (som någon just skrev medan man tittade åt andra hållet). Väggen hittas som
## avtrycken: gå ut från kameran tills väggens yta; bakom = väggens inåtnormal mot blicken. Klottrets sort
## bygger texten (graffiti/kind.gd) och målaren målar den.
func _wall_write(st: Dictionary, cam: Camera3D) -> void:
	_spot = Vector3.INF
	if world_root == null:
		return
	var eye := cam.global_position
	var feet_y: float = eye.y - (player.eye_height() if player else 1.65)
	var e2 := Vector2(eye.x, eye.z)
	var fw3 := -cam.global_transform.basis.z
	var fw2 := Vector2(fw3.x, fw3.z).normalized()
	var want_behind := String(st.get("at", "behind")) == "behind"
	var reach := float(st.get("reach_m", 3.5))
	var texts: Array = (st.get("text", ["BAKOM DIG"]) as Array).duplicate()
	for ti in range(texts.size() - 1, 0, -1):
		var tj := _rng.randi() % (ti + 1)
		var tmp: Variant = texts[ti]
		texts[ti] = texts[tj]
		texts[tj] = tmp
	var gp := {"text": "", "style_id": String(st.get("style", "")), "palette": int(st.get("palette", 2)), "seed": _rng.randi() % 997,
		"size": float(st.get("size", 0.36)), "slant": _rng.randf_range(-0.06, 0.06), "opacity": 0.95}
	var graf: Script = load("res://content/kinds/graffiti/kind.gd")
	var halves: Array = []
	for tx in texts:
		gp["text"] = tx
		halves.append((graf.size_of(gp) as Vector2).x * 0.5)
	# texten får krympa för att få plats mellan dörrarna, men inte under min_size (då går den inte att läsa)
	var base_size := float(gp["size"])
	var min_k := float(st.get("min_size", 0.16)) / base_size
	var min_half: float = float(halves.min()) * min_k
	# klottret som redan finns: inte ovanpå (då går det inte att läsa)
	if _graffiti_at.is_empty() and player != null:
		for e in (player.get("layout") as Dictionary).get("entities", []):
			if String(e.get("kind", "")) == "graffiti":
				_graffiti_at.append(Vector3(float(e["x"]), float(e["y"]), float(e["z"])))
	var best: Array = []
	var best_s := -9.0
	# först där inget klotter finns; finns ingen sådan vägg får texten skrivas över klottret
	for pass_i in 2:
		if not best.is_empty():
			break
		var avoid := pass_i == 0
		for k in 36:
			var a := TAU * float(k) / 36.0
			var dir := Vector2(cos(a), sin(a))
			var facing := dir.dot(fw2)
			if (want_behind and facing > 0.25) or (not want_behind and facing < 0.6):
				continue
			var d := 0.3
			while d < reach:
				var q := e2 + dir * d
				var po: Vector2 = ctx.structure.push_out(q, feet_y, 0.03, 1.8)
				if po != q:
					var nw := (po - q).normalized()
					# hur långt väggen är rak och fri åt vardera hållet (dörrar, hörn, pelare och klotter stoppar)
					var hit := po - nw * 0.027
					var tg := Vector2(-nw.y, nw.x)
					var free := [0.0, 0.0]
					for side in 2:
						var sg := -1.0 if side == 0 else 1.0
						var ext := 0.0
						while ext < 2.0:
							var e1 := ext + 0.1
							var qa := hit + tg * sg * e1 + nw * 0.06
							var qb := hit + tg * sg * e1 - nw * 0.05
							if ctx.structure.push_out(qa, feet_y, 0.03, 1.8) != qa or ctx.structure.push_out(qb, feet_y, 0.03, 1.8) == qb:
								break
							var blocked := false
							for g3: Vector3 in _graffiti_at:
								if absf(g3.y - (feet_y + 1.5)) > 1.4:
									continue
								var rel := Vector2(g3.x, g3.z) - hit
								# samma sida av väggen (klottret sitter på ytan, mitt emot räknas inte)
								if avoid and rel.dot(nw) > -0.08 and rel.dot(nw) < 0.3 and absf(rel.dot(tg) - sg * e1) < 0.25:
									blocked = true
							if blocked:
								break
							ext = e1
						free[side] = ext
					var fh: float = (float(free[0]) + float(free[1])) * 0.5
					if fh >= min_half:
						var ctr: Vector2 = hit + tg * (float(free[1]) - float(free[0])) * 0.5
						var sc := (-facing if want_behind else facing) - absf(d - 1.8) * 0.2 + fh * 0.3
						if sc > best_s:
							best_s = sc
							best = [ctr, nw, fh]
					break
				d += 0.03
	if best.is_empty():
		if hlog:
			print("HAUNT wall_write: ingen vägg")
		_abort = true
		return
	var hp: Vector2 = best[0]
	var out2: Vector2 = best[1]
	var room_half: float = best[2]
	var text := ""
	for ti in texts.size():
		if float(halves[ti]) * min_k <= room_half:
			text = String(texts[ti])
			gp["size"] = base_size * minf(1.0, room_half / float(halves[ti]))
			break
	gp["text"] = text
	var out3 := Vector3(out2.x, 0, out2.y)
	var cat: Object = Catalog.shared()
	var man: Dictionary = cat.get_entry(cat.resolve("graffiti", "kind"))
	var sty: Object = player.get("style") if player else null
	if man.is_empty() or sty == null:
		return
	var kind: Object = load("res://content/kinds/graffiti/" + String(man.get("script", "kind.gd"))).new()
	var nd: Node3D = kind.node({"id": "haunt_write", "variant": 0}, gp, sty, ctx)
	world_root.add_child(nd)
	var at := Vector3(hp.x, feet_y + float(st.get("height_m", _rng.randf_range(1.25, 1.85))), hp.y)
	nd.look_at_from_position(at, at - out3, Vector3.UP)
	var painter: Node = player.get("painter") if player else null
	if painter != null:
		painter.collect(nd)
	_spot = at
	_last_snd = at
	_last_snd_t = _t
	if hlog:
		print("HAUNT wall_write %s på %s" % [text, at])


## Imma på en hel glasruta framför en (inifrån, samma våning, inte bakom en vägg), och en text som skrivs
## i den med ett finger. Spegelvänd: någon skrev på utsidan, på andra våningen.
func _glass_write(st: Dictionary, cam: Camera3D) -> void:
	_spot = Vector3.INF
	if world_root == null or ctx == null or ctx.get("structure") == null:
		return
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var reach := float(st.get("reach_m", 4.0))
	var best: Array = []
	var best_s := -1.0
	for b in ctx.structure.buildings.values():
		for w in b.get("windows", []):
			var hz: bool = w["horizontal"]
			var outv := Vector3(0, 0, float(w["out"])) if hz else Vector3(float(w["out"]), 0, 0)
			for pane in w.get("intact", []):
				var pc: Vector3 = pane[0]
				var to := pc - eye
				var dist := to.length()
				if dist > reach or dist < 0.4 or absf(to.y) > 1.3:
					continue
				# inifrån, rutan framför och vänd mot en
				if to.dot(outv) < 0.1:
					continue
				var look := to.normalized().dot(fwd)
				if look < 0.35:
					continue
				# fri sikt längs den verkliga siktlinjen (höjden följer linjen: genom dörröppningen, inte överstycket)
				var inner := pc - outv * (float(w.get("t", 0.5)) * 0.62 + 0.15)
				if ctx.structure.sight_blocked(eye, inner):
					continue
				var sc := look / (dist + 0.5)
				if sc > best_s:
					best_s = sc
					best = [pc, pane[1], outv]
	if best.is_empty():
		if hlog:
			print("HAUNT glass_write: ingen hel ruta framför")
		_abort = true
		return
	var pc2: Vector3 = best[0]
	var half: Vector2 = best[1]
	var outv2: Vector3 = best[2]
	var texts: Array = st.get("text", ["HJÄLP"])
	var text := String(texts[_rng.randi() % texts.size()])
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = half * 2.0
	mi.mesh = qm
	var sm := ShaderMaterial.new()
	sm.shader = GLASS_FOG
	sm.set_shader_parameter("size", qm.size)
	sm.set_shader_parameter("mirror", 1.0 if bool(st.get("mirror", true)) else 0.0)
	sm.set_shader_parameter("origin", Vector2(_rng.randf_range(0.4, 0.6), _rng.randf_range(0.35, 0.55)))
	sm.set_shader_parameter("seed", _rng.randf_range(0.0, 50.0))
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(mi)
	var at := pc2 - outv2 * 0.012
	mi.look_at_from_position(at, at + outv2, Vector3.UP)
	_spot = pc2
	if hlog:
		print("HAUNT glass_write %s på %s" % [text, pc2])
	_last_snd = pc2
	_last_snd_t = _t
	# texten målas på grafikkortet (samma bokstäver som klottret, ett fingers stil)
	var painter: Node = player.get("painter") if player else null
	if painter != null:
		var cat: Object = Catalog.shared()
		var sty: Dictionary = cat.get_entry(cat.resolve(String(st.get("style", "")), "graffiti_style"))
		var spec := Lettering.build(text, sty, {"fill": [1.0, 1.0, 1.0]}, _rng.randi() % 1000)
		painter.request("glassfog:" + text, spec, func(tex: Texture2D) -> void:
			if is_instance_valid(mi):
				sm.set_shader_parameter("writing", tex))
	var fog_s := float(st.get("fog_s", 2.6))
	var write_s := float(st.get("write_s", 3.6))
	var hold_s := float(st.get("hold_s", 25.0))
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("fog", v), 0.0, 1.0, fog_s).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("write", v), 0.0, 1.0, write_s)
	tw.tween_interval(hold_s)
	tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("fade", v), 0.0, 1.0, 12.0)
	tw.tween_callback(mi.queue_free)


func _prints_around(st: Dictionary, cam: Camera3D) -> void:
	if world_root == null:
		return
	var eye := cam.global_position
	var feet_y: float = eye.y - (player.eye_height() if player else 1.65)
	var e2 := Vector2(eye.x, eye.z)
	var hits: Array = []
	var nd := 24
	for k in nd:
		var a := TAU * float(k) / nd + _rng.randf_range(-0.1, 0.1)
		var dir := Vector2(cos(a), sin(a))
		# gå ut längs riktningen tills väggens yta (push_out säger var man knuffas ut ur en vägg, med tjockleken)
		var reach := float(st.get("reach_m", 2.2))
		var d := 0.15
		var hit := Vector2.INF
		var into := dir
		while d < reach:
			var q := e2 + dir * d
			var po: Vector2 = ctx.structure.push_out(q, feet_y, 0.03, 1.8)
			if po != q:
				# ytan: knuffpunkten minus radien längs väggens normal; avtrycket vänds efter normalen
				var nw := (po - q).normalized()
				hit = po - nw * 0.027
				into = -nw
				break
			d += 0.02
		if hit == Vector2.INF:
			continue
		hits.append([hit, into])
	# helst på väggarna framför en och åt sidorna (de ska ses när ljuset kommer tillbaka), inte bakom
	var fw3 := -cam.global_transform.basis.z
	var fw2 := Vector2(fw3.x, fw3.z).normalized()
	hits.shuffle()
	hits.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as Vector2).dot(fw2) > (b[1] as Vector2).dot(fw2))
	if hits.is_empty():
		return
	# en klunga på väggen framför (där blicken vänds), resten utspridda runt en
	var n := int(st.get("count", 7))
	var cluster := int(ceil(n * float(st.get("cluster", 0.65))))
	var anchor: Vector2 = hits[0][0]
	var an_in: Vector2 = hits[0][1]
	var tang := Vector2(-an_in.y, an_in.x)
	var places: Array = []
	for i in cluster:
		places.append([anchor + tang * _rng.randf_range(-0.55, 0.55), an_in])
	for i in range(1, mini(hits.size(), n - cluster + 1)):
		places.append(hits[i])
	n = places.size()
	var tint: Array = st.get("tint", [0.13, 0.07, 0.05, 0.92])
	for i in n:
		var h2: Vector2 = places[i][0]
		var d2: Vector2 = places[i][1]
		var n3 := Vector3(d2.x, 0, d2.y)
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.15, 0.26) * _rng.randf_range(0.95, 1.12)
		mi.mesh = qm
		var sm := ShaderMaterial.new()
		sm.shader = HANDPRINT
		sm.set_shader_parameter("size", qm.size)
		sm.set_shader_parameter("seed", _rng.randf() * 50.0)
		sm.set_shader_parameter("smear", _rng.randf_range(0.5, 1.0))
		sm.set_shader_parameter("tint", Color(tint[0], tint[1], tint[2], tint[3]))
		mi.material_override = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(mi)
		var c := Vector3(h2.x, feet_y + _rng.randf_range(0.9, 1.7) - (0.0 if i < cluster else _rng.randf_range(0.0, 0.3)), h2.y)
		mi.global_position = c
		# framsidan mot en (bort från väggen)
		mi.look_at(c + n3, Vector3.UP)
		mi.rotate_object_local(Vector3(0, 0, 1), _rng.randf_range(-0.8, 0.8))
	# ett följande "react" vänder blicken mot det närmaste avtrycket
	if n > 0:
		var h0: Vector2 = hits[0][0]
		_last_snd = Vector3(h0.x, feet_y + 1.3, h0.y)
		_last_snd_t = _t
	if hlog:
		print("HAUNT %d handavtryck runt %s" % [n, eye])


## Våta fotspår av bara fötter som kommer gående mot en, ett i taget med blöta steg, och stannar framför en
## (två fötter bredvid varandra). Ingen syns. Spåren börjar så långt bort det går i blickens riktning (helst rakt
## fram, annars upp till 30 grader åt sidan), på golvet och fritt från väggar. Spåren torkar bort efter en stund.
## st: from_m [min, max], stop_m, every (s mellan stegen), sound, db [långt bort, nära], dry_after, dry_s.
func _footprints(st: Dictionary, cam: Camera3D) -> void:
	if world_root == null:
		return
	var eye := cam.global_position
	var feet_y: float = eye.y - (player.eye_height() if player else 1.65)
	var e2 := Vector2(eye.x, eye.z)
	var f3 := -cam.global_transform.basis.z
	var fw := Vector2(f3.x, f3.z).normalized()
	var rng_m: Array = st.get("from_m", [3.0, 7.0])
	var stop := float(st.get("stop_m", 0.6))
	var best_d := 0.0
	var best_dir := fw
	for k in 5:
		# rakt fram först, sedan växelvis åt sidorna (högst 30 grader: inom synfältet)
		var ang := deg_to_rad(15.0 * float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0))
		var dir := fw.rotated(ang)
		var d := stop
		while d < float(rng_m[1]):
			var q := e2 + dir * d
			if ctx.structure.push_out(q, feet_y, 0.3, 1.8) != q or ctx.structure.room_at(q.x, q.y, feet_y + 0.3).is_empty():
				break
			d += 0.1
		d -= 0.2
		# rakt fram vinner om det räcker; en sida måste vara klart längre
		if d > best_d + (1.5 if k > 0 else 0.0):
			best_d = d
			best_dir = dir
		if k == 0 and d >= float(rng_m[1]) - 0.3:
			break
	if best_d < float(rng_m[0]):
		if hlog:
			print("HAUNT footprints: inget fritt golv (%.1f m)" % best_d)
		_abort = true
		return
	var floor_y := feet_y
	var room: Dictionary = ctx.structure.room_at(eye.x, eye.z, feet_y + 0.3)
	if not room.is_empty():
		floor_y = float(room["y"])
	# stegen från långt bort mot en; foten pekar mot en, vänster och höger om gånglinjen
	var toward := -best_dir
	var side := Vector2(-toward.y, toward.x)
	var stride := 0.55
	var pts: Array = []
	var d2 := best_d
	var left := _rng.randf() < 0.5
	while d2 > stop + 0.05:
		var c := e2 + best_dir * d2 + side * (0.09 if left else -0.09) + Vector2(_rng.randf_range(-0.02, 0.02), _rng.randf_range(-0.02, 0.02))
		pts.append([Vector3(c.x, floor_y + 0.004, c.y), toward.rotated(_rng.randf_range(-0.12, 0.12) + (0.1 if left else -0.1)), left])
		left = not left
		d2 -= stride
	# den sista foten ställs bredvid den förra: den står still framför en
	var lastp: Array = pts[-1]
	var lc: Vector3 = lastp[0]
	var off := side * (0.18 if lastp[2] else -0.18)
	pts.append([lc - Vector3(off.x, 0, off.y), toward.rotated(_rng.randf_range(-0.06, 0.06)), not lastp[2]])
	var db: Array = st.get("db", [-12.0, -3.0])
	_walks.append({"pts": pts, "i": 0, "next": 0.0, "every": float(st.get("every", 0.6)), "sound": String(st.get("sound", "")),
		"db0": float(db[0]), "db1": float(db[1]), "dry_after": float(st.get("dry_after", 12.0)), "dry_s": float(st.get("dry_s", 40.0))})
	if hlog:
		print("HAUNT footprints: %d steg från %.1f m" % [pts.size(), best_d])


func _walk_prints(delta: float) -> void:
	for w in _walks:
		w["next"] = float(w["next"]) - delta
		if float(w["next"]) > 0.0:
			continue
		var pts: Array = w["pts"]
		var i := int(w["i"])
		var pt: Array = pts[i]
		var at: Vector3 = pt[0]
		var dir: Vector2 = pt[1]
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.12, 0.28) * _rng.randf_range(0.97, 1.05)
		mi.mesh = pm
		var sm := ShaderMaterial.new()
		sm.shader = FOOTPRINT
		sm.set_shader_parameter("size", pm.size)
		sm.set_shader_parameter("seed", float(i) * 0.37 + _rng.randf())
		sm.set_shader_parameter("left", 1.0 if pt[2] else 0.0)
		sm.set_shader_parameter("appear", 0.0)
		mi.material_override = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(mi)
		mi.global_position = at
		# planets -z (UV y = 0) är tårna: vänd det mot gångriktningen
		mi.rotation.y = atan2(-dir.x, -dir.y)
		_wet.append([sm, 0.0, float(w["dry_after"]), float(w["dry_s"]), mi])
		var k := float(i) / maxf(1.0, float(pts.size() - 1))
		if audio and String(w["sound"]) != "":
			audio.play(String(w["sound"]), [at.x, at.y + 0.05, at.z], lerpf(float(w["db0"]), float(w["db1"]), k))
		_spot = at + Vector3(0, 0.05, 0)
		_last_snd = _spot
		_last_snd_t = _t
		i += 1
		w["i"] = i
		# den sista foten ställs ner strax efter den förra (den stannar), annars i jämn takt med lite ojämnhet
		w["next"] = (0.28 if i == pts.size() - 1 else float(w["every"]) * _rng.randf_range(0.9, 1.12))
	_walks = _walks.filter(func(w2: Dictionary) -> bool: return int(w2["i"]) < (w2["pts"] as Array).size())
	for e in _wet:
		e[1] = float(e[1]) + delta
		var sm2: ShaderMaterial = e[0]
		sm2.set_shader_parameter("appear", clampf(float(e[1]) / 0.12, 0.0, 1.0))
		sm2.set_shader_parameter("dry", clampf((float(e[1]) - float(e[2])) / float(e[3]), 0.0, 1.0))
		if float(e[1]) > float(e[2]) + float(e[3]):
			(e[4] as Node).queue_free()
	_wet = _wet.filter(func(e2: Array) -> bool: return float(e2[1]) <= float(e2[2]) + float(e2[3]))


## Ljus tänds bakom en stängd dörr och läcker ut på golvet under den. Steg där inne; skuggorna av två fötter
## kommer in i ljuset och stannar mitt framför dörren, på andra sidan. Står kvar. Ljuset slocknar tvärt.
## st: s (hela förloppet), walk_s (fötterna kommer), sound (steg där inne), db, light (styrka)
func _under_door(st: Dictionary, di: int, cam: Camera3D) -> void:
	var d: Dictionary = ctx.structure.doors[di]
	var h: Vector2 = d["hinge"]
	var l: Vector2 = (d["u"] as Vector2) * cos(float(d["theta"])) + (d["n"] as Vector2) * sin(float(d["theta"]))
	var w := float(d["w"])
	var nrm: Vector2 = d["n"]
	var eye := cam.global_position
	var mid := h + l * w * 0.5
	var side := 1.0 if (Vector2(eye.x, eye.z) - mid).dot(nrm) > 0.0 else -1.0
	var out := nrm * side
	var depth := 0.55
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, depth)
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = UNDER_DOOR
	sm.set_shader_parameter("width_m", w)
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(mi)
	var c := mid + out * (depth * 0.5 + 0.03)
	mi.global_position = Vector3(c.x, float(d["y0"]) + 0.006, c.y)
	# planets x längs dörren (UV.x), z utåt (UV.y = 0 på -z, alltså vid tröskeln)
	var bx := Vector3(l.x, 0, l.y)
	var bz := Vector3(out.x, 0, out.y)
	mi.global_basis = Basis(bx, Vector3.UP if bx.cross(Vector3.UP).dot(bz) > 0.0 else Vector3.DOWN, bz).orthonormalized()
	# fötterna kommer från den ena sidan
	var from := -0.3 if _rng.randf() < 0.5 else 1.3
	_doorlights.append({"mat": sm, "mi": mi, "t": 0.0, "s": float(st.get("s", 12.0)), "walk": float(st.get("walk_s", 4.0)),
		"from": from, "stop": 0.5 + _rng.randf_range(-0.08, 0.08), "light": float(st.get("light", 1.6)),
		"sound": String(st.get("sound", "")), "db": float(st.get("db", -12.0)), "next_step": 0.6,
		"at": Vector3(mid.x - out.x * 0.8, float(d["y0"]) + 0.1, mid.y - out.y * 0.8)})
	_spot = Vector3(mid.x, float(d["y0"]) + 1.2, mid.y)
	_last_snd = _spot
	_last_snd_t = _t
	if hlog:
		print("HAUNT under_door %s vid %s" % [d.get("id", di), mi.global_position])


func _door_light(delta: float) -> void:
	for e in _doorlights:
		e["t"] = float(e["t"]) + delta
		var t := float(e["t"])
		var sm: ShaderMaterial = e["mat"]
		var walk := float(e["walk"])
		var s := float(e["s"])
		# ljuset tänds med ett ryck (en glödlampa), står, och slocknar tvärt på slutet
		var lit := float(e["light"]) * (smoothstep(0.0, 0.15, t) * (0.6 if t < 0.35 else 1.0)) * (0.0 if t > s - 0.05 else 1.0)
		sm.set_shader_parameter("light", lit)
		# fötterna: in efter en sekund, stegvis (en fot i taget), stannar mitt för dörren
		var k := clampf((t - 1.0) / walk, 0.0, 1.0)
		var pos := lerpf(float(e["from"]), float(e["stop"]), k)
		var stepk := floorf(k * 8.0)
		var lead := 0.06 * (1.0 if int(stepk) % 2 == 0 else -1.0) * (1.0 - k)
		var f1 := pos - 0.07 + lead
		var f2 := pos + 0.07 - lead
		sm.set_shader_parameter("feet", Vector2(f1, f2) if t > 1.0 else Vector2(-9.0, -9.0))
		if String(e["sound"]) != "" and audio and t > 1.0 and k < 1.0:
			e["next_step"] = float(e["next_step"]) - delta
			if float(e["next_step"]) <= 0.0:
				var at: Vector3 = e["at"]
				audio.play(String(e["sound"]), [at.x, at.y, at.z], float(e["db"]))
				e["next_step"] = walk / 8.0
		if t > s:
			(e["mi"] as Node).queue_free()
	_doorlights = _doorlights.filter(func(e2: Dictionary) -> bool: return float(e2["t"]) <= float(e2["s"]))


## Den närmaste väggytan runt fötterna inom reach: [punkt på ytan, normal ut ur väggen, väggens riktning] eller [].
func _nearest_wall(feet: Vector3, reach: float) -> Array:
	var e2 := Vector2(feet.x, feet.z)
	var best: Array = []
	var bd := 1e9
	for k in 24:
		var a := TAU * float(k) / 24.0
		var dir := Vector2(cos(a), sin(a))
		var d := 0.15
		while d < reach and d < bd:
			var q := e2 + dir * d
			var po: Vector2 = ctx.structure.push_out(q, feet.y, 0.03, 1.8)
			if po != q:
				var nw := (po - q).normalized()
				bd = d
				best = [po - nw * 0.03, nw, Vector2(-nw.y, nw.x)]
				break
			d += 0.05
	return best


## Något som kravlar inuti väggen bredvid en: rispningar och dunsar som kommer längs väggen mot en (eller
## följer med när man går), sist alldeles vid huvudet. Ett knack, sedan tyst.
func _crawl(delta: float, cam: Camera3D) -> void:
	var eye := cam.global_position
	var feet := eye - Vector3(0, player.eye_height() if player else 1.65, 0)
	for c in _crawls:
		c["left"] = float(c["left"]) - delta
		c["next"] = float(c["next"]) - delta
		if float(c["next"]) > 0.0:
			continue
		var w := _nearest_wall(feet, 2.6)
		if w.is_empty():
			c["next"] = 0.3
			continue
		var hit: Vector2 = w[0]
		var tg: Vector2 = w[2]
		# från den sida man tittar bort ifrån (bakifrån längs väggen), närmare för varje stöt
		if float(c["side"]) == 0.0:
			var f3 := -cam.global_transform.basis.z
			c["side"] = -1.0 if Vector2(f3.x, f3.z).dot(tg) > 0.0 else 1.0
		var k := clampf(float(c["left"]) / float(c["s"]), 0.0, 1.0)
		var along := float(c["side"]) * float(c["lead"]) * k
		var h := 0.6 + 1.0 * (1.0 - k) + _rng.randf_range(-0.2, 0.2)
		var at := Vector3(hit.x + tg.x * along, feet.y + h, hit.y + tg.y * along)
		var last := float(c["left"]) <= 0.0
		if audio:
			if last:
				if String(c["knock"]) != "":
					audio.play(String(c["knock"]), [at.x, at.y, at.z], float(c["db"]) + 2.0)
			else:
				if String(c["sound"]) != "":
					audio.play(String(c["sound"]), [at.x, at.y, at.z], float(c["db"]) + _rng.randf_range(-3.0, 1.0) + 3.0 * (1.0 - k))
				if String(c["thump"]) != "" and _rng.randf() < 0.3:
					audio.play(String(c["thump"]), [at.x, at.y, at.z], float(c["db"]) - 8.0)
		_spot = at
		_last_snd = at
		_last_snd_t = _t
		# ojämn takt: stötar, och ibland en paus där det lyssnar
		c["next"] = float(c["every"]) * _rng.randf_range(0.6, 1.5) + (1.2 if _rng.randf() < 0.15 else 0.0)
		if hlog:
			print("HAUNT in_wall %s %s" % ["knack" if last else "risp", at])
		if last:
			c["left"] = -99.0
	_crawls = _crawls.filter(func(c2: Dictionary) -> bool: return float(c2["left"]) > -50.0)


func _face_all(st: Dictionary, cam: Camera3D) -> void:
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var rad := float(st.get("radius", 8.0))
	var n := 0
	for nd in targets.get(String(st.get("name", "occupied")), []):
		if not is_instance_valid(nd) or not nd is Node3D:
			continue
		var p: Vector3 = (nd as Node3D).global_position
		if p.distance_to(eye) > rad or absf(p.y - (eye.y - 1.6)) > 1.5:
			continue
		var c := p + Vector3(0, 0.5, 0)
		if fwd.dot((c - eye).normalized()) > 0.45 and not ctx.structure.sight_blocked(eye, c):
			continue
		# bara i rum man kan se in i härifrån (inte genom väggar): annars hittar man det aldrig
		if bool(st.get("same_room", true)) and ctx.structure.sight_blocked(Vector3(eye.x, p.y + 0.9, eye.z), Vector3(p.x, p.y + 0.9, p.z)):
			continue
		var to := Vector2(eye.x - p.x, eye.z - p.z)
		(nd as Node3D).rotation.y = atan2(to.x, to.y) + _rng.randf_range(-0.08, 0.08)
		n += 1
	if hlog:
		print("HAUNT face_all: %d vända mot en" % n)


func _creep(delta: float, cam: Camera3D) -> void:
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	for c in _creeps:
		var nd: Node3D = c["node"]
		if not is_instance_valid(nd):
			c["until"] = -1.0
			continue
		var p := nd.global_position
		var to := Vector2(eye.x - p.x, eye.z - p.z)
		var dist := to.length()
		var seen: bool = fwd.dot((p + Vector3(0, 0.5, 0) - eye).normalized()) > 0.5 and not ctx.structure.sight_blocked(eye, p + Vector3(0, 0.5, 0))
		c["next"] = float(c["next"]) - delta
		if seen:
			# den som ser den får aldrig se den röra sig: vänta en stund efter att blicken lämnat den
			c["next"] = maxf(float(c["next"]), float(c["gap"]) * 0.6)
			continue
		if float(c["next"]) > 0.0 or dist <= float(c["stop"]) or _t > float(c["until"]):
			continue
		var stp := minf(float(c["step"]), dist - float(c["stop"]))
		var q := Vector2(p.x, p.z) + to.normalized() * stp
		var feet_y := p.y
		# aldrig in i eller genom en vägg: den glider längs väggen, och fastnar den stannar den där den står
		q = ctx.structure.push_out(q, feet_y, 0.25, 1.2)
		if q.distance_to(Vector2(p.x, p.z)) < 0.08 or ctx.structure.sight_blocked(p + Vector3(0, 0.6, 0), Vector3(q.x, p.y + 0.6, q.y), 0.0):
			if hlog:
				print("HAUNT creep %s: fast" % nd.name)
			c["until"] = -1.0
			continue
		nd.global_position = Vector3(q.x, p.y, q.y)
		if c["face"]:
			# vänd mot en (lite snett: ingen ställer en stol exakt)
			nd.rotation.y = atan2(to.x, to.y) + _rng.randf_range(-0.15, 0.15)
		if String(c["sound"]) != "" and audio:
			audio.play(String(c["sound"]), [q.x, p.y + 0.3, q.y], float(c["db"]))
		c["moves"] = int(c["moves"]) + 1
		_last_snd = Vector3(q.x, p.y + 0.5, q.y)
		_last_snd_t = _t
		c["next"] = float(c["gap"]) * _rng.randf_range(0.8, 1.6)
		if hlog:
			print("HAUNT creep %s: %.1f m kvar" % [nd.name, dist - stp])
	_creeps = _creeps.filter(func(c2: Dictionary) -> bool: return _t <= float(c2["until"]))


## Puts som lossnar ur taket och faller (at: "ahead" = en bit framför kameran, annars målet).
## Bitarna ligger kvar på golvet en minut; ett dammoln där de slår ner.
func _debris(st: Dictionary, tg: Dictionary, cam: Camera3D) -> void:
	if world_root == null:
		return
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var c: Vector3 = tg.get("pos", eye + fwd * _rng.randf_range(1.6, 2.6)) if st.get("at", "ahead") != "ahead" else eye + fwd * _rng.randf_range(1.6, 2.6)
	var feet_y: float = eye.y - (player.eye_height() if player else 1.65)
	var room: Dictionary = ctx.structure.room_at(c.x, c.z, feet_y + 0.9)
	if room.is_empty():
		return
	var floor_y := float(room["y"])
	var ceil_y := floor_y + float(room["h"]) - 0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.69, 0.62)
	mat.roughness = 0.95
	var holder := Node3D.new()
	world_root.add_child(holder)
	for k in int(st.get("n", 14)):
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var sz := _rng.randf_range(0.02, 0.09)
		bm.size = Vector3(sz, _rng.randf_range(0.006, 0.02), sz * _rng.randf_range(0.6, 1.4))
		b.mesh = bm
		b.material_override = mat
		var p0 := c + Vector3(_rng.randf_range(-0.35, 0.35), 0, _rng.randf_range(-0.35, 0.35))
		p0.y = ceil_y
		holder.add_child(b)
		b.global_position = p0
		b.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
		var fall_t := sqrt(2.0 * (ceil_y - floor_y) / 9.8) * _rng.randf_range(1.0, 1.15)
		var delay := _rng.randf_range(0.0, 0.5)
		var land := Vector3(p0.x + _rng.randf_range(-0.2, 0.2), floor_y + 0.008, p0.z + _rng.randf_range(-0.2, 0.2))
		var tw := b.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(b, "global_position", land, fall_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(b, "rotation", Vector3(0, b.rotation.y, 0), fall_t)
	# damm som virvlar upp
	var dust := CPUParticles3D.new()
	dust.one_shot = true
	dust.amount = 40
	dust.lifetime = 2.5
	dust.explosiveness = 0.6
	dust.direction = Vector3.UP
	dust.spread = 80.0
	dust.initial_velocity_min = 0.1
	dust.initial_velocity_max = 0.5
	dust.gravity = Vector3(0, -0.05, 0)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.8
	var dq := QuadMesh.new()
	dq.size = Vector2(0.12, 0.12)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.albedo_color = Color(0.7, 0.68, 0.62, 0.18)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	dq.material = dm
	dust.mesh = dq
	holder.add_child(dust)
	dust.global_position = Vector3(c.x, floor_y + 0.1, c.z)
	var t0 := sqrt(2.0 * (ceil_y - floor_y) / 9.8)
	get_tree().create_timer(t0).timeout.connect(func(): if is_instance_valid(dust): dust.emitting = true)
	get_tree().create_timer(60.0).timeout.connect(func(): if is_instance_valid(holder): holder.queue_free())


# ---------- skuggfigurer ----------

## Gestalter som finns just nu (världspositioner), för rädsla och bildfel.
func figure_positions() -> Array:
	var out: Array = []
	for f in _figures:
		var nd: Variant = f.get("node")
		if nd != null and is_instance_valid(nd):
			out.append((nd as Node3D).global_position)
	return out


func _spawn_figure(st: Dictionary, tg: Dictionary, cam: Camera3D) -> void:
	if _figure_script == null or world_root == null:
		return
	# närvaro (presence: namn, presence_d: [långt bort, nära, antal gånger]): samma gestalt kommer tillbaka,
	# lite närmare för varje gång
	var pres := String(st.get("presence", ""))
	_stand_d = 0.0
	if pres != "":
		var pd: Array = st.get("presence_d", [11.0, 4.0, 5])
		var cnt := int(presence_count.get(pres, 0))
		_stand_d = lerpf(float(pd[0]), float(pd[1]), clampf(float(cnt) / maxf(float(pd[2]), 1.0), 0.0, 1.0))
	var path := _figure_path(String(st.get("path", "cross")), tg, cam)
	_stand_d = 0.0
	if pres != "" and path.size() >= 2:
		presence_count[pres] = int(presence_count.get(pres, 0)) + 1
	if path.size() < 2:
		return
	var f: Node3D = _figure_script.new()
	if bool(st.get("instant", false)):
		f.set("instant", true)
	world_root.add_child(f)
	f.global_position = path[0]
	if bool(st.get("mirror_only", false)):
		Reflections.reflection_only(f) # syns bara i speglar och glas
		f.set_meta("mirror_only", true)
	var spd: float = st.get("speed", 3.5)
	f.set_meta("speed", spd)
	if f.has_method("set_running"):
		f.set_running(spd > 2.2)
	if hlog:
		print("HAUNT figur %s från %s till %s (kamera %s)" % [st.get("path", ""), path[0], path[-1], cam.global_position])
	_figures.append({"node": f, "path": path, "i": 1, "life": float(st.get("s", 6.0)), "vanish": bool(st.get("vanish_seen", false)), "vanish_turn": bool(st.get("vanish_turn", false)),
		"chase": bool(st.get("chase", false)), "crumbs": [], "keep": float(st.get("keep_m", 2.2)),
		"step_sound": String(st.get("step_sound", "")), "step_db": float(st.get("step_db", -4.0)),
		"creep": float(st.get("creep", 0.0)), "lean": float(st.get("lean", 0.0)),
		"face_d": (path[0] as Vector3).distance_to(cam.global_position - Vector3(0, player.eye_height() if player else 1.65, 0)) if String(st.get("path", "")) == "face" else 0.0,
		"glimpse": st.get("glimpse", glimpse_default), "gl_t": float((st.get("glimpse", glimpse_default) as Array)[0]) if not (st.get("glimpse", glimpse_default) as Array).is_empty() else 0.0})
	if String(st.get("step_sound", "")) != "" and audio != null:
		audio.require([String(st["step_sound"])])


func _figure_path(kind: String, tg: Dictionary, cam: Camera3D) -> Array:
	var eye := cam.global_position
	var feet: Vector3 = eye - Vector3(0, player.eye_height() if player else 1.65, 0)
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP)
	match kind:
		"window":
			# utanför fönstret, längs fasaden
			if not tg.has("window"):
				return []
			var w: Dictionary = tg["window"]
			var c: Vector2 = w["c"]
			var hz: bool = w["horizontal"]
			var outn := Vector2(0, float(w["out"])) if hz else Vector2(float(w["out"]), 0)
			var along := Vector2(1, 0) if hz else Vector2(0, 1)
			# närmare från bottenvåningen, längre ut från de övre (annars skymmer fönsterbänken)
			var above := maxf(0.0, float(w["y0"]) - ctx.height(c.x, c.y))
			var base := c + outn * clampf(5.0 + above * 2.6, 5.0, 16.0)
			var gy: float = ctx.height(base.x, base.y)
			var a := base - along * 7.0
			var b := base + along * 7.0
			if _rng.randf() < 0.5:
				var tmp := a
				a = b
				b = tmp
			return [Vector3(a.x, ctx.height(a.x, a.y), a.y), Vector3(b.x, gy, b.y)]
		"locked_rush", "locked_cross":
			# inne i det låsta rummet: rusar fram mot titthålet, eller går förbi bakom glaset
			if not tg.has("locked"):
				return []
			var lk: Dictionary = tg["locked"]
			var nv: Vector2 = lk["n"]
			var c0 := Vector2((lk["glass"] as Vector3).x, (lk["glass"] as Vector3).z)
			var inr: Rect2 = (lk["inner"] as Rect2).grow(-0.35)
			var ly: float = lk["y"]
			var clampv := func(v: Vector2) -> Vector3:
				var q := Vector2(clampf(v.x, inr.position.x, inr.end.x), clampf(v.y, inr.position.y, inr.end.y))
				return Vector3(q.x, ly, q.y)
			if kind == "locked_rush":
				var off := Vector2(-nv.y, nv.x) * _rng.randf_range(-0.25, 0.25)
				return [clampv.call(c0 - nv * 3.2 + off), clampv.call(c0 - nv * 0.45)]
			var al := Vector2(-nv.y, nv.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
			var base := c0 - nv * _rng.randf_range(1.1, 1.8)
			return [clampv.call(base - al * 1.6), clampv.call(base + al * 1.6)]
		"stairs_down":
			if not tg.has("stair"):
				return []
			var s: Dictionary = tg["stair"]
			var la: Dictionary = s["lanes"][0]
			var lb: Dictionary = s["lanes"][1]
			var lr: Rect2 = s["landing"]
			var top := _lane_pt(lb, true)
			var mid := Vector3(lr.get_center().x, float(s["mid"]), lr.get_center().y)
			var bot := _lane_pt(la, false)
			return [top, _lane_pt(lb, false), mid, _lane_pt(la, true), bot, bot + (bot - _lane_pt(la, true)).normalized() * 2.0]
		"face":
			# rakt framför en, så nära att den fyller bilden (en enda bildruta): bara om det finns plats
			for dd in [0.75, 0.95, 1.2]:
				var q: Vector3 = feet + fwd * dd
				if ctx.structure.nav_free(Vector2(q.x, q.z), feet.y, 0.1) and not ctx.structure.blocked_line(Vector2(feet.x, feet.z), Vector2(q.x, q.z), feet.y + 1.0, 0.1):
					return [q, q - fwd * 0.01]
			return []
		"behind":
			# rakt bakom en, lite snett, vänd mot en (ses i en spegel eller ett mörkt fönster)
			var sgn := 1.0 if _rng.randf() < 0.5 else -1.0
			for dd in [1.15, 0.95, 0.75, 0.55]:
				var q: Vector3 = feet - fwd * dd + side * 0.55 * sgn
				if ctx.structure.nav_free(Vector2(q.x, q.z), feet.y, 0.12) and not ctx.structure.blocked_line(Vector2(feet.x, feet.z), Vector2(q.x, q.z), feet.y + 1.0, 0.1):
					var tw := (feet - q)
					tw.y = 0.0
					return [q, q + tw.normalized() * 0.01]
			return []
		"stand":
			# så långt bort som sikten räcker (i en korridor långt, i ett litet rum nära dörren)
			var want_d := _rng.randf_range(7.0, 11.0) if _stand_d <= 0.0 else _stand_d
			var dist := _visible_dist(eye, fwd, want_d)
			if dist < minf(3.0, want_d * 0.8):
				return []
			# lite vid sidan, halvt i mörkret, inte mitt i bild
			var p := feet + fwd * dist + side * _rng.randf_range(0.6, 1.4) * (1.0 if _rng.randf() < 0.5 else -1.0)
			if ctx.structure.blocked_line(Vector2(eye.x, eye.z), Vector2(p.x, p.z), eye.y, 0.3):
				p = feet + fwd * dist
			return [p, p + fwd * 0.01]
		"corner":
			# i ett hörn av rummet man tittar in i (genom en dörr): nära, i ögonvrån, inte mitt i bild
			var look_r: Dictionary = ctx.structure.room_at(eye.x + fwd.x * 2.2, eye.z + fwd.z * 2.2, feet.y + 0.3)
			if look_r.is_empty():
				return []
			var rr: Rect2 = (look_r["rect"] as Rect2).grow(-0.45)
			var best := Vector3.INF
			var score := -INF
			# helst framför fönstret (det ljusaste i rummet): en svart siluett mot ljuset, lite åt sidan
			for b in ctx.structure.buildings.values():
				for w in b.get("windows", []):
					var wc: Vector2 = w["c"]
					if not (look_r["rect"] as Rect2).grow(0.3).has_point(wc) or absf(float(w["y0"]) - float(look_r["y"])) > 2.0:
						continue
					var inn := (look_r["rect"] as Rect2).get_center() - wc
					inn = Vector2(0, signf(inn.y)) if w["horizontal"] else Vector2(signf(inn.x), 0)
					var along := Vector2(1, 0) if w["horizontal"] else Vector2(0, 1)
					var wp := wc + inn * 0.55 + along * _rng.randf_range(-0.35, 0.35)
					var cpw := Vector3(wp.x, float(look_r["y"]), wp.y)
					if not ctx.structure.leaf_blocks(Vector2(eye.x, eye.z), wp, eye.y - 0.4):
						return [cpw, cpw + fwd * 0.01]
			for cc in [rr.position, Vector2(rr.end.x, rr.position.y), rr.end, Vector2(rr.position.x, rr.end.y)]:
				var cp := Vector3((cc as Vector2).x, float(look_r["y"]), (cc as Vector2).y)
				var to := Vector3(cp.x - eye.x, 0, cp.z - eye.z)
				if to.length() < 2.2 or ctx.structure.blocked_line(Vector2(eye.x, eye.z), Vector2(cp.x, cp.z), eye.y, 0.3) \
						or ctx.structure.leaf_blocks(Vector2(eye.x, eye.z), Vector2(cp.x, cp.z), eye.y - 0.4):
					continue
				var ang := absf(fwd.signed_angle_to(to.normalized(), Vector3.UP))
				if ang > 0.55:
					continue # utanför bild eller bakom dörrbladet
				var sc := -absf(ang - 0.1) * 2.0 + to.length() * 0.1 + _rng.randf() * 0.05 # bortre hörnet, i lampans sken
				if sc > score:
					score = sc
					best = cp
			if best == Vector3.INF:
				return []
			return [best, best + fwd * 0.01]
		"door_ext":
			# i närmaste ytterdörr (inom 30 m), vänd mot en
			var bestd := Vector3.INF
			var bd := 30.0
			for b in ctx.structure.buildings.values():
				for d in b.get("doors", []):
					if d.get("ext", false):
						var at: Vector2 = d["at"]
						var dd := at.distance_to(Vector2(feet.x, feet.z))
						if dd < bd:
							bd = dd
							bestd = Vector3(at.x, float(d["y"]), at.y)
			if bestd == Vector3.INF:
				return []
			var toc := Vector3(feet.x - bestd.x, 0, feet.z - bestd.z).normalized()
			bestd -= toc * 0.35 # strax innanför tröskeln
			return [bestd, bestd + toc * 0.01]
		"charge":
			# längst bort där man ser (i en kulvert eller korridor), sedan rakt mot en (med chase: efter en)
			var dc := _visible_dist(eye, fwd, _rng.randf_range(8.0, 12.0))
			if dc < 4.0:
				return []
			var far := feet + fwd * dc
			return [far, feet + fwd * 2.2]
		"outside_run":
			var a2 := _rng.randf() * TAU
			# framför en, en bit bort, tvärs över synfältet
			var a2f := atan2(fwd.z, fwd.x) + _rng.randf_range(-0.5, 0.5)
			var c3 := feet + Vector3(cos(a2f), 0, sin(a2f)) * _rng.randf_range(10.0, 14.0) - side * 7.0
			var d3 := c3 + side * 14.0
			return [Vector3(c3.x, ctx.height(c3.x, c3.z), c3.z), Vector3(d3.x, ctx.height(d3.x, d3.z), d3.z)]
	# "cross": tvärs över korridoren/rummet en bit framför, där man ser
	var da := _visible_dist(eye, fwd, _rng.randf_range(6.0, 10.0))
	if da < 3.0:
		return []
	var ahead := feet + fwd * da
	return [ahead - side * 2.2, ahead + side * 2.2]


## Hur långt (upp till want) man ser rakt fram i ögonhöjd, minus en halvmeter.
func _visible_dist(eye: Vector3, fwd: Vector3, want: float) -> float:
	var d := want
	while d > 2.0:
		var q := eye + fwd * d
		if not ctx.structure.blocked_line(Vector2(eye.x, eye.z), Vector2(q.x, q.z), eye.y, 0.3):
			return d - 0.5
		d -= 1.0
	return 0.0


static func _lane_pt(ln: Dictionary, high: bool) -> Vector3:
	var r: Rect2 = ln["rect"]
	var axis: String = ln["axis"]
	var c := r.get_center()
	var toward_max := (axis == "z" or axis == "x") == high
	if axis.ends_with("z"):
		c.y = (r.end.y - 0.3) if toward_max else (r.position.y + 0.3)
	else:
		c.x = (r.end.x - 0.3) if toward_max else (r.position.x + 0.3)
	return Vector3(c.x, float(ln["y1"]) if high else float(ln["y0"]), c.y)


func _move_figures(delta: float, cam: Camera3D) -> void:
	for f in _figures:
		var nd: Node3D = f["node"]
		f["life"] = float(f["life"]) - delta
		if f.get("face_d", 0.0) > 0.0 and is_instance_valid(nd):
			# rakt framför en hela sin korta tid, även om blicken rör sig: fyller bilden
			var fw := -cam.global_transform.basis.z
			fw.y = 0.0
			fw = fw.normalized()
			var ft := cam.global_position - Vector3(0, player.eye_height() if player else 1.65, 0) + fw * float(f["face_d"])
			nd.global_position = ft
			nd.look_at(ft - fw, Vector3.UP, true)
		var path: Array = f["path"]
		var i: int = f["i"]
		if f.get("chase", false):
			# jagar: följer kamerans eget spår (brödsmulor, alltid gångbart), aldrig närmare än keep
			var feet_c := cam.global_position - Vector3(0, player.eye_height() if player else 1.65, 0)
			var crumbs: Array = f["crumbs"]
			if crumbs.is_empty() or (crumbs[-1] as Vector3).distance_to(feet_c) > 0.3:
				crumbs.append(feet_c)
			if i >= path.size():
				while crumbs.size() > 1 and (crumbs[0] as Vector3).distance_to(nd.global_position) < 0.4:
					crumbs.pop_front()
				var path_left := 0.0
				for ci in range(0, crumbs.size() - 1):
					path_left += (crumbs[ci] as Vector3).distance_to(crumbs[ci + 1])
				path_left += nd.global_position.distance_to(crumbs[0])
				if path_left > float(f["keep"]):
					path = [nd.global_position, crumbs[0]]
					f["path"] = path
					i = 1
					f["i"] = 1
		if i < path.size():
			var tgt: Vector3 = path[i]
			var spd: float = nd.get_meta("speed", 3.0)
			# egna fotsteg (en jagande figur hörs där den är)
			if f.get("step_sound", "") != "" and audio != null:
				f["step_t"] = float(f.get("step_t", 0.0)) - delta
				if float(f["step_t"]) <= 0.0:
					f["step_t"] = 0.78 / maxf(spd, 0.5)
					var fp := nd.global_position + Vector3(0, 0.1, 0)
					audio.play(String(f["step_sound"]), [fp.x, fp.y, fp.z], float(f.get("step_db", -4.0)))
			var d := tgt - nd.global_position
			if d.length() < spd * delta + 0.02:
				nd.global_position = tgt
				f["i"] = i + 1
			else:
				nd.global_position += d.normalized() * spd * delta
				var flat := Vector3(d.x, 0, d.z)
				if flat.length() > 0.01:
					nd.look_at(nd.global_position + flat, Vector3.UP, true)
		# smyger: rör sig mot en bara när man inte tittar dit, står still när man ser den
		if float(f.get("creep", 0.0)) > 0.0:
			var to2 := nd.global_position + Vector3(0, 1.3, 0) - cam.global_position
			var seen := (-cam.global_transform.basis.z).dot(to2.normalized()) > 0.55
			var flat2 := Vector3(-to2.x, 0, -to2.z)
			if not seen and flat2.length() > float(f.get("keep", 2.2)):
				var stepv := flat2.normalized() * float(f["creep"]) * delta
				var np := nd.global_position + stepv
				if ctx.structure.nav_free(Vector2(np.x, np.z), np.y, 0.2):
					nd.global_position = np
				nd.look_at(nd.global_position + flat2, Vector3.UP, true)
			if float(f.get("lean", 0.0)) != 0.0:
				nd.rotation.z = float(f["lean"])
		# glimt: [syns s, borta min s, borta max s]: bara några bildrutor i taget, aldrig en tydlig gestalt
		var gl: Variant = f.get("glimpse", [])
		if gl is Array and (gl as Array).size() >= 3 and not nd.has_meta("mirror_only"):
			f["gl_t"] = float(f["gl_t"]) - delta
			if float(f["gl_t"]) <= 0.0:
				nd.visible = not nd.visible
				f["gl_t"] = float(gl[0]) if nd.visible else randf_range(float(gl[1]), float(gl[2]))
		var gone: bool = float(f["life"]) <= 0.0 or (int(f["i"]) >= path.size() and nd.get_meta("speed", 0.0) > 0.05 and not f.get("chase", false))
		if f.get("vanish_turn", false):
			# borta så fort man vänder sig mot den (den fanns bara i spegeln)
			var tt := (nd.global_position + Vector3(0, 1.2, 0) - cam.global_position)
			tt.y = 0.0
			var cf := -cam.global_transform.basis.z
			cf.y = 0.0
			if tt.length() > 0.01 and cf.length() > 0.01 and cf.normalized().dot(tt.normalized()) > 0.25:
				gone = true
		if f["vanish"]:
			var to := (nd.global_position + Vector3(0, 1.2, 0) - cam.global_position).normalized()
			# försvinner när man har tittat rakt på den en liten stund (lampan träffar)
			if (-cam.global_transform.basis.z).dot(to) > 0.97:
				f["seen"] = float(f.get("seen", 0.0)) + delta
				if float(f["seen"]) > 0.7:
					gone = true
		if gone:
			nd.queue_free()
			f["dead"] = true
	_figures = _figures.filter(func(f): return not f.get("dead", false))
