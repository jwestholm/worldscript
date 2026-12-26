shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Avtryck i tyg (haunt sit_dent): en mjuk mörk oval med en ljusare vulst runt kanten, som en grop i ett överkast.
// amount 0..1 tonar in gropen.
uniform float amount = 1.0;

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float hollow = pow(1.0 - smoothstep(0.0, 0.9, r), 0.7) * 0.75;
	float rim = smoothstep(0.78, 0.9, r) * (1.0 - smoothstep(0.9, 1.0, r)) * 0.07;
	bool light = rim > hollow;
	ALBEDO = light ? vec3(1.0) : vec3(0.0);
	ALPHA = (light ? rim : hollow) * amount;
}
