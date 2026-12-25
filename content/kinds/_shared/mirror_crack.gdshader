shader_type spatial;
// Spegeln spricker: strålsprickor ut från en slagpunkt (sicksackande, olika långa, några grenar sig),
// ringsprickor i bitar mellan strålarna, krossat glas i mitten. Sprickan är en mörk skåra med en ljus
// glimt längs kanten (glaset bryter ljuset), inte ett vitt streck. grow 0..1: hur långt den har spruckit.
render_mode blend_mix, cull_back, depth_draw_never, shadows_disabled;
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform float grow = 0.0;
uniform vec2 size = vec2(0.42, 0.54);
uniform vec2 center = vec2(0.0);
uniform float seed = 0.0;

float h1(float x) {
	return fract(sin(x * 91.17 + seed * 13.3) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * size * vec2(1.0, -1.0) - center;
	float r = length(p);
	float a = atan(p.y, p.x);
	float line = 0.0;
	float glint = 0.0;
	const int N = 13;
	for (int i = 0; i < N; i++) {
		float fi = float(i);
		float a0 = (fi + h1(fi) * 0.7) / float(N) * TAU;
		// sicksack: vinkeln vandrar med avståndet
		float seg = floor(r * 22.0 + h1(fi + 11.0) * 3.0);
		float aw = a0 + (h1(fi * 7.3 + seg * 1.7) - 0.5) * 0.06 + (gnoise(vec2(r * 3.0, fi * 3.1 + seed)) - 0.5) * 0.12;
		float len = (0.12 + 0.35 * h1(fi + 7.0)) * grow;
		float da = abs(mod(a - aw + PI, TAU) - PI);
		float dist = da * r;
		float w = mix(0.0011, 0.0004, clamp(r / 0.3, 0.0, 1.0));
		float on = step(r, len) * smoothstep(w * 2.5, w * 0.6, dist);
		line = max(line, on);
		glint = max(glint, step(r, len) * smoothstep(w * 4.0, w * 2.0, dist) * (1.0 - on));
		// en gren från strålens mitt
		if (h1(fi + 3.0) > 0.55) {
			float br = len * (0.35 + 0.3 * h1(fi + 5.0));
			vec2 bp = vec2(cos(aw), sin(aw)) * br;
			vec2 q = p - bp;
			float ba = aw + (h1(fi + 9.0) > 0.5 ? 0.6 : -0.6);
			vec2 bd = vec2(cos(ba), sin(ba));
			float along = dot(q, bd);
			float side = abs(dot(q, vec2(-bd.y, bd.x)));
			float bl = len * 0.45;
			float bon = step(0.0, along) * step(along, bl) * smoothstep(0.0018, 0.0006, side);
			line = max(line, bon * step(br, len));
		}
	}
	// ringsprickor: bågar mellan strålarna, på några radier
	for (int k = 0; k < 3; k++) {
		float rk = (0.035 + 0.05 * float(k) + 0.02 * h1(float(k) + 20.0)) * (0.6 + 0.4 * grow);
		float dr = abs(r - rk - (gnoise(vec2(a * 3.0, float(k) + seed)) - 0.5) * 0.012);
		float arc = step(0.45, gnoise(vec2(a * 2.2 + float(k) * 5.0, seed * 2.0)));
		line = max(line, smoothstep(0.0014, 0.0005, dr) * arc * step(rk, 0.3 * grow + 0.02));
	}
	// krossat i mitten: små flagor, frostigt
	float crush = smoothstep(0.022 * grow, 0.0, r) * (0.5 + 0.5 * step(0.5, gnoise(p * 600.0 + seed)));
	vec3 col = mix(vec3(0.015), vec3(0.7, 0.72, 0.74), glint * 0.6 + crush * 0.6);
	ALBEDO = col;
	ROUGHNESS = 0.25;
	SPECULAR = 0.8;
	ALPHA = clamp(line * 0.8 + glint * 0.18 + crush * 0.55, 0.0, 1.0);
}
