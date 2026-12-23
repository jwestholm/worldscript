extends RefCounted
## Målad fönsterruta: en yta i xy-planet (framsida +z) med shadern window_paint.gdshader.

const SHADER := preload("res://content/kinds/window_paint/window_paint.gdshader")
const MOTIFS := ["flowers", "sun", "boat", "blocks", "birds"]


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(float(p["w"]), float(p["h"]))
	mi.mesh = qm
	var sd := float(p["seed"]) if float(p["seed"]) != 0.0 else float(absi(hash(String(e.get("id", "")))) % 997)
	var m := String(p["motif"])
	var mi_i := MOTIFS.find(m)
	if mi_i < 0:
		mi_i = int(sd) % MOTIFS.size()
	var cond := snappedf(float(p["condition"]), 0.1)
	var key := "window_paint:%d:%.0f:%.1f:%.2f:%.2f" % [mi_i, sd, cond, float(p["w"]), float(p["h"])]
	var mat: ShaderMaterial = style.cached(key, func() -> ShaderMaterial:
		var sm := ShaderMaterial.new()
		sm.shader = SHADER
		sm.set_shader_parameter("motif", mi_i)
		sm.set_shader_parameter("seed", sd)
		sm.set_shader_parameter("condition", cond)
		sm.set_shader_parameter("size", Vector2(float(p["w"]), float(p["h"])))
		return sm)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root
