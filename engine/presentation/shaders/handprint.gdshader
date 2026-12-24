shader_type spatial;
// Ett handavtryck (smuts, fett eller fukt) på insidan av ett glas. Som ett riktigt avtryck: bara det som tog i
// syns. Handlovsvalkarna, valkarna under fingrarna och fingrarnas leder (glipor vid vecken), inte handflatans
// mitt. Ojämnt tryck, trasiga kanter, linjer i topparna, och en utsmetning i ränder där handen gled nedåt.
// Allt räknas i meter över fyrkanten (size). seed ger en ny hand (vänster/höger, spretning, tryck, saknade delar).
render_mode cull_disabled, depth_draw_never, blend_mix;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.62, 0.58, 0.52, 0.75);
uniform float smear = 0.35;
uniform float seed = 0.0;
uniform vec2 size = vec2(0.16, 0.24);

float h1(float x) { return fract(sin(x * 91.17 + seed * 13.3) * 43758.5453); }

// en mjuk ellipsformad valk: c mitt, r halvaxlar, a vinkel, pr tryck; kanten trasas upp av w
float pad(vec2 p, vec2 c, vec2 r, float a, float pr, float w) {
	vec2 d = p - c;
	float ca = cos(a);
	float sa = sin(a);
	d = vec2(ca * d.x + sa * d.y, -sa * d.x + ca * d.y) / r;
	float e = length(d) + w;
	// tätast strax innanför kanten (fettet trycks ut), tunnare mitt i
	return (1.0 - smoothstep(0.62, 1.0, e)) * pr * (0.75 + 0.35 * smoothstep(0.3, 0.85, e));
}

// avtrycket i punkten p (meter), utan utsmetning; tip = hur mycket av det som är fingertoppar (för linjerna)
float contact(vec2 p, float w, out float tip) {
	float side = h1(1.0) < 0.5 ? -1.0 : 1.0; // vänster eller höger hand
	float cx = size.x * 0.5;
	vec2 q = vec2(cx + (p.x - cx) * side, p.y);
	cx -= 0.012; // tummen tar plats på ena sidan
	float heavy = 0.7 + 0.6 * h1(2.0); // tyngre åt ena sidan
	float tilt = (q.x - cx) / 0.05 * (heavy - 1.0);
	float c = 0.0;
	// handlovsvalkar: tumvalken större
	c = max(c, pad(q, vec2(cx + 0.02, 0.085), vec2(0.022, 0.03), 0.3, 0.8 + 0.2 * h1(3.0), w));
	c = max(c, pad(q, vec2(cx - 0.024, 0.09), vec2(0.016, 0.03), -0.15, 0.55 + 0.4 * h1(4.0), w));
	c = max(c, pad(q, vec2(cx - 0.005, 0.068), vec2(0.03, 0.012), 0.1, 0.45 * h1(25.0), w)); // handloven, ibland
	c = max(c, pad(q, vec2(cx - 0.002, 0.126), vec2(0.036, 0.009), 0.05 * (h1(26.0) - 0.5), 0.3 + 0.3 * h1(27.0), w + 0.15)); // valkarna under fingrarna
	tip = 0.0;
	// fyra fingrar: valk vid roten, tre leder med veck emellan
	float spread = 0.09 + 0.12 * h1(5.0);
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float k = fi - 1.5;
		vec2 base = vec2(cx + k * 0.0205, 0.142 - abs(k) * 0.006);
		float a = k * spread + (h1(6.0 + fi) - 0.5) * 0.12;
		vec2 dir = vec2(sin(a), cos(a));
		float len = (i == 0 ? 0.072 : i == 1 ? 0.08 : i == 2 ? 0.075 : 0.058) * (0.95 + 0.1 * h1(10.0 + fi));
		float pr = clamp((0.55 + 0.45 * h1(14.0 + fi)) * (1.0 + tilt * 0.3), 0.0, 1.0);
		// ibland tar ett finger inte i alls (bara toppen, eller inget)
		float miss = h1(18.0 + fi);
		c = max(c, pad(q, base - vec2(0.0, 0.006), vec2(0.0115, 0.011), a, pr * 0.85, w));
		float l1 = len * 0.42;
		float l2 = len * 0.3;
		float l3 = len * 0.28;
		vec2 j1 = base + dir * l1;
		vec2 j2 = j1 + dir * l2;
		vec2 j3 = j2 + dir * l3;
		if (miss > 0.25) {
			c = max(c, pad(q, base + dir * l1 * 0.5, vec2(0.0088, l1 * 0.62), -a, pr * 0.6, w));
			c = max(c, pad(q, j1 + dir * l2 * 0.5, vec2(0.0084, l2 * 0.64), -a, pr * 0.7, w));
		}
		if (miss > 0.08) {
			float t = pad(q, j2 + dir * l3 * 0.42, vec2(0.0084, l3 * 0.7), -a, min(pr * 1.25, 1.0), w);
			c = max(c, t);
			tip = max(tip, t);
		}
	}
	// tummen: snett utåt, två leder, ofta bara toppen
	float ta = -0.75 - 0.3 * h1(22.0);
	vec2 tdir = vec2(-sin(ta), cos(ta));
	vec2 tb = vec2(cx + 0.032, 0.098);
	float tpr = 0.5 + 0.5 * h1(23.0);
	if (h1(24.0) > 0.4) {
		c = max(c, pad(q, tb + tdir * 0.018, vec2(0.0115, 0.017), ta, tpr * 0.6, w));
	}
	float tt = pad(q, tb + tdir * 0.044, vec2(0.0105, 0.017), ta, tpr, w);
	tip = max(tip, tt);
	c = max(c, tt);
	return c;
}

void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y) * size;
	// trasiga kanter: brus i meter
	float w = (fbm4(p * 140.0 + seed) - 0.5) * 0.5 + (gnoise(p * 600.0 + seed) - 0.5) * 0.18;
	// formen själv svajar lite (huden trycks olika), inte bara kanten
	vec2 pw = p + (vec2(fbm2(p * 45.0 + seed), fbm2(p * 45.0 + seed + 9.0)) - 0.5) * 0.007;
	float tip;
	float c = contact(pw, w, tip);
	// utsmetning: handen trycktes högt upp och gled nedåt innan den släppte; ränder längs rörelsen
	float slide = smear * 0.08;
	float trail = 0.0;
	for (int s = 1; s <= 7; s++) {
		float t = float(s) / 7.0;
		float tp;
		// bara där trycket var hårt följer smutsen med, och den sprids ut och tunnas när handen lyfter
		float cc = contact(pw + vec2(sin(t * 2.0 + seed) * 0.006, t * slide), w + t * 0.25, tp);
		trail = max(trail, smoothstep(0.45, 0.9, cc) * (1.0 - t) * (1.0 - t) * 0.7);
	}
	float streak = smoothstep(0.3, 0.8, gnoise(vec2(p.x * 520.0, p.y * 12.0 + seed)) * 0.7 + fbm2(p * 80.0) * 0.4);
	trail *= streak;
	// fingertoppslinjer (virvlar) och hudlinjer i handflatan; tonas bort när de blir för fina för skärmen
	float arg = length(p * vec2(1.0, 0.8) - vec2(size.x * 0.5, 0.2)) * 4200.0 + fbm4(p * 300.0) * 9.0;
	float aa = clamp(1.0 - fwidth(arg) * 0.35, 0.0, 1.0);
	float ridge = mix(1.0, 0.55 + 0.45 * sin(arg), aa * clamp(tip * 1.4, 0.0, 1.0));
	float palm_lines = 1.0 - 0.35 * smoothstep(0.92, 1.0, gnoise(vec2(p.x * 90.0 + p.y * 40.0, p.y * 900.0)));
	float dens = max(c * ridge * palm_lines, trail);
	// smutsen ligger ojämnt: fläckar, korn
	dens *= 0.55 + 0.6 * fbm4(p * 60.0 + seed * 2.0);
	dens *= mix(0.35, 1.0, smoothstep(0.3, 0.6, fbm4(p * 110.0 + seed * 3.0))); // fläckvis, inte heltäckande
	dens *= 0.85 + 0.3 * step(0.6, hash12(floor(p * 2500.0) + seed));
	float a = clamp(dens, 0.0, 1.0) * tint.a;
	if (a < 0.015) discard;
	ALBEDO = tint.rgb * (0.75 + 0.35 * fbm4(p * 30.0 + 3.0));
	ALPHA = a;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
