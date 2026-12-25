shader_type spatial;
// Cyklist (kinden city_traffic): cykel och förare i vertexfärg; där COLOR.a < 0,5 (jackan) tas färgen ur
// instansens custom data. Pedalerna och benen trampar runt (UV2.x = 1 för benen: vinkel efter sträckan i TIME).
varying vec3 jacket;
varying float jm;

void vertex() {
	jacket = INSTANCE_CUSTOM.rgb;
	jm = step(COLOR.a, 0.5);
	if (UV2.x > 0.5) {
		// benet: vrid runt vevlagret (lokalt y = 0.45, z = 0) med trampfrekvens, motsatt fas för andra benet
		float ph = TIME * 6.0 + INSTANCE_CUSTOM.a * 6.28 + UV2.y * 3.14159;
		vec2 c = vec2(0.45, 0.0);
		float k = clamp((1.0 - (VERTEX.y - 0.25) / 0.6), 0.0, 1.0); // foten rör sig mest, höften inte
		VERTEX.y += sin(ph) * 0.16 * k;
		VERTEX.z += cos(ph) * 0.16 * k;
	}
}

void fragment() {
	ALBEDO = mix(COLOR.rgb, jacket, jm);
	ROUGHNESS = 0.6;
}
