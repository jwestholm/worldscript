shader_type spatial;
// Putsad tegelmur: puts som flagnat och visar tegel, smuts nedtill, rinnränder under krönet.
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform vec3 plaster : source_color = vec3(0.78, 0.72, 0.6);
uniform float decay = 0.5;
uniform float top_y = 4.5; // väggens höjd över marken (för rinnränderna)
varying vec3 wp;
varying vec3 wn;
varying float base_y;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	base_y = UV.x; // markhöjden vid vertexen
}

void fragment() {
	float along = abs(wn.x) > abs(wn.z) ? wp.z : wp.x;
	vec2 q = vec2(along, wp.y);
	float hgt = wp.y - base_y;
	// tegel 25 x 7.5 cm, förband
	float row = floor(q.y / 0.075);
	float bx = q.x / 0.25 + 0.5 * mod(row, 2.0);
	vec2 bf = vec2(fract(bx), fract(q.y / 0.075));
	float mortar = step(bf.x, 0.04) + step(bf.y, 0.12);
	float bid = hash12(vec2(floor(bx), row));
	vec3 brick = mix(vec3(0.45, 0.2, 0.13), vec3(0.62, 0.32, 0.2), bid) * (0.85 + 0.15 * gnoise(q * 8.0));
	brick = mix(brick, vec3(0.55, 0.53, 0.48), clamp(mortar, 0.0, 1.0));
	// puts med flagor
	float n = fbm4(q * 0.55) * 0.5 + 0.5 + gnoise(q * 6.0) * 0.06;
	float low = 1.0 - smoothstep(0.0, 1.6, hgt);
	// decay 0.5: som förut; lägre = hel puts (en vitkalkad kyrkogårdsmur), högre = mest tegel
	float lose = 0.57 + (0.5 - decay) * 1.2 + low * 0.15;
	float peel = smoothstep(lose, lose + 0.025, n);
	vec3 pl = plaster * (0.92 + 0.1 * fbm2(q * 2.3));
	vec3 c = mix(pl, brick, peel);
	float edge = smoothstep(lose - 0.03, lose, n) * (1.0 - peel);
	c *= 1.0 - edge * 0.35;
	// smuts nedtill, stänk från marken, rinnränder under krönet
	float streak = smoothstep(0.5, 1.0, gnoise(vec2(q.x * 4.5, 0.0)) * 0.5 + 0.5) * smoothstep(top_y, top_y - 2.6, hgt) * (0.6 + 0.4 * gnoise(vec2(q.x * 2.0, q.y * 0.3)));
	float grime = clamp(low * 0.6 + streak * 0.55 * (0.4 + decay) + (fbm2(q * 0.35) * 0.5 + 0.3) * 0.3 * decay, 0.0, 0.85);
	c *= mix(vec3(1.0), vec3(0.32, 0.3, 0.24), grime);
	// mossa/alger nedtill på norrsidan
	float moss = low * smoothstep(0.1, 0.6, -wn.z) * smoothstep(0.45, 0.7, fbm2(q * 1.2 + 3.0) * 0.5 + 0.5);
	c = mix(c, vec3(0.16, 0.22, 0.1), moss * 0.6);
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
