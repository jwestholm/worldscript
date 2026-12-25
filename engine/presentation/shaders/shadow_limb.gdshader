shader_type spatial;
// En lem av skugga (fingrar runt dörrkanten, handen under sängen): svart, ytan fräts sönder av rörligt brus så att
// formen aldrig syns tydligt, kanterna trasiga som rök; en mycket svag kall ljuskant. Samma uttryck som skuggfiguren.
render_mode unshaded, cull_disabled, depth_draw_opaque;
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform float alpha = 1.0;
uniform float erode = 0.55; // hur mycket som fräts bort (0 = hel form, 1 = nästan bara rök)
varying vec3 wp;
void vertex() {
	vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = fbm2(vec2(w0.x * 9.0 + w0.z * 7.0, w0.y * 9.0 - TIME * 0.9));
	VERTEX += NORMAL * (n - 0.5) * 0.012;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float fres = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	vec2 q = vec2(wp.x + wp.z, wp.y) * 9.0;
	float smoke = fbm4(q + vec2(TIME * 0.4, -TIME * 1.1));
	float holes = fbm2(q * 2.3 + vec2(-TIME * 0.7, -TIME * 1.5)) - 0.5;
	float dens = smoothstep(0.15, 0.55, fres + (smoke - 0.5) * 0.9) * smoothstep(-0.35 + erode * 0.3, 0.05, holes + 0.25 - erode * 0.25);
	float dither = hash12(floor(FRAGCOORD.xy)) * 0.6 + 0.2;
	if (dens * alpha < dither) {
		discard;
	}
	float rim = pow(1.0 - fres, 3.0);
	ALBEDO = vec3(0.006, 0.005, 0.006) + vec3(0.03, 0.035, 0.045) * rim;
}
