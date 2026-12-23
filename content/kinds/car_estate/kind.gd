extends RefCounted
## Modern kombi i skandinavisk stil, utan märke. Lokalt: fram = +Z, bredd längs X.
## Registreringsskylt fram och bak (svensk stil: vit med blått fält till vänster).

const Geo = preload("res://engine/presentation/geo.gd")
const PAINT := {
	"dark_blue": Color(0.055, 0.085, 0.17), "black": Color(0.03, 0.03, 0.035),
	"silver": Color(0.62, 0.64, 0.66), "red": Color(0.45, 0.05, 0.05), "white": Color(0.88, 0.88, 0.87),
}
const TRIM := Color(0.04, 0.04, 0.045)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var body := Geo.begin()
	var trim := Geo.begin()
	var glass := Geo.begin()
	var lights := Geo.begin()
	var tail := Geo.begin()
	var chrome := Geo.begin()
	var white := Color(1, 1, 1)
	# kaross: nedre del (avsmalnande nos och bakdel)
	var lb := [Vector3(-0.93, 0.34, -2.38), Vector3(0.93, 0.34, -2.38), Vector3(0.93, 0.34, 2.33), Vector3(-0.93, 0.34, 2.33)]
	var lt := [Vector3(-0.92, 0.98, -2.42), Vector3(0.92, 0.98, -2.42), Vector3(0.9, 0.9, 2.42), Vector3(-0.9, 0.9, 2.42)]
	Geo.hull(body, lb, lt, white)
	# huv/bagagelucka-överdel (lyfter nedre delen mot rutorna)
	Geo.hull(body, [Vector3(-0.9, 0.9, 1.0), Vector3(0.9, 0.9, 1.0), Vector3(0.88, 0.88, 2.42), Vector3(-0.88, 0.88, 2.42)],
		[Vector3(-0.86, 1.0, 1.0), Vector3(0.86, 1.0, 1.0), Vector3(0.84, 0.93, 2.35), Vector3(-0.84, 0.93, 2.35)], white)
	# kupé: glas med tak ovanpå (lång takrad = kombi)
	var gb := [Vector3(-0.88, 0.98, -2.34), Vector3(0.88, 0.98, -2.34), Vector3(0.86, 0.98, 1.0), Vector3(-0.86, 0.98, 1.0)]
	var gt := [Vector3(-0.7, 1.43, -2.22), Vector3(0.7, 1.43, -2.22), Vector3(0.7, 1.43, 0.02), Vector3(-0.7, 1.43, 0.02)]
	Geo.hull(glass, gb, gt, white)
	Geo.hull(body, [Vector3(-0.71, 1.42, -2.25), Vector3(0.71, 1.42, -2.25), Vector3(0.71, 1.42, 0.05), Vector3(-0.71, 1.42, 0.05)],
		[Vector3(-0.68, 1.48, -2.2), Vector3(0.68, 1.48, -2.2), Vector3(0.68, 1.47, -0.02), Vector3(-0.68, 1.47, -0.02)], white)
	# B- och C-stolpar i lack
	for z in [-0.75, -1.85]:
		for sx in [-1.0, 1.0]:
			Geo.face4(body, Vector3(sx * 0.885, 0.99, z - 0.07), Vector3(sx * 0.885, 0.99, z + 0.07),
				Vector3(sx * 0.715, 1.42, z + 0.07), Vector3(sx * 0.715, 1.42, z - 0.07), Vector3(0, 1.2, z), white)
	# takreling
	for sx in [-1.0, 1.0]:
		Geo.box(chrome, Vector3(sx * 0.6, 1.51, -1.1), Vector3(0.025, 0.025, 1.0), Color(0.5, 0.5, 0.52))
	# stötfångare, trösklar, grill (utan märke)
	Geo.box(trim, Vector3(0, 0.42, 2.38), Vector3(0.92, 0.1, 0.06), TRIM)
	Geo.box(trim, Vector3(0, 0.42, -2.42), Vector3(0.92, 0.1, 0.05), TRIM)
	Geo.box(trim, Vector3(0, 0.66, 2.425), Vector3(0.52, 0.13, 0.01), Color(0.06, 0.06, 0.07))
	for sx in [-1.0, 1.0]:
		Geo.box(trim, Vector3(sx * 0.94, 0.38, 0.0), Vector3(0.02, 0.05, 1.5), TRIM)
	# hjulhus (mörka) och hjul
	for z in [1.5, -1.52]:
		for sx in [-1.0, 1.0]:
			Geo.box(trim, Vector3(sx * 0.86, 0.5, z), Vector3(0.09, 0.2, 0.45), TRIM)
			Geo.cylinder(trim, Vector3(sx * 0.7, 0.36, z), Vector3(sx * 0.95, 0.36, z), 0.36, 18, Color(0.06, 0.06, 0.06))
			Geo.cylinder(chrome, Vector3(sx * 0.955, 0.36, z), Vector3(sx * 0.965, 0.36, z), 0.24, 14, Color(0.55, 0.56, 0.58))
	# backspeglar
	for sx in [-1.0, 1.0]:
		Geo.box(body, Vector3(sx * 0.99, 1.06, 0.86), Vector3(0.1, 0.06, 0.05), white)
		Geo.box(trim, Vector3(sx * 0.99, 1.06, 0.81), Vector3(0.09, 0.05, 0.01), TRIM)
	# strålkastare och baklyktor
	for sx in [-1.0, 1.0]:
		Geo.face4(lights, Vector3(sx * 0.58, 0.8, 2.42), Vector3(sx * 0.86, 0.8, 2.41), Vector3(sx * 0.86, 0.87, 2.39), Vector3(sx * 0.58, 0.87, 2.41), Vector3(0, 0.6, 0), white)
		Geo.box(tail, Vector3(sx * 0.86, 1.05, -2.36), Vector3(0.06, 0.32, 0.04), white)
		Geo.box(tail, Vector3(sx * 0.72, 0.93, -2.425), Vector3(0.16, 0.03, 0.01), white)
	var mesh := ArrayMesh.new()
	Geo.commit(body, mesh, _paint_mat(style, p["color"]))
	Geo.commit(trim, mesh, style.vc_mat("car_trim", 0.6))
	Geo.commit(glass, mesh, _glass_mat(style))
	Geo.commit(lights, mesh, _emit_mat(style, "car_head", Color(0.95, 0.95, 1.0), 0.6))
	Geo.commit(tail, mesh, _emit_mat(style, "car_tail", Color(0.6, 0.02, 0.02), 0.25))
	Geo.commit(chrome, mesh, _chrome_mat(style))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	if style.snow_ground > 0.3:
		var sn := Geo.begin()
		var s: Color = style.c("snow")
		var k: float = style.snow_ground
		Geo.box(sn, Vector3(0, 1.5 + 0.05 * k, -1.1), Vector3(0.64, 0.05 * k, 1.08), s)
		Geo.box(sn, Vector3(0, 1.0 + 0.04 * k, 1.7), Vector3(0.8, 0.04 * k, 0.62), s)
		var sm := ArrayMesh.new()
		Geo.commit(sn, sm, style.vc_mat("snowcap", 0.8))
		var smi := MeshInstance3D.new()
		smi.mesh = sm
		root.add_child(smi)
	var plate: String = p.get("plate", "ABC 123")
	_plate(root, plate, Vector3(0, 0.5, 2.445), 0.0)
	_plate(root, plate, Vector3(0, 0.62, -2.465), PI)
	root.set_meta("blocks", {"hw": 1.0, "hd": 2.45})
	return root


static func _plate(root: Node3D, text: String, at: Vector3, rot: float) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation.y = rot
	root.add_child(holder)
	var plate := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.52, 0.11, 0.01)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.95, 0.93)
	m.roughness = 0.4
	bm.material = m
	plate.mesh = bm
	holder.add_child(plate)
	var eu := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.045, 0.11, 0.012)
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = Color(0.0, 0.2, 0.6)
	em.material = m2
	eu.mesh = em
	eu.position = Vector3(-0.2375, 0, 0.001)
	holder.add_child(eu)
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.0012
	l.modulate = Color(0.05, 0.05, 0.05)
	l.outline_size = 0
	l.position = Vector3(0.02, -0.003, 0.007)
	l.shaded = true
	l.double_sided = false
	holder.add_child(l)


static func _paint_mat(style: Object, color: String) -> Material:
	return style.cached("car_paint:" + color, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = PAINT.get(color, PAINT["dark_blue"])
		m.metallic = 0.55
		m.roughness = lerpf(0.28, 0.18, style.wet)
		m.clearcoat_enabled = true
		m.clearcoat = 0.8
		m.clearcoat_roughness = 0.1
		return m)


static func _glass_mat(style: Object) -> Material:
	return style.cached("car_glass", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.03, 0.04, 0.05)
		m.metallic = 0.4
		m.roughness = 0.04
		return m)


static func _chrome_mat(style: Object) -> Material:
	return style.cached("chrome", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.metallic = 0.9
		m.roughness = 0.25
		return m)


static func _emit_mat(style: Object, key: String, c: Color, energy: float) -> Material:
	return style.cached(key, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = energy
		m.roughness = 0.2
		return m)
