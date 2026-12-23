extends RefCounted
## Himmel, ljus och dimma från stilen. Endast presentation.


static func apply(env: Environment, sun: DirectionalLight3D, style: Object) -> void:
	var p: Dictionary = style.profile
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = style.a("sky_top")
	sky_mat.sky_horizon_color = style.a("sky_horizon")
	sky_mat.ground_horizon_color = style.a("sky_horizon")
	sky_mat.ground_bottom_color = (style.c("ground_a") as Color).darkened(0.6)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(style.a("ambient", 1.0))
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	env.fog_enabled = true
	env.fog_light_color = style.a("fog_color")
	env.fog_density = float(style.a("fog_density", 0.006))
	env.fog_sky_affect = 0.2
	env.fog_aerial_perspective = 0.1
	env.ssao_enabled = bool(p["ssao"])
	env.ssao_radius = 1.5
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.volumetric_fog_enabled = bool(p["volumetric_fog"])
	env.volumetric_fog_density = float(style.a("fog_density", 0.006)) * 0.8
	env.volumetric_fog_albedo = style.a("fog_color")
	sun.rotation_degrees = Vector3(-float(style.a("sun_elevation_deg", 34)), float(style.a("sun_azimuth_deg", 215)), 0)
	sun.light_color = style.a("sun_color")
	sun.light_energy = float(style.a("sun_energy", 2.0))
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if int(p["shadow_splits"]) == 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = float(p["shadow_distance_m"])
	sun.shadow_blur = 1.5
