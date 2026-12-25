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

// sprickor i asfalt (cellkanter, en genomgång): ungefärligt avstånd till närmaste kant
float g_crack(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + vec2(hash(i + g), hash(i + g + 17.3)) - f;
			float dd = dot(r, r);
			if (dd < d1) { d2 = d1; d1 = dd; } else if (dd < d2) { d2 = dd; }
		}
	}
	return (sqrt(d2) - sqrt(d1)) * 0.5;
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
	// väg (asfalt, hårdgjord yta): gruset i beläggningen syns nära, sprickor i nät, en del lagade med svart
	// tjära (blankare), mossa och gräs som tar sig in i sprickorna mot kanterna
	float way = masks.y * (1.0 - wild) * (1.0 - snow);
	float tar = 0.0;
	// beläggningen är inte enfärgad ens på håll: torrare, ljusare fläckar och lagade rutor i en annan ton
	float dry = smoothstep(0.4, 0.7, fbm(wp * 0.07 + 13.0));
	c *= mix(1.0, 0.85 + 0.45 * dry + 0.12 * (fbm(wp * 0.6 + 2.0) - 0.5), way);
	if (way > 0.05 && near > 0.0) {
		float grain = hash(floor(wp * 110.0));
		c *= mix(1.0, 0.86 + 0.28 * grain, near * way);
		vec2 cw = wp * 0.45 + warp * 1.2;
		float ce = g_crack(cw);
		float open_c = smoothstep(0.45, 0.62, fbm(wp * 0.25 + 31.0));
		float crack = (1.0 - smoothstep(0.0, 0.012 + 0.01 * open_c, ce)) * open_c * way;
		float sealed = smoothstep(0.5, 0.6, fbm(wp * 0.12 + 37.0));
		tar = (1.0 - smoothstep(0.0, 0.045, ce)) * sealed * way * smoothstep(0.3, 0.5, open_c + 0.2);
		c = mix(c, vec3(0.035, 0.035, 0.04), max(crack * 0.85, tar * 0.8));
		c = mix(c, moss_color * 0.6, crack * (1.0 - tar) * smoothstep(0.3, 0.9, 1.0 - masks.y + wild) * 0.6);
	}
	// övergiven beläggning: mossa i fuktiga stråk, och förna (löv, barr) som blåst ihop i drivor, i kanterna
	// och mot hinder; nära syns enskilda löv. Löv och mossa ligger matt ovanpå vätan.
	float cover = 0.0;
	if (way > 0.05) {
		float mz = smoothstep(0.56, 0.74, fbm(wp * 0.18 + 60.0)) * 0.55;
		c = mix(c, moss_color * (0.45 + 0.35 * d), mz * way * moss_amount);
		float drift_l = smoothstep(0.5, 0.72, fbm(wp * 0.35 + 50.0) + 0.25 * (1.0 - masks.y));
		float leaf = drift_l * (0.55 + 0.45 * step(0.45, vnoise(wp * 9.0)));
		vec3 lc = litter_color * (0.55 + 0.6 * hash(floor(wp * 11.0))) * mix(vec3(1.0), vec3(1.15, 0.8, 0.55), step(0.7, hash(floor(wp * 11.0) + 3.0)));
		c = mix(c, lc, leaf * way * 0.85);
		cover = max(mz * moss_amount, leaf * 0.85) * way;
	}
	// väta: mörkare mark, pölar i svackor på stigar och vägar, en mörk fuktig rand runt pölen
	float pf = fbm(wp * 0.45 + 5.0) + (fbm(wp * 3.0) - 0.5) * 0.06;
	float puddle = smoothstep(0.62, 0.66, pf) * wet * masks.y * (1.0 - snow);
	float rim = smoothstep(0.55, 0.62, pf) * wet * masks.y * (1.0 - snow) * (1.0 - puddle);
	c *= 1.0 - 0.2 * wet * (1.0 - snow);
	c *= 1.0 - 0.3 * rim;
	c = mix(c, c * 0.55, puddle);
	ALBEDO = c;
	float rough = mix(0.95, 0.62, wet * (1.0 - snow));
	rough = mix(rough, 0.45, max(rim * 0.8, tar * 0.7));
	rough = mix(rough, mix(0.45, 0.62, dry) , way * wet * (1.0 - puddle) * 0.6); // våt asfalt: en matt glans, torrare fläckar mattare
	rough = mix(rough, 0.9, cover * (1.0 - puddle));
	rough = mix(rough, 0.14, puddle);
	rough = mix(rough, 0.75, snow);
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.5, max(snow, puddle * 0.6)); // pölarna speglar, men inte som vita hål i marken
	// glitter i snön
	float gl = step(0.996, hash(floor(wp * 60.0))) * snow * near;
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
