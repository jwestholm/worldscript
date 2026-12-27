shader_type spatial;
// Väggföremålens målade och broderade ytor (UV 0..1 över ytan, aspect = bredd/höjd):
// mode 0 ikon: Guds moder med barnet (Hodegetria) på guldgrund, bara former, mörknad fernissa och krackelyr;
// mode 1 bonad: oblekt linne med korsstygnsbård (röd och blå) och hjärtan i hörnen;
// mode 2 sjal: svart ylle med broderade rosor och blad, tätast längs kanterna;
// mode 3 korstavla: mörkgrön målad bottenplatta, sliten;
// mode 4 blomsterbonad: spegelsymmetriskt blomsterbroderi (rosor, rankor, blad, bård) i en trådfärg på linne.
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"

instance uniform float mode = 0.0;
instance uniform float aspect = 0.75;
instance uniform float seed = 0.0;
instance uniform float age = 0.6;
instance uniform vec3 thread = vec3(0.05, 0.045, 0.045);
instance uniform vec3 ground = vec3(0.88, 0.86, 0.8);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float sat(float x) { return clamp(x, 0.0, 1.0); }

float ell(vec2 p, vec2 c, vec2 r) {
	return length((p - c) / r);
}

vec3 icon(vec2 uv, out float rough, out float metal) {
	// koordinater: x -0.5..0.5 * aspect, y 0 (ned) .. 1 (upp)
	vec2 p = vec2((uv.x - 0.5) * aspect, 1.0 - uv.y);
	float aa = fwidth(p.y) * 1.5;
	vec3 gold = vec3(0.72, 0.55, 0.26) * (0.85 + 0.25 * fbm2(p * 30.0 + seed));
	vec3 c = gold;
	metal = 0.8;
	rough = 0.35;
	// guldgrundens ramlist (levkas), rödbrun kant
	float edge = min(min(uv.x, 1.0 - uv.x) * aspect, min(uv.y, 1.0 - uv.y));
	// gloriorna: inristade cirklar
	vec2 hc = vec2(0.03, 0.74);
	float hr = ell(p, hc, vec2(0.15));
	c *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.02, abs(hr - 1.0)));
	vec2 chc = vec2(-0.12, 0.5);
	float chr = ell(p, chc, vec2(0.08));
	c *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.03, abs(chr - 1.0)));
	// moderns mantel (maforion): mörkt rödbrun, täcker huvud och axlar och faller ner till nederkanten
	float head = ell(p, vec2(0.03, 0.72), vec2(0.105, 0.125));
	float body = ell(p, vec2(0.02, 0.12), vec2(0.29, 0.5));
	float shoulders = ell(p, vec2(0.03, 0.5), vec2(0.21, 0.17));
	float mantle = max(1.0 - smoothstep(1.0 - aa * 8.0, 1.0, head), max((1.0 - smoothstep(1.0 - aa * 4.0, 1.0, body)) * step(p.y, 0.62), 1.0 - smoothstep(1.0 - aa * 6.0, 1.0, shoulders)));
	vec3 maroon = vec3(0.32, 0.09, 0.07) * (0.8 + 0.3 * fbm2(p * 18.0));
	// veck: guldlinjer (assist) och mörkare stråk
	float fold = sin(p.x * 60.0 + sin(p.y * 9.0) * 3.0);
	maroon *= 0.85 + 0.15 * fold;
	c = mix(c, maroon, mantle);
	metal = mix(metal, 0.0, mantle);
	rough = mix(rough, 0.55, mantle);
	// den blå underklädnaden vid halsen och mössan under manteln
	float cap = ell(p, vec2(0.035, 0.705), vec2(0.075, 0.095));
	c = mix(c, vec3(0.12, 0.18, 0.24), (1.0 - smoothstep(0.95, 1.0, cap)) * 0.9);
	// ansiktet: mörk ockra (sankir), bara form, ljusare mot kinden
	float face = ell(p, vec2(0.04, 0.69), vec2(0.055, 0.075));
	vec3 skin = mix(vec3(0.3, 0.2, 0.12), vec3(0.55, 0.4, 0.26), sat(0.5 - (p.x - 0.04) * 6.0 + (p.y - 0.69) * 2.0) * 0.6);
	c = mix(c, skin, 1.0 - smoothstep(0.92, 1.0, face));
	// tre stjärnor på manteln (panna och axlar)
	for (int i = 0; i < 3; i++) {
		vec2 sc = i == 0 ? vec2(0.03, 0.83) : (i == 1 ? vec2(-0.16, 0.56) : vec2(0.22, 0.56));
		vec2 d = abs(p - sc);
		float star = 1.0 - smoothstep(0.0, aa * 2.0, min(d.x * 4.0 + d.y, d.y * 4.0 + d.x) - 0.022);
		c = mix(c, gold * 1.1, star);
		metal = mix(metal, 0.8, star);
	}
	// barnet på hennes vänstra arm: ockragul klädnad med guldlinjer, litet huvud
	float child = ell(p, vec2(-0.12, 0.34), vec2(0.1, 0.16));
	float cface = ell(p, vec2(-0.12, 0.5), vec2(0.04, 0.05));
	vec3 ochre = vec3(0.6, 0.38, 0.14) * (0.85 + 0.15 * sin((p.x + p.y) * 140.0));
	c = mix(c, ochre, 1.0 - smoothstep(0.94, 1.0, child));
	c = mix(c, skin, 1.0 - smoothstep(0.9, 1.0, cface));
	// händerna: moderns hand som pekar på barnet
	float hand = ell(p, vec2(0.06, 0.38), vec2(0.04, 0.03));
	c = mix(c, skin * 1.05, 1.0 - smoothstep(0.85, 1.0, hand));
	// röd kantlinje (ramens ränder) innanför guldkanten
	c = mix(c, vec3(0.45, 0.1, 0.07), (1.0 - smoothstep(0.0, aa, abs(edge - 0.03) - 0.004)));
	// åldrad: mörk fernissa, sot från ljuset, krackelyr
	float cr = crack_edge(p * 24.0 + seed);
	c *= 1.0 - age * 0.35 * (1.0 - smoothstep(0.0, 0.05, cr));
	c = mix(c, c * vec3(0.55, 0.42, 0.28), age * (0.5 + 0.3 * fbm2(p * 4.0 + seed)));
	c *= 1.0 - age * 0.3 * smoothstep(0.3, 1.0, p.y) * smoothstep(0.3, 0.0, abs(p.x));
	return c;
}

vec3 sampler(vec2 uv, out float rough) {
	vec2 p = uv * vec2(aspect, 1.0);
	// linnet: tuskaft, oblekt, gulnat
	vec2 wv = p * 380.0;
	float weave = 0.5 + 0.25 * sin(wv.x * 3.14159) * sin(wv.y * 3.14159);
	vec3 c = vec3(0.84, 0.79, 0.66) * (0.92 + 0.1 * weave) * (0.95 + 0.08 * fbm2(p * 9.0 + seed));
	// korsstygn i ett rutnät på 4 mm: bården är ett mönster av rutor
	float cell = 0.0045;
	vec2 g = floor(p / cell);
	vec2 f = fract(p / cell) - 0.5;
	float xst = min(abs(f.x - f.y), abs(f.x + f.y));
	float stitch = 1.0 - smoothstep(0.12, 0.2, xst);
	vec2 W = vec2(aspect, 1.0) / cell;
	vec2 e = min(g, W - 1.0 - g);
	float ed = min(e.x, e.y);
	int on = 0;
	vec3 sc = vec3(0.6, 0.1, 0.1);
	// yttre rak linje, sedan en sicksack (bölja) och en inre linje
	if (ed > 3.0 && ed < 5.0) on = 1;
	float along = (e.x < e.y) ? g.y : g.x;
	float zig = abs(mod(along, 12.0) - 6.0);
	if (ed >= 6.0 && ed < 14.0 && abs((ed - 6.0) - zig) < 0.8) { on = 1; sc = vec3(0.16, 0.24, 0.48); }
	if (ed >= 6.0 && ed < 14.0 && abs((ed - 6.0) - (6.0 - zig)) < 0.8 && mod(along, 12.0) < 12.0) { on = 1; }
	if (ed > 15.0 && ed < 16.0) on = 1;
	// hjärtan i hörnen
	if (e.x < 30.0 && e.y < 30.0 && e.x > 17.0 && e.y > 17.0) {
		vec2 q = (vec2(e.x, e.y) - 23.5) / 5.5;
		q = vec2(q.x - q.y, q.x + q.y) * 0.7071;
		float hrt = pow(q.x * q.x + q.y * q.y - 0.5, 3.0) - q.x * q.x * q.y * q.y * q.y;
		if (hrt < 0.0) { on = 1; sc = vec3(0.65, 0.12, 0.1); }
	}
	if (on == 1) {
		c = mix(c, sc * (0.85 + 0.2 * hash12(g + seed)), stitch * 0.95);
	}
	c = mix(c, c * vec3(0.92, 0.85, 0.7), age * smoothstep(0.4, 0.8, fbm4(p * 5.0 + seed)));
	rough = 0.95;
	return c;
}

vec3 shawl(vec2 uv, out float rough) {
	vec2 p = uv * vec2(aspect, 1.0) * 0.9;
	vec3 c = vec3(0.035, 0.033, 0.036) * (0.85 + 0.3 * gnoise(p * 300.0));
	rough = 0.9;
	// broderier: rosor och blad i ett glest mönster, tätare mot den yttre kanten (uv.y = 0 vid nacken)
	vec2 cs = p / 0.15;
	vec2 id = floor(cs);
	vec2 f = fract(cs) - 0.5;
	float h = hash12(id + seed);
	float dens = 0.3 + 0.7 * max(smoothstep(0.45, 0.85, uv.y), smoothstep(0.32, 0.45, abs(uv.x - 0.5) + uv.y * 0.5 - 0.25));
	if (h < dens) {
		vec2 o = vec2(hash12(id + 2.0), hash12(id + 5.0)) * 0.3 - 0.15;
		vec2 q = f - o;
		float r = length(q);
		float a = atan(q.y, q.x);
		float rose = (0.16 + 0.06 * hash12(id + 13.0)) * (0.75 + 0.25 * cos(a * 5.0 + h * 9.0));
		float spiral = sin(r * 70.0 - a * 2.0);
		vec3 rc = h < dens * 0.5 ? vec3(0.62, 0.1, 0.14) : vec3(0.8, 0.45, 0.5);
		if (hash12(id + 9.0) < 0.2) rc = vec3(0.82, 0.78, 0.66);
		float fl = 1.0 - smoothstep(rose - 0.02, rose, r);
		c = mix(c, rc * (0.75 + 0.25 * spiral), fl);
		// blad
		for (int i = 0; i < 2; i++) {
			float la = h * 6.28 + float(i) * 2.6;
			vec2 ld = vec2(cos(la), sin(la));
			vec2 lq = q - ld * 0.24;
			vec2 le = vec2(dot(lq, ld), dot(lq, vec2(-ld.y, ld.x))) / vec2(0.12, 0.05);
			float lf = 1.0 - smoothstep(0.9, 1.0, length(le));
			c = mix(c, vec3(0.16, 0.3, 0.14) * (0.8 + 0.3 * sin(le.y * 9.0)), lf * (1.0 - fl));
		}
		rough = mix(rough, 0.6, fl);
	}
	return c;
}


// ett stygn längs en kurva: 1 på linjen (halvbredd w), 0 utanför
float stroke(float d, float w, float aa) { return 1.0 - smoothstep(w, w + aa, abs(d)); }

// blomma med n kronblad: (konturens avstånd, fyllnad)
vec2 flower(vec2 q, float r, float n, float rot, float aa) {
	float a = atan(q.y, q.x) + rot;
	float l = length(q);
	float rr = r * (0.62 + 0.38 * pow(abs(cos(a * n * 0.5)), 0.6));
	float d = l - rr;
	return vec2(stroke(d, 0.0022, aa) + stroke(l - r * 0.28, 0.002, aa), 1.0 - smoothstep(-aa, aa, d));
}

// blad: ellips längs riktningen dir, med mittnerv
float leaf(vec2 q, vec2 dir, vec2 sz, float aa) {
	vec2 e = vec2(dot(q, dir), dot(q, vec2(-dir.y, dir.x)));
	float d = length(e / sz) - 1.0;
	float ink = stroke(d * min(sz.x, sz.y), 0.002, aa);
	ink = max(ink, stroke(e.y, 0.0012, aa) * step(abs(e.x), sz.x * 0.85));
	// snedställda satinstygn i bladhalvorna
	float fill = (1.0 - smoothstep(-0.05, 0.0, d)) * step(0.5, fract((e.x * 0.6 + abs(e.y)) * 260.0));
	return max(ink, fill * 0.35);
}

vec3 embroidery(vec2 uv, out float rough) {
	vec2 p = vec2((uv.x - 0.5) * aspect, 0.5 - uv.y);
	vec2 m = vec2(abs(p.x), p.y);
	float aa = fwidth(p.x) * 1.2 + 0.0004;
	float weave = 0.5 + 0.5 * sin(uv.x * 1400.0) * sin(uv.y * 1400.0);
	vec3 c = ground * (0.93 + 0.08 * weave) * (0.95 + 0.07 * fbm2(p * 8.0 + seed));
	float ink = 0.0;
	float hw = 0.5 * aspect;
	// bården: dubbel linje och en bågad (festong) innanför
	float ed = min(hw - m.x, 0.5 - abs(p.y));
	ink = max(ink, stroke(ed - 0.03, 0.003, aa));
	ink = max(ink, stroke(ed - 0.042, 0.0015, aa));
	float along = (hw - m.x < 0.5 - abs(p.y)) ? p.y : p.x;
	ink = max(ink, stroke(ed - 0.06 - 0.012 * abs(sin(along * 32.0)), 0.0015, aa) * step(0.05, ed));
	// mittrosen och en krans av små blommor runt den
	vec2 fm = flower(p - vec2(0.0, 0.02), 0.1, 8.0, 0.2, aa);
	vec2 fi = flower(p - vec2(0.0, 0.02), 0.055, 5.0, 0.6, aa);
	ink = max(ink, max(fm.x, fi.x));
	ink = max(ink, fm.y * (1.0 - fi.y) * 0.25 * step(0.5, fract(length(p - vec2(0.0, 0.02)) * 180.0)));
	// rankor: från mitten nedtill ut till sidoblommorna
	float sx = hw * 0.55;
	float yx = -0.3 + 0.36 * smoothstep(0.0, sx, m.x) + 0.05 * sin(m.x * 18.0);
	float stem = stroke((m.y - yx) * 0.8, 0.0018, aa) * step(m.x, sx) * step(0.015, m.x);
	ink = max(ink, stem);
	vec2 fs = flower(m - vec2(sx, 0.06), 0.075, 6.0, 0.4, aa);
	ink = max(ink, fs.x + fs.y * 0.3 * step(0.6, fract(m.x * 210.0)));
	// knoppar och blad längs rankan
	for (int i = 0; i < 4; i++) {
		float t = 0.18 + 0.2 * float(i);
		float x = sx * t;
		float y = -0.3 + 0.36 * smoothstep(0.0, sx, x) + 0.05 * sin(x * 18.0);
		float side = (i % 2 == 0) ? 1.0 : -1.0;
		vec2 dir = normalize(vec2(0.6, side));
		ink = max(ink, leaf(m - vec2(x, y) - dir * 0.04, dir, vec2(0.04, 0.016), aa));
	}
	// övre rankor till hörnblommorna
	float yt = 0.1 + 0.2 * smoothstep(0.05, sx, m.x);
	ink = max(ink, stroke((m.y - yt) * 0.8, 0.0016, aa) * step(0.09, m.x) * step(m.x, hw - 0.16));
	vec2 fc = flower(m - vec2(hw - 0.15, 0.32), 0.05, 5.0, 0.0, aa);
	ink = max(ink, fc.x + fc.y * 0.4);
	vec2 fb = flower(m - vec2(hw - 0.15, -0.32), 0.05, 5.0, 0.3, aa);
	ink = max(ink, fb.x + fb.y * 0.4);
	ink = max(ink, leaf(m - vec2(hw * 0.32, 0.17), normalize(vec2(1.0, 0.5)), vec2(0.045, 0.017), aa));
	// rankornas fot: en liten blomma med två uppåtriktade blad
	vec2 fr = flower(p - vec2(0.0, -0.31), 0.032, 5.0, 0.0, aa);
	ink = max(ink, fr.x + fr.y * 0.4);
	ink = max(ink, leaf(m - vec2(0.05, -0.27), normalize(vec2(0.7, 0.7)), vec2(0.03, 0.012), aa));
	// små prickar (franska knutar) strödda i fälten
	vec2 dc = m / 0.045;
	vec2 di = floor(dc);
	float dh = hash12(di + 31.0);
	float dd = length(fract(dc) - 0.5 - (vec2(hash12(di + 3.0), hash12(di + 7.0)) - 0.5) * 0.5);
	ink = max(ink, (1.0 - smoothstep(0.08, 0.13, dd)) * step(0.72, dh) * step(0.09, ed) * step(0.14, length(p - vec2(0.0, 0.02))));
	ink = sat(ink);
	c = mix(c, thread * (0.8 + 0.3 * weave), ink * 0.95);
	c = mix(c, c * vec3(0.93, 0.87, 0.72), age * smoothstep(0.4, 0.85, fbm4(p * 4.0 + seed)));
	rough = 0.93;
	return c;
}

// Virkade ögon i ett solfjädersmotiv på sjalen.
vec3 peacock_shawl(vec2 uv) {
	vec2 p = vec2((uv.x - 0.5) * 1.48, 0.79 - uv.y);
	float a = atan(p.x, max(0.02, p.y + 0.12));
	float feather = floor((a + 0.11) / 0.22);
	float ray = fract((a + 0.11) / 0.22) - 0.5;
	float r = length(p + vec2(0.0, 0.12));
	float rim = length(vec2(ray * 2.0, (r - 0.64 - 0.014 * abs(feather)) / 0.16));
	vec3 c = vec3(0.05, 0.046, 0.059);
	c = mix(c, vec3(0.5, 0.11, 0.15), 1.0 - smoothstep(0.98, 1.04, rim));
	c = mix(c, vec3(0.14, 0.34, 0.65), 1.0 - smoothstep(0.72, 0.77, rim));
	c = mix(c, vec3(0.08, 0.098, 0.20), 1.0 - smoothstep(0.36, 0.42, rim));
	float shaft = (1.0 - smoothstep(0.024, 0.062, abs(ray))) * smoothstep(0.12, 0.29, r) * (1.0 - smoothstep(0.48, 0.56, r));
	c = mix(c, vec3(0.3, 0.23, 0.33), shaft);
	return c * (0.87 + 0.22 * sin(uv.x * 690.0) * sin(uv.y * 470.0));
}

vec3 long_textile(vec2 uv, bool striped) {
	vec2 p = vec2((uv.x - 0.5) * aspect, uv.y);
	float weave = 0.93 + 0.08 * sin(p.x * 1200.0) * sin(p.y * 1200.0);
	if (striped) {
		float stripe = abs(fract(uv.x * 3.0 + 0.5) - 0.5);
		return mix(ground, thread, smoothstep(0.18, 0.21, stripe)) * weave;
	}
	float aa = fwidth(p.x) + 0.0004;
	float edge = min(0.5 * aspect - abs(p.x), min(p.y, 1.0 - p.y));
	float ink = max(stroke(edge - 0.019, 0.003, aa), stroke(edge - 0.032, 0.0016, aa));
	vec2 tile = vec2(p.x, fract(p.y * 5.0) - 0.5);
	tile.y *= 0.20;
	vec2 rosette = flower(tile, 0.064, 8.0, 0.3, aa);
	float diamond = stroke(abs(tile.x) + abs(tile.y) * 0.84 - 0.081, 0.0018, aa);
	ink = max(ink, max(rosette.x + rosette.y * 0.14, diamond) * step(0.041, edge));
	return mix(ground, thread, sat(ink)) * weave;
}

void fragment() {
	vec3 c;
	float rough = 0.8;
	float metal = 0.0;
	if (mode < 0.5) {
		c = icon(UV, rough, metal);
	} else if (mode < 1.5) {
		c = sampler(UV, rough);
	} else if (mode < 2.5) {
		c = shawl(UV, rough);
	} else if (mode > 5.5) {
		c = long_textile(UV, mode > 6.5);
		rough = 0.94;
	} else if (mode > 4.5) {
		c = peacock_shawl(UV);
		rough = 0.92;
	} else if (mode > 3.5) {
		c = embroidery(UV, rough);
	} else {
		vec2 p = UV * vec2(aspect, 1.0);
		c = vec3(0.12, 0.2, 0.15) * (0.85 + 0.2 * gnoise(vec2(p.x * 300.0, p.y * 10.0)) + 0.1 * fbm2(p * 6.0 + seed));
		c = mix(c, vec3(0.3, 0.28, 0.22), age * 0.4 * smoothstep(0.65, 0.8, fbm4(p * 12.0 + seed)));
		rough = 0.7;
	}
	c = pow(max(c, vec3(0.0)), vec3(2.2)); // färgerna ovan är sRGB
	c = mood_surface(c, wpos, rough);
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = mix(0.25, 0.5, metal);
}
