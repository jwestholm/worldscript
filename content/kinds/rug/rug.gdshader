shader_type spatial;
// Matta: UV = (0..1, 0..1) över mattan, CUSTOM via COLOR: rgb = grundfärg, a = mönster/4 (0 orient, 1 trasmatta, 2 rund, 3 rölakan).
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

void fragment() {
	int pat = int(COLOR.a * 4.0 + 0.5);
	vec3 base = COLOR.rgb;
	vec3 c = pat == 0 ? orient(UV, base) : (pat == 1 ? rag(UV, base) : (pat == 2 ? round_rug(UV, base) : rolakan(UV, base)));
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
