shader_type spatial;
// Stadens vatten (kinden osm_water): mörk botten, vågor ur brus (normalen ändras med tiden), himmel och sol
// speglas av miljön (låg ruffighet), skum och ljusare grunt vatten vid kanten (COLOR.a = närhet till strand).
render_mode cull_disabled;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform vec3 deep = vec3(0.03, 0.07, 0.09);
uniform vec3 shallow = vec3(0.1, 0.17, 0.17);
uniform float wave_scale = 0.09;

varying vec3 wp;

float hgt(vec2 p) {
	float t = TIME;
	return fbm2(p * wave_scale + vec2(t * 0.03, t * 0.017)) * 0.6 + gnoise(p * wave_scale * 4.3 - vec2(t * 0.07, -t * 0.05)) * 0.4;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float e = 0.6;
	float h0 = hgt(wp.xz);
	float hx = hgt(wp.xz + vec2(e, 0.0));
	float hz = hgt(wp.xz + vec2(0.0, e));
	vec3 nw = normalize(vec3((h0 - hx) * 1.6, 1.0, (h0 - hz) * 1.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float shore = COLOR.a;
	ALBEDO = mix(deep, shallow, shore * 0.6);
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.65;
}
