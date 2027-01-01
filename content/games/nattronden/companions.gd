extends RefCounted
## NATTRONDEN: de som följer med (bana 4-6, BANA4_6_FORSLAG.md): Lena, Emma och mamman.
##
## Banans steg {"companion": {"id": "lena", "mode": "follow|lead|stay", "at": [x, z], "face": [x, z], "gap": 1.4}}
## tar fram en medföljare (första gången: där "at" säger) eller byter hennes läge:
##   follow: går efter en längs den väg kameran gått ("gap" meter bakom)
##   lead:   går före längs rutten ("gap" meter fram)
##   stay:   står kvar vid "at" (vänd mot "face")
## Medföljarna följer med mellan banorna (ett sällskap per omgång); slutet väljs efter vilka som kom fram.
## Zombier: ett möte kan ha "target": id (går på henne) eller "auto" (standard när någon följer med): Lena om hon
## står närmare zombien än skytten + 1 m, Emma/mamman bara om de står 1,5 m närmare än Lena. Når den fram greppas hon;
## man har GRAB_S att skjuta zombien av henne, annars dör hon (Lena: omgången är förlorad).
## Skott på en medföljare: hon reagerar (en gång per sort: träff, en till), spelet går vidare (som piloten).

const Hunter = preload("res://content/kinds/hunter/kind.gd")
const GRAB_S := 8.0          # (1/1 kväll: 4 s räckte inte på skjutbanan)
const LIVES := 3             # grepp hon tål: de två första sliter hon sig loss när tiden går ut
const SPEED := 1.9
## Utseenden: väktaruniformen, Emmas jacka, mammans rock
const LOOKS := {
	"lena": {"body": "female", "hair": "ponytail", "hair_color": [0.46, 0.34, 0.20], "jacket": true,
		"shirt_color": [0.12, 0.14, 0.22], "trouser_color": [0.1, 0.1, 0.12], "skin_color": [0.86, 0.72, 0.62],
		"hat": "none", "rifle": false},
	"emma": {"body": "female", "child": true, "hair": "long", "hair_color": [0.85, 0.71, 0.43], "outfit": "jacket",
		"shirt_color": [0.75, 0.35, 0.45], "trouser_color": [0.2, 0.22, 0.35], "skin_color": [0.84, 0.67, 0.56],
		"hat": "none", "rifle": false, "scale": 0.72},
	"mamma": {"body": "female", "hair": "bun", "hair_color": [0.30, 0.19, 0.12], "outfit": "coat",
		"shirt_color": [0.65, 0.55, 0.42], "trouser_color": [0.18, 0.18, 0.2], "skin_color": [0.80, 0.62, 0.50],
		"hat": "none", "rifle": false},
}

var g # spelet (game.gd)
var list: Array = []          # [{id, node, pos, yaw, y, mode, gap, at, face, alive, grab_z, grab_t, said:{}}]
var party := {}               # id -> "with" | "dead" | "left" (över banorna)
var _trail: Array = []        # kamerans väg (punkter var 0,25 m), nyast sist


func _init(game) -> void:
	g = game


var _snap := {}
var _snap_level := -1


## En ny omgång: från början tom; börjar man om på samma bana (förlorat) är sällskapet som när banan började.
func reset_game(level: int = -1) -> void:
	party = _snap.duplicate() if level == _snap_level else {}


## Ny bana: noderna byggs om (världen är ny); de som är med står bakom skytten tills ett steg säger annat.
func begin_level() -> void:
	for c: Dictionary in list:
		if is_instance_valid(c["node"]):
			(c["node"] as Node).queue_free()
	list = []
	_trail = []
	# banans "party": de som alltid är med här (direktstart på banan, omstart)
	for pid: String in g.data.get("party", []):
		if not party.has(pid):
			party[pid] = "with"
	_snap = party.duplicate()
	_snap_level = g._level
	var k := 0
	for id: String in party:
		if String(party[id]) == "with":
			# i kö bakom skytten: Lena närmast, sedan Emma och mamman
			var gap := 1.4 + 1.1 * k
			_make(id, g._sp - g._dir * gap, g._sp, "follow", gap)
			k += 1
			g._flags["with_" + id] = true # (replikernas "alt": {"flag": "with_emma"})


## Outrot: de har gått ombord (syns inte längre på taket).
func hide_all() -> void:
	for c: Dictionary in list:
		if is_instance_valid(c["node"]):
			(c["node"] as Node3D).visible = false
		c["mode"] = "stay"


func get_c(id: String) -> Dictionary:
	for c: Dictionary in list:
		if String(c["id"]) == id:
			return c
	return {}


func alive(id: String) -> bool:
	var c := get_c(id)
	return not c.is_empty() and bool(c["alive"])


func step(s: Dictionary) -> void:
	var id := String(s.get("id", "lena"))
	var c := get_c(id)
	var at: Vector2 = g._v2(s["at"]) if s.has("at") else g._sp - g._dir * 1.4
	if c.is_empty():
		if party.get(id, "") == "dead":
			return
		c = _make(id, at, g._v2(s["face"]) if s.has("face") else g._sp, String(s.get("mode", "stay")), float(s.get("gap", 1.4)))
		if s.has("y"):
			c["y"] = float(s["y"]) # våningen hon står på (banor med våningar)
			_place(c)
		party[id] = "with"
		g._flags["with_" + id] = true
		g._log("COMPANION %s joins" % id)
	else:
		c["mode"] = String(s.get("mode", c["mode"]))
		c["gap"] = float(s.get("gap", c["gap"]))
		if s.has("at"):
			c["at"] = at
		if s.has("face"):
			c["face"] = g._v2(s["face"])
		if bool(s.get("warp", false)):
			c["pos"] = at
			if s.has("y"):
				c["y"] = float(s["y"])


func _make(id: String, at: Vector2, face: Vector2, mode: String, gap: float) -> Dictionary:
	var p: Dictionary = (LOOKS.get(id, LOOKS["lena"]) as Dictionary).duplicate()
	var rig: Node3D = Hunter.new().node({"id": "companion/" + id}, p, g.main.get("style"), g.main.get("ctx"))
	rig.name = "Companion_" + id
	rig.add_to_group("sliding_door_activators")
	if p.has("scale"):
		rig.scale = Vector3.ONE * float(p["scale"])
	g._root.add_child(rig)
	var c := {"id": id, "node": rig, "pos": at, "yaw": atan2(face.x - at.x, face.y - at.y), "y": g._floor, "mode": mode,
		"gap": gap, "at": at, "face": face, "alive": true, "grab_z": {}, "grab_t": 0.0, "said": {}}
	list.append(c)
	_place(c)
	return c


func process(delta: float) -> void:
	# kamerans väg (följarna går där kameran gått: aldrig genom väggar)
	if _trail.is_empty() or (_trail[-1] as Vector2).distance_to(g._sp) > 0.25:
		_trail.append(g._sp)
		if _trail.size() > 200:
			_trail.pop_front()
	for c: Dictionary in list:
		if not bool(c["alive"]):
			continue
		var rig: Node3D = c["node"]
		var gz: Dictionary = c["grab_z"]
		if not gz.is_empty():
			# greppad: skjut zombien av henne inom GRAB_S
			if not g._alive(gz) or String(gz["state"]) != "cgrab":
				c["grab_z"] = {}
				g._log("COMPANION %s saved" % c["id"])
				_say(c, "saved")
			else:
				c["grab_t"] = float(c["grab_t"]) - delta
				rig.call("set_anim", "cower", 0.0)
				if float(c["grab_t"]) <= 0.0:
					c["lost"] = int(c.get("lost", 0)) + 1
					if int(c["lost"]) < LIVES:
						# hon sliter sig loss (en gång mindre kvar); zombien går på skytten
						c["grab_z"] = {}
						gz["state"] = "walk"
						gz["victim"] = "player"
						gz["chase"] = true
						gz["path"] = [g._sp]
						g._log("COMPANION %s tore free (%d/%d)" % [c["id"], int(c["lost"]), LIVES])
						_say(c, "saved")
					else:
						_die(c, gz)
				continue
		var want := _want(c) if String(c["mode"]) == "stay" else _clear_of_view(_want(c))
		var to := want - (c["pos"] as Vector2)
		var d := to.length()
		var sp := 0.0
		if d > 0.15:
			sp = minf(SPEED * clampf(d / 1.2, 0.3, 1.6), d / maxf(delta, 1e-3))
			c["pos"] = (c["pos"] as Vector2) + to / d * sp * delta
			c["yaw"] = lerp_angle(float(c["yaw"]), atan2(to.x, to.y), clampf(6.0 * delta, 0.0, 1.0))
		else:
			var f: Vector2 = c["face"] if String(c["mode"]) == "stay" else g._sp + g._dir * 6.0
			var th: Dictionary = g._threat_near(c["pos"] as Vector2, 9.0)
			if not th.is_empty():
				f = th["pos"] # tittar på zombien som kommer
			var fv := f - (c["pos"] as Vector2)
			if fv.length() > 0.2:
				c["yaw"] = lerp_angle(float(c["yaw"]), atan2(fv.x, fv.y), clampf(4.0 * delta, 0.0, 1.0))
		rig.call("set_anim", "walk" if sp > 0.2 else "idle", sp)
		_place(c)


## Aldrig tätt inpå kameran eller mitt framför den (hon skymde halva bilden när man vände sig): minst 1,1 m bort,
## och framför kameran inom 3 m minst 1 m åt sidan.
func _clear_of_view(p: Vector2) -> Vector2:
	var sp: Vector2 = g._sp
	var fw: Vector2 = g._dir
	var v := p - sp
	var ahead := v.dot(fw)
	var side := Vector2(-fw.y, fw.x)
	var lat := v.dot(side)
	if ahead > -0.2 and ahead < 3.0 and absf(lat) < 0.8:
		lat = 0.8 if lat >= 0.0 else -0.8
		p = sp + fw * ahead + side * lat
		v = p - sp
	if v.length() < 1.1:
		p = sp + (v.normalized() if v.length() > 0.01 else -fw) * 1.1
	return p


## Dit hon vill: efter skytten längs vägen, före längs rutten, eller kvar.
func _want(c: Dictionary) -> Vector2:
	match String(c["mode"]):
		"stay":
			return c["at"]
		"lead":
			return g._route_ahead(float(c["gap"]))
		_:
			# följ: punkten på kamerans väg "gap" meter bakom (eller där hon står om vägen är kortare)
			var need := float(c["gap"])
			var acc := 0.0
			var prev: Vector2 = g._sp
			for i: int in range(_trail.size() - 1, -1, -1):
				var q: Vector2 = _trail[i]
				acc += prev.distance_to(q)
				if acc >= need:
					return q
				prev = q
			return c["pos"]


func _place(c: Dictionary) -> void:
	var rig: Node3D = c["node"]
	var p: Vector2 = c["pos"]
	c["y"] = g._ground_y(p, float(c["y"]))
	rig.position = Vector3(p.x, float(c["y"]), p.y)
	rig.rotation.y = float(c["yaw"]) # jägarfigurens framsida är +Z


## Vem zombien går på: "player" (skytten) eller en medföljares id.
func pick_victim(zpos: Vector2, want: String) -> String:
	if want != "" and want != "auto":
		return want if alive(want) else "player"
	var dp := zpos.distance_to(g._sp)
	var lena := get_c("lena")
	var dl := INF
	if not lena.is_empty() and bool(lena["alive"]) and (lena["grab_z"] as Dictionary).is_empty():
		dl = zpos.distance_to(lena["pos"] as Vector2)
	var best := "player"
	var bd := dp
	if dl < dp - 1.5:  # (1/1) Lena bara när hon står klart närmare: annars går de på skytten
		best = "lena"
		bd = dl
	for c: Dictionary in list:
		if String(c["id"]) == "lena" or not bool(c["alive"]) or not (c["grab_z"] as Dictionary).is_empty():
			continue
		var dc := zpos.distance_to(c["pos"] as Vector2)
		if dc < minf(bd, dl) - 1.5:
			best = String(c["id"])
			bd = dc
	return best


func pos_of(id: String) -> Vector2:
	var c := get_c(id)
	return c["pos"] if not c.is_empty() else g._sp


## Zombien når fram: greppar henne.
func grab(id: String, z: Dictionary) -> void:
	var c := get_c(id)
	if c.is_empty() or not bool(c["alive"]):
		return
	if not (c["grab_z"] as Dictionary).is_empty() and g._alive(c["grab_z"] as Dictionary):
		# (codex) någon håller henne redan: den här går på skytten i stället
		z["victim"] = "player"
		z["chase"] = true
		return
	c["grab_z"] = z
	c["grab_t"] = GRAB_S
	z["state"] = "cgrab"
	(z["node"] as Node).call("set_anim", "grab", 0.0)
	g._sfx("groan", z["pos"], 0.0, 1.6)
	g._log("COMPANION %s grabbed by zombie/%d" % [id, g.zombies.find(z)])
	_say(c, "grabbed")


func _die(c: Dictionary, z: Dictionary) -> void:
	c["alive"] = false
	party[String(c["id"])] = "dead"
	g._flags.erase("with_" + String(c["id"]))
	var rig: Node3D = c["node"]
	rig.remove_from_group("sliding_door_activators")
	rig.rotation.x = -1.4
	rig.position.y = float(c["y"]) + 0.15
	z["state"] = "walk"
	z["victim"] = "player"
	z["path"] = [g._sp]
	g._log("COMPANION %s dead" % c["id"])
	_say(c, "dies")
	if String(c["id"]) == "lena":
		g._finish(false, (g.data.get("companion_lines", {}) as Dictionary).get("lena", {}).get("lost", g.data.get("lost", {})))


## Träffar skottet någon av dem före zombien (t < best_t)? Då reagerar hon; returnerar avståndet till träffen.
func ray(o: Vector3, d: Vector3, best_t: float) -> float:
	var hit_t := INF
	var who: Dictionary = {}
	for c: Dictionary in list:
		if not bool(c["alive"]):
			continue
		if not (c["grab_z"] as Dictionary).is_empty():
			continue   # (1/1 kväll) fasthållen: kulan går till zombien som håller henne, inte till henne
		var rig: Node3D = c["node"]
		if not rig.has_method("hit_segments"):
			continue
		for seg: Array in rig.call("hit_segments"):
			var t: float = g._ray_capsule(o, d, seg[0], seg[1], float(seg[2]))
			if t < hit_t:
				hit_t = t
				who = c
	if who.is_empty() or hit_t >= best_t:
		return INF
	if g.brk != null and g.brk.has_method("trace"):
		# (codex) en vägg emellan tar kulan: ingen reaktion genom väggen
		var tr: Dictionary = g.brk.call("trace", o, d, hit_t - 0.05, g._energy())
		if float(tr["left"]) < g.MIN_HIT_J:
			return INF
	var n := int(who.get("hits", 0)) + 1
	who["hits"] = n
	g._log("COMPANION %s shot (%d)" % [who["id"], n])
	_say(who, "hit" if n == 1 else "hit_again")
	return hit_t


## En bom nära henne (inom 0,6 m från kroppen): "Akta!"
func near_miss(o: Vector3, d: Vector3) -> void:
	for c: Dictionary in list:
		if not bool(c["alive"]):
			continue
		var p := Vector3((c["pos"] as Vector2).x, float(c["y"]) + 1.1, (c["pos"] as Vector2).y)
		var t := (p - o).dot(d)
		if t > 0.0 and (o + d * t).distance_to(p) < 0.75:
			_say(c, "near")
			return


func _say(c: Dictionary, key: String) -> void:
	var lines: Dictionary = (g.data.get("companion_lines", {}) as Dictionary).get(String(c["id"]), {})
	if not lines.has(key) or (c["said"] as Dictionary).has(key):
		return
	(c["said"] as Dictionary)[key] = true
	g._radio(lines[key] as Dictionary)


## Vilka som kom fram (slutet): "alla", "emma", "mamma", "ingen" (Lena är alltid med om man vann).
func ending_key() -> String:
	var e := String(party.get("emma", "")) == "with"
	var m := String(party.get("mamma", "")) == "with"
	if e and m:
		return "alla"
	if e:
		return "emma"
	if m:
		return "mamma"
	return "ingen"
