shader_type spatial;
// Ett vått avtryck av en bar fot på golvet. Bara det som tar i syns: hälen, ytterkanten (fotvalvet lyfter
// insidan), trampdynan och tårna, med en mörk fuktrand där vattnet drar ihop sig. Vattnet är blankt (ficklampan
// glänser i det) och golvet under blir mörkare. dry 0..1 torkar bort det, kanterna först. Ingen textur: allt
// räknas över en liggande fyrkant (size i meter, y längs foten, tårna mot +y). seed ger en ny fot.
render_mode cull_disabled, depth_draw_never, blend_mix;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform vec2 size = vec2(0.12, 0.28);
uniform float seed = 0.0;
uniform float left = 0.0;    // 1 = vänster fot (spegelvänd)
uniform float dry = 0.0;     // 0 = nytt, 1 = borta
uniform float appear = 1.0;  // tonas in när foten sätts ner
uniform vec4 tint : source_color = vec4(0.08, 0.075, 0.07, 1.0);

float h1(float x) { return fract(sin(x * 91.17 + seed * 13.3) * 43758.5453); }

float blob(vec2 p, vec2 c, vec2 r, float a) {
	vec2 d = p - c;
	float ca = cos(a);
	float sa = sin(a);
	d = vec2(ca * d.x + sa * d.y, -sa * d.x + ca * d.y) / r;
	return length(d);
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

void fragment() {
	// UV över planet: x tvärs, y längs; meter med origo i fotens mitt
	vec2 p = (UV - 0.5) * size;
	p.y = -p.y;
	if (left > 0.5) p.x = -p.x;
	float w = (fbm2(p * 60.0 + seed) - 0.5) * 0.35;
	float L = size.y;
	// häl, ytterkant (bredare bak, smal fram), trampdyna snett: mjukt sammansmälta som en riktig fot
	float f = blob(p, vec2(0.003, -0.37 * L), vec2(0.03, 0.04), 0.0);
	f = smin(f, blob(p, vec2(0.017, -0.12 * L), vec2(0.021, 0.065), 0.1), 0.35);
	f = smin(f, blob(p, vec2(0.0, 0.17 * L), vec2(0.046, 0.032), -0.2), 0.35);
	// tårna: stortån störst och lite isär, de andra i en båge
	vec2 toes[5] = vec2[5](vec2(-0.026, 0.33), vec2(-0.004, 0.345), vec2(0.012, 0.335), vec2(0.026, 0.315), vec2(0.037, 0.29));
	vec2 tr[5] = vec2[5](vec2(0.013, 0.017), vec2(0.008, 0.009), vec2(0.007, 0.008), vec2(0.0065, 0.0075), vec2(0.006, 0.007));
	float toe_c = 1e3;
	for (int i = 0; i < 5; i++) {
		vec2 c = vec2(toes[i].x, toes[i].y * L) + vec2(h1(float(i)) - 0.5, h1(float(i) + 7.0) - 0.5) * 0.004;
		toe_c = min(toe_c, blob(p, c, tr[i] * (1.1 + 0.25 * h1(float(i) + 3.0)), 0.0));
	}
	f = min(f, toe_c);
	// ojämnt: vattnet ligger inte jämnt, torkar från kanterna
	float e = f + w - dry * 0.75;
	float inside = 1.0 - smoothstep(0.82, 1.0, e);
	float rim = smoothstep(0.6, 0.9, e) * inside; // fuktranden där vattnet drar ihop sig
	// svagt: man ska skymta det i ljuskäglan (mest glansen i vattnet), inte se en svart stämpel
	float a = inside * (0.2 + 0.16 * rim) * (1.0 - smoothstep(0.75, 1.0, dry)) * appear;
	// små stänk runt tårna och hälen (vattnet droppar av foten)
	float sp = step(0.93, gnoise(p * 260.0 + seed)) * (1.0 - smoothstep(1.0, 2.2, f)) * (1.0 - dry) * appear;
	a = max(a, sp * 0.35);
	if (a < 0.02) discard;
	ALBEDO = tint.rgb * (1.0 - 0.3 * rim);
	ROUGHNESS = mix(0.04, 0.5, dry + rim * 0.3);
	SPECULAR = 0.6;
	ALPHA = a * tint.a;
}
