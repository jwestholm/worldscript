extends RefCounted
## wall.perimeter: murbitar längs en linje, grindar som hål, kollision i ctx.structure, reserverad yta.

const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")
const Polyline = preload("res://engine/world/polyline.gd")


func run(ctx: Object, p: Dictionary, rng: Rng, lid: String) -> Array:
	var pts := PackedVector2Array()
	for q in p["points"]:
		pts.append(Vector2(float(q[0]), float(q[1])))
	if bool(p["closed"]) and pts.size() > 2:
		pts.append(pts[0])
	if pts.size() < 2:
		return []
	var t: float = p["thickness_m"]
	var h: float = p["height_m"]
	var gates: Array = p["gates"]
	var segs: Array = [] # [a, b] i världen, utan grindarna
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var cuts: Array = [[0.0, 1.0]]
		var len := a.distance_to(b)
		for g in gates:
			var gp := Vector2(float(g[0]), float(g[1]))
			var tt := clampf((gp - a).dot(b - a) / maxf(len * len, 1e-6), 0.0, 1.0)
			if a.lerp(b, tt).distance_to(gp) > t + 0.3:
				continue
			var hw := float(g[2]) * 0.5 / maxf(len, 0.01)
			var nxt: Array = []
			for c in cuts:
				if tt + hw <= c[0] or tt - hw >= c[1]:
					nxt.append(c)
					continue
				if tt - hw > c[0]:
					nxt.append([c[0], tt - hw])
				if tt + hw < c[1]:
					nxt.append([tt + hw, c[1]])
			cuts = nxt
		for c in cuts:
			segs.append([a.lerp(b, c[0]), a.lerp(b, c[1])])
	var out_segs: Array = []
	for sg in segs:
		var a2: Vector2 = sg[0]
		var b2: Vector2 = sg[1]
		var ya: float = ctx.height(a2.x, a2.y)
		var yb: float = ctx.height(b2.x, b2.y)
		ctx.structure.add_wall(a2, b2, minf(ya, yb) - 0.5, maxf(ya, yb) + h, t, lid)
		out_segs.append([snappedf(a2.x, 0.001), snappedf(a2.y, 0.001), snappedf(b2.x, 0.001), snappedf(b2.y, 0.001)])
	var c0 := pts[0]
	var out: Array = [Layout.entity("wall", p["kind"], 0, c0.x, ctx.height(c0.x, c0.y), c0.y, 0.0, 1.0,
		_wall_params(p, out_segs, h, t))]
	# träd innanför (fruktträd på en rastgård)
	var tr: Dictionary = p["inside_trees"]
	if not tr.is_empty():
		var bb := Rect2(pts[0], Vector2.ZERO)
		for q2 in pts:
			bb = bb.expand(q2)
		bb = bb.grow(-3.0)
		var placed: Array = []
		var n := int(tr.get("count", 6))
		var spacing: float = tr.get("spacing_m", 5.0)
		for i in n * 8:
			if placed.size() >= n:
				break
			var x := rng.range_f(20, bb.position.x, bb.end.x, i)
			var z := rng.range_f(21, bb.position.y, bb.end.y, i)
			if ctx.blocked(x, z, "trees") or ctx.structure.room_at(x, z, ctx.height(x, z)).size() > 0:
				continue
			var ok := true
			for q3 in placed:
				if (q3 as Vector2).distance_to(Vector2(x, z)) < spacing:
					ok = false
			if not ok:
				continue
			placed.append(Vector2(x, z))
			out.append(Layout.entity("tree%d" % placed.size(), tr["kind"], rng.pick(22, int(tr.get("variants", 4)), i), x, ctx.height(x, z), z,
				rng.f(23, i) * TAU, rng.range_f(24, 0.6, 0.85, i)))
	# reservera muren och (clear_inside) ytan innanför, efter de egna träden
	var line := Polyline.new(pts, 12.0)
	ctx.reserve({"owner": lid, "tags": ["wall"], "shape": "line", "line": line, "inner": t + 0.6, "outer": t + 3.0,
		"block": {"objects": t + 0.8, "cover": t * 0.6, "trees": t + 2.5}})
	if bool(p["clear_inside"]):
		var bb2 := Rect2(pts[0], Vector2.ZERO)
		for q4 in pts:
			bb2 = bb2.expand(q4)
		ctx.reserve({"owner": lid, "tags": ["yard", "enclosed"], "shape": "rect", "center": bb2.get_center(), "rot": 0.0,
			"hw": bb2.size.x * 0.5, "hd": bb2.size.y * 0.5, "inner": 0.0, "outer": 2.0, "block": {"objects": 0.5, "trees": 0.5}})
	return out


## Murens parametrar; putsfärgen ("plaster" [r,g,b]) bara om lagret anger den (annars kindens standard).
static func _wall_params(p: Dictionary, segs: Array, h: float, t: float) -> Dictionary:
	var d := {"segments": segs, "height_m": h, "thickness_m": t, "decay": p["decay"]}
	var pl: Array = p.get("plaster", [])
	if pl.size() >= 3:
		d["plaster"] = pl
	return d
