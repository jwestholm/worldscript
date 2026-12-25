shader_type spatial;
// Stadens tak (kinden osm_buildings). COLOR.rgb = färg, COLOR.a = sort: < 0.05 slät, 0.1 takpapp (våder),
// 0.3 grus, 0.5 falsad plåt, 0.7 takpannor, 0.85 sedum, 0.95 solpaneler. UV = meter (x längs takfoten, y nedför).
render_mode cull_back;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float k = COLOR.a;
	vec3 c = COLOR.rgb;
	float px = max(length(fwidth(UV)), 0.0001);
	float ff = smoothstep(0.03, 0.12, px);
	float n = fbm2(wp.xz * 0.25);
	float rough = 0.85;
	float metal = 0.0;
	if (k < 0.05) {
		c *= 0.92 + 0.12 * n;
	} else if (k < 0.2) {
		// takpapp: våder 1 m, skarvar, fläckar
		float seam = step(0.96, fract(UV.x / 1.0));
		c *= (0.85 + 0.25 * n) * (1.0 - 0.15 * seam * (1.0 - ff));
		c *= 1.0 - 0.12 * smoothstep(0.55, 0.6, fbm2(wp.xz * 0.06 + 3.0));
	} else if (k < 0.4) {
		c *= 0.8 + 0.3 * mix(gnoise(wp.xz * 5.0), 0.5, ff) + 0.15 * n;
	} else if (k < 0.6) {
		// falsad plåt: stående falsar var 0,6 m nedför taket
		float f = fract(UV.x / 0.6);
		float rib = smoothstep(0.0, 0.05, f) * smoothstep(0.12, 0.07, f);
		c *= 0.88 + 0.1 * n + mix(0.25 * rib, 0.04, ff);
		// ärgad koppar (grön) är matt; blank plåt glänser
		float patina = smoothstep(1.02, 1.2, c.g / max(c.r, 0.01));
		rough = mix(0.45, 0.78, patina);
		metal = mix(0.45, 0.08, patina);
	} else if (k < 0.78) {
		// takpannor: rader 0,35 m, vågor längs raden
		float row = fract(UV.y / 0.35);
		float wave = 0.5 + 0.5 * sin(UV.x / 0.3 * 6.2831);
		float sh = mix(smoothstep(0.7, 1.0, row) * 0.35 + wave * 0.12, 0.2, ff);
		c *= (0.9 + 0.14 * n) * (1.0 - sh);
		c *= 0.92 + 0.16 * hash12(floor(vec2(UV.x / 0.3, UV.y / 0.35)));
	} else if (k < 0.9) {
		// sedum: gröna och rödaktiga fläckar
		float g = fbm2(wp.xz * 0.8);
		c = mix(vec3(0.24, 0.32, 0.12), vec3(0.42, 0.3, 0.16), smoothstep(0.4, 0.7, g)) * (0.8 + 0.3 * gnoise(wp.xz * 6.0));
		rough = 0.95;
	} else {
		// solpaneler: mörkblå celler i rutnät, ljusa ramar, blanka
		// ramar och celler tonar bort tidigt (annars moaré på stora tak)
		float sf = smoothstep(0.008, 0.04, px);
		vec2 q = fract(UV / vec2(1.0, 1.7));
		float frame = max(step(0.95, q.x), step(0.96, q.y)) * (1.0 - sf);
		vec2 cq = fract(UV / vec2(0.166, 0.17));
		float cell = max(step(0.94, cq.x), step(0.94, cq.y)) * (1.0 - smoothstep(0.003, 0.012, px));
		c = mix(vec3(0.05, 0.07, 0.14), vec3(0.6, 0.62, 0.66), frame);
		c = mix(c, vec3(0.08, 0.1, 0.18), cell * 0.5);
		rough = 0.15;
		metal = 0.3;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
}
