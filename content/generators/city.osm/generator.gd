extends RefCounted
## En riktig stad ur förberedd kartdata (tools/osm_city.py): hus, gator, ytor, vatten och gatlyktor delas upp i
## rutor (chunk_m), och varje ruta blir en entitet med sina former i lokala meter (kinden bygger en mesh per ruta).
## Träd blir vanliga trädentiteter (instansade). Körvägen blir världens rutt. Trafiken (bilar på vägnätet, gående med
## hundar på gångvägarna, parkerade bilar) blir en entitet med hela sina nät.
## Deterministiskt: samma fil ger samma layout.

const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")
const Polyline = preload("res://engine/world/polyline.gd")
const BlockSplit = preload("res://content/generators/city.osm/block_split.gd")
const Plaza = preload("res://content/generators/city.osm/plaza.gd")
const Yard = preload("res://content/generators/city.osm/yard.gd")
const AreaTint = preload("res://content/generators/city.osm/area_tint.gd")

const CAR := ["motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link", "secondary", "secondary_link",
	"tertiary", "tertiary_link", "residential", "unclassified", "living_street"]
const WALK := ["footway", "pedestrian", "path", "cycleway", "living_street", "steps"]
const SIDEWALK := ["residential", "tertiary", "secondary", "primary", "unclassified", "service"]
const LANDUSE := ["residential", "commercial", "retail", "industrial", "education", "school", "university", "hospital",
	"religious", "garages", "railway", "construction", "brownfield", "greenfield", "farmland"]


func run(ctx: Object, p: Dictionary, rng: Rng, _lid: String) -> Array:
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(String(p["file"]))) != OK:
		push_error("city.osm: kan inte läsa " + String(p["file"]))
		return []
	var d: Dictionary = j.data
	var cm := float(p["chunk_m"])
	# drape: en by på berg: vägarna följer marken, varje hus står på sin egen höjd, markytorna målas på terrängen
	var drape := bool(p.get("drape", false))
	var tint := AreaTint.new()
	tint.clear = p.get("tree_clear", [])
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
	var chunks := {}
	var patch: Dictionary = p["patch"]
	var sub: Dictionary = p.get("subdivide", {})
	var court_trees: Array = [] # träd på de öppna gårdarna i delade kvarter
	# hus (specialhusen för sig); patch: rättelser per OSM-id (färg, tak, höjd, skylt ...)
	for b0 in d.get("buildings", []):
		var b: Dictionary = b0
		var pid := str(int(b["id"]))
		# stadsdelar: små hus inom en cirkel får stil, färg ur en palett och högst så många våningar
		for dz0 in p.get("districts", []):
			var dz: Dictionary = dz0
			var dc := Vector2(float(dz["center"][0]), float(dz["center"][1]))
			if _centroid(b["pts"]).distance_to(dc) > float(dz["radius"]) or absf(_area(b["pts"])) > float(dz.get("max_area", 250.0)):
				continue
			b = b.duplicate()
			var hsh := absi(int(b["id"]) * 2654435761) % 1000003
			var pal: Array = dz.get("palette", [])
			if not pal.is_empty():
				b["col"] = String(pal[hsh % pal.size()])
			var rpal: Array = dz.get("roofs", [])
			if not rpal.is_empty():
				b["rcol"] = String(rpal[(hsh / 7) % rpal.size()])
			if dz.has("style"):
				b["style"] = int(dz["style"])
			var lvmax := int(dz.get("max_lv", 2))
			if int(b["lv"]) > lvmax:
				b["lv"] = 1 + hsh % lvmax
				b["h"] = float(b["lv"]) * 3.0 + 0.6
			if dz.has("roof") and String(b.get("roof", "flat")) == "flat":
				b["roof"] = String(dz["roof"])
		if patch.has(pid):
			b = b.duplicate()
			var pd: Dictionary = patch[pid]
			for k in pd:
				b[k] = pd[k]
			if pd.has("roof"):
				b["roof_keep"] = 1 # taket är bestämt för hand: inte platt för att grundplanen är oregelbunden
		var pts: Array = b["pts"]
		var c := _centroid(pts)
		var sid := str(int(b["id"]))
		if special.has(sid):
			var loc := []
			for q in pts:
				loc.append([snappedf(float(q[0]) - c.x, 0.01), snappedf(float(q[1]) - c.y, 0.01)])
			var sp: Variant = special[sid]
			var kid := String(sp) if sp is String else String((sp as Dictionary).get("kind", ""))
			if kid == "":
				continue # tomt = huset ritas inte (ett annat specialhus står där)
			var sd: Dictionary = {"pts": loc, "h": float(b["h"]), "name": String(b.get("name", ""))}
			if sp is Dictionary:
				var extra: Dictionary = (sp as Dictionary).get("data", {})
				for k in extra:
					sd[k] = extra[k]
			out.append(Layout.entity("osm_" + sid, kid, 0, c.x, ctx.height(c.x, c.y), c.y, 0.0, 1.0, sd))
			continue
		if not sub.is_empty() and not patch.has(pid) and _splittable(b, sub):
			var parts := _subdivide(b, sub, rng, court_trees)
			if not parts.is_empty():
				for pb in parts:
					_put(chunks, _centroid(pb["pts"]), cm, "b", pb)
				continue
		_put(chunks, c, cm, "b", b)
	var under := _pier_free(d.get("roads", []))
	var rails := _rail_free(d.get("roads", []))
	var junc := _junctions(d.get("roads", []))
	var bends := _bridge_ends(d.get("roads", []))
	var brails := _rail_free(d.get("roads", []), true)
	for r0 in d.get("roads", []):
		var r: Dictionary = r0
		if String(r["c"]) == "tree_row":
			continue
		if r.has("br") and under.has(int(r["id"])):
			r = r.duplicate()
			r["np"] = under[int(r["id"])]
		if brails.has(int(r["id"])):
			r = r.duplicate()
			r["gr"] = brails[int(r["id"])]
		if bends.has(int(r["id"])):
			r = r.duplicate()
			r["be"] = bends[int(r["id"])]
		if junc.has(int(r["id"])):
			r = r.duplicate()
			r["jx"] = junc[int(r["id"])]
		if rails.has(int(r["id"])):
			r = r.duplicate()
			r["gr"] = rails[int(r["id"])]
		if drape:
			r = r.duplicate()
			r["pts"] = _densify(r["pts"], 4.0)
		_put(chunks, _centroid(r["pts"]), cm, "r", r)
	# innerstaden: bostads- och handelskvarter nära centrum är stenlagda och asfalterade, inte gräs
	var ur: Dictionary = p["urban"]
	var uc := Vector2(float(ur.get("center", [0, 0])[0]), float(ur.get("center", [0, 0])[1]))
	var urad := float(ur.get("radius", 0.0))
	if urad > 0.0:
		# innerstadens mark som en egen yta (OSM har sällan markanvändning mitt i stan): en oregelbunden rundel
		var ring: Array = []
		for i in 72:
			var ang := TAU * float(i) / 72.0
			var rr := urad * (0.92 + 0.08 * sin(ang * 3.0 + 1.0) + 0.04 * sin(ang * 7.0))
			ring.append([uc.x + cos(ang) * rr, uc.y + sin(ang) * rr])
		_put(chunks, uc, cm, "a", {"pts": ring, "c": "urban", "id": 1})
	for a0 in d.get("areas", []):
		var a: Dictionary = a0
		var cls := String(a["c"])
		if urad > 0.0 and cls in ["residential", "retail", "commercial"] and _centroid(a["pts"]).distance_to(uc) < urad:
			a = a.duplicate()
			a["c"] = "urban"
		if drape and cls != "water":
			tint.add(a["pts"], cls)
			continue
		_put(chunks, _centroid(a["pts"]), cm, "w" if cls == "water" else "a", a)
	# vattendragens mittlinjer: bara där ingen vattenyta redan ritar vattnet (OSM: ytan gäller, linjen ligger i den;
	# annars ett brett band med raka kanter ut över stränderna där ytan är smalare)
	var wpolys: Array = []
	for a0 in d.get("areas", []):
		if String(a0["c"]) == "water":
			var wp := PackedVector2Array()
			for q in a0["pts"]:
				wp.append(Vector2(float(q[0]), float(q[1])))
			wpolys.append(wp)
	for w0 in d.get("water", []):
		for run in _outside_runs(w0["pts"], wpolys):
			var w: Dictionary = w0.duplicate()
			w["pts"] = run
			_put(chunks, _centroid(run), cm, "v", w)
	# omlandet utanför kartan (åkrar, skog, sjö) så att världen inte tar slut vid horisonten
	for o0 in p.get("outskirts", []):
		var o: Dictionary = o0
		_put(chunks, _centroid(o["pts"]), cm, "w" if String(o["c"]) == "water" else "a", o)
	var gen: Dictionary = d.get("gen", {})
	if String(p["lamp_kind"]) != "":
		for l in gen.get("lamps", []):
			_put(chunks, Vector2(float(l[0]), float(l[1])), cm, "l", l)
	if String(p.get("furniture_kind", "")) != "":
		for pt0 in d.get("points", []):
			var pt: Dictionary = pt0
			var pk := String(pt["k"])
			if pk in ["crossing", "traffic_signals", "bus_stop"]:
				if not pt.has("a"):
					continue
				var q: Array = pt["q"]
				_put(chunks, Vector2(float(q[0]), float(q[1])), cm, "f", [pk, float(q[0]), float(q[1]), float(pt["a"]), float(pt["w"]), float(pt["sd"])])
			elif pk in ["bench", "fountain"]:
				var pp: Array = pt["p"]
				var ang := rng.f(700, int(float(pp[0]) * 10.0), int(float(pp[1]) * 10.0)) * TAU
				_put(chunks, Vector2(float(pp[0]), float(pp[1])), cm, "f", [pk, float(pp[0]), float(pp[1]), ang, 0.0, 1.0])
	var plaza_cafes: Array = []
	var plz: Dictionary = p.get("plazas", {})
	if not plz.is_empty() and String(p.get("furniture_kind", "")) != "":
		plaza_cafes = _furnish_plazas(d, p, plz, rng, chunks, cm, gen, court_trees)
	var yrd: Dictionary = p.get("yards", {})
	if not yrd.is_empty() and String(p.get("furniture_kind", "")) != "":
		_furnish_plazas(d, p, yrd, rng, chunks, cm, gen, court_trees, Yard, ["industrial"])
	var keys := chunks.keys()
	keys.sort()
	for key in keys:
		var ch: Dictionary = chunks[key]
		var o := Vector2((key.x + 0.5) * cm, (key.y + 0.5) * cm)
		var y: float = ctx.height(o.x, o.y)
		var tag := "%d_%d" % [key.x, key.y]
		if ch.has("b"):
			var bl: Array = []
			for b in ch["b"]:
				var e := {"p": _local(b["pts"], o), "h": float(b["h"]), "lv": int(b["lv"]), "t": String(b["t"]), "r": String(b.get("roof", "flat")), "s": int(b["id"]) % 99991}
				for k in [["low", "lo"], ["col", "c"], ["rcol", "rc"], ["mat", "m"], ["mh", "mh"], ["city", "ci"], ["sub", "su"], ["part", "pa"], ["rh", "rh"], ["sign", "sg"], ["style", "st"], ["roof_keep", "rk"], ["ax", "ax"], ["rt", "rt"], ["gables", "gb"]]:
					if b.has(k[0]):
						e[k[1]] = b[k[0]]
				if b.has("rp"):
					var rps: Array = []
					for rq in b["rp"]:
						rps.append(_local(rq, o))
					e["rp"] = rps
				if b.has("sign_at"):
					e["sa"] = [float(b["sign_at"][0]) - o.x, float(b["sign_at"][1]) - o.y]
				if b.has("signs"):
					var sl: Array = []
					for sgn in b["signs"]:
						sl.append([String(sgn[0]), float(sgn[1]) - o.x, float(sgn[2]) - o.y])
					e["ss"] = sl
				if b.has("holes"):
					var hs: Array = []
					for hh in b["holes"]:
						hs.append(_local(hh, o))
					e["ho"] = hs
				if drape:
					# ett hus per entitet, på markens lägsta punkt under huset (grunden syns på nedsidan)
					var bc := _centroid(b["pts"])
					var gy := INF
					for q in b["pts"]:
						gy = minf(gy, ctx.height(float(q[0]), float(q[1])))
					e["p"] = _local(b["pts"], bc)
					for hk in ["rp", "ho"]:
						if e.has(hk):
							var moved: Array = []
							for hq in (b["rp"] if hk == "rp" else b["holes"]):
								moved.append(_local(hq, bc))
							e[hk] = moved
					if e.has("sa"):
						e["sa"] = [float(b["sign_at"][0]) - bc.x, float(b["sign_at"][1]) - bc.y]
					var bkind := String(p["building_kind"])
					if String(p.get("house_kind", "")) != "":
						# landsbygdshus: egen kind (byggs ur grundplanens rektangel), väggar mot att gå igenom
						bkind = String(p["house_kind"])
						if b.has("facade"):
							e["facade"] = b["facade"]
						var bp: Array = b["pts"]
						for qi in bp.size():
							var qa: Array = bp[qi]
							var qb: Array = bp[(qi + 1) % bp.size()]
							ctx.structure.add_wall(Vector2(float(qa[0]), float(qa[1])), Vector2(float(qb[0]), float(qb[1])), gy - 1.0, gy + float(b["h"]) + 2.0, 0.3, "b" + tag)
					out.append(Layout.entity("b%s_%d" % [tag, bl.size()], bkind, 0, bc.x, gy, bc.y, 0.0, 1.0, {"b": [e]}))
					bl.append(null)
					continue
				bl.append(e)
			if not drape:
				out.append(Layout.entity("b" + tag, String(p["building_kind"]), 0, o.x, y, o.y, 0.0, 1.0, {"b": bl}))
		if ch.has("r"):
			var rr: Array = []
			for r in ch["r"]:
				var e := {"p": _local(r["pts"], o), "w": float(r["w"]), "c": String(r["c"]), "s": int(r["id"]) % 99991}
				for k in ["br", "ly", "tu", "sf", "ow", "ln", "sv", "rb", "np", "gr", "jx", "be"]:
					if r.has(k):
						e[k] = r[k]
				if drape:
					var hy: Array = []
					for q in r["pts"]:
						hy.append(snappedf(ctx.height(float(q[0]), float(q[1])) - y, 0.01))
					e["hy"] = hy
				rr.append(e)
			out.append(Layout.entity("r" + tag, String(p["road_kind"]), 0, o.x, y, o.y, 0.0, 1.0, {"r": rr}))
		if ch.has("a"):
			var aa: Array = []
			for a in ch["a"]:
				aa.append([_local(a["pts"], o), String(a["c"]), int(a.get("id", 0)) % 99991])
			out.append(Layout.entity("a" + tag, String(p["area_kind"]), 0, o.x, y, o.y, 0.0, 1.0, {"a": aa}))
		if ch.has("w") or ch.has("v"):
			var wa: Array = []
			var wv: Array = []
			var shore: Array = []
			var qmax := float(p.get("quay_max_area", 0.0))
			for a in ch.get("w", []):
				wa.append(_local(a["pts"], o))
				shore.append(_shore_edges(a["pts"], wpolys) if qmax > 0.0 and absf(_area(a["pts"])) <= qmax else [])
			for w in ch.get("v", []):
				wv.append([_local(w["pts"], o), float(w["w"])])
			var wy := y
			if drape:
				# sjöns yta: lägsta marken i vattnet (stränderna når upp över den)
				wy = INF
				for a in ch.get("w", []):
					for q in a["pts"]:
						wy = minf(wy, ctx.height(float(q[0]), float(q[1])))
				for w in ch.get("v", []):
					for q in w["pts"]:
						wy = minf(wy, ctx.height(float(q[0]), float(q[1])) - 0.3)
				wy = y if wy == INF else wy
			out.append(Layout.entity("w" + tag, String(p["water_kind"]), 0, o.x, wy, o.y, 0.0, 1.0, {"areas": wa, "rivers": wv, "quay": shore, "quay_rivers": qmax > 0.0}))
		if ch.has("l"):
			var ll: Array = []
			for l in ch["l"]:
				ll.append([snappedf(float(l[0]) - o.x, 0.01), snappedf(float(l[1]) - o.y, 0.01), float(l[2]), int(l[3])])
			out.append(Layout.entity("l" + tag, String(p["lamp_kind"]), 0, o.x, y, o.y, 0.0, 1.0, {"l": ll}))
		if ch.has("f"):
			var ff: Array = []
			for f in ch["f"]:
				ff.append([f[0], snappedf(float(f[1]) - o.x, 0.01), snappedf(float(f[2]) - o.y, 0.01), f[3], f[4], f[5]])
			out.append(Layout.entity("f" + tag, String(p["furniture_kind"]), 0, o.x, y, o.y, 0.0, 1.0, {"f": ff}))
	# träd: vanliga instansade trädentiteter (art efter typ: 0 barr/blandat, 1 björk, 2 lövträd)
	if drape:
		tint.finish()
		ctx.ground_tints.append(tint)
	var tk: Array = p["tree_kinds"]
	var ti := 0
	var clear: Array = p.get("tree_clear", [])
	for t in gen.get("trees", []) + court_trees:
		var x := float(t[0])
		var z := float(t[1])
		var cleared := false
		for cl: Array in clear:
			if Vector2(x - float(cl[0]), z - float(cl[1])).length() < float(cl[2]):
				cleared = true
				break
		if cleared:
			continue
		var sp := int(t[2])
		var kind := String(tk[2])
		if sp == 1:
			kind = String(tk[1])
		elif sp == 0:
			kind = String(tk[0]) if rng.f(1, ti) < 0.6 else String(tk[3])
		var tsc: Array = p.get("tree_scale", [0.75, 1.25])
		out.append(Layout.entity("t%d" % ti, kind, rng.pick(2, 4, ti), x, ctx.height(x, z), z, rng.f(3, ti) * TAU, rng.range_f(4, float(tsc[0]), float(tsc[1]), ti)))
		ti += 1
	# liv: bilar på bilvägarna, gående på gångvägarna, parkerade bilar på parkeringarna (hela näten i en entitet)
	if String(p["traffic_kind"]) != "":
		var cars: Array = []
		var walks: Array = []
		var cycles: Array = []
		for r in d.get("roads", []):
			var c := String(r["c"])
			if r.has("tu"):
				continue
			if c in CAR:
				cars.append([_flat(r["pts"]), float(r["w"]), 1 if r.has("ow") else 0, c, int(r.get("ly", 0)) if r.has("br") else 0, bends.get(int(r["id"]), [])])
			if c in WALK:
				walks.append([_flat(r["pts"]), float(r["w"])])
			if c == "cycleway":
				cycles.append([_flat(r["pts"]), float(r["w"])])
			elif c in SIDEWALK and urad > 0.0 and _centroid(r["pts"]).distance_to(uc) < urad * 1.3:
				# trottoarer i innerstaden: på båda sidor om gatan
				for sd in [-1.0, 1.0]:
					walks.append([_flat(_offset(r["pts"], sd * (float(r["w"]) * 0.5 + 1.2))), 2.0])
		var lots: Array = []
		for a in d.get("areas", []):
			var ac := String(a["c"])
			if ac == "parking":
				lots.append(_flat(a["pts"]))
			elif ac in ["square", "pedestrian"]:
				# torg: runt kanten och tvärs över
				var ap: Array = a["pts"]
				var ring: Array = ap.duplicate()
				ring.append(ap[0])
				walks.append([_flat(ring), 3.0])
				var nn := ap.size()
				for k in mini(3, nn / 2):
					walks.append([_flat([ap[k * nn / 6], ap[(k * nn / 6 + nn / 2) % nn]]), 3.0])
		out.append(Layout.entity("trafik", String(p["traffic_kind"]), 0, 0.0, 0.0, 0.0, 0.0, 1.0,
			{"roads": cars, "walks": walks, "lots": lots, "cars": int(p["cars"]), "walkers": int(p["walkers"]), "parked": int(p["parked"]), "hot": p.get("hot", []), "buses": int(p.get("buses", 0)), "cycles": cycles, "cyclists": int(p.get("cyclists", 0))}))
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
	for ci in plaza_cafes.size():
		var cf: Dictionary = plaza_cafes[ci]
		var at: Array = cf["at"]
		var fc: Array = cf["face"]
		var cx := float(at[0])
		var cz := float(at[1])
		var cols: Array = plz.get("cafe_colors", [[[0.85, 0.15, 0.12], [0.95, 0.93, 0.88]]])
		out.append(Layout.entity("torgcafe%d" % ci, String(plz.get("cafe_kind", "cafe")), 0, cx, ctx.height(cx, cz), cz,
			atan2(float(fc[0]) - cx, float(fc[1]) - cz), 1.0, {"length_m": float(cf["len"]), "colors": cols[ci % cols.size()]}))
	# fritt placerade saker: {id, kind, at: [x, z], y_m (över marken), face: [x, z] (framsidan, lokala +z, mot punkten)
	# eller yaw_deg, variant, data}
	for it0 in p.get("props", []):
		var it: Dictionary = it0
		var at: Array = it["at"]
		var px := float(at[0])
		var pz := float(at[1])
		var yaw := deg_to_rad(float(it.get("yaw_deg", 0.0)))
		if it.has("face"):
			var fc: Array = it["face"]
			yaw = atan2(float(fc[0]) - px, float(fc[1]) - pz)
		out.append(Layout.entity(String(it["id"]), String(it["kind"]), int(it.get("variant", 0)), px, ctx.height(px, pz) + float(it.get("y_m", 0.0)), pz,
			yaw, 1.0, (it.get("data", {}) as Dictionary).duplicate(true)))
	return out


## Kvarter som kartan ritat som ett enda hus: stort, inte namngivet, inte en del, av en vanlig typ, inte för högt.
static func _splittable(b: Dictionary, sub: Dictionary) -> bool:
	if b.has("part") or b.has("low") or (bool(sub.get("skip_named", true)) and String(b.get("name", "")) != ""):
		return false
	if bool(sub.get("city_only", true)) and not b.has("city"):
		return false
	if not String(b.get("t", "yes")) in sub.get("types", ["yes", "apartments", "residential", "commercial"]):
		return false
	if int(b.get("lv", 1)) > int(sub.get("max_lv", 7)) or int(b.get("lv", 1)) < 2:
		return false
	return absf(_area(b["pts"])) >= float(sub.get("min_area", 1500.0))


## Fastigheterna längs gatan (block_split) som egna hus: våningar ±1, egen fasad och eget tak, nocken längs gatan
## (ax: taket ramas in efter gatans riktning), hörnhusen ofta valmade; gården blir ett lågt gårdshus eller öppen.
static func _subdivide(b: Dictionary, sub: Dictionary, rng: Rng, trees: Array) -> Array:
	var id := int(b["id"])
	var res := BlockSplit.split(b["pts"], b.get("holes", []), id, rng, sub.get("depth", [11.0, 15.0]), sub.get("frontage", [11.0, 24.0]))
	if res.is_empty():
		return []
	var out: Array = []
	var lv0 := int(b["lv"])
	var h0 := float(b["h"])
	var fac: Array = sub.get("facades", [])
	var rfs: Array = sub.get("roofs", [])
	var flat_p := float(sub.get("flat", 0.15))
	var signs: Array = b.get("signs", [])
	var pieces: Array = res["pieces"]
	var used := {}
	for k in pieces.size():
		var pc: Dictionary = pieces[k]
		var pb := {"id": (id * 37 + k + 1) % 2147483647, "pts": pc["pts"], "t": String(b["t"]), "city": 1, "ax": pc["ax"], "rt": 1}
		var dl: int = [-1, 0, 0, 0, 1][int(rng.f(820, id, k) * 5.0) % 5]
		var lv := maxi(2, lv0 + dl)
		pb["lv"] = lv
		pb["h"] = snappedf(h0 * float(lv) / float(lv0), 0.1)
		var r := rng.f(821, id, k)
		pb["roof"] = "flat" if r < flat_p else ("hipped" if bool(pc["corner"]) and r < 0.6 else "gabled")
		var bricks: Array = sub.get("bricks", [])
		if not bricks.is_empty() and rng.f(826, id, k) < float(sub.get("brick", 0.3)):
			pb["col"] = String(bricks[int(rng.f(822, id, k) * bricks.size()) % bricks.size()])
			pb["style"] = 1
		elif not fac.is_empty():
			pb["col"] = String(fac[int(rng.f(822, id, k) * fac.size()) % fac.size()])
		if not rfs.is_empty() and pb["roof"] != "flat":
			pb["rcol"] = String(rfs[int(rng.f(823, id, k) * rfs.size()) % rfs.size()])
		if b.has("mat") and rng.f(824, id, k) < 0.5:
			pb["mat"] = b["mat"]
		# skyltarna till fastigheten närmast
		var ps: Array = []
		var c := _centroid(pc["pts"])
		for si in signs.size():
			var sg: Array = signs[si]
			var q := Vector2(float(sg[1]), float(sg[2]))
			var best := true
			for k2 in pieces.size():
				if k2 != k and _centroid(pieces[k2]["pts"]).distance_squared_to(q) < c.distance_squared_to(q):
					best = false
					break
			if best and not used.has(si):
				used[si] = true
				ps.append(sg)
		if not ps.is_empty():
			pb["signs"] = ps
		out.append(pb)
	var inner: Array = res["inner"]
	var holes: Array = b.get("holes", [])
	if not inner.is_empty() and (not holes.is_empty() or rng.f(825, id) < float(sub.get("court_building", 0.5))):
		var gb := {"id": (id * 37) % 2147483647, "pts": inner, "t": "yes", "lv": 1, "h": 4.2, "roof": "flat", "city": 1}
		if not holes.is_empty():
			gb["holes"] = holes
		out.append(gb)
	elif not inner.is_empty() and holes.is_empty():
		# öppen gård: några lövträd, minst 3 m från husen
		var ip := PackedVector2Array()
		for q in inner:
			ip.append(Vector2(float(q[0]), float(q[1])))
		var shr: Array = Geometry2D.offset_polygon(ip, -3.0)
		if not shr.is_empty():
			var sp: PackedVector2Array = shr[0]
			var mn := Vector2(1e9, 1e9)
			var mx := Vector2(-1e9, -1e9)
			for q in sp:
				mn = mn.min(q)
				mx = mx.max(q)
			var want := clampi(int(absf(_area(inner)) / 220.0), 1, int(sub.get("court_trees", 4)))
			var got := 0
			for k in want * 8:
				if got >= want:
					break
				var q := Vector2(lerpf(mn.x, mx.x, rng.f(830, id, k)), lerpf(mn.y, mx.y, rng.f(831, id, k)))
				if Geometry2D.is_point_in_polygon(q, sp):
					trees.append([snappedf(q.x, 0.1), snappedf(q.y, 0.1), 2])
					got += 1
	return out


## Var under varje bro det går en annan väg eller järnväg: {bro-id: [[s0, s1], ...]} (sträckor längs bron, m) där
## inga pelare får stå (osm_roads ställer dem i stället på båda sidor om sträckan).
static func _pier_free(roads: Array) -> Dictionary:
	var cell := 24.0
	var grid := {} # Vector2i -> [[a, b, halvbredd]]
	for r in roads:
		if r.has("br") or r.has("tu") or String(r["c"]) == "tree_row":
			continue
		var rp: Array = r["pts"]
		var hw := float(r["w"]) * 0.5 + 1.5
		for i in rp.size() - 1:
			var a := Vector2(float(rp[i][0]), float(rp[i][1]))
			var b := Vector2(float(rp[i + 1][0]), float(rp[i + 1][1]))
			var lo := Vector2i(floori(minf(a.x, b.x) / cell), floori(minf(a.y, b.y) / cell))
			var hi := Vector2i(floori(maxf(a.x, b.x) / cell), floori(maxf(a.y, b.y) / cell))
			for gx in range(lo.x, hi.x + 1):
				for gz in range(lo.y, hi.y + 1):
					var k := Vector2i(gx, gz)
					if not grid.has(k):
						grid[k] = []
					grid[k].append([a, b, hw])
	var out := {}
	for r in roads:
		if not r.has("br"):
			continue
		var rp: Array = r["pts"]
		var runs: Array = []
		var s := 0.0
		var run_s := -1.0
		for i in rp.size() - 1:
			var a := Vector2(float(rp[i][0]), float(rp[i][1]))
			var b := Vector2(float(rp[i + 1][0]), float(rp[i + 1][1]))
			var L := a.distance_to(b)
			var steps := maxi(1, int(L / 1.5))
			for k in steps:
				var q := a.lerp(b, float(k) / float(steps))
				var hit := false
				for sg: Array in grid.get(Vector2i(floori(q.x / cell), floori(q.y / cell)), []):
					if Geometry2D.get_closest_point_to_segment(q, sg[0], sg[1]).distance_to(q) < float(sg[2]):
						hit = true
						break
				var sq := s + L * float(k) / float(steps)
				if hit and run_s < 0.0:
					run_s = sq
				elif not hit and run_s >= 0.0:
					runs.append([snappedf(run_s, 0.1), snappedf(sq, 0.1)])
					run_s = -1.0
			s += L
		if run_s >= 0.0:
			runs.append([snappedf(run_s, 0.1), snappedf(s, 0.1)])
		if not runs.is_empty():
			out[int(r["id"])] = runs
	return out


## Broar i flera bitar (OSM delar en bro vid varje korsning och påfart): för varje brobit avståndet längs bronätet
## från dess två ändar till närmaste fria broände, och hela brons längd: {id: [dA, dB, längd]}. Höjden blir då
## sammanhängande över skarvarna, och ramperna hamnar bara i brons verkliga ändar (osm_roads och trafiken).
static func _bridge_ends(roads: Array) -> Dictionary:
	var key := func(q: Array) -> Vector2i: return Vector2i(roundi(float(q[0]) * 2.0), roundi(float(q[1]) * 2.0))
	var pieces: Array = [] # [id, nyckel A, nyckel B, längd, lager]
	var adj := {} # nyckel -> [[annan nyckel, längd]]
	var count := {} # nyckel -> antal brobitar som slutar där
	for r in roads:
		if not r.has("br"):
			continue
		var rp: Array = r["pts"]
		if rp.size() < 2:
			continue
		var L := 0.0
		for i in range(1, rp.size()):
			L += Vector2(float(rp[i][0]), float(rp[i][1])).distance_to(Vector2(float(rp[i - 1][0]), float(rp[i - 1][1])))
		var ka: Vector2i = key.call(rp[0])
		var kb: Vector2i = key.call(rp[-1])
		pieces.append([int(r["id"]), ka, kb, L])
		for k2 in [[ka, kb], [kb, ka]]:
			if not adj.has(k2[0]):
				adj[k2[0]] = []
			adj[k2[0]].append([k2[1], L])
		count[ka] = int(count.get(ka, 0)) + 1
		count[kb] = int(count.get(kb, 0)) + 1
	# fria ändar: noder med bara en brobit; avstånd till närmaste fri ände (Dijkstra, få noder)
	var dist := {}
	var todo: Array = []
	for k in count:
		if int(count[k]) == 1:
			dist[k] = 0.0
			todo.append(k)
	while not todo.is_empty():
		var bi := 0
		for i in todo.size():
			if float(dist[todo[i]]) < float(dist[todo[bi]]):
				bi = i
		var k: Vector2i = todo[bi]
		todo.remove_at(bi)
		for nb: Array in adj.get(k, []):
			var nd := float(dist[k]) + float(nb[1])
			if not dist.has(nb[0]) or nd < float(dist[nb[0]]):
				dist[nb[0]] = nd
				todo.append(nb[0])
	# brons längd: summan av sammanhängande bitar (komponent)
	var comp := {}
	var comp_len := {}
	var cid := 0
	for k in adj:
		if comp.has(k):
			continue
		var stack: Array = [k]
		comp[k] = cid
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			for nb: Array in adj[c]:
				if not comp.has(nb[0]):
					comp[nb[0]] = cid
					stack.append(nb[0])
		cid += 1
	for pc: Array in pieces:
		var ci: int = comp[pc[1]]
		comp_len[ci] = float(comp_len.get(ci, 0.0)) + float(pc[3])
	var out := {}
	for pc: Array in pieces:
		var ci: int = comp[pc[1]]
		# en ring utan fria ändar: som en ensam bit
		var da := float(dist.get(pc[1], 0.0))
		var db := float(dist.get(pc[2], 0.0))
		var total := float(comp_len[ci])
		# två parallella bitar (en vägs två körbanor) räknas inte dubbelt: längsta vägen genom bron räcker
		total = minf(total, maxf(float(pc[3]), da + db + float(pc[3])))
		out[int(pc[0])] = [snappedf(da, 0.1), snappedf(db, 0.1), snappedf(total, 0.1)]
	return out


## Korsningar: punkter där tre eller fler vägändar (bilvägar) möts. Varje väg får sträckorna inom korsningen
## ({id: [[s0, s1], ...]}, m längs vägen), där osm_roads inte målar några linjer (de går annars rakt över korsningen).
static func _junctions(roads: Array) -> Dictionary:
	var deg := {} # Vector2i -> [antal vägändar, största halvbredd]
	for r in roads:
		if not String(r["c"]) in CAR and String(r["c"]) != "service":
			continue
		if r.has("br") or r.has("tu"):
			continue
		var rp: Array = r["pts"]
		for i in rp.size():
			var k := Vector2i(roundi(float(rp[i][0]) * 2.0), roundi(float(rp[i][1]) * 2.0))
			var e: Array = deg.get(k, [0, 0.0])
			e[0] = int(e[0]) + (1 if i == 0 or i == rp.size() - 1 else 2)
			e[1] = maxf(float(e[1]), float(r["w"]) * 0.5)
			deg[k] = e
	var out := {}
	for r in roads:
		if not String(r["c"]) in CAR or r.has("br") or r.has("tu"):
			continue
		var rp: Array = r["pts"]
		var runs: Array = []
		var s := 0.0
		var L := 0.0
		for i in range(1, rp.size()):
			L += Vector2(float(rp[i][0]), float(rp[i][1])).distance_to(Vector2(float(rp[i - 1][0]), float(rp[i - 1][1])))
		for i in rp.size():
			if i > 0:
				s += Vector2(float(rp[i][0]), float(rp[i][1])).distance_to(Vector2(float(rp[i - 1][0]), float(rp[i - 1][1])))
			var k := Vector2i(roundi(float(rp[i][0]) * 2.0), roundi(float(rp[i][1]) * 2.0))
			var e: Array = deg.get(k, [0, 0.0])
			if int(e[0]) >= 3:
				var rad := float(e[1]) * 1.2 + 3.0
				runs.append([maxf(0.0, s - rad), minf(L, s + rad)])
		if not runs.is_empty():
			# sträckor som nästan möts (dubbla körbanor: en korsning med flera noder) slås ihop
			var merged: Array = []
			for rn: Array in runs:
				if not merged.is_empty() and float(rn[0]) - float(merged[-1][1]) < 10.0:
					merged[-1][1] = maxf(float(merged[-1][1]), float(rn[1]))
				else:
					merged.append([float(rn[0]), float(rn[1])])
			for m: Array in merged:
				m[0] = snappedf(float(m[0]), 0.1)
				m[1] = snappedf(float(m[1]), 0.1)
			out[int(r["id"])] = merged
	return out


## Vägräcken: var längs motorvägar och riksvägar räcket (w/2 + 0,9 m ut åt vänster resp. höger) skulle stå på en
## annan väg (påfarter, korsningar, en parallell körbana tätt intill). {id: [[vänster sträckor], [höger sträckor]]}.
static func _rail_free(roads: Array, bridges: bool = false) -> Dictionary:
	var cell := 24.0
	var grid := {}
	for ri in roads.size():
		var r: Dictionary = roads[ri]
		if r.has("tu") or String(r["c"]) == "tree_row" or String(r["c"]).begins_with("b_"):
			continue
		# vägräcken: andra bilvägar på marken; broräcken: andra brobitar (alla slag)
		if bridges != r.has("br") or (not bridges and not String(r["c"]) in CAR):
			continue
		var rp: Array = r["pts"]
		for i in rp.size() - 1:
			var a := Vector2(float(rp[i][0]), float(rp[i][1]))
			var b := Vector2(float(rp[i + 1][0]), float(rp[i + 1][1]))
			var lo := Vector2i(floori(minf(a.x, b.x) / cell), floori(minf(a.y, b.y) / cell))
			var hi := Vector2i(floori(maxf(a.x, b.x) / cell), floori(maxf(a.y, b.y) / cell))
			for gx in range(lo.x, hi.x + 1):
				for gz in range(lo.y, hi.y + 1):
					var k := Vector2i(gx, gz)
					if not grid.has(k):
						grid[k] = []
					grid[k].append([a, b, float(r["w"]) * 0.5 + 0.3, ri, false, String(r["c"])])
	var out := {}
	for ri in roads.size():
		var r: Dictionary = roads[ri]
		if r.has("tu"):
			continue
		if bridges and not r.has("br"):
			continue
		if not bridges and (not String(r["c"]) in ["motorway", "motorway_link", "trunk", "trunk_link"] or r.has("br")):
			continue
		var rp: Array = r["pts"]
		var off := float(r["w"]) * 0.5 + (0.3 if bridges else 0.9)
		var sides: Array = []
		var any := false
		for sd in [1.0, -1.0]:
			var runs: Array = []
			var s := 0.0
			var run_s := -1.0
			for i in rp.size() - 1:
				var a := Vector2(float(rp[i][0]), float(rp[i][1]))
				var b := Vector2(float(rp[i + 1][0]), float(rp[i + 1][1]))
				var L := a.distance_to(b)
				if L < 0.01:
					continue
				var t := (b - a) / L
				var nrm: Vector2 = Vector2(-t.y, t.x) * float(sd)
				var steps := maxi(1, int(L / 2.0))
				for k in steps + 1:
					var q: Vector2 = a.lerp(b, float(k) / float(steps)) + nrm * off
					var hit := false
					for sg: Array in grid.get(Vector2i(floori(q.x / cell), floori(q.y / cell)), []):
						if int(sg[3]) == ri or bool(sg[4]):
							continue
						# den andra körbanan av samma väg (parallell, samma klass): där står mitträcket ändå
						if not bridges and String(sg[5]) == String(r["c"]) and absf(((sg[1] as Vector2) - (sg[0] as Vector2)).normalized().dot(t)) > 0.9:
							continue
						if Geometry2D.get_closest_point_to_segment(q, sg[0], sg[1]).distance_to(q) < float(sg[2]):
							hit = true
							break
					var sq := s + L * float(k) / float(steps)
					if hit and run_s < 0.0:
						run_s = sq - 2.0
					elif not hit and run_s >= 0.0:
						runs.append([snappedf(run_s, 0.1), snappedf(sq + 2.0, 0.1)])
						run_s = -1.0
				s += L
			if run_s >= 0.0:
				runs.append([snappedf(run_s, 0.1), snappedf(s + 2.0, 0.1)])
			any = any or not runs.is_empty()
			sides.append(runs)
		if any:
			out[int(r["id"])] = sides
	return out


## Torg (square/pedestrian-ytor) möbleras av Plaza; upptaget är träd, handplacerade saker, gatumöbler, lyktor,
## bilvägar och hus. Möbler och lyktor läggs i rutorna, träden i trees; uteserveringarna returneras som entiteter.
static func _furnish_plazas(d: Dictionary, p: Dictionary, pz: Dictionary, rng: Object, chunks: Dictionary, cm: float,
		gen: Dictionary, trees: Array, module: GDScript = Plaza, def_areas: Array = ["square", "pedestrian"]) -> Array:
	var cell := 4.0
	var occ := {} # Vector2i -> [[Vector2, r]]
	var mark := func(q: Vector2, r: float) -> void:
		var k := Vector2i(floori(q.x / cell), floori(q.y / cell))
		if not occ.has(k):
			occ[k] = []
		occ[k].append([q, r])
	for t in gen.get("trees", []) + trees:
		mark.call(Vector2(float(t[0]), float(t[1])), 2.0)
	for l in gen.get("lamps", []):
		mark.call(Vector2(float(l[0]), float(l[1])), 0.6)
	for pt0 in d.get("points", []):
		var pt: Dictionary = pt0
		var pq: Variant = pt.get("p", pt.get("q", null))
		if pq is Array:
			mark.call(Vector2(float(pq[0]), float(pq[1])), 4.0 if String(pt["k"]) == "fountain" else 1.5)
	for it0 in p.get("props", []):
		var at: Array = (it0 as Dictionary)["at"]
		var fp: Variant = (it0 as Dictionary).get("data", {}).get("length_m", 6.0)
		mark.call(Vector2(float(at[0]), float(at[1])), float(fp) * 0.5 + 2.0)
	var cafes: Array = []
	var kinds: Array = pz.get("areas", def_areas)
	for a0 in d.get("areas", []):
		var a: Dictionary = a0
		if not String(a["c"]) in kinds:
			continue
		var pts: Array = a["pts"]
		var bb := Rect2(Vector2(float(pts[0][0]), float(pts[0][1])), Vector2.ZERO)
		for q in pts:
			bb = bb.expand(Vector2(float(q[0]), float(q[1])))
		var near := bb.grow(12.0)
		var segs: Array = [] # [a, b, halvbredd]
		for r in d.get("roads", []):
			if not String(r["c"]) in CAR or r.has("br") or r.has("tu"):
				continue
			var rp: Array = r["pts"]
			for i in rp.size() - 1:
				var s0 := Vector2(float(rp[i][0]), float(rp[i][1]))
				var s1 := Vector2(float(rp[i + 1][0]), float(rp[i + 1][1]))
				if near.has_point(s0) or near.has_point(s1):
					segs.append([s0, s1, float(r["w"]) * 0.5 + 1.0])
		var houses: Array = []
		for b in d.get("buildings", []):
			var bc := _centroid(b["pts"])
			if near.grow(60.0).has_point(bc):
				var hp := PackedVector2Array()
				for q in b["pts"]:
					hp.append(Vector2(float(q[0]), float(q[1])))
				houses.append(hp)
		var blocked := func(q: Vector2, r: float) -> bool:
			var k0 := Vector2i(floori(q.x / cell), floori(q.y / cell))
			var reach := int(ceil((r + 4.0) / cell))
			for dx in range(-reach, reach + 1):
				for dz in range(-reach, reach + 1):
					for o: Array in occ.get(k0 + Vector2i(dx, dz), []):
						if (o[0] as Vector2).distance_to(q) < r + float(o[1]):
							return true
			for sg: Array in segs:
				if Geometry2D.get_closest_point_to_segment(q, sg[0], sg[1]).distance_to(q) < float(sg[2]) + r:
					return true
			for hp: PackedVector2Array in houses:
				for o2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
					if Geometry2D.is_point_in_polygon(q + o2, hp):
						return true
			return false
		var res: Dictionary = module.furnish(pts, int(a.get("id", 0)) % 2147483647, rng, blocked, pz)
		for f in res["f"]:
			_put(chunks, Vector2(float(f[1]), float(f[2])), cm, "f", f)
		for l in res["lamps"]:
			_put(chunks, Vector2(float(l[0]), float(l[1])), cm, "l", l)
		for t in res["trees"]:
			trees.append(t)
			mark.call(Vector2(float(t[0]), float(t[1])), 2.0)
		cafes.append_array(res["cafes"])
	return cafes


## Kanter (1/0 per kant) som är verklig strand: en punkt strax utanför kantens mitt ligger inte i någon vattenyta
## (OSM delar ofta en å i flera ytor som möts: där ska det inte bli kaj mitt i vattnet).
static func _shore_edges(pts: Array, polys: Array) -> Array:
	var out: Array = []
	var sg := 1.0 if _area(pts) > 0.0 else -1.0
	for i in pts.size():
		var a := Vector2(float(pts[i][0]), float(pts[i][1]))
		var b := Vector2(float(pts[(i + 1) % pts.size()][0]), float(pts[(i + 1) % pts.size()][1]))
		var d := (b - a).normalized()
		var probe := (a + b) * 0.5 + Vector2(d.y, -d.x) * sg * 1.5 # utåt
		var wet := false
		for pg in polys:
			if Geometry2D.is_point_in_polygon(probe, pg):
				wet = true
				break
		out.append(0 if wet else 1)
	return out


## Delarna av linjen (punkter tätade var 5:e meter) som ligger utanför alla polygonerna, som egna linjer.
static func _outside_runs(pts: Array, polys: Array) -> Array:
	if polys.is_empty():
		return [pts]
	var runs: Array = []
	var cur: Array = []
	for i in pts.size():
		var a := Vector2(float(pts[i][0]), float(pts[i][1]))
		var seg: Array = [a]
		if i + 1 < pts.size():
			var b := Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))
			var n := maxi(1, int(a.distance_to(b) / 5.0))
			for k in range(1, n):
				seg.append(a.lerp(b, float(k) / float(n)))
		for q: Vector2 in seg:
			var wet := false
			for pg in polys:
				if Geometry2D.is_point_in_polygon(q, pg):
					wet = true
					break
			if wet:
				if cur.size() >= 2:
					runs.append(cur)
				cur = []
			else:
				cur.append([q.x, q.y])
	if cur.size() >= 2:
		runs.append(cur)
	return runs


## Punkter tätare än step (drape: vägen följer marken mellan kartans glesa punkter).
static func _densify(pts: Array, step: float) -> Array:
	var out: Array = []
	for i in pts.size():
		var b := Vector2(float(pts[i][0]), float(pts[i][1]))
		if i > 0:
			var a := Vector2(float(pts[i - 1][0]), float(pts[i - 1][1]))
			var n := int(a.distance_to(b) / step)
			for k in range(1, n + 1):
				var q := a.lerp(b, float(k) / float(n + 1))
				out.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01)])
		out.append(pts[i])
	return out


static func _put(chunks: Dictionary, c: Vector2, cm: float, k: String, v: Variant) -> void:
	var key := Vector2i(int(floor(c.x / cm)), int(floor(c.y / cm)))
	if not chunks.has(key):
		chunks[key] = {}
	if not chunks[key].has(k):
		chunks[key][k] = []
	chunks[key][k].append(v)


## Linjen förskjuten d meter åt höger (x öster, z söder), med medelnormal i hörnen.
static func _offset(pts: Array, d: float) -> Array:
	var out: Array = []
	var n := pts.size()
	for i in n:
		var a := Vector2(float(pts[maxi(i - 1, 0)][0]), float(pts[maxi(i - 1, 0)][1]))
		var b := Vector2(float(pts[mini(i + 1, n - 1)][0]), float(pts[mini(i + 1, n - 1)][1]))
		var t := (b - a).normalized()
		var q := Vector2(float(pts[i][0]), float(pts[i][1])) + Vector2(-t.y, t.x) * d
		out.append([q.x, q.y])
	return out


static func _area(pts: Array) -> float:
	var a := 0.0
	for i in pts.size():
		var q0: Array = pts[i]
		var q1: Array = pts[(i + 1) % pts.size()]
		a += float(q0[0]) * float(q1[1]) - float(q1[0]) * float(q0[1])
	return a * 0.5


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


static func _flat(pts: Array) -> Array:
	var f: Array = []
	for q in pts:
		f.append(snappedf(float(q[0]), 0.01))
		f.append(snappedf(float(q[1]), 0.01))
	return f
