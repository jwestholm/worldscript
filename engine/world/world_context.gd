extends RefCounted
## Världskontexten: det gemensamma som lagren bygger upp och läser.
## - höjd: en grundterräng + höjdmodifierare (stig sänks, gård planas ut ...)
## - reserverade ytor: senare lager undviker tidigare lagers vägar, gårdar, hus
## - ankare (namngivna platser), rutter (namngivna linjer), ytor (stig/väg för marken)
## - fält: namngivna skalärfält (t.ex. "canopy", "ground_variation")
## Allt namnges med lagrens ID från världsdokumentet.

const Polyline = preload("res://engine/world/polyline.gd")
const Rng = preload("res://engine/core/rng.gd")
const Structure = preload("res://engine/world/structure.gd")

var doc: Dictionary
var rng: Rng
var seed_text := ""
var size := 128.0
var margin := 48.0
var terrain: Object = null # height_base(x, z), height_smooth(x, z)
var height_mods: Array = [] # objekt med modify(ctx, x, z, h) -> float
var ground_tints: Array = [] # objekt med tint(x, z, färg) -> färg: markens färg (åkrar, ängar, gårdsplaner ur kartdata)
var reservations: Array = []
var anchors := {}
var routes := {}
var surfaces: Array = [] # {"type", "line": Polyline, "width_m", "owner"}
var fields := {} # namn -> Callable(x, z) -> float
var structure := Structure.new() # väggar, golv, trappor, rum, terränghål


func height(x: float, z: float) -> float:
	var h: float = terrain.height_base(x, z) if terrain != null else 0.0
	for m in height_mods:
		h = m.modify(self, x, z, h)
	return h


## Gångbar höjd i punkten för någon vars fötter är nära y_ref: terräng, golv och trappor.
func ground(x: float, z: float, y_ref: float = INF) -> float:
	var th := NAN if structure.in_hole(x, z) else height(x, z)
	if structure.walks.is_empty():
		return th
	if y_ref == INF:
		y_ref = th if not is_nan(th) else 0.0
	return structure.ground(x, z, y_ref, th)


func inside(x: float, z: float, pad: float = 0.0) -> bool:
	return x >= pad and z >= pad and x <= size - pad and z <= size - pad


## Hur långt utanför den gångbara ytan (0 innanför).
func outside(x: float, z: float) -> float:
	return maxf(0.0, maxf(maxf(-x, x - size), maxf(-z, z - size)))


func field(name: String, x: float, z: float, fallback: float = 0.0) -> float:
	if fields.has(name):
		return fields[name].call(x, z)
	return fallback


# ---------- reserverade ytor ----------

## r: {"owner", "tags", "shape": "circle"|"line"|"rect", form, "inner", "outer", "block": {syfte: avstånd}}
## circle: "center" (Vector2), avstånd = från centrum
## line: "line" (Polyline), avstånd = från mittlinjen
## rect: "center", "rot", "hw", "hd", avstånd = utanför rektangeln (0 innanför)
func reserve(r: Dictionary) -> void:
	reservations.append(r)


func _res_distance(r: Dictionary, x: float, z: float) -> float:
	match r["shape"]:
		"circle":
			return Vector2(x, z).distance_to(r["center"])
		"line":
			return (r["line"] as Polyline).distance(x, z)
		"rect":
			var c: Vector2 = r["center"]
			var d := Vector2(x - c.x, z - c.y).rotated(float(r["rot"]))
			var ox := maxf(0.0, absf(d.x) - float(r["hw"]))
			var oz := maxf(0.0, absf(d.y) - float(r["hd"]))
			return sqrt(ox * ox + oz * oz)
	return 1e6


## 0..1: hur fritt det är för växtlighet (produkten av alla reservationers mjuka kanter).
func clearance(x: float, z: float) -> float:
	var f := 1.0
	for r in reservations:
		var outer: float = r.get("outer", 0.0)
		if outer <= 0.0:
			continue
		var d := _res_distance(r, x, z)
		if d < outer:
			f *= smoothstep(float(r.get("inner", 0.0)), outer, d)
			if f <= 0.0:
				return 0.0
	return f


## Får något för syftet (t.ex. "objects", "cover") placeras här?
func blocked(x: float, z: float, purpose: String = "objects") -> bool:
	for r in reservations:
		var b: Dictionary = r.get("block", {})
		var lim: float = b.get(purpose, b.get("default", -1.0))
		if lim < 0.0:
			continue
		if _res_distance(r, x, z) < lim:
			return true
	return false


# ---------- ankare, rutter, ytor ----------

func add_anchor(name: String, data: Dictionary) -> void:
	anchors[name] = data


func anchor(name: String) -> Dictionary:
	return anchors.get(name, {})


func add_route(name: String, line: Polyline) -> void:
	routes[name] = line


func route(name: String) -> Polyline:
	return routes.get(name, null)


func add_surface(type: String, line: Polyline, width_m: float, owner: String) -> void:
	surfaces.append({"type": type, "line": line, "width_m": width_m, "owner": owner})


## Ytområde (myr, damm, gräsmatta ...): oregelbunden cirkel. Signerat avstånd är negativt innanför.
## wobble = [amp1, fas1, amp2, fas2] för kanten.
func add_area_surface(type: String, center: Vector2, radius: float, owner: String, wobble: Array = [0.0, 0.0, 0.0, 0.0]) -> void:
	surfaces.append({"type": type, "area": true, "center": center, "radius": radius, "wobble": wobble, "width_m": radius, "owner": owner})


func surface_signed(s: Dictionary, x: float, z: float) -> float:
	if s.get("area", false):
		var d := Vector2(x, z) - (s["center"] as Vector2)
		var w: Array = s["wobble"]
		var a := atan2(d.y, d.x)
		var r: float = float(s["radius"]) * (1.0 + float(w[0]) * sin(3.0 * a + float(w[1])) + float(w[2]) * sin(5.0 * a + float(w[3])))
		return d.length() - r
	return (s["line"] as Polyline).signed_distance(x, z)


## Avstånd till ytan (0 innanför ett område).
func surface_gap(s: Dictionary, x: float, z: float) -> float:
	if s.get("area", false):
		return maxf(0.0, surface_signed(s, x, z))
	return maxf(0.0, (s["line"] as Polyline).distance(x, z) - float(s["width_m"]) * 0.5)


## Närmaste yta: [typ, signerat avstånd, bredd, område?] eller ["", 1e6, 0, false].
## Ligger punkten innanför ett eller flera områden vinner det minsta (göl i myr).
func nearest_surface(x: float, z: float) -> Array:
	var best := ["", 1e6, 0.0, false]
	var inner: Array = []
	var inner_r := 1e9
	for s in surfaces:
		var d := surface_signed(s, x, z)
		if s.get("area", false) and d < 0.0:
			if float(s["radius"]) < inner_r:
				inner_r = float(s["radius"])
				inner = [s["type"], d, s["width_m"], true]
		elif absf(d) < absf(best[1]):
			best = [s["type"], d, s["width_m"], s.get("area", false)]
	return inner if not inner.is_empty() else best


func surface_distance(type: String, x: float, z: float) -> float:
	var best := 1e6
	for s in surfaces:
		if s["type"] == type:
			best = minf(best, absf(surface_signed(s, x, z)))
	return best


func anchors_to_dict() -> Dictionary:
	var out := {}
	for k in anchors:
		var a: Dictionary = anchors[k]
		var d := {}
		for f in a:
			var v = a[f]
			if v is Vector2:
				d[f] = [snappedf(v.x, 0.01), snappedf(v.y, 0.01)]
			elif typeof(v) == TYPE_FLOAT:
				d[f] = snappedf(v, 0.001)
			else:
				d[f] = v
		out[k] = d
	return out
