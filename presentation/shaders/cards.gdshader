shader_type spatial;
render_mode cull_disabled;
// Bladkort: textur med genomskinliga kanter (alpha scissor), vind som trees.gdshader.
uniform sampler2D card_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind_strength = 0.4;
uniform float sway_height = 16.0;
uniform float alpha_cut = 0.4;
uniform float translucency = 0.35;

void vertex() {
	float h = clamp(VERTEX.y / sway_height, 0.0, 1.0);
	float ph = INSTANCE_CUSTOM.r * 6.2831853;
	vec3 wdir = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(1.0, 0.0, 0.4));
	float s = sin(TIME * 1.1 + ph) * 0.7 + sin(TIME * 2.3 + ph * 1.7) * 0.3;
	VERTEX += wdir * (s * wind_strength * h * h);
	float flutter = sin(TIME * 6.0 + VERTEX.x * 1.7 + VERTEX.z * 2.1 + ph) * 0.06 * COLOR.a;
	VERTEX.xz += vec2(flutter) * wind_strength;
}

void fragment() {
	vec4 t = texture(card_tex, UV);
	ALBEDO = COLOR.rgb * t.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	// Kronans "rundade" normal ska gälla på båda sidor av kortet.
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = COLOR.rgb * translucency;
}
