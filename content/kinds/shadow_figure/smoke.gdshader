shader_type spatial;
// Rökbollar runt skuggfiguren (partiklar, alltid vända mot kameran): mjuka, mörka, brusiga i kanten.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform float alpha = 1.0;
uniform vec3 smoke_color = vec3(0.008, 0.007, 0.008);
varying float seed;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	seed = INSTANCE_CUSTOM.y;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = fbm4(UV * 2.7 + vec2(seed * 31.0, seed * 17.0) + vec2(TIME * 0.12, -TIME * 0.2));
	float a = smoothstep(1.0, 0.15, length(p) + n * 0.45);
	ALBEDO = smoke_color;
	ALPHA = clamp(a * COLOR.a * alpha * 0.85, 0.0, 1.0);
}
