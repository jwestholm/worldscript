shader_type spatial;
// Bärbar dators skärm (home_electronics): ett skrivbord i UV 0..1 på framsidan (vertexfärg röd > 0.5),
// svart på kanterna. Bakgrund i mjuka blå-lila vågor, ett aktivitetsfält och två fönster. Lyser när den är på.
render_mode specular_schlick_ggx;

uniform float on = 1.0;

float box(vec2 p, vec2 a, vec2 b) {
	vec2 s = step(a, p) * step(p, b);
	return s.x * s.y;
}

void fragment() {
	vec2 uv = vec2(1.0 - UV.x, UV.y);
	// svart ram (bezel) 4 % runt om, lite mer nertill
	float inside = box(uv, vec2(0.025, 0.035), vec2(0.975, 0.93));
	vec2 q = (uv - vec2(0.025, 0.035)) / vec2(0.95, 0.895);
	vec3 bg = mix(vec3(0.08, 0.2, 0.42), vec3(0.42, 0.22, 0.55), q.x * 0.7 + q.y * 0.3);
	float wave = sin(q.x * 6.0 + q.y * 3.0) * 0.5 + 0.5;
	bg = mix(bg, vec3(0.2, 0.55, 0.75), smoothstep(0.75, 0.95, wave) * 0.5);
	vec3 col = bg;
	// fönster 1: ett dokument
	float w1 = box(q, vec2(0.08, 0.22), vec2(0.58, 0.86));
	float t1 = box(q, vec2(0.08, 0.8), vec2(0.58, 0.86));
	col = mix(col, vec3(0.96), w1);
	col = mix(col, vec3(0.86, 0.87, 0.9), t1);
	float lines = step(0.5, fract(q.y * 34.0)) * box(q, vec2(0.12, 0.3), vec2(0.5 + 0.04 * sin(q.y * 50.0), 0.74));
	col = mix(col, vec3(0.55, 0.56, 0.6), lines * w1 * 0.7);
	// fönster 2: en bild
	float w2 = box(q, vec2(0.5, 0.12), vec2(0.92, 0.6));
	vec3 pic = mix(vec3(0.95, 0.7, 0.4), vec3(0.3, 0.5, 0.7), q.y * 2.0 - 0.3);
	pic = mix(pic, vec3(0.15, 0.3, 0.18), step(q.y, 0.25 + 0.05 * sin(q.x * 20.0)));
	col = mix(col, pic, w2);
	col = mix(col, vec3(0.86, 0.87, 0.9), box(q, vec2(0.5, 0.56), vec2(0.92, 0.6)));
	// aktivitetsfältet
	col = mix(col, vec3(0.12, 0.13, 0.16), step(q.y, 0.06));
	for (int i = 0; i < 6; i++) {
		float x = 0.36 + float(i) * 0.05;
		col = mix(col, vec3(0.5 + 0.08 * float(i), 0.6, 0.85 - 0.06 * float(i)), box(q, vec2(x, 0.012), vec2(x + 0.035, 0.05)));
	}
	float face = step(0.5, COLOR.r);
	vec3 img = col * inside * face;
	ALBEDO = vec3(0.02);
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
	EMISSION = img * 1.1 * on;
}
