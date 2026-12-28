shader_type spatial;
render_mode cull_disabled;

// Vertex colors are stored linear. COLOR.a = flutter mask (1 = leaves/needles).
uniform float wind_strength = 0.4;
uniform float sway_height = 16.0;
// barkens mönster (bara trä, COLOR.a < 0,5): 3D-brus i trädets koordinater, så ingen söm runt stammen
uniform float bark_detail = 1.0;

varying vec3 lp;

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	lp = VERTEX;
	float h = clamp(VERTEX.y / sway_height, 0.0, 1.0);
	float ph = INSTANCE_CUSTOM.r * 6.2831853;
	vec3 wdir = normalize((inverse(mat3(MODEL_MATRIX)) * vec3(1.0, 0.0, 0.4)));
	float s = sin(TIME * 1.1 + ph) * 0.7 + sin(TIME * 2.3 + ph * 1.7) * 0.3;
	VERTEX += wdir * (s * wind_strength * h * h);
	float flutter = sin(TIME * 6.0 + VERTEX.x * 1.7 + VERTEX.z * 2.1 + ph) * 0.05 * COLOR.a;
	VERTEX.xz += vec2(flutter) * wind_strength;
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (COLOR.a < 0.5 && bark_detail > 0.0) {
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		if (lum > 0.45) {
			// ljus bark (björk): korta mörka tvärstreck och lite fläckighet
			float dash = smoothstep(0.74, 0.84, vnoise3(lp * vec3(7.0, 46.0, 7.0)));
			float n = vnoise3(lp * vec3(4.0, 9.0, 4.0));
			c *= mix(1.0, (1.0 - 0.6 * dash) * (0.9 + 0.18 * n), bark_detail);
		} else {
			// mörk bark: längsgående sprickor som bryts av, plattor emellan, finare korn
			float f = vnoise3(lp * vec3(34.0, 1.6, 34.0));
			float ridge = pow(1.0 - abs(2.0 * f - 1.0), 3.0);
			float brk = smoothstep(0.25, 0.6, vnoise3(lp * vec3(9.0, 2.6, 9.0)));
			float crack = smoothstep(0.55, 0.9, ridge) * brk;
			float g = vnoise3(lp * vec3(46.0, 7.0, 46.0));
			c *= mix(1.0, (1.0 - 0.55 * crack) * (0.9 + 0.22 * g), bark_detail);
		}
	}
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
