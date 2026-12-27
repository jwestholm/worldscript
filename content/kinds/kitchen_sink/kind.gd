extends RefCounted

const F = preload("res://content/kinds/_shared/furn.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Shapes = preload("res://engine/presentation/shapes.gd")
const Wear = preload("res://engine/presentation/wear.gd")


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var s := F.surfaces()
	var paint := F.color_param(p.get("paint"), Color(0.51, 0.58, 0.5))
	var condition := float(p.get("condition", 0.45))
	s["paint_col"] = [paint.r, paint.g, paint.b]
	s["paint_cond"] = condition
	Geo.box(s["paint"], Vector3(0, 0.461, -0.264), Vector3(0.71, 0.389, 0.015), Color.WHITE)
	for side: float in [-1.0, 1.0]:
		Geo.box(s["paint"], Vector3(side * 0.695, 0.461, 0), Vector3(0.015, 0.389, 0.279), Color.WHITE)
	Geo.box(s["paint"], Vector3(0, 0.818, 0.276), Vector3(0.71, 0.045, 0.017), Color.WHITE)
	Geo.box(s["wood"], Vector3(0, 0.037, 0), Vector3(0.67, 0.037, 0.24), Color(0.30, 0.25, 0.19))
	for x: float in [-0.46, 0.0, 0.46]:
		Geo.box(s["paint"], Vector3(x, 0.42, 0.277), Vector3(0.22, 0.30, 0.015), Color.WHITE)
		Geo.box(s["paint"], Vector3(x, 0.42, 0.291), Vector3(0.167, 0.244, 0.006), Color.WHITE)
		Geo.box(s["iron"], Vector3(x + 0.12, 0.63, 0.309), Vector3(0.038, 0.01, 0.008), Color.WHITE)
	# Den plana zinkskivan slutar i hons öppning och viks ner längs skåpet.
	var zinc := Geo.begin()
	var top := 0.88
	var c := Vector3(-0.355, top, 0.02)
	var rim := [0.0, 0.31, 0.225, 0.048]
	var base := [-0.16, 0.25, 0.167, 0.045]
	var outer := [0.0, 0.375, 0.29, 0.002]
	Shapes.rim(zinc, c, outer, rim, true, 5)
	Shapes.lathe(zinc, c, [base, [-0.125, 0.274, 0.191, 0.045], rim], true, 5)
	Shapes.cap(zinc, c, base, true, 5)
	Geo.box(zinc, Vector3(0.375, top - 0.015, 0.0), Vector3(0.355, 0.015, 0.31), Color.WHITE)
	Geo.box(zinc, Vector3(-0.36, top - 0.017, -0.293), Vector3(0.37, 0.017, 0.017), Color.WHITE)
	Geo.box(zinc, Vector3(-0.36, top - 0.017, 0.3), Vector3(0.37, 0.017, 0.01), Color.WHITE)
	for i: int in 7:
		var z := float(i - 3) * 0.054
		Geo.cylinder(zinc, Vector3(0.09, top + 0.003, z), Vector3(0.66, top + 0.007, z), 0.006, 6, Color.WHITE)
	var drain := c + Vector3(0, -0.158, 0)
	Geo.cylinder(s["iron"], drain, drain + Vector3.UP * 0.003, 0.021, 12, Color.WHITE)
	for x: float in [-0.011, 0.0, 0.011]:
		Geo.box(s["chrome"], drain + Vector3(x, 0.004, 0), Vector3(0.002, 0.001, 0.013), Color.WHITE)
	var tap := Vector3(c.x, top, -0.255)
	Geo.cylinder(s["brass"], tap, tap + Vector3.UP * 0.14, 0.017, 12, Color.WHITE)
	var last := tap + Vector3.UP * 0.14
	for i: int in range(1, 13):
		var angle := PI * float(i) / 12.0
		var point := tap + Vector3(0, 0.14 + 0.104 * sin(angle), 0.104 * (1.0 - cos(angle)))
		Geo.cylinder(s["brass"], last, point, 0.012, 8, Color.WHITE)
		last = point
	Geo.cylinder(s["brass"], last, last - Vector3.UP * 0.033, 0.014, 10, Color.WHITE)
	Geo.cylinder(s["brass"], tap + Vector3(0, 0.064, 0), tap + Vector3(0.048, 0.064, 0), 0.01, 8, Color.WHITE)
	Geo.cylinder(s["brass"], tap + Vector3(0.048, 0.06, 0), tap + Vector3(0.048, 0.105, 0), 0.008, 8, Color.WHITE)
	Geo.box(s["brass"], tap + Vector3(0.048, 0.106, 0), Vector3(0.031, 0.006, 0.008), Color.WHITE)
	Geo.box(s["brass"], tap + Vector3(0.048, 0.106, 0), Vector3(0.008, 0.006, 0.028), Color.WHITE)
	var mesh := F.commit(s, style, condition)
	Geo.commit(zinc, mesh, Wear.material(style, "zinc", [0.58, 0.61, 0.62], condition), "zinc")
	var result := MeshInstance3D.new()
	result.mesh = mesh
	Wear.seed_node(result, String(e["id"]))
	return result
