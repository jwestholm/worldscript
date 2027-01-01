extends RefCounted
## interior.furnish: regler per rumstyp -> föremål i rummen. Läser byggnaden ur ctx.structure.

const Rng = preload("res://engine/core/rng.gd")
const Structure = preload("res://engine/world/structure.gd")
const Layout = preload("res://engine/core/layout.gd")
const Catalog = preload("res://engine/core/catalog.gd")


func run(ctx: Object, p: Dictionary, rng: Rng, lid: String) -> Array:
	var spec: Dictionary = ctx.structure.buildings.get(p["building"], {})
	if spec.is_empty():
		return []
	var cat: Object = Catalog.shared()
	var out: Array = []
	var wall_t := 0.25
	for ri in spec["rooms"].size():
		var room: Dictionary = spec["rooms"][ri]
		var rules: Array = (p["by_type"] as Dictionary).get(room["type"], []).duplicate()
		var byr: Dictionary = p.get("by_room", {})
		var rkey := String(room["id"]).get_file()
		if byr.has(rkey):
			rules = (byr[rkey] as Array).duplicate()
		rules.append_array(p["everywhere"])
		var rect: Rect2 = room["rect"]
		var doors: Array = []
		for d in spec["doors"]:
			if d["floor"] == room["floor"] and rect.grow(0.4).has_point(d["at"]):
				doors.append(d["at"])
		var wins: Array = []
		for w in spec["windows"]:
			if String(spec["lid"]) + "/" + String(w["room"]) == room["id"]:
				wins.append(w)
		# väggtjocklek per sida (ytterväggar är tjockare än innerväggar): [min y, max y, min x, max x]
		var side_t := [wall_t, wall_t, wall_t, wall_t]
		for pc in spec["pieces"]:
			if pc["kind"] != "wall" or absf(float(pc.get("fy", room["y"])) - float(room["y"])) > 0.5:
				continue
			var pa: Vector2 = pc["a"]
			var pb: Vector2 = pc["b"]
			var tt := float(pc["t"])
			if pc["horizontal"]:
				if minf(pa.x, pb.x) < rect.end.x - 0.3 and maxf(pa.x, pb.x) > rect.position.x + 0.3:
					if absf(pa.y - rect.position.y) < 0.05:
						side_t[0] = maxf(side_t[0], tt)
					elif absf(pa.y - rect.end.y) < 0.05:
						side_t[1] = maxf(side_t[1], tt)
			else:
				if minf(pa.y, pb.y) < rect.end.y - 0.3 and maxf(pa.y, pb.y) > rect.position.y + 0.3:
					if absf(pa.x - rect.position.x) < 0.05:
						side_t[2] = maxf(side_t[2], tt)
					elif absf(pa.x - rect.end.x) < 0.05:
						side_t[3] = maxf(side_t[3], tt)
		_side_t = side_t
		var stairs: Array = []
		for s in spec["stairs"]:
			stairs.append((s["rect"] as Rect2).grow(0.6))
		var placed: Array = [] # [pos, radius]
		var boxes: Array = [] # Rect2 för golvföremål (för fri passage)
		var passage := float(p.get("min_passage_m", 0.9))
		# fria stråk: från varje dörr in mot mitten och en yta mitt i rummet (för den som går in, och för turer)
		var lanes: Array = []
		var keep := float(p.get("keep_clear_m", 0.0))
		if keep > 0.0:
			for dp2 in doors:
				lanes.append([dp2, rect.get_center()])
		for k in rules.size():
			var rule: Dictionary = rules[k]
			var km: Dictionary = cat.get_entry(cat.resolve(rule["kind"], "kind"))
			if km.is_empty():
				continue
			var fp: Array = km.get("footprint_m", [0.6, 0.6])
			var hw := float(fp[0]) * 0.5
			var hd := float(fp[1]) * 0.5
			var cnt: Array = rule.get("count", [1, 1])
			var n := int(cnt[0]) + int(rng.f(1, ri, k) * (int(cnt[1]) - int(cnt[0]) + 1))
			# each_window: ett föremål vid varje fönster (gardiner, element), med fönstrets mått i data
			var sill: bool = rule.get("place") == "window_sill"
			var each_win: bool = sill or rule.get("place") == "each_window"
			if each_win:
				n = wins.size()
			for i in n:
				if rng.f(2 * 1009 + i, ri, k) > float(rule.get("chance", 1.0)):
					continue
				var pos := Vector2.ZERO
				var rad := 0.0
				var pose: Array = []
				var pl: String = rule.get("place", "floor")
				var ok := false
				var win_data := {}
				for attempt in (1 if rule.has("at") or each_win else 8):
					var ci := i + attempt * 131
					if each_win:
						var ew: Dictionary = wins[i]
						var ewc: Vector2 = ew["c"]
						var inw := Vector2(0, -float(ew["out"])) if ew["horizontal"] else Vector2(-float(ew["out"]), 0)
						pose = [ewc + inw * (float(ew["t"]) * 0.5 + hd + 0.04), atan2(inw.x, inw.y)]
						win_data = {"win_w": float(ew["w"]), "win_y0": float(ew["y0"]) - float(room["y"]), "win_y1": float(ew["y1"]) - float(room["y"])}
						if sill:
							# Fönsterbänkens överkant ligger 5 mm ovanför öppningens underkant.
							var along := Vector2(-inw.y, inw.x)
							var offset := clampf(float(rule.get("sill_offset_m", 0.0)), -0.5 * float(ew["w"]) + 0.15, 0.5 * float(ew["w"]) - 0.15)
							pose[0] = ewc + inw * (float(ew["t"]) * 0.5 - 0.035) + along * offset
							win_data["y_off"] = float(win_data["win_y0"]) + 0.005
					else:
						pose = _pose(pl, rect, hw, hd, wall_t, wins, rng, ri, k, ci, rule.get("along_wall", false))
					if rule.has("at"):
						# fast plats i rummet: at = [u, v] (andel av rummet), rot_deg = vridning
						var uv: Array = rule["at"][mini(i, (rule["at"] as Array).size() - 1)] if (rule["at"] as Array)[0] is Array else rule["at"]
						var rd: Variant = rule.get("rot_deg", 0.0)
						var rdeg: float = float(rd[mini(i, (rd as Array).size() - 1)]) if rd is Array else float(rd)
						# vridet rum (huset vänt med building.plan turn_deg): platsen och vridningen följer med
						var rt := int(room.get("turn", 0))
						var tuv := Layout.turn_uv(float(uv[0]), float(uv[1]), rt)
						pose = [rect.position + rect.size * tuv, deg_to_rad(rdeg - 90.0 * float(rt))]
					if pose.is_empty():
						continue
					pos = pose[0]
					if not pl.begins_with("ceiling") and pl != "window" and not each_win:
						# inget genom väggar: den vridna lådan hålls innanför väggarnas insida (även fasta platser)
						pos = _inside(rect, pos, float(pose[1]), hw, hd, side_t)
					ok = rect.grow(-0.05).has_point(pos)
					var fixed_at: bool = rule.has("at")
					for dp in doors:
						# over_door: sitter över dörren med flit (nödutgångsskylt), står inte i vägen
						if pos.distance_to(dp) < maxf(hw, hd) + 0.75 and not String(rule.get("place", "floor")).begins_with("ceiling") and not (rule.get("over_door", false) and pl == "wall"):
							ok = false
					for sr in stairs:
						if (sr as Rect2).has_point(pos) and room["type"] == "stair":
							ok = false
					rad = maxf(hw, hd) * 0.8
					# avoid_windows: inte framför ett fönster (handfat med spegel, skåp, tavlor)
					if rule.get("avoid_windows", false) and pl == "wall":
						for wn in wins:
							if pos.distance_to(wn["c"]) < float(wn["w"]) * 0.5 + maxf(hw, hd) + 0.3:
								ok = false
					if fixed_at or each_win:
						ok = true
					elif keep > 0.0 and pl != "center" and not pl.begins_with("ceiling") and not rule.get("in_lane", false):
						# avstånd till föremålets kant (ungefär: mitten minus halva smala sidan)
						var edge := minf(hw, hd)
						if pos.distance_to(rect.get_center()) - edge < keep:
							ok = false
						for ln in lanes:
							var cq := Geometry2D.get_closest_point_to_segment(pos, ln[0], ln[1])
							if pos.distance_to(cq) - edge < keep * 0.8:
								ok = false
					if pl.begins_with("ceiling"):
						rad = -100.0 # krockar inte med golvföremål
						# inget tak att hänga i: översta våningen under ett hål i taket (brandskadan)
						if room["floor"] == spec["order"][-1] and not room.has("slope"):
							var org: Vector2 = spec["origin"]
							for hr in (spec["roof"] as Dictionary).get("holes", []):
								if Rect2(float(hr[0]) + org.x, float(hr[1]) + org.y, float(hr[2]) - float(hr[0]), float(hr[3]) - float(hr[1])).grow(0.3).has_point(pos):
									ok = false
					for q in placed:
						if pos.distance_to(q[0]) < rad + float(q[1]) and not fixed_at and not each_win:
							ok = false
					if ok and not fixed_at and not each_win and not pl.begins_with("ceiling") and passage > 0.0 and km.get("solid", false):
						ok = _passage_ok(rect, _box(pos, float(pose[1]), hw, hd), boxes, passage + wall_t)
					if ok:
						break
				if not ok:
					continue
				placed.append([pos, rad])
				if not pl.begins_with("ceiling") and km.get("solid", false):
					boxes.append(_box(pos, float(pose[1]), hw, hd))
				var data: Dictionary = (rule.get("data", {}) as Dictionary).duplicate(true)
				if rule.has("at") and not each_win and not pl.begins_with("ceiling") and not rule.get("by_window", false):
					_warn_window(rule, km, data, pos, wins, float(room["y"]), String(room["id"]))
				data["room"] = room["id"]
				data.merge(win_data)
				# vary: {nyckel: [min, max] | [val, val, ...] | {val: vikt}}: varje föremål får sitt eget värde
				var vary: Dictionary = rule.get("vary", {})
				var vk := 0
				for key in vary:
					vk += 1
					var vv: Variant = vary[key]
					var fr := rng.f(3 * 1013 + vk * 31 + i, ri, k)
					if vv is Dictionary:
						var tot := 0.0
						for opt in vv:
							tot += float(vv[opt])
						var acc := 0.0
						for opt in vv:
							acc += float(vv[opt]) / maxf(tot, 0.0001)
							if fr <= acc:
								data[key] = opt
								break
					elif vv is Array and (vv as Array).size() == 2 and typeof(vv[0]) in [TYPE_FLOAT, TYPE_INT] and typeof(vv[1]) in [TYPE_FLOAT, TYPE_INT]:
						data[key] = snappedf(lerpf(float(vv[0]), float(vv[1]), fr), 0.01)
					elif vv is Array and not (vv as Array).is_empty():
						data[key] = vv[mini(int(fr * (vv as Array).size()), (vv as Array).size() - 1)]
				if pl.begins_with("ceiling"):
					# undertak (plattor 0,5 m under bjälklaget): det som hänger i taket hänger i plattorna
					data["ceiling_h"] = float(room["h"]) - (0.5 if String(room.get("ceiling", "flat")) == "dropped" else 0.0)
					if room.has("slope"):
						data["ceiling_h"] = Structure.slope_height(room["slope"], pos) - float(room["y"])
				var variants := int(rule.get("variants", km.get("variants", 1)))
				var var_i := int(rule["variant"]) if rule.has("variant") else int(rng.f(3 * 1009 + i, ri, k) * variants)
				var rot: float = pose[1]
				var y: float = float(room["y"]) + float(data.get("y_off", 0.0)) # y_off: på ett bord, en hylla
				out.append(Layout.entity("%s_%d_%d" % [String(room["id"]).get_file(), k, i], rule["kind"], var_i, pos.x, y, pos.y, rot, 1.0, data))
				if km.get("solid", false):
					# ägare = entitetens id, så att kollisionen kan följa med om föremålet flyttas
					_collide(ctx, pos, rot, hw, hd, y, float(km.get("height_m", 0.8)), lid + "/" + String(out[-1]["id"]).get_file())
	return out


## Flyttar in en vriden låda (halva bredden hw längs lokal x, halva djupet hd längs lokal z) så att den
## ryms innanför väggarnas insida. side_t = väggtjocklek per sida [min y, max y, min x, max x].
static func _inside(r: Rect2, pos: Vector2, rot: float, hw: float, hd: float, side_t: Array) -> Vector2:
	var c := absf(cos(rot))
	var s := absf(sin(rot))
	var ex := c * hw + s * hd + 0.02
	var ez := s * hw + c * hd + 0.02
	var x0 := r.position.x + float(side_t[2]) * 0.5 + ex
	var x1 := r.end.x - float(side_t[3]) * 0.5 - ex
	var z0 := r.position.y + float(side_t[0]) * 0.5 + ez
	var z1 := r.end.y - float(side_t[1]) * 0.5 - ez
	var out := pos
	out.x = clampf(pos.x, x0, x1) if x0 <= x1 else (x0 + x1) * 0.5
	out.y = clampf(pos.y, z0, z1) if z0 <= z1 else (z0 + z1) * 0.5
	return out


static func _box(pos: Vector2, rot: float, hw: float, hd: float) -> Rect2:
	var sw := absf(sin(rot)) > 0.7
	var ex := Vector2(hd, hw) if sw else Vector2(hw, hd)
	return Rect2(pos - ex, ex * 2.0)


## Finns det kvar en fri gång (bredd w, inklusive väggarnas halva tjocklek) tvärs rummets smala led där
## föremålet står? Föremål som står inom 0,6 m längs rummet räknas in.
static func _passage_ok(room: Rect2, c: Rect2, boxes: Array, w: float) -> bool:
	var long_x := room.size.x >= room.size.y
	var iv: Array = []
	var near := c.grow(0.6)
	for b in boxes + [c]:
		var bb: Rect2 = b
		var hit := (bb.position.x < near.end.x and bb.end.x > near.position.x) if long_x else (bb.position.y < near.end.y and bb.end.y > near.position.y)
		if hit:
			iv.append([bb.position.y, bb.end.y] if long_x else [bb.position.x, bb.end.x])
	iv.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var cur: float = room.position.y if long_x else room.position.x
	var end: float = room.end.y if long_x else room.end.x
	var best := 0.0
	for it in iv:
		best = maxf(best, float(it[0]) - cur)
		cur = maxf(cur, float(it[1]))
	best = maxf(best, end - cur)
	return best >= w


## -> [Vector2, rot] eller []
func _pose(place: String, r: Rect2, hw: float, hd: float, wall_t: float, wins: Array, rng: Rng, a: int, b: int, c: int, along_wall := false) -> Array:
	var inset := wall_t * 0.5 + 0.03
	if along_wall and place == "wall":
		# långsidan mot väggen: byt bredd och djup, vrid 90°
		var pw := _pose("wall", r, hd, hw, wall_t, wins, rng, a, b, c)
		if pw.is_empty():
			return pw
		return [pw[0], float(pw[1]) + PI * 0.5 * (1.0 if rng.f(21 * 1009 + c, a, b) < 0.5 else -1.0)]
	match place:
		"window":
			if wins.is_empty():
				return []
			var w: Dictionary = wins[int(rng.f(10 * 1009 + c, a, b) * wins.size())]
			var wc: Vector2 = w["c"]
			var inward := Vector2(0, -float(w["out"])) if w["horizontal"] else Vector2(-float(w["out"]), 0)
			var pos := wc + inward * (float(w["t"]) * 0.5 + hd + 0.04)
			return [pos, atan2(inward.x, inward.y)]
		"wall", "corner":
			var side := int(rng.f(11 * 1009 + c, a, b) * 4.0)
			var t := rng.f(12 * 1009 + c, a, b)
			if place == "corner":
				t = 0.0 if t < 0.5 else 1.0
			var pos2: Vector2
			var face: Vector2
			inset = float(_side_t[side]) * 0.5 + 0.03
			match side:
				0:
					pos2 = Vector2(lerpf(r.position.x + hw + inset, r.end.x - hw - inset, t), r.position.y + inset + hd)
					face = Vector2(0, 1)
				1:
					pos2 = Vector2(lerpf(r.position.x + hw + inset, r.end.x - hw - inset, t), r.end.y - inset - hd)
					face = Vector2(0, -1)
				2:
					pos2 = Vector2(r.position.x + inset + hd, lerpf(r.position.y + hw + inset, r.end.y - hw - inset, t))
					face = Vector2(1, 0)
				_:
					pos2 = Vector2(r.end.x - inset - hd, lerpf(r.position.y + hw + inset, r.end.y - hw - inset, t))
					face = Vector2(-1, 0)
			return [pos2, atan2(face.x, face.y)]
		"ceiling":
			# taklampor: jämnt längs rummets långa axel (c = vilken), lite slump i sidled
			var n := maxi(1, int(maxf(r.size.x, r.size.y) / 4.5))
			var t2 := (float(c % n) + 0.5) / n
			var ctr := r.get_center()
			if r.size.x >= r.size.y:
				return [Vector2(lerpf(r.position.x, r.end.x, t2), ctr.y + rng.range_f(20 * 1009 + c, -0.2, 0.2, a, b)), 0.0]
			return [Vector2(ctr.x + rng.range_f(20 * 1009 + c, -0.2, 0.2, a, b), lerpf(r.position.y, r.end.y, t2)), 0.0]
		"ceiling_scatter":
			# var som helst i taket (flagor, sladdar, fukt): inte i rad som lamporna
			# så långt från väggarna att det som hänger ner (flagornas remsor) inte går in i dem
			var ins := maxf(0.35, maxf(hw, hd) + 0.08) + 0.3 # + halva tjocka ytterväggen (rummet räknas till väggens mitt)
			if r.size.x < 2.0 * ins or r.size.y < 2.0 * ins:
				return [r.get_center(), rng.f(23 * 1009 + c, a, b) * TAU]
			return [Vector2(lerpf(r.position.x + ins, r.end.x - ins, rng.f(21 * 1009 + c, a, b)), lerpf(r.position.y + ins, r.end.y - ins, rng.f(22 * 1009 + c, a, b))), rng.f(23 * 1009 + c, a, b) * TAU]
		"ceiling_corner":
			# ett av rummets fyra takhörn, vänt så att föremålets +x och +z pekar in i rummet (spindelväv)
			var ci := c % 4
			# väggarnas egen tjocklek per sida (ytterväggarna är tjocka): [min y, max y, min x, max x]
			var cx := r.position.x + float(_side_t[2]) * 0.5 + 0.01 if ci == 0 or ci == 3 else r.end.x - float(_side_t[3]) * 0.5 - 0.01
			var cz := r.position.y + float(_side_t[0]) * 0.5 + 0.01 if ci < 2 else r.end.y - float(_side_t[1]) * 0.5 - 0.01
			var rots := [0.0, -PI * 0.5, PI, PI * 0.5]
			return [Vector2(cx, cz), float(rots[ci])]
		"center":
			return [r.get_center() + Vector2(rng.range_f(13 * 1009 + c, -0.4, 0.4, a, b), rng.range_f(14 * 1009 + c, -0.4, 0.4, a, b)), rng.f(15 * 1009 + c, a, b) * TAU]
	var m := maxf(hw, hd) + 0.2
	if r.size.x < 2.0 * m or r.size.y < 2.0 * m:
		return [r.get_center(), rng.f(16 * 1009 + c, a, b) * TAU]
	return [Vector2(rng.range_f(17 * 1009 + c, r.position.x + m, r.end.x - m, a, b), rng.range_f(18 * 1009 + c, r.position.y + m, r.end.y - m, a, b)), rng.f(19 * 1009 + c, a, b) * TAU]


var _side_t := [0.2, 0.2, 0.2, 0.2]


static func _collide(ctx: Object, pos: Vector2, rot: float, hw: float, hd: float, y: float, h: float, lid: String) -> void:
	var ax := Vector2(cos(rot), -sin(rot)) * hw
	var az := Vector2(sin(rot), cos(rot)) * hd
	var c := [pos - ax - az, pos + ax - az, pos + ax + az, pos - ax + az]
	for i in 4:
		ctx.structure.add_wall(c[i], c[(i + 1) % 4], y, y + h, 0.05, lid, true)


## Varning när ett föremål på fast plats hamnar framför ett fönster: tavlor och väggföremål (hang_y) eller
## möbler som är högre än fönsterbänken, nära väggen och inom fönstrets bredd. Flyttar inget: det är en hjälp
## för den som möblerar (köra headless och leta efter "framför fönster"). by_window: true i regeln = med flit vid fönstret.
func _warn_window(rule: Dictionary, km: Dictionary, data: Dictionary, pos: Vector2, wins: Array, room_y: float, rid: String) -> void:
	var top := float(data["hang_y"]) + 0.2 if data.has("hang_y") else float(km.get("height_m", 0.5))
	var r := maxf(float((km.get("footprint_m", [0.6, 0.6]) as Array)[0]), float((km.get("footprint_m", [0.6, 0.6]) as Array)[1])) * 0.5
	for wn in wins:
		var c: Vector2 = wn["c"]
		var hz: bool = wn.get("horizontal", true)
		var along := absf(pos.x - c.x) if hz else absf(pos.y - c.y)
		var across := absf(pos.y - c.y) if hz else absf(pos.x - c.x)
		if across < 0.7 and along < float(wn["w"]) * 0.5 + r * 0.6 and top > float(wn["y0"]) - room_y + 0.05:
			push_warning("framför fönster: %s (variant %s) i %s" % [rule["kind"], str(rule.get("variant", 0)), rid])
			return
