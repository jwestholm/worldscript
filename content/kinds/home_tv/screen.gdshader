shader_type spatial;
// TV-skärmen (home_tv): svart, blank panel. on = 1 visar en lugn bild på framsidan: himmel som går från blått
// till varmt vid horisonten, en sol bakom dis, blå bergskedjor i lager, en sjö som speglar och lite moln som
// driver. Allt räknas ur UV (meter från skärmens mitt, halv storlek = half), inga texturer.
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform float on = 0.0;
uniform vec2 half = vec2(0.6, 0.34);
uniform float glow = 1.0;
varying vec3 ln;

float ridge(float x, float seed, float amp, float base) {
	return base + amp * (fbm2(vec2(x * 3.0 + seed, seed * 1.7)) - 0.5) + amp * 0.35 * sin(x * 2.3 + seed);
}

vec3 picture(vec2 q, float t) {
	// q: 0..1, y uppåt
	float hz = 0.42;
	float aa = 0.004;
	vec3 top = vec3(0.16, 0.34, 0.62);
	vec3 mid = vec3(0.55, 0.66, 0.78);
	vec3 warm = vec3(0.98, 0.78, 0.55);
	float y = max(q.y - hz, 0.0) / (1.0 - hz);
	vec3 sky = mix(warm, mid, smoothstep(0.0, 0.35, y));
	sky = mix(sky, top, smoothstep(0.3, 1.0, y));
	vec2 sun = vec2(0.66, hz + 0.12);
	float sd = length((q - sun) * vec2(1.78, 1.0));
	sky += vec3(1.0, 0.85, 0.6) * (smoothstep(0.05, 0.035, sd) * 0.9 + exp(-sd * 9.0) * 0.45);
	// moln
	float cl = fbm4(vec2(q.x * 3.0 + t * 0.004, q.y * 9.0));
	sky = mix(sky, vec3(1.0, 0.93, 0.88), smoothstep(0.55, 0.8, cl) * smoothstep(hz + 0.08, hz + 0.4, q.y) * 0.6);
	vec3 col = sky;
	// berg i tre lager, ljusare längre bort
	float r1 = ridge(q.x, 3.1, 0.12, hz + 0.1);
	float r2 = ridge(q.x * 1.3, 7.7, 0.1, hz + 0.05);
	float r3 = ridge(q.x * 1.8, 1.9, 0.07, hz + 0.015);
	if (q.y > hz) {
		col = mix(col, mix(sky, vec3(0.42, 0.5, 0.66), 0.75), smoothstep(r1 + aa, r1 - aa, q.y));
		col = mix(col, vec3(0.24, 0.32, 0.45), smoothstep(r2 + aa, r2 - aa, q.y));
		col = mix(col, vec3(0.1, 0.17, 0.2), smoothstep(r3 + aa, r3 - aa, q.y));
	} else {
		// sjön: speglad himmel och berg, mörkare och med vågor
		float wy = hz - q.y;
		float wave = sin(q.y * 300.0 + fbm2(vec2(q.x * 20.0, q.y * 60.0)) * 4.0 + t * 0.6) * 0.004;
		vec2 m = vec2(q.x + wave, hz + wy * 1.1);
		float my = max(m.y - hz, 0.0) / (1.0 - hz);
		vec3 ms = mix(warm, mid, smoothstep(0.0, 0.35, my));
		float rr2 = ridge(m.x * 1.3, 7.7, 0.1, hz + 0.05);
		float rr3 = ridge(m.x * 1.8, 1.9, 0.07, hz + 0.015);
		ms = mix(ms, vec3(0.24, 0.32, 0.45), smoothstep(rr2 + aa, rr2 - aa, m.y));
		ms = mix(ms, vec3(0.1, 0.17, 0.2), smoothstep(rr3 + aa, rr3 - aa, m.y));
		float glint = exp(-abs(q.x - sun.x) * 18.0) * smoothstep(0.5, 0.9, gnoise(vec2(q.x * 60.0, q.y * 400.0 + t))) ;
		col = ms * vec3(0.55, 0.65, 0.75) + vec3(1.0, 0.8, 0.55) * glint * 0.5;
		// strand nedtill
		col = mix(col, vec3(0.08, 0.1, 0.07), smoothstep(0.08, 0.05, q.y + 0.02 * sin(q.x * 9.0)));
	}
	return col;
}

void vertex() {
	ln = NORMAL;
}

global uniform float ws_still; // 1 = inga ständiga animationer (en skjutbanekamera ser rörelse som nya hål)

void fragment() {
	vec3 base = vec3(0.008, 0.009, 0.012);
	ALBEDO = base;
	ROUGHNESS = 0.05;
	SPECULAR = 0.55;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.03;
	if (on > 0.5 && ln.z > 0.7) {
		vec2 q = UV / (half * 2.0) + 0.5;
		if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {
			vec3 pic = picture(q, TIME * (1.0 - ws_still) + 3.0 * ws_still); // ws_still: bilden står still (skjutbanekamera)
			EMISSION = pic * pic * glow;
			ALBEDO = base + pic * 0.02;
		}
	}
}
