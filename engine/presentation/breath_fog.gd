extends Node3D
## Andedräkt i kylan (motor): vid varje utandning blåses ett litet ångmoln ut framför ögonen, som stannar i luften
## och sprids medan man går vidare. Syns bara i ljus (breath.gdshader). Två sändare turas om, så att ett nytt
## andetag inte släcker det förra. Barn till kameran; puff(styrka 0..1).

var _em: Array = []
var _next := 0


func _ready() -> void:
	for i in 2:
		var p := GPUParticles3D.new()
		p.name = "Puff%d" % i
		p.amount = 14
		p.lifetime = 1.7
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 0.55
		p.local_coords = false
		p.visibility_aabb = AABB(Vector3(-2, -2, -3), Vector3(4, 4, 4))
		p.position = Vector3(0.0, -0.13, -0.1)
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.015
		pm.direction = Vector3(0.0, 0.05, -1.0)
		pm.spread = 16.0
		pm.initial_velocity_min = 0.6
		pm.initial_velocity_max = 0.95
		pm.damping_min = 0.9
		pm.damping_max = 1.4
		pm.gravity = Vector3(0, 0.06, 0)
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.4
		pm.turbulence_noise_scale = 0.6
		pm.turbulence_influence_min = 0.02
		pm.turbulence_influence_max = 0.06
		pm.scale_min = 0.7
		pm.scale_max = 1.2
		var sc := Curve.new()
		sc.add_point(Vector2(0.0, 0.3))
		sc.add_point(Vector2(0.4, 0.9))
		sc.add_point(Vector2(1.0, 1.5))
		var sct := CurveTexture.new()
		sct.curve = sc
		pm.scale_curve = sct
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0))
		fade.set_color(1, Color(1, 1, 1, 0))
		fade.add_point(0.08, Color(1, 1, 1, 1))
		fade.add_point(0.35, Color(1, 1, 1, 0.45))
		var gt := GradientTexture1D.new()
		gt.gradient = fade
		pm.color_ramp = gt
		p.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.17, 0.17)
		var m := ShaderMaterial.new()
		m.shader = preload("res://engine/presentation/shaders/breath.gdshader")
		q.material = m
		p.draw_pass_1 = q
		add_child(p)
		_em.append(p)


## Ett andetag: styrkan (kylan) avgör hur tätt molnet är.
func puff(strength: float) -> void:
	if strength <= 0.02 or _em.is_empty():
		return
	var p: GPUParticles3D = _em[_next]
	_next = (_next + 1) % _em.size()
	(((p.draw_pass_1 as QuadMesh).material) as ShaderMaterial).set_shader_parameter("density", 0.5 * clampf(strength, 0.0, 1.0))
	p.restart()
	p.emitting = true
