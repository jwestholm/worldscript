shader_type spatial;
// Ljus som läcker ut under en stängd dörr, på golvet utanför: en varm rand vid tröskeln som bleknar utåt.
// Två fötters skuggor (feet.x, feet.y = läge längs dörren 0..1, < -1 = borta) bryter ljuset. light = styrka.
// UV.x längs dörren, UV.y från tröskeln (0) och ut (1). Lampan där inne fladdrar lite.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float light = 0.0;
uniform vec2 feet = vec2(-9.0, -9.0);
uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.42);
uniform float width_m = 0.9;

void fragment() {
	float u = UV.x;
	float v = UV.y;
	// ljuset faller ut ur springan: starkast vid tröskeln, bred kägla utåt, mjukt mot karmarna
	// karmarna skär ljuset skarpt vid tröskeln, längre ut sprids det och kanterna mjuknar
	float spread = smoothstep(0.02 - 0.1 * v, 0.1 + 0.25 * v, u) * smoothstep(0.98 + 0.1 * v, 0.9 - 0.25 * v, u);
	float fall = exp(-v * 4.5) * (1.0 - smoothstep(0.35, 1.0, v));
	// fötterna: två skuggor som sträcker sig utåt (ljuset kommer inifrån, lågt)
	float sh = 0.0;
	for (int i = 0; i < 2; i++) {
		float f = i == 0 ? feet.x : feet.y;
		float d = abs(u - f) * width_m;
		float w = 0.045 + v * 0.06; // skuggan vidgas utåt
		sh = max(sh, 1.0 - smoothstep(w * 0.6, w, d));
	}
	float flick = 0.92 + 0.08 * sin(TIME * 23.0) * sin(TIME * 7.3);
	// unshaded + blend_add: färgen läggs ovanpå golvet som ljus
	ALBEDO = tint * light * spread * fall * (1.0 - sh * 0.92) * flick;
}
