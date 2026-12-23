shader_type spatial;
// Skugga: nästan svart, kanterna löses upp som rök, svagt flimmer.
render_mode unshaded, cull_back, depth_draw_always, blend_mix;
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform float alpha = 1.0;
uniform float rim_k = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float fres = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float smoke = fbm2(wp.xy * 3.0 + vec2(TIME * 0.4, TIME * 0.9)) * 0.5 + 0.5;
	// kärnan helt tät (inget av väggen bakom lyser igenom), bara kanten löses upp
	float a = smoothstep(0.02, 0.3, fres) * mix(0.8 + 0.2 * smoke, 1.0, smoothstep(0.3, 0.6, fres)) * alpha;
	// en svag kant av ljus runt siluetten: syns som en form i mörkret, inte som en upplyst kropp
	float rim = pow(1.0 - fres, 3.0) * smoothstep(0.02, 0.2, fres);
	ALBEDO = vec3(0.006, 0.005, 0.006) + vec3(0.05, 0.055, 0.065) * rim * rim_k;
	ALPHA = clamp(a, 0.0, 1.0);
}
