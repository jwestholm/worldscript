shader_type spatial;
// Rundvälvd öppen spis av gråsten: naturstenar i olika grå toner, kalkbruk i breda fogar och en tunn,
// flagnande kalkputs över allt. Sot runt öppningen och svart inne i eldstaden. Mönstret i objektrymd
// (triplanärt efter normalen). COLOR.r = sot (0..1), COLOR.g = inne i eldstaden, COLOR.b = häll (stora plattor).
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"

uniform float limewash = 0.4;

varying vec3 op;
varying vec3 wpos;
varying vec3 on;

void vertex() {
	op = VERTEX;
	on = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// voronoi: x = avstånd till kanten (m-enheter av cellen), y = cellens slump
vec2 vor(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 best = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash12(i + g), hash12(i + g + 19.3)) * 0.8 + 0.1;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				best = i + g;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2(sqrt(d2) - sqrt(d1), hash12(best + 4.2));
}

void fragment() {
	vec3 an = abs(on);
	vec2 p = an.y > 0.6 ? op.xz : (an.x > an.z ? op.zy : op.xy);
	float soot = COLOR.r;
	float inner = COLOR.g;
	float slab = COLOR.b;
	vec2 pw = p + vec2(fbm2(p * 6.0), fbm2(p * 6.0 + 5.0)) * 0.03;
	vec2 v = slab > 0.5 ? vor(pw * vec2(2.2, 2.2)) : vor(pw * vec2(5.5, 7.5));
	float stone = smoothstep(0.04, 0.12, v.x);
	float dome = sqrt(smoothstep(0.02, 0.45, v.x));
	vec3 sc = mix(vec3(0.36, 0.36, 0.355), vec3(0.58, 0.57, 0.54), v.y);
	sc = mix(sc, vec3(0.5, 0.46, 0.4), step(0.8, v.y) * 0.6);
	sc *= 0.85 + 0.3 * fbm4(p * 20.0 + v.y * 9.0);
	vec3 mortar = vec3(0.6, 0.58, 0.54) * (0.85 + 0.2 * gnoise(p * 80.0));
	vec3 c = mix(mortar, sc, stone);
	float h = dome * (0.5 + 0.3 * fbm2(p * 14.0 + v.y * 3.0));
	// kalkputsen: täcker fogar och delar av stenarna, flagnar i fläckar
	float lw = smoothstep(0.35, 0.55, fbm4(p * 3.0 + 1.7)) * limewash * (1.0 - inner);
	lw = max(lw, (1.0 - stone) * limewash * 0.8 * (1.0 - inner));
	c = mix(c, vec3(0.78, 0.77, 0.73) * (0.92 + 0.1 * gnoise(p * 40.0)), lw * (slab > 0.5 ? 0.0 : 0.85));
	// sot: svart i eldstaden, rinner upp ur valvet
	float sn = fbm4(p * 5.0 + 8.0);
	float sootk = clamp(inner * 0.97 + soot * 0.95 * (0.7 + 0.4 * sn), 0.0, 1.0);
	c = mix(c, vec3(0.035, 0.03, 0.027) * (0.8 + 0.4 * sn), sootk);
	float rough = mix(0.85, 0.95, lw) - soot * 0.05;
	c = pow(c, vec3(2.2)); // färgerna ovan är sRGB
	c = mood_surface(c, wpos, rough);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.3 * (1.0 - sootk * 0.8);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * 0.007);
}
