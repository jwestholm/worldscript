extends CanvasLayer
## Läsaren: ett pappersark över bilden med texten på ett läsbart föremål (noder i gruppen "ws_readable" med
## meta "readable" = {title, text, sub, style}). style: "paper" (gulnat brevpapper), "news" (tidningsurklipp,
## spalter), "sign" (tryckt skylt, mörk ram), "certificate" (intyg med ram och sigill), "book" (uppslagen bok, svart band). Inga resurser: färger
## och ramar ritas med Control-noder.
## Spelaren: near(cam) ger närmaste läsbara föremål framför en (inom reach_m), open(info) visar det, close().

const STYLES := {
	"paper": {"bg": Color(0.86, 0.81, 0.68), "ink": Color(0.16, 0.12, 0.08), "frame": Color(0.55, 0.45, 0.3), "w": 640},
	"news": {"bg": Color(0.82, 0.79, 0.7), "ink": Color(0.1, 0.1, 0.09), "frame": Color(0.45, 0.43, 0.38), "w": 760},
	"sign": {"bg": Color(0.9, 0.88, 0.8), "ink": Color(0.08, 0.08, 0.08), "frame": Color(0.12, 0.1, 0.08), "w": 700},
	"certificate": {"bg": Color(0.93, 0.89, 0.76), "ink": Color(0.2, 0.12, 0.06), "frame": Color(0.6, 0.47, 0.2), "w": 680},
	"book": {"bg": Color(0.88, 0.84, 0.72), "ink": Color(0.1, 0.08, 0.06), "frame": Color(0.08, 0.06, 0.05), "w": 720},
}

var reach_m := 1.9
var _box: Control


func _init() -> void:
	layer = 40
	visible = false


func is_open() -> bool:
	return visible


## Närmaste läsbara föremål framför kameran (inom räckhåll och nära blickens mitt), eller null.
func near(cam: Camera3D) -> Node3D:
	if cam == null:
		return null
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best: Node3D = null
	var best_s := 0.0
	for n in get_tree().get_nodes_in_group("ws_readable"):
		var nd := n as Node3D
		if nd == null or not nd.is_visible_in_tree():
			continue
		var at: Vector3 = nd.global_transform * (nd.get_meta("read_at", Vector3.ZERO) as Vector3)
		var to := at - eye
		var d := to.length()
		if d > reach_m or d < 0.05:
			continue
		var dot := to.normalized().dot(fwd)
		if dot < 0.8:
			continue
		var s := dot / (0.3 + d)
		if s > best_s:
			best_s = s
			best = nd
	return best


var _k := 1.0 # fönsterskalan för det öppna pappret


func open(info: Dictionary) -> void:
	if _box != null:
		_box.queue_free()
	var stl: Dictionary = STYLES.get(String(info.get("style", "paper")), STYLES["paper"])
	# allt skalas med fönstret (projektorn 800x600 ska rymma lika mycket som en stor skärm)
	var vp := get_viewport().get_visible_rect().size
	var k := clampf(minf(vp.y / 1000.0, vp.x / (float(stl["w"]) + 360.0)), 0.5, 1.6)
	_k = k
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_box = root
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	# ram (en tjock kant) och papper
	var frame := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = stl["frame"]
	fsb.set_content_margin_all((10.0 if String(info.get("style", "")) != "news" else 2.0) * k)
	fsb.shadow_color = Color(0, 0, 0, 0.6)
	fsb.shadow_size = int(18 * k)
	frame.add_theme_stylebox_override("panel", fsb)
	center.add_child(frame)
	var paper := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = stl["bg"]
	psb.set_content_margin_all(34.0 * k)
	if String(info.get("style", "")) == "certificate":
		psb.border_color = (stl["frame"] as Color).darkened(0.1)
		psb.set_border_width_all(3)
	paper.add_theme_stylebox_override("panel", psb)
	frame.add_child(paper)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", int(12 * k))
	vb.custom_minimum_size = Vector2(float(stl["w"]) * k, 0)
	paper.add_child(vb)
	var ink: Color = stl["ink"]
	if String(info.get("kicker", "")) != "":
		vb.add_child(_label(String(info["kicker"]), 15, ink.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER))
	if String(info.get("title", "")) != "":
		vb.add_child(_label(String(info["title"]), 34 if String(info.get("style", "")) != "news" else 40, ink, HORIZONTAL_ALIGNMENT_CENTER))
	if String(info.get("sub", "")) != "":
		vb.add_child(_label(String(info["sub"]), 18, ink.lightened(0.15), HORIZONTAL_ALIGNMENT_CENTER))
	var rule := ColorRect.new()
	rule.color = ink.lightened(0.4)
	rule.custom_minimum_size = Vector2(0, 2)
	vb.add_child(rule)
	var body := _label(String(info.get("text", "")), 19, ink, HORIZONTAL_ALIGNMENT_LEFT if String(info.get("style", "")) != "certificate" else HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(body)
	if String(info.get("foot", "")) != "":
		vb.add_child(_label(String(info["foot"]), 14, ink.lightened(0.35), HORIZONTAL_ALIGNMENT_RIGHT))
	vb.add_child(_label("E / Esc: lägg tillbaka", 13, ink.lightened(0.45), HORIZONTAL_ALIGNMENT_CENTER))
	visible = true


func close() -> void:
	visible = false
	if _box != null:
		_box.queue_free()
		_box = null


func _label(t: String, size: int, col: Color, align: HorizontalAlignment) -> Label:
	var lb := Label.new()
	lb.text = t
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.horizontal_alignment = align
	lb.add_theme_font_size_override("font_size", maxi(9, roundi(size * _k)))
	lb.add_theme_color_override("font_color", col)
	return lb
