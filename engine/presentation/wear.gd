extends RefCounted
## Slitage (motor): ett material ("porcelain", "chrome" ...) i en färg och ett skick blir ett material för
## shaders/worn.gdshader. Skick: 0 = nytt, 0.3 = använt, 0.6 = ovårdat, 0.85 = förfallet, 1 = förstört.
## Materialen och hur de åldras står i materials.json. Materialen delas (cachas) per hink av skicket; varje
## föremål får sitt eget mönster via `seed(node, id)`.

const SHADER := preload("res://engine/presentation/shaders/worn.gdshader")
const TABLE := "res://engine/presentation/materials.json"

static var _table: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(TABLE)) == OK:
			_table = (j.data as Dictionary).get("materials", {})
	return _table


## Skickets parametrar för ett material: {wear, grime, rust, chips, cracks, yellow, streak}
static func params(material: String, condition: float) -> Dictionary:
	var m: Dictionary = table().get(material, table().get("paint", {}))
	var ages: Dictionary = m.get("ages", {})
	var c := clampf(condition, 0.0, 1.0)
	var curve := func(a: float, b: float) -> float: return clampf((c - a) / (b - a), 0.0, 1.0)
	return {
		"wear": c,
		"grime": float(ages.get("grime", 0.0)) * (0.2 * curve.call(0.1, 0.4) + 0.8 * curve.call(0.3, 0.8)),
		"rust": float(ages.get("rust", 0.0)) * curve.call(0.35, 1.0),
		"chips": float(ages.get("chips", 0.0)) * curve.call(0.45, 1.0),
		"cracks": float(ages.get("cracks", 0.0)) * curve.call(0.6, 1.0) * 0.6,
		"yellow": float(ages.get("yellow", 0.0)) * curve.call(0.2, 0.9) * 0.7,
		"streak": float(ages.get("streak", 0.0)) * curve.call(0.4, 0.9),
	}


## Material (cachat i stilen om den finns). color: [r,g,b]. streak_pos: lokal punkt som rost/kalk rinner från.
static func material(style: Object, material_id: String, color: Array, condition: float, streak_pos := Vector3(0, -10, 0)) -> ShaderMaterial:
	var bucket := snappedf(clampf(condition, 0.0, 1.0), 0.1)
	var key := "worn:%s:%s:%.1f:%s" % [material_id, Color(color[0], color[1], color[2]).to_html(false), bucket, str(streak_pos.snapped(Vector3.ONE * 0.01))]
	var make := func() -> ShaderMaterial:
		var m: Dictionary = table().get(material_id, {})
		var p := params(material_id, bucket)
		var sm := ShaderMaterial.new()
		sm.shader = SHADER
		sm.set_shader_parameter("base_color", Color(color[0], color[1], color[2]))
		sm.set_shader_parameter("metal", float(m.get("metal", 0.0)))
		sm.set_shader_parameter("gloss_new", float(m.get("gloss", 0.5)))
		var u: Array = m.get("under", [0.1, 0.1, 0.1])
		sm.set_shader_parameter("under_color", Color(u[0], u[1], u[2]))
		for k in ["wear", "grime", "rust", "chips", "cracks", "yellow", "streak"]:
			sm.set_shader_parameter(k, float(p[k]))
		sm.set_shader_parameter("streak_pos", streak_pos)
		return sm
	if style != null and style.has_method("cached"):
		return style.cached(key, make)
	return make.call()


## Eget mönster per föremål (samma material, olika fläckar).
static func seed_node(n: Node, id: String) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).set_instance_shader_parameter("seed", float(absi(hash(id)) % 1000) * 0.37)
	for c in n.get_children():
		seed_node(c, id)
