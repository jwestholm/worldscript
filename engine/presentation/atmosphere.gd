extends RefCounted
## Himmel, ljus och dimma från stilen. Endast presentation.


static func apply(env: Environment, sun: DirectionalLight3D, style: Object) -> void:
	var p: Dictionary = style.profile
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = style.a("sky_top")
	sky_mat.sky_horizon_color = style.a("sky_horizon")
	sky_mat.ground_horizon_color = style.a("sky_horizon")
	sky_mat.ground_bottom_color = (style.c("ground_a") as Color).darkened(0.6 + 0.35 * style.dark)
	# valfritt: himlens "mark" under horisonten (syns från hög höjd bortom världens kant)
	var sg: Variant = style.a("sky_ground", null)
	if sg is Color:
		sky_mat.ground_bottom_color = sg
		sky_mat.ground_horizon_color = (sg as Color).lerp(style.a("sky_horizon"), 0.6)
		sky_mat.ground_curve = 0.08
	sky_mat.sky_energy_multiplier = float(style.a("sky_energy", 1.0))
	sky_mat.ground_energy_multiplier = float(style.a("sky_energy", 1.0))
	sky_mat.sun_angle_max = lerpf(30.0, 4.0, style.dark)
	var stars := float(style.a("stars", 0.0))
	var clouds := float(style.a("clouds", 0.0))
	if clouds > 0.0:
		# moln på himlen (utdragna i sidled, glesare mot zenit), färgade av stilen; ersätter stjärnorna
		var cc: Color = style.a("cloud_color", Color(1, 1, 1))
		sky_mat.sky_cover = style.texture("clouds_%d_%d" % [int(clouds * 100.0), cc.to_rgba32()], func() -> Texture2D: return _cloud_texture(style.seed, clouds, cc))
		sky_mat.sky_cover_modulate = Color(1, 1, 1, 1)
	elif stars > 0.0:
		sky_mat.sky_cover = style.texture("stars", func() -> Texture2D: return _star_texture(style.seed))
		sky_mat.sky_cover_modulate = Color(1, 1, 1, stars)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(style.a("ambient", 1.0))
	# valfri egen omgivningsfärg (blandas med himlen): himlens blå gör annars skuggor i solnedgång kalla
	var amb_c: Variant = style.a("ambient_color", null)
	if amb_c is Color:
		env.ambient_light_color = amb_c
		env.ambient_light_sky_contribution = float(style.a("ambient_sky", 0.5))
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = float(style.a("exposure", 1.1))
	env.fog_enabled = true
	env.fog_light_color = style.a("fog_color")
	env.fog_density = float(style.a("fog_density", 0.006))
	env.fog_sky_affect = 0.2
	env.fog_aerial_perspective = 0.1
	env.ssao_enabled = bool(p["ssao"])
	# skuggor i hörn, skarvar och under möbler: tätt och kraftigt (det som gör ett rum verkligt), plus
	# finare detalj nära ytor
	env.ssao_radius = float(style.a("ssao_radius", 0.9))
	env.ssao_intensity = float(style.a("ssao_intensity", 2.8))
	env.ssao_power = 1.7
	env.ssao_detail = 1.2
	env.ssao_light_affect = 0.15
	# global belysning (studsljus från fönster och lampor) och studsljus i skärmrymden
	env.sdfgi_enabled = bool(p.get("sdfgi", false)) and bool(style.a("gi", true))
	if env.sdfgi_enabled:
		env.sdfgi_use_occlusion = true
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.15
		env.sdfgi_energy = float(style.a("gi_energy", 1.0))
		env.sdfgi_bounce_feedback = 0.6
	# skärmspeglingar: vattenpölar, blankt linoleum och kakel speglar fönster och lampor
	env.ssr_enabled = bool(p.get("ssr", false))
	if env.ssr_enabled:
		env.ssr_max_steps = int(p.get("ssr_steps", 48))
		env.ssr_fade_in = 0.15
		env.ssr_fade_out = 2.0
		env.ssr_depth_tolerance = 0.3
	env.ssil_enabled = bool(p.get("ssil", false))
	if env.ssil_enabled:
		env.ssil_radius = 4.0
		env.ssil_intensity = float(style.a("ssil", 1.0))
	# färggradering: lite mer kontrast och mindre mättnad (som foton av övergivna hus), ur stilen
	var cg: Dictionary = style.a("grade", {})
	env.adjustment_enabled = not cg.is_empty()
	if env.adjustment_enabled:
		env.adjustment_contrast = float(cg.get("contrast", 1.0))
		env.adjustment_saturation = float(cg.get("saturation", 1.0))
		env.adjustment_brightness = float(cg.get("brightness", 1.0))
	env.glow_enabled = true
	env.glow_intensity = (0.25 + 0.5 * style.dark) * float(style.a("glow", 1.0))
	env.glow_hdr_threshold = float(style.a("glow_threshold", 1.0))
	env.volumetric_fog_enabled = bool(p["volumetric_fog"])
	env.volumetric_fog_density = float(style.a("fog_density", 0.006)) * 0.8
	env.volumetric_fog_albedo = style.a("fog_color")
	sun.rotation_degrees = Vector3(-float(style.a("sun_elevation_deg", 34)), float(style.a("sun_azimuth_deg", 215)), 0)
	sun.light_color = style.a("sun_color")
	# mulet: ingen sol- eller månskiva på himlen
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY if float(style.weather.get("cloud", 0.0)) > 0.5 else DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	sun.light_energy = float(style.a("sun_energy", 2.0))
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if int(p["shadow_splits"]) == 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = float(p["shadow_distance_m"])
	sun.shadow_blur = 1.5


## Mellanläge mellan två stilars ljus (t = 0: a, 1: b) på en himmel som apply redan satt upp med a: himlens färger,
## solens riktning, färg och styrka, omgivningsljus, dimma, exponering och molnens ton. Byter inga texturer.
static func blend(env: Environment, sun: DirectionalLight3D, a: Object, b: Object, t: float) -> void:
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
	if sky_mat != null:
		sky_mat.sky_top_color = (a.a("sky_top") as Color).lerp(b.a("sky_top"), t)
		sky_mat.sky_horizon_color = (a.a("sky_horizon") as Color).lerp(b.a("sky_horizon"), t)
		var ga: Variant = a.a("sky_ground", null)
		var gb: Variant = b.a("sky_ground", null)
		if ga is Color and gb is Color:
			sky_mat.ground_bottom_color = (ga as Color).lerp(gb, t)
			sky_mat.ground_horizon_color = sky_mat.ground_bottom_color.lerp(sky_mat.sky_horizon_color, 0.6)
		else:
			sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
		var se := lerpf(float(a.a("sky_energy", 1.0)), float(b.a("sky_energy", 1.0)), t)
		sky_mat.sky_energy_multiplier = se
		sky_mat.ground_energy_multiplier = se
		sky_mat.sun_angle_max = lerpf(lerpf(30.0, 4.0, a.dark), lerpf(30.0, 4.0, b.dark), t)
		if sky_mat.sky_cover != null and float(a.a("clouds", 0.0)) > 0.0:
			# molnen: samma textur, tonad mot b:s molnfärg (relativt a:s) och mörkare med himlen
			var ca: Color = a.a("cloud_color", Color(1, 1, 1))
			var cb: Color = b.a("cloud_color", ca)
			var m := Color(cb.r / maxf(ca.r, 0.01), cb.g / maxf(ca.g, 0.01), cb.b / maxf(ca.b, 0.01))
			sky_mat.sky_cover_modulate = Color(1, 1, 1).lerp(m, t)
	env.ambient_light_energy = lerpf(float(a.a("ambient", 1.0)), float(b.a("ambient", 1.0)), t)
	var aca: Variant = a.a("ambient_color", null)
	var acb: Variant = b.a("ambient_color", null)
	if aca is Color and acb is Color:
		env.ambient_light_color = (aca as Color).lerp(acb, t)
		env.ambient_light_sky_contribution = lerpf(float(a.a("ambient_sky", 0.5)), float(b.a("ambient_sky", 0.5)), t)
	env.tonemap_exposure = lerpf(float(a.a("exposure", 1.1)), float(b.a("exposure", 1.1)), t)
	env.fog_light_color = (a.a("fog_color") as Color).lerp(b.a("fog_color"), t)
	env.fog_density = lerpf(float(a.a("fog_density", 0.006)), float(b.a("fog_density", 0.006)), t)
	env.glow_intensity = (0.25 + 0.5 * lerpf(a.dark, b.dark, t)) * lerpf(float(a.a("glow", 1.0)), float(b.a("glow", 1.0)), t)
	env.glow_hdr_threshold = lerpf(float(a.a("glow_threshold", 1.0)), float(b.a("glow_threshold", 1.0)), t)
	var ra := Vector3(-float(a.a("sun_elevation_deg", 34)), float(a.a("sun_azimuth_deg", 215)), 0)
	var rb := Vector3(-float(b.a("sun_elevation_deg", 34)), float(b.a("sun_azimuth_deg", 215)), 0)
	sun.rotation_degrees = ra.lerp(rb, t)
	sun.light_color = (a.a("sun_color") as Color).lerp(b.a("sun_color"), t)
	sun.light_energy = lerpf(float(a.a("sun_energy", 2.0)), float(b.a("sun_energy", 2.0)), t)


## Stjärnhimmel som panorama (ekvirektangulär), bara ovanför horisonten.
static func _star_texture(seed_value: int) -> Texture2D:
	var w := 2048
	var h := 1024
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 2600:
		var y := int(h * 0.5 * (1.0 - sqrt(rng.randf())))   # tätare mot zenit, inget under horisonten
		var x := rng.randi_range(0, w - 1)
		var b := pow(rng.randf(), 3.0)
		var c := Color(0.85 + 0.15 * rng.randf(), 0.88 + 0.1 * rng.randf(), 1.0, 0.25 + 0.75 * b)
		img.set_pixel(x, y, c)
		if b > 0.7:
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				img.set_pixel(posmod(x + o.x, w), clampi(y + o.y, 0, h - 1), Color(c.r, c.g, c.b, c.a * 0.35))
	return ImageTexture.create_from_image(img)



## Molntäcke för himlen (ekvirektangulärt, bara övre halvan): brus som är fyra gånger så brett som högt, tröskel efter
## mängden, tunnare nära horisonten och mot zenit; färgen ljusare upptill i varje moln.
static func _cloud_texture(seed_value: int, amount: float, col: Color) -> Texture2D:
	var w := 1024
	var h := 512
	var fn := FastNoiseLite.new()
	fn.seed = seed_value
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = 5
	fn.frequency = 0.012
	fn.frequency = 0.02
	var nimg := fn.get_seamless_image(w / 4, h / 2, false, false, 0.1)
	nimg.resize(w, h / 2, Image.INTERPOLATE_BILINEAR)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var thr := lerpf(0.6, 0.3, clampf(amount, 0.0, 1.0))
	for y in h / 2:
		var elev := 1.0 - float(y) / float(h / 2) # 1 = zenit, 0 = horisonten
		var fade := smoothstep(0.0, 0.08, elev) * (1.0 - 0.5 * smoothstep(0.5, 1.0, elev))
		for x in w:
			var n := nimg.get_pixel(x, y).r
			var a := smoothstep(thr, thr + 0.22, n) * fade
			if a <= 0.004:
				continue
			var hi := smoothstep(thr, thr + 0.4, n)
			var c := col * (0.55 + 0.45 * hi)
			img.set_pixel(x, y, Color(c.r * a, c.g * a, c.b * a, a))
	return ImageTexture.create_from_image(img)
