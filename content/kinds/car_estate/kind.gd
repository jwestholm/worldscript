extends RefCounted
## Modern kombi i skandinavisk stil, utan märke. Lokalt: fram = +Z, bredd längs X.
## Registreringsskylt fram och bak (svensk stil: vit med blått fält till vänster).

const Geo = preload("res://engine/presentation/geo.gd")
const PAINT := {
	"dark_blue": Color(0.07, 0.12, 0.26), "black": Color(0.03, 0.03, 0.035),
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
	# kaross: nedre del som tvärsnitt bak -> fram (rundade hörn, avsmalnande nos)
	Geo.loft(body, [
		[-2.47, 0.84, 0.40, 1.1, 0.14], [-2.42, 0.91, 0.35, 1.12, 0.16], [-2.3, 0.935, 0.32, 1.06, 0.16], [-2.1, 0.94, 0.32, 1.0, 0.16],
		[1.0, 0.945, 0.32, 0.97, 0.16], [1.7, 0.93, 0.33, 0.93, 0.18], [2.15, 0.9, 0.34, 0.88, 0.2],
		[2.38, 0.85, 0.37, 0.8, 0.2], [2.47, 0.76, 0.43, 0.7, 0.14]], white, 4)
	# kupé: glas (lång takrad = kombi, lutande vindruta)
	Geo.loft(glass, [
		[-2.36, 0.85, 0.97, 1.36, 0.1], [-2.28, 0.8, 0.97, 1.44, 0.12], [-0.2, 0.75, 0.97, 1.45, 0.12],
		[0.35, 0.78, 0.97, 1.3, 0.12], [0.75, 0.82, 0.97, 1.12, 0.08], [1.08, 0.86, 0.97, 0.99, 0.01]], white, 3)
	# tak i lack
	Geo.loft(body, [[-2.27, 0.66, 1.42, 1.485, 0.03], [-2.2, 0.7, 1.42, 1.49, 0.03], [-0.25, 0.68, 1.42, 1.49, 0.03], [0.05, 0.62, 1.4, 1.46, 0.03]], white, 2)
	# B- och C-stolpar i lack
	for z in [-0.72, -1.82]:
		for sx in [-1.0, 1.0]:
			Geo.face4(body, Vector3(sx * 0.875, 0.99, z - 0.07), Vector3(sx * 0.875, 0.99, z + 0.07),
				Vector3(sx * 0.765, 1.43, z + 0.07), Vector3(sx * 0.765, 1.43, z - 0.07), Vector3(0, 1.2, z), white)
	# kromlist vid fönsterlinjen
	for sx in [-1.0, 1.0]:
		Geo.box(chrome, Vector3(sx * 0.9, 0.985, -0.65), Vector3(0.012, 0.012, 1.65), Color(0.6, 0.6, 0.62))
	# takreling
	for sx in [-1.0, 1.0]:
		Geo.box(chrome, Vector3(sx * 0.6, 1.51, -1.1), Vector3(0.025, 0.025, 1.0), Color(0.5, 0.5, 0.52))
	# stötfångare, trösklar, grill (utan märke)
	Geo.loft(trim, [[2.3, 0.87, 0.33, 0.5, 0.08], [2.42, 0.8, 0.36, 0.5, 0.08], [2.49, 0.72, 0.39, 0.49, 0.05]], TRIM, 2)
	Geo.loft(trim, [[-2.5, 0.86, 0.36, 0.52, 0.06], [-2.44, 0.93, 0.33, 0.53, 0.08], [-2.32, 0.95, 0.32, 0.52, 0.08]], TRIM, 2)
	Geo.face4(trim, Vector3(-0.42, 0.52, 2.475), Vector3(0.42, 0.52, 2.475), Vector3(0.4, 0.66, 2.465), Vector3(-0.4, 0.66, 2.465), Vector3(0, 0.6, 0), Color(0.05, 0.05, 0.06))
	for sx in [-1.0, 1.0]:
		Geo.box(trim, Vector3(sx * 0.94, 0.38, 0.0), Vector3(0.02, 0.05, 1.5), TRIM)
	# hjulhus (mörka) och hjul
	for z in [1.5, -1.52]:
		for sx in [-1.0, 1.0]:
			Geo.box(trim, Vector3(sx * 0.87, 0.52, z), Vector3(0.09, 0.2, 0.42), TRIM)
			Geo.cylinder(trim, Vector3(sx * 0.7, 0.36, z), Vector3(sx * 0.95, 0.36, z), 0.36, 24, Color(0.06, 0.06, 0.06))
			Geo.cylinder(chrome, Vector3(sx * 0.955, 0.36, z), Vector3(sx * 0.965, 0.36, z), 0.24, 14, Color(0.55, 0.56, 0.58))
	# backspeglar
	for sx in [-1.0, 1.0]:
		Geo.box(body, Vector3(sx * 0.99, 1.05, 0.86), Vector3(0.1, 0.06, 0.05), white)
		Geo.box(trim, Vector3(sx * 0.99, 1.06, 0.81), Vector3(0.09, 0.05, 0.01), TRIM)
	# strålkastare och baklyktor
	for sx in [-1.0, 1.0]:
		Geo.face4(lights, Vector3(sx * 0.48, 0.69, 2.475), Vector3(sx * 0.74, 0.69, 2.445), Vector3(sx * 0.8, 0.76, 2.405), Vector3(sx * 0.5, 0.75, 2.455), Vector3(0, 0.6, 0), white)
		Geo.face4(tail, Vector3(sx * 0.6, 0.86, -2.475), Vector3(sx * 0.86, 0.84, -2.44), Vector3(sx * 0.87, 0.94, -2.44), Vector3(sx * 0.6, 0.93, -2.475), Vector3(0, 0.8, 0), white)
		Geo.face4(tail, Vector3(sx * 0.92, 0.6, -2.3), Vector3(sx * 0.92, 0.6, -2.1), Vector3(sx * 0.92, 0.96, -2.12), Vector3(sx * 0.92, 0.96, -2.3), Vector3(0, 0.8, -2.2), white)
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
		var t := 0.09 * k
		Geo.loft(sn, [[-2.18, 0.5, 1.47, 1.48 + t * 0.6, 0.04], [-2.0, 0.64, 1.47, 1.49 + t, 0.08], [-0.4, 0.64, 1.47, 1.49 + t, 0.08], [-0.05, 0.5, 1.45, 1.47 + t * 0.5, 0.04]], s, 3)
		Geo.loft(sn, [[1.12, 0.7, 0.94, 0.97 + t * 0.6, 0.06], [1.4, 0.8, 0.93, 0.96 + t * 0.8, 0.08], [2.1, 0.74, 0.86, 0.89 + t * 0.6, 0.08], [2.3, 0.6, 0.8, 0.82 + t * 0.3, 0.05]], s, 3)
		var sm := ArrayMesh.new()
		Geo.commit(sn, sm, style.vc_mat("snowcap", 0.8))
		var smi := MeshInstance3D.new()
		smi.mesh = sm
		root.add_child(smi)
	var plate: String = p.get("plate", "ABC 123")
	_plate(root, plate, Vector3(0, 0.44, 2.5), 0.0)
	_plate(root, plate, Vector3(0, 0.66, -2.48), PI)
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
