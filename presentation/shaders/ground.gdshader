shader_type spatial;
// Skogsmark: vertexfärg (alfa = "inte stig") + procedurell mossa, förna och småstruktur.
uniform vec3 moss_color : source_color = vec3(0.24, 0.40, 0.10);
uniform vec3 litter_color : source_color = vec3(0.45, 0.32, 0.20);
uniform float moss_amount = 0.75;
uniform float bump_strength = 0.4;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) { s += a * vnoise(p); p = p * 2.03 + 17.0; a *= 0.5; }
	return s;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float near = clamp(1.0 - length(VERTEX) / 45.0, 0.0, 1.0);
	float wild = COLOR.a;
	float m = fbm(wpos.xz * 0.3);
	float d = fbm(wpos.xz * 2.2);
	float sp = vnoise(wpos.xz * 14.0);
	vec3 c = COLOR.rgb;
	float moss = smoothstep(0.53, 0.62, m) * wild * moss_amount;
	// förna (barr, löv) mellan mosskuddarna
	c = mix(c, litter_color * (0.7 + 0.5 * d), 0.4 * wild * (1.0 - moss) * moss_amount);
	c = mix(c, moss_color * (0.85 + 0.6 * d), moss);
	c *= 0.78 + 0.44 * d;
	c = mix(c, litter_color, step(0.8, sp) * 0.45 * wild * near * (1.0 - moss));
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	// bump från samma brus (Mikkelsen-stil, med derivator)
	float h = (d * 0.6 + moss * 0.5 + sp * 0.15 * near) * bump_strength * 0.05;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
}
