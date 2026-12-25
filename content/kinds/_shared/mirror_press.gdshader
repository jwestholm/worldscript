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
	fd += (fbm2(p * 6.0 + seed * 1.7) - 0.5) * 0.11 + (fbm2(p * 15.0 - seed) - 0.5) * 0.04; // flikig kant, inte en cirkel
	float fogm = smoothstep(fog * 0.24 + 0.07 * n, fog * 0.24 - 0.08, fd);
	fogm *= 0.45 + 0.35 * fbm2(p * 55.0 + seed * 3.0) + 0.2 * smoothstep(0.55, 0.78, gnoise(p * 260.0 + seed));
	// ansiktet: ett svagt helt avtryck (värmen från huden) och starkare, fläckiga tryckpunkter där det tar i
	// glaset (panna, näsrygg och nästipp, läppar, haka, lite kindben). Kanterna fransiga, aldrig rena ellipser.
	float c = cos(tilt), s = sin(tilt);
	vec2 w2 = vec2(fbm2(p * 18.0 + seed), fbm2(p * 18.0 + seed + 5.2)) - 0.5;
	vec2 hp = mat2(vec2(c, -s), vec2(s, c)) * (p - vec2(0.0, 0.03)) + w2 * 0.018;
	float whole = ell(hp, vec2(0.0, 0.0), vec2(0.07, 0.1));
	float face = ell(hp, vec2(0.0, 0.058), vec2(0.044, 0.022));        // panna
	face = min(face, ell(hp, vec2(0.0, 0.012), vec2(0.008, 0.026)));   // näsrygg
	face = min(face, ell(hp, vec2(0.0, -0.012), vec2(0.012, 0.01)));   // nästipp
	face = min(face, ell(hp, vec2(0.0, -0.043), vec2(0.02, 0.007)));   // läppar
	face = min(face, ell(hp, vec2(0.0, -0.074), vec2(0.016, 0.011)));  // haka
	float cheeks = min(ell(hp, vec2(-0.038, 0.004), vec2(0.02, 0.022)), ell(hp, vec2(0.038, 0.004), vec2(0.02, 0.022)));
	float dy = drag * 0.17;
	float hands = min(hand(p + w2 * 0.012, vec2(-0.135, 0.045), -1.0, dy * 1.1), hand(p + w2 * 0.012, vec2(0.13, 0.025), 1.0, dy));
	// fläckigt tryck: huden fäster olika hårt, och imman drar sig fransigt tillbaka in i avtrycket
	float mott = 0.55 + 0.45 * smoothstep(0.3, 0.7, fbm2(p * 60.0 + seed * 7.0));
	float fr = (fbm2(p * 90.0 + seed * 2.0) - 0.5) * 0.9;
	float clear = smoothstep(0.35, -0.25, whole + fr * 0.6) * 0.32;
	clear = max(clear, smoothstep(0.15, -0.35, face + fr) * mott);
	clear = max(clear, smoothstep(0.1, -0.4, cheeks + fr) * mott * 0.55);
	clear = max(clear, smoothstep(0.12, -0.3, hands + fr * 0.8) * mott);
	clear *= press;
	// fingerränder efter händerna som glidit nedåt: vingliga, olika breda, smalnar och bleknar uppåt (imman har
	// hunnit lägga sig igen där de var först), en droppe som runnit vidare här och där
	for (int k = 0; k < 4; k++) {
		for (int sgn = 0; sgn < 2; sgn++) {
			float hx = sgn == 0 ? -0.135 : 0.13;
			float hy0 = (sgn == 0 ? 0.045 : 0.025) + 0.07;
			float rk = fract(sin(float(k * 7 + sgn * 3) + seed) * 43758.5);
			float hy1 = hy0 - dy * (sgn == 0 ? 1.1 : 1.0) * (0.65 + 0.35 * rk);
			float fx = (float(k) - 1.5) * 0.018 * 1.1;
			float along = clamp((hy0 - p.y) / max(hy0 - hy1, 0.001), 0.0, 1.0); // 0 överst, 1 nere vid fingret
			float wdt = mix(0.0016, 0.0055, along) * (0.7 + 0.6 * fbm2(vec2(p.y * 40.0, float(k) + seed)));
			float xo = p.x - hx - fx + sin(p.y * 45.0 + float(k) * 2.1 + seed) * 0.0022 + (fbm2(vec2(p.y * 25.0, float(k * 3 + sgn))) - 0.5) * 0.006;
			float inx = 1.0 - smoothstep(wdt * 0.5, wdt, abs(xo));
			float iny = smoothstep(hy1 - 0.006, hy1 + 0.004, p.y) * step(p.y, hy0);
			clear = max(clear, inx * iny * press * mix(0.35, 0.85, along) * mott);
			// en droppe som runnit vidare nedanför fingret
			float drip = (1.0 - smoothstep(0.0008, 0.0016, abs(xo + 0.001))) * smoothstep(hy1 - 0.05 * rk * drag, hy1 - 0.004, p.y) * step(p.y, hy1);
			clear = max(clear, drip * press * 0.6 * step(0.45, rk));
		}
	}
// avtrycket är mörkt och fett (huden lämnar en hinna), imman ljus
	// imman är ett grått dis som suddar ut spegelbilden, inte vit färg: den lyser bara svagt i lampans ljus
	float a = (fogm * (1.0 - clear) * 0.4 + clear * 0.22) * (1.0 - fade);
	vec3 col = mix(vec3(0.42, 0.44, 0.45), vec3(0.03, 0.03, 0.035), clear);
	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.35, clear);
	SPECULAR = 0.2;
	ALPHA = clamp(a, 0.0, 1.0);
}
