shader_type spatial;
// Matta: UV = (0..1, 0..1) över mattan, CUSTOM via COLOR: rgb = grundfärg, a = mönster/4 (0 orient, 1 trasmatta, 2 rund, 3 rölakan, 4 blommig persisk).
// size = mattans storlek i meter (för rand- och knutskala).
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"
uniform vec2 size = vec2(2.0, 1.4);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 orient(vec2 uv, vec3 base) {
	vec2 m = uv * size;
	vec2 d = min(m, size - m); // avstånd till kanterna (m)
	float e = min(d.x, d.y);
	vec3 navy = vec3(0.018, 0.022, 0.06);
	vec3 cream = vec3(0.42, 0.34, 0.22);
	vec3 gold = vec3(0.3, 0.18, 0.06);
	vec3 c = base;
	// fält: små romber och blommor i ett rutnät
	vec2 g = fract(m * 6.0) - 0.5;
	float rh = smoothstep(0.24, 0.2, abs(g.x) + abs(g.y)) - smoothstep(0.14, 0.1, abs(g.x) + abs(g.y));
	c = mix(c, navy, rh * 0.45);
	c = mix(c, gold, smoothstep(0.07, 0.04, abs(g.x) + abs(g.y)) * 0.5);
	// små blomrankor i fältet (ojämnt, handknutet)
	c = mix(c, c * 0.7, smoothstep(0.6, 0.75, gnoise(m * 9.0)) * 0.4);
	// medaljong i mitten
	vec2 cc = (uv - 0.5) * size / min(size.x, size.y);
	float md = (abs(cc.x) * 0.9 + abs(cc.y) * 1.3) * 1.5;
	c = mix(c, navy, smoothstep(0.36, 0.34, md));
	c = mix(c, cream, smoothstep(0.26, 0.24, md) - smoothstep(0.2, 0.18, md));
	c = mix(c, base * 1.1, smoothstep(0.18, 0.16, md));
	c = mix(c, gold, smoothstep(0.06, 0.04, md));
	// bårder: mörkblå bård med ett slingrande band, smala ränder
	float border = step(e, 0.2);
	c = mix(c, navy, border);
	float vine = smoothstep(0.03, 0.0, abs(e - 0.12 - 0.04 * sin((m.x + m.y) * 18.0)));
	c = mix(c, base, border * vine);
	c = mix(c, cream, smoothstep(0.01, 0.0, abs(e - 0.21)) * 0.8);
	vec2 bm = fract(vec2(m.x + m.y, m.x - m.y) * 8.0) - 0.5;
	c = mix(c, gold, border * smoothstep(0.12, 0.08, length(bm)) * step(0.05, e) * 0.6);
	c = mix(c, cream, smoothstep(0.01, 0.0, abs(e - 0.03)));
	return c;
}

vec3 rag(vec2 uv, vec3 base) {
	vec2 m = uv * size;
	// ränder tvärs mattan: slumpade bredder och färger ur trasor, varpen syns som fina längsgående trådar
	float y = m.x * 5.0;
	float band = floor(y + 0.6 * sin(floor(y) * 3.1));
	float h = hash12(vec2(band, 3.0));
	vec3 c = mix(vec3(0.78, 0.74, 0.66), base, step(0.45, h));
	c = mix(c, vec3(0.35, 0.42, 0.55), step(0.82, h));
	c = mix(c, vec3(0.55, 0.28, 0.24), step(0.93, h));
	c *= 0.85 + 0.25 * gnoise(vec2(m.x * 60.0, m.y * 9.0));
	float warp = smoothstep(0.85, 1.0, fract(m.y * 40.0));
	c = mix(c, vec3(0.86, 0.84, 0.78), warp * 0.3);
	return c;
}

vec3 round_rug(vec2 uv, vec3 base) {
	vec2 cc = uv - 0.5;
	float r = length(cc) * 2.0;
	if (r > 1.0) {
		discard;
	}
	float ring = fract(r * 9.0);
	vec3 c = mix(base, base * 0.75, step(0.5, ring));
	c *= 0.9 + 0.2 * gnoise(vec2(atan(cc.y, cc.x) * 30.0, r * 50.0));
	return c;
}

// rölakan: flatvävd matta med geometriska romber i rader (grått, blått, vitt, mörkt), bård med trappmönster
vec3 rolakan(vec2 uv, vec3 base) {
	vec2 m = uv * size;
	vec3 light = mix(base, vec3(0.86, 0.85, 0.8), 0.55);
	vec3 dark = base * 0.45;
	vec3 blue = mix(base, vec3(0.22, 0.34, 0.6), 0.6);
	vec2 e = min(m, size - m);
	float edge = min(e.x, e.y);
	vec3 c = base;
	if (edge < 0.16) {
		// bården: trappsteg (taggar) mellan mörkt och ljust
		float t = edge < 0.05 ? 1.0 : step(fract((m.x + m.y) / 0.08), 0.5) * step(0.07, edge) * step(edge, 0.12);
		c = mix(light, dark, t);
	} else {
		// fältet: romber i ett rutnät, varannan rad förskjuten, med en mindre romb och ett kors i mitten
		vec2 cell = vec2(0.42, 0.36);
		vec2 g = (m - 0.16) / cell;
		g.x += step(1.0, mod(floor(g.y), 2.0)) * 0.5;
		vec2 f = abs(fract(g) - 0.5) * 2.0;
		float d = f.x + f.y;
		float ring = step(0.62, d) * step(d, 0.8);
		float inner = step(d, 0.34);
		float stepped = step(0.5, fract((f.x - f.y) * 4.0)) * step(0.34, d) * step(d, 0.62);
		c = mix(c, dark, ring);
		c = mix(c, light, stepped * 0.8);
		c = mix(c, blue, inner);
		c = mix(c, light, step(abs(f.x), 0.06) * inner + step(abs(f.y), 0.06) * inner);
	}
	// flatväv: tvärgående inslag syns som fina ränder
	c *= 0.94 + 0.06 * step(0.5, fract(m.y * 90.0));
	return c;
}

// blommig persisk matta (Kashan/Tabriz-typ): fält tätt fyllt med blommor och rankor kring en stor medaljong,
// bred bård med blomrad mellan smala vaktband. base = fältets färg; blått, vitt och mörkt kommer till.
float bloom(vec2 p, float r) {
	// en blomma: fem kronblad runt en mitt
	float a = atan(p.y, p.x);
	float rr = length(p) / r;
	float petal = 0.55 + 0.45 * cos(a * 5.0);
	return smoothstep(petal + 0.08, petal - 0.04, rr);
}

vec3 floral(vec2 uv, vec3 base) {
	vec2 m = uv * size;
	vec2 e2 = min(m, size - m);
	float edge = min(e2.x, e2.y);
	vec3 cream = vec3(0.5, 0.46, 0.38);
	vec3 navy = vec3(0.025, 0.035, 0.11);
	vec3 blue = vec3(0.07, 0.14, 0.34);
	vec3 rose = mix(base, vec3(0.62, 0.2, 0.16), 0.55);
	vec3 green = vec3(0.1, 0.15, 0.1);
	vec3 c = base;
	float bw = clamp(min(size.x, size.y) * 0.12, 0.12, 0.3);
	if (edge < bw) {
		// bården: mörkblå med en tät rad små blommor och en rankslinga, vaktband innan fältet
		c = navy;
		float along = (e2.x < e2.y ? m.y : m.x);
		float cl = bw * 0.6;
		vec2 bp = vec2(fract(along / cl) - 0.5, (edge - bw * 0.5) / cl);
		float vine = smoothstep(0.06, 0.0, abs(bp.y - 0.22 * sin(along / cl * 3.1416)));
		c = mix(c, rose * 0.8, vine * 0.7);
		c = mix(c, cream, bloom(bp, 0.24));
		c = mix(c, rose, bloom(bp, 0.1));
		c = mix(c, cream, smoothstep(0.008, 0.0, abs(edge - bw + 0.015)));
		c = mix(c, rose * 0.7, step(bw - 0.01, edge));
		c = mix(c, cream, smoothstep(0.008, 0.0, abs(edge - 0.02)));
	} else {
		// fältet: täta små blommor i vitt, blått och rött på två förskjutna rutnät, rankor och blad emellan
		vec3 fc = c;
		float fl = 0.0;
		for (int k = 0; k < 2; k++) {
			vec2 g = m * (9.0 + float(k) * 4.0) + float(k) * vec2(0.37, 0.61);
			vec2 id = floor(g);
			vec2 f = fract(g) - 0.5;
			float h = hash12(id + 7.0 + float(k) * 13.0);
			if (h < 0.75 - float(k) * 0.2) {
				vec2 off = (vec2(hash12(id + 1.3), hash12(id + 5.1)) - 0.5) * 0.35;
				float b = bloom(f - off, 0.2 + 0.12 * hash12(id + 2.7));
				vec3 col = h < 0.3 ? cream : (h < 0.52 ? blue * 1.6 : rose * 1.3);
				fc = mix(fc, col, b);
				fc = mix(fc, navy * 2.5, bloom(f - off, 0.06) * b);
				fl = max(fl, b);
			}
		}
		// rankor: tunna mörka slingor genom fältet, bladpar längs dem
		float vine = smoothstep(0.025, 0.0, abs(sin(m.x * 7.0 + sin(m.y * 5.0) * 1.8) * 0.12 + sin(m.y * 6.0) * 0.03));
		c = mix(c, navy, vine * 0.55);
		float leaf = smoothstep(0.035, 0.0, abs(sin(m.y * 7.0 + sin(m.x * 6.0) * 1.5) * 0.12)) * step(0.5, fract(m.x * 6.0));
		c = mix(c, green * 1.5, leaf * 0.5);
		c = mix(c, fc, fl);
		// medaljongen: mörkblå oval med blomfyllning, vit ram med taggar och ett rött hjärta
		vec2 cc = (uv - 0.5) * size;
		vec2 mn = cc / vec2(size.x * 0.22, size.y * 0.24);
		float md = length(mn);
		float ang = atan(mn.y, mn.x);
		float rim = 1.0 + 0.06 * cos(ang * 16.0);
		float inside = smoothstep(rim, rim - 0.03, md);
		vec3 mc = mix(navy * 1.6, fc, fl * 0.9);
		c = mix(c, mc, inside);
		c = mix(c, cream, smoothstep(0.05, 0.0, abs(md - rim)));
		float heart = smoothstep(0.42, 0.39, md + 0.05 * cos(ang * 8.0));
		c = mix(c, mix(rose, fc, fl * 0.7), heart);
		c = mix(c, cream, smoothstep(0.03, 0.0, abs(md + 0.05 * cos(ang * 8.0) - 0.42)));
		// hörnfält: kvartsmedaljong i varje hörn, mörkblå med blommor
		vec2 q = (abs(uv - 0.5) * 2.0 - 1.0) * size * 0.5;
		float qd = length(q / vec2(size.x * 0.16, size.y * 0.18));
		c = mix(c, mix(navy * 1.6, fc, fl * 0.9), smoothstep(1.0, 0.97, qd));
		c = mix(c, cream, smoothstep(0.06, 0.0, abs(qd - 1.0)));
	}
	return c;
}

void fragment() {
	int pat = int(COLOR.a * 4.0 + 0.5);
	vec3 base = COLOR.rgb;
	vec3 c = pat == 0 ? orient(UV, base) : (pat == 1 ? rag(UV, base) : (pat == 2 ? round_rug(UV, base) : (pat == 3 ? rolakan(UV, base) : floral(UV, base))));
	// slitage: ljusare, tunnare mitt i gångstråket, damm
	c *= 0.92 + 0.1 * gnoise(UV * size * 25.0);
	c = mix(c, c * 1.15 + 0.03, smoothstep(0.55, 0.85, fbm2(UV * size * 1.2)) * 0.25);
	float rough = 1.0;
	c = mood_surface(c, wpos, rough);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.08; // ull: nästan ingen glans (annars speglar flack vinkel himlen blå)
	NORMAL_MAP = vec3(0.5 + 0.08 * (gnoise(UV * size * 120.0) - 0.5), 0.5, 1.0);
}
