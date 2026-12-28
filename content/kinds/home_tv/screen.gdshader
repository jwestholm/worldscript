shader_type spatial;
// TV-skärmen (home_tv): svart, blank panel. on = 1 visar en lugn bild på framsidan: himmel som går från blått
// till varmt vid horisonten, en sol bakom dis, blå bergskedjor i lager, en sjö som speglar och lite moln som
// driver. Tre program som byts ungefär var 24:e sekund (kort kanalbyte emellan): sjön, väderkartan (land, moln som
// driver, sol- och molnsymboler) och havet med en segelbåt. Inga människor (PANG2!). Varje tv börjar på sitt
// eget ställe (platsen i världen). Allt räknas ur UV (meter från skärmens mitt, halv storlek = half), inga texturer.
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform float on = 0.0;
uniform vec2 half = vec2(0.6, 0.34);
uniform float glow = 1.0;
varying vec3 ln;
varying float prog_seed;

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

// "text" i rader: block som ser ut som ord på håll
float words(vec2 p, float seed) {
	float w = floor(p.x);
	float on_ = step(0.25, hash12(vec2(w, seed)));
	float f = fract(p.x);
	return on_ * step(0.08, f) * step(f, 0.92) * step(0.2, fract(p.y)) * step(fract(p.y), 0.8);
}

vec3 weather(vec2 q, float t) {
	// väderkartan: hav, ett avlångt land i grönt, sol- och molnsymboler med temperaturer, rubrikrad; inga personer
	vec3 col = vec3(0.35, 0.6, 0.85);
	vec2 m = (q - vec2(0.52, 0.47)) * vec2(1.78, 1.0);
	m = mat2(vec2(0.94, -0.34), vec2(0.34, 0.94)) * m; // landet lutar som Skandinavien
	m.x += 0.08 * sin(m.y * 5.0); // och böjer sig
	float land = (fbm4(m * 5.0 + 2.0) - 0.5) * 0.2 + 0.3 - length(m * vec2(1.8, 0.8));
	land = max(land, 0.15 - length((m - vec2(0.3, -0.12)) * vec2(1.8, 1.2)) + (fbm2(m * 9.0) - 0.5) * 0.1); // grannlandet
	col = mix(col, vec3(0.45, 0.72, 0.42), smoothstep(0.0, 0.01, land));
	col = mix(col, vec3(0.92, 0.94, 0.95), smoothstep(0.0, 0.01, land) * smoothstep(0.62, 0.72, q.y)); // snö i norr
	// molnband som driver in från väst
	float cl = fbm4(vec2(q.x * 4.0 - t * 0.03, q.y * 5.0));
	col = mix(col, vec3(0.95), smoothstep(0.6, 0.75, cl) * 0.6);
	// symboler: sol (gul ring med strålar) och moln (vita bubblor), med en "temperatur" bredvid
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		vec2 c = vec2(0.4 + 0.1 * sin(fi * 2.3), 0.22 + fi * 0.15);
		vec2 d = (q - c) * vec2(1.78, 1.0);
		if (mod(fi, 2.0) < 0.5) {
			float r = length(d);
			float rays = step(0.5, fract(atan(d.y, d.x) / 6.2832 * 8.0 + t * 0.05)) * step(r, 0.045) * step(0.03, r);
			col = mix(col, vec3(1.0, 0.85, 0.2), max(step(r, 0.025), rays));
		} else {
			float b = max(step(length(d - vec2(-0.015, 0.0)), 0.022), max(step(length(d - vec2(0.015, 0.005)), 0.027), step(length(d - vec2(0.04, -0.005)), 0.018)));
			col = mix(col, vec3(0.97), b);
		}
		vec2 tp = q - c - vec2(0.04, -0.015);
		col = mix(col, vec3(1.0), words(vec2(tp.x * 60.0, 0.5), fi + 2.0) * step(0.0, tp.x) * step(tp.x, 0.035) * step(abs(tp.y), 0.012));
	}
	// rubrikraden
	float band = step(0.88, q.y) * step(q.y, 0.96);
	col = mix(col, vec3(0.1, 0.22, 0.45), band);
	col = mix(col, vec3(1.0), band * words(vec2(q.x * 25.0, 0.5), 5.0) * step(0.05, q.x) * step(q.x, 0.45) * step(abs(q.y - 0.92), 0.014));
	return col;
}

vec3 sea(vec2 q, float t) {
	// havet en sommardag: ljus himmel med moln, en segelbåt som driver, glitter och vågor
	float hz = 0.46;
	vec3 col;
	if (q.y > hz) {
		float y = (q.y - hz) / (1.0 - hz);
		col = mix(vec3(0.78, 0.86, 0.94), vec3(0.36, 0.58, 0.86), y);
		float cl = fbm4(vec2(q.x * 2.5 + t * 0.006, q.y * 7.0));
		col = mix(col, vec3(0.98), smoothstep(0.52, 0.75, cl) * 0.8);
		// en ö långt bort
		float isl = hz + 0.03 * smoothstep(0.25, 0.0, abs(q.x - 0.2)) + 0.01 * fbm2(vec2(q.x * 30.0, 1.0));
		col = mix(col, vec3(0.42, 0.52, 0.5), step(q.y, isl));
	} else {
		float d = hz - q.y;
		col = mix(vec3(0.4, 0.6, 0.78), vec3(0.18, 0.38, 0.55), smoothstep(0.0, 0.4, d));
		float w = sin(q.x * (40.0 + 200.0 * (0.5 - d)) + t * 1.2 + fbm2(vec2(q.x * 8.0, d * 30.0)) * 6.0);
		col += vec3(0.08) * smoothstep(0.7, 1.0, w) * (1.0 - d);
		col += vec3(1.0, 0.95, 0.8) * smoothstep(0.75, 0.95, gnoise(vec2(q.x * 80.0, d * 300.0 + t * 2.0))) * 0.25 * smoothstep(0.3, 0.0, abs(q.x - 0.7));
	}
	// segelbåten: vitt segel (triangel), mörkt skrov, driver sakta åt höger och gungar
	vec2 b = vec2(0.3 + mod(t * 0.008, 0.5), hz + 0.005 + 0.003 * sin(t * 1.1));
	vec2 r = q - b;
	float hull = step(abs(r.x), 0.03 - r.y * 0.5) * step(-0.012, r.y) * step(r.y, 0.0);
	float sail = step(0.0, r.y) * step(r.y, 0.09) * step(abs(r.x - 0.002), 0.025 * (1.0 - r.y / 0.09)) * step(-0.002, r.x + 0.02);
	col = mix(col, vec3(0.25, 0.22, 0.2), hull);
	col = mix(col, vec3(0.98, 0.97, 0.94), sail);
	return col;
}

void vertex() {
	ln = NORMAL;
	prog_seed = fract(dot(NODE_POSITION_WORLD, vec3(0.137, 0.311, 0.71)));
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
			// ws_still: bilden står still (sjön, inga kanalbyten) för skjutbanor som vill ha stillbild
			float tt = (TIME + prog_seed * 60.0) * (1.0 - ws_still) + 3.0 * ws_still;
			float slot = floor(tt / 24.0);
			float local = tt - slot * 24.0;
			float prog = mod(slot + floor(prog_seed * 3.0), 3.0) * (1.0 - ws_still);
			vec3 pic = prog < 0.5 ? picture(q, tt) : (prog < 1.5 ? weather(q, tt) : sea(q, tt));
			// kanalbyte: ett ögonblick svart med lite brus
			float sw = (1.0 - ws_still) * (1.0 - smoothstep(0.0, 0.35, local));
			pic = mix(pic, vec3(hash12(floor(q * vec2(160.0, 90.0)) + floor(TIME * 30.0)) * 0.25), sw);
			EMISSION = pic * pic * glow;
			ALBEDO = base + pic * 0.02;
		}
	}
}
