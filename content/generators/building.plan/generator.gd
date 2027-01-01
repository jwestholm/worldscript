extends RefCounted
## building.plan: planlösning -> väggar med öppningar, golv, trappor, ramper, källarhål, rum.
## Allt räknas i planens lokala koordinater (meter) och flyttas sedan till origin.

const Rng = preload("res://engine/core/rng.gd")
const RoofProfile = preload("res://content/kinds/_shared/roof_profile.gd")
const Structure = preload("res://engine/world/structure.gd")
const Layout = preload("res://engine/core/layout.gd")
const EPS := 0.02


class Flatten:
	var rect := Rect2()
	var h0 := 0.0
	var pad := 6.0

	func modify(_ctx: Object, x: float, z: float, h: float) -> float:
		var dx := maxf(maxf(rect.position.x - x, x - rect.end.x), 0.0)
		var dz := maxf(maxf(rect.position.y - z, z - rect.end.y), 0.0)
		var d := sqrt(dx * dx + dz * dz)
		if d > pad:
			return h
		return lerpf(h, h0, 1.0 - smoothstep(pad * 0.35, pad, d))


func run(ctx: Object, p0: Dictionary, rng: Rng, lid: String) -> Array:
	# turn_deg: hela planen vrids (90-graderssteg) kring planens mitt, så att huset kan vändas utan att
	# planen skrivs om; rummen får "turn" så att möbler och turpunkter (u, v i rummet) vrids med
	var turn := posmod(int(round(float(p0.get("turn_deg", 0.0)) / 90.0)), 4)
	var p: Dictionary = turned_plan(p0, turn) if turn != 0 else p0
	var o := Vector2(float(p["origin"][0]), float(p["origin"][1]))
	var floors := {}
	var order: Array = []
	for f in p["floors"]:
		floors[f["id"]] = {"id": f["id"], "y": float(f["y"]), "h": float(f["h"])}
		order.append(f["id"])
	order.sort_custom(func(a, b): return floors[a]["y"] < floors[b]["y"])
	# rum
	var rooms: Array = []
	for r in p["rooms"]:
		var a: Array = r["rect"]
		var rr := {"id": r["id"], "floor": r["floor"], "rect": Rect2(float(a[0]), float(a[1]), float(a[2]) - float(a[0]), float(a[3]) - float(a[1])),
			"type": r.get("type", "room"), "scheme": r.get("scheme", r.get("type", "room")), "ceiling": r.get("ceiling", "flat"),
			"windows": r.get("windows", "auto"), "decay": float(r.get("decay", 0.5)), "burnt": bool(r.get("burnt", false)),
			"name": r.get("name", r["id"]), "floor_mat": r.get("floor_mat", ""), "turn": turn,
			"window_count": int(r.get("window_count", 0)), "window_sides": r.get("window_sides", []), "wall_mat": String(r.get("wall_mat", ""))}
		# valfria rumsnycklar som skalet läser: lösa takplattor (egna föremål) och fönster utan galler
		for opt: String in ["loose_tiles", "bars", "open"]:
			if r.has(opt):
				rr[opt] = bool(r[opt])
		if rr["ceiling"] == "slope":
			rr["slope_knee_m"] = float(r.get("slope_knee_m", 1.2))
			rr["slope_run_m"] = float(r.get("slope_run_m", 1.5))
		rooms.append(rr)
	var outline := Rect2()
	for i in rooms.size():
		outline = rooms[i]["rect"] if i == 0 else outline.merge(rooms[i]["rect"])
	# Det största takblocket anger takfoten och nockens riktning. Andra
	# takblock kan ge plats för ett plant innertak under sitt eget takfall.
	var roof_blocks: Array = p["roof"].get("blocks", [])
	var roof_rect := outline
	var roof_ridge := "x"
	var main: Dictionary = {}
	var roof_area := 0.0
	for block: Dictionary in roof_blocks:
		var bounds := RoofProfile.rect(block["rect"])
		if bounds.get_area() > roof_area:
			main = block
			roof_rect = bounds
			roof_ridge = String(block.get("ridge", ""))
			roof_area = bounds.get_area()
	for room: Dictionary in rooms:
		if room["ceiling"] != "slope":
			continue
		var floor_data: Dictionary = floors[room["floor"]]
		var along_x := roof_ridge == "x"
		var inset := float(p["ext_t"]) * 0.5
		var lo := (roof_rect.position.y if along_x else roof_rect.position.x) + inset
		var hi := (roof_rect.end.y if along_x else roof_rect.end.x) - inset
		var floor_y: float = floor_data["y"]
		var nominal: float = floor_y + float(floor_data["h"])
		var capped := nominal
		var flats: Array[Rect2] = []
		if room["floor"] == order[-1] and not main.is_empty():
			var eaves := nominal + RoofProfile.EAVE_PAD
			var rect: Rect2 = room["rect"]
			capped = clampf(RoofProfile.lowest_over(main, eaves, rect) - RoofProfile.LINING_GAP, floor_y, nominal)
			for block: Dictionary in roof_blocks:
				if block == main:
					continue
				var cover := RoofProfile.cover_at(block, eaves, nominal + RoofProfile.LINING_GAP).intersection(rect)
				if cover.has_area():
					flats.append(cover)
		room["slope"] = {"ridge_x": along_x, "lo": lo, "hi": hi,
			"run": clampf(room["slope_run_m"], 0.05, maxf(0.05, (hi - lo) * 0.5)),
			"knee": clampf(floor_y + room["slope_knee_m"], floor_y, capped),
			"top": capped, "flat_y": nominal, "flat_areas": flats}
	# höjd: bottenvåningens golv = marken vid planens mitt + sockel
	var cw := o + outline.get_center()
	var terrain_y: float = ctx.height(cw.x, cw.y)
	var g: float = terrain_y + float(p["plinth_m"])
	var flat := Flatten.new()
	flat.rect = Rect2(outline.position + o, outline.size).grow(1.0)
	flat.h0 = terrain_y
	ctx.height_mods.append(flat)
	ctx.reserve({"owner": lid, "tags": ["building", "footprint"], "shape": "rect", "center": cw, "rot": 0.0,
		"hw": outline.size.x * 0.5, "hd": outline.size.y * 0.5, "inner": 1.5, "outer": 6.0, "block": {"objects": 2.5, "cover": 0.5, "trees": 4.0}})
	var st: Object = ctx.structure
	var stairs: Array = []
	for s in p["stairs"]:
		var flight := _ramp(s, floors, g) if s.get("type") == "ramp" else _stair(s, floors, g)
		if not flight.is_empty():
			stairs.append(flight)
	var doors: Array = []
	for d in p["doors"]:
		doors.append({"floor": d["floor"], "at": Vector2(float(d["at"][0]), float(d["at"][1])), "w": float(d.get("w", 0.9)),
			"type": d.get("type", "plain"), "state": d.get("state", "ajar"), "ext": false})
		if d.get("type") == "sliding":
			doors[-1]["state"] = d.get("state", "shut")
			doors[-1]["state_open"] = d.get("state_open", 0.0)
		if d.has("opens"):
			doors[-1]["opens"] = String(d["opens"])
		if d.has("locked"):
			# låst och igenspikad: stängd, ett titthål med sprejat glas, varning på korridorsidan
			doors[-1]["locked"] = d["locked"]
			doors[-1]["state"] = "closed"
			doors[-1]["state_fixed"] = true
		if d.get("keep_state", false) or d.get("state_fixed", false):
			doors[-1]["state_fixed"] = true # inget slumpat slitage på den här dörren
	for en in p["entrances"]:
		var ground_floor: String = en.get("floor", _floor_at(floors, order, 0.0))
		doors.append({"floor": ground_floor, "at": Vector2(float(en["at"][0]), float(en["at"][1])), "w": float(en.get("w", 1.6)),
			"type": en.get("type", "double"), "state": en.get("state", "open"), "ext": true, "side": en.get("side", "+z")})
		if en.get("type") == "sliding":
			doors[-1]["state"] = en.get("state", "shut")
			doors[-1]["state_open"] = en.get("state_open", 0.0)
		if en.has("porch"):
			doors[-1]["porch"] = en["porch"]
	# väggar per våning
	var pieces: Array = []
	var windows: Array = []
	for fid in order:
		var f: Dictionary = floors[fid]
		var fr: Array = rooms.filter(func(r): return r["floor"] == fid)
		var next_y: float = f["y"] + f["h"] + 0.3
		var oi: int = order.find(fid)
		if oi + 1 < order.size():
			next_y = floors[order[oi + 1]]["y"]
		_walls_for_floor(p, f, fr, doors.filter(func(d): return d["floor"] == fid), next_y, pieces, windows)
	# till världen
	var spec := {"origin": o, "g": g, "terrain_y": terrain_y, "floors": floors, "order": order, "rooms": [], "pieces": [], "windows": [],
		"stairs": [], "doors": [], "outline": Rect2(outline.position + o, outline.size), "roof": p["roof"], "style": p["style"], "lid": lid}
	for pc in pieces:
		var w: Dictionary = pc.duplicate()
		w["a"] = (pc["a"] as Vector2) + o
		w["b"] = (pc["b"] as Vector2) + o
		w["y0"] = float(pc["y0"]) + g
		w["y1"] = float(pc["y1"]) + g
		w["fy"] = float(pc["fy"]) + g
		w["cy"] = float(pc["cy"]) + g
		spec["pieces"].append(w)
		if pc["solid"]:
			st.add_wall(w["a"], w["b"], w["y0"], w["y1"], float(pc["t"]), lid, false, String(pc.get("mat", "")))
	for wn in windows:
		var w2: Dictionary = wn.duplicate()
		w2["c"] = (wn["c"] as Vector2) + o
		w2["y0"] = float(wn["y0"]) + g
		w2["y1"] = float(wn["y1"]) + g
		spec["windows"].append(w2)
	for r in rooms:
		var f2: Dictionary = floors[r["floor"]]
		var wr := Rect2((r["rect"] as Rect2).position + o, (r["rect"] as Rect2).size)
		var y: float = g + f2["y"]
		var rw: Dictionary = r.duplicate()
		rw["rect"] = wr
		rw["y"] = y
		rw["h"] = f2["h"]
		rw["id"] = lid + "/" + String(r["id"])
		spec["rooms"].append(rw)
		if r.has("slope"):
			var slope: Dictionary = r["slope"].duplicate()
			var offset := o.y if slope["ridge_x"] else o.x
			slope["lo"] += offset
			slope["hi"] += offset
			slope["knee"] += g
			slope["top"] += g
			slope["flat_y"] += g
			var world_flats: Array[Rect2] = []
			for local: Rect2 in slope["flat_areas"]:
				world_flats.append(Rect2(local.position + o, local.size))
			slope["flat_areas"] = world_flats
			rw["slope"] = slope
			st.slopes.append(rw)
		st.add_room(rw)
		# golv minus trapphål (trappor från lägre våningar som slutar här, och trappor härifrån och ner)
		var holes: Array = []
		for s in stairs:
			if s["to"] == r["floor"]:
				for hr0: Rect2 in s.get("holes", [s["rect"]]):
					holes.append(Rect2(hr0.position + o, hr0.size))
		# ett öppet rum (ljusschakt) har inget golv: man ser ned till våningen under
		if not bool(r.get("open", false)):
			for part in _subtract(wr, holes):
				st.add_walk(part, y, y, "", lid)
		ctx.add_anchor(rw["id"], {"pos": wr.get_center(), "radius": wr.size.length() * 0.5, "type": "room", "room_type": r["type"],
			"rect": [snappedf(wr.position.x, 0.01), snappedf(wr.position.y, 0.01), snappedf(wr.end.x, 0.01), snappedf(wr.end.y, 0.01)],
			"y": snappedf(y, 0.01), "h": f2["h"], "name": r["name"]})
	# dörrtrösklar (golv genom väggen)
	for d in doors:
		var f3: Dictionary = floors[d["floor"]]
		var at: Vector2 = (d["at"] as Vector2) + o
		var y3: float = g + f3["y"]
		var t3: float = float(p["ext_t"]) + 0.2
		var hz: bool = d.get("horizontal", true)
		var r3 := Rect2(at - Vector2(d["w"] * 0.5, t3 * 0.5), Vector2(d["w"], t3)) if hz else Rect2(at - Vector2(t3 * 0.5, d["w"] * 0.5), Vector2(t3, d["w"]))
		st.add_walk(r3, y3, y3, "", lid)
		if d["ext"]:
			_entrance_steps(st, d, at, y3, terrain_y, lid, spec)
		var dw: Dictionary = d.duplicate()
		dw["at"] = at
		dw["y"] = y3
		spec["doors"].append(dw)
	# trappor och ramper
	for s in stairs:
		var sw: Dictionary = s.duplicate(true)
		sw["rect"] = Rect2((s["rect"] as Rect2).position + o, (s["rect"] as Rect2).size)
		for ln in sw["lanes"]:
			ln["rect"] = Rect2((ln["rect"] as Rect2).position + o, (ln["rect"] as Rect2).size)
			st.add_walk(ln["rect"], ln["y0"], ln["y1"], ln["axis"], lid, PackedVector2Array(), ln.get("thickness", 0.0))
		sw["landing"] = Rect2((s["landing"] as Rect2).position + o, (s["landing"] as Rect2).size)
		if s.get("type") == "ramp":
			sw["edges"] = []
			for edge: Rect2 in s["edges"]:
				sw["edges"].append(Rect2(edge.position + o, edge.size))
			for wl in s["walls"]:
				st.add_wall((wl[0] as Vector2) + o, (wl[1] as Vector2) + o, wl[2], wl[3], wl[4], lid, false, "concrete")
			spec["stairs"].append(sw)
			continue
		if s.has("winders"):
			sw["winders"] = []
			for tread: Dictionary in s["winders"]:
				var poly := PackedVector2Array()
				var bounds := Rect2((tread["poly"] as PackedVector2Array)[0] + o, Vector2.ZERO)
				for local: Vector2 in tread["poly"]:
					poly.append(local + o)
					bounds = bounds.expand(local + o)
				st.add_walk(bounds.grow(0.001), tread["y"], tread["y"], "", lid, poly)
				sw["winders"].append({"poly": poly, "y": tread["y"], "base": tread["base"]})
			sw["turn_path"] = []
			for point: Vector3 in s["turn_path"]:
				sw["turn_path"].append(point + Vector3(o.x, 0, o.y))
			sw["holes"] = []
			for hole: Rect2 in s["holes"]:
				sw["holes"].append(Rect2(hole.position + o, hole.size))
		elif s.has("landings"):
			sw["landings"] = []
			for lg in s["landings"]:
				var lgr := Rect2((lg[0] as Rect2).position + o, (lg[0] as Rect2).size)
				sw["landings"].append([lgr, lg[1]])
				st.add_walk(lgr, lg[1], lg[1], "", lid)
		else:
			st.add_walk(sw["landing"], s["mid"], s["mid"], "", lid)
		for wl in s["walls"]:
			if wl.size() > 4 and String(wl[4]) == "rail":
				# lutande räcke: en tunn vägg från stegens höjd (kroppen ska inte kliva av trappan åt sidan)
				st.add_wall((wl[0] as Vector2) + o, (wl[1] as Vector2) + o, minf(float(wl[5]), float(wl[6])), maxf(wl[2], wl[3]), 0.06, lid)
			else:
				st.add_wall((wl[0] as Vector2) + o, (wl[1] as Vector2) + o, wl[2], wl[3], 0.12, lid)
		spec["stairs"].append(sw)
	# källare: hål i terrängen under allt som ligger under marken
	for r in spec["rooms"]:
		if float(r["y"]) < terrain_y - 0.3:
			st.add_hole((r["rect"] as Rect2).grow(float(p["ext_t"])))
	st.buildings[lid] = spec
	var sdata: Dictionary = (p.get("shell_data", {}) as Dictionary).duplicate(true)
	sdata["building"] = lid
	var out: Array = [Layout.entity("shell", p["shell_kind"], 0, cw.x, g, cw.y, 0.0, 1.0, sdata)]
	var wear: Dictionary = p["door_wear"]
	var palettes: Dictionary = p["door_paint"]
	for i in spec["doors"].size():
		var d4: Dictionary = spec["doors"][i]
		if d4["type"] == "none":
			continue
		var state: String = d4["state"]
		var hz4: bool = d4.get("horizontal", true)
		var ang := 0.0 if hz4 else PI * 0.5
		var did := "door%d" % i
		var at4: Vector2 = d4["at"]
		if d4["type"] == "sliding":
			var wall_t: float = d4.get("wall_t", p["ext_t"] if d4["ext"] else p["wall_t"])
			var opened := clampf(float(d4["state_open"]), 0.0, 1.0) if state == "dead" else float({"open": 1.0, "ajar": 0.5, "stuck_half": 0.5}.get(state, 0.0))
			var data := {"type": "sliding", "w": d4["w"], "wall_t": wall_t, "state": state, "state_open": opened}
			out.append(Layout.entity(did, p["door_kind"], 1, at4.x, d4["y"], at4.y, ang, 1.0, data))
			if state != "gone":
				var width: float = d4["w"]
				var y: float = d4["y"]
				st.add_sliding_door({"id": "%s/%s" % [lid, did], "at": at4,
					"axis": Vector2(cos(ang), -sin(ang)), "offset": Structure.sliding_leaf_z(wall_t),
					"w": width, "y0": y, "y1": y + (2.3 if width > 1.2 else 2.1),
					"open": opened, "fixed": state in ["dead", "stuck_half"]})
			continue
		# slitage: bortplockade, nedfallna och hängande dörrar (inte ytterdörrar eller låsta)
		if not d4["ext"] and state != "closed" and not d4.has("state_fixed"):
			var u := rng.f(5, i)
			var acc := 0.0
			for k in ["fallen", "hanging", "gone"]:
				acc += float(wear.get(k, 0.0))
				if u < acc:
					state = k
					break
		var swing: float = {"open": 92.0 + 8.0 * rng.f(1, i), "ajar": 25.0 + 50.0 * rng.f(1, i), "closed": 0.0, "shut": 0.0, "hanging": 55.0 + 30.0 * rng.f(1, i),
			"fallen": 0.0, "gone": 0.0}.get(state, 30.0)
		var side := 1.0 if rng.f(2, i) < 0.5 else -1.0
		# mellan korridor och rum öppnar dörren in i rummet: i en smal korridor tar bladet i väggen efter ett
		# halvt varv och står snett i vägen (turen och spelaren gick in i det). Inte låsta dörrar och ytterdörrar.
		if not d4["ext"] and not d4.has("locked"):
			var nz := Vector2(-sin(ang), -cos(ang))
			var at_s: Vector2 = d4["at"]
			var r_pos: Dictionary = st.room_at(at_s.x + nz.x * 0.8, at_s.y + nz.y * 0.8, float(d4["y"]) + 0.5)
			var r_neg: Dictionary = st.room_at(at_s.x - nz.x * 0.8, at_s.y - nz.y * 0.8, float(d4["y"]) + 0.5)
			# (trapphus räknas inte som rum: in mot trappan tar bladet i trappan och står i vägen för den som går upp)
			var t_pos := String(r_pos.get("type", ""))
			var t_neg := String(r_neg.get("type", ""))
			if t_pos == "corridor" and not t_neg in ["corridor", "stair", ""]:
				side = -1.0
			elif t_neg == "corridor" and not t_pos in ["corridor", "stair", ""]:
				side = 1.0
		# planen bestämmer själv vart bladet öppnar ("opens": "+x" | "-x" | "+z" | "-z"), t.ex. en dörr nära ett
		# hörn där bladet annars slår i väggen och inte kan öppnas alls
		if d4.has("opens"):
			var ov: Vector2 = {"+x": Vector2(1, 0), "-x": Vector2(-1, 0), "+z": Vector2(0, 1), "-z": Vector2(0, -1)}.get(String(d4["opens"]), Vector2.ZERO)
			if ov != Vector2.ZERO:
				side = 1.0 if ov.dot(Vector2(-sin(ang), -cos(ang))) > 0.0 else -1.0
		var pal: Array = palettes.get(d4["type"], palettes.get("plain", [[0.8, 0.8, 0.76]]))
		var paint: Array = pal[rng.pick(6, pal.size(), i)]
		var wall_t: float = float(p["ext_t"]) if d4["ext"] else float(p["wall_t"])
		var data := {"w": d4["w"], "type": d4["type"], "swing_deg": snappedf(swing * side, 0.1), "wall_t": wall_t, "state": state,
			"paint": paint, "wear": snappedf(rng.f(7, i) * float(p.get("door_wear_scale", 1.0)), 0.01), "style": String(p.get("door_style", ""))}
		if d4.has("locked"):
			var lk: Dictionary = d4["locked"]
			# sidan man står på: korridoren (annars +z)
			var lz := Vector2(sin(ang), cos(ang))
			var vs := 1.0
			var rpos: Dictionary = st.room_at(at4.x + lz.x * 0.8, at4.y + lz.y * 0.8, float(d4["y"]) + 0.5)
			var rneg: Dictionary = st.room_at(at4.x - lz.x * 0.8, at4.y - lz.y * 0.8, float(d4["y"]) + 0.5)
			if String(rneg.get("type", "")) == "corridor" and String(rpos.get("type", "")) != "corridor":
				vs = -1.0
			var inner: Dictionary = rneg if vs > 0.0 else rpos
			data["locked"] = true
			data["view_side"] = vs
			data["spray"] = float(lk.get("spray", 0.6))
			data["swing_deg"] = 0.0
			var nv := lz * vs
			var gp := at4 + nv * (wall_t * 0.5 + 0.03)
			if String(lk.get("text", "")) != "":
				out.append(Layout.entity(did + "_varning", String(lk.get("graffiti_kind", "graffiti")), 99, gp.x, float(d4["y"]) + float(lk.get("text_y", 1.05)), gp.y,
					atan2(nv.x, nv.y), 1.0, {"text": lk["text"], "style_id": lk.get("style", "graffiti_style.message"), "palette": int(lk.get("palette", 0)),
					"size": float(lk.get("size", 0.13)), "seed": i * 31 + 7, "slant": float(lk.get("slant", -0.06)), "opacity": 0.93}))
			if not spec.has("locked"):
				spec["locked"] = []
			# glaset sitter i bladet, som ligger mot den sida dörren öppnar åt
			var gl2 := at4 + Vector2(-sin(ang), -cos(ang)) * side * (wall_t * 0.5 - 0.03)
			# pos: strax framför glaset på korridorsidan (siktlinjen når dit utan att gå in i väggen)
			var fr2 := at4 + nv * (wall_t * 0.5 + 0.15)
			(spec["locked"] as Array).append({"id": "%s/%s" % [lid, did], "pos": Vector3(fr2.x, float(d4["y"]) + 1.5, fr2.y),
				"glass": Vector3(gl2.x, float(d4["y"]) + 1.5, gl2.y), "n": nv,
				"room": inner.get("id", ""), "inner": (inner["rect"] as Rect2) if not inner.is_empty() else Rect2(at4 - nv * 2.0 - Vector2(1, 1), Vector2(2, 2)), "y": float(d4["y"])})
		out.append(Layout.entity(did, p["door_kind"], 0, (d4["at"] as Vector2).x, d4["y"], (d4["at"] as Vector2).y, ang, 1.0, data))
		# dörrens lokala x-axel i världen (kinden ritar längs den) och lokala -z (dit positiv sväng öppnar)
		var along := Vector2(cos(ang), -sin(ang))
		var half := along * float(d4["w"]) * 0.5
		if state == "closed":
			st.add_wall(at4 - half, at4 + half, d4["y"], d4["y"] + 2.1, 0.1, lid)
		elif state in ["open", "ajar", "hanging", "shut"]:
			# rörliga dörrblad (hängande: fast i sitt läge). Sidan bladet öppnar mot: n
			var n := Vector2(-sin(ang), -cos(ang)) * side
			var leaves := 2 if d4["type"] == "double" else 1
			var lw: float = float(d4["w"]) / leaves
			for li in leaves:
				var hinge := at4 - half if li == 0 else at4 + half
				var u := along if li == 0 else -along
				hinge += n * (wall_t * 0.5 - 0.03)
				st.add_door({"id": "%s/%s:%d" % [lid, did, li], "hinge": hinge, "u": u, "n": n, "w": lw, "y0": d4["y"], "y1": float(d4["y"]) + 2.1,
					"theta": deg_to_rad(swing), "max": deg_to_rad(100.0 if state != "hanging" else swing), "min": 0.0 if state != "hanging" else deg_to_rad(swing),
					"vel": 0.0, "fixed": state == "hanging", "rot_sign": side * (1.0 if li == 0 else -1.0), "type": d4["type"], "lw": lw})
	return out


static func _floor_at(floors: Dictionary, order: Array, y: float) -> String:
	for fid in order:
		if absf(float(floors[fid]["y"]) - y) < 0.01:
			return fid
	return order[0]


## Linjer för en våning: rumskanter slås ihop, varje bit får rummen på båda sidor och öppningar.
func _walls_for_floor(p: Dictionary, f: Dictionary, rooms: Array, doors: Array, next_y: float, pieces: Array, windows: Array) -> void:
	var lines := {} # "h:z" eller "v:x" -> [[s0, s1], ...]
	for r in rooms:
		var rc: Rect2 = r["rect"]
		_add_iv(lines, "h", rc.position.y, rc.position.x, rc.end.x)
		_add_iv(lines, "h", rc.end.y, rc.position.x, rc.end.x)
		_add_iv(lines, "v", rc.position.x, rc.position.y, rc.end.y)
		_add_iv(lines, "v", rc.end.x, rc.position.y, rc.end.y)
	var keys := lines.keys()
	keys.sort()
	var y0: float = f["y"]
	var y_ceil: float = f["y"] + f["h"]
	for key in keys:
		var hz: bool = key.begins_with("h")
		var c := float(key.substr(2))
		var ivs: Array = _union(lines[key])
		for iv in ivs:
			# brytpunkter: rumshörn på linjen
			var cuts: Array = [iv[0], iv[1]]
			for r in rooms:
				var rc2: Rect2 = r["rect"]
				for v in ([rc2.position.x, rc2.end.x] if hz else [rc2.position.y, rc2.end.y]):
					if v > iv[0] + EPS and v < iv[1] - EPS:
						cuts.append(v)
			cuts.sort()
			for k in cuts.size() - 1:
				var s0: float = cuts[k]
				var s1: float = cuts[k + 1]
				if s1 - s0 < EPS:
					continue
				var mid := (s0 + s1) * 0.5
				var off := 0.05 + float(p["ext_t"]) * 0.5
				var pa := Vector2(mid, c - off) if hz else Vector2(c - off, mid)
				var pb := Vector2(mid, c + off) if hz else Vector2(c + off, mid)
				var ra := _room_at(rooms, pa)
				var rb := _room_at(rooms, pb)
				if ra.is_empty() and rb.is_empty():
					continue
				if not ra.is_empty() and not rb.is_empty() and ra["id"] == rb["id"]:
					continue
				var ext := ra.is_empty() or rb.is_empty()
				var t: float = float(p["ext_t"]) if ext else float(p["wall_t"])
				var top: float = next_y if ext else y_ceil
				# mot ett öppet rum (ljusschaktet) står ett bröstvärn i stället för en vägg
				var railing := not ext and (bool(ra.get("open", false)) != bool(rb.get("open", false)))
				if railing:
					_emit(pieces, hz, c, s0, s1, y0, y0 + 1.05, 0.14, ra, rb, [], k == 0, k == cuts.size() - 2, float(p["ext_t"]), y0, String(p.get("wall_mat", {}).get("interior", "")))
					continue
				var base: float = y0
				if ext and y0 > -0.05 and y0 < 0.05:
					base = -float(p["plinth_m"]) - 0.4
				var ops: Array = []
				for d in doors:
					var dat: Vector2 = d["at"]
					var on := absf((dat.y if hz else dat.x) - c) < 0.35
					var along: float = dat.x if hz else dat.y
					if on and along > s0 - 0.01 and along < s1 + 0.01:
						d["horizontal"] = hz
						d["at"] = Vector2(dat.x, c) if hz else Vector2(c, dat.y)
						if d["type"] == "sliding":
							d["wall_t"] = t
						ops.append({"s0": along - d["w"] * 0.5, "s1": along + d["w"] * 0.5, "y0": y0, "y1": y0 + (2.3 if d["w"] > 1.2 else 2.1), "kind": "door"})
				if ext:
					var room: Dictionary = rb if ra.is_empty() else ra
					var outward := -1.0 if ra.is_empty() else 1.0
					# window_sides: bara de här ytterväggarna får fönster (n = lägsta z, s = högsta z, w = lägsta x, e = högsta x)
					var sides: Array = room.get("window_sides", [])
					var wrc: Rect2 = room["rect"]
					var side := ("n" if absf(c - wrc.position.y) < 0.01 else "s") if hz else ("w" if absf(c - wrc.position.x) < 0.01 else "e")
					var wins: Array = [] if not sides.is_empty() and not sides.has(side) else _windows(p, f, room, s0, s1, ops, hz, c)
					for wn in wins:
						ops.append(wn)
						windows.append({"c": Vector2((wn["s0"] + wn["s1"]) * 0.5, c) if hz else Vector2(c, (wn["s0"] + wn["s1"]) * 0.5),
							"w": wn["s1"] - wn["s0"], "y0": wn["y0"], "y1": wn["y1"], "horizontal": hz, "out": outward,
							"room": room["id"], "floor": f["id"], "type": wn["wtype"], "t": t})
				ops.sort_custom(func(a, b): return a["s0"] < b["s0"])
				# väggens material för skott: ytterväggen efter planen, innerväggen efter rummen (det första som säger något)
				var wm: Dictionary = p.get("wall_mat", {})
				var mat := String(wm.get("exterior", ""))
				if not ext:
					mat = String(ra.get("wall_mat", ""))
					if mat == "":
						mat = String(rb.get("wall_mat", ""))
					if mat == "":
						mat = String(wm.get("interior", ""))
				_emit(pieces, hz, c, s0, s1, base, top, t, ra, rb, ops, k == 0, k == cuts.size() - 2, float(p["ext_t"]), y0, mat)


func _windows(p: Dictionary, f: Dictionary, room: Dictionary, s0: float, s1: float, ops: Array, hz: bool, wall_coord: float) -> Array:
	var mode: String = room["windows"]
	if mode == "none":
		return []
	var out: Array = []
	var h: float = f["h"]
	var y0: float = f["y"]
	var wt := "normal"
	var ww := 1.25
	var sill := 0.95
	var top := minf(h - 0.45, 3.1)
	if mode == "high":
		ww = 0.7
		sill = h - 1.15
		top = h - 0.55
		wt = "high"
	elif y0 < -0.5:
		ww = 1.0
		sill = h - 0.95
		top = h - 0.35
		wt = "basement"
	var slope: Dictionary = room.get("slope", {})
	var spans: Array[Vector2] = [Vector2(s0, s1)]
	if not slope.is_empty():
		# Hela öppningen, inklusive smyg, ska ligga under innertaket.
		spans = _window_spans(slope, spans[0], hz, wall_coord, y0 + top + 0.12)
	var margin := 0.6 if slope.is_empty() else 0.3
	for span: Vector2 in spans:
		var width := span.y - span.x
		if width < ww + margin:
			continue
		var n := maxi(1, roundi(width / float(p["window_spacing_m"])))
		var centers: Array = []
		for i: int in n:
			centers.append(span.x + width * (i + 0.5) / n)
		if int(room.get("window_count", 0)) > 0:
			# window_count: så många fönster jämnt fördelade över rummets hela yttervägg (efter foton); väggen kan
			# vara delad i bitar, varje bit tar de fönster som hamnar på den
			var rc: Rect2 = room["rect"]
			var a0: float = rc.position.x if hz else rc.position.y
			var side: float = rc.size.x if hz else rc.size.y
			var nc := int(room["window_count"])
			centers.clear()
			for i: int in nc:
				var c0 := a0 + side * (float(i) + 0.5) / float(nc)
				# mitten på den här biten: skjut in fönstret helt på biten (inte över en skarv)
				if c0 >= span.x and c0 < span.y:
					centers.append(clampf(c0, span.x + ww * 0.5 + 0.12, span.y - ww * 0.5 - 0.12))
		for cxv: Variant in centers:
			var cx := float(cxv)
			var a := cx - ww * 0.5
			var b := cx + ww * 0.5
			var clash := false
			for op: Dictionary in ops:
				if b > op["s0"] - 0.3 and a < op["s1"] + 0.3:
					clash = true
			if not clash:
				out.append({"s0": a, "s1": b, "y0": y0 + sill, "y1": y0 + top, "kind": "window", "wtype": wt})
	return out


## Fria sträckor vid fönstrets överkant. Ett plant parti kan förlänga den
## ordinarie öppningen eller göra en egen öppning möjlig vid en takfot.
static func _window_spans(slope: Dictionary, wall: Vector2, hz: bool, coord: float, y: float) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	if y <= float(slope["top"]):
		if hz == bool(slope["ridge_x"]):
			var p := Vector2(wall.x, coord) if hz else Vector2(coord, wall.x)
			if Structure.slope_base_height(slope, p) >= y:
				spans.append(wall)
		else:
			var rise: float = float(slope["top"]) - float(slope["knee"])
			if rise <= 0.0:
				spans.append(wall)
			else:
				var inset := clampf((y - float(slope["knee"])) / rise, 0.0, 1.0) * float(slope["run"])
				spans.append(Vector2(maxf(wall.x, float(slope["lo"]) + inset), minf(wall.y, float(slope["hi"]) - inset)))
	if y <= float(slope["flat_y"]):
		for area: Rect2 in slope["flat_areas"]:
			var lo := area.position.y if hz else area.position.x
			var hi := area.end.y if hz else area.end.x
			if coord >= lo - 0.0001 and coord <= hi + 0.0001:
				var start := area.position.x if hz else area.position.y
				var finish := area.end.x if hz else area.end.y
				spans.append(Vector2(maxf(wall.x, start), minf(wall.y, finish)))
	spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var merged: Array[Vector2] = []
	for span: Vector2 in spans:
		if span.y <= span.x:
			continue
		if not merged.is_empty() and span.x <= merged[-1].y + 0.0001:
			merged[-1] = Vector2(merged[-1].x, maxf(merged[-1].y, span.y))
		else:
			merged.append(span)
	return merged


## Delar en väggbit kring öppningar: hela bitar, bröstningar och överstycken.
func _emit(pieces: Array, hz: bool, c: float, s0: float, s1: float, y0: float, y1: float, t: float,
		ra: Dictionary, rb: Dictionary, ops: Array, first: bool, last: bool, ext_t: float, floor_y: float, mat: String = "") -> void:
	var cur := s0
	var mk := func(a: float, b: float, ya: float, yb: float, solid: bool, kind: String, cap_a: bool, cap_b: bool) -> void:
		if b - a < 0.005 or yb - ya < 0.005:
			return
		var ea := ext_t * 0.5 if cap_a else 0.0
		var eb := ext_t * 0.5 if cap_b else 0.0
		pieces.append({"a": Vector2(a - ea, c) if hz else Vector2(c, a - ea), "b": Vector2(b + eb, c) if hz else Vector2(c, b + eb),
			"y0": ya, "y1": yb, "t": t, "solid": solid, "kind": kind, "horizontal": hz, "fy": floor_y, "cy": y1,
			"room_a": ra.get("id", ""), "room_b": rb.get("id", ""), "scheme_a": ra.get("scheme", "exterior"), "scheme_b": rb.get("scheme", "exterior"),
			"decay_a": ra.get("decay", 0.5), "decay_b": rb.get("decay", 0.5), "burnt": bool(ra.get("burnt", false)) or bool(rb.get("burnt", false)), "mat": mat})
	for op in ops:
		var a: float = maxf(op["s0"], s0)
		var b: float = minf(op["s1"], s1)
		mk.call(cur, a, y0, y1, true, "wall", cur == s0 and first, false)
		mk.call(a, b, y0, op["y0"], true, "sill", false, false)
		mk.call(a, b, op["y1"], y1, true, "lintel", false, false)
		cur = b
	mk.call(cur, s1, y0, y1, true, "wall", cur == s0 and first, last)


static func _room_at(rooms: Array, p: Vector2) -> Dictionary:
	for r in rooms:
		if (r["rect"] as Rect2).has_point(p):
			return r
	return {}


static func _add_iv(lines: Dictionary, o: String, c: float, a: float, b: float) -> void:
	var key := "%s:%.2f" % [o, c]
	if not lines.has(key):
		lines[key] = []
	lines[key].append([a, b])


static func _union(ivs: Array) -> Array:
	ivs.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	for iv in ivs:
		if out.is_empty() or iv[0] > out[-1][1] + EPS:
			out.append([iv[0], iv[1]])
		else:
			out[-1][1] = maxf(out[-1][1], iv[1])
	return out


## Rektangel minus hål (axelparallella) -> lista av rektanglar.
static func _subtract(r: Rect2, holes: Array) -> Array:
	var parts: Array = [r]
	for h in holes:
		var nxt: Array = []
		for q in parts:
			var qr: Rect2 = q
			var hr: Rect2 = (h as Rect2).intersection(qr)
			if hr.get_area() < 1e-4:
				nxt.append(qr)
				continue
			if hr.position.y > qr.position.y:
				nxt.append(Rect2(qr.position.x, qr.position.y, qr.size.x, hr.position.y - qr.position.y))
			if hr.end.y < qr.end.y:
				nxt.append(Rect2(qr.position.x, hr.end.y, qr.size.x, qr.end.y - hr.end.y))
			if hr.position.x > qr.position.x:
				nxt.append(Rect2(qr.position.x, hr.position.y, hr.position.x - qr.position.x, hr.size.y))
			if hr.end.x < qr.end.x:
				nxt.append(Rect2(hr.end.x, hr.position.y, qr.end.x - hr.end.x, hr.size.y))
		parts = nxt
	return parts


## Trappa längs en mittlinje ("path": [[x, z], ...], axelräta sträckor, "w" bredd): ett lopp per sträcka,
## ett vilplan i varje sväng. Höjden fördelas efter loppens längd (samma steg hela vägen). Den öppna sidan
## (åt det håll trappan svänger) får en panelvägg där man inte kan gå under, och ett räcke med svarvade
## dockor ovanpå; trapphålet på övre våningen (där trappan går högre än man kan stå under) får räcke runt,
## utom där man kommer upp. Den andra sidan antas ligga mot rummets vägg.
func _path_stair(s: Dictionary, floors: Dictionary, g: float) -> Dictionary:
	var y0: float = g + floors[s["from"]]["y"]
	var y1: float = g + floors[s["to"]]["y"]
	var w := float(s.get("w", 0.9))
	var hw := w * 0.5
	var P: Array = []
	for q in s["path"]:
		P.append(Vector2(float(q[0]), float(q[1])))
	var n := P.size() - 1
	var dirs: Array = []
	var use_winders: bool = s.get("winders", false) and n > 1
	var turn_run := w * 0.65 * PI * 0.5
	var total := 0.0
	var lens: Array = []
	for i in n:
		var d: Vector2 = ((P[i + 1] as Vector2) - (P[i] as Vector2)).normalized()
		dirs.append(d)
		# loppets längd: från förra vilplanets kant till nästas
		var l: float = (P[i] as Vector2).distance_to(P[i + 1]) - (hw if i > 0 else 0.0) - (hw if i < n - 1 else 0.0)
		lens.append(l)
		total += l
	# Solfjädrar förutsätter räta svängar och plats för ett rakt lopp mellan svängarna.
	for i: int in n - 1:
		if absf((dirs[i] as Vector2).dot(dirs[i + 1])) > 0.01 or minf(lens[i], lens[i + 1]) <= 0.0:
			use_winders = false
	if use_winders:
		total += turn_run * float(n - 1)
	var lanes: Array = []
	var landings: Array = []
	var winders: Array[Dictionary] = []
	var turn_path: Array[Vector3] = []
	var walls: Array = []
	var holes: Array = []
	var h := y0
	var head := y1 - 2.0 # högre än så: man slår i huvudet i övre golvet om det ligger kvar
	var under := y0 + 2.35 # lägre än så: ingen kan gå under trappan (panelvägg)
	for i in n:
		var d: Vector2 = dirs[i]
		var a: Vector2 = (P[i] as Vector2) + (d * hw if i > 0 else Vector2.ZERO)
		var b: Vector2 = (P[i + 1] as Vector2) - (d * hw if i < n - 1 else Vector2.ZERO)
		var side := Vector2(-d.y, d.x) # höger om gångriktningen
		var r := _rect2(a - side * hw, b + side * hw)
		var hb: float = h + (y1 - y0) * float(lens[i]) / total
		var axis := ("-" if d.x + d.y < 0.0 else "") + ("x" if absf(d.x) > 0.5 else "z")
		lanes.append({"rect": r, "y0": h, "y1": hb, "axis": axis})
		if hb > head:
			holes.append(r)
		# den öppna sidan: svängens håll (sista loppet: samma håll som förra svängen)
		var turn := 1.0
		var j := mini(i, n - 2)
		if n >= 2:
			var dj: Vector2 = dirs[j]
			var dk: Vector2 = dirs[j + 1]
			turn = signf(dj.x * dk.y - dj.y * dk.x) # +1 = högersväng (nästa riktning = höger om förra)
			if turn == 0.0:
				turn = 1.0
		var os := side * turn * hw
		var e0 := a + os
		var e1 := b + os
		# panelvägg där steget är för lågt att gå under; där den slutar en tvärvägg under loppet
		var tc := clampf((under - h) / maxf(hb - h, 0.001), 0.0, 1.0)
		if tc > 0.02:
			var ec := e0.lerp(e1, tc)
			var ytop := minf(y1, h + (hb - h) * tc + 0.12)
			walls.append([e0, ec, y0, ytop, "panel"])
			if tc < 0.98:
				var c2 := a.lerp(b, tc)
				walls.append([c2 - side * hw, c2 + side * hw, y0, h + (hb - h) * tc - 0.25, "panel"])
		# räcke med svarvade dockor längs den öppna sidan, lutar med loppet
		walls.append([e0, e1, h + 0.9, hb + 0.9, "rail", h, hb])
		h = hb
		if i < n - 1:
			var lr := Rect2((P[i + 1] as Vector2) - Vector2(hw, hw), Vector2(w, w))
			landings.append([lr, h])
			if use_winders:
				var turn_end := h + (y1 - y0) * turn_run / total
				_winder_turn(P[i + 1], d, dirs[i + 1], w, h, turn_end, winders, turn_path)
				h = turn_end
			if h > head:
				holes.append(lr)
	# räcke runt hålet i övre golvet: varje kant som inte delas med en annan del av hålet, utom där man kommer upp
	var arrive_r: Rect2 = lanes[-1]["rect"]
	var dl: Vector2 = dirs[-1]
	var arrive := [(P[-1] as Vector2) + Vector2(-dl.y, dl.x) * hw, (P[-1] as Vector2) - Vector2(-dl.y, dl.x) * hw]
	for hr: Rect2 in holes:
		var cs := [hr.position, Vector2(hr.end.x, hr.position.y), hr.end, Vector2(hr.position.x, hr.end.y)]
		for k in 4:
			var ea: Vector2 = cs[k]
			var eb: Vector2 = cs[(k + 1) % 4]
			var shared := false
			for o2: Rect2 in holes:
				if o2 != hr and _edge_on_rect(ea, eb, o2):
					shared = true
			if _same_edge(ea, eb, arrive[0], arrive[1]):
				shared = true
			if not shared:
				walls.append([ea, eb, y1, y1 + 0.95])
	var bb: Rect2 = lanes[0]["rect"]
	for ln in lanes:
		bb = bb.merge(ln["rect"])
	var lr0: Rect2 = landings[0][0] if not landings.is_empty() else Rect2(arrive_r.get_center(), Vector2.ZERO)
	var mid0: float = landings[0][1] if not landings.is_empty() else (y0 + y1) * 0.5
	var stair := {"id": s["id"], "from": s["from"], "to": s["to"], "rect": bb, "entry": "path", "y0": y0, "y1": y1, "mid": mid0,
		"lanes": lanes, "landing": lr0, "landings": landings, "walls": walls, "top": y1 + float(floors[s["to"]]["h"]) - 0.05,
		"holes": holes, "path": true}
	if use_winders:
		stair["winders"] = winders
		stair["turn_path"] = turn_path
	return stair


## Dela den kvadratiska svängen med radier från innerhörnet. Ytterhörnet
## läggs till när en kil korsar diagonalen, så att stegen fyller hela bredden.
static func _winder_turn(c: Vector2, incoming: Vector2, outgoing: Vector2, width: float, low: float, high: float,
		treads: Array[Dictionary], walk: Array[Vector3]) -> void:
	var inner := c + (outgoing - incoming) * width * 0.5
	var radial := func(angle: float) -> Vector2: return incoming * sin(angle) - outgoing * cos(angle)
	var edge := func(angle: float) -> Vector2:
		return inner + (radial.call(angle) as Vector2) * (width / maxf(sin(angle), cos(angle)))
	var count := maxi(3, ceili((high - low) / 0.18))
	for i: int in count:
		var a := PI * 0.5 * float(i) / float(count)
		var b := PI * 0.5 * float(i + 1) / float(count)
		var polygon := PackedVector2Array([inner, edge.call(a)])
		if a < PI * 0.25 and b > PI * 0.25:
			polygon.append(inner + (incoming - outgoing) * width)
		polygon.append(edge.call(b))
		var y := lerpf(low, high, float(i + 1) / float(count))
		var y_base := lerpf(low, high, float(i) / float(count))
		treads.append({"poly": polygon, "y": y, "base": y_base})
		var mid := inner + (radial.call((a + b) * 0.5) as Vector2) * width * 0.55
		walk.append(Vector3(mid.x, (y + y_base) * 0.5, mid.y))


static func _rect2(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(absf(a.x - b.x), absf(a.y - b.y)))


## Ligger kanten a-b på någon av rektangelns kanter (en gemensam gräns mellan två delar av trapphålet)?
static func _edge_on_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var cs := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k in 4:
		if _same_edge(a, b, cs[k], cs[(k + 1) % 4]):
			return true
	return false


static func _same_edge(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	return (a.distance_to(c) < 0.02 and b.distance_to(d) < 0.02) or (a.distance_to(d) < 0.02 and b.distance_to(c) < 0.02)


## Rak bilramp: mittlinjens första punkt ligger på from, den sista på to.
func _ramp(s: Dictionary, floors: Dictionary, g: float) -> Dictionary:
	var path: Array = s.get("path", [])
	var width := float(s.get("w", 0.0))
	if path.size() != 2 or width <= 0.0 or not floors.has(s.get("from")) or not floors.has(s.get("to")):
		push_warning("Ramp kräver två punkter, positiv bredd och två våningar.")
		return {}
	var a := Vector2(float(path[0][0]), float(path[0][1]))
	var b := Vector2(float(path[1][0]), float(path[1][1]))
	var delta := b - a
	if (delta.x == 0.0) == (delta.y == 0.0):
		push_warning("Rampens mittlinje måste vara en rak, axelparallell sträcka.")
		return {}
	var direction := delta.normalized()
	var side := Vector2(-direction.y, direction.x)
	var axis := ("-" if direction.x + direction.y < 0.0 else "") + ("x" if delta.x != 0.0 else "z")
	var rect := _rect2(a - side * width * 0.5, b + side * width * 0.5)
	var y0: float = g + floors[s["from"]]["y"]
	var y1: float = g + floors[s["to"]]["y"]
	var edge_width := minf(0.18, width * 0.2)
	var edge_height := 0.5
	var edges: Array[Rect2] = []
	var walls: Array = []
	# Kollisionen följer kantbalken i korta höjdintervall. Själva balken lutar jämnt.
	var segments := maxi(1, ceili(absf(y1 - y0) / 0.1))
	for sign_side: float in [-1.0, 1.0]:
		var offset := side * sign_side * (width - edge_width) * 0.5
		var start := a + offset
		var end := b + offset
		edges.append(_rect2(start - side * edge_width * 0.5, end + side * edge_width * 0.5))
		for i in segments:
			var t0 := float(i) / segments
			var t1 := float(i + 1) / segments
			var low := lerpf(y0, y1, t0)
			var high := lerpf(y0, y1, t1)
			walls.append([start.lerp(end, t0), start.lerp(end, t1), minf(low, high), maxf(low, high) + edge_height, edge_width])
	# Turer läser samma mittpunkt som för raka trapplopp utan vilplan.
	return {"id": s["id"], "type": "ramp", "from": s["from"], "to": s["to"], "rect": rect,
		"y0": y0, "y1": y1, "mid": (y0 + y1) * 0.5, "landing": Rect2(rect.get_center(), Vector2.ZERO), "landings": [],
		"lanes": [{"rect": rect, "y0": y0, "y1": y1, "axis": axis, "thickness": 0.2}],
		"edges": edges, "edge_height": edge_height, "walls": walls}


## U-trappa i en rektangel: lopp A upp från entrésidan, vilplan längst in, lopp B tillbaka.
func _stair(s: Dictionary, floors: Dictionary, g: float) -> Dictionary:
	if s.has("path"):
		return _path_stair(s, floors, g)
	var a: Array = s["rect"]
	var r := Rect2(float(a[0]), float(a[1]), float(a[2]) - float(a[0]), float(a[3]) - float(a[1]))
	var y0: float = g + floors[s["from"]]["y"]
	var y1: float = g + floors[s["to"]]["y"]
	var mid := (y0 + y1) * 0.5
	var entry: String = s.get("entry", "+z")
	var along_z := entry.ends_with("z")
	var run_len: float = r.size.y if along_z else r.size.x
	var land := minf(1.3, run_len * 0.3)
	var lanes: Array = []
	var walls: Array = []
	var lr: Rect2
	var la: Rect2
	var lb: Rect2
	if along_z:
		var half := r.size.x * 0.5
		var plus := entry == "+z" # entrén vid z-max, vilplanet vid z-min
		lr = Rect2(r.position.x, r.position.y, r.size.x, land) if plus else Rect2(r.position.x, r.end.y - land, r.size.x, land)
		var run_r := Rect2(r.position.x, r.position.y + land, r.size.x, run_len - land) if plus else Rect2(r.position.x, r.position.y, r.size.x, run_len - land)
		la = Rect2(run_r.position.x + half, run_r.position.y, half, run_r.size.y)
		lb = Rect2(run_r.position.x, run_r.position.y, half, run_r.size.y)
		# lopp A: låg vid entrén. "-z" = högre mot z-min
		lanes.append({"rect": la, "y0": y0, "y1": mid, "axis": "-z" if plus else "z"})
		lanes.append({"rect": lb, "y0": mid, "y1": y1, "axis": "z" if plus else "-z"})
		var ez := r.end.y if plus else r.position.y
		var split := r.position.x + half
		walls.append([Vector2(split, run_r.position.y), Vector2(split, run_r.end.y), y0, y1 + 1.0])
		# under lopp B på nedre våningen (kan inte gå in under trappan)
		walls.append([Vector2(r.position.x, ez), Vector2(split, ez), y0, y1 - 0.4])
		# räcke runt hålet på övre våningen, utom där lopp B kommer upp
		walls.append([Vector2(split, ez), Vector2(r.end.x, ez), y1, y1 + 1.0])
		var fz := r.position.y if plus else r.end.y
		walls.append([Vector2(r.position.x, fz), Vector2(r.end.x, fz), y0, y1 + 1.0])
		walls.append([Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y), y0, y1 + 1.0])
		walls.append([Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), y0, y1 + 1.0])
	else:
		var half2 := r.size.y * 0.5
		var plus2 := entry == "+x"
		lr = Rect2(r.position.x, r.position.y, land, r.size.y) if plus2 else Rect2(r.end.x - land, r.position.y, land, r.size.y)
		var run2 := Rect2(r.position.x + land, r.position.y, run_len - land, r.size.y) if plus2 else Rect2(r.position.x, r.position.y, run_len - land, r.size.y)
		la = Rect2(run2.position.x, run2.position.y + half2, run2.size.x, half2)
		lb = Rect2(run2.position.x, run2.position.y, run2.size.x, half2)
		lanes.append({"rect": la, "y0": y0, "y1": mid, "axis": "-x" if plus2 else "x"})
		lanes.append({"rect": lb, "y0": mid, "y1": y1, "axis": "x" if plus2 else "-x"})
		var ex := r.end.x if plus2 else r.position.x
		var split2 := r.position.y + half2
		walls.append([Vector2(run2.position.x, split2), Vector2(run2.end.x, split2), y0, y1 + 1.0])
		walls.append([Vector2(ex, r.position.y), Vector2(ex, split2), y0, y1 - 0.4])
		walls.append([Vector2(ex, split2), Vector2(ex, r.end.y), y1, y1 + 1.0])
		var fx := r.position.x if plus2 else r.end.x
		walls.append([Vector2(fx, r.position.y), Vector2(fx, r.end.y), y0, y1 + 1.0])
		walls.append([Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), y0, y1 + 1.0])
		walls.append([Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), y0, y1 + 1.0])
	# lopp A:s entrékant ska vara öppen på nedre våningen: sista väggarna ovan täcker inte den
	# mellanväggen går ända upp till övre våningens tak (som i ett riktigt trapphus)
	var top: float = y1 + float(floors[s["to"]]["h"]) - 0.05
	walls[0][3] = top
	return {"id": s["id"], "from": s["from"], "to": s["to"], "rect": r, "entry": entry, "y0": y0, "y1": y1, "mid": mid,
		"lanes": lanes, "landing": lr, "walls": walls, "top": top}


## Trappsteg från en ytterdörr ner till marken.
func _entrance_steps(st: Object, d: Dictionary, at: Vector2, y: float, terrain_y: float, lid: String, spec: Dictionary) -> void:
	var drop := y - terrain_y
	if drop < 0.1:
		return
	var depth := maxf(1.2, drop * 1.6)
	var side: String = d.get("side", "+z")
	var porch: Dictionary = d.get("porch", {})
	if not porch.is_empty() and side.ends_with("z"):
		# glasad farstukvist framför dörren: golv i husets golvhöjd, väggar runt (öppning för ytterdörren
		# mitt fram), trappan utanför kvistens dörr
		var pw := float(porch.get("w", 2.8))
		var pd := float(porch.get("d", 2.0))
		var sgn := 1.0 if side == "+z" else -1.0
		var face := at.y + sgn * 0.15
		var pr := Rect2(at.x - pw * 0.5, face if sgn > 0.0 else face - pd, pw, pd)
		st.add_walk(pr, y, y, "", lid)
		var fz := face + sgn * pd
		var dwid := float(porch.get("door_w", 1.0))
		st.add_wall(Vector2(pr.position.x, face), Vector2(pr.position.x, fz), y - 0.5, y + 2.6, 0.08, lid)
		st.add_wall(Vector2(pr.end.x, face), Vector2(pr.end.x, fz), y - 0.5, y + 2.6, 0.08, lid)
		st.add_wall(Vector2(pr.position.x, fz), Vector2(at.x - dwid * 0.5, fz), y - 0.5, y + 2.6, 0.08, lid)
		st.add_wall(Vector2(at.x + dwid * 0.5, fz), Vector2(pr.end.x, fz), y - 0.5, y + 2.6, 0.08, lid)
		var sw := dwid + 0.6
		var rs2 := Rect2(at.x - sw * 0.5, fz if sgn > 0.0 else fz - depth, sw, depth)
		st.add_walk(rs2, terrain_y, y, "-z" if sgn > 0.0 else "z", lid)
		if not spec.has("steps"):
			spec["steps"] = []
		spec["steps"].append({"rect": rs2, "y0": terrain_y, "y1": y, "axis": "-z" if sgn > 0.0 else "z", "door": Vector2(at.x, fz),
			"porch": {"rect": pr, "y": y, "sgn": sgn, "door_w": dwid, "roof": porch.get("roof_color", [0.3, 0.42, 0.34]),
				"color": porch.get("color", [0.62, 0.62, 0.58])}})
		return
	var w: float = d["w"] + 0.8
	var r: Rect2
	var axis := ""
	match side:
		"+z":
			r = Rect2(at.x - w * 0.5, at.y + 0.3, w, depth)
			axis = "-z"
		"-z":
			r = Rect2(at.x - w * 0.5, at.y - 0.3 - depth, w, depth)
			axis = "z"
		"+x":
			r = Rect2(at.x + 0.3, at.y - w * 0.5, depth, w)
			axis = "-x"
		_:
			r = Rect2(at.x - 0.3 - depth, at.y - w * 0.5, depth, w)
			axis = "x"
	# ramp: låg ände (marken) längst ut. walk_height: axis "-z" = högre mot z-min = mot dörren
	st.add_walk(r, terrain_y, y, axis, lid)
	var plat := Rect2(at.x - w * 0.5, at.y - 0.3, w, 0.6) if side.ends_with("z") else Rect2(at.x - 0.3, at.y - w * 0.5, 0.6, w)
	st.add_walk(plat, y, y, "", lid)
	if not spec.has("steps"):
		spec["steps"] = []
	spec["steps"].append({"rect": r, "y0": terrain_y, "y1": y, "axis": axis, "door": at})


## Planen vriden turn x 90 grader (moturs sett ovanifrån i planens x/z: +x mot +z) kring mitten av rummens
## omslutande rektangel. Vrider rum, dörrar, entréer (med sida), trappor (mittlinje, rektangel, entrésida, hål)
## och taket (block med nockriktning och gavelsidor, skorstenar, hål, gavlar). Mitten står kvar.
static func turned_plan(p: Dictionary, turn: int) -> Dictionary:
	var q: Dictionary = p.duplicate(true)
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for r in p["rooms"]:
		var a: Array = r["rect"]
		mn = Vector2(minf(mn.x, minf(float(a[0]), float(a[2]))), minf(mn.y, minf(float(a[1]), float(a[3]))))
		mx = Vector2(maxf(mx.x, maxf(float(a[0]), float(a[2]))), maxf(mx.y, maxf(float(a[1]), float(a[3]))))
	var c := (mn + mx) * 0.5
	var pt := func(a: Array) -> Array:
		var v := _turn_vec(Vector2(float(a[0]), float(a[1])) - c, turn) + c
		var out: Array = [snappedf(v.x, 0.001), snappedf(v.y, 0.001)]
		for k in range(2, a.size()):
			out.append(a[k])
		return out
	var rect := func(a: Array) -> Array:
		var p1: Array = pt.call([a[0], a[1]])
		var p2: Array = pt.call([a[2], a[3]])
		return [minf(p1[0], p2[0]), minf(p1[1], p2[1]), maxf(p1[0], p2[0]), maxf(p1[1], p2[1])]
	for r in q["rooms"]:
		r["rect"] = rect.call(r["rect"])
	for d in q["doors"]:
		d["at"] = pt.call(d["at"])
	for en in q.get("entrances", []):
		en["at"] = pt.call(en["at"])
		en["side"] = turn_side(String(en.get("side", "+z")), turn)
	for st in q.get("stairs", []):
		if st.has("path"):
			st["path"] = (st["path"] as Array).map(func(a: Variant) -> Array: return pt.call(a))
		if st.has("rect"):
			st["rect"] = rect.call(st["rect"])
		if st.has("entry"):
			st["entry"] = turn_side(String(st["entry"]), turn)
		if st.has("holes"):
			st["holes"] = (st["holes"] as Array).map(func(a: Variant) -> Array: return rect.call(a))
	var roof: Dictionary = q.get("roof", {})
	for b in roof.get("blocks", []):
		var ridge := String(b.get("ridge", ""))
		b["rect"] = rect.call(b["rect"])
		if ridge in ["x", "z"]:
			if b.has("ends"):
				b["ends"] = (b["ends"] as Array).map(func(e: Variant) -> String: return turn_side(String(e) + ridge, turn).left(1))
			if turn % 2 == 1:
				b["ridge"] = "z" if ridge == "x" else "x"
	if roof.has("chimneys"):
		roof["chimneys"] = (roof["chimneys"] as Array).map(func(a: Variant) -> Array:
			var t: Array = pt.call(a)
			if turn % 2 == 1:
				var w: Variant = t[2]
				t[2] = t[3]
				t[3] = w
			return t)
	if roof.has("holes"):
		roof["holes"] = (roof["holes"] as Array).map(func(a: Variant) -> Array: return rect.call(a))
	if turn == 2:
		for gb in roof.get("gables", []):
			var g0: Array = pt.call([gb["x0"], gb["z"]])
			var g1: Array = pt.call([gb["x1"], gb["z"]])
			gb["x0"] = minf(g0[0], g1[0])
			gb["x1"] = maxf(g0[0], g1[0])
			gb["z"] = g0[1]
			gb["side"] = turn_side(String(gb.get("side", "+z")), turn)
	return q


## (dx, dz) vriden turn x 90 grader: +x -> +z -> -x -> -z.
static func _turn_vec(v: Vector2, turn: int) -> Vector2:
	var w := v
	for i in posmod(turn, 4):
		w = Vector2(-w.y, w.x)
	return w


## En sida ("+x", "-z", ...) vriden turn x 90 grader.
static func turn_side(side: String, turn: int) -> String:
	var v := Vector2(1, 0) if side.ends_with("x") else Vector2(0, 1)
	if side.begins_with("-"):
		v = -v
	v = _turn_vec(v, turn)
	if absf(v.x) > 0.5:
		return "+x" if v.x > 0.0 else "-x"
	return "+z" if v.y > 0.0 else "-z"

