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

float rf_fbm(vec2 p) {
	// fem oktaver, var och en vriden mot den förra (annars blir fläckarna rutiga eller rombiska)
	mat2 m = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float a = 0.5;
	float n = 0.0;
	for (int i = 0; i < 5; i++) {
		n += rf_noise(p) * a;
		p = m * p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return n / 0.97;
}

// 0 = rent, 1 = helt dött (silvret borta, smuts)
// Silvret släpper från kanterna och hörnen och kryper inåt i flikiga, förgrenade fläckar (mest nedtill, där
// fukten står), och strösslar små nålhål över hela glaset.
float rf_wear(vec2 uv) {
	if (wear <= 0.0) {
		return 0.0;
	}
	vec2 p = uv * half_size * 7.0;
	vec2 q = p + 0.9 * vec2(rf_fbm(p * 1.3 + 3.1), rf_fbm(p * 1.3 + 7.7)) - 0.45;
	float n = rf_fbm(q);
	float dx = min(uv.x, 1.0 - uv.x);
	float dy = min(uv.y, (1.0 - uv.y) * 0.55); // nederkanten (uv.y = 1) angrips mer
	float edge = 1.0 - smoothstep(0.0, 0.16 + 0.08 * n, min(dx, dy));
	float corner = 1.0 - smoothstep(0.0, 0.3, length(vec2(dx, dy)));
	float spots = smoothstep(0.64, 0.7, n + edge * 0.4 + corner * 0.22 - (1.0 - wear) * 0.35);
	vec2 pc = uv * half_size * 900.0;
	vec2 pf = fract(pc) - 0.5;
	float pin = step(0.996 - wear * 0.004, rf_hash(floor(pc))) * (1.0 - smoothstep(0.25, 0.45, length(pf)));
	float haze = n * 0.22 + edge * 0.15;
	return clamp(spots * wear + pin * 0.6 + haze * wear, 0.0, 1.0);
}
