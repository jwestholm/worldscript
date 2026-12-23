// Gemensamt för speglar och glas (engine/presentation/reflections.gd).
// Spegelkameran tittar genom ytan från spegelpunkten, med bildfönstret exakt på ytans rektangel, så att
// en punkt på ytan hittar sin pixel ur världspositionen.
uniform sampler2D refl : source_color, filter_linear, repeat_disable;
uniform vec3 c_w = vec3(0.0);       // rektangelns mitt (värld)
uniform vec3 x_w = vec3(1.0, 0.0, 0.0); // spegelkamerans högerriktning (värld)
uniform vec3 u_w = vec3(0.0, 1.0, 0.0); // uppåt i ytan (värld)
uniform vec2 half_size = vec2(0.5);
uniform float live = 0.0;           // 0 = ingen kamerabild just nu, 1 = full
uniform float strength = 1.0;
uniform float wear = 0.0;           // fläckar, slitet silver, smuts
uniform vec4 base : source_color = vec4(0.22, 0.24, 0.24, 1.0);

varying vec3 wpos;

float rf_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float rf_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(rf_hash(i), rf_hash(i + vec2(1.0, 0.0)), u.x), mix(rf_hash(i + vec2(0.0, 1.0)), rf_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec2 rf_uv() {
	vec3 rel = wpos - c_w;
	return vec2(0.5 + 0.5 * dot(rel, x_w) / half_size.x, 0.5 - 0.5 * dot(rel, u_w) / half_size.y);
}

// 0 = rent, 1 = helt dött (silvret borta, smuts)
float rf_wear(vec2 uv) {
	if (wear <= 0.0) {
		return 0.0;
	}
	vec2 p = uv * half_size * 8.0;
	// oktaverna vrids mot varandra, annars blir fläckarna rutiga
	mat2 m = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float n = rf_noise(p) * 0.55 + rf_noise(m * p * 2.7 + 1.3) * 0.28 + rf_noise(m * m * p * 7.9 + 4.1) * 0.17;
	float edge = 1.0 - smoothstep(0.0, 0.12, min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)));
	return clamp(smoothstep(0.55, 0.85, n + edge * 0.45) * wear + n * wear * 0.25, 0.0, 1.0);
}
