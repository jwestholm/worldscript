extends CanvasLayer
## Startmeny (demots "start_menu"): ett val per berättelse eller läge, ovanpå världen som visas bakom.
##   {"title": "...", "subtitle": "...", "items": [
##      {"label": "Titta runt", "sub": "En sommardag, guidad, 3 min", "mood": "day_visit", "tour": "titta"},
##      {"label": "Gå själv", "sub": "...", "mood": "day_visit", "free": true, "at": "vy-namn"}, ...]}
## Signalen chosen(item) skickas när ett val görs; demot bestämmer resten (stämning, tur, fri gång).
## Styrs med mus, piltangenter/Enter och styrkors/A. Esc väljer inget (menyn ligger kvar).

signal chosen(item: Dictionary)

var cfg: Dictionary
var box: VBoxContainer
var buttons: Array = []


func setup(config: Dictionary) -> void:
	cfg = config
	layer = 50
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.0, 0.0, 0.45)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)
	var title := Label.new()
	title.text = String(cfg.get("title", ""))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(0.86, 0.83, 0.77))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 6)
	box.add_child(title)
	if String(cfg.get("subtitle", "")) != "":
		var st := Label.new()
		st.text = String(cfg["subtitle"])
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st.add_theme_font_size_override("font_size", 18)
		st.add_theme_color_override("font_color", Color(0.7, 0.68, 0.63))
		box.add_child(st)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	box.add_child(gap)
	for it: Dictionary in cfg.get("items", []):
		var b := Button.new()
		b.text = String(it.get("label", "")) + ("\n" + String(it["sub"]) if String(it.get("sub", "")) != "" else "")
		b.custom_minimum_size = Vector2(520, 64)
		b.add_theme_font_size_override("font_size", 19)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.075, 0.07, 0.82)
		sb.border_color = Color(0.5, 0.46, 0.4, 0.6)
		sb.set_border_width_all(1)
		sb.set_content_margin_all(12)
		var sf: StyleBoxFlat = sb.duplicate()
		sf.bg_color = Color(0.22, 0.2, 0.17, 0.92)
		sf.border_color = Color(0.85, 0.78, 0.62)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sf)
		b.add_theme_stylebox_override("focus", sf)
		b.add_theme_stylebox_override("pressed", sf)
		b.pressed.connect(_pick.bind(it))
		box.add_child(b)
		buttons.append(b)
	var hint := Label.new()
	hint.text = String(cfg.get("hint", "piltangenter/styrkors + Enter/A"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.55, 0.53, 0.5))
	box.add_child(hint)


func open() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not buttons.is_empty():
		(buttons[0] as Button).grab_focus.call_deferred()


func _pick(it: Dictionary) -> void:
	visible = false
	chosen.emit(it)
