shader_type spatial;
// Någon lutar sig mot spegeln från andra sidan: glaset immar igen (andedräkt), utom där ansiktet, axlarna
// och händerna trycks mot det; avtrycket är mörkt och klart, kanterna kladdiga. Sedan glider händerna nedåt
// (fingerränder i imman) och allt torkar bort. Inget ansikte: bara formen av ett huvud som trycks mot glaset.
// fog 0..1 imman, press 0..1 avtrycket, drag 0..1 händerna glider ned, fade 0..1 torkar bort.
render_mode blend_mix, cull_back, depth_draw_never, shadows_disabled;
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform float fog = 0.0;
uniform float press = 0.0;
uniform float drag = 0.0;
uniform float fade = 0.0;
uniform vec2 size = vec2(0.42, 0.54);
uniform float seed = 0.0;
uniform float tilt = 0.0; // huvudet lite på sned

float ell(vec2 p, vec2 c, vec2 r) {
	return length((p - c) / r) - 1.0;
}

float hand(vec2 p, vec2 c, float sx, float dy) {
	// handflatans fläckar (tryckpunkter), fingertoppar uppåt och tummen snett inåt; dy: hur långt den glidit
	vec2 q = p - c + vec2(0.0, dy);
	float d = ell(q, vec2(0.0, -0.005), vec2(0.03, 0.036));
	d = min(d, ell(q, vec2(sx * 0.012, -0.03), vec2(0.02, 0.014)));
	for (int i = 0; i < 4; i++) {
		float fx = (float(i) - 1.5) * 0.018 * (1.0 + q.y * 2.0);
		float fl = 0.022 + 0.006 * (1.5 - abs(float(i) - 1.5));
		d = min(d, ell(q, vec2(fx, 0.05 + fl * 0.6), vec2(0.0075, fl)));
	}
	vec2 tq = q - vec2(-sx * 0.036, 0.0);
	tq = mat2(vec2(0.8, sx * 0.6), vec2(-sx * 0.6, 0.8)) * tq;
	d = min(d, ell(tq, vec2(0.0, 0.012), vec2(0.009, 0.022)));
	return d;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * size * vec2(1.0, -1.0); // meter, y uppåt, mitt i spegeln
	float n = fbm2(p * 26.0 + seed) - 0.5;
	// imman: tunn, flikig, växer ut ur andningspunkten strax under ansiktet
	float fd = length((p - vec2(0.0, -0.03)) * vec2(1.0, 0.8));
	float fogm = smoothstep(fog * 0.24 + 0.07 * n, fog * 0.24 - 0.08, fd);
	fogm *= 0.45 + 0.35 * fbm2(p * 55.0 + seed * 3.0) + 0.2 * smoothstep(0.55, 0.78, gnoise(p * 260.0 + seed));
	// ansiktet: tryckpunkterna (panna, kindben, näsa, mun, haka) som fläckar, inte en hel form
	float c = cos(tilt), s = sin(tilt);
	vec2 hp = mat2(vec2(c, -s), vec2(s, c)) * (p - vec2(0.0, 0.03));
	float face = ell(hp, vec2(0.0, 0.055), vec2(0.056, 0.036));        // panna
	face = min(face, ell(hp, vec2(-0.034, 0.0), vec2(0.025, 0.028)));  // kindben
	face = min(face, ell(hp, vec2(0.034, 0.0), vec2(0.025, 0.028)));
	face = min(face, ell(hp, vec2(0.0, -0.005), vec2(0.01, 0.02)));    // näsa
	face = min(face, ell(hp, vec2(0.0, -0.045), vec2(0.022, 0.009)));  // mun
	face = min(face, ell(hp, vec2(0.0, -0.075), vec2(0.018, 0.012)));  // haka
	float dy = drag * 0.17;
	float hands = min(hand(p, vec2(-0.135, 0.045), -1.0, dy * 1.1), hand(p, vec2(0.13, 0.025), 1.0, dy));
	// fläckigt tryck: huden fäster olika hårt
	float mott = 0.65 + 0.35 * fbm2(p * 70.0 + seed * 7.0);
	float clear = smoothstep(0.25, -0.15, face + n * 0.5) * mott;
	clear = max(clear, smoothstep(0.2, -0.12, hands + n * 0.4) * mott);
	clear *= press;
	// fingerränder efter händerna som glidit nedåt
	for (int k = 0; k < 4; k++) {
		for (int sgn = 0; sgn < 2; sgn++) {
			float hx = sgn == 0 ? -0.135 : 0.13;
			float hy0 = (sgn == 0 ? 0.045 : 0.025) + 0.07;
			float hy1 = hy0 - dy * (sgn == 0 ? 1.1 : 1.0) * (0.65 + 0.35 * fract(sin(float(k * 7 + sgn * 3) + seed) * 43758.5));
			float fx = (float(k) - 1.5) * 0.018 * 1.1;
			float inx = 1.0 - smoothstep(0.002, 0.006, abs(p.x - hx - fx + n * 0.012 + sin(p.y * 60.0 + float(k)) * 0.0015));
			float iny = smoothstep(hy1 - 0.01, hy1 + 0.01, p.y) * step(p.y, hy0);
			clear = max(clear, inx * iny * press * 0.8 * mott);
		}
	}
// avtrycket är mörkt och fett (huden lämnar en hinna), imman ljus
	float a = (fogm * (1.0 - clear) * 0.5 + clear * 0.22) * (1.0 - fade);
	vec3 col = mix(vec3(0.74, 0.76, 0.76), vec3(0.03, 0.03, 0.035), clear);
	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.35, clear);
	SPECULAR = 0.2;
	ALPHA = clamp(a, 0.0, 1.0);
}
