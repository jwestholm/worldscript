extends RefCounted
## decor.pipes: en rörgata längs varje valt rums långa axel, under taket, nära ena långväggen.

const Rng = preload("res://engine/core/rng.gd")
const Layout = preload("res://engine/core/layout.gd")


func run(ctx: Object, p: Dictionary, rng: Rng, _lid: String) -> Array:
	var spec: Dictionary = ctx.structure.buildings.get(p["building"], {})
	if spec.is_empty():
		return []
	var out: Array = []
	var fl: Array = p["floors"]
	var rt: Array = p["room_types"]
	var only: Array = p["rooms"]
	var i := 0
	for r in ctx.structure.rooms:
		if not fl.is_empty() and not (String(r.get("floor", "")) in fl):
			continue
		if not rt.is_empty() and not (String(r.get("type", "")) in rt):
			continue
		if not only.is_empty() and not (String(r["id"]).get_file() in only):
			continue
		var rc: Rect2 = r["rect"]
		var lx := rc.size.x >= rc.size.y
		var length := (rc.size.x if lx else rc.size.y) - 0.3
		var side := 1.0 if rng.f(1, i) < 0.5 else -1.0
		var gap := float(p["wall_gap_m"]) + 0.12
		var ceil_y := float(r["y"]) + float(r["h"])
		var pos: Vector2
		var rot: float
		if lx:
			pos = Vector2(rc.position.x + 0.15, rc.get_center().y + side * (rc.size.y * 0.5 - gap))
			rot = 0.0
		else:
			pos = Vector2(rc.get_center().x + side * (rc.size.x * 0.5 - gap), rc.position.y + 0.15)
			rot = -PI * 0.5
		var data: Dictionary = (p["data"] as Dictionary).duplicate(true)
		data["length_m"] = snappedf(length, 0.01)
		# rörens sidled (från väggen och inåt): lokalt +z pekar mot väggen eller bort, beroende på sida och vridning
		var away := -side if lx else side
		var pl: Array = []
		for pp in data.get("pipes", [[0.0, -0.25, 0.09, true], [0.28, -0.22, 0.06, true], [0.5, -0.18, 0.03, false]]):
			pl.append([float(pp[0]) * away, pp[1], pp[2], pp[3]])
		data["pipes"] = pl
		out.append(Layout.entity("ror_%d" % i, p["kind"], 0, pos.x, ceil_y, pos.y, rot, 1.0, data))
		i += 1
	return out
