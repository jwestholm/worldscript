extends RefCounted
## Toalettstol (lokalt -z = väggen, origo på golvet). Byggs ur manifestets epoker: skålen (Shapes), sits och
## lock, spolkar högt på väggen med kedja (1912), lågt på väggen med rör (1950) eller hopbyggt (1970, 2026).
## Skicket blir slitage; rostranden rinner ner i skålen från spolkanten. Variant 1 = krossad skål.

const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Shapes = preload("res://engine/presentation/shapes.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Catalog = preload("res://engine/core/catalog.gd")

const WALL := -0.2
const TOP := 0.4


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var cat: Object = Catalog.shared()
	var man: Dictionary = cat.get_entry(cat.resolve("toilet", "kind"))
	var eras: Dictionary = man.get("eras", {})
	var era_id := String(p.get("era", "1950"))
	var era: Dictionary = eras.get(era_id, eras.get("1950", {}))
	var v := int(e.get("variant", 0))
	var cond := snappedf(clampf(float(p.get("condition", 0.4)), 0.0, 1.0), 0.1)
	if v == 1:
		cond = maxf(cond, 0.9)
	var col := _pick(era.get("colors", {}), p.get("color", ""), Color(0.88, 0.88, 0.84))
	var h := absi(hash(String(e.get("id", ""))))
	var u := float(h % 1000) / 1000.0
	# sits: kvar, borta; locket uppfällt, nerfällt eller borta
	var seat := 0 if u < float(p.get("seat_missing", 0.0)) * (0.5 + cond) else (1 if (h / 1000) % 3 == 0 else 2)
	var key := "toilet:%s:%s:%.1f:%d:%d" % [era_id, col.to_html(false), cond, v, seat]
	return Prop.instance_aged(e, style, key, func() -> ArrayMesh: return _build(era, col, cond, v, seat, style))


static func _pick(cols: Dictionary, want: Variant, fallback: Color) -> Color:
	if want is Array and (want as Array).size() >= 3:
		return Color(want[0], want[1], want[2])
	var c: Array = cols.get(String(want), cols.values()[0] if not cols.is_empty() else [])
	return fallback if c.size() < 3 else Color(c[0], c[1], c[2])


static func _c(a: Array, fallback: Color) -> Color:
	return fallback if a.size() < 3 else Color(a[0], a[1], a[2])


## seat: 0 borta, 1 sits och lock nere, 2 sits nere och lock uppe
static func _build(era: Dictionary, col: Color, cond: float, v: int, seat: int, style: Object) -> ArrayMesh:
	var parts := {}
	var part := func(name: String, mat: String, c: Color) -> SurfaceTool:
		if not parts.has(name):
			parts[name] = [Geo.begin(), mat, c]
		return parts[name][0]
	var bowl: SurfaceTool = part.call("bowl", "porcelain", col)
	var c := Vector3(0, 0, 0.12)
	# skålen: smal fot, vid oval upptill
	var outer := [[0.0, 0.11, 0.15, 0.1], [0.2, 0.12, 0.17, 0.11], [0.34, 0.175, 0.235, 0.165], [TOP, 0.185, 0.25, 0.175]]
	var inner := [[0.2, 0.05, 0.07, 0.045], [0.33, 0.125, 0.175, 0.115], [TOP, 0.15, 0.21, 0.14]]
	var ic := c + Vector3(0, 0, 0.01)
	Shapes.lathe(bowl, c, outer, false, 5)
	Shapes.lathe(bowl, ic, inner, true, 5)
	Shapes.rim(bowl, c, outer[3], [TOP, 0.15, 0.21, 0.14], true, 5)
	# baksidan av skålen mot väggen (spolröret går in här)
	Geo.box(bowl, Vector3(0, 0.17, WALL + 0.09), Vector3(0.075, 0.17, 0.09), Color.WHITE)
	# vattnet: grumligt, mörkt
	var water: SurfaceTool = part.call("water", "porcelain", Color(0.16, 0.13, 0.08))
	Shapes.cap(water, ic, [0.24, 0.075, 0.1, 0.07], true, 5)
	var tank_d: Dictionary = era.get("tank", {})
	var pipe_d: Dictionary = era.get("pipe", {})
	var tank: SurfaceTool = part.call("tank", String(tank_d.get("material", "porcelain")), _c(tank_d.get("color", []), col))
	var pipe: SurfaceTool = part.call("pipe", String(pipe_d.get("material", "iron")), _c(pipe_d.get("color", []), Color(0.3, 0.3, 0.3)))
	match String(era.get("cistern", "low")):
		"high":
			# gjutjärnskar högt upp på konsoler, kedja med handtag, långt spolrör ner till skålen
			Geo.box(tank, Vector3(0, 1.95, WALL + 0.12), Vector3(0.22, 0.12, 0.1), Color.WHITE)
			Geo.box(tank, Vector3(0, 2.08, WALL + 0.12), Vector3(0.235, 0.012, 0.11), Color.WHITE)
			for sx in [-0.16, 0.16]:
				Geo.box(pipe, Vector3(sx, 1.8, WALL + 0.06), Vector3(0.01, 0.06, 0.05), Color.WHITE)
			Geo.box(pipe, Vector3(0.2, 1.9, WALL + 0.22), Vector3(0.11, 0.008, 0.008), Color.WHITE)
			Geo.cylinder(pipe, Vector3(0.3, 1.9, WALL + 0.22), Vector3(0.3, 1.35, WALL + 0.22), 0.004, 4, Color.WHITE, false)
			Geo.cylinder(pipe, Vector3(0.3, 1.36, WALL + 0.22), Vector3(0.3, 1.26, WALL + 0.22), 0.016, 8, Color.WHITE, true)
			Geo.cylinder(pipe, Vector3(-0.08, 1.83, WALL + 0.1), Vector3(-0.08, 0.5, WALL + 0.06), 0.02, 8, Color.WHITE, false)
			Geo.cylinder(pipe, Vector3(-0.08, 0.5, WALL + 0.06), Vector3(0, 0.36, WALL + 0.14), 0.02, 8, Color.WHITE, false)
		"low":
			Geo.box(tank, Vector3(0, 0.98, WALL + 0.09), Vector3(0.21, 0.13, 0.075), Color.WHITE)
			Geo.box(tank, Vector3(0, 1.115, WALL + 0.09), Vector3(0.215, 0.01, 0.08), Color.WHITE)
			Geo.box(pipe, Vector3(0.17, 1.06, WALL + 0.18), Vector3(0.05, 0.008, 0.008), Color.WHITE)
			Geo.cylinder(pipe, Vector3(0, 0.85, WALL + 0.09), Vector3(0, 0.42, WALL + 0.12), 0.022, 8, Color.WHITE, false)
		_:
			# hopbyggt: kar direkt på skålens bakkant
			Geo.box(tank, Vector3(0, 0.6, WALL + 0.1), Vector3(0.19, 0.2, 0.085), Color.WHITE)
			Geo.box(tank, Vector3(0, 0.81, WALL + 0.1), Vector3(0.195, 0.012, 0.09), Color.WHITE)
			Geo.cylinder(pipe, Vector3(0, 0.822, WALL + 0.1), Vector3(0, 0.83, WALL + 0.1), 0.022, 10, Color.WHITE, true)
	# sits och lock
	if seat > 0:
		var sd: Dictionary = era.get("seat", {})
		var sst: SurfaceTool = part.call("seat", String(sd.get("material", "plastic")), _c(sd.get("color", []), col))
		var so := [TOP + 0.005, 0.18, 0.245, 0.17]
		var si := [TOP + 0.005, 0.115, 0.16, 0.105]
		var so2 := [TOP + 0.028, 0.18, 0.245, 0.17]
		var si2 := [TOP + 0.028, 0.115, 0.16, 0.105]
		Shapes.lathe(sst, c, [so, so2], false, 5)
		Shapes.lathe(sst, ic, [si, si2], true, 5)
		Shapes.rim(sst, c, so2, si2, true, 5)
		if seat == 1:
			Shapes.cap(sst, c, [TOP + 0.045, 0.18, 0.245, 0.17], true, 5)
			Shapes.lathe(sst, c, [so2, [TOP + 0.045, 0.18, 0.245, 0.17]], false, 5)
		else:
			# locket uppfällt mot karet eller väggen
			Geo.box(sst, Vector3(0, TOP + 0.26, WALL + 0.06 + (0.04 if String(era.get("cistern", "")) != "close" else 0.14)), Vector3(0.17, 0.23, 0.012), Color.WHITE, Basis(Vector3.RIGHT, -0.12))
	if v == 1:
		# krossad: en bit av framkanten borta, skärvor på golvet
		var rs := Geo.stream(hash(col.to_html()) + 23)
		for k in 7:
			var sz := Vector3(rs.rng(0.03, 0.08), rs.rng(0.008, 0.02), rs.rng(0.03, 0.06))
			Geo.box(bowl, Vector3(rs.rng(-0.35, 0.35), sz.y, rs.rng(0.2, 0.6)), sz, Color.WHITE, Basis(Vector3.UP, rs.rng(0.0, TAU)))
	var mesh := ArrayMesh.new()
	for name in parts:
		var pa: Array = parts[name]
		var streak := Vector3(0, TOP - 0.01, ic.z - 0.2) if name == "bowl" else Vector3(0, -10, 0)
		Geo.commit(pa[0], mesh, Wear.material(style, pa[1], [pa[2].r, pa[2].g, pa[2].b], cond, streak), name)
	return mesh
