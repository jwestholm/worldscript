extends RefCounted

const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")
const Catalog = preload("res://engine/core/catalog.gd")


func run(ctx: Object, p: Dictionary, rng: Rng, lid: String) -> Array:
	var line: Object = ctx.route(p["route"])
	if line == null:
		return []
	var w := 0.0
	for s in ctx.surfaces:
		if s["owner"] == p["route"]:
			w = s["width_m"]
	var cat: Object = Catalog.shared()
	var km: Dictionary = cat.get_entry(cat.resolve(p["kind"], "kind"))
	var fp: Array = km.get("footprint_m", [1.0, 1.0])
	var hw := float(fp[0]) * 0.5
	var hd := float(fp[1]) * 0.5
	var out: Array = []
	# börja där rutten kommer in i världen
	var d0 := 0.0
	while d0 < line.length:
		var q: Vector2 = line.point_at(d0)
		if ctx.inside(q.x, q.y, 2.0):
			break
		d0 += 1.0
	var d := d0 + float(p["start_m"])
	var i := 0
	while d < line.length:
		var at: Vector2 = line.point_at(d)
		if not ctx.inside(at.x, at.y, 2.0):
			break
		var tan: Vector2 = line.tangent_at(d)
		var left := Vector2(-tan.y, tan.x)
		var sides: Array = []
		match p["side"]:
			"left":
				sides = [1.0]
			"right":
				sides = [-1.0]
			"both":
				sides = [1.0, -1.0]
			_:
				sides = [1.0 if i % 2 == 0 else -1.0]
		for sgn in sides:
			var off := w * 0.5 + float(p["gap_m"]) + hd
			var pos: Vector2 = at + left * sgn * off + tan * rng.range_f(1, -1.0, 1.0, i, int(sgn)) * float(p["jitter_m"])
			if ctx.blocked(pos.x, pos.y, "objects") and not _own_route_only(ctx, pos, p["route"]):
				continue
			var look: Vector2 = -left * sgn
			match p["face"]:
				"away":
					look = left * sgn
				"along":
					look = tan
			var rot := atan2(look.x, look.y)
			var data: Dictionary = (p["data"] as Dictionary).duplicate(true)
			data["hw"] = hw
			data["hd"] = hd
			ctx.reserve({"owner": lid, "tags": ["footprint"], "shape": "rect", "center": pos, "rot": rot, "hw": hw, "hd": hd,
				"inner": 0.2, "outer": 1.2, "block": {"objects": 0.8, "cover": 0.2}})
			out.append(Layout.entity("%d%s" % [i, "l" if sgn > 0 else "r"], p["kind"], 0, pos.x, ctx.height(pos.x, pos.y), pos.y, rot, 1.0, data))
		d += float(p["spacing_m"])
		i += 1
	return out


## Blockeras punkten bara av den egna gången (som vi medvetet står bredvid)?
static func _own_route_only(ctx: Object, pos: Vector2, route_owner: String) -> bool:
	for r in ctx.reservations:
		var b: Dictionary = r.get("block", {})
		var lim: float = b.get("objects", -1.0)
		if lim < 0.0 or r["owner"] == route_owner:
			continue
		if ctx._res_distance(r, pos.x, pos.y) < lim:
			return false
	return true
