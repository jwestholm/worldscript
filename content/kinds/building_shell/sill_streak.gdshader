shader_type spatial;
// Smuts som regnet drar ner från fönsterblecket: en tunn yta på fasaden under blecket. UV.x tvärs (0..1),
// UV.y nedåt från blecket (0 överst). COLOR.r = slump (per fönster), COLOR.g = antal gallerstänger / 64
// (rosten rinner från varje stångfot), COLOR.b = längd i meter / 2. Kraftigast under bleckets ändar, där
// vattnet rinner av; däremellan glesa, ojämna ränder och en svag grå slöja.
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform vec4 grime : source_color = vec4(0.1, 0.095, 0.085, 1.0);
uniform vec4 rust : source_color = vec4(0.34, 0.17, 0.08, 1.0);

varying vec4 col;

void vertex() {
	col = COLOR;
}

void fragment() {
	float seed = col.r * 37.0;
	float len_m = col.b * 2.0;
	vec2 uv = UV;
	float x = uv.x;
	float y = uv.y; // 0 vid blecket, 1 längst ner
	float ym = y * len_m;
	// ränderna slingrar lite (vattnet följer putsens ojämnheter)
	float xw = x + (fbm2(vec2(ym * 1.3, seed)) - 0.5) * 0.03;
	// ändarna: två breda drag som når längst ner
	float ends = exp(-pow((xw - 0.035) / 0.035, 2.0)) * (0.8 + 0.4 * fbm2(vec2(seed, 1.0))) + exp(-pow((xw - 0.965) / 0.035, 2.0)) * (0.8 + 0.4 * fbm2(vec2(seed, 2.0)));
	float end_len = 0.75 + 0.25 * fbm2(vec2(seed * 1.7, xw * 3.0));
	ends *= 1.0 - smoothstep(end_len * 0.5, end_len, y);
	// glesa ränder i mitten, var och en med egen längd
	float colm = smoothstep(0.55, 0.8, fbm2(vec2(xw * 38.0, seed)));
	float clen = 0.15 + 0.7 * fbm2(vec2(xw * 21.0, seed + 5.0));
	float mid = colm * (1.0 - smoothstep(clen * 0.4, clen, y)) * 0.7;
	// en svag slöja rakt under blecket
	float veil = (1.0 - smoothstep(0.0, 0.35, y)) * 0.35 * (0.6 + 0.6 * fbm2(vec2(xw * 6.0, ym * 2.0 + seed)));
	float g = max(max(ends, mid), veil);
	// rost under varje gallerstång: tunna, raka och korta
	float nb = col.g * 64.0;
	float r = 0.0;
	if (nb > 0.5) {
		float bx = fract(xw * nb + 0.5);
		float near = exp(-pow((bx - 0.5) / 0.06, 2.0));
		float rl = 0.12 + 0.35 * fbm2(vec2(floor(xw * nb + 0.5) * 3.1, seed + 9.0));
		r = near * (1.0 - smoothstep(rl * 0.3, rl, y)) * 0.75;
	}
	// kornig: smutsen sitter i putsens porer
	float grain = 0.65 + 0.5 * fbm4(vec2(x * 90.0, ym * 60.0) + seed);
	float a = clamp(max(g, r) * grain, 0.0, 1.0) * smoothstep(0.0, 0.03, x) * smoothstep(0.0, 0.03, 1.0 - x);
	if (a < 0.01) discard;
	ALBEDO = mix(grime.rgb, rust.rgb, clamp(r / max(max(g, r), 0.001), 0.0, 1.0) * 0.8);
	ROUGHNESS = 1.0;
	ALPHA = a * 0.85;
}
