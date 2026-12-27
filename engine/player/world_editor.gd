extends RefCounted
## Markeringen följer den synliga geometrin, även i MultiMesh.

const Catalog = preload("res://engine/core/catalog.gd")
const Layout = preload("res://engine/core/layout.gd")
const TAB_OFFSETS: Array[Vector2] = [
	Vector2.ZERO, Vector2(18, 0), Vector2(-18, 0), Vector2(0, 18), Vector2(0, -18),
	Vector2(24, 24), Vector2(-24, 24), Vector2(24, -24), Vector2(-24, -24)]

var selected := ""
var _mark: MeshInstance3D
var _panel: PanelContainer
var _label: Label
var _status: String = ""
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _subject: Node3D
var _slot: int = -1
var _dragging: bool = false
var _drag_moved: bool = false
var _drag_anchor: Vector3
var _drag_screen: Vector2
var _drag_transform: Transform3D
var _drag_entity: Dictionary
var _drag_offset := Vector3.ZERO
var _triangles: Dictionary = {}
var _indexed_root: Node3D


func setup(layer: CanvasLayer) -> void:
	_panel = PanelContainer.new()
	layer.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.position += Vector2(10, -20)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.035, 0.06, 0.065, 0.90)
	bg.set_corner_radius_all(5)
	bg.set_content_margin_all(9)
	_panel.add_theme_stylebox_override("panel", bg)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)
	_show_info({})


func reset() -> void:
	cancel_drag()
	_undo.clear()
	_redo.clear()
	selected = ""
	_status = ""
	if _label != null:
		_show_info({})


func saved(layout: Dictionary) -> void:
	_status = "Sparat"
	_show_info({} if selected.is_empty() else Layout.find(layout, selected))


func record(edits: Dictionary, id: String, delta: Vector3, degrees: float) -> bool:
	var before: Variant = edits.get(id)
	var change: Dictionary = (before as Dictionary).duplicate(true) if before is Dictionary else {}
	var old: Array = change.get("move", [0.0, 0.0, 0.0])
	var shift := [snappedf(float(old[0]) + delta.x, 0.000001), snappedf(float(old[1]) + delta.y, 0.000001),
		snappedf(float(old[2]) + delta.z, 0.000001)]
	var old_rot := float(change.get("rot_deg", 0.0))
	var rot := fposmod(old_rot + degrees + 180.0, 360.0) - 180.0
	if shift == old and is_equal_approx(rot, old_rot):
		return false
	change["move"] = shift
	change["rot_deg"] = rot
	var after: Variant = null if shift == [0.0, 0.0, 0.0] and is_zero_approx(rot) else change
	_apply_change(edits, id, after)
	_undo.append({"id": id, "before": before, "after": after})
	_redo.clear()
	_status = ""
	return true


func history_step(edits: Dictionary, redo: bool) -> String:
	var from := _redo if redo else _undo
	if from.is_empty():
		return ""
	var to := _undo if redo else _redo
	var change: Dictionary = from.pop_back()
	var id: String = change["id"]
	_apply_change(edits, id, change["after" if redo else "before"])
	to.append(change)
	_status = ""
	return id


static func _apply_change(edits: Dictionary, id: String, data: Variant) -> void:
	if data == null:
		edits.erase(id)
	else:
		edits[id] = (data as Dictionary).duplicate(true)


static func editable(e: Dictionary) -> bool:
	if e.is_empty():
		return false
	var cat := Catalog.shared()
	var kind: Dictionary = cat.get_entry(cat.resolve(e["kind"], "kind"))
	return bool(kind.get("editable", true)) and kind.get("render") != "surface"


func pick(root: Node3D, cam: Camera3D, screen: Vector2, layout: Dictionary) -> void:
	var e := _hit(root, cam, screen)
	selected = String(e.get("id", ""))
	refresh(root, layout)


func cycle(root: Node3D, cam: Camera3D, screen: Vector2, layout: Dictionary) -> void:
	# Sök bland det som syns runt pekaren. Varje stråle stannar vid sitt främsta träffade objekt.
	var candidates: Array[String] = []
	for offset: Vector2 in TAB_OFFSETS:
		var e := _hit(root, cam, screen + offset)
		if editable(e) and e["id"] not in candidates:
			candidates.append(e["id"])
	if not candidates.is_empty():
		selected = candidates[(candidates.find(selected) + 1) % candidates.size()]
		refresh(root, layout)


func _hit(root: Node3D, cam: Camera3D, screen: Vector2) -> Dictionary:
	var start := cam.project_ray_origin(screen)
	var end := start + cam.project_ray_normal(screen) * cam.far
	var best: Dictionary = {"d": INF, "e": {}}
	_ray(root, {}, start, end, best)
	return best["e"]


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
	var bounds := mesh.get_aabb().grow(0.001)
	var box_hit: Variant = bounds.intersects_segment(a, b)
	if box_hit == null or (not bounds.has_point(a) and start.distance_squared_to(xf * (box_hit as Vector3)) >= float(best["d"])):
		return
	var key := mesh.get_instance_id()
	if not _triangles.has(key):
		_triangles[key] = mesh.generate_triangle_mesh()
	var triangles: TriangleMesh = _triangles[key]
	if triangles == null:
		return
	var hit := triangles.intersect_segment(a, b)
	if not hit.is_empty():
		var d := start.distance_squared_to(xf * (hit["position"] as Vector3))
		if d < float(best["d"]):
			best["d"] = d
			best["e"] = e


func begin_drag(cam: Camera3D, screen: Vector2, entity: Dictionary) -> void:
	if not editable(entity) or not is_instance_valid(_subject):
		return
	var start := _floor_point(cam, screen, float(entity["y"]))
	if start == Vector3.INF:
		return
	_dragging = true
	_drag_entity = entity
	_drag_moved = false
	_drag_anchor = start
	_drag_screen = screen
	_drag_transform = _subject.global_transform
	if _slot >= 0:
		_drag_transform *= (_subject as MultiMeshInstance3D).multimesh.get_instance_transform(_slot)
	_drag_offset = Vector3.ZERO


func is_dragging() -> bool:
	return _dragging


func drag(cam: Camera3D, screen: Vector2) -> void:
	if not _drag_moved and screen.distance_squared_to(_drag_screen) < 16.0:
		return
	var point := _floor_point(cam, screen, _drag_anchor.y)
	if point == Vector3.INF:
		return
	_drag_moved = true
	_drag_offset = (point - _drag_anchor).snapped(Vector3.ONE * 0.01)
	_drag_offset.y = 0.0
	_show_drag(_drag_offset)
	_show_info(_drag_entity, _drag_offset)


func finish_drag() -> Vector3:
	var shift := _drag_offset
	cancel_drag()
	return shift


func cancel_drag() -> void:
	if _dragging:
		_show_drag(Vector3.ZERO)
		_show_info(_drag_entity)
		_drag_entity = {}
	_dragging = false
	_drag_offset = Vector3.ZERO


func _show_drag(offset: Vector3) -> void:
	if is_instance_valid(_subject):
		var preview := _drag_transform
		preview.origin += offset
		if _slot >= 0:
			(_subject as MultiMeshInstance3D).multimesh.set_instance_transform(_slot, _subject.global_transform.affine_inverse() * preview)
		else:
			_subject.global_transform = preview
	if is_instance_valid(_mark):
		_mark.position = offset


static func _floor_point(cam: Camera3D, screen: Vector2, y: float) -> Vector3:
	var origin := cam.project_ray_origin(screen)
	var ray := cam.project_ray_normal(screen)
	if absf(ray.y) < 0.001:
		return Vector3.INF
	var distance := (y - origin.y) / ray.y
	return origin + ray * distance if distance >= 0.0 and distance <= cam.far else Vector3.INF


func refresh(root: Node3D, layout: Dictionary) -> void:
	if root != _indexed_root:
		_triangles.clear()
		_indexed_root = root
	if is_instance_valid(_mark):
		_mark.hide()
		_mark.queue_free()
		_mark = null
	_subject = null
	_slot = -1
	var e := {} if selected.is_empty() else Layout.find(layout, selected)
	_show_info(e)
	if e.is_empty():
		selected = ""
		return
	var box := _bounds(root, false)
	if not box.has_surface():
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
	mat.no_depth_test = true
	_mark = MeshInstance3D.new()
	_mark.top_level = true
	_mark.mesh = wire
	_mark.material_override = mat
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_mark)


func _show_info(e: Dictionary, offset := Vector3.ZERO) -> void:
	if _label == null:
		return
	var label := "Klicka för att markera · Tab nästa · håll höger musknapp för att titta"
	if not e.is_empty():
		label = "%s · %s · x %.2f  y %.2f  z %.2f · %.0f°\n%s" % [
			selected, e["kind"], float(e["x"]) + offset.x, float(e["y"]) + offset.y, float(e["z"]) + offset.z,
			rad_to_deg(float(e["rot"])),
			"Dra eller använd pilar och PgUp/PgDn · Q/E vrider · Tab nästa\nCtrl+Z ångra · Ctrl+Y gör om · Ctrl+S spara"
				if editable(e) else "Läge styrs av generatorn · Tab nästa"]
	if not _status.is_empty():
		label += "\n" + _status
	_label.text = label
	_panel.reset_size()


func _bounds(node: Node, matches: bool) -> AABB:
	if node.has_meta("entity"):
		matches = node.get_meta("entity")["id"] == selected
		if matches and node is Node3D:
			_subject = node
			_slot = -1
	if node is MultiMeshInstance3D and node.has_meta("ws_edit_entities"):
		var entities: Array = node.get_meta("ws_edit_entities")
		for i: int in entities.size():
			if entities[i]["id"] == selected:
				_subject = node
				_slot = i
				return node.global_transform * node.multimesh.get_instance_transform(i) * node.multimesh.mesh.get_aabb()
	var box := AABB()
	if matches and node is MeshInstance3D and node.mesh != null:
		box = node.global_transform * node.get_aabb()
	for child: Node in node.get_children():
		var b := _bounds(child, matches)
		if b.has_surface():
			box = box.merge(b) if box.has_surface() else b
	return box
