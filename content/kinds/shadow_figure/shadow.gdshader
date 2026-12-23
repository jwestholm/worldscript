shader_type spatial;
// Skugga: nästan svart, kanterna löses upp som rök, svagt flimmer.
render_mode unshaded, cull_back, depth_draw_always, blend_mix;
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform float alpha = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float fres = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float smoke = fbm2(wp.xy * 3.0 + vec2(TIME * 0.4, TIME * 0.9)) * 0.5 + 0.5;
	float a = smoothstep(0.05, 0.55, fres) * (0.75 + 0.25 * smoke) * alpha;
	ALBEDO = vec3(0.006, 0.005, 0.006);
	ALPHA = clamp(a * 0.96, 0.0, 1.0);
}
