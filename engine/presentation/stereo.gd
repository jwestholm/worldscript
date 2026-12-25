extends MeshInstance3D
## 3D-läge (motor): en skärmtäckande yta vid kameran som gör två ögons bilder av den färdiga världsbilden och
## djupet (stereo.gdshader). Av som standard. Lägen: "off", "anaglyph_rg" (röd/grön pappersglasögon, grön lins
## vänster), "anaglyph_rc" (röd/cyan), "rows" (radvis, passiva 3D-skärmar). disp_px: största parallax i
## bildpunkter, zero_m: avståndet där bilden ligger i skärmplanet. Menyer, text och bildfelslagret ritas platt
## ovanpå (de är 2D). Genomskinliga saker (damm, rök) ritas efter och blir platta: det syns knappt.

const SHADER := preload("res://engine/presentation/shaders/stereo.gdshader")
const MODES := ["off", "anaglyph_rg", "anaglyph_rc", "rows"]

var mode := "off"
var _mat: ShaderMaterial


func _init() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	mesh = qm
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = -100 # före övriga genomskinliga: de ritas sedan ovanpå (platta)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0 # alltid med, var kameran än tittar
	ignore_occlusion_culling = true
	visible = false


## cfg: {mode, disp_px, zero_m, rows_swap}
func configure(cfg: Dictionary) -> void:
	set_mode(String(cfg.get("mode", mode)))
	_mat.set_shader_parameter("disp_px", float(cfg.get("disp_px", 4.0)))
	_mat.set_shader_parameter("zero_m", float(cfg.get("zero_m", 3.0)))
	_mat.set_shader_parameter("rows_swap", bool(cfg.get("rows_swap", false)))


func set_mode(m: String) -> void:
	mode = m if m in MODES else "off"
	visible = mode != "off"
	_mat.set_shader_parameter("mode", MODES.find(mode))


func cycle() -> String:
	set_mode(MODES[(MODES.find(mode) + 1) % MODES.size()])
	return mode
