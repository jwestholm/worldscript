shader_type spatial;
// Moderna hemmets ytor (PANG!): vertexfärgen med ett diskret mönster utan texturer.
// mode 0 = slät (lack, plast), 1 = trä (ek: ådring längs UV.x, UV i meter längs brädans längd),
// 2 = textil (fin väv och lite noppor), 3 = borstad metall, 4 = papper (svag struktur),
// 5 = böcker: på ryggen (objektets +z) ritas band och titelfält efter stilen i vertexfärgens alfa
//     (UV.x = höjd i meter från bokens mitt).
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform int mode = 0;
uniform float rough = 0.5;
uniform float metal = 0.0;
uniform float clearcoat = 0.0;
uniform float spec = 0.5;
varying vec3 op;
varying vec3 onrm;

void vertex() {
	op = VERTEX;
	onrm = NORMAL;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float r = rough;
	float h = 0.0;
	if (mode == 1) {
		// ek: långa ådror, porer, en del flammor
		vec2 u = UV;
		float warp = fbm2(vec2(u.x * 0.9, u.y * 4.0)) * 1.0 + 0.4 * sin(u.x * 2.1 + u.y * 3.0);
		float rings = fract((u.y + warp * 0.05) * 16.0 + fbm2(u * vec2(0.6, 9.0)) * 0.8);
		float band = smoothstep(0.0, 0.18, rings) * (1.0 - smoothstep(0.35, 1.0, rings));
		float streak = fbm2(vec2(u.x * 1.5, u.y * 70.0));
		float pores = smoothstep(0.7, 0.95, gnoise(vec2(u.x * 120.0, u.y * 1400.0))) * 0.6;
		c *= 0.92 + 0.08 * band + 0.08 * (streak - 0.5) - 0.06 * pores;
		h = band * 0.3 - pores * 0.5 + streak * 0.2;
		r = rough + 0.06 * pores;
	} else if (mode == 2) {
		// väv: korsande trådar och ett mjukt flammigt melerat garn
		vec3 an = abs(NORMAL);
		vec2 q = UV * 260.0;
		float wx = 0.5 + 0.5 * sin(q.x * 6.2831);
		float wy = 0.5 + 0.5 * sin(q.y * 6.2831);
		float weave = mix(wx, wy, step(0.5, fract(floor(q.x) * 0.5 + floor(q.y) * 0.5)));
		weave = mix(weave, 0.5, smoothstep(0.25, 0.6, fwidth(q.x) + fwidth(q.y)));
		float mel = fbm2(UV * 30.0);
		c *= 0.94 + 0.05 * weave + 0.1 * (mel - 0.5);
		h = weave;
		r = rough;
	} else if (mode == 3) {
		float b = gnoise(vec2(UV.x * 4.0, UV.y * 600.0));
		c *= 0.94 + 0.1 * b;
		r = rough + 0.1 * (b - 0.5);
		h = b * 0.3;
	} else if (mode == 4) {
		float g = fbm2(UV * vec2(40.0, 160.0));
		c *= 0.94 + 0.1 * g;
		h = g * 0.3;
	} else if (mode == 5) {
		if (onrm.z > 0.7) {
			float s = COLOR.a;
			float u = UV.x;
			vec3 gold = vec3(0.8, 0.66, 0.36);
			if (s < 0.25) {
				float b = max(step(abs(u - 0.075), 0.0035), step(abs(u - 0.09), 0.0015));
				b = max(b, step(abs(u + 0.085), 0.0025));
				c = mix(c, gold, b * 0.85);
			} else if (s < 0.5) {
				float b = step(abs(u - 0.035), 0.028);
				c = mix(c, vec3(0.9, 0.88, 0.82), b * 0.9);
				float t = step(abs(u - 0.035), 0.01) * step(0.5, fract(UV.y * 900.0 + u * 40.0));
				c = mix(c, vec3(0.1), t * b * 0.6);
			} else if (s < 0.75) {
				float b = step(u, -0.07);
				c = mix(c, c * 0.45, b);
				float t = step(abs(u - 0.02), 0.04) * step(abs(UV.y), 0.004) * step(0.45, fract(u * 70.0));
				c = mix(c, vec3(0.95, 0.93, 0.88), t * 0.8);
			} else {
				float t = step(abs(u - 0.01), 0.05) * step(abs(UV.y), 0.003) * step(0.4, fract(u * 60.0));
				c = mix(c, vec3(0.92, 0.9, 0.86), t * 0.7);
			}
		}
		c *= 0.96 + 0.07 * fbm2(UV * vec2(30.0, 120.0));
	} else {
		c *= 0.99 + 0.02 * (gnoise(UV * 40.0) - 0.5);
	}
	ALBEDO = c;
	ROUGHNESS = clamp(r, 0.04, 1.0);
	METALLIC = metal;
	SPECULAR = spec;
	CLEARCOAT = clearcoat;
	CLEARCOAT_ROUGHNESS = 0.12;
	if (h != 0.0) {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		float k = mode == 2 ? 0.0015 : 0.0008;
		NORMAL = normalize(abs(det) * NORMAL - grad * k);
	}
}
