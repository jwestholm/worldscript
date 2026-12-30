extends RefCounted
## Lastpall (EUR-pall 1,2 x 0,8 m, lokalt: längs x, origo på golvet mitt under). Råa, gråa furubrädor: tre bärbrädor
## underst, nio klossar, tre tvärbrädor och fem däckbrädor. Variant 0: tom pall, 1: tre tomma pallar i stapel (lite
## förskjutna), 2: pall med kartonger i krympplast (plasten blank och halvgenomskinlig), 3: pall med några lösa
## kartonger kvar, resten bortplockat.
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Rng = preload("res://engine/core/rng.gd")

const L := 1.2
const D := 0.8
const H := 0.144


func node(e: Dictionary, _p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := clampi(int(e.get("variant", 0)), 0, 3)
	return Prop.instance_aged(e, style, "pallet:%d" % v, func() -> ArrayMesh: return _build(v, style))


static func _build(v: int, style: Object) -> ArrayMesh:
	var wood := Geo.begin()
	var box := Geo.begin()
	var film := Geo.begin()
	var rs := Geo.stream(hash("pallet") + v * 31)
	var n := 3 if v == 1 else 1
	for k in n:
		var off := Vector3(rs.rng(-0.04, 0.04), H * k, rs.rng(-0.03, 0.03)) if k > 0 else Vector3.ZERO
		var yaw := rs.rng(-0.05, 0.05) if k > 0 else 0.0
		_pallet(wood, off, Basis(Vector3.UP, yaw))
	if v == 2:
		# kartonger i tre lager, krympplasten som ett skal runt
		var top := H
		for layer in 3:
			for ix in 3:
				for iz in 2:
					Geo.box(box, Vector3(-0.4 + ix * 0.4, top + 0.15 + layer * 0.3, -0.2 + iz * 0.4), Vector3(0.195, 0.148, 0.195), Color.WHITE)
		Geo.box(film, Vector3(0, top + 0.46, 0), Vector3(L * 0.5 + 0.012, 0.465, D * 0.5 + 0.012), Color.WHITE)
	elif v == 3:
		for p: Array in [[-0.38, -0.18, 0.0], [0.02, -0.2, 0.2], [-0.36, 0.2, -0.1], [-0.38, -0.18, 1.0]]:
			var y := H + 0.15 + float(p[2] >= 1.0) * 0.3
			Geo.box(box, Vector3(float(p[0]), y, float(p[1])), Vector3(0.195, 0.148, 0.195), Color.WHITE, Basis(Vector3.UP, float(p[2]) * 0.3))
	var mesh := ArrayMesh.new()
	Geo.commit(wood, mesh, Wear.material(style, "wood", [0.52, 0.47, 0.38], 0.45), "wood_pallet")
	if v >= 2:
		Geo.commit(box, mesh, Wear.material(style, "paint", [0.58, 0.45, 0.3], 0.6), "cardboard_boxes")
	if v == 2:
		var fm := StandardMaterial3D.new()
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.albedo_color = Color(0.8, 0.84, 0.88, 0.1)
		fm.roughness = 0.15
		fm.metallic_specular = 0.8
		Geo.commit(film, mesh, fm, "plastic_film")
	return mesh


## En pall: bärbrädor, klossar, tvärbrädor, däckbrädor (alla mått i meter).
static func _pallet(st: SurfaceTool, o: Vector3, b: Basis) -> void:
	var c := Color.WHITE
	for z: float in [-0.35, 0.0, 0.35]:
		Geo.box(st, o + b * Vector3(0, 0.011, z), Vector3(L * 0.5, 0.011, 0.05), c, b)          # bärbrädor
		for x: float in [-0.53, 0.0, 0.53]:
			Geo.box(st, o + b * Vector3(x, 0.022 + 0.039, z), Vector3(0.07, 0.039, 0.05 if z == 0.0 else 0.0725), c, b) # klossar
	for x: float in [-0.53, 0.0, 0.53]:
		Geo.box(st, o + b * Vector3(x, 0.1 + 0.011, 0), Vector3(0.0725, 0.011, D * 0.5), c, b)  # tvärbrädor
	for i in 5:
		var z := -0.335 + i * 0.1675
		Geo.box(st, o + b * Vector3(0, H - 0.011, z), Vector3(L * 0.5, 0.011, 0.05 if i % 4 == 0 else 0.0725 * 0.66), c, b) # däck
