shader_type spatial;
// Golv: COLOR.rgb = grundfärg, UV2.x = material (0 betong, 1 linoleum, 2 trä, 3 klinker, 4 granit), UV2.y = skräp/damm 0..1
#include "res://engine/presentation/shaders/noise.gdshaderinc"
varying vec3 wpos;
varying vec2 info;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	info = UV2;
}

void fragment() {
	vec2 p = wpos.xz;
	float m = info.x;
	float dust = info.y;
	vec3 c = COLOR.rgb;
	float rough = 0.85;
	if (m < 0.5) {
		c *= 0.8 + 0.3 * fbm4(p * 0.8) + 0.1 * gnoise(p * 12.0);
		float crack = smoothstep(0.495, 0.5, fbm2(p * 0.9)) - smoothstep(0.5, 0.505, fbm2(p * 0.9));
		c *= 1.0 - crack * 0.5;
	} else if (m < 1.5) {
		// linoleum: rutor, slitet, bubblor och rivet
		vec2 t = fract(p / 0.5);
		float tile = step(0.5, fract((floor(p.x / 0.5) + floor(p.y / 0.5)) * 0.5));
		c *= 0.9 + 0.12 * tile;
		float torn = smoothstep(0.66, 0.7, fbm4(p * 0.6 + 4.0));
		c = mix(c, vec3(0.32, 0.30, 0.27) * (0.8 + 0.3 * gnoise(p * 6.0)), torn);
		rough = mix(0.45, 0.95, torn);
	} else if (m < 2.5) {
		vec2 b = p / vec2(0.12, 1.2);
		b.y += hash12(vec2(floor(b.x), 1.0)) * 3.0;
		float h = hash12(floor(b));
		float seam = 1.0 - step(0.05, fract(b.x)) * step(0.01, fract(b.y));
		c *= (0.75 + 0.35 * h) * (0.9 + 0.15 * gnoise(vec2(p.x * 30.0, p.y * 2.0)));
		c *= 1.0 - seam * 0.5;
	} else if (m < 3.5) {
		vec2 t = fract(p / 0.2);
		float grout = 1.0 - step(0.06, t.x) * step(0.06, t.y);
		c = mix(c * (0.9 + 0.1 * hash12(floor(p / 0.2))), vec3(0.35, 0.33, 0.30), grout);
		rough = mix(0.35, 0.9, grout);
	} else {
		vec2 g = p / vec2(0.8, 0.4);
		vec2 gf = fract(g);
		float joint = 1.0 - step(0.03, gf.x) * step(0.06, gf.y);
		c *= (0.8 + 0.3 * hash12(floor(g))) * (0.85 + 0.3 * gnoise(p * 40.0));
		c = mix(c, c * 0.5, joint);
	}
	// damm, putsflagor, fukt
	float dd = fbm4(p * 0.35 + 11.0);
	c = mix(c, vec3(0.55, 0.52, 0.47) * (0.85 + 0.3 * gnoise(p * 20.0)), smoothstep(0.35, 0.8, dd) * dust);
	// putsflagor: små, gråbruna, i drivor (inte jämnt strött konfetti)
	float drift = smoothstep(0.5, 0.72, fbm2(p * 0.7 + 23.0));
	float flakes = step(0.86, gnoise(p * 21.0)) * dust * drift;
	c = mix(c, vec3(0.5, 0.47, 0.42) * (0.8 + 0.3 * gnoise(p * 60.0)), flakes * 0.6);
	// fukt och vattenpölar: en mörk fuktfläck med en blank, plan vattenyta i mitten (speglar fönster
	// och lampor via skärmspeglingen); dammet flyter inte på vattnet utan samlas i en rand runt kanten
	float wn = fbm4(p * 0.22 + 70.0) + 0.04 * gnoise(p * 3.0);
	float damp = smoothstep(0.56, 0.64, wn);
	float pool = smoothstep(0.645, 0.65, wn);
	float rim = smoothstep(0.635, 0.645, wn) - pool;
	c *= 1.0 - damp * 0.4;
	c = mix(c, c * vec3(0.7, 0.66, 0.6), rim * 0.8);
	c = mix(c, c * 0.45, pool);
	rough = mix(rough, 0.35, damp * 0.7);
	rough = mix(rough, 0.03, pool);
	// relief: betong och slitna golv får små gropar och sprickor som fångar släpljuset (inte i vattnet)
	float hgt = fbm2(p * 5.0) * 0.7 + gnoise(p * 18.0) * 0.12 + flakes * 0.5;
	// tonas ut på avstånd (skärmderivatorna blir brus när en bildpunkt täcker flera cm)
	float near_k = 1.0 - smoothstep(4.0, 12.0, length(wpos - CAMERA_POSITION_WORLD));
	vec2 dh = vec2(dFdx(hgt), dFdy(hgt)) * (m < 0.5 ? 1.6 : 0.8) * (1.0 - pool) * near_k;
	NORMAL_MAP = vec3(0.5 - dh.x, 0.5 + dh.y, 1.0); // xy runt 0.5 = plant (normaliseras inte: det lutar normalen)
	NORMAL_MAP_DEPTH = 1.0;
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(0.35, 0.5, pool);
}
