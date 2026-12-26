shader_type spatial;
// Moraklockans urtavla, målad: vit emalj som gulnat och krackelerat, minutring med streck, romerska siffror
// (IIII, som på gamla ur) stående mot mitten, fyra små målade rosor och två dragnyckelhål. Quad -1..1 (UV),
// utanför cirkeln kastas.
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"

instance uniform float seed = 0.0;
instance uniform float age = 0.6;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

// tecknen i en ruta med höjden 1 (y 0..1), x kring 0. 1 = I, 2 = V, 3 = X
float glyph(int g, vec2 p) {
	float d = 9.0;
	if (g == 1) {
		d = seg(p, vec2(0.0, 0.0), vec2(0.0, 1.0));
		d = min(d, seg(p, vec2(-0.13, 0.0), vec2(0.13, 0.0)));
		d = min(d, seg(p, vec2(-0.13, 1.0), vec2(0.13, 1.0)));
	} else if (g == 2) {
		d = seg(p, vec2(-0.32, 1.0), vec2(0.0, 0.0));
		d = min(d, seg(p, vec2(0.32, 1.0), vec2(0.0, 0.0)));
		d = min(d, seg(p, vec2(-0.44, 1.0), vec2(-0.2, 1.0)));
		d = min(d, seg(p, vec2(0.2, 1.0), vec2(0.44, 1.0)));
	} else if (g == 3) {
		d = seg(p, vec2(-0.3, 0.0), vec2(0.3, 1.0));
		d = min(d, seg(p, vec2(-0.3, 1.0), vec2(0.3, 0.0)));
		d = min(d, seg(p, vec2(-0.42, 0.0), vec2(-0.16, 0.0)));
		d = min(d, seg(p, vec2(0.16, 0.0), vec2(0.42, 0.0)));
		d = min(d, seg(p, vec2(-0.42, 1.0), vec2(-0.16, 1.0)));
		d = min(d, seg(p, vec2(0.16, 1.0), vec2(0.42, 1.0)));
	}
	return d;
}

float gw(int g) {
	return g == 1 ? 0.34 : 0.78;
}

// siffran för timme k (0 = XII) i fyra tecken, 0 = tomt
int code(int k, int i) {
	int c[48] = int[48](3, 1, 1, 0,  1, 0, 0, 0,  1, 1, 0, 0,  1, 1, 1, 0,  1, 1, 1, 1,  2, 0, 0, 0,
		2, 1, 0, 0,  2, 1, 1, 0,  2, 1, 1, 1,  1, 3, 0, 0,  3, 0, 0, 0,  3, 1, 0, 0);
	return c[k * 4 + i];
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float aa = fwidth(r) * 1.2;
	// emaljen: varmvit, gulnar mot kanten och i fläckar, fint krackelerad
	vec3 c = vec3(0.93, 0.91, 0.85);
	float n = fbm4(p * 3.0 + seed);
	c = mix(c, vec3(0.86, 0.8, 0.64), age * (0.35 * smoothstep(0.55, 1.0, r) + 0.3 * smoothstep(0.5, 0.8, n)));
	float cr = crack_edge(p * 7.0 + seed * 3.0 + vec2(fbm2(p * 9.0) * 0.4));
	c *= 1.0 - age * 0.22 * (1.0 - smoothstep(0.0, 0.05, cr));
	float ink = 0.0;
	vec3 inkc = vec3(0.06, 0.055, 0.05);
	// minutringen: två cirklar och streck, prickar vid var femte minut
	ink = max(ink, 1.0 - smoothstep(0.006, 0.006 + aa, abs(r - 0.955)));
	ink = max(ink, 1.0 - smoothstep(0.005, 0.005 + aa, abs(r - 0.86)));
	float ang = atan(p.x, p.y);
	if (ang < 0.0) {
		ang += 6.2831853;
	}
	float m = ang / 6.2831853 * 60.0;
	float mf = abs(fract(m + 0.5) - 0.5) * 6.2831853 / 60.0 * r;
	if (r > 0.86 && r < 0.955) {
		ink = max(ink, 1.0 - smoothstep(0.004, 0.004 + aa, mf));
	}
	float m5 = ang / 6.2831853 * 12.0;
	vec2 dir5 = vec2(sin(round(m5) / 12.0 * 6.2831853), cos(round(m5) / 12.0 * 6.2831853));
	ink = max(ink, 1.0 - smoothstep(0.022, 0.022 + aa, length(p - dir5 * 0.907)));
	// de romerska siffrorna, foten mot mitten
	int k = int(round(m5)) % 12;
	vec2 dir = vec2(sin(float(k) / 12.0 * 6.2831853), cos(float(k) / 12.0 * 6.2831853));
	vec2 perp = vec2(dir.y, -dir.x);
	float r0 = 0.6;
	float hgt = 0.2;
	vec2 lp = vec2(dot(p, perp), dot(p, dir) - r0) / hgt;
	float wsum = 0.0;
	for (int i = 0; i < 4; i++) {
		int g = code(k, i);
		if (g > 0) {
			wsum += gw(g) + 0.06;
		}
	}
	float x = -wsum * 0.5;
	float dg = 9.0;
	for (int i = 0; i < 4; i++) {
		int g = code(k, i);
		if (g > 0) {
			float w = gw(g);
			dg = min(dg, glyph(g, lp - vec2(x + w * 0.5 + 0.03, 0.0)));
			x += w + 0.06;
		}
	}
	float fw = fwidth(lp.y) * 0.9;
	ink = max(ink, 1.0 - smoothstep(0.075, 0.075 + fw, dg));
	// fyra små målade rosor mellan siffrorna och mitten, med blad
	vec3 paint = c;
	for (int i = 0; i < 4; i++) {
		float a = (float(i) + 0.5) * 1.5707963;
		vec2 fc = vec2(sin(a), cos(a)) * 0.36;
		vec2 q = p - fc;
		float qa = atan(q.y, q.x);
		float qr = length(q);
		float petal = 0.052 * (0.75 + 0.25 * cos(qa * 5.0 + float(i)));
		float fl = 1.0 - smoothstep(petal, petal + aa, qr);
		float leaf = 0.0;
		for (int j = 0; j < 2; j++) {
			float la = a + (j == 0 ? 1.3 : -1.3);
			vec2 lv = vec2(sin(la), cos(la));
			vec2 lq = q - lv * 0.07;
			vec2 le = vec2(dot(lq, lv), dot(lq, vec2(lv.y, -lv.x))) / vec2(0.042, 0.018);
			leaf = max(leaf, 1.0 - smoothstep(1.0, 1.0 + aa * 30.0, length(le)));
		}
		paint = mix(paint, vec3(0.28, 0.36, 0.2), leaf * 0.85);
		paint = mix(paint, mix(vec3(0.62, 0.16, 0.14), vec3(0.82, 0.45, 0.38), smoothstep(0.05, 0.0, qr) * 0.6), fl * 0.9);
		paint = mix(paint, vec3(0.85, 0.7, 0.3), (1.0 - smoothstep(0.012, 0.012 + aa, qr)));
	}
	c = mix(c, paint, 1.0 - age * 0.3);
	// en tunn ring kring mitten
	ink = max(ink, (1.0 - smoothstep(0.004, 0.004 + aa, abs(r - 0.2))) * 0.8);
	// dragnyckelhålen med mässingsring
	for (int i = 0; i < 2; i++) {
		vec2 hc = vec2(i == 0 ? -0.3 : 0.3, -0.3);
		float hr = length(p - hc);
		c = mix(c, vec3(0.62, 0.48, 0.24), 1.0 - smoothstep(0.065, 0.065 + aa, hr));
		c = mix(c, vec3(0.02), 1.0 - smoothstep(0.045, 0.045 + aa, hr));
	}
	c = mix(c, inkc, ink * (0.92 - age * 0.15 * n));
	// smuts och fingeravtryck nedtill där man drar upp uret
	c *= 1.0 - age * 0.18 * smoothstep(0.2, 0.9, -p.y) * smoothstep(0.4, 0.7, fbm2(p * 6.0 + 4.0));
	float rough = 0.35 + 0.3 * age;
	c = pow(c, vec3(2.2)); // färgerna ovan är sRGB
	c = mood_surface(c, wpos, rough);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.6;
}
