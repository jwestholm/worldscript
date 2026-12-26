shader_type spatial;
// Gatan (kinden osm_roads): UV.x = -1..1 tvärs, UV.y = meter längs, UV2 = (körfält, bredd m). COLOR.rgb = ytans färg,
// COLOR.a = slag: 0 asfalt utan linjer, 0.2 mittlinje, 0.4 kantlinjer + körfält, 0.6 sten (gågata, torg), 0.8 järnväg,
// 1.0 grus. Linjerna: streckade mellan körfälten (3 m streck, 9 m glapp), heldragna kanter.
render_mode cull_disabled;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

varying vec3 wp;
varying vec2 ln;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ln = UV2;
}

void fragment() {
	float kind = COLOR.a;
	float x = UV.x;
	float w = max(ln.y, 1.0);
	float xm = (x * 0.5 + 0.5) * w; // meter från vänsterkanten
	vec3 c = COLOR.rgb * (0.86 + 0.22 * fbm2(wp.xz * 0.5));
	c *= 0.93 + 0.07 * gnoise(wp.xz * 6.0);
	float paint = 0.0;
	float rough = 0.85;
	float metal = 0.0;
	if (kind < 0.5) {
		// asfalt: lagningar och hjulspår
		float patchy = smoothstep(0.62, 0.66, fbm2(wp.xz * 0.08 + 3.0));
		c *= 1.0 - 0.1 * patchy;
		float lanes = max(abs(ln.x), 1.0);
		if (kind > 0.1 && ln.x > 0.0) { // negativt antal körfält = i en korsning: inga linjer
			float dash = step(fract(UV.y / 12.0), 0.25);
			if (kind < 0.3) {
				paint = step(abs(x), 0.12 / w) * dash;
			} else {
				float edge = step(abs(abs(x) - (1.0 - 0.5 / w)), 0.1 / w);
				float lw = 2.0 / lanes;
				float lx = (x + 1.0) / lw;
				float div = step(abs(lx - floor(lx + 0.5)), 0.12 / w * lanes) * step(0.5, min(lx, lanes - lx)) * dash;
				paint = max(edge, div);
			}
		}
		float rut = 0.0;
		float lanes2 = max(abs(ln.x), 2.0);
		float lp = fract((x + 1.0) * 0.5 * lanes2);
		rut = exp(-pow((abs(lp - 0.5) - 0.22) / 0.06, 2.0)) * 0.07;
		c *= 1.0 - rut;
	} else if (kind < 0.7) {
		// gatsten: rader av stenar, fogar
		vec2 q = wp.xz / vec2(0.22, 0.16);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 f = fract(q);
		float joint = max(step(0.9, f.x), step(0.86, f.y));
		c = mix(c * (0.85 + 0.25 * fract(sin(dot(floor(q), vec2(12.9, 78.2))) * 437.5)), c * 0.55, joint);
		rough = 0.9;
	} else if (kind < 0.9) {
		// järnväg: makadam, slipers, två räler (spårvidd 1,435 m)
		vec3 ballast = vec3(0.42, 0.4, 0.37) * (0.75 + 0.5 * gnoise(wp.xz * 9.0));
		float sleeper = step(fract(UV.y / 0.62), 0.38) * step(abs(xm - w * 0.5), 1.3);
		vec3 wood = vec3(0.22, 0.18, 0.15);
		c = mix(ballast, wood, sleeper);
		float rail = step(abs(abs(xm - w * 0.5) - 0.72), 0.04);
		c = mix(c, vec3(0.55, 0.53, 0.5), rail);
		metal = rail * 0.8;
		rough = mix(0.95, 0.3, rail);
	} else {
		c *= 0.9 + 0.2 * gnoise(wp.xz * 3.0);
		rough = 0.95;
	}
	ALBEDO = mix(c, vec3(0.86, 0.86, 0.82), paint * 0.92);
	ROUGHNESS = mix(rough, 0.6, paint);
	METALLIC = metal;
}
