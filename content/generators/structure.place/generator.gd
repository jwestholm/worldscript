extends RefCounted

const Rng = preload("res://engine/core/rng.gd")

const Layout = preload("res://engine/core/layout.gd")
const Catalog = preload("res://engine/core/catalog.gd")


func run(ctx: Object, p: Dictionary, rng: Rng, lid: String) -> Array:
	var cat: Object = Catalog.shared()
	var km: Dictionary = cat.get_entry(cat.resolve(p["kind"], "kind"))
	var fp: Array = km.get("footprint_m", [2.0, 2.0])
	var sc := float(p.get("scale", 1.0))
	var hw := float(fp[0]) * 0.5 * sc
	var hd := float(fp[1]) * 0.5 * sc
	var a: Dictionary = ctx.anchor(p["near"]) if p["near"] != "" else {}
	var out: Array = []
	# fasta platser: [[x, z, vridning i grader, variant?], ...] (en plats som världen vet var den ligger)
	var fixed: Array = p.get("at", [])
	for i in fixed.size():
		var fa: Array = fixed[i]
		var fpos := Vector2(float(fa[0]), float(fa[1]))
		var frot := deg_to_rad(float(fa[2]) if fa.size() > 2 else 0.0)
		var fdata: Dictionary = (p["data"] as Dictionary).duplicate(true)
		fdata["hw"] = hw
		fdata["hd"] = hd
		ctx.reserve({"owner": lid, "tags": ["footprint"], "shape": "rect", "center": fpos, "rot": frot, "hw": hw, "hd": hd,
			"inner": 0.3, "outer": 1.8, "block": {"objects": 1.5, "cover": 0.3}})
		var fvar := int(fa[3]) if fa.size() > 3 else 0
		out.append(Layout.entity("at%d" % i, p["kind"], fvar, fpos.x, ctx.height(fpos.x, fpos.y), fpos.y, frot, sc, fdata))
	if not fixed.is_empty():
		return out
	for i in int(p["count"]):
		for attempt in 32:
			var ang: float = rng.f(1, i, attempt) * TAU
			var pos: Vector2
			if not a.is_empty():
				pos = (a["pos"] as Vector2) + Vector2(cos(ang), sin(ang)) * (float(a["radius"]) + float(p["edge_offset_m"]))
			else:
				pos = Vector2(rng.range_f(2, 6.0, ctx.size - 6.0, i, attempt), rng.range_f(3, 6.0, ctx.size - 6.0, i, attempt))
			if not ctx.inside(pos.x, pos.y, maxf(hw, hd) + 2.0) or ctx.blocked(pos.x, pos.y, "objects"):
				continue
			if _near_surface(ctx, pos, maxf(hw, hd) + 3.0):
				continue
			var look := Vector2(cos(ang + 1.3), sin(ang + 1.3))
			if not a.is_empty() and p["face"] == "anchor":
				look = (a["pos"] as Vector2) - pos
			elif not a.is_empty() and p["face"] == "away":
				look = pos - (a["pos"] as Vector2)
			var rot := atan2(look.x, look.y)
			var data: Dictionary = (p["data"] as Dictionary).duplicate(true)
			data["hw"] = hw
			data["hd"] = hd
			ctx.reserve({"owner": lid, "tags": ["footprint"], "shape": "rect", "center": pos, "rot": rot, "hw": hw, "hd": hd,
				"inner": 0.3, "outer": 1.8, "block": {"objects": 1.5, "cover": 0.3}})
			out.append(Layout.entity(str(i), p["kind"], 0, pos.x, ctx.height(pos.x, pos.y), pos.y, rot, 1.0, data))
			break
	return out


static func _near_surface(ctx: Object, pos: Vector2, pad: float) -> bool:
	for s in ctx.surfaces:
		if ctx.surface_gap(s, pos.x, pos.y) < pad:
			return true
	return false
