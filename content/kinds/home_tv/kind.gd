extends RefCounted
## Modern platt-TV (lokalt: skärmen mot +z, origo på golvet eller på möbeln den står på, data.base_y lyfter).
##   0: 55" på en mittfot (platta och hals i mörk metall)
##   1: 65" på två smala fötter nära kortsidorna (V-formade blad)
##   2: 43" på väggen (lokalt -z = väggen, origo på golvet vid väggen), lite ut från väggen på ett fäste.
##      TV:n hänger i noden "Hang" (fästets punkt) så att den kan gunga och ramla ner.
## Ytor: "plastic" (ram och bakstycke), "screen" (panelen som en egen tunn låda framtill), "metal" (fot, fäste).
## data.on visar en lugn bild (screen.gdshader).

const Geo = preload("res://engine/presentation/geo.gd")
const H = preload("res://content/kinds/_shared/home_furn.gd")
const HauntNode = preload("res://content/kinds/_shared/haunt_node.gd")
const SCREEN = preload("res://content/kinds/home_tv/screen.gdshader")

## diagonal i tum per variant
const INCH := [55.0, 65.0, 43.0]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var v: int = clampi(int(e.get("variant", 0)), 0, 2)
	var on: bool = bool(p.get("on", false))
	var base_y: float = float(p.get("base_y", 0.0))
	var hang_y: float = float(p.get("hang_y", 1.3))
	var mesh: ArrayMesh = style.cached("home_tv:%d:%s" % [v, str(on)], func() -> ArrayMesh: return _build(v, on, style))
	var root: Node3D = HauntNode.new()
	if v == 2:
		# fästet sitter i väggen; TV:n hänger i fästets överkant
		var bracket: ArrayMesh = style.cached("home_tv:bracket", func() -> ArrayMesh: return _bracket(style))
		var bm := MeshInstance3D.new()
		bm.name = "Bracket"
		bm.mesh = bracket
		bm.position = Vector3(0, hang_y, 0)
		root.add_child(bm)
		var hang := Node3D.new()
		hang.name = "Hang"
		hang.position = Vector3(0, hang_y + 0.1, 0.03)
		root.add_child(hang)
		var mi := MeshInstance3D.new()
		mi.name = "Body"
		mi.mesh = mesh
		mi.position = Vector3(0, -0.1, 0)
		hang.add_child(mi)
	else:
		var mi := MeshInstance3D.new()
		mi.name = "Body"
		mi.mesh = mesh
		mi.position = Vector3(0, base_y, 0)
		root.add_child(mi)
	return root


## Bredd och höjd på bildytan (16:9) för en diagonal i tum.
static func panel_size(inch: float) -> Vector2:
	var d: float = inch * 0.0254
	var k: float = d / sqrt(16.0 * 16.0 + 9.0 * 9.0)
	return Vector2(16.0 * k, 9.0 * k)


## Variant 0 och 1: origo på golvet under foten. Variant 2: origo i TV:ns mitt, baksidan vid z = 0.
static func _build(v: int, on: bool, style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	var ps: Vector2 = panel_size(INCH[v])
	var hw: float = ps.x * 0.5
	var hh: float = ps.y * 0.5
	var bez: float = 0.006 if v != 2 else 0.008
	var chin: float = 0.012 if v == 0 else bez
	var yc: float = 0.0
	var zf: float = 0.0
	match v:
		0:
			yc = 0.085 + chin + hh
			zf = 0.03
		1:
			yc = 0.075 + chin + hh
			zf = 0.02
		2:
			yc = 0.0
			zf = 0.05
	var black := Color(0.035, 0.036, 0.04)
	var back_col := Color(0.11, 0.11, 0.12)
	var plastic: SurfaceTool = H.st(S, "plastic", "plastic")
	var backst: SurfaceTool = H.st(S, H.key("plastic", "plastic_matt"), "plastic_matt")
	# ramen: tunn skiva bakom panelen, lite större (smal svart kant runt bilden, bredare haka för variant 0)
	var fy: float = yc - (chin - bez) * 0.5
	H.rbox(plastic, Vector3(0, fy, zf - 0.0055), Vector3(hw + bez, hh + (bez + chin) * 0.5, 0.0045), 0.003, black, Basis(), 2)
	# panelen
	var scr: SurfaceTool = H.st(S, "screen", "screen")
	H.rbox(scr, Vector3(0, yc, zf - 0.0005), Vector3(hw, hh, 0.0015), 0.0008, Color(0.02, 0.02, 0.025), Basis(), 1)
	# bakstycket: tunt upptill, tjockare låda med elektronik nedtill
	H.rbox(backst, Vector3(0, yc, zf - 0.016), Vector3(hw - 0.004, hh - 0.004, 0.006), 0.004, back_col, Basis(), 2)
	var bx_h: float = hh * 0.62
	var bx_y: float = yc - hh + bx_h + 0.03
	var depth: float = 0.03 if v != 2 else 0.018
	H.rbox(backst, Vector3(0, bx_y, zf - 0.022 - depth), Vector3(hw * 0.72, bx_h, depth), 0.018, back_col, Basis(), 3)
	# en liten vit lampa i hakans mitt och en logga (små separata plastbitar)
	H.rbox(plastic, Vector3(0, yc - hh - chin * 0.55, zf - 0.0004), Vector3(0.012 if v == 0 else 0.008, 0.0012, 0.0012), 0.0005, Color(0.55, 0.55, 0.58), Basis(), 1)
	var metal: SurfaceTool = H.st(S, "metal", "metal_black" if v == 0 else "metal")
	match v:
		0:
			# mittfot: platta på golvet, hals upp till bakstycket
			var gm := Color(0.16, 0.16, 0.17)
			H.rbox(metal, Vector3(0, 0.007, -0.01), Vector3(0.21, 0.007, 0.135), 0.006, gm, Basis(), 2)
			var neck_top: float = bx_y
			var neck_z: float = zf - 0.022 - depth * 2.0 - 0.012
			H.rbox(metal, Vector3(0, (0.014 + neck_top) * 0.5, neck_z), Vector3(0.05, (neck_top - 0.014) * 0.5, 0.012), 0.006, gm, Basis(), 2)
			# kort fläns som bär TV:n framåt
			H.rbox(metal, Vector3(0, bx_y - 0.05, neck_z + 0.004), Vector3(0.07, 0.045, 0.004), 0.003, gm, Basis(), 1)
		1:
			# två V-blad under kortsidorna (sett från sidan): fram och bak ner till golvet
			var silver := Color(0.42, 0.42, 0.44)
			var y0: float = yc - hh - chin
			for sx: float in [-1.0, 1.0]:
				var x: float = sx * (hw - 0.14)
				for sz: float in [1.0, -1.0]:
					var top := Vector3(x, y0 - 0.002, zf - 0.01)
					var bot := Vector3(x + sx * 0.03, 0.004, zf - 0.01 + sz * 0.14)
					var mid := (top + bot) * 0.5
					var dir := (top - bot).normalized()
					var side := Vector3(1, 0, 0)
					var fwd := side.cross(dir).normalized()
					var b := Basis(dir.cross(fwd).normalized(), dir, fwd)
					H.rbox(metal, mid, Vector3(0.006, top.distance_to(bot) * 0.5 + 0.004, 0.011), 0.004, silver, b, 2)
				# liten tvärbit som håller ihop bladen under TV:n
				H.rbox(metal, Vector3(x + sx * 0.003, y0 - 0.006, zf - 0.01), Vector3(0.008, 0.005, 0.03), 0.003, silver, Basis(), 1)
	var mesh: ArrayMesh = H.commit(S, style)
	_screen_mat(mesh, on, ps, style, v)
	return mesh


## Byter skärmytans material mot skärmshadern (per variant: bildens storlek).
static func _screen_mat(mesh: ArrayMesh, on: bool, ps: Vector2, style: Object, v: int) -> void:
	for si: int in mesh.get_surface_count():
		if mesh.surface_get_name(si) == "screen":
			var m: ShaderMaterial = style.cached("home_tv:screen:%d:%s" % [v, str(on)], func() -> ShaderMaterial:
				var sm := ShaderMaterial.new()
				sm.shader = SCREEN
				sm.set_shader_parameter("on", 1.0 if on else 0.0)
				sm.set_shader_parameter("half", ps * 0.5)
				return sm)
			mesh.surface_set_material(si, m)


## Väggfäste (variant 2): platta på väggen och två armar ut till TV:n. Origo i plattans mitt, väggen vid z = 0.
static func _bracket(style: Object) -> ArrayMesh:
	var S: Dictionary = H.surf()
	var st: SurfaceTool = H.st(S, "metal", "metal_black")
	var c := Color(0.08, 0.08, 0.085)
	H.rbox(st, Vector3(0, 0, 0.004), Vector3(0.16, 0.1, 0.004), 0.003, c, Basis(), 1)
	for sx: float in [-1.0, 1.0]:
		H.rbox(st, Vector3(sx * 0.12, 0, 0.018), Vector3(0.012, 0.13, 0.009), 0.003, c, Basis(), 1)
	return H.commit(S, style)
