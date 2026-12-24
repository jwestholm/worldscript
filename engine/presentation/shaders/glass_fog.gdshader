shader_type spatial;
// Imma på en glasruta (motor): fukt som andas fram ur en punkt och sprider sig, ett finger som skriver i den
// (masken "writing": vit = torkat), rinnande droppar ur strecken. fog 0..1 = hur långt imman har bildats,
// write 0..1 = hur mycket av texten som syns (vänster till höger, i skrivordning), fade 0..1 = torkar bort.
render_mode blend_mix, cull_disabled, depth_draw_never;
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform sampler2D writing : source_color, filter_linear;
uniform float fog = 0.0;
uniform float write = 0.0;
uniform float fade = 0.0;
uniform float mirror = 1.0;   // 1: texten skrevs från andra sidan (spegelvänd härifrån)
uniform vec2 origin = vec2(0.5, 0.45);
uniform vec2 size = vec2(0.5, 0.6);
uniform float seed = 0.0;

void fragment() {
	vec2 uv = UV;
	vec2 p = uv * size;
	// imman växer ur andningspunkten: en mjuk, flikig fläck (inte hela rutan), plus kondens i nederkanten
	float d = length((uv - origin) * size * vec2(1.0, 1.15));
	float edge = fog * 0.3 + 0.05 * (fbm2(p * 9.0 + seed) - 0.5);
	float f = smoothstep(edge, edge - 0.1, d);
	f = max(f, smoothstep(0.86, 1.0, uv.y) * fog * 0.6 * (0.6 + 0.4 * fbm2(p * 14.0)));
	// pärlor: små droppar gör imman kornig, tätare i mitten
	float bead = smoothstep(0.55, 0.75, gnoise(p * 160.0 + seed));
	f *= 0.55 + 0.25 * fbm2(p * 30.0 + seed) + 0.2 * bead;
	f *= 1.0 - fade;
	// fingret: texten ligger i rutans mitt; skrivs fram från vänster (spegelvänt: från höger)
	vec2 tuv = (uv - vec2(0.5, 0.5)) / vec2(0.8, 0.62) + vec2(0.5, 0.62);
	if (mirror > 0.5) tuv.x = 1.0 - tuv.x;
	float inside = step(0.0, tuv.x) * step(tuv.x, 1.0) * step(0.0, tuv.y) * step(tuv.y, 1.0);
	float w = texture(writing, clamp(tuv, 0.0, 1.0)).a * inside;
	float shown = smoothstep(write * 1.1 - 0.05, write * 1.1 - 0.1, mirror > 0.5 ? 1.0 - tuv.x : tuv.x);
	w *= shown;
	// droppar under strecken: tunna, rinner nedåt med tiden
	float col = gnoise(vec2(floor(p.x * 90.0), seed)) ;
	float run = step(0.82, col) * smoothstep(0.0, 0.5, write);
	float drop = 0.0;
	for (int i = 1; i < 6; i++) {
		float ty = tuv.y - float(i) * 0.04 * write;
		drop = max(drop, texture(writing, vec2(tuv.x, clamp(ty, 0.0, 1.0))).a * inside * shown * (1.0 - float(i) / 6.0));
	}
	w = max(w, drop * run * 0.8);
	float a = f * 0.5 * (1.0 - w * 0.97);
	// imman sprider ljuset: ljus och mjuk; torkat glas är mörkt och klart
	ALBEDO = vec3(0.78, 0.8, 0.8);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	ALPHA = clamp(a, 0.0, 1.0);
}
