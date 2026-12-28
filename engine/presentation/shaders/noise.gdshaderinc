// Gemensamt brus för motorns och bibliotekets shaders.
float hash12(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
vec2 grad2(vec2 p) { float a = hash12(p) * 6.2831853; return vec2(cos(a), sin(a)); }
float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad2(i), f);
	float b = dot(grad2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(grad2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(grad2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return 0.5 + 0.7 * mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
float fbm4(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) { s += a * gnoise(p); p = rot * p * 2.03 + 17.0; a *= 0.5; }
	return s / 0.9375;
}
float fbm2(vec2 p) { return (gnoise(p) * 0.66 + gnoise(p * 2.1 + 9.0) * 0.34); }
// Sprickor (cellkanter): avståndet till närmaste kant mellan slumpade celler, i cellenheter. Kanterna är raka
// bitar som möts i vinklar, som när puts, lera eller lack spricker; förvräng p först för att de ska knycka.
float crack_edge(vec2 p) {
	// en genomgång (3x3 celler): skillnaden mellan närmaste och näst närmaste cellpunkt, halverad, är nära
	// avståndet till kanten mellan dem (billigt nog för väggar som fyller bilden)
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + vec2(hash12(i + g), hash12(i + g + 17.3)) - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return (sqrt(d2) - sqrt(d1)) * 0.5;
}
// Värdebrus i 3D (0..1): mönster på böjda ytor utan söm, t.ex. barken runt en stam (p i föremålets koordinater).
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
