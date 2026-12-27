extends RefCounted
## Markering använder den ritade geometrin som träffyta, även i MultiMesh.

var selected := ""
var _mark: MeshInstance3D
var _label: Label


func setup(layer: CanvasLayer) -> void:
	_label = Label.new()
	layer.add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_label.position += Vector2(10, -68)
	_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	_label.add_theme_constant_override("shadow_offset_x", 2)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	refresh(null, {})


func pick(root: Node3D, cam: Camera3D, screen: Vector2, layout: Dictionary) -> void:
	var start := cam.project_ray_origin(screen)
	var end := start + cam.project_ray_normal(screen) * cam.far
	var best: Dictionary = {"d": INF, "e": {}}
	_ray(root, {}, start, end, best)
	var e: Dictionary = best["e"]
	selected = String(e.get("id", ""))
	refresh(root, layout)


func _ray(node: Node, owner: Dictionary, start: Vector3, end: Vector3, best: Dictionary) -> void:
	if node is Node3D and not (node as Node3D).is_visible_in_tree():
		return
	if node.has_meta("entity"):
		owner = node.get_meta("entity")
	if node is MeshInstance3D and node.mesh != null and node != _mark:
		_mesh_ray(node.mesh, node.global_transform, owner, start, end, best)
	elif node is MultiMeshInstance3D and node.has_meta("ws_edit_entities"):
		var group: MultiMeshInstance3D = node
		if group.get_aabb().intersects_segment(group.to_local(start), group.to_local(end)) != null:
			var entities: Array = group.get_meta("ws_edit_entities")
			for i: int in entities.size():
				var xf := group.global_transform * group.multimesh.get_instance_transform(i)
				_mesh_ray(group.multimesh.mesh, xf, entities[i], start, end, best)
	for child: Node in node.get_children():
		_ray(child, owner, start, end, best)


func _mesh_ray(mesh: Mesh, xf: Transform3D, e: Dictionary, start: Vector3, end: Vector3, best: Dictionary) -> void:
	if is_zero_approx(xf.basis.determinant()):
		return
	var inv := xf.affine_inverse()
	var a := inv * start
	var b := inv * end
	var box_hit: Variant = mesh.get_aabb().grow(0.001).intersects_segment(a, b)
	if box_hit == null or start.distance_squared_to(xf * (box_hit as Vector3)) >= float(best["d"]):
		return
	var faces := mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			var d := start.distance_squared_to(xf * (hit as Vector3))
			if d < float(best["d"]):
				best["d"] = d
				best["e"] = e


func refresh(root: Node3D, layout: Dictionary) -> void:
	if is_instance_valid(_mark):
		_mark.hide()
		_mark.queue_free()
		_mark = null
	var e := {} if selected.is_empty() else preload("res://engine/core/layout.gd").find(layout, selected)
	if e.is_empty():
		selected = ""
		_label.text = "Redigera · klicka för att markera"
		return
	var cat := preload("res://engine/core/catalog.gd").shared()
	var kind: Dictionary = cat.get_entry(cat.resolve(e["kind"], "kind"))
	var editable: bool = bool(kind.get("editable", true)) and kind.get("render") != "surface"
	_label.text = "%s · %s · x %.2f  y %.2f  z %.2f · %.0f°\n%s" % [
		selected, e["kind"], e["x"], e["y"], e["z"], rad_to_deg(float(e["rot"])),
		"Pilar / PgUp / PgDn · Q / E · Shift större steg · Ctrl+S spara" if editable else "Läge styrs av generatorn"]
	var box := _bounds(root, false)
	if not box.has_volume():
		return
	box = box.grow(0.025)
	var wire := ImmediateMesh.new()
	wire.surface_begin(Mesh.PRIMITIVE_LINES)
	for i: int in 8:
		for bit: int in [1, 2, 4]:
			if (i & bit) == 0:
				wire.surface_add_vertex(box.get_endpoint(i))
				wire.surface_add_vertex(box.get_endpoint(i | bit))
	wire.surface_end()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.3, 1.0, 0.8)
	_mark = MeshInstance3D.new()
	_mark.mesh = wire
	_mark.material_override = mat
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_mark)


func _bounds(node: Node, matches: bool) -> AABB:
	if node.has_meta("entity"):
		matches = node.get_meta("entity")["id"] == selected
	if node is MultiMeshInstance3D and node.has_meta("ws_edit_entities"):
		var entities: Array = node.get_meta("ws_edit_entities")
		for i: int in entities.size():
			if entities[i]["id"] == selected:
				return node.global_transform * node.multimesh.get_instance_transform(i) * node.multimesh.mesh.get_aabb()
	var box := AABB()
	if matches and node is MeshInstance3D and node.mesh != null:
		box = node.global_transform * node.get_aabb()
	for child: Node in node.get_children():
		var b := _bounds(child, matches)
		if b.has_surface():
			box = box.merge(b) if box.has_surface() else b
	return box
