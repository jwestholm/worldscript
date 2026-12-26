extends RefCounted
## Markytor ur kartdata målade direkt på terrängen (city.osm i läget drape): ängar, åkrar, gårdsplaner,
## kyrkogårdar och myrar får markens färg i stället för egna platta ytor, så att de följer sluttningar.
## tint(x, z, färg) anropas av terrängbygget för varje markpunkt (från flera trådar; bara läsning här).

const CELL := 40.0
## klass -> [färg, mönster]: 0 slätt, 1 åker (fåror), 2 myr (fläckar), 3 grus
const COLORS := {
	"farmland": [Color(0.42, 0.45, 0.22), 1], "meadow": [Color(0.4, 0.46, 0.2), 0], "grass": [Color(0.32, 0.44, 0.18), 0],
	"residential": [Color(0.3, 0.42, 0.17), 0], "cemetery": [Color(0.27, 0.4, 0.16), 0], "wetland": [Color(0.38, 0.38, 0.2), 2],
	"parking": [Color(0.48, 0.45, 0.4), 3], "industrial": [Color(0.45, 0.43, 0.38), 3], "forest": [Color(0.24, 0.27, 0.13), 0],
	"orchard": [Color(0.33, 0.43, 0.18), 0], "allotments": [Color(0.33, 0.4, 0.18), 1], "heath": [Color(0.4, 0.38, 0.22), 2],
	"scrub": [Color(0.3, 0.36, 0.16), 2], "village_green": [Color(0.32, 0.45, 0.18), 0], "recreation_ground": [Color(0.32, 0.45, 0.18), 0],
}

var polys: Array = [] # [PackedVector2Array, Color, mönster, riktning (Vector2)]
var grid := {}
## röjda gårdar [[x, z, radie], ...]: ingen skogsmark där, utan en klippt gräsmatta med fläckar av ljusare,
## torrare gräs och klöver, som tonar ut mot kanten
var clear: Array = []


func add(pts: Array, cls: String) -> void:
	if not COLORS.has(cls):
		return
	var pv := PackedVector2Array()
	for q in pts:
		pv.append(Vector2(float(q[0]), float(q[1])))
	if pv.size() < 3:
		return
	# åkerns fåror går längs polygonens längsta kant
	var dir := Vector2.RIGHT
	var best := 0.0
	for i in pv.size():
		var e := pv[(i + 1) % pv.size()] - pv[i]
		if e.length() > best:
			best = e.length()
			dir = e / best
	polys.append([pv, COLORS[cls][0], int(COLORS[cls][1]), dir, absf(_area(pv))])


## Efter alla add: minsta ytan först (en gårdsplan inne i en äng vinner), och ett rutnät för uppslag.
func finish() -> void:
	polys.sort_custom(func(a: Array, b: Array) -> bool: return float(a[4]) < float(b[4]))
	for pi in polys.size():
		var pv: PackedVector2Array = polys[pi][0]
		var r := Rect2(pv[0], Vector2.ZERO)
		for q in pv:
			r = r.expand(q)
		for gx in range(int(floor(r.position.x / CELL)), int(floor(r.end.x / CELL)) + 1):
			for gz in range(int(floor(r.position.y / CELL)), int(floor(r.end.y / CELL)) + 1):
				var k := Vector2i(gx, gz)
				if not grid.has(k):
					grid[k] = []
				grid[k].append(pi)


func tint(x: float, z: float, c: Color) -> Color:
	var lawn := 0.0
	for cl: Array in clear:
		var dd := Vector2(x - float(cl[0]), z - float(cl[1])).length()
		lawn = maxf(lawn, 1.0 - smoothstep(float(cl[2]) * 0.75, float(cl[2]) * 1.1, dd))
	var base := _tint_polys(x, z, c)
	if lawn <= 0.0:
		return base
	var n1 := 0.5 + 0.25 * sin(x * 0.21 + cos(z * 0.17) * 2.0) + 0.25 * sin(z * 0.43 - x * 0.11)
	var n2 := fposmod(sin(x * 1.37) * cos(z * 1.21) * 4.7, 1.0)
	var lw := Color(0.28, 0.42, 0.14).lerp(Color(0.42, 0.47, 0.2), smoothstep(0.55, 0.9, n1) * 0.7)
	lw = lw.lerp(Color(0.24, 0.36, 0.13), smoothstep(0.85, 0.95, n2) * 0.4)
	lw.a = c.a
	return base.lerp(lw, lawn * 0.85)


func _tint_polys(x: float, z: float, c: Color) -> Color:
	var k := Vector2i(int(floor(x / CELL)), int(floor(z / CELL)))
	if not grid.has(k):
		return c
	var q := Vector2(x, z)
	for pi: int in grid[k]:
		var p: Array = polys[pi]
		if Geometry2D.is_point_in_polygon(q, p[0]):
			var col: Color = p[1]
			var pat: int = p[2]
			var l := c.get_luminance()
			col = col * (0.8 + 0.5 * l)
			if pat == 1:
				var d: Vector2 = p[3]
				var u := q.dot(Vector2(-d.y, d.x))
				col = col.darkened(0.12 * (0.5 + 0.5 * sin(u * TAU / 2.2)))
			elif pat == 2:
				col = col.lerp(Color(0.25, 0.28, 0.14), 0.5 * smoothstep(0.45, 0.6, fposmod(sin(x * 0.37) * cos(z * 0.29) * 3.1, 1.0)))
			col.a = c.a
			return col.lerp(c, 0.2)
	return c


static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		s += p[i].cross(p[(i + 1) % p.size()])
	return s * 0.5


## Signatur för återanvändning av terrängen mellan byggen (samma ytor = samma markfärger).
func sig() -> int:
	return hash([polys, clear])
