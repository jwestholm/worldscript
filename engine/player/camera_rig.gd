extends RefCounted
## Kameravyer och tur ur demo-dokumentet. Vyer pekar på saker i världen med namn
## (rutt, ankare, entitet, aktör), aldrig på koordinater, så de fungerar för alla frön.

const Layout = preload("res://engine/core/layout.gd")
const Catalog = preload("res://engine/core/catalog.gd")
const SOLID_TAGS := ["tree", "building", "vehicle", "structure"]


## -> [position, mål, flyg] eller [] om vyn inte går att lösa.
static func view_pose(v: Dictionary, ctx: Object, layout: Dictionary, actors: Object, demo: Dictionary) -> Array:
	var s: float = ctx.size
	var eye := float(demo.get("player", {}).get("eye_m", 1.7))
	if not v.has("type") and v.has("pos") and v.has("look_at"):
		# fast kameraläge i världen (som i turerna): [x, y, z] och en punkt att titta på
		return [_v3(v["pos"]), _v3(v["look_at"]), true]
	match v.get("type", ""):
		"route":
			var r: Object = ctx.route(v["route"])
			if r == null:
				return []
			var pr := route_pose(ctx, r, float(v.get("t", 0.1)), float(v.get("ahead_m", 12.0)), eye)
			return [pr[0], pr[1], false]
		"anchor":
			var a: Dictionary = ctx.anchor(v["anchor"])
			if a.is_empty():
				return []
			var c: Vector2 = a["pos"]
			var away := (c - Vector2(s * 0.5, s * 0.5)).normalized()
			if away == Vector2.ZERO:
				away = Vector2(1, 0)
			var p := _free_spot(ctx, layout, c, away, float(a["radius"]) * float(v.get("dist_factor", 1.7)))
			return [_at(ctx, p, float(v.get("height", eye))), _at(ctx, c, float(v.get("target_height", 2.0))), false]
		"entity":
			var e := Layout.find(layout, v["id"])
			if e.is_empty():
				return []
			var c2 := Vector2(e["x"], e["z"])
			var f := Vector2(sin(float(e["rot"])), cos(float(e["rot"]))).rotated(-deg_to_rad(float(v.get("angle_deg", 0.0))))
			var p2 := _free_spot(ctx, layout, c2, f, float(v.get("dist", 10.0)))
			return [_at(ctx, p2, float(v.get("height", eye))), _at(ctx, c2, float(v.get("target_height", 1.5))), false]
		"actor":
			var act: Object = actors.get_actor(v["id"]) if actors else null
			if act == null:
				return []
			var c3: Vector2 = act.pos
			var f3 := Vector2(sin(act.yaw), cos(act.yaw))
			var p3 := c3 + f3 * float(v.get("dist", 6.0))
			return [_at(ctx, p3, float(v.get("height", eye))), _at(ctx, c3, float(v.get("target_height", 1.5))), false]
		"point":
			# från en punkt till en annan i världen, höjder över marken
			var fp: Array = v["from"]
			var tp: Array = v["at"]
			return [_at(ctx, Vector2(fp[0], fp[1]), float(v.get("height", eye))), _at(ctx, Vector2(tp[0], tp[1]), float(v.get("target_height", eye))), false]
		"room":
			var rp := room_point(ctx, v["room"], v.get("at", [0.2, 0.5]))
			var rl := room_point(ctx, v["room"], v.get("look", [0.8, 0.5]))
			if rp.is_empty() or rl.is_empty():
				return []
			return [(rp[0] as Vector3) + Vector3(0, float(v.get("height", eye)), 0), (rl[0] as Vector3) + Vector3(0, float(v.get("target_height", eye * 0.9)), 0), false]
		"overview":
			var h := float(v.get("height", 38.0))
			return [Vector3(s * 0.5, ctx.height(s * 0.5, s) + h, s * 1.02), Vector3(s * 0.5, 0.0, s * 0.45), true]
		"ground":
			var best := Vector2(s * 0.5, s * 0.5)
			var bscore := -99.0
			for ix in range(10, int(s) - 10, 3):
				for iz in range(10, int(s) - 10, 3):
					var sc := -absf(ctx.field("canopy", ix, iz, 0.5) - 0.45)
					if sc > bscore and (ctx.nearest_surface(ix, iz)[1] as float) > 6.0 and _clear(layout, ix, iz, 4.0):
						bscore = sc
						best = Vector2(ix, iz)
			var tq := best + Vector2(5.0, 2.0)
			return [_at(ctx, best, float(v.get("height", 3.0))), _at(ctx, tq, 0.0), true]
	return []


## t = 0..1 längs den del av rutten som ligger inne på den gångbara ytan.
static func route_pose(ctx: Object, r: Object, t: float, ahead: float, eye: float) -> Array:
	var span := inside_span(ctx, r)
	var d: float = lerpf(span.x, span.y, t)
	var p: Vector2 = r.point_at(d)
	var q: Vector2 = r.point_at(d + ahead)
	return [_at(ctx, p, eye), _at(ctx, q, eye - 0.2)]


static func inside_span(ctx: Object, r: Object) -> Vector2:
	var a := -1.0
	var b := 0.0
	var d := 0.0
	while d <= r.length:
		var p: Vector2 = r.point_at(d)
		if ctx.inside(p.x, p.y, 2.0):
			if a < 0.0:
				a = d
			b = d
		d += 1.0
	return Vector2(maxf(a, 0.0), b)


## Punkt i ett rum: at = [u, v] (0..1 över rummets rektangel) -> [golvpunkt Vector3] eller [].
static func room_point(ctx: Object, room_id: String, at: Array) -> Array:
	var r: Dictionary = ctx.structure.room(room_id)
	if r.is_empty():
		return []
	var rc: Rect2 = r["rect"]
	var uv := Layout.turn_uv(float(at[0]), float(at[1]), int(r.get("turn", 0))) # rummet kan vara vridet (huset vänt)
	var x := rc.position.x + rc.size.x * uv.x
	var z := rc.position.y + rc.size.y * uv.y
	return [Vector3(x, float(r["y"]), z)]


## Punkt i en trappa: at = "bottom" (lopp A:s början), "landing", "top" (lopp B:s slut).
static func stair_point(ctx: Object, stair_ref: String, at: String) -> Array:
	var parts := stair_ref.split("/")
	if parts.size() != 2:
		return []
	var b: Dictionary = ctx.structure.buildings.get(parts[0], {})
	for s in b.get("stairs", []):
		if s["id"] != parts[1]:
			continue
		var la: Dictionary = s["lanes"][0]
		var lb: Dictionary = s["lanes"][-1]
		match at:
			"landing":
				if s.has("turn_path"):
					return [s["turn_path"][1]]
				var lr: Rect2 = s["landing"]
				return [Vector3(lr.get_center().x, s["mid"], lr.get_center().y)]
			"bottom":
				return [_lane_end(la, false)]
			"top":
				return [_lane_end(lb, true)]
	return []


static func _lane_end(ln: Dictionary, high: bool) -> Vector3:
	var r: Rect2 = ln["rect"]
	var axis: String = ln["axis"]
	var c := r.get_center()
	# "z": högre mot z-max, "-z": högre mot z-min (samma för x)
	var toward_max := (axis == "z" or axis == "x") == high
	var d := 0.35
	if axis.ends_with("z"):
		c.y = (r.end.y - d) if toward_max else (r.position.y + d)
	else:
		c.x = (r.end.x - d) if toward_max else (r.position.x + d)
	return Vector3(c.x, float(ln["y1"]) if high else float(ln["y0"]), c.y)


static func _path_point(ctx: Object, pt: Dictionary) -> Array:
	if pt.has("room"):
		return room_point(ctx, pt["room"], pt.get("at", [0.5, 0.5]))
	if pt.has("stair"):
		return stair_point(ctx, pt["stair"], pt.get("at", "bottom"))
	return []


static func _at(ctx: Object, p: Vector2, h: float) -> Vector3:
	return Vector3(p.x, ctx.height(p.x, p.y) + h, p.y)


## Kamerapunkt på avståndet dist från c i riktningen dir, flyttad (vridning, avstånd) tills
## inget fast föremål (träd, byggnad, fordon) står närmare än 2.5 m.
static func _free_spot(ctx: Object, layout: Dictionary, c: Vector2, dir: Vector2, dist: float) -> Vector2:
	var solid := _solids(layout)
	for k in 24:
		var turn := deg_to_rad(12.0 * float((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0))
		var dd := dist * (1.0 - 0.06 * float(k / 6))
		var p := c + dir.rotated(turn) * dd
		if not ctx.inside(p.x, p.y, 1.0):
			continue
		var ok := true
		for e in solid:
			if Vector2(e["x"], e["z"]).distance_to(p) < 2.5 + float(e.get("data", {}).get("hw", 0.0)):
				ok = false
				break
		if ok:
			return p
	return c + dir * dist


static func _solids(layout: Dictionary) -> Array:
	var cat: Object = Catalog.shared()
	var solid_kinds := {}
	for m in cat.of_type("kind"):
		for t in m.get("tags", []):
			if t in SOLID_TAGS:
				solid_kinds[m["id"]] = true
	return layout["entities"].filter(func(e): return solid_kinds.has(e["kind"]))


static func _clear(layout: Dictionary, x: float, z: float, r: float) -> bool:
	for e in layout["entities"]:
		var dx: float = float(e["x"]) - x
		var dz: float = float(e["z"]) - z
		if dx * dx + dz * dz < r * r:
			return false
	return true


## Skjut ut spelaren ur fasta objekt (meta "blocks" = halva fotavtrycket).
static func push_out(world_root: Node3D, p: Vector2, r: float) -> Vector2:
	if world_root == null:
		return p
	var objs := world_root.get_node_or_null("Objects")
	if objs == null:
		return p
	for n in objs.get_children():
		var b: Dictionary = n.get_meta("blocks", {})
		if b.is_empty():
			continue
		var nd := n as Node3D
		var rot := nd.rotation.y
		var c := Vector2(nd.position.x, nd.position.z)
		var l := (p - c).rotated(rot)
		var hw: float = float(b["hw"]) + r
		var hd: float = float(b["hd"]) + r
		if absf(l.x) < hw and absf(l.y) < hd:
			if hw - absf(l.x) < hd - absf(l.y):
				l.x = signf(l.x) * hw
			else:
				l.y = signf(l.y) * hd
			p = c + l.rotated(-rot)
	return p


# ---------- tur ----------

static func tour_length(tour: Dictionary, ctx: Object = null) -> float:
	var t := 0.0
	for seg in tour.get("segments", []):
		t += seg_duration(seg, ctx) + float(seg.get("hold", 0.0))
	return t


## Längd i sekunder: "s", eller för "rooms" utan "s": vägens längd / speed_mps.
static func seg_duration(seg: Dictionary, ctx: Object) -> float:
	if seg.has("s"):
		return float(seg["s"])
	if seg.get("do", "") == "rooms" and ctx != null:
		var pts := rooms_points(ctx, seg)
		var total := 0.0
		for i in pts.size() - 1:
			total += (pts[i] as Vector3).distance_to(pts[i + 1])
		var walk_s := maxf(1.0, total / float(seg.get("speed_mps", 1.0)))
		var extra := 0.0
		for pz in walk_pauses(seg, walk_s):
			extra += float(pz["s"]) + PAUSE_RAMP
		return walk_s + extra
	return 1.0


const PAUSE_RAMP := 0.6 # sekunder att bromsa in och att komma igång igen


## Stopp under en promenad ("pauses": "auto" (standard för rooms), false, eller en lista {at, s, kind, side}).
## Han stannar och lyssnar (listen: huvudet lite på sned, blicken ner), kastar en rädd blick bakåt över axeln
## (glance) eller vänder sig om helt (turn). Bestämt av rutten (samma tur varje gång), ungefär var
## pause_every_s:e sekund. Inte i jakter (glance i segmentet) eller när man springer.
static func walk_pauses(seg: Dictionary, walk_s: float) -> Array:
	var pv: Variant = seg.get("pauses", "auto")
	if pv is bool and not pv:
		return []
	if seg.has("glance") or float(seg.get("speed_mps", 1.0)) > 1.6:
		return []
	if pv is Array:
		return pv
	if float(seg.get("_pauses_w", -1.0)) == walk_s:
		return seg["_pauses"]
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(JSON.stringify(seg.get("route", [])))
	var every := float(seg.get("pause_every_s", 12.0))
	var t := rng.randf_range(every * 0.45, every * 1.0)
	while t < walk_s - 3.0:
		var r := rng.randf()
		var kind := "listen" if r < 0.5 else ("glance" if r < 0.8 else "turn")
		var dur: float = {"listen": rng.randf_range(2.2, 4.2), "glance": rng.randf_range(1.6, 2.4), "turn": rng.randf_range(2.4, 3.4)}[kind]
		out.append({"at": snappedf(t, 0.01), "s": snappedf(dur, 0.01), "kind": kind, "side": 1.0 if rng.randf() < 0.5 else -1.0})
		t += rng.randf_range(every * 0.7, every * 1.4)
	seg["_pauses"] = out
	seg["_pauses_w"] = walk_s
	return out


## Segmenttid -> [gångtid, stoppets sort ("" = går), andel av stoppet 0..1, sida]. Inbromsning och
## igångsättning är linjära i fart (mjukt), själva stoppet står still.
static func walk_time(pauses: Array, lt: float) -> Array:
	var shift := 0.0
	var r := PAUSE_RAMP
	for pz in pauses:
		var a: float = float(pz["at"]) + shift
		var d: float = pz["s"]
		if lt < a:
			return [lt - shift, "", 0.0, 0.0]
		var x := lt - a
		var W := 2.0 * r + d
		if x < W:
			var prog: float
			if x < r:
				prog = x - x * x / (2.0 * r)
			elif x < r + d:
				prog = r * 0.5
			else:
				var y := x - r - d
				prog = r * 0.5 + y * y / (2.0 * r)
			return [float(pz["at"]) + prog, String(pz["kind"]), x / W, float(pz["side"])]
		shift += d + r
	return [lt - shift, "", 0.0, 0.0]


## Vilket stopp turen är i just nu (för rädsla och ljud): [sort, andel] eller ["", 0].
static func tour_pause(tour: Dictionary, t: float, ctx: Object) -> Array:
	var acc := 0.0
	for seg in tour.get("segments", []):
		var dur := seg_duration(seg, ctx)
		var hold := float(seg.get("hold", 0.0))
		if t < acc + dur + hold:
			if seg.get("do", "") != "rooms" or t > acc + dur:
				return ["", 0.0]
			var pts := rooms_points(ctx, seg)
			var total := 0.0
			for i in pts.size() - 1:
				total += (pts[i] as Vector3).distance_to(pts[i + 1])
			var walk_s := maxf(1.0, total / float(seg.get("speed_mps", 1.0)))
			var wt := walk_time(walk_pauses(seg, walk_s), t - acc)
			return [wt[1], wt[2]]
		acc += dur + hold
	return ["", 0.0]


## Punkterna för en "rooms"-promenad: rum i ordning; dörrar och trappor emellan hittas i byggnaden.
## route: "byggnad/rum" | {"room", "at": [u, v]} | {"pos": [x, z]} (ute). Cachas per bygge.
static func rooms_points(ctx: Object, seg: Dictionary) -> Array:
	if seg.get("_ctx", -1) == ctx.get_instance_id():
		return seg["_pts"]
	var pts: Array = []
	var cur: Dictionary = {}
	var cur_pos := Vector3.INF
	var route: Array = seg.get("route", [])
	for k in route.size():
		var item: Variant = route[k]
		var rid := ""
		var at: Array = []
		if item is String:
			rid = item
		elif item is Dictionary and (item as Dictionary).has("room"):
			rid = item["room"]
			at = item.get("at", [])
		elif item is Dictionary and (item as Dictionary).has("peek") and not cur.is_empty():
			# ställ dig framför dörren till ett rum (för att öppna den och titta in)
			var pk := peek_info(ctx, cur["id"], item["peek"])
			if not pk.is_empty():
				var sp: Vector3 = pk["stand"]
				pts.append(sp)
			continue
		elif item is Dictionary and (item as Dictionary).has("pos"):
			var pp: Array = item["pos"]
			var gy: float = ctx.ground(float(pp[0]), float(pp[1]))
			cur_pos = Vector3(pp[0], gy, pp[1])
			if not cur.is_empty():
				# ut ur byggnaden: genom närmaste ytterdörr från rummet man är i
				var outp := _enter_from_outside(ctx, cur, cur_pos)
				outp.reverse()
				pts.append_array(outp)
			pts.append(cur_pos)
			cur = {}
			continue
		var r: Dictionary = ctx.structure.room(rid)
		if r.is_empty():
			push_warning("tur: okänt rum " + rid)
			continue
		if cur.is_empty() and cur_pos != Vector3.INF:
			pts.append_array(_enter_from_outside(ctx, r, cur_pos))
		elif not cur.is_empty() and cur["id"] != r["id"]:
			pts.append_array(_transition(ctx, cur, r))
		var rp := Vector3.INF
		if not at.is_empty():
			rp = room_point(ctx, rid, at)[0]
		elif cur.is_empty() and cur_pos == Vector3.INF or k == route.size() - 1:
			rp = room_point(ctx, rid, [0.5, 0.5])[0]
		if rp != Vector3.INF:
			# inte mitt i ett bord eller en säng: knuffa punkten ut ur möbler (fasta hinder i strukturen)
			var q := Vector2(rp.x, rp.z)
			for it in 4:
				q = ctx.structure.push_out(q, rp.y, 0.55)
			pts.append(Vector3(q.x, rp.y, q.y))
		cur = r
		cur_pos = Vector3.INF
	pts = plan_around(ctx, pts, float(seg.get("clearance_m", NAV_R)))
	seg["_pts"] = pts
	seg["_ctx"] = ctx.get_instance_id()
	return pts


const NAV_R := 0.3 # kroppens radie för turens vägplanering


## Plana sträckor (samma våning) planeras runt hinder: möbler, lådor, fasta dörrblad, väggkanter.
## Trappor och sträckor ute lämnas raka.
static func plan_around(ctx: Object, pts: Array, r: float) -> Array:
	if pts.size() < 2 or ctx.structure.walks.is_empty():
		return pts
	var out: Array = [pts[0]]
	for i in range(1, pts.size()):
		var a: Vector3 = out[-1]
		var b: Vector3 = pts[i]
		if absf(a.y - b.y) > 0.04:
			out.append(b)
			continue
		var path: Array = ctx.structure.find_path(a, b, r)
		if path.is_empty():
			path = ctx.structure.find_path(a, b, r * 0.7)
		if path.is_empty():
			out.append(b)
		else:
			for q in path:
				out.append(Vector3((q as Vector3).x, b.y, (q as Vector3).z))
	# inga små fram-och-tillbaka-steg (punkter tätare än 0,3 m slås ihop, utom i trappor)
	var clean: Array = [out[0]]
	for k in range(1, out.size()):
		var q2: Vector3 = out[k]
		var last: Vector3 = clean[-1]
		if q2.distance_to(last) < 0.3 and absf(q2.y - last.y) <= 0.04 and k < out.size() - 1:
			continue
		clean.append(q2)
	# runda hörnen (Chaikin, två varv) där den rundade linjen fortfarande är fri: mjuk gång, inga knyckar
	for it in 2:
		var sm: Array = [clean[0]]
		for k2 in range(1, clean.size() - 1):
			var p0: Vector3 = clean[k2 - 1]
			var p1: Vector3 = clean[k2]
			var p2: Vector3 = clean[k2 + 1]
			if absf(p0.y - p1.y) > 0.04 or absf(p2.y - p1.y) > 0.04:
				sm.append(p1)
				continue
			var a := p1.lerp(p0, minf(0.25, 0.6 / maxf(p1.distance_to(p0), 0.01)))
			var b := p1.lerp(p2, minf(0.25, 0.6 / maxf(p1.distance_to(p2), 0.01)))
			if ctx.structure.nav_line(Vector2(a.x, a.z), Vector2(b.x, b.z), p1.y, r * 0.75):
				sm.append(a)
				sm.append(b)
			else:
				sm.append(p1)
		sm.append(clean[-1])
		clean = sm
	return clean


## Dörren mellan två rum på samma våning: var man står (på from-sidan), vart man tittar (rummets mitt)
## och de rörliga dörrbladen (index i ctx.structure.doors).
static func peek_info(ctx: Object, from_id: String, to_id: String) -> Dictionary:
	var a: Dictionary = ctx.structure.room(from_id)
	var b: Dictionary = ctx.structure.room(to_id)
	if a.is_empty() or b.is_empty():
		return {}
	var spec := _building_of(ctx, a)
	var ra: Rect2 = (a["rect"] as Rect2).grow(0.5)
	var rb: Rect2 = (b["rect"] as Rect2).grow(0.5)
	var docs: Array = spec.get("doors", [])
	for i in docs.size():
		var d: Dictionary = docs[i]
		if d["floor"] != a["floor"] or not (ra.has_point(d["at"]) and rb.has_point(d["at"])):
			continue
		var dp := _door_points(ctx, d, a, 0.95)
		var leaves: Array = []
		var pre := String(from_id).get_base_dir() + "/door%d:" % i
		for k in ctx.structure.doors.size():
			if String(ctx.structure.doors[k]["id"]).begins_with(pre):
				leaves.append(k)
		var c: Vector2 = (b["rect"] as Rect2).get_center()
		return {"stand": dp[0], "door": Vector3((d["at"] as Vector2).x, d["y"], (d["at"] as Vector2).y), "look": Vector3(c.x, float(b["y"]), c.y), "leaves": leaves}
	return {}


## Segment med "peek": {"room", "open": [start, slut], "close": [start, slut]} (andelar av stoppet):
## dörrbladens vinklar vid tiden t. -> [[dörrindex, theta], ...]
static func tour_doors(tour: Dictionary, t: float, ctx: Object) -> Array:
	var acc := 0.0
	var out: Array = []
	var prev_room := ""
	for seg in tour.get("segments", []):
		var dur := seg_duration(seg, ctx)
		var hold := float(seg.get("hold", 0.0))
		if seg.has("peek") and t >= acc + dur - 1.0 and t <= acc + dur + hold + 1.0:
			var pk_spec: Dictionary = seg["peek"]
			var from_id := String(pk_spec.get("from", _seg_room(seg)))
			var pk := peek_info(ctx, from_id, pk_spec["room"])
			if not pk.is_empty():
				var w := clampf((t - acc - dur) / maxf(hold, 0.01), 0.0, 1.0)
				var op: Array = pk_spec.get("open", [0.08, 0.3])
				var cl: Array = pk_spec.get("close", [0.8, 0.9])
				var k := smoothstep(float(op[0]), float(op[1]), w) * (1.0 - smoothstep(float(cl[0]), float(cl[1]), w))
				for li in pk["leaves"]:
					var d: Dictionary = ctx.structure.doors[li]
					out.append([li, lerpf(float(d["min"]), minf(float(d["max"]), float(pk_spec.get("open_deg", 80.0)) * PI / 180.0), k)])
		acc += dur + hold
	return out


## Rummet där ett rooms-segment slutar (sista rumsnamnet i rutten).
static func _seg_room(seg: Dictionary) -> String:
	var rid := ""
	for item in seg.get("route", []):
		if item is String:
			rid = item
		elif item is Dictionary and (item as Dictionary).has("room"):
			rid = item["room"]
	return rid


static func _building_of(ctx: Object, r: Dictionary) -> Dictionary:
	return ctx.structure.buildings.get(String(r["id"]).get_base_dir(), {})


static func _door_points(ctx: Object, d: Dictionary, a: Dictionary, off: float) -> Array:
	var at: Vector2 = d["at"]
	var n := Vector2(0, 1) if d.get("horizontal", true) else Vector2(1, 0)
	var ca: Vector2 = (a["rect"] as Rect2).get_center()
	if (ca - at).dot(n) < 0.0:
		n = -n
	var y: float = d["y"]
	at += _leaf_shift(ctx, d, n)
	return [Vector3(at.x + n.x * off, y, at.y + n.y * off), Vector3(at.x - n.x * off, y, at.y - n.y * off)]


## Ett dörrblad står snett i öppningen (hänger på ett gångjärn, eller kan inte öppnas helt för att det tar i
## något): gå genom dörren på sidan bort från gångjärnet, så långt kroppen ryms, i stället för mitt i.
static func _leaf_shift(ctx: Object, d: Dictionary, n: Vector2) -> Vector2:
	if ctx == null or ctx.get("structure") == null:
		return Vector2.ZERO
	var t := Vector2(-n.y, n.x)
	var at: Vector2 = d["at"]
	var w := float(d.get("w", 0.9))
	var sh := 0.0
	for lf: Dictionary in ctx.structure.doors:
		# bladets vinkel när man går igenom: fast blad där det hänger, annars helt öppet (ändläget kan vara
		# mindre än 90° om bladet tar i något); vid ~90° ligger det mot väggen och står inte i vägen
		var th_eff := float(lf["theta"]) if lf["fixed"] else float(lf["max"])
		if absf(th_eff) > deg_to_rad(84.0) or absf(float(lf["y0"]) - float(d["y"])) > 0.5:
			continue
		var h: Vector2 = lf["hinge"]
		if absf((h - at).dot(n)) > 0.3 or absf((h - at).dot(t)) > w * 0.5 + 0.15:
			continue
		sh -= signf((h - at).dot(t)) * clampf(w * 0.5 - 0.29, 0.0, 0.3)
	return t * sh


static func _transition(ctx: Object, a: Dictionary, b: Dictionary) -> Array:
	var spec := _building_of(ctx, a)
	if absf(float(a["y"]) - float(b["y"])) < 0.5:
		var ra: Rect2 = (a["rect"] as Rect2).grow(0.5)
		var rb: Rect2 = (b["rect"] as Rect2).grow(0.5)
		var best: Dictionary = {}
		for d in spec.get("doors", []):
			if d["floor"] == a["floor"] and ra.has_point(d["at"]) and rb.has_point(d["at"]) and d.get("state", "open") != "closed":
				best = d
				break
		if best.is_empty():
			push_warning("tur: ingen dörr mellan %s och %s" % [a["id"], b["id"]])
			return []
		return _door_points(ctx, best, a, 0.7)
	# trappa mellan våningarna
	for s in spec.get("stairs", []):
		var sr: Rect2 = s["rect"]
		if not ((a["rect"] as Rect2).intersects(sr) and (b["rect"] as Rect2).intersects(sr)):
			continue
		var lid: String = String(a["id"]).get_base_dir()
		var ref := lid + "/" + String(s["id"])
		var up: bool = s["from"] == a["floor"] and s["to"] == b["floor"]
		var down: bool = s["to"] == a["floor"] and s["from"] == b["floor"]
		if not (up or down):
			continue
		var la: Dictionary = s["lanes"][0]
		var lb: Dictionary = s["lanes"][-1]
		var bottom: Vector3 = stair_point(ctx, ref, "bottom")[0]
		var top: Vector3 = stair_point(ctx, ref, "top")[0]
		var approach := bottom + _low_dir(la) * 0.45
		var leave := top - _low_dir(lb) * 0.45
		var seq := [approach, bottom]
		# alla vilplan i ordning (en trappa längs en mittlinje kan ha flera svängar)
		if s.has("turn_path"):
			seq.append_array(s["turn_path"])
		else:
			for lg: Array in s.get("landings", [[s["landing"], s["mid"]]]):
				var lgr: Rect2 = lg[0]
				seq.append(Vector3(lgr.get_center().x, float(lg[1]), lgr.get_center().y))
		seq.append_array([top, leave])
		if down:
			seq.reverse()
		return seq
	push_warning("tur: ingen trappa mellan %s och %s" % [a["id"], b["id"]])
	return []


## Riktning mot loppets nedre ände.
static func _low_dir(ln: Dictionary) -> Vector3:
	match String(ln["axis"]):
		"z": return Vector3(0, 0, -1)
		"-z": return Vector3(0, 0, 1)
		"x": return Vector3(-1, 0, 0)
	return Vector3(1, 0, 0)


static func _enter_from_outside(ctx: Object, r: Dictionary, from: Vector3) -> Array:
	var spec := _building_of(ctx, r)
	var best: Dictionary = {}
	var bd := INF
	var rr: Rect2 = (r["rect"] as Rect2).grow(0.6)
	for d in spec.get("doors", []):
		if d.get("ext", false) and rr.has_point(d["at"]):
			var dd: float = (d["at"] as Vector2).distance_to(Vector2(from.x, from.z))
			if dd < bd:
				bd = dd
				best = d
	if best.is_empty():
		return []
	var dp := _door_points(ctx, best, r, 0.7)
	var outside: Vector3 = dp[1]
	var n := (outside - (dp[0] as Vector3)).normalized()
	var o2 := outside + n * 2.6
	var o2y: float = ctx.ground(o2.x, o2.z, outside.y)
	return [Vector3(o2.x, o2y if not is_nan(o2y) else outside.y, o2.z), Vector3(outside.x, outside.y, outside.z), dp[0]]


## Slutställningen för varje passerat avsnitt räknas en gång per tur och värld (annars räknas alla
## tidigare avsnitt om varje bildruta, och det växer med turens längd).
static var _end_cache := {}
static var _end_tour: Dictionary = {}
static var _end_ctx: Object = null


static func tour_pose(tour: Dictionary, t: float, ctx: Object, layout: Dictionary, actors: Object, demo: Dictionary) -> Array:
	if not is_same(tour, _end_tour) or _end_ctx != ctx:
		_end_cache = {}
		_end_tour = tour
		_end_ctx = ctx
	var prev: Array = []
	var acc := 0.0
	var si := -1
	for seg in tour.get("segments", []):
		si += 1
		var dur := seg_duration(seg, ctx)
		var hold := float(seg.get("hold", 0.0))
		var local := t - acc
		if local < dur + hold:
			# bara det segment man är i räknas (de tidigare: deras slutpose ur cachen)
			var pose := _seg_pose(seg, clampf(local, 0.0, dur), dur, [] if seg.get("cut", false) else prev, ctx, layout, actors, demo)
			if local > dur and pose.size() == 2:
				pose = _hold_pose(seg, pose, (local - dur) / maxf(hold, 0.01), hold, ctx, layout)
			# se sig omkring medan man står still: vänster, höger, tillbaka
			if local > dur and seg.has("look_around_deg") and pose.size() == 2:
				var w := (local - dur) / maxf(hold, 0.01)
				var ang := deg_to_rad(float(seg["look_around_deg"])) * sin(TAU * w) * smoothstep(0.0, 0.15, w) * (1.0 - smoothstep(0.85, 1.0, w))
				var eye_p: Vector3 = pose[0]
				var d: Vector3 = (pose[1] as Vector3) - eye_p
				pose = [eye_p, eye_p + d.rotated(Vector3.UP, ang) + Vector3(0, float(seg.get("look_up", 0.0)) * sin(PI * w), 0)]
			return pose
		if not _end_cache.has(si):
			_end_cache[si] = _seg_pose(seg, dur, dur, [] if seg.get("cut", false) else prev, ctx, layout, actors, demo)
		prev = _end_cache[si]
		acc += dur + hold
	return prev if not prev.is_empty() else [Vector3.ZERO, Vector3.FORWARD]


## Under ett "hold": sätta sig ("sit_m": så mycket lägre ögonen kommer), titta på något ("look_at": {room, at, h};
## "lean_m": luta sig fram mot det),
## och söka av rummet med lampan ("search": "auto" = föremålen i rummet, eller en lista {room, at, h}):
## blicken går till varje föremål i tur och ordning, stannar och lyser runt det.
static func _hold_pose(seg: Dictionary, pose: Array, w: float, hold: float, ctx: Object, layout: Dictionary) -> Array:
	var eye_p: Vector3 = pose[0]
	var look: Vector3 = pose[1]
	if seg.has("peek"):
		# titta mot dörren, luta sig fram när den går upp och se in i rummet, dra sig tillbaka innan den stängs
		var pk_spec: Dictionary = seg["peek"]
		var pk := peek_info(ctx, String(pk_spec.get("from", _seg_room(seg))), pk_spec["room"])
		if not pk.is_empty():
			var eye_h := eye_p.y - float((pk["stand"] as Vector3).y)
			var door: Vector3 = (pk["door"] as Vector3) + Vector3(0, eye_h * 0.92, 0)
			var inside: Vector3 = (pk["look"] as Vector3) + Vector3(0, eye_h * 0.8, 0)
			var op: Array = pk_spec.get("open", [0.08, 0.3])
			var cl: Array = pk_spec.get("close", [0.8, 0.9])
			var lean := smoothstep(float(op[0]) + 0.05, float(op[1]) + 0.1, w) * (1.0 - smoothstep(float(cl[0]) - 0.1, float(cl[0]), w))
			var to_door := Vector3(door.x - eye_p.x, 0, door.z - eye_p.z)
			eye_p += to_door.normalized() * 0.35 * lean
			look = door.lerp(inside, lean)
			# svep blicken lite i rummet medan man tittar in
			look += Vector3(to_door.z, 0, -to_door.x).normalized() * sin(TAU * w * 1.5) * 0.9 * lean
			return [eye_p, look]
	if seg.has("sit_m"):
		var k := smoothstep(0.0, minf(0.25, 2.0 / maxf(hold, 0.1)), w) * (1.0 - smoothstep(0.92, 1.0, w))
		eye_p.y -= float(seg["sit_m"]) * k
	if seg.has("look_at"):
		var la: Dictionary = seg["look_at"]
		var lp := room_point(ctx, la["room"], la.get("at", [0.5, 0.5]))
		if not lp.is_empty():
			var tgt: Vector3 = (lp[0] as Vector3) + Vector3(0, float(la.get("h", 0.8)), 0)
			look = look.lerp(tgt, smoothstep(0.0, 0.12, w) * (1.0 - smoothstep(0.93, 1.0, w)))
			# "lean_m": luta sig fram mot det man tittar på (läsa papper på ett bord)
			if seg.has("lean_m"):
				var kl := smoothstep(0.05, 0.25, w) * (1.0 - smoothstep(0.9, 0.98, w))
				var hz := Vector3(tgt.x - eye_p.x, 0, tgt.z - eye_p.z)
				if hz.length() > 0.05:
					eye_p += hz.normalized() * minf(float(seg["lean_m"]), hz.length() - 0.15) * kl
	if seg.has("search"):
		var targets := search_targets(seg, eye_p, ctx, layout)
		if not targets.is_empty():
			var n := targets.size()
			var f := clampf(w * 1.1 - 0.05, 0.0, 0.9999) * n
			var i := int(f)
			var fu := f - float(i)
			var a: Vector3 = targets[maxi(i - 1, 0)] if i > 0 else look
			var b: Vector3 = targets[i]
			# flytta (35 %), sedan sakta cirklar runt föremålet
			var m := smoothstep(0.0, 0.35, fu)
			var circle := Vector3(cos(fu * TAU * 1.3), sin(fu * TAU * 1.3) * 0.6, 0) * 0.35 * smoothstep(0.3, 0.5, fu)
			var right := (b - eye_p).cross(Vector3.UP).normalized()
			look = a.lerp(b, m) + right * circle.x + Vector3(0, circle.y, 0)
			if w > 0.92:
				look = look.lerp(pose[1], smoothstep(0.92, 1.0, w))
	return [eye_p, look]


## Föremål att lysa på: närmaste i rummet (inte skräp på golvet), sorterade runt betraktaren.
static func search_targets(seg: Dictionary, eye_p: Vector3, ctx: Object, layout: Dictionary) -> Array:
	var sv: Variant = seg["search"]
	var out: Array = []
	if sv is Array:
		for it in sv:
			var lp := room_point(ctx, it["room"], it.get("at", [0.5, 0.5]))
			if not lp.is_empty():
				out.append((lp[0] as Vector3) + Vector3(0, float(it.get("h", 0.8)), 0))
		return out
	if seg.get("_search_ctx", -1) == ctx.get_instance_id():
		return seg["_search"]
	var room: Dictionary = ctx.structure.room_at(eye_p.x, eye_p.z, eye_p.y - 1.0)
	var skip := ["debris", "litter", "papers", "ceiling_lamp", "graffiti", "door"]
	var cand: Array = []
	if not room.is_empty():
		for e in layout.get("entities", []):
			if (e.get("data", {}) as Dictionary).get("room", "") == room["id"] and not (e["kind"] in skip):
				var p := Vector3(e["x"], float(e["y"]) + 0.6, e["z"])
				cand.append([atan2(p.x - eye_p.x, p.z - eye_p.z), p, p.distance_to(eye_p)])
	# de närmaste, sedan i ordning runt betraktaren
	cand.sort_custom(func(x, y): return x[2] < y[2])
	cand = cand.slice(0, int(seg.get("search_max", 4)))
	cand.sort_custom(func(x, y): return x[0] < y[0])
	for c in cand:
		out.append(c[1])
	seg["_search"] = out
	seg["_search_ctx"] = ctx.get_instance_id()
	return out


## Händelser som turen utlöser: [[tid, haunt-id]] ("haunt": {"id", "t"} i ett segment, t sekunder in i hold).
static func tour_haunts(tour: Dictionary, ctx: Object) -> Array:
	var out: Array = []
	var acc := 0.0
	for seg in tour.get("segments", []):
		var dur := seg_duration(seg, ctx)
		if seg.has("haunt"):
			var hl: Array = seg["haunt"] if seg["haunt"] is Array else [seg["haunt"]]
			for hs in hl:
				out.append([acc + dur + float(hs.get("t", 0.0)), String(hs["id"])])
		acc += dur + float(seg.get("hold", 0.0))
	return out


static func _seg_pose(seg: Dictionary, lt: float, dur: float, prev: Array, ctx: Object, layout: Dictionary, actors: Object, demo: Dictionary) -> Array:
	var eye := float(demo.get("player", {}).get("eye_m", 1.7))
	var u := lt / maxf(dur, 0.001)
	match seg.get("do", ""):
		"walk":
			var r: Object = ctx.route(seg["route"])
			if r == null:
				return prev
			var tt := lerpf(float(seg["from"]), float(seg["to"]), u)
			var wp := route_pose(ctx, r, tt, 9.0, eye)
			return _blend(prev, wp, smoothstep(0.0, 0.25, u))
		"goto":
			var v := _find_view(demo, seg["view"])
			var vp := view_pose(v, ctx, layout, actors, demo) if not v.is_empty() else []
			if vp.is_empty():
				return prev
			var g := _blend(prev, [vp[0], vp[1]], smoothstep(0.0, 1.0, u))
			# "arc": flyg i en båge upp över träden på vägen dit
			if g.size() == 2 and seg.has("arc"):
				g[0] = (g[0] as Vector3) + Vector3(0, float(seg["arc"]) * sin(PI * u), 0)
			return g
		"path", "rooms":
			# gå genom punkter (rum, trappor) i ögonhöjd, blicken mot en punkt längre fram
			var pts: Array = []
			if seg["do"] == "rooms":
				pts = rooms_points(ctx, seg)
			for pt in seg.get("points", []):
				var q := _path_point(ctx, pt)
				if not q.is_empty():
					pts.append(q[0])
			if pts.size() < 2:
				return prev
			var total := 0.0
			var lens: Array = []
			for i in pts.size() - 1:
				var l: float = (pts[i] as Vector3).distance_to(pts[i + 1])
				lens.append(l)
				total += l
			var at_d := total * smoothstep(0.0, 1.0, u) if seg.get("ease", false) else total * u
			var pause := [0.0, "", 0.0, 0.0]
			if seg["do"] == "rooms":
				var walk_s := maxf(1.0, total / float(seg.get("speed_mps", 1.0)))
				var pzs := walk_pauses(seg, walk_s)
				if not pzs.is_empty():
					pause = walk_time(pzs, lt)
					at_d = total * clampf(float(pause[0]) / walk_s, 0.0, 1.0)
			var pos := _along(pts, lens, at_d)
			var ahead := float(seg.get("ahead_m", 3.0))
			var look := _ahead_point(pts, lens, total, at_d, ahead)
			# inomhus: blicken mot den punkt längst fram på vägen som syns (runt ett hörn, genom en dörr, i trappans
			# U-sväng), inte in i väggen där punkten längre fram ligger bakom den; syns ingen: gångriktningen
			if seg["do"] == "rooms" and ctx.get("structure") != null and not seg.get("stare", false):
				var eye_v := pos + Vector3(0, eye, 0)
				var lk_y := eye * float(seg.get("look_drop", 0.92))
				if not _sees(ctx.structure, eye_v, look + Vector3(0, lk_y, 0)):
					var found := false
					for f: float in [0.8, 0.6, 0.45, 0.3]:
						var c := _ahead_point(pts, lens, total, at_d, ahead * f)
						if _sees(ctx.structure, eye_v, c + Vector3(0, lk_y, 0)):
							look = pos + (c - pos).normalized() * ahead if (c - pos).length() > 0.05 else c
							found = true
							break
					if not found:
						var tg := _ahead_point(pts, lens, total, at_d, 0.25) - pos
						if tg.length() > 0.01:
							look = pos + tg.normalized() * ahead
			# "glance": [[u0, u1], ...] blicken kastas bakåt över axeln (jagad)
			for gw in seg.get("glance", []):
				var g0: float = gw[0]
				var g1: float = gw[1]
				var gk := smoothstep(g0, g0 + (g1 - g0) * 0.3, u) * (1.0 - smoothstep(g1 - (g1 - g0) * 0.3, g1, u))
				if gk > 0.0:
					var back := pos + (pos - look).rotated(Vector3.UP, 0.35)
					look = look.lerp(back, gk)
			var pp := [pos + Vector3(0, eye, 0), look + Vector3(0, eye * float(seg.get("look_drop", 0.92)), 0)]
			var pkind: String = str(pause[1])
			if pkind != "":
				pp = _pause_look(pp, pkind, float(pause[2]), float(pause[3]))
			# börjar segmentet där förra slutade blandas bara blicken: en rak blandning av positionen skär hörn
			# genom väggar (förra slutpunkten står still medan rutten svänger genom en dörr)
			if not prev.is_empty() and ((prev[0] as Vector3) - ((pts[0] as Vector3) + Vector3(0, eye, 0))).length() < 0.8:
				var bl := _blend(prev, pp, smoothstep(0.0, 0.15, u))
				return [pp[0], bl[1]]
			return _blend(prev, pp, smoothstep(0.0, 0.15, u))
		"drive":
			# en entitet (en bil) kör längs en rutt; kameran följer den (cam: top, chase, side, orbit)
			var dp := drive_pose(seg, u, ctx)
			if dp.is_empty():
				return prev
			return _blend(prev, drive_cam(seg, u, dp, ctx), smoothstep(0.0, float(seg.get("blend", 0.0)) + 0.0001, u) if not seg.get("cut", false) else 1.0)
		"shot":
			# fast kameraåkning: från [[pos], [titta på]] till [[pos], [titta på]], mjukt i båda ändar
			var e := smoothstep(0.0, 1.0, u) if seg.get("ease", true) else u
			if seg.has("keys"):
				# drönarbana: mjuk kurva (Catmull-Rom) genom [[pos], [titta på]]-nycklar, jämn fart längs banan
				return _keys_pose(seg["keys"], e)
			var fa: Array = seg.get("from", [])
			var ta: Array = seg.get("to", fa)
			if fa.size() < 2:
				return prev
			var p0 := _v3(fa[0])
			var l0 := _v3(fa[1])
			return [p0.lerp(_v3(ta[0]), e), l0.lerp(_v3(ta[1]), e)]
		"card":
			# textkort (main ritar det): kameran står kvar, eller där kortet säger (bakom kortet hinner bilden laddas)
			if seg.has("pos") and seg.has("look_at"):
				return [_v3(seg["pos"]), _v3(seg["look_at"])]
			return prev
		"fly":
			# flyg längs en rutt på höjd över marken, blicken framåt och lite nedåt
			var fr: Object = ctx.route(seg["route"])
			if fr == null:
				return prev
			var span := inside_span(ctx, fr)
			var h := float(seg.get("height", 15.0))
			var ahead := float(seg.get("ahead", 30.0))
			var d: float = lerpf(span.x, span.y, lerpf(float(seg.get("from", 0.0)), float(seg.get("to", 1.0)), u))
			var p: Vector2 = fr.point_at(d)
			var q: Vector2 = fr.point_at(minf(d + ahead, span.y + ahead))
			var gh := _smooth_ground(ctx, p, 10.0)
			var fp := [Vector3(p.x, gh + h, p.y), Vector3(q.x, _smooth_ground(ctx, q, 10.0) + h * float(seg.get("look_drop", 0.4)), q.y)]
			return _blend(prev, fp, smoothstep(0.0, 0.3, u))
		"orbit":
			var s: float = ctx.size
			var center := Vector3(s * 0.5, ctx.height(s * 0.5, s * 0.5), s * 0.5)
			var rad := s * float(seg.get("radius_factor", 0.62))
			if seg.has("center"):
				center = _v3(seg["center"])
				rad = float(seg.get("radius_m", 18.0))
			elif seg.has("around"):
				# kretsa runt det en namngiven vy tittar på
				var av := _find_view(demo, seg["around"])
				var ap := view_pose(av, ctx, layout, actors, demo) if not av.is_empty() else []
				if ap.is_empty():
					return prev
				center = ap[1]
				rad = float(seg.get("radius_m", 18.0))
			var ang := deg_to_rad(float(seg.get("start_deg", 0.0))) + deg_to_rad(float(seg.get("sweep_deg", 160.0))) * u
			var op := [center + Vector3(sin(ang) * rad, float(seg.get("height", 42.0)), cos(ang) * rad), center]
			return _blend(prev, op, smoothstep(0.0, 0.3, u))
	return prev


## Läge längs en nyckelbana vid e (0..1): Catmull-Rom genom positionerna och blickpunkterna, parametriserad efter
## kordornas längd så att farten blir jämn.
static func _keys_pose(keys: Array, e: float) -> Array:
	var n := keys.size()
	if n == 0:
		return []
	if n == 1:
		return [_v3(keys[0][0]), _v3(keys[0][1])]
	var cum := [0.0]
	for i in range(1, n):
		var d := _v3(keys[i][0]).distance_to(_v3(keys[i - 1][0])) + 0.1 * _v3(keys[i][1]).distance_to(_v3(keys[i - 1][1]))
		cum.append(float(cum[i - 1]) + maxf(d, 0.01))
	var target := e * float(cum[n - 1])
	var i := 1
	while i < n - 1 and float(cum[i]) < target:
		i += 1
	var t := clampf((target - float(cum[i - 1])) / maxf(float(cum[i]) - float(cum[i - 1]), 1e-6), 0.0, 1.0)
	var out := []
	for k in 2:
		var p0 := _v3(keys[maxi(i - 2, 0)][k])
		var p1 := _v3(keys[i - 1][k])
		var p2 := _v3(keys[i][k])
		var p3 := _v3(keys[mini(i + 1, n - 1)][k])
		if i - 2 < 0:
			p0 = p1 - (p2 - p1)
		if i + 1 > n - 1:
			p3 = p2 + (p2 - p1)
		var t2 := t * t
		var t3 := t2 * t
		out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	return out


## Blicken under ett stopp (w = andel av stoppet inklusive in- och utbromsning).
## Punkten d meter längre fram på vägen (förbi slutet: rakt fram i sista sträckans riktning).
static func _ahead_point(pts: Array, lens: Array, total: float, at_d: float, d: float) -> Vector3:
	if at_d + d <= total:
		return _along(pts, lens, at_d + d)
	var lastd: Vector3 = ((pts[-1] as Vector3) - (pts[-2] as Vector3)).normalized()
	return (pts[-1] as Vector3) + lastd * (at_d + d - total)


## Ser ögat punkten b (ingen vägg emellan i ögonhöjd; möblernas lådor räknas inte)? Prov var 12:e cm.
static func _sees(st: Object, a: Vector3, b: Vector3) -> bool:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var n := int(ceilf(a2.distance_to(b2) / 0.12))
	for k in range(1, n):
		var p := a2.lerp(b2, float(k) / n)
		if st.push_out(p, a.y - 0.4, 0.02, 0.5, 0.08) != p:
			return false
	return true


static func _pause_look(pp: Array, kind: String, w: float, side: float) -> Array:
	var eye_p: Vector3 = pp[0]
	var d: Vector3 = (pp[1] as Vector3) - eye_p
	var k := 0.0
	var ang := 0.0
	var down := 0.0
	var dip := 0.0
	match kind:
		"listen":
			# stannar, vrider huvudet lite åt ena hållet och sänker blicken: lyssnar
			k = smoothstep(0.12, 0.4, w) * (1.0 - smoothstep(0.72, 0.95, w))
			ang = side * 0.42 * k
			down = 0.22 * k
		"glance":
			# en snabb, rädd blick bakåt över axeln och tillbaka
			k = smoothstep(0.22, 0.33, w) * (1.0 - smoothstep(0.6, 0.78, w))
			ang = side * 2.3 * k
			dip = 0.03 * k
		"turn":
			# vänder sig om helt, lyser bakåt, vänder tillbaka
			k = smoothstep(0.16, 0.3, w) * (1.0 - smoothstep(0.68, 0.86, w))
			ang = side * PI * 0.96 * k
			dip = 0.04 * k
	var nd := d.rotated(Vector3.UP, ang)
	nd.y -= down * d.length()
	var e2 := eye_p - Vector3(0, dip, 0)
	return [e2, e2 + nd]


static func _along(pts: Array, lens: Array, d: float) -> Vector3:
	var acc := 0.0
	for i in lens.size():
		var l: float = lens[i]
		if d <= acc + l or i == lens.size() - 1:
			return (pts[i] as Vector3).lerp(pts[i + 1], clampf((d - acc) / maxf(l, 0.001), 0.0, 1.0))
		acc += l
	return pts[-1]


static func _smooth_ground(ctx: Object, p: Vector2, r: float) -> float:
	var h: float = ctx.height(p.x, p.y)
	for k in 6:
		var a := TAU * k / 6.0
		h = maxf(h, ctx.height(p.x + cos(a) * r, p.y + sin(a) * r))
	return h


static func _v3(a: Variant) -> Vector3:
	var l: Array = a
	return Vector3(float(l[0]), float(l[1]), float(l[2]))


## Andel av sträckan efter andel av tiden: farten ökar jämnt under ease[0], håller, och minskar jämnt under ease[1].
static func ease_trapezoid(u: float, a: float, b: float) -> float:
	a = clampf(a, 0.0, 0.49)
	b = clampf(b, 0.0, 0.49)
	var v := 1.0 / (1.0 - (a + b) * 0.5)
	if u < a:
		return v * u * u / (2.0 * a)
	if u > 1.0 - b:
		return 1.0 - v * (1.0 - u) * (1.0 - u) / (2.0 * b)
	return v * (a * 0.5 + (u - a))


## Var drive-segmentets entitet är vid andelen u: [position, vridning (front = +z), fart m/s, avstånd längs rutten].
## from_m/to_m i meter längs rutten (negativt = från slutet), ease = [gas, broms] som andelar av tiden, side_m åt höger.
static func drive_pose(seg: Dictionary, u: float, ctx: Object) -> Array:
	var r: Object = ctx.route(String(seg.get("route", "")))
	if r == null:
		return []
	var L: float = r.length
	var d0 := float(seg.get("from_m", 0.0))
	var d1 := float(seg.get("to_m", L))
	if d0 < 0.0:
		d0 += L
	if d1 < 0.0:
		d1 += L
	var ez: Array = seg.get("ease", [0.1, 0.1])
	var f := ease_trapezoid(clampf(u, 0.0, 1.0), float(ez[0]), float(ez[1]))
	var d := lerpf(d0, d1, f)
	# hörnen avrundas: medel av tre punkter; riktningen ur en längre bit av vägen
	var c: Vector2 = (r.point_at(d - 2.0) + r.point_at(d) * 2.0 + r.point_at(d + 2.0)) * 0.25
	var t: Vector2 = r.point_at(minf(d + 4.0, L)) - r.point_at(maxf(d - 4.0, 0.0))
	if t.length() < 0.01:
		t = r.tangent_at(d)
	t = t.normalized()
	c += Vector2(-t.y, t.x) * float(seg.get("side_m", 0.0))
	var dur := maxf(0.1, float(seg.get("s", 1.0)))
	var spd := absf(d1 - d0) / dur * (ease_trapezoid(minf(u + 0.01, 1.0), float(ez[0]), float(ez[1])) - ease_trapezoid(maxf(u - 0.01, 0.0), float(ez[0]), float(ez[1]))) / 0.02
	return [Vector3(c.x, ctx.height(c.x, c.y) + float(seg.get("lift_m", 0.0)), c.y), atan2(t.x, t.y), spd, d]


## Kameran kring bilen. top: rakt ovanifrån (lite bakom, så att man ser åt vilket håll den kör), height kan vara [från, till];
## chase: bakom och över; side: från sidan; orbit: en båge runt bilen (sweep_deg). Riktningen jämnas ut över en längre bit.
static func drive_cam(seg: Dictionary, u: float, dp: Array, ctx: Object) -> Array:
	var car: Vector3 = dp[0]
	var r: Object = ctx.route(String(seg.get("route", "")))
	var d: float = dp[3]
	var sm := float(seg.get("cam_smooth_m", 25.0))
	var t2: Vector2 = r.point_at(minf(d + sm, r.length)) - r.point_at(maxf(d - sm, 0.0))
	var fw := Vector3(t2.x, 0, t2.y).normalized() if t2.length() > 0.01 else Vector3(sin(float(dp[1])), 0, cos(float(dp[1])))
	var hv: Variant = seg.get("height", 40.0)
	var h := lerpf(float(hv[0]), float(hv[1]), smoothstep(0.0, 1.0, u)) if hv is Array else float(hv)
	var lead := float(seg.get("lead_m", 6.0))
	var right := fw.cross(Vector3.UP)
	match String(seg.get("cam", "top")):
		"chase":
			var back := float(seg.get("behind_m", 10.0))
			return [car - fw * back + Vector3(0, h, 0), car + fw * lead + Vector3(0, 0.8, 0)]
		"side":
			var off := float(seg.get("off_m", 8.0))
			return [car + right * off + Vector3(0, h, 0) - fw * 1.5, car + fw * lead * 0.3 + Vector3(0, 0.7, 0)]
		"orbit":
			var ang := deg_to_rad(float(seg.get("start_deg", 0.0)) + float(seg.get("sweep_deg", 120.0)) * u)
			var rad := float(seg.get("radius_m", 12.0))
			var o := (fw * cos(ang) + right * sin(ang)) * rad
			return [car + o + Vector3(0, h, 0), car + Vector3(0, 0.8, 0)]
	# top: lite bakom bilen (tilt) så att vägen framåt syns
	var tilt := float(seg.get("tilt", 0.18))
	return [car - fw * h * tilt + Vector3(0, h, 0), car + fw * lead]


## Filmens läge vid tiden t: segmentets nummer, om det är ett klipp, textkort och textremsa, om kameran ska sitta
## fast (drive) och var turens entiteter är (movers: [[entitet, position, vridning, fart]], kvar där de slutade).
static func tour_info(tour: Dictionary, t: float, ctx: Object) -> Dictionary:
	var info := {"seg": -1, "cut": false, "card": {}, "caption": "", "rigid": false, "steep": false, "movers": {}, "local": 0.0}
	var acc := 0.0
	var si := -1
	for seg in tour.get("segments", []):
		si += 1
		var dur := seg_duration(seg, ctx)
		var hold := float(seg.get("hold", 0.0))
		var local := t - acc
		var inside := local < dur + hold
		if seg.get("do", "") == "drive" and seg.has("entity"):
			var dp := drive_pose(seg, clampf(local / maxf(dur, 0.01), 0.0, 1.0) if inside else 1.0, ctx)
			if not dp.is_empty():
				info["movers"][String(seg["entity"])] = [dp[0], dp[1], dp[2] if inside and local < dur else 0.0]
		if inside:
			info["seg"] = si
			info["local"] = local
			info["cut"] = bool(seg.get("cut", false))
			info["rigid"] = seg.get("do", "") in ["drive", "shot", "card"]
			info["steep"] = seg.get("do", "") in ["drive", "shot", "card"]
			if seg.get("do", "") == "card":
				var fd := float(seg.get("fade_s", 0.5))
				var a_out := clampf((dur + hold - local) / maxf(fd, 0.01), 0.0, 1.0)
				var a := minf(clampf(local / maxf(fd, 0.01), 0.0, 1.0), a_out)
				# fade_in false: bakgrunden är svart från början (filmens första bild, efter laddningsskärmen), texten tonar in
				var bga := a_out if seg.get("fade_in", true) == false else a
				info["card"] = {"text": String(seg.get("text", "")), "sub": String(seg.get("sub", "")), "a": a, "bg": bga, "size": int(seg.get("size", 52))}
			for cp in seg.get("captions", []):
				var at := float(cp.get("at", 0.0))
				if local >= at and local < at + float(cp.get("s", 3.0)):
					info["caption"] = String(cp.get("text", ""))
			break
		acc += dur + hold
	return info


static func _blend(a: Array, b: Array, u: float) -> Array:
	if a.is_empty():
		return b
	return [(a[0] as Vector3).lerp(b[0], u), (a[1] as Vector3).lerp(b[1], u)]


static func _find_view(demo: Dictionary, name: String) -> Dictionary:
	for v in demo.get("views", []):
		if v["name"] == name:
			return v
	return {}
