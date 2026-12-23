shader_type spatial;
// Målad dörr/karm i ett övergivet hus: smuts nedtill, nötning kring handtaget, flagor som visar
// mörkt trä eller grå grundfärg, rinnränder. Vertexfärg = färgen; brus i objektrymd (följer bladet).
render_mode cull_back;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform float decay = 0.7;
uniform float rough = 0.8;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec2 q = vec2(lp.x + lp.z * 0.7, lp.y);
	float n = fbm4(q * 3.1);
	float fine = gnoise(q * 23.0);
	// flagor
	float peel = smoothstep(0.62 - decay * 0.32, 0.66 - decay * 0.32, n * 0.5 + 0.5 + fine * 0.08);
	vec3 under = mix(vec3(0.33, 0.24, 0.16), vec3(0.55, 0.56, 0.54), step(0.0, gnoise(q * 1.3 + 7.0)));
	c = mix(c, under, peel);
	// smuts nedtill och rinnränder
	float low = 1.0 - smoothstep(0.0, 0.9, lp.y);
	float streak = smoothstep(0.55, 1.0, gnoise(vec2(q.x * 9.0, 0.3)) * 0.5 + 0.5) * (0.5 + 0.5 * gnoise(vec2(q.x * 3.0, q.y * 0.4)));
	float grime = clamp(low * 0.55 + streak * 0.35 * decay + (fbm2(q * 0.9) * 0.5 + 0.25) * 0.35 * decay, 0.0, 0.85);
	c *= mix(vec3(1.0), vec3(0.42, 0.38, 0.3), grime);
	// fläckar
	c *= 1.0 - 0.25 * smoothstep(0.55, 0.8, gnoise(q * 6.0 + 3.0)) * decay;
	ALBEDO = c * 0.82;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
