shader_type spatial;
// Mark: vertexfärg (alfa = "vild mark", UV.x = snö, UV.y = väg/stig) + procedurell
// mossa, förna, småstruktur, snö med glitter och väta (mörkare, blankare, pölar).
uniform vec3 moss_color : source_color = vec3(0.24, 0.40, 0.10);
uniform vec3 litter_color : source_color = vec3(0.45, 0.32, 0.20);
uniform vec3 snow_color : source_color = vec3(0.92, 0.94, 0.98);
uniform float moss_amount = 0.75;
uniform float bump_strength = 0.4;
uniform float wet = 0.0;
varying vec3 wpos;
varying vec2 masks;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
vec2 grad(vec2 p) { float a = hash(p) * 6.2831853; return vec2(cos(a), sin(a)); }
// gradientbrus (Perlin-typ): inga raka kanter som värdebrus på grovt rutnät
float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad(i), f);
	float b = dot(grad(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(grad(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(grad(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return 0.5 + 0.7 * mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
float vnoise(vec2 p) { return gnoise(p); }
float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) { s += a * gnoise(p); p = rot * p * 2.03 + 17.0; a *= 0.5; }
	return s / 0.9375;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	masks = UV;
}

void fragment() {
	float near = clamp(1.0 - length(VERTEX) / 45.0, 0.0, 1.0);
	float wild = COLOR.a;
	float snow = masks.x;
	vec2 wp = wpos.xz + vec2(300.0);
	vec2 warp = vec2(fbm(wp * 0.11 + 3.0), fbm(wp * 0.11 - 7.0)) - 0.5;
	float m = fbm(wp * 0.3 + warp * 2.5);
	float d = fbm(wp * 2.2);
	float sp = vnoise(wp * 14.0);
	vec3 c = COLOR.rgb;
	float moss = smoothstep(0.5, 0.66, m) * wild * moss_amount * (1.0 - snow);
	c = mix(c, litter_color * (0.7 + 0.5 * d), 0.4 * wild * (1.0 - moss) * moss_amount * (1.0 - snow));
	c = mix(c, moss_color * (0.85 + 0.6 * d), moss);
	c *= mix(0.78 + 0.44 * d, 0.94 + 0.1 * d, snow);
	c = mix(c, litter_color, step(0.8, sp) * 0.45 * wild * near * (1.0 - moss) * (1.0 - snow));
	// väta: mörkare mark, pölar i svackor på stigar och vägar
	float puddle = smoothstep(0.62, 0.7, fbm(wp * 0.45 + 5.0)) * wet * masks.y * (1.0 - snow);
	c *= 1.0 - 0.28 * wet * (1.0 - snow);
	c = mix(c, c * 0.55, puddle);
	ALBEDO = c;
	float rough = mix(0.95, 0.62, wet * (1.0 - snow));
	rough = mix(rough, 0.08, puddle);
	rough = mix(rough, 0.75, snow);
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.5, max(snow, puddle));
	// glitter i snön
	float gl = step(0.985, hash(floor(wp * 40.0))) * snow * near;
	EMISSION = vec3(gl) * 0.6;
	float h = (d * 0.6 + moss * 0.5 + sp * 0.15 * near) * bump_strength * 0.05 * (1.0 - 0.7 * snow) * (1.0 - puddle);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
}
