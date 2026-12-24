shader_type spatial;
// Dammig spindelväv (ett gammalt nät i ett hörn): tunt, grått, trasigt. COLOR.a = täthet (0 = bara trådar).
// Nätet är inte jämnt: tätare mot hörnet, hål, revor, dammklumpar. Släpper igenom det mesta av ljuset men
// lyser upp när ficklampan träffar det (lite framåtspritt ljus: silke glänser i motljus).
render_mode cull_disabled, depth_draw_never, blend_mix;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float dens = COLOR.a;
	vec2 q = lp.xz * 9.0 + lp.y * 5.0;
	float n = fbm4(q);
	float holes = smoothstep(0.38, 0.5, n);
	// fina trådar i nätet (en väv av korsande linjer) och dammklumpar
	// fibrer: långa, oregelbundna strån i några riktningar (inget rutnät)
	vec2 r1 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q;
	vec2 r2 = mat2(vec2(0.2, -0.98), vec2(0.98, 0.2)) * q;
	float fib = max(smoothstep(0.62, 0.72, fbm2(r1 * vec2(0.6, 9.0))), smoothstep(0.64, 0.74, fbm2(r2 * vec2(0.6, 7.0) + 3.0)));
	float clump = smoothstep(0.7, 0.85, fbm2(q * 2.3 + 5.0));
	float a = dens * (0.45 * holes + 0.6 * fib * holes + 0.6 * clump);
	if (a < 0.015) discard;
	ALBEDO = mix(vec3(0.55, 0.53, 0.5), vec3(0.4, 0.38, 0.34), clump);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.35);
	ALPHA = clamp(a, 0.0, 0.8);
}
