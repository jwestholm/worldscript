shader_type spatial;
// Kakelugnens kakel: glaserade plattor i rader runt ugnen (UV = (båglängd, y)), smala grå fogar, varje platta
// med fasad kant och en upphöjd "spegel" i mitten, glasyren lite olika i varje platta och fint krackelerad.
// UV2.x = läge (heltal) + radhöjd (decimaler): 0 slät platta med spegel, 1 frieskakel (rosetter och band),
// 2 slät glaserad list utan fogar. UV2.y = radernas början (y). COLOR = glasyrens färg.
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"

uniform float tile_w = 0.2262;
uniform float age = 0.5;

varying vec3 wpos;
varying vec3 wn;
varying vec2 info;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	info = UV2;
}

void fragment() {
	float mode = floor(info.x + 0.001);
	float th = max(fract(info.x + 0.001), 0.02);
	vec3 c = pow(COLOR.rgb, vec3(1.0 / 2.2)); // räkna i sRGB
	float h = 0.0;
	float joint = 0.0;
	vec2 id = vec2(0.0);
	if (mode < 1.5) {
		float rh = (mode > 0.5) ? th : th;
		vec2 g = vec2(UV.x / tile_w, (UV.y - info.y) / rh);
		id = floor(g);
		vec2 f = fract(g);
		vec2 m = vec2(tile_w, rh);
		// avstånd till plattans kant i meter
		vec2 e = min(f, 1.0 - f) * m;
		float ed = min(e.x, e.y);
		joint = 1.0 - smoothstep(0.0012, 0.0022, ed);
		// fasad kant, platt yta, sedan en upphöjd spegel med rundad kant
		h = smoothstep(0.002, 0.012, ed) * 0.5;
		if (mode < 0.5) {
			vec2 q = abs(f - 0.5) * m;
			vec2 half_in = m * 0.5 - vec2(0.03, 0.034);
			vec2 dq = q - half_in + 0.012;
			float box = length(max(dq, 0.0)) + min(max(dq.x, dq.y), 0.0) - 0.012;
			h += (1.0 - smoothstep(-0.004, 0.004, box)) * 0.35;
			// en smal ram (rundstav) kring spegeln
			h += (1.0 - smoothstep(0.0, 0.0035, abs(box - 0.008))) * 0.25;
		} else {
			// frieskakel: en rosett mitt på och ett band upptill och nedtill
			vec2 q = (f - 0.5) * m;
			float r = length(q);
			float a = atan(q.y, q.x);
			float petal = 0.026 * (0.7 + 0.3 * cos(a * 8.0));
			h += (1.0 - smoothstep(petal - 0.003, petal + 0.003, r)) * 0.4;
			h += (1.0 - smoothstep(0.004, 0.008, r)) * 0.25;
			float band = abs(abs(q.y) - m.y * 0.36);
			h += (1.0 - smoothstep(0.002, 0.005, band)) * 0.3;
			// små pärlor längs banden
			float bx = fract(q.x / 0.018) - 0.5;
			h += (1.0 - smoothstep(0.003, 0.0045, length(vec2(bx * 0.018, band)))) * 0.25 * step(r, 0.2);
		}
		// varje platta lite olika: ton och glasyrens tjocklek
		float tv = hash12(id + 3.1);
		c *= 0.95 + 0.07 * tv;
		c = mix(c, c * vec3(1.0, 0.97, 0.9), hash12(id + 7.7) * 0.4);
	} else {
		h = 0.4;
	}
	// glasyren samlas i fördjupningar (lite mörkare och mer färgmättat där)
	c = mix(c * vec3(0.86, 0.87, 0.9), c, smoothstep(0.1, 0.5, h));
	// krackelyr och smuts i sprickorna
	float cr = crack_edge(UV * vec2(75.0, 75.0) + id * 5.0 + vec2(fbm2(UV * 40.0) * 0.5));
	c *= 1.0 - age * 0.1 * (1.0 - smoothstep(0.0, 0.035, cr)) * smoothstep(0.3, 0.6, fbm2(UV * 6.0 + id));
	// sot ovanför luckorna och gulnad glasyr upptill
	float n = fbm4(UV * 4.0 + 2.0);
	c = mix(c, c * vec3(0.92, 0.88, 0.76), age * smoothstep(0.4, 0.8, n) * 0.6);
	// fogarna: grå bruk
	c = mix(c, vec3(0.45, 0.43, 0.4), joint);
	// damm på det som vänder uppåt
	float up = smoothstep(0.6, 0.95, wn.y);
	c = mix(c, vec3(0.6, 0.58, 0.54), up * 0.5 * age);
	float rough = mix(0.12, 0.7, max(joint, up * age * 0.6)) + age * 0.1;
	c = pow(c, vec3(2.2));
	c = mood_surface(c, wpos, rough);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.6;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * 0.006);
}
