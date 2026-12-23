extends RefCounted
## Byggd miljö i världskontexten: väggar (kollision), gångbara ytor (golv, trappor),
## hål i terrängen (källare) och rum (namngivna platser med typ och våning).
## Allt är axelparallellt i världens xz-plan; höjder är absoluta (meter).
## Generatorer fyller i, spelare/kamera/aktörer/regler/ljud läser.

const CELL := 4.0

var walls: Array = []      # {"a": Vector2, "b": Vector2, "y0", "y1", "t", "owner"}
var walks: Array = []      # {"rect": Rect2, "y0", "y1", "axis": "" | "x" | "z", "owner"}  (ramp: y0 vid låg kant, y1 vid hög)
var holes: Array = []      # Rect2: terrängen ritas inte och är inte gångbar här
var rooms: Array = []      # {"id", "rect": Rect2, "y", "h", "type", "floor_mat", "owner", ...}
var buildings := {}        # lager-id -> upplöst byggnad (väggbitar, öppningar, golv, tak) för presentationen
var _wall_grid := {}


func add_wall(a: Vector2, b: Vector2, y0: float, y1: float, t: float, owner: String) -> void:
	var w := {"a": a, "b": b, "y0": y0, "y1": y1, "t": t, "owner": owner}
	var i := walls.size()
	walls.append(w)
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * (t + 1.0)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * (t + 1.0)
	for gx in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
		for gz in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
			var k := Vector2i(gx, gz)
			if not _wall_grid.has(k):
				_wall_grid[k] = []
			_wall_grid[k].append(i)


func add_walk(rect: Rect2, y0: float, y1: float, axis: String, owner: String) -> void:
	walks.append({"rect": rect, "y0": y0, "y1": y1, "axis": axis, "owner": owner})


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
func push_out(p: Vector2, y: float, r: float, body_h: float = 1.6) -> Vector2:
	var k := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	var ids: Array = _wall_grid.get(k, [])
	for it in 2:
		for i in ids:
			var w: Dictionary = walls[i]
			if w["y1"] < y + 0.3 or w["y0"] > y + body_h:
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
					d = Vector2(-ab.y, ab.x).normalized()
					dl = 1e-4
				p = c + d / dl * lim
	return p


## Fri sikt längs en sträcka (för kamera och ljud), höjd y.
func blocked_line(a: Vector2, b: Vector2, y: float) -> bool:
	var n := int(ceilf(a.distance_to(b) / 0.4))
	for s in range(1, n):
		var p := a.lerp(b, float(s) / n)
		if push_out(p, y - 1.0, 0.05, 2.0) != p:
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


func room(id: String) -> Dictionary:
	for r in rooms:
		if r["id"] == id:
			return r
	return {}
