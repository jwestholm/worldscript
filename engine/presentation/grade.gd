extends CanvasLayer
## Färgkorrigering över hela bilden efter stämningens "grade" (shaders/grade.gdshader). Ligger under texter
## och menyer (layer -1 relativt dem). Osynlig när ingen grade är satt, så den kostar inget då.

var rect: ColorRect
var mat: ShaderMaterial
var t := 0.0
const KEYS := ["saturation", "contrast", "brightness", "sepia", "grain", "vignette", "aberration", "flicker"]


func _init() -> void:
	layer = -1
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = preload("res://engine/presentation/shaders/grade.gdshader")
	rect.material = mat
	add_child(rect)
	visible = false


func configure(g: Dictionary) -> void:
	visible = not g.is_empty()
	for k in KEYS:
		var def := 1.0 if k in ["saturation", "contrast", "brightness"] else 0.0
		mat.set_shader_parameter(k, float(g.get(k, def)))
	var tn: Array = g.get("tint", [1.0, 1.0, 1.0])
	mat.set_shader_parameter("tint", Vector3(float(tn[0]), float(tn[1]), float(tn[2])))


func _process(delta: float) -> void:
	if visible:
		t += delta
		mat.set_shader_parameter("time_s", t)
