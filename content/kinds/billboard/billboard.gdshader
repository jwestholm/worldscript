shader_type spatial;
// Reklamtavlans framsida (kinden billboard): bakgrund, motiv och ram. UV 0..1 över tavlan (x åt höger, y uppåt).
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform vec3 bg : source_color = vec3(0.95, 0.85, 0.2);
uniform vec3 accent : source_color = vec3(0.85, 0.2, 0.15);
uniform int motif = 0;
uniform float aspect = 3.0;
uniform float lit = 0.0;

float sdseg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

void fragment() {
	vec2 uv = UV;
	vec2 p = vec2(uv.x * aspect, uv.y); // meterlikt: x 0..aspect, y 0..1
	vec3 c = bg;
	float m = 0.0;
	// motivet ligger i högra delen av tavlan
	vec2 q = p - vec2(aspect - 0.55, 0.5);
	if (motif == 1) {
		// gurka: avlång grön kapsel med prickar och ljus rand
		float d = sdseg(q, vec2(-0.32, -0.18), vec2(0.32, 0.18)) - 0.17;
		m = 1.0 - smoothstep(0.0, 0.01, d);
		float spots = step(0.82, hash12(floor(q * 22.0))) * m;
		float hl = (1.0 - smoothstep(0.0, 0.04, abs(sdseg(q, vec2(-0.28, -0.08), vec2(0.28, 0.25)) - 0.03))) * m;
		c = mix(c, accent, m);
		c = mix(c, accent * 0.55, spots);
		c = mix(c, accent + 0.25, hl * 0.6);
	} else if (motif == 2) {
		// sol med strålar
		float r = length(q);
		float ang = atan(q.y, q.x);
		float ray = step(0.5, fract(ang / 6.2831 * 14.0)) * step(r, 0.45) * step(0.3, r);
		m = max(1.0 - smoothstep(0.24, 0.25, r), ray);
		c = mix(c, accent, m);
	} else if (motif == 3) {
		// vågor över hela nedre delen
		float w = sin(p.x * 9.0) * 0.04;
		m = step(uv.y, 0.32 + w) + step(uv.y, 0.18 - w) * 0.0;
		c = mix(c, accent, m);
		c = mix(c, accent * 0.7, step(uv.y, 0.16 - w));
	} else if (motif == 4) {
		// diagonala ränder i högra tredjedelen
		m = step(aspect * 0.68, p.x) * step(0.5, fract((p.x + p.y) * 3.0));
		c = mix(c, accent, m);
	} else if (motif == 5) {
		// pil åt höger
		float d = min(max(abs(q.y) - 0.09, abs(q.x + 0.1) - 0.25), max(q.x - 0.38, abs(q.y) - (0.38 - q.x) * 0.9));
		d = max(d, -(q.x + 0.35));
		m = 1.0 - smoothstep(0.0, 0.01, d);
		c = mix(c, accent, m);
	} else if (motif == 6) {
		vec2 g = fract(p * 6.0) - 0.5;
		m = (1.0 - smoothstep(0.2, 0.23, length(g))) * step(aspect * 0.62, p.x);
		c = mix(c, accent, m);
	} else if (motif == 7) {
		// silhuett av ett kyrktorn med spira
		float d = max(abs(q.x) - 0.08, abs(q.y + 0.2) - 0.3);
		d = min(d, max(abs(q.x) - (0.4 - q.y) * 0.2, abs(q.y - 0.25) - 0.15));
		d = min(d, max(abs(q.x) - 0.02, abs(q.y - 0.44) - 0.06));
		m = 1.0 - smoothstep(0.0, 0.008, d);
		c = mix(c, accent, m);
	}
	// vit ram
	float fr = min(min(uv.x * aspect, (1.0 - uv.x) * aspect), min(uv.y, 1.0 - uv.y));
	c = mix(vec3(0.92), c, smoothstep(0.03, 0.035, fr));
	// lite väder: smuts längst ned, tryck som inte är perfekt
	c *= 0.92 + 0.08 * fbm2(uv * vec2(aspect, 1.0) * 6.0);
	c *= 1.0 - 0.12 * (1.0 - smoothstep(0.0, 0.25, uv.y));
	ALBEDO = c;
	ROUGHNESS = 0.6;
	// strålkastarna: mest ljus överst
	EMISSION = c * lit * (0.25 + 0.5 * uv.y);
}
