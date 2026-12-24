shader_type spatial;
// Ett handavtryck (smuts eller fukt) på insidan av ett glas: handflata, fyra fingrar och tumme som
// avståndsfält, ojämn täthet, en utsmetning nedåt där handen gled. UV 0..1 över en liten fyrkant.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.62, 0.58, 0.52, 0.75);
uniform float smear = 0.35;
uniform float seed = 0.0;

float capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - r;
}

void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y);
	// utsmetning: handen gled nedåt
	vec2 q = p;
	q.y += smear * smoothstep(0.55, 0.0, p.y) * 0.25;
	float d = length((q - vec2(0.5, 0.36)) / vec2(0.26, 0.22)) - 1.0;
	d *= 0.22;
	d = min(d, capsule(q, vec2(0.31, 0.5), vec2(0.24, 0.86), 0.055));
	d = min(d, capsule(q, vec2(0.43, 0.54), vec2(0.42, 0.95), 0.058));
	d = min(d, capsule(q, vec2(0.55, 0.54), vec2(0.6, 0.93), 0.056));
	d = min(d, capsule(q, vec2(0.66, 0.5), vec2(0.76, 0.8), 0.05));
	d = min(d, capsule(q, vec2(0.72, 0.32), vec2(0.92, 0.5), 0.06));
	float n = fbm4(p * 9.0 + seed);
	float fine = gnoise(p * 40.0 + seed * 2.0);
	float body = 1.0 - smoothstep(-0.01, 0.02, d + n * 0.03);
	// hudlinjer: tunnare täthet i små ränder, kanterna tätast
	float rim = smoothstep(-0.05, 0.0, d) * body;
	float dens = body * (0.45 + 0.35 * fine + 0.3 * rim) * (0.7 + 0.3 * n);
	// rinner lite nedanför
	float drip = smoothstep(0.03, 0.0, abs(fract(p.x * 7.0 + seed) - 0.5) * 0.14) * smoothstep(0.3, 0.0, p.y) * step(0.0, 0.2 - p.y + 0.15 * n) * smear;
	float a = clamp(dens + drip * 0.5, 0.0, 1.0) * tint.a;
	if (a < 0.02) discard;
	ALBEDO = tint.rgb * (0.8 + 0.2 * n);
	ALPHA = a;
}
