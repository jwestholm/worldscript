extends RefCounted
## Byggd miljö i världskontexten: väggar (kollision), gångbara ytor (golv, trappor),
## hål i terrängen (källare) och rum (namngivna platser med typ och våning).
## Allt är axelparallellt i världens xz-plan; höjder är absoluta (meter).
## Generatorer fyller i, spelare/kamera/aktörer/regler/ljud läser.

const CELL := 4.0

var walls: Array = []      # {"a": Vector2, "b": Vector2, "y0", "y1", "t", "owner", "mat"} (mat: väggens material för skott, "" = stoppar allt)
var walks: Array = []      # {"rect": Rect2, "y0", "y1", "axis": "" | "x" | "z", "owner"}  (ramp: y0 vid låg kant, y1 vid hög)
var holes: Array = []      # Rect2: terrängen ritas inte och är inte gångbar här
var rooms: Array = []      # {"id", "rect": Rect2, "y", "h", "type", "floor_mat", "owner", ...}
var doors: Array = []      # rörliga dörrblad: {"id", "hinge", "u" (stängd riktning), "n" (öppningssida), "w", "y0", "y1", "theta", "min", "max", "vel", "fixed"}
var sliding_doors: Array[Dictionary] = [] # varje post styr båda bladen i en öppning
var buildings := {}        # lager-id -> upplöst byggnad (väggbitar, öppningar, golv, tak) för presentationen
var ceilings := {}         # nyckel -> {"rect": Rect2, "y0": golv, "y1": högsta tak, "at": Callable(x, z) -> takytans höjd}
                           # (presentationen ritar taken och lägger in sin form här; ceiling_at frågar)
var slopes: Array[Dictionary] = [] # rum med snedtak, även innan presentationen byggs
var _wall_grid := {}


## furniture: hindret runt en möbel (för att gå), inte en del av byggnaden; fysiken bygger egna former för möbler.
## mat: väggens material för skott (break_materials.json: concrete, brick, stud ...); "" = byggnaden stoppar allt.
func add_wall(a: Vector2, b: Vector2, y0: float, y1: float, t: float, owner: String, furniture: bool = false, mat: String = "") -> void:
	var w := {"a": a, "b": b, "y0": y0, "y1": y1, "t": t, "owner": owner, "furniture": furniture, "mat": mat}
	var i := walls.size()
	walls.append(w)
	_grid_add(i)
	_nav_cache.clear()


## Väggen som punkten sitter i (inom väggens tjocklek plus marg, mellan y0 och y1): väggens post eller {}.
func wall_at(p: Vector3, marg: float = 0.03) -> Dictionary:
	var q := Vector2(p.x, p.z)
	var k := Vector2i(floori(q.x / CELL), floori(q.y / CELL))
	var best := {}
	var best_d := INF
	for i: int in _wall_grid.get(k, []):
		var w: Dictionary = walls[i]
		if bool(w.get("furniture", false)) or p.y < float(w["y0"]) - marg or p.y > float(w["y1"]) + marg:
			continue
		var c := Geometry2D.get_closest_point_to_segment(q, w["a"], w["b"])
		var d := c.distance_to(q)
		if d <= float(w["t"]) * 0.5 + marg and d < best_d:
			best = w
			best_d = d
	return best


func _grid_add(i: int) -> void:
	var w: Dictionary = walls[i]
	var a: Vector2 = w["a"]
	var b: Vector2 = w["b"]
	var t: float = w["t"]
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * (t + 1.0)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * (t + 1.0)
	for gx in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
		for gz in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
			var k := Vector2i(gx, gz)
			if not _wall_grid.has(k):
				_wall_grid[k] = []
			if not (i in _wall_grid[k]):
				_wall_grid[k].append(i)


## Flyttar väggarna som en ägare har (en möbel som glider eller välter): xf i planet.
## Gamla rutnätsceller behåller index (ofarligt: push_out läser väggens aktuella läge).
func move_owner(owner: String, xf: Transform2D, lift: float = 0.0, lift_base: bool = false) -> void:
	for i in walls.size():
		var w: Dictionary = walls[i]
		if w["owner"] != owner:
			continue
		w["a"] = xf * (w["a"] as Vector2)
		w["b"] = xf * (w["b"] as Vector2)
		if lift_base:
			w["y0"] = float(w["y0"]) + lift
		w["y1"] = float(w["y1"]) + lift
		_grid_add(i)
		_nav_cache.clear()


func add_walk(rect: Rect2, y0: float, y1: float, axis: String, owner: String, polygon: PackedVector2Array = PackedVector2Array(), thickness: float = 0.0) -> void:
	var walk := {"rect": rect, "y0": y0, "y1": y1, "axis": axis, "owner": owner}
	if not polygon.is_empty():
		walk["polygon"] = polygon
	if thickness > 0.0:
		walk["thickness"] = thickness
	walks.append(walk)


func add_hole(rect: Rect2) -> void:
	holes.append(rect)


func add_room(r: Dictionary) -> void:
	rooms.append(r)


func in_hole(x: float, z: float) -> bool:
	for h in holes:
		if (h as Rect2).has_point(Vector2(x, z)):
			return true
	return false


## Höjden på en gångbar yta i punkten, eller NAN.
static func walk_height(w: Dictionary, x: float, z: float) -> float:
	var r: Rect2 = w["rect"]
	if not r.has_point(Vector2(x, z)):
		return NAN
	if w.has("polygon") and not Geometry2D.is_point_in_polygon(Vector2(x, z), w["polygon"]):
		return NAN
	return walk_plane_height(w, x, z)


## Planets höjd även på rektangelns slutkanter, för geometri och fysik.
static func walk_plane_height(w: Dictionary, x: float, z: float) -> float:
	var r: Rect2 = w["rect"]
	match w["axis"]:
		"x":
			return lerpf(w["y0"], w["y1"], (x - r.position.x) / r.size.x)
		"-x":
			return lerpf(w["y1"], w["y0"], (x - r.position.x) / r.size.x)
		"z":
			return lerpf(w["y0"], w["y1"], (z - r.position.y) / r.size.y)
		"-z":
			return lerpf(w["y1"], w["y0"], (z - r.position.y) / r.size.y)
	return w["y0"]


## Högsta gångbara yta under (y_ref + step). terrain_h = NAN om terrängen saknas här.
func ground(x: float, z: float, y_ref: float, terrain_h: float, step: float = 0.65) -> float:
	var best := -INF
	if not is_nan(terrain_h) and terrain_h <= y_ref + step:
		best = terrain_h
	for w in walks:
		var h := walk_height(w, x, z)
		if not is_nan(h) and h <= y_ref + step and h > best:
			best = h
	if best == -INF:
		# under allt: närmaste yta ovanför (t.ex. kamera som hamnat under golvet)
		var up := INF
		if not is_nan(terrain_h):
			up = terrain_h
		for w in walks:
			var h2 := walk_height(w, x, z)
			if not is_nan(h2):
				up = minf(up, h2)
		return up if up != INF else 0.0
	return best


## Skjuter ut en punkt (fötternas höjd y) från väggar som överlappar kroppens höjd.
## min_t: väggar tunnare än så räknas inte (möblernas kollisionslådor, t 0.05)
func push_out(p: Vector2, y: float, r: float, body_h: float = 1.6, min_t: float = 0.0) -> Vector2:
	var k := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	var ids: Array = _wall_grid.get(k, [])
	var low := y + 0.3
	var high := y + body_h
	for iteration: int in 2:
		var start := p
		for i: int in ids:
			var w: Dictionary = walls[i]
			if w["y1"] < low or w["y0"] > high or float(w["t"]) < min_t:
				continue
			var a: Vector2 = w["a"]
			var b: Vector2 = w["b"]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			var c := a + ab * t
			var d := p - c
			var lim: float = float(w["t"]) * 0.5 + r
			var dl := d.length()
			if dl < lim:
				if dl < 1e-4:
					# exakt på linjen: ut åt väggens normal (d är då redan en enhetsvektor)
					d = Vector2(-ab.y, ab.x).normalized()
					dl = 1.0
				p = c + d / dl * lim
		# Samma punkt ger samma svar i nästa pass. De flesta siktprov
		# står redan fria, så den andra genomgången behövs bara efter en knuff.
		if p == start:
			break
	return p


## Skymd sikt mellan två punkter i 3D: väggar som skär linjen i linjens egen höjd (genom en dörröppning
## men inte genom överstycket). Möbler (tunna kollisionslådor, t < min_t) skymmer inte.
func sight_blocked(a: Vector3, b: Vector3, min_t: float = 0.08) -> bool:
	var n := int(ceilf(Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) / 0.25))
	for k in range(1, n):
		var q := a.lerp(b, float(k) / n)
		var p := Vector2(q.x, q.z)
		var ids: Array = _wall_grid.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), [])
		for i in ids:
			var w: Dictionary = walls[i]
			if float(w["t"]) < min_t or q.y < float(w["y0"]) or q.y > float(w["y1"]):
				continue
			var wa: Vector2 = w["a"]
			var ab: Vector2 = (w["b"] as Vector2) - wa
			var t := clampf((p - wa).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			if p.distance_to(wa + ab * t) < float(w["t"]) * 0.5:
				return true
	return false


## Fri sikt längs en sträcka (för kamera och ljud), höjd y.
## min_t: tunnare väggar (möbler) skymmer inte
func blocked_line(a: Vector2, b: Vector2, y: float, span: float = 2.0, min_t: float = 0.0) -> bool:
	var n := int(ceilf(a.distance_to(b) / 0.4))
	for s in range(1, n):
		var p := a.lerp(b, float(s) / n)
		# väggar som når höjdbandet [y - span/2, y + span/2]
		if push_out(p, y - span * 0.5 - 0.3, 0.05, span, min_t) != p:
			return true
	return false


## Rummet där punkten (fötter vid y) är, eller {}.
func room_at(x: float, z: float, y: float) -> Dictionary:
	var best := {}
	for r in rooms:
		if (r["rect"] as Rect2).has_point(Vector2(x, z)) and y >= float(r["y"]) - 0.7 and y < float(r["y"]) + float(r["h"]) - 0.2:
			if best.is_empty() or (r["rect"] as Rect2).get_area() < (best["rect"] as Rect2).get_area():
				best = r
	return best


## Takytans höjd ovanför (x, z) för den som står på höjden y: formen som presentationen lagt in (valv,
## undertak), annars rummets tak. INF om det inte finns något tak där.
static func slope_height(slope: Dictionary, p: Vector2) -> float:
	return float(slope["flat_y"]) if slope_is_flat(slope, p) else slope_base_height(slope, p)


static func slope_is_flat(slope: Dictionary, p: Vector2) -> bool:
	for area: Rect2 in slope.get("flat_areas", []):
		if area.has_point(p):
			return true
	return false


static func slope_base_height(slope: Dictionary, p: Vector2) -> float:
	var cross := p.y if slope["ridge_x"] else p.x
	var inward := minf(cross - float(slope["lo"]), float(slope["hi"]) - cross)
	return lerpf(slope["knee"], slope["top"], clampf(inward / float(slope["run"]), 0.0, 1.0))


## Höjdgräns för huvudet i ett rum med snedtak.
func slope_ceiling_at(p: Vector2, feet: float) -> float:
	for room: Dictionary in slopes:
		var y: float = room["y"]
		if feet >= y - 0.45 and feet < y + 0.6 and (room["rect"] as Rect2).has_point(p):
			return slope_height(room["slope"], p)
	return INF


func ceiling_at(x: float, z: float, y: float) -> float:
	var sloped := slope_ceiling_at(Vector2(x, z), y)
	if not is_inf(sloped):
		return sloped
	var p := Vector2(x, z)
	for c in ceilings.values():
		if (c["rect"] as Rect2).has_point(p) and y >= float(c["y0"]) - 0.7 and y < float(c["y1"]) - 0.2:
			return float((c["at"] as Callable).call(x, z))
	var r := room_at(x, z, y)
	return float(r["y"]) + float(r["h"]) if not r.is_empty() else INF


## Som room_at, men en punkt i en dörröppning (i väggen mellan två rum) räknas till det närmaste rummet
## inom slack meter: för "är man inne" (dimma, kyla, rädsla), inte för var saker står.
func room_near(x: float, z: float, y: float, slack: float = 0.4) -> Dictionary:
	var r0 := room_at(x, z, y)
	if not r0.is_empty():
		return r0
	var best := {}
	var bd := slack
	var p := Vector2(x, z)
	for r in rooms:
		if y < float(r["y"]) - 0.7 or y >= float(r["y"]) + float(r["h"]) - 0.2:
			continue
		var rc: Rect2 = r["rect"]
		var q := Vector2(clampf(x, rc.position.x, rc.end.x), clampf(z, rc.position.y, rc.end.y))
		var d := q.distance_to(p)
		if d < bd:
			bd = d
			best = r
	return best


func room(id: String) -> Dictionary:
	for r in rooms:
		if r["id"] == id:
			return r
	return {}


# ---------- rörliga dörrar ----------

func add_door(d: Dictionary) -> void:
	doors.append(d)


func add_sliding_door(d: Dictionary) -> void:
	d["hold"] = 2.0 if float(d["open"]) == 1.0 else 0.0
	sliding_doors.append(d)
	_nav_cache.clear()


## Bladens mitt i dörrens lokala koordinater. De löper längs väggens utsida.
static func sliding_leaf_x(width: float, opened: float, leaf: int) -> float:
	return (-1.0 if leaf == 0 else 1.0) * width * (0.25 + 0.5 * opened)


static func sliding_leaf_z(wall_t: float) -> float:
	return wall_t * 0.5 + 0.035


## Uppdaterar avkänningen från kamerans och aktörernas världspunkter.
## Returnerar läget för varje dörr som börjar öppnas denna bild.
func step_sliding_doors(dt: float, points: PackedVector3Array) -> Array[Vector3]:
	var opening: Array[Vector3] = []
	for d in sliding_doors:
		if d["fixed"]:
			continue
		var at: Vector2 = d["at"]
		var y0: float = d["y0"]
		var y1: float = d["y1"]
		var near := false
		for p in points:
			if p.y >= y0 - 0.3 and p.y <= y1 + 0.2 and at.distance_squared_to(Vector2(p.x, p.z)) <= 2.5 * 2.5:
				near = true
				break
		var opened: float = d["open"]
		if near and float(d["hold"]) <= 0.0 and opened < 1.0:
			opening.append(Vector3(at.x, y1 + 0.08, at.y))
		d["hold"] = 2.0 if near else maxf(0.0, float(d["hold"]) - dt)
		var target := 1.0 if float(d["hold"]) > 0.0 else 0.0
		d["open"] = move_toward(opened, target, dt * (2.5 if target > opened else 1.6))
	return opening


## Närmaste punkt på något av de två bladen (i markplanet).
static func _sliding_leaf_point(d: Dictionary, p: Vector2) -> Vector2:
	var axis: Vector2 = d["axis"]
	var width: float = d["w"]
	var normal := Vector2(-axis.y, axis.x)
	var center: Vector2 = d["at"] + normal * float(d["offset"])
	var x := (p - center).dot(axis)
	var leaf_x := sliding_leaf_x(width, float(d["open"]), 0 if x < 0.0 else 1)
	return center + axis * clampf(x, leaf_x - width * 0.25, leaf_x + width * 0.25)


static func leaf_dir(d: Dictionary) -> Vector2:
	var th: float = d["theta"]
	return (d["u"] as Vector2) * cos(th) + (d["n"] as Vector2) * sin(th)


## Kroppen (p, radie r, fötter y) knuffar dörrblad. Bladen viker undan; i ändläget, eller om bladet sitter fast,
## stoppar de kroppen. Returnerar den nya positionen. dt för bladens fart (knarr, tröghet).
func push_doors(p: Vector2, y: float, r: float, dt: float, block := true) -> Vector2:
	for d in doors:
		if y + 1.6 < float(d["y0"]) or y > float(d["y1"]):
			continue
		var h: Vector2 = d["hinge"]
		var rel := p - h
		var rho := rel.length()
		var w: float = d["w"]
		if rho > w + r + 0.05:
			continue
		var l := leaf_dir(d)
		var lp := Vector2(-l.y, l.x)
		var nrm: Vector2 = d["n"]
		var u: Vector2 = d["u"]
		# lp ska peka åt det håll bladet rör sig när theta ökar
		var ahead := u * -sin(float(d["theta"])) + nrm * cos(float(d["theta"]))
		if lp.dot(ahead) < 0.0:
			lp = -lp
		var along := rel.dot(l)
		var perp := rel.dot(lp)
		if along < -r or along > w + r or absf(perp) >= r:
			continue
		var th0: float = d["theta"]
		# ett blad som manuset styr (turens titta-in) knuffas inte, men det stänger fortfarande vägen (nedan)
		var held: bool = Time.get_ticks_msec() - int(d.get("held_ms", -100000)) < 400
		# stängt blad och kroppen på öppningssidan: man drar upp dörren mot sig (annars kunde man bli instängd)
		if not d["fixed"] and not held and th0 <= float(d["min"]) + 0.08 and rel.dot(nrm) > 0.05 and along > 0.15 and float(d.get("pull", 0.0)) <= 0.0:
			d["pull"] = 1.0
			# fart som räcker hela vägen upp (~80°) med dämpningen 2,2 i step_doors; 1,6 gav bara 42° och man gick in i bladet
			d["vel"] = maxf(float(d["vel"]), 2.2 * minf(1.4, float(d["max"]) - float(d["min"])))
		if not d["fixed"] and not held and rho > r * 1.05 and along > 0.15 and float(d.get("pull", 0.0)) <= 0.0:
			var phi := atan2(rel.dot(nrm), rel.dot(u))
			var off := asin(clampf(r / rho, 0.0, 1.0))
			var want: float = phi - off if perp > 0.0 else phi + off
			var th := clampf(want, float(d["min"]), float(d["max"]))
			# bara framåt i den riktning kroppen trycker
			# en knuff i förväg (block = false) öppnar bara, stänger aldrig: annars knuffade turen igen dörrar som
			# öppnas mot den och fastnade framför bladet
			var fwd: bool = (perp > 0.0 and th < th0) or (perp < 0.0 and th > th0)
			if fwd and (block or th > th0):
				d["theta"] = th
				d["vel"] = lerpf(float(d["vel"]), (th - th0) / maxf(dt, 0.001), 0.6)
				d["pushed"] = true # kroppen styr bladet den här bilden: ingen tröghet förrän den släpper
		if not block:
			continue
		# kvar i bladet (ändläge, fast blad, nära gångjärnet): skjut ut kroppen
		l = leaf_dir(d)
		var a2 := h
		var b2 := h + l * w
		var q := Geometry2D.get_closest_point_to_segment(p, a2, b2)
		var dd := p.distance_to(q)
		if dd < r:
			var away := (p - q).normalized() if dd > 1e-4 else Vector2(-l.y, l.x)
			p = q + away * r
	if block:
		for d in sliding_doors:
			if y + 1.6 < float(d["y0"]) or y > float(d["y1"]):
				continue
			var q := _sliding_leaf_point(d, p)
			var dd := p.distance_to(q)
			var limit := r + 0.022
			if dd < limit:
				var axis: Vector2 = d["axis"]
				var away := (p - q) / dd if dd > 1e-4 else Vector2(-axis.y, axis.x)
				p = q + away * limit
	return p


## Tröghet och dämpning. Returnerar dörrar som rör sig fort (för knarr): [[id, gångjärn, fart, golv-y]].
func step_doors(dt: float) -> Array:
	var moving: Array = []
	for d in doors:
		if d["fixed"]:
			continue
		if float(d.get("pull", 0.0)) > 0.0:
			d["pull"] = float(d["pull"]) - dt
		if d.get("pushed", false):
			d["pushed"] = false
			continue
		var v: float = d["vel"]
		if absf(v) < 0.005:
			d["vel"] = 0.0
			continue
		var th: float = float(d["theta"]) + v * dt
		if th > float(d["max"]) or th < float(d["min"]):
			th = clampf(th, float(d["min"]), float(d["max"]))
			v = -v * 0.25 # studs mot väggen eller karmen
		v *= exp(-dt * 2.2)
		d["theta"] = th
		d["vel"] = v
		if absf(v) > 0.25:
			moving.append([d["id"], d["hinge"], absf(v), d["y0"]])
	return moving


## En knuff (spöke, drag): ändrar farten.
func nudge_door(i: int, vel: float) -> void:
	if i >= 0 and i < doors.size() and not doors[i]["fixed"]:
		doors[i]["vel"] = float(doors[i]["vel"]) + vel


# ---------- vägplanering ----------
# Ett rutnät (NAV_CELL m) över golven: en ruta är fri om en kropp med radien r får plats (väggar, möbler,
# fasta dörrblad) och golvet är gångbart på samma nivå. A* mellan två punkter på samma våning, sedan
# raka sträckor där det går fritt (snörning). För turer, aktörer och spöken.

const NAV_CELL := 0.2
var _nav_cache := {} # Vector3i(ix, iz, nivå) -> bool fri (per radie: nyckel i _nav_r)
var _nav_r := -1.0


func nav_free(p: Vector2, y: float, r: float) -> bool:
	if r != _nav_r:
		_nav_cache.clear()
		_nav_r = r
	var k := Vector3i(floori(p.x / NAV_CELL), floori(p.y / NAV_CELL), roundi(y * 2.0))
	if _nav_cache.has(k):
		return _nav_cache[k]
	var c := (Vector2(k.x, k.y) + Vector2(0.5, 0.5)) * NAV_CELL
	var ok := push_out(c, y, r, 1.5).distance_to(c) < 0.01 and not _fixed_leaf_near(c, y, r)
	if ok:
		# golv på samma nivå: fritt; bara golv på andra nivåer (trapphål, schakt): hinder; inget golv: mark ute
		var any := false
		var same := false
		for w in walks:
			var h := walk_height(w, c.x, c.y)
			if not is_nan(h):
				any = true
				if absf(h - y) < 0.35:
					same = true
					break
		ok = same or not any
	_nav_cache[k] = ok
	return ok


## Ett dörrblad som inte rör sig (fallet, hänger, uppställt mot väggen) är ett hinder.
func _fixed_leaf_near(p: Vector2, y: float, r: float) -> bool:
	for d in doors:
		if not d["fixed"] or y + 1.6 < float(d["y0"]) or y > float(d["y1"]):
			continue
		var h: Vector2 = d["hinge"]
		if p.distance_to(h) > float(d["w"]) + r + 0.1:
			continue
		var q := Geometry2D.get_closest_point_to_segment(p, h, h + leaf_dir(d) * float(d["w"]))
		if p.distance_to(q) < r:
			return true
	for d in sliding_doors:
		if d["fixed"] and y + 1.6 >= float(d["y0"]) and y <= float(d["y1"]):
			if p.distance_to(_sliding_leaf_point(d, p)) < r + 0.022:
				return true
	return false


## Fri väg för en kropp med radien r längs sträckan a-b (fötter y)?
func nav_line(a: Vector2, b: Vector2, y: float, r: float) -> bool:
	var n := maxi(1, int(ceilf(a.distance_to(b) / (NAV_CELL * 0.5))))
	for s in n + 1:
		if not nav_free(a.lerp(b, float(s) / n), y, r):
			return false
	return true


## Väg från a till b (fötter, samma våning) runt hinder. Returnerar punkter (utan a, med b), eller [b] om
## sträckan redan är fri, eller [] om ingen väg hittas inom området (a, b) + margin.
func find_path(a: Vector3, b: Vector3, r: float, margin: float = 3.0) -> Array:
	var y := a.y
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	if nav_line(a2, b2, y, r):
		return [b]
	var lo := Vector2(minf(a2.x, b2.x), minf(a2.y, b2.y)) - Vector2.ONE * margin
	var hi := Vector2(maxf(a2.x, b2.x), maxf(a2.y, b2.y)) + Vector2.ONE * margin
	# ett orimligt stort sökområde (punkter långt isär: fel i indata) planeras inte: rutnätet blir för stort
	if (hi - lo).x * (hi - lo).y > 120.0 * 120.0:
		push_warning("find_path: för stort område %s - %s" % [a2, b2])
		return []
	var cen := func(i: Vector2i) -> Vector2: return (Vector2(i) + Vector2(0.5, 0.5)) * NAV_CELL
	# start och mål i en upptagen ruta (tätt intill ett hinder): börja från närmaste fria
	var ia := _nav_nearest(a2, y, r)
	var ib := _nav_nearest(b2, y, r)
	# start och mål kan ligga i en upptagen ruta (nära en vägg): de räknas som fria
	var open := {ia: 0.0}
	var came := {}
	var gs := {ia: 0.0}
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var found := false
	var guard := 0
	while not open.is_empty() and guard < 40000:
		guard += 1
		var cur: Vector2i = open.keys()[0]
		var bf: float = open[cur]
		for k in open:
			if float(open[k]) < bf:
				bf = open[k]
				cur = k
		open.erase(cur)
		if cur == ib:
			found = true
			break
		for dv in dirs:
			var nb: Vector2i = cur + dv
			var c: Vector2 = cen.call(nb)
			if c.x < lo.x or c.y < lo.y or c.x > hi.x or c.y > hi.y:
				continue
			if not nav_free(c, y, r):
				continue
			if dv.x != 0 and dv.y != 0 and (not nav_free(cen.call(cur + Vector2i(dv.x, 0)), y, r) or not nav_free(cen.call(cur + Vector2i(0, dv.y)), y, r)):
				continue
			var ng: float = float(gs[cur]) + (1.4142 if dv.x != 0 and dv.y != 0 else 1.0)
			if ng < float(gs.get(nb, INF)):
				gs[nb] = ng
				came[nb] = cur
				open[nb] = ng + Vector2(nb - ib).length()
	if not found:
		return []
	var cells: Array = [ib]
	while cells[-1] != ia:
		cells.append(came[cells[-1]])
	cells.reverse()
	# snörning: från varje punkt så långt fram som det går fritt
	var pts: Array = [a2]
	var i := 0
	while i < cells.size() - 1:
		var j := cells.size() - 1
		while j > i + 1 and not nav_line(pts[-1], cen.call(cells[j]) if j < cells.size() - 1 else b2, y, r):
			j -= 1
		pts.append(cen.call(cells[j]) if j < cells.size() - 1 else b2)
		i = j
	var out: Array = []
	var start_cell: Vector2 = cen.call(ia)
	if start_cell.distance_to(a2) > NAV_CELL:
		out.append(Vector3(start_cell.x, y, start_cell.y))
	for k2 in range(1, pts.size()):
		var q: Vector2 = pts[k2]
		out.append(Vector3(q.x, y, q.y))
	return out


func _nav_nearest(p: Vector2, y: float, r: float) -> Vector2i:
	var i0 := Vector2i(floori(p.x / NAV_CELL), floori(p.y / NAV_CELL))
	if nav_free((Vector2(i0) + Vector2(0.5, 0.5)) * NAV_CELL, y, r):
		return i0
	for ring in range(1, 6):
		var best := Vector2i(-99999, 0)
		var bd := INF
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var c := (Vector2(i0 + Vector2i(dx, dz)) + Vector2(0.5, 0.5)) * NAV_CELL
				if nav_free(c, y, r) and c.distance_to(p) < bd:
					bd = c.distance_to(p)
					best = i0 + Vector2i(dx, dz)
		if bd < INF:
			return best
	return i0


## Skymmer något dörrblad sträckan a-b (vid höjden y)?
func leaf_blocks(a: Vector2, b: Vector2, y: float) -> bool:
	for d in doors:
		if y < float(d["y0"]) or y > float(d["y1"]):
			continue
		var h: Vector2 = d["hinge"]
		if Geometry2D.segment_intersects_segment(a, b, h, h + leaf_dir(d) * float(d["w"])) != null:
			return true
	return false
