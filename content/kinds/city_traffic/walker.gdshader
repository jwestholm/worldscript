shader_type spatial;
// Gående och hundar (city_traffic): benen och armarna svänger i takt. INSTANCE_CUSTOM = (kläder r, g, b, fas);
// vertexfärgens alfa: 1 = tröja (kläderna), 0.5 = byxor (mörka, ur fasen), 0 = hud/hår/päls (vertexfärgen).
// UV2.x = led: 0 kropp, 1 vänster ben, 2 höger ben, 3 vänster arm, 4 höger arm. UV2.y = ledens höjd (pivot).
render_mode cull_back;

uniform float stride = 7.5;

varying vec3 col;

void vertex() {
	float ph = INSTANCE_CUSTOM.a * 6.2831 + TIME * stride;
	float j = floor(UV2.x + 0.5);
	float a = 0.0;
	if (j > 0.5 && j < 2.5) {
		a = sin(ph + (j > 1.5 ? 3.1416 : 0.0)) * 0.5;
	} else if (j > 2.5) {
		a = sin(ph + (j > 3.5 ? 0.0 : 3.1416)) * 0.4;
	}
	float py = UV2.y;
	vec3 v = VERTEX - vec3(0.0, py, 0.0);
	float ca = cos(a);
	float sa = sin(a);
	v = vec3(v.x, v.y * ca - v.z * sa, v.y * sa + v.z * ca);
	VERTEX = v + vec3(0.0, py, 0.0);
	vec3 shirt = INSTANCE_CUSTOM.rgb;
	float pr = fract(INSTANCE_CUSTOM.a * 7.13);
	vec3 pants = mix(vec3(0.08, 0.1, 0.16), vec3(0.22, 0.2, 0.18), pr);
	col = COLOR.a > 0.75 ? shirt : (COLOR.a > 0.25 ? pants : COLOR.rgb);
}

void fragment() {
	ALBEDO = col;
	ROUGHNESS = 0.85;
}
