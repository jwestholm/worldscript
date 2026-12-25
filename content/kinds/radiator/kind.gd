extends RefCounted
## Gjutjärnselement från 1912 (lokalt -z = väggen): sektioner med två rundade pelare var, nav uppe och nere,
## ventil med ratt, konsoler i väggen. Målat många gånger; färgen flagnar mot rosten och smutsen lägger sig
## ovanpå (motorns slitage, material cast_paint). Variant 0 = vit, 1 = mintgrön. Skick: params.condition.
const Prop = preload("res://content/kinds/_shared/prop.gd")
const Geo = preload("res://engine/presentation/geo.gd")
const Wear = preload("res://engine/presentation/wear.gd")

const SECTIONS := 14
const W := 0.96
const Y0 := 0.12
const Y1 := 0.74


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v := int(e.get("variant", 0))
	var cond := snappedf(clampf(float(p.get("condition", 0.9)), 0.0, 1.0), 0.1)
	var key := "radiator:%d:%.1f" % [v, cond]
	return Prop.instance_aged(e, style, key, func() -> ArrayMesh: return _build(v, cond, style))


static func _build(v: int, cond: float, style: Object) -> ArrayMesh:
	var paint := Color(0.8, 0.79, 0.74) if v == 0 else Color(0.56, 0.64, 0.57)
	var body := Geo.begin()
	var iron := Geo.begin()
	var white := Color.WHITE
	var pitch := W / SECTIONS
	var ring: Array = []
	ring.resize(14)
	ring.fill(white)
	var rc := [ring, ring, ring, ring, ring]
	for i in SECTIONS:
		var x := -W * 0.5 + pitch * (i + 0.5)
		# två pelare per sektion, rundade (8 sidor), lite tjockare mot naven
		for zc in [-0.035, 0.015]:
			# (14 sidor och fem ringar: med 8 sidor såg elementen kantiga ut)
			Geo.tube(body, [Vector3(x, Y0 + 0.03, zc), Vector3(x, Y0 + 0.1, zc), Vector3(x, (Y0 + Y1) * 0.5, zc), Vector3(x, Y1 - 0.1, zc), Vector3(x, Y1 - 0.03, zc)],
				[0.022, 0.0195, 0.0185, 0.0195, 0.022], 14, rc, 0.0)
		# naven: korta, tjocka cylindrar längs x som binder ihop sektionerna, och den gjutna kappan överst
		for y in [Y0 + 0.02, Y1 - 0.02]:
			Geo.cylinder(body, Vector3(x - pitch * 0.5, y, -0.01), Vector3(x + pitch * 0.5, y, -0.01), 0.026, 14, white, false)
		Geo.box(body, Vector3(x, Y1 + 0.004, -0.01), Vector3(pitch * 0.46, 0.008, 0.042), white)
		# fötter på varannan
		if i % 4 == 0 or i == SECTIONS - 1:
			Geo.box(body, Vector3(x, Y0 * 0.5, -0.01), Vector3(0.014, Y0 * 0.5, 0.03), white)
	# ändpluggar
	for sx in [-1.0, 1.0]:
		for y in [Y0 + 0.02, Y1 - 0.02]:
			Geo.cylinder(body, Vector3(sx * W * 0.5, y, -0.01), Vector3(sx * (W * 0.5 + 0.012), y, -0.01), 0.022, 12, white, false)
	# rör från golvet och ventil med ratt (vänster), returrör (höger)
	var vx := -W * 0.5 - 0.06
	Geo.cylinder(iron, Vector3(vx, -0.02, -0.05), Vector3(vx, Y1 - 0.02, -0.05), 0.013, 10, white, false)
	Geo.cylinder(iron, Vector3(vx, Y1 - 0.02, -0.05), Vector3(-W * 0.5, Y1 - 0.02, -0.02), 0.013, 10, white, false)
	Geo.cylinder(iron, Vector3(vx, Y1 - 0.06, -0.05), Vector3(vx, Y1 + 0.03, -0.05), 0.022, 14, white, false)
	Geo.cylinder(iron, Vector3(vx, Y1 + 0.03, -0.05), Vector3(vx, Y1 + 0.05, -0.05), 0.006, 6, white, false)
	Geo.cylinder(iron, Vector3(vx, Y1 + 0.05, -0.05), Vector3(vx, Y1 + 0.062, -0.05), 0.032, 18, white, false)
	var rx := W * 0.5 + 0.05
	Geo.cylinder(iron, Vector3(rx, -0.02, -0.05), Vector3(rx, Y0 + 0.02, -0.05), 0.013, 10, white, false)
	Geo.cylinder(iron, Vector3(rx, Y0 + 0.02, -0.05), Vector3(W * 0.5, Y0 + 0.02, -0.02), 0.013, 10, white, false)
	# konsoler som håller elementet mot väggen
	for bx in [-W * 0.3, W * 0.3]:
		Geo.box(iron, Vector3(bx, Y1 - 0.08, -0.07), Vector3(0.012, 0.02, 0.025), white)
	var mesh := ArrayMesh.new()
	Geo.commit(body, mesh, Wear.material(style, "cast_paint", [paint.r, paint.g, paint.b], cond, Vector3(vx, Y1, -0.05)), "body")
	Geo.commit(iron, mesh, Wear.material(style, "iron", [0.22, 0.2, 0.19], minf(1.0, cond + 0.1)), "iron")
	return mesh
