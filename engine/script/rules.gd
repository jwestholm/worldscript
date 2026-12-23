extends RefCounted
## Regelmotorn: deklarativa regler ur världsdokumentet.
##   {"id", "when": {"event": ...}, "if"?: {...}, "do": [{"action": ...}], "once", "cooldown_s"}
## Händelser: start, timer {every_s}, player_near {target, distance_m}, player_enters {anchor, radius_m?}
## Villkor: {"flag": namn, "equals": värde}
## Handlingar: call {target, method, args?}, set_flag {flag, value}, log {text},
##   play {sound, where?: near|far_room|above|below|behind|outside|player|[x,y,z], db?}
## player_enters på ett rumsankare (har "rect") gäller rummets golvyta och våningshöjd.
## Nya händelser/handlingar läggs till här (motor), aldrig i ett innehållsskript.

const EVENTS := {
	"start": [],
	"timer": ["every_s"],
	"player_near": ["target", "distance_m"],
	"player_enters": ["anchor"],
}
const ACTIONS := {
	"call": ["target", "method"],
	"set_flag": ["flag", "value"],
	"log": ["text"],
	"play": ["sound"],
}

var rules: Array = []
var flags := {}
var actors: Object = null # har get_actor(id) -> Object
var anchors := {}
var audio: Object = null # har play(sound, where, db)
var messages: Array = [] # [text, kvarvarande sekunder]
var _state: Array = []
var _time := 0.0


static func validate(list: Array, _cat: Object) -> PackedStringArray:
	var errs := PackedStringArray()
	var ids := {}
	for i in list.size():
		var r: Dictionary = list[i]
		var p := "rules[%d]" % i
		if ids.has(r.get("id", "")):
			errs.append(p + ": regel-id finns redan")
		ids[r.get("id", "")] = true
		var w = r.get("when", null)
		if typeof(w) != TYPE_DICTIONARY or not EVENTS.has(w.get("event", "")):
			errs.append("%s.when: okänd händelse (finns: %s)" % [p, str(EVENTS.keys())])
		else:
			for k in EVENTS[w["event"]]:
				if not w.has(k):
					errs.append("%s.when: saknar %s" % [p, k])
		for j in (r.get("do", []) as Array).size():
			var a = r["do"][j]
			if typeof(a) != TYPE_DICTIONARY or not ACTIONS.has(a.get("action", "")):
				errs.append("%s.do[%d]: okänd handling (finns: %s)" % [p, j, str(ACTIONS.keys())])
				continue
			for k in ACTIONS[a["action"]]:
				if not a.has(k):
					errs.append("%s.do[%d]: saknar %s" % [p, j, k])
	return errs


func setup(list: Array, actor_system: Object, anchor_dict: Dictionary) -> void:
	rules = list
	actors = actor_system
	anchors = anchor_dict
	_state.clear()
	for r in rules:
		_state.append({"fired": 0, "last": -1e9, "inside": false, "acc": 0.0})
	_time = 0.0
	for i in rules.size():
		if rules[i]["when"]["event"] == "start":
			_fire(i)


func tick(delta: float, player: Vector3) -> void:
	_time += delta
	for m in messages:
		m[1] -= delta
	messages = messages.filter(func(m): return m[1] > 0.0)
	for i in rules.size():
		var w: Dictionary = rules[i]["when"]
		var st: Dictionary = _state[i]
		match w["event"]:
			"timer":
				st["acc"] += delta
				if st["acc"] >= float(w["every_s"]):
					st["acc"] = 0.0
					_fire(i)
			"player_near":
				var a: Object = actors.get_actor(w["target"]) if actors else null
				if a == null:
					continue
				var now: bool = Vector2(player.x, player.z).distance_to(a.ground_position()) < float(w["distance_m"])
				if now and not st["inside"]:
					_fire(i)
				st["inside"] = now
			"player_enters":
				var an: Dictionary = anchors.get(w["anchor"], {})
				if an.is_empty():
					continue
				var now2 := false
				if an.has("rect"):
					var ar: Array = an["rect"]
					var ay: float = an.get("y", -1e9)
					now2 = Rect2(ar[0], ar[1], ar[2] - ar[0], ar[3] - ar[1]).has_point(Vector2(player.x, player.z)) \
						and player.y >= ay and player.y < ay + float(an.get("h", 1e9)) + 0.5
				else:
					var c: Array = an["pos"]
					var rad: float = w.get("radius_m", an.get("radius", 5.0))
					now2 = Vector2(player.x, player.z).distance_to(Vector2(c[0], c[1])) < rad
				if now2 and not st["inside"]:
					_fire(i)
				st["inside"] = now2


func _fire(i: int) -> void:
	var r: Dictionary = rules[i]
	var st: Dictionary = _state[i]
	if r.get("once", false) and st["fired"] > 0:
		return
	if _time - st["last"] < float(r.get("cooldown_s", 0.0)):
		return
	if r.has("if") and not _check(r["if"]):
		return
	st["fired"] += 1
	st["last"] = _time
	for a in r["do"]:
		match a["action"]:
			"call":
				var obj: Object = actors.get_actor(a["target"]) if actors else null
				if obj != null and obj.has_method("call_behavior"):
					obj.call_behavior(a["method"], a.get("args", []))
			"set_flag":
				flags[a["flag"]] = a["value"]
			"play":
				if audio != null and audio.has_method("play"):
					audio.play(String(a["sound"]), a.get("where", "near"), float(a.get("db", -6.0)))
			"log":
				messages.append([String(a["text"]), 4.0])
				print("RULE ", r["id"], ": ", a["text"])


func _check(c: Dictionary) -> bool:
	if c.has("flag"):
		return flags.get(c["flag"]) == c.get("equals", true)
	return true
