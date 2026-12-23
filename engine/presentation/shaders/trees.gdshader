shader_type spatial;
render_mode cull_disabled;

// Vertex colors are stored linear. COLOR.a = flutter mask (1 = leaves/needles).
uniform float wind_strength = 0.4;
uniform float sway_height = 16.0;

void vertex() {
	float h = clamp(VERTEX.y / sway_height, 0.0, 1.0);
	float ph = INSTANCE_CUSTOM.r * 6.2831853;
	vec3 wdir = normalize((inverse(mat3(MODEL_MATRIX)) * vec3(1.0, 0.0, 0.4)));
	float s = sin(TIME * 1.1 + ph) * 0.7 + sin(TIME * 2.3 + ph * 1.7) * 0.3;
	VERTEX += wdir * (s * wind_strength * h * h);
	float flutter = sin(TIME * 6.0 + VERTEX.x * 1.7 + VERTEX.z * 2.1 + ph) * 0.05 * COLOR.a;
	VERTEX.xz += vec2(flutter) * wind_strength;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
