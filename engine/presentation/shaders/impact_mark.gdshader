shader_type spatial;
// Träffmärke på en yta (ADR 0007): kulhål, stjärnspricka i glas, buckla i plåt, trasig bildskärm.
// Ritas på en liten quad strax ovanför ytan. Inga texturer: allt räknas fram ur uv.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

instance uniform int kind = 0;          // 0 hål, 1 stjärnspricka, 2 buckla, 3 skärm, 4 reva (tyg/papper)
instance uniform float seed = 0.0;
instance uniform vec3 base = vec3(0.5); // ytans egen färg (linjär), för kanten runt hålet

float h1(float x) { return fract(sin(x * 91.17 + seed * 17.13) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 13.7) * 43758.5453); }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

// radiella sprickor från mitten: n strålar med olika längd, lätt krokiga
float rays(vec2 p, float r, float a, int n, float w) {
	float s = 0.0;
	for (int i = 0; i < 14; i++) {
		if (i >= n) break;
		float ang = (float(i) + h1(float(i)) * 0.8) / float(n) * 6.28318;
		float len = 0.45 + 0.55 * h1(float(i) + 7.0);
		float bend = (vnoise(vec2(r * 6.0, float(i))) - 0.5) * 0.35 * r;
		float da = abs(sin(a - ang)) * r - bend * 0.15;
		float front = step(0.0, cos(a - ang));
		s = max(s, front * smoothstep(w, 0.0, abs(da)) * smoothstep(len, len - 0.15, r));
	}
	return s;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	vec3 col = vec3(0.0);
	float alpha = 0.0;
	float rough = 0.85;
	if (kind == 0) {
		// kulhål: trasig kant, mörkt hål, ljusare uppriven yta och lite sot/damm runt
		float rag = 0.16 + 0.05 * sin(a * 7.0 + seed) + 0.04 * (vnoise(vec2(a * 3.0, seed)) - 0.5);
		float hole = smoothstep(rag + 0.025, rag - 0.025, r);
		float torn = smoothstep(rag + 0.22 + 0.1 * vnoise(vec2(a * 4.0, 2.0)), rag, r);
		float soot = smoothstep(1.0, 0.2, r) * 0.35 * vnoise(p * 5.0 + seed);
		col = mix(mix(base * 0.55, base * 1.18 + vec3(0.06), torn), vec3(0.015), hole);
		alpha = max(hole, max(torn * 0.85, soot));
	} else if (kind == 1 || kind == 3) {
		// stjärnspricka: krossad mitt, strålar och bågar
		float crush = smoothstep(0.12, 0.05, r + 0.03 * vnoise(p * 20.0));
		float ra = rays(p, r, a, 11, 0.014);
		float ring = 0.0;
		for (int k = 0; k < 3; k++) {
			float rr = 0.22 + 0.2 * float(k) + 0.04 * h1(float(k) + 20.0);
			float arc = step(0.35, vnoise(vec2(a * 2.5, float(k) * 3.0)));
			ring = max(ring, arc * smoothstep(0.012, 0.0, abs(r - rr - 0.02 * sin(a * 9.0 + float(k)))));
		}
		float lines = max(ra, ring * smoothstep(0.95, 0.5, r));
		col = vec3(0.92, 0.96, 0.95);
		alpha = max(crush * 0.9, lines * 0.85);
		rough = 0.25;
		if (kind == 3) {
			// trasig skärm: svart bläckfläck, döda kolumner i färg, ljusa sprickor
			float ink = smoothstep(0.55, 0.2, r + 0.18 * (vnoise(p * 3.0 + seed) - 0.5));
			float col_id = floor((UV.x + seed) * 46.0);
			float bars = step(0.82, h1(col_id)) * smoothstep(1.0, 0.3, abs(p.y) * (0.6 + h1(col_id + 3.0)));
			vec3 bar_c = vec3(step(0.5, h1(col_id + 1.0)), step(0.5, h1(col_id + 2.0)), 1.0);
			col = mix(mix(bar_c * 0.9, vec3(0.0), ink), vec3(0.85), lines);
			alpha = max(max(ink, bars * 0.9), lines);
		}
	} else if (kind == 2) {
		// buckla i plåt: ljus ring, mörk insida, litet hål om det gick igenom
		float ring = smoothstep(0.55, 0.35, r) * smoothstep(0.1, 0.3, r);
		float hole = smoothstep(0.1, 0.07, r);
		col = mix(base * 1.5 + vec3(0.1), vec3(0.02), hole);
		alpha = max(ring * 0.55, hole);
		rough = 0.35;
	} else {
		// reva i tyg/papper: hål med trådiga kanter
		float rag = 0.2 + 0.08 * vnoise(vec2(a * 6.0, seed)) + 0.04 * sin(a * 17.0);
		float hole = smoothstep(rag + 0.02, rag - 0.02, r);
		float fray = smoothstep(rag + 0.12, rag, r) * step(0.45, vnoise(vec2(a * 40.0, r * 8.0)));
		col = mix(base * 1.1 + vec3(0.05), vec3(0.01), hole);
		alpha = max(hole, fray * 0.8);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
