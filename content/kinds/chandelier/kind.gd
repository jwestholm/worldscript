extends RefCounted
## Kristallkrona: origo på golvet, pendelns vridpunkt i taket. Kronan är 1,8 m hög från kedjans slut.

const Geo = preload("res://engine/presentation/geo.gd")
const BRASS := Color(0.65, 0.44, 0.19)
const DARK_BRASS := Color(0.39, 0.27, 0.13)
const H := 1.8


func node(_e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var h := float(p.get("ceiling_h", 5.0))
	var drop := clampf(float(p.get("drop_m", 1.2)), 0.25, 4.0)
	var brass := StandardMaterial3D.new()
	brass.vertex_color_use_as_albedo = true
	brass.metallic = 0.68
	brass.roughness = 0.3

	var root := Node3D.new()
	var fixed := Geo.begin()
	Geo.cylinder(fixed, Vector3.ZERO, Vector3.UP * 0.06, 0.17, 24, BRASS)
	var mount := ArrayMesh.new()
	Geo.commit(fixed, mount, brass, "brass")
	var catch_link := Geo.begin()
	_loop(catch_link, Vector3(0.054, -0.076, 0), Vector3.RIGHT, Vector3.UP, 0.051, 0.096, 0.009, BRASS, 14)
	Geo.commit(catch_link, mount, brass, "brass_catch")
	_mesh(root, mount).position.y = h - 0.06

	var pend := Node3D.new()
	pend.name = "Pendant"
	pend.position.y = h - 0.06
	root.add_child(pend)
	var chain := Geo.begin()
	var count := maxi(2, roundi((drop - 0.06) / 0.083))
	var pitch := (drop - 0.06) / count
	for i: int in count:
		var axis := Vector3.RIGHT if i % 2 == 0 else Vector3.FORWARD
		_loop(chain, Vector3.DOWN * (i + 0.5) * pitch, axis, Vector3.UP, 0.037, pitch * 0.65, 0.008, DARK_BRASS, 12)
	var links := ArrayMesh.new()
	Geo.commit(chain, links, brass, "brass_chain")
	_mesh(pend, links)

	var crown := Node3D.new()
	crown.name = "Crown"
	crown.position.y = 0.06 - drop
	pend.add_child(crown)
	_mesh(crown, _crown_mesh(brass, style))
	var lamp := OmniLight3D.new()
	lamp.position.y = -0.5
	lamp.light_color = Color(1.0, 0.82, 0.56)
	lamp.light_energy = 0.42
	lamp.omni_range = 5.0
	crown.add_child(lamp)
	return root


static func _crown_mesh(brass: Material, style: Object) -> ArrayMesh:
	var metal := Geo.begin()
	var glass := Geo.begin()
	Geo.cylinder(metal, Vector3.ZERO, Vector3.DOWN * 1.19, 0.035, 12, BRASS)
	Geo.cylinder(metal, Vector3.DOWN * 0.02, Vector3.DOWN * 0.14, 0.085, 16, DARK_BRASS)
	# Varje våning har en bärande ring, en tunn vulst och en krans med slipade hängen.
	var tiers := [Vector4(1.045, -0.43, 0.37, 32), Vector4(0.74, -0.88, 0.36, 24), Vector4(0.41, -1.34, 0.42, 16)]
	for tier: Vector4 in tiers:
		var radius := tier.x
		var center := Vector3.UP * tier.y
		_loop(metal, center, Vector3.RIGHT, Vector3.BACK, radius, radius, 0.049, BRASS, 48)
		_loop(metal, center + Vector3.UP * 0.047, Vector3.RIGHT, Vector3.BACK, radius - 0.005, radius - 0.005, 0.016, DARK_BRASS, 48)
		var count := int(tier.w)
		for i: int in count:
			var a := TAU * float(i) / count
			var radial := Vector3(cos(a), 0.0, sin(a))
			var at := center + radial * radius
			if i % (count / 4) == 0:
				Geo.cylinder(metal, center + Vector3.UP * 0.31, at, 0.014, 8, BRASS)
			var tip_y := -H if count == 16 and i % 2 == 0 else tier.y - tier.z - 0.022 * float(i % 2)
			_prism(glass, at + Vector3.DOWN * 0.043, Vector3(at.x, tip_y, at.z), a)
	var crystal := StandardMaterial3D.new()
	crystal.vertex_color_use_as_albedo = true
	crystal.albedo_color = Color(0.81, 0.92, 0.96, 0.78)
	crystal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crystal.roughness = 0.09
	crystal.metallic_specular = 0.86
	var mesh := ArrayMesh.new()
	Geo.commit(metal, mesh, brass, "brass")
	Geo.commit(glass, mesh, crystal, "crystal")
	var bulb := Geo.begin()
	Geo.cylinder(bulb, Vector3.DOWN * 0.48, Vector3.DOWN * 0.65, 0.07, 12, Color(1.0, 0.81, 0.52))
	var glow: StandardMaterial3D = style.vc_mat("prop", 0.28).duplicate()
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.72, 0.39)
	glow.emission_energy_multiplier = 0.6
	Geo.commit(bulb, mesh, glow, "lamp")
	return mesh


static func _loop(st: SurfaceTool, at: Vector3, u: Vector3, v: Vector3, ru: float, rv: float,
		wire: float, color: Color, segments: int) -> void:
	var points: Array = []
	var radii: Array = []
	var cols: Array = []
	for i: int in segments + 1:
		var a := TAU * float(i % segments) / segments
		points.append(at + u * cos(a) * ru + v * sin(a) * rv)
		radii.append(wire)
		cols.append([color, color, color, color, color, color])
	Geo.tube(st, points, radii, 6, cols, 0.0)


static func _prism(st: SurfaceTool, top: Vector3, tip: Vector3, angle: float) -> void:
	# Sex plana fasetter med en slipad spets. Ljusa och svala ytor fångar ficklampan.
	var shoulder := top.lerp(tip, 0.76)
	for i: int in 6:
		var a := angle + TAU * i / 6.0
		var b := angle + TAU * ((i + 1) % 6) / 6.0
		var u := Vector3(cos(a), 0, sin(a))
		var v := Vector3(cos(b), 0, sin(b))
		var color := Color(0.72, 0.84, 0.9).lerp(Color.WHITE, 0.25 * float(i % 4))
		Geo.face4(st, top + u * 0.019, shoulder + u * 0.042, shoulder + v * 0.042, top + v * 0.019, shoulder, color)
		Geo.tri(st, tip, shoulder + u * 0.042, shoulder + v * 0.042, (u + v + Vector3.DOWN * 0.6).normalized(), color)
		Geo.tri(st, top, top + u * 0.019, top + v * 0.019, Vector3.UP, color)


static func _mesh(parent: Node3D, mesh: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)
	return mi
