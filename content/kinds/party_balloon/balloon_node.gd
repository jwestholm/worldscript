extends Node3D
## Festballongens nod: pop() spräcker den (kroppen och texten försvinner, gummibitar i ballongens färg flyger ut och
## faller, snöret faller ner och tonar bort), sedan tas noden bort.

var popped := false


func pop(toward: Vector3 = Vector3.ZERO) -> void:
	if popped:
		return
	popped = true
	var r := float(get_meta("radius_m", 0.14))
	var col: Color = get_meta("color", Color(0.98, 0.84, 0.3))
	for n: String in ["Body", "Label"]:
		var c := get_node_or_null(n)
		if c != null:
			(c as Node3D).visible = false
	# gummibitarna: en smäll av små flikar som snurrar och faller (fler och större ju större ballongen är)
	var bits := CPUParticles3D.new()
	bits.one_shot = true
	bits.emitting = false
	bits.amount = 18
	bits.lifetime = 1.1
	bits.explosiveness = 1.0
	bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bits.emission_sphere_radius = r * 0.8
	bits.direction = Vector3.UP if toward == Vector3.ZERO else -toward.normalized()
	bits.spread = 180.0
	bits.initial_velocity_min = 1.2 * maxf(r / 0.14, 0.4)
	bits.initial_velocity_max = 3.0 * maxf(r / 0.14, 0.4)
	bits.gravity = Vector3(0, -6.0, 0)
	bits.damping_min = 2.0
	bits.damping_max = 4.0
	bits.angular_velocity_min = -720.0
	bits.angular_velocity_max = 720.0
	bits.scale_amount_min = 0.6
	bits.scale_amount_max = 1.4
	bits.mesh = _shred(r, col)
	add_child(bits)
	bits.emitting = true
	# snöret faller och tonar bort
	var cord := get_node_or_null("Cord") as Node3D
	var tw := create_tween()
	if cord != null:
		tw.tween_property(cord, "position:y", cord.position.y - r * 8.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(cord, "scale", Vector3(1, 0.4, 1), 0.9)
	tw.tween_interval(0.4)
	tw.tween_callback(queue_free)


## En gummiflik: oregelbunden, lite böjd (sönderslitet latex), dubbelsidig.
static func _shred(r: float, col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rad := [1.0, 0.55, 0.9, 0.4, 0.75, 0.62, 0.95]
	var n := rad.size()
	var s := r * 0.2
	for k: int in n:
		var a0 := TAU * float(k) / float(n)
		var a1 := TAU * float(k + 1) / float(n)
		var p0 := Vector3(cos(a0) * s * float(rad[k]), sin(a0) * s * float(rad[k]) * 0.7, 0.0)
		var p1 := Vector3(cos(a1) * s * float(rad[(k + 1) % n]), sin(a1) * s * float(rad[(k + 1) % n]) * 0.7, 0.0)
		p0.z = p0.x * p0.x / s * 0.5
		p1.z = p1.x * p1.x / s * 0.5
		for v: Vector3 in [Vector3.ZERO, p0, p1]:
			st.set_normal(Vector3.BACK)
			st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.4
	m.rim_enabled = true
	m.rim = 0.3
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	return mesh
