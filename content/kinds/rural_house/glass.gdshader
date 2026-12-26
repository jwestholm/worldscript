shader_type spatial;
// Fönsterglas: mörkt och speglande på dagen; COLOR.a = tänt (0..1) ger ett varmt sken med gardinkant.
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"
uniform float lit_strength = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float lit = COLOR.a;
	vec3 c = vec3(0.05, 0.06, 0.07) + COLOR.rgb * 0.08;
	// gardiner: ljusare tyg längs sidorna (UV 0..1 över rutan)
	float cur = smoothstep(0.22, 0.12, UV.x) + smoothstep(0.78, 0.88, UV.x);
	c = mix(c, vec3(0.55, 0.5, 0.45), cur * 0.35);
	ALBEDO = c;
	ROUGHNESS = 0.04 + 0.04 * gnoise(wpos.xy * 3.0);
	METALLIC = 0.2;
	SPECULAR = 0.7;
	float k = lit * lit_strength * (1.0 - ws_dark * 0.0);
	EMISSION = vec3(1.0, 0.72, 0.42) * k * (0.6 + 0.4 * cur);
}
