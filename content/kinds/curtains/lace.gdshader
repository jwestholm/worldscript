shader_type spatial;
render_mode cull_disabled;
// Spets och tyg: UV = (längs tyget, nedåt) i meter. COLOR.rgb = färg, COLOR.a = spets (1) eller tätt tyg (0).
// Spetsen är ett mönster av hål (alpha scissor) med blommor och en tandad nederkant.
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV * vec2(28.0, 28.0);
	vec2 c = fract(q) - 0.5;
	vec2 cell = floor(q);
	// nät: tunna trådar i ett rutnät, blommor i varannan ruta
	float net = 1.0 - smoothstep(0.06, 0.1, min(abs(c.x), abs(c.y)));
	vec2 m = fract(UV * 3.5) - 0.5;
	float flower = smoothstep(0.24, 0.2, length(m)) * (0.5 + 0.5 * cos(atan(m.y, m.x) * 6.0));
	float ring = smoothstep(0.03, 0.0, abs(length(m) - 0.3));
	float lace = max(max(net, flower), ring);
	float a = mix(1.0, lace, COLOR.a);
	// tandad kant nertill på spetsen (UV.y = 0 i nederkanten om den sätts så)
	if (a < 0.4) {
		discard;
	}
	vec3 col = COLOR.rgb * (0.85 + 0.15 * gnoise(UV * 40.0));
	float rough = 0.95;
	col = mood_surface(col, wpos, rough);
	ALBEDO = col;
	ROUGHNESS = rough;
	BACKLIGHT = col * 0.6;
}
