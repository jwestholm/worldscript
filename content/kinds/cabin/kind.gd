extends RefCounted
## Svensk stuga: lockpanel (falurött som standard), vita knutar, vindskivor och fönsterfoder,
## sadeltak, skorsten. lit = varmt ljus i fönstren, smoke = rök ur skorstenen.
## Lokalt: X = längd, Z = djup, framsidan (dörren) mot +Z.

const Geo = preload("res://engine/presentation/geo.gd")
const COLORS := {
	"falu_red": Color(0.50, 0.11, 0.07), "ochre": Color(0.78, 0.58, 0.24),
	"white": Color(0.88, 0.87, 0.83), "grey": Color(0.46, 0.43, 0.40),
}
const WHITE := Color(0.92, 0.91, 0.87)
const ROOF := Color(0.16, 0.16, 0.17)
const PLINTH := Color(0.42, 0.42, 0.41)
const DOOR := Color(0.14, 0.24, 0.19)


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var hw: float = float(p["length_m"]) * 0.5
	var hd: float = float(p["depth_m"]) * 0.5
	var wall: float = p["wall_m"]
	var y0 := 0.35
	var yw := y0 + wall
	var yr := yw + hd * 0.72
	var oh := 0.4
	var snow: float = style.snow_ground
	var wall_c: Color = COLORS.get(p["color"], COLORS["falu_red"])
	var lit: bool = p["lit"]
	var walls := Geo.begin()
	var vc := Geo.begin()
	var glass := Geo.begin()
	# grund och väggar
	Geo.box(vc, Vector3(0, y0 * 0.5 - 0.1, 0), Vector3(hw + 0.05, y0 * 0.5 + 0.1, hd + 0.05), PLINTH)
	Geo.box(walls, Vector3(0, y0 + wall * 0.5, 0), Vector3(hw, wall * 0.5, hd), wall_c, Basis(), 1.0)
	for sx in [-1.0, 1.0]:
		Geo.tri(walls, Vector3(sx * hw, yw, -hd), Vector3(sx * hw, yw, hd), Vector3(sx * hw, yr, 0), Vector3(sx, 0, 0), wall_c, 1.0)
	# vita knutar
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Geo.box(vc, Vector3(sx * (hw - 0.06), y0 + wall * 0.5, sz * (hd - 0.06)), Vector3(0.1, wall * 0.5 + 0.02, 0.1), WHITE)
	# tak
	var rise := yr - yw
	var ang := atan2(rise, hd)
	var slope := sqrt(hd * hd + rise * rise)
	for sz in [-1.0, 1.0]:
		var down := Vector3(0, -sin(ang), sz * cos(ang))
		var up := Vector3(0, cos(ang), sz * sin(ang))
		var b := Basis(up.cross(down), up, down)
		var c := Vector3(0, yr, 0) + down * (slope + oh) * 0.5 + up * 0.08
		Geo.box(vc, c, Vector3(hw + oh, 0.07, (slope + oh) * 0.5), ROOF, b)
		if snow > 0.3:
			Geo.box(vc, c + up * (0.07 + 0.08 * snow), Vector3(hw + oh - 0.02, 0.08 * snow + 0.01, (slope + oh) * 0.5 - 0.03), style.c("snow"), b)
		# vindskivor (vita) längs gavlarna
		for sx in [-1.0, 1.0]:
			Geo.box(vc, Vector3(sx * (hw + oh - 0.03), 0, 0) + Vector3(0, yr, 0) + down * (slope + oh) * 0.5, Vector3(0.03, 0.12, (slope + oh) * 0.5), WHITE, b)
		# takfotsbräda
		Geo.box(vc, Vector3(0, yw - 0.08, sz * (hd + 0.03)), Vector3(hw + 0.02, 0.09, 0.03), WHITE)
	# skorsten
	var chx := hw * 0.35
	var chy0 := yr - 0.6
	var chy1 := yr + 0.85
	Geo.box(vc, Vector3(chx, (chy0 + chy1) * 0.5, -0.2), Vector3(0.24, (chy1 - chy0) * 0.5, 0.24), Color(0.86, 0.85, 0.82))
	Geo.box(vc, Vector3(chx, chy1 + 0.03, -0.2), Vector3(0.29, 0.03, 0.29), Color(0.12, 0.12, 0.12))
	if snow > 0.3:
		Geo.box(vc, Vector3(chx, chy1 + 0.07 + 0.03 * snow, -0.2), Vector3(0.27, 0.04 * snow, 0.27), style.c("snow"))
	# dörr, trappsten, fönster
	var door_x := hw * 0.08 if hw > 2.6 else -hw * 0.45
	_door(vc, Vector3(door_x, y0, hd), Vector3(0, 0, 1))
	Geo.box(vc, Vector3(door_x, y0 * 0.5 - 0.05, hd + 0.45), Vector3(0.65, y0 * 0.5, 0.35), PLINTH.lightened(0.08))
	var wy := y0 + wall * 0.38
	var wins: Array = []
	if hw > 2.6:
		wins.append([Vector3(-hw * 0.58, wy, hd), Vector3(0, 0, 1)])
		wins.append([Vector3(hw * 0.62, wy, hd), Vector3(0, 0, 1)])
		wins.append([Vector3(-hw * 0.4, wy, -hd), Vector3(0, 0, -1)])
		wins.append([Vector3(hw * 0.45, wy, -hd), Vector3(0, 0, -1)])
	else:
		wins.append([Vector3(hw * 0.4, wy, hd), Vector3(0, 0, 1)])
		wins.append([Vector3(0, wy, -hd), Vector3(0, 0, -1)])
	for sx in [-1.0, 1.0]:
		wins.append([Vector3(sx * hw, wy, 0), Vector3(sx, 0, 0)])
	for w in wins:
		_window(vc, glass, w[0], w[1])
	var mesh := ArrayMesh.new()
	Geo.commit(walls, mesh, style.tex_mat("panel", _panel_texture, 0.9))
	Geo.commit(vc, mesh, style.vc_mat("paint", 0.8))
	Geo.commit(glass, mesh, _glass_mat(style, lit))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	if lit:
		for w in wins:
			if (w[1] as Vector3).z > 0.5:
				var l := OmniLight3D.new()
				l.light_color = Color(1.0, 0.72, 0.42)
				l.light_energy = 0.9 + 1.4 * style.dark
				l.omni_range = 4.5 + 3.0 * style.dark
				l.position = (w[0] as Vector3) + (w[1] as Vector3) * 0.9
				root.add_child(l)
	if p["smoke"]:
		var sm := _smoke(style)
		sm.position = Vector3(chx, chy1 + 0.15, -0.2)
		root.add_child(sm)
	root.set_meta("blocks", {"hw": hw + 0.1, "hd": hd + 0.1})
	return root


static func _frame_basis(n: Vector3) -> Basis:
	var x := Vector3.UP.cross(n).normalized()
	return Basis(x, Vector3.UP, n)


static func _window(vc: SurfaceTool, glass: SurfaceTool, at: Vector3, n: Vector3) -> void:
	var b := _frame_basis(n)
	var w := 0.46
	var h := 0.52
	var c := at + n * 0.01 + Vector3(0, h, 0)
	# foder
	for s in [-1.0, 1.0]:
		Geo.box(vc, c + b.x * s * (w + 0.05), Vector3(0.06, h + 0.1, 0.04), WHITE, b)
		Geo.box(vc, c + Vector3.UP * s * (h + 0.05), Vector3(w + 0.11, 0.06, 0.04), WHITE, b)
	Geo.box(vc, c - Vector3.UP * (h + 0.12) + n * 0.04, Vector3(w + 0.14, 0.03, 0.08), WHITE, b)
	# spröjs
	Geo.box(vc, c + n * 0.01, Vector3(0.025, h, 0.02), WHITE, b)
	Geo.box(vc, c + n * 0.01, Vector3(w, 0.025, 0.02), WHITE, b)
	Geo.quad(glass, c + n * 0.005, b.x * w, Vector3.UP * h, Color(1, 1, 1))


static func _door(vc: SurfaceTool, at: Vector3, n: Vector3) -> void:
	var b := _frame_basis(n)
	var c := at + Vector3(0, 0.98, 0)
	Geo.box(vc, c + n * 0.02, Vector3(0.45, 0.98, 0.03), DOOR, b)
	for s in [-1.0, 1.0]:
		Geo.box(vc, c + b.x * s * 0.52, Vector3(0.07, 1.05, 0.05), WHITE, b)
	Geo.box(vc, c + Vector3.UP * 1.04, Vector3(0.59, 0.07, 0.05), WHITE, b)
	Geo.box(vc, c + b.x * 0.33 + n * 0.07, Vector3(0.03, 0.03, 0.03), Color(0.7, 0.68, 0.6), b)


static func _glass_mat(style: Object, lit: bool) -> Material:
	return style.cached("cabin_glass:%s" % lit, func() -> StandardMaterial3D:
		var boost: float = 1.0 + 1.5 * style.dark
		var m := StandardMaterial3D.new()
		if lit:
			m.albedo_color = Color(0.9, 0.7, 0.45)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.68, 0.36)
			m.emission_energy_multiplier = 2.2 * boost
			m.roughness = 0.3
		else:
			m.albedo_color = Color(0.05, 0.07, 0.09)
			m.metallic = 0.3
			m.roughness = 0.06
		return m)


## Lockpanel: breda bräder med smala lister, 1 m per textur.
static func _panel_texture() -> Texture2D:
	var n := 128
	var img := Geo.image(n, Color(0.82, 0.82, 0.82))
	var r := Geo.stream(0xB0A2D)
	for x in n:
		var g := 0.8 + 0.06 * sin(x * 0.9) + r.rng(-0.03, 0.03)
		for y in n:
			img.set_pixel(x, y, Color(g, g, g) * (0.97 + 0.03 * sin(y * 0.21 + x)))
	for k in 5:
		var x0 := int(k * n / 5.0)
		for x in range(x0, x0 + 7):
			var g := 0.95 if x < x0 + 6 else 0.5
			for y in n:
				img.set_pixel(x % n, y, Color(g, g, g))
		for y in n:
			img.set_pixel((x0 + 7) % n, y, Color(0.6, 0.6, 0.6))
	return Geo.to_texture(img)


static func _smoke(style: Object) -> GPUParticles3D:
	var ps := GPUParticles3D.new()
	ps.name = "Smoke"
	ps.amount = 40
	ps.lifetime = 7.0
	ps.preprocess = 7.0
	ps.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(16, 16, 16))
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 9.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 0.9
	var w: float = style.wind
	pm.gravity = Vector3(0.35 * w + 0.05, 0.28, 0.12 * w)
	pm.damping_min = 0.15
	pm.damping_max = 0.3
	pm.scale_min = 0.5
	pm.scale_max = 0.8
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(1, 1.0))
	curve.max_value = 1.0
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.55, 0.56, 0.0))
	g.set_color(1, Color(0.8, 0.8, 0.82, 0.0))
	g.add_point(0.08, Color(0.5, 0.5, 0.52, 0.5))
	g.add_point(0.5, Color(0.7, 0.7, 0.72, 0.28))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	ps.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 2.6)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1).darkened(0.7 * style.dark)
	m.albedo_texture = style.texture("puff", _puff_texture)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	ps.draw_pass_1 = q
	return ps


static func _puff_texture() -> Texture2D:
	var n := 64
	var img := Geo.image(n, Color(1, 1, 1, 0))
	var nz := FastNoiseLite.new()
	nz.frequency = 0.09
	for x in n:
		for y in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (0.65 + 0.35 * nz.get_noise_2d(x, y))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	return Geo.to_texture(img)
