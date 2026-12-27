extends CanvasLayer
## Färglager över hela bilden för skjutbanor där en kamera letar kulhål i duken (skjutbanans colorsafe-förval,
## mätta på riktiga hål): mörka partier lyfts och röda/blå får lite grönt så att kameran ser hålen. Ögat märker
## knappt "mild"; "strong" behövs för mörka spel. På med --colorsafe <förval> eller demots player.colorsafe.

const SHADER = preload("res://engine/presentation/colorsafe.gdshader")

## [floor (0-255), gamma, green_ratio, green_mix], samma som skjutbanans src/engine/colorsafe.py
const PRESETS := {
	"mild": [32.0, 0.80, 0.40, 0.50],
	"medium": [48.0, 0.65, 0.50, 0.60],
	"strong": [64.0, 0.50, 0.55, 0.70],
}

var preset := "off"
var _rect: ColorRect = null


func setup(p: String) -> void:
	layer = 127 # över allt, även text och fakturor (skjutbanan lyfter den färdiga bilden)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = SHADER
	_rect.material = sm
	add_child(_rect)
	set_preset(p)


func set_preset(p: String) -> void:
	preset = p if PRESETS.has(p) else "off"
	visible = preset != "off"
	if preset == "off" or _rect == null:
		return
	var v: Array = PRESETS[preset]
	var sm := _rect.material as ShaderMaterial
	sm.set_shader_parameter("floor_v", float(v[0]) / 255.0)
	sm.set_shader_parameter("gamma_v", float(v[1]))
	sm.set_shader_parameter("green_ratio", float(v[2]))
	sm.set_shader_parameter("green_mix", float(v[3]))


## Kamerans ljusnivå för en färg (sRGB 0..1), skjutbanans modell: >= 120 bra, < 80 svårt.
static func camera_level(c: Color) -> float:
	return 16.0 * pow(c.r, 2.2) + 115.0 * pow(c.g, 2.2) + 35.0 * pow(c.b, 2.2) + 37.0


## Färgen efter förvalet (samma som shadern), för tester och verktyg.
static func apply_color(c: Color, p: String) -> Color:
	if not PRESETS.has(p):
		return c
	var v: Array = PRESETS[p]
	var fl := float(v[0]) / 255.0
	var gm := float(v[1])
	var r := fl + (1.0 - fl) * pow(clampf(c.r, 0.0, 1.0), gm)
	var g := fl + (1.0 - fl) * pow(clampf(c.g, 0.0, 1.0), gm)
	var b := fl + (1.0 - fl) * pow(clampf(c.b, 0.0, 1.0), gm)
	var want := float(v[2]) * maxf(r, b)
	if g < want:
		g = lerpf(g, want, float(v[3]))
	return Color(r, g, b)
