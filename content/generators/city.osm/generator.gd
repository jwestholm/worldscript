extends RefCounted
## En riktig stad ur förberedd kartdata (tools/osm_city.py): hus, gator och ytor delas upp i rutor (chunk_m) och
## varje ruta blir en entitet med sina former i lokala meter (kinden bygger en mesh per ruta). Körvägen blir världens
## rutt. Deterministiskt: samma fil ger samma layout (ingen slump här).

const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")
const Polyline = preload("res://engine/world/polyline.gd")


func run(ctx: Object, p: Dictionary, _rng: Rng, _lid: String) -> Array:
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(String(p["file"]))) != OK:
		push_error("city.osm: kan inte läsa " + String(p["file"]))
		return []
	var d: Dictionary = j.data
	var cm := float(p["chunk_m"])
	var special: Dictionary = p["special"]
	var out: Array = []
	# körvägen
	var rl := PackedVector2Array()
	for q in d.get("route", []):
		rl.append(Vector2(float(q[0]), float(q[1])))
	var line: Polyline = null
	if rl.size() >= 2:
		line = Polyline.new(rl, 30.0)
		ctx.add_route(String(p["route"]), line)
		ctx.add_anchor(String(p["route"]) + "_start", {"pos": rl[0], "radius": 6.0})
		ctx.add_anchor(String(p["route"]) + "_end", {"pos": rl[rl.size() - 1], "radius": 6.0})
	# hus per ruta (specialhusen för sig)
	var chunks := {}
	for b in d.get("buildings", []):
		var pts: Array = b["pts"]
		var c := _centroid(pts)
		var sid := str(int(b["id"]))
		if special.has(sid):
			var loc := []
			for q in pts:
				loc.append([snappedf(float(q[0]) - c.x, 0.01), snappedf(float(q[1]) - c.y, 0.01)])
			out.append(Layout.entity("osm_" + sid, String(special[sid]), 0, c.x, ctx.height(c.x, c.y), c.y, 0.0, 1.0,
				{"pts": loc, "h": float(b["h"]), "name": String(b.get("name", ""))}))
			continue
		var key := Vector2i(int(floor(c.x / cm)), int(floor(c.y / cm)))
		if not chunks.has(key):
			chunks[key] = {"b": [], "r": [], "a": []}
		chunks[key]["b"].append(b)
	for r in d.get("roads", []):
		var c := _centroid(r["pts"])
		var key := Vector2i(int(floor(c.x / cm)), int(floor(c.y / cm)))
		if not chunks.has(key):
			chunks[key] = {"b": [], "r": [], "a": []}
		chunks[key]["r"].append(r)
	for a in d.get("areas", []):
		var c := _centroid(a["pts"])
		var key := Vector2i(int(floor(c.x / cm)), int(floor(c.y / cm)))
		if not chunks.has(key):
			chunks[key] = {"b": [], "r": [], "a": []}
		chunks[key]["a"].append(a)
	var keys := chunks.keys()
	keys.sort()
	for key in keys:
		var ch: Dictionary = chunks[key]
		var o := Vector2((key.x + 0.5) * cm, (key.y + 0.5) * cm)
		var y: float = ctx.height(o.x, o.y)
		var tag := "%d_%d" % [key.x, key.y]
		if not (ch["b"] as Array).is_empty():
			var bl: Array = []
			for b in ch["b"]:
				# [platt lista x,z..., höjd, typ, våningar, frö, låghus]
				bl.append([_local(b["pts"], o), float(b["h"]), String(b["t"]), int(b["lv"]), int(b["id"]) % 9973, int(b.get("low", 0))])
			out.append(Layout.entity("b" + tag, String(p["building_kind"]), 0, o.x, y, o.y, 0.0, 1.0, {"b": bl}))
		if not (ch["r"] as Array).is_empty():
			var rr: Array = []
			for r in ch["r"]:
				rr.append([_local(r["pts"], o), float(r["w"]), String(r["c"]), 1 if r.get("bridge", false) else 0, int(r.get("layer", 0))])
			out.append(Layout.entity("r" + tag, String(p["road_kind"]), 0, o.x, y, o.y, 0.0, 1.0, {"r": rr}))
		if not (ch["a"] as Array).is_empty():
			var aa: Array = []
			for a in ch["a"]:
				aa.append([_local(a["pts"], o), String(a["c"])])
			out.append(Layout.entity("a" + tag, String(p["area_kind"]), 0, o.x, y, o.y, 0.0, 1.0, {"a": aa}))
	# saker längs körvägen (en parkerad bil vid starten ...): vänd längs vägen, åt sidan side_m (höger = +)
	if line != null:
		var L: float = line.length
		for it in p["place"]:
			var at := float(it.get("at_m", 0.0))
			if at < 0.0:
				at = L + at
			var pt: Vector2 = line.point_at(at)
			var tg: Vector2 = line.tangent_at(at)
			if bool(it.get("back", false)):
				tg = -tg
			var right := Vector2(-tg.y, tg.x)
			pt += right * float(it.get("side_m", 0.0))
			out.append(Layout.entity(String(it["id"]), String(it["kind"]), int(it.get("variant", 0)), pt.x, ctx.height(pt.x, pt.y), pt.y,
				atan2(tg.x, tg.y), 1.0, (it.get("data", {}) as Dictionary).duplicate(true)))
	return out


static func _centroid(pts: Array) -> Vector2:
	var s := Vector2.ZERO
	for q in pts:
		s += Vector2(float(q[0]), float(q[1]))
	return s / maxf(1.0, float(pts.size()))


static func _local(pts: Array, o: Vector2) -> Array:
	var f: Array = []
	for q in pts:
		f.append(snappedf(float(q[0]) - o.x, 0.01))
		f.append(snappedf(float(q[1]) - o.y, 0.01))
	return f


static func _length(rl: PackedVector2Array) -> float:
	var s := 0.0
	for i in rl.size() - 1:
		s += rl[i].distance_to(rl[i + 1])
	return s
