extends RefCounted

const Rng = preload("res://engine/core/rng.gd")

const Layout = preload("res://engine/core/layout.gd")
const Catalog = preload("res://engine/core/catalog.gd")
const PLATE_LETTERS := "ABCDEFGHJKLMNOPRSTUWXYZ"


class Flatten:
	var c := Vector2.ZERO
	var r := 13.0
	var h0 := 0.0

	func modify(_ctx: Object, x: float, z: float, h: float) -> float:
		var d := Vector2(x, z).distance_to(c)
		if d > r * 1.25:
			return h
		return lerpf(h, h0, 1.0 - smoothstep(r * 0.6, r * 1.25, d))


func run(ctx: Object, p: Dictionary, rng: Rng, lid: String) -> Array:
	var r := float(p["radius_m"])
	var line: Object = ctx.route(p["beside"])
	var c := Vector2(ctx.size * 0.5, ctx.size * 0.5)
	var f := Vector2(0, 1)
	if line != null:
		var dist: float = line.length * rng.range_f(1, float(p["at_min"]), float(p["at_max"]))
		var at: Vector2 = line.point_at(dist)
		var tan: Vector2 = line.tangent_at(dist)
		var n := Vector2(-tan.y, tan.x)
		var w := 2.5
		for s in ctx.surfaces:
			if s["owner"] == p["beside"]:
				w = s["width_m"]
		var best := -1e9
		for side in [1.0, -1.0]:
			var cand: Vector2 = at + n * side * (w + r + 3.0)
			cand = Vector2(clampf(cand.x, r + 4.0, ctx.size - r - 4.0), clampf(cand.y, r + 4.0, ctx.size - r - 4.0))
			var score: float = line.distance(cand.x, cand.y) * 0.1
			for an in p["avoid"]:
				var a: Dictionary = ctx.anchor(an)
				if not a.is_empty():
					score += minf(cand.distance_to(a["pos"]) - float(a["radius"]) - r, 30.0)
			if score > best:
				best = score
				c = cand
		f = (at - c).normalized()
	var rgt := Vector2(f.y, -f.x)
	var face := atan2(f.x, f.y)
	var flat := Flatten.new()
	flat.c = c
	flat.r = r
	flat.h0 = ctx.height(c.x, c.y)
	ctx.height_mods.append(flat)
	ctx.add_anchor(lid, {"pos": c, "radius": r, "facing": f, "type": "yard"})
	ctx.add_area_surface(p["surface"], c, r, lid, [0.06, 1.3, 0.03, 4.1])
	ctx.reserve({"owner": lid, "tags": ["yard"], "shape": "circle", "center": c, "inner": r * 0.85, "outer": r * 1.3, "block": {"objects": r}})
	var cat: Object = Catalog.shared()
	var out: Array = []
	var items: Array = p["items"]
	for i in items.size():
		var it: Dictionary = items[i]
		var off: Array = it["offset"]
		var pos: Vector2 = c + rgt * float(off[0]) + f * float(off[1])
		var rot := wrapf(face + deg_to_rad(float(it["turn_deg"])), -PI, PI)
		var data: Dictionary = (it["data"] as Dictionary).duplicate(true)
		var km: Dictionary = cat.get_entry(cat.resolve(it["kind"], "kind"))
		var fp: Array = km.get("footprint_m", [2.0, 2.0])
		var hw := float(data.get("length_m", fp[0])) * 0.5
		var hd := float(data.get("depth_m", fp[1])) * 0.5
		data["hw"] = hw
		data["hd"] = hd
		if km.get("has_plate", false) and not data.has("plate"):
			data["plate"] = _plate(rng, i)
		ctx.reserve({"owner": lid, "tags": ["footprint"], "shape": "rect", "center": pos, "rot": rot, "hw": hw, "hd": hd,
			"inner": 0.0, "outer": 1.0, "block": {"objects": 1.5, "cover": 0.4}})
		out.append(Layout.entity("i%d" % i, it["kind"], int(data.get("variant", 0)), pos.x, ctx.height(pos.x, pos.y), pos.y, rot, 1.0, data))
	return out


## Fiktiv svensk registreringsskylt: ABC 123 eller ABC 12D.
static func _plate(rng: Rng, i: int) -> String:
	var t := ""
	for k in 3:
		t += PLATE_LETTERS[rng.pick(40 + k, PLATE_LETTERS.length(), i)]
	t += " %d%d" % [rng.pick(43, 10, i), rng.pick(44, 10, i)]
	t += PLATE_LETTERS[rng.pick(45, PLATE_LETTERS.length(), i)] if rng.f(46, i) < 0.5 else str(rng.pick(47, 10, i))
	return t
