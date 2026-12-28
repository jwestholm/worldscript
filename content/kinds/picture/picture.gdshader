shader_type spatial;
// Tavlans bild, helt framräknad: landskap, porträtt (ansiktet utsuddat), gammalt foto (gruppbild framför
// huset, ansiktena blekta), huset som det såg ut 1912, porträttfoto, pojken vars blick följer en (5), en liggande gestalt och ett korsmontage. Åldrad: gulnad fernissa, krakelyr, fuktränder och
// mögel, och ett damm som bara går bort där någon torkat (wipe: 0..1, en hand som drar över bilden).
#include "res://engine/presentation/shaders/noise.gdshaderinc"

global uniform float ws_still; // 1 = inga ständiga animationer (skjutbanekamera)
instance uniform float subject = 0.0;
instance uniform float seed = 0.0;
instance uniform float aspect = 0.75; // bredd / höjd
instance uniform float dust = 0.7;
instance uniform float wipe = 0.0;
instance uniform float wipe_y = 0.5;
instance uniform float wipe_dir = 1.0;
instance uniform float glass = 0.0;
instance uniform float aged = 1.0; // 0 = nytryckt (de nya smala ramarna): ingen gulnad fernissa, inga sprickor, ingen fukt

varying vec3 lpos;
varying vec3 cam_l;  // kamerans läge i tavlans eget rum (för ögonen som följer en)

void vertex() {
	lpos = VERTEX;
	cam_l = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float sat(float x) { return clamp(x, 0.0, 1.0); }

// penseldrag: brus utdraget längs en riktning som vrider sig långsamt
float strokes(vec2 p, float sc) {
	float a = fbm2(p * 1.3 + seed) * 6.28;
	vec2 d = vec2(cos(a), sin(a));
	vec2 q = vec2(dot(p, d), dot(p, vec2(-d.y, d.x)));
	return gnoise(q * vec2(sc * 0.25, sc * 2.5));
}

float spruce(vec2 p, float x0, float h, float w) {
	// gran: smal tagg med grenvarv
	float dx = abs(p.x - x0);
	float t = sat((p.y) / h);
	float half_w = w * (1.0 - t) * (0.75 + 0.25 * sin(t * 40.0 + x0 * 13.0));
	return step(dx, half_w) * step(0.0, p.y) * step(p.y, h);
}

vec3 landscape(vec2 uv, vec2 p) {
	// himmel: blek, molnig, kvällsljus nertill
	vec3 sky = mix(vec3(0.82, 0.74, 0.55), vec3(0.45, 0.55, 0.62), sat((uv.y - 0.45) / 0.55));
	sky = mix(sky, vec3(0.9, 0.86, 0.74), smoothstep(0.55, 0.8, fbm4(vec2(uv.x * 3.0, uv.y * 7.0) + seed)) * 0.6);
	vec3 c = sky;
	// avlägsna blå åsar
	float ridge = 0.5 + 0.06 * fbm4(vec2(uv.x * 2.5 + seed, 1.0)) + 0.03 * sin(uv.x * 3.0 + seed);
	c = mix(c, vec3(0.35, 0.42, 0.5), step(uv.y, ridge) * 0.85);
	float ridge2 = 0.44 + 0.05 * fbm4(vec2(uv.x * 4.0 + seed * 2.0, 3.0));
	c = mix(c, vec3(0.22, 0.3, 0.3), step(uv.y, ridge2));
	// sjön med spegling
	float shore = 0.36;
	if (uv.y < ridge2 && uv.y > shore - 0.12) {
		float r = sat((ridge2 - uv.y) / 0.1);
		vec3 refl = mix(vec3(0.5, 0.56, 0.6), sky * 0.8, 0.5);
		c = mix(c, refl * (0.85 + 0.15 * gnoise(vec2(uv.x * 40.0, uv.y * 300.0))), step(uv.y, ridge2 - 0.015) * r);
	}
	// granar på stranden, mörka
	float trees = 0.0;
	for (int i = 0; i < 9; i++) {
		float fi = float(i);
		float x0 = hash12(vec2(fi, seed)) ;
		float h = 0.12 + 0.18 * hash12(vec2(fi + 7.0, seed));
		trees = max(trees, spruce(vec2(uv.x, uv.y - shore + 0.02), x0, h, 0.035 + 0.02 * hash12(vec2(fi, 3.0))));
	}
	c = mix(c, vec3(0.08, 0.12, 0.08), trees);
	// förgrund: äng, ockra och grönt
	float fg = smoothstep(shore - 0.1, shore - 0.16, uv.y + 0.03 * fbm2(vec2(uv.x * 6.0, 2.0)));
	vec3 meadow = mix(vec3(0.42, 0.4, 0.18), vec3(0.6, 0.5, 0.25), fbm4(p * 3.0));
	c = mix(c, meadow, fg);
	return c;
}

vec3 portrait(vec2 uv, vec2 p) {
	vec3 bg = mix(vec3(0.12, 0.1, 0.07), vec3(0.3, 0.24, 0.15), smoothstep(0.9, 0.2, length(uv - vec2(0.45, 0.62))));
	vec3 c = bg;
	vec2 q = vec2((uv.x - 0.5) * aspect, uv.y);
	// axlar och rock
	float body = step(length(vec2(q.x / 0.36, (q.y - 0.05) / 0.32)), 1.0) * step(q.y, 0.34);
	c = mix(c, vec3(0.06, 0.06, 0.07), body);
	// vit krage
	float collar = step(abs(q.x), 0.06 - (q.y - 0.3) * 0.4) * step(0.27, q.y) * step(q.y, 0.36);
	c = mix(c, vec3(0.78, 0.74, 0.62), collar);
	// hals och huvud
	float neck = step(abs(q.x), 0.04) * step(0.3, q.y) * step(q.y, 0.45);
	float head = step(length(vec2(q.x / 0.105, (q.y - 0.55) / 0.14)), 1.0);
	vec3 skin = vec3(0.5, 0.37, 0.27) * (0.8 + 0.3 * fbm2(q * 14.0));
	c = mix(c, skin * 0.8, neck);
	c = mix(c, skin, head);
	// håret, mörkt och bakåtkammat
	float hair = step(length(vec2(q.x / 0.11, (q.y - 0.6) / 0.11)), 1.0) * step(0.62, q.y + q.x * 0.2);
	c = mix(c, vec3(0.1, 0.08, 0.06), hair);
	// ansiktet: någon har repat bort det (vita repor i kors ned till duken)
	float face = step(length(vec2(q.x / 0.09, (q.y - 0.54) / 0.1)), 1.0);
	float scr = 0.0;
	for (int i = 0; i < 7; i++) {
		float fi = float(i);
		float a = hash12(vec2(fi, seed + 4.0)) * 3.14;
		vec2 d = vec2(cos(a), sin(a));
		float off = (hash12(vec2(fi, seed + 9.0)) - 0.5) * 0.12;
		float l = abs(dot(q - vec2(0.0, 0.54), vec2(-d.y, d.x)) - off);
		scr = max(scr, smoothstep(0.006, 0.0015, l + 0.004 * gnoise(q * 90.0)));
	}
	c = mix(c, vec3(0.72, 0.66, 0.52), scr * face);
	c = mix(c, c * 0.6 + vec3(0.12, 0.1, 0.07), face * 0.5 * smoothstep(0.4, 0.7, fbm2(q * 30.0)));
	return c;
}

// pojken (Blå rummet): ett barn i mörk skärmmössa och vit krage mot mörk botten, runda kinder, stora mörka
// ögon. Pupillerna flyttar sig mot betraktaren (cam_l), så att blicken följer en genom rummet; ibland
// blinkar han (ögonlocken faller en kort stund, efter seed och tid).
vec3 boy(vec2 uv, vec2 p) {
	vec3 bg = mix(vec3(0.07, 0.08, 0.07), vec3(0.22, 0.2, 0.14), smoothstep(0.85, 0.15, length(uv - vec2(0.5, 0.6))));
	vec3 c = bg;
	// figuren fyller bilden: skala upp kring mitten (huvudet i övre tredjedelen)
	vec2 q = vec2((uv.x - 0.5) * aspect, uv.y) * vec2(0.62, 0.62) + vec2(0.0, 0.16);
	// smala barnaxlar i mörk jacka, bred vit krage som ligger över
	float body = smoothstep(1.03, 0.97, length(vec2(q.x / 0.3, (q.y - 0.02) / 0.3))) * step(q.y, 0.3);
	c = mix(c, vec3(0.08, 0.09, 0.12), body);
	float collar = smoothstep(1.05, 0.95, length(vec2(q.x / 0.16, (q.y - 0.29) / 0.06))) * step(q.y, 0.31);
	c = mix(c, vec3(0.8, 0.78, 0.7) * (0.8 + 0.2 * smoothstep(0.1, -0.1, q.x)), collar);
	// huvudet: runt, ljus hy, rosiga kinder
	vec2 hq = vec2(q.x / 0.12, (q.y - 0.46) / 0.14);
	float head = smoothstep(1.04, 0.96, length(hq));
	vec3 skin = vec3(0.74, 0.57, 0.46) * (0.88 + 0.18 * fbm2(q * 12.0));
	// modellerat: ljuset från vänster, skugga mot höger kind och under hakan
	skin *= 0.7 + 0.35 * smoothstep(0.9, -0.4, hq.x * 0.8 - hq.y * 0.3) - 0.15 * smoothstep(-0.4, -0.95, hq.y);
	skin = mix(skin, vec3(0.8, 0.45, 0.4), 0.35 * smoothstep(0.06, 0.0, length(vec2(abs(q.x) - 0.065, q.y - 0.42)) - 0.015));
	c = mix(c, skin, head);
	// mössan: mörk, rund kulle och en skärm som skuggar pannan
	float cap = step(length(vec2(q.x / 0.135, (q.y - 0.56) / 0.085)), 1.0) * step(0.53, q.y);
	float peak = step(abs(q.x - 0.02), 0.13) * step(abs(q.y - 0.535 + q.x * 0.05), 0.012);
	c = mix(c, vec3(0.05, 0.05, 0.06), max(cap, peak));
	c = mix(c, c * 0.7, step(0.49, q.y) * head * (1.0 - cap));
	// ögonen: vitor, stora mörka pupiller som följer betraktaren
	vec3 look = normalize(cam_l - vec3(0.0, 0.0, 0.0));
	vec2 gaze = clamp(look.xy / max(look.z, 0.25), vec2(-1.0), vec2(1.0)) * 0.009;
	float blink = step(0.985, fract(TIME * 0.07 + seed * 3.1)) * (1.0 - ws_still); // ws_still: blinkar inte
	for (int e = 0; e < 2; e++) {
		vec2 ec = vec2(e == 0 ? -0.045 : 0.045, 0.475);
		float white = step(length((q - ec) / vec2(0.024, 0.014)), 1.0);
		float pupil = step(length(q - ec - gaze), 0.0095);
		c = mix(c, vec3(0.82, 0.8, 0.74), white * (1.0 - blink));
		c = mix(c, vec3(0.04, 0.03, 0.03), pupil * white * (1.0 - blink));
		c = mix(c, skin * 0.8, white * blink);
		// ögonbryn och lock: mörka streck
		c = mix(c, vec3(0.25, 0.17, 0.12), step(abs(q.y - ec.y - 0.02), 0.003) * step(abs(q.x - ec.x), 0.025) * head);
	}
	// liten mun, allvarlig
	c = mix(c, vec3(0.55, 0.3, 0.27), step(abs(q.y - 0.4), 0.004) * step(abs(q.x), 0.022));
	return c;
}

// huset: lång tvåvåningslänga med valmat tak och ett mittparti med rundad gavel
float house(vec2 uv, out float win, out float roof) {
	float y0 = 0.36;
	float y1 = 0.6;
	float body = step(0.08, uv.x) * step(uv.x, 0.92) * step(y0, uv.y) * step(uv.y, y1);
	float mid = step(0.42, uv.x) * step(uv.x, 0.58) * step(y0, uv.y) * step(uv.y, y1 + 0.05 + 0.04 * sqrt(sat(1.0 - pow((uv.x - 0.5) / 0.08, 2.0))));
	float r_h = 0.12;
	float rf = step(y1, uv.y) * step(uv.y, y1 + r_h - abs(uv.x - 0.5) * 0.02) * step(abs(uv.x - 0.5), 0.42 - (uv.y - y1) * 0.8);
	roof = rf * (1.0 - mid);
	vec2 wg = vec2((uv.x - 0.08) / 0.84 * 26.0, (uv.y - y0) / (y1 - y0) * 2.0);
	vec2 wf = fract(wg);
	win = step(0.3, wf.x) * step(wf.x, 0.7) * step(0.25, wf.y) * step(wf.y, 0.8) * max(body, mid);
	return max(max(body, mid), roof);
}

vec3 photo(vec2 uv, vec2 p) {
	// silvergelatin, sepiatonat: himmel ljus, huset grått, grus, en rad personal i vitt framför
	float lum = mix(0.82, 0.68, uv.y);
	float win;
	float roof;
	float h = house(vec2(uv.x, uv.y * 1.1 - 0.02), win, roof);
	lum = mix(lum, 0.6, h);
	lum = mix(lum, 0.28, roof);
	lum = mix(lum, 0.18, win);
	lum = mix(lum, 0.55 + 0.1 * fbm4(p * 8.0), step(uv.y, 0.38));
	// personal på rad: vita förkläden, mörka ärmar, ansiktena överexponerade (blanka fläckar)
	for (int i = 0; i < 9; i++) {
		float fi = float(i);
		float x0 = 0.15 + fi * 0.088 + (hash12(vec2(fi, seed)) - 0.5) * 0.02;
		float hh = 0.2 + 0.02 * hash12(vec2(fi, 2.0));
		vec2 q = vec2((uv.x - x0) * aspect, uv.y - 0.1);
		float fig = step(abs(q.x), 0.026 - q.y * 0.02) * step(0.0, q.y) * step(q.y, hh);
		float hd = step(length(vec2(q.x, q.y - hh - 0.022) / vec2(0.016, 0.022)), 1.0);
		lum = mix(lum, 0.9, fig * step(q.y, hh * 0.85));
		lum = mix(lum, 0.25, fig * step(hh * 0.85, q.y));
		lum = mix(lum, 0.95, hd);
		// en av dem är suddig, som om den rörde sig (lång exponering)
		if (i == int(mod(seed, 9.0))) {
			lum = mix(lum, 0.5, step(abs(q.x), 0.05) * step(0.0, q.y) * step(q.y, hh + 0.05) * 0.55);
		}
	}
	// vinjett, korn
	lum *= 1.0 - 0.45 * pow(length((uv - 0.5) * vec2(1.0, 1.2)) * 1.3, 2.5);
	lum += (gnoise(p * 220.0) - 0.5) * 0.07;
	vec3 sep = mix(vec3(0.1, 0.065, 0.035), vec3(0.8, 0.7, 0.53), sat(lum));
	// silvring i kanterna: metallisk blå-grå glans
	float silver = smoothstep(0.35, 0.5, max(abs(uv.x - 0.5), abs(uv.y - 0.5)) + 0.08 * fbm2(p * 12.0));
	sep = mix(sep, vec3(0.42, 0.44, 0.46), silver * 0.6);
	return sep;
}

vec3 house1912(vec2 uv, vec2 p) {
	// sommardag: ljus himmel, gul fasad, rött tak, grönt gräs, björkar
	vec3 c = mix(vec3(0.75, 0.82, 0.86), vec3(0.5, 0.65, 0.8), sat((uv.y - 0.5) * 2.0));
	float win;
	float roof;
	float h = house(uv, win, roof);
	vec3 facade = vec3(0.86, 0.72, 0.45) * (0.9 + 0.1 * strokes(p * 6.0, 40.0));
	c = mix(c, facade, h);
	c = mix(c, vec3(0.55, 0.2, 0.14) * (0.85 + 0.2 * strokes(p * 6.0, 30.0)), roof);
	c = mix(c, vec3(0.2, 0.24, 0.28), win);
	c = mix(c, mix(vec3(0.35, 0.48, 0.2), vec3(0.5, 0.58, 0.25), fbm4(p * 5.0)), step(uv.y, 0.36));
	// grusgången
	c = mix(c, vec3(0.78, 0.72, 0.6), step(abs(uv.x - 0.5 + (0.36 - uv.y) * 0.6), (0.36 - uv.y) * 0.5 + 0.02) * step(uv.y, 0.36));
	// björkar på sidorna
	for (int i = 0; i < 2; i++) {
		float x0 = i == 0 ? 0.08 : 0.9;
		float trunk = step(abs(uv.x - x0), 0.008) * step(uv.y, 0.7);
		float crown = step(length((uv - vec2(x0, 0.72)) / vec2(0.08, 0.16)) + 0.25 * fbm2(uv * 30.0), 1.0);
		c = mix(c, vec3(0.32, 0.45, 0.18) * (0.7 + 0.5 * fbm2(uv * 40.0)), crown);
		c = mix(c, vec3(0.9, 0.88, 0.82), trunk * (1.0 - crown));
	}
	return c;
}

// En egen oljestudie av en vilande gestalt i ett obelyst rum. Färgen
// byggs av överlagrade, mjuka former som sedan får penselstruktur.
float oval(vec2 p, vec2 c, vec2 r, float theta) {
	vec2 d = p - c;
	d = vec2(dot(d, vec2(cos(theta), sin(theta))), dot(d, vec2(-sin(theta), cos(theta))));
	return 1.0 - smoothstep(0.91, 1.06, length(d / r));
}

vec3 reclining(vec2 uv, vec2 p) {
	float light = oval(uv, vec2(0.34, 0.54), vec2(0.50, 0.46), -0.3);
	vec3 c = mix(vec3(0.027, 0.021, 0.021), vec3(0.18, 0.115, 0.081), light * 0.8);
	float curtain = 0.5 + 0.5 * sin(uv.x * 64.0 + gnoise(vec2(uv.x, uv.y * 0.2) * 13.0) * 4.0);
	c *= mix(0.48 + 0.24 * curtain, 1.0, smoothstep(0.06, 0.45, uv.x));
	float bed = oval(uv, vec2(0.55, 0.34), vec2(0.44, 0.13), -0.02);
	c = mix(c, vec3(0.32, 0.154, 0.105), bed * 0.72);
	float pillow = oval(uv, vec2(0.28, 0.51), vec2(0.16, 0.115), -0.38);
	c = mix(c, vec3(0.50, 0.38, 0.24), pillow * 0.85);
	float over = oval(uv, vec2(0.59, 0.43), vec2(0.29, 0.12), -0.17);
	float bent = oval(uv, vec2(0.62, 0.48), vec2(0.12, 0.105), 0.32);
	float folds = sin(dot(uv, vec2(31.0, -49.0)) + 4.2 * gnoise(p * 18.0));
	vec3 cloth = mix(vec3(0.16, 0.145, 0.16), vec3(0.59, 0.49, 0.34), smoothstep(-0.9, 0.9, folds));
	c = mix(c, cloth, max(over, bent));
	float shoulder = oval(uv, vec2(0.365, 0.51), vec2(0.12, 0.09), -0.35);
	c = mix(c, vec3(0.49, 0.35, 0.23) * (0.72 + 0.28 * folds), shoulder);
	float hair = oval(uv, vec2(0.257, 0.571), vec2(0.078, 0.089), -0.52);
	c = mix(c, vec3(0.11, 0.055, 0.039), hair);
	float face = oval(uv, vec2(0.287, 0.552), vec2(0.049, 0.070), -0.75);
	c = mix(c, mix(vec3(0.44, 0.26, 0.17), vec3(0.75, 0.54, 0.38), light), face);
	float arm = oval(uv, vec2(0.432, 0.461), vec2(0.114, 0.024), -0.16);
	c = mix(c, vec3(0.56, 0.37, 0.25), arm);
	return c * (0.75 + 0.28 * fbm2(p * 10.0));
}

float cross_bar(vec2 p, vec2 center, vec2 half_size) {
	vec2 d = abs(p - center) - half_size;
	return max(d.x, d.y);
}

// Olika kors i ett samlarmönster. Falsen och reporna hör till materialet,
// så att silverföremålen får en annan glans än den svarta sammeten.
vec3 cross_collection(vec2 uv, vec2 p, out float silver) {
	vec2 g = (uv - vec2(0.065, 0.075)) * vec2(4.0, 5.0) / vec2(0.87, 0.85);
	vec2 cell = floor(g);
	float h = hash12(cell + seed);
	vec2 q = fract(g) - 0.5;
	q.x *= 0.96 + 0.12 * h;
	float vertical = cross_bar(q, vec2(0.0, -0.015), vec2(0.044 + 0.018 * h, 0.31));
	float horizontal = cross_bar(q, vec2(0.0, 0.087), vec2(0.23, 0.042));
	float shape = min(vertical, horizontal);
	if (h < 0.28) {
		shape = min(shape, abs(q.x + q.y * 0.05) < 0.15 ? abs(q.y + q.x * 0.38 + 0.17) - 0.026 : 1.0);
	} else if (h < 0.56) {
		float ends = length(vec2(abs(q.x) - 0.215, q.y - 0.087)) - 0.062;
		shape = min(shape, min(ends, length(q - vec2(0.0, 0.287)) - 0.061));
	}
	float aa = max(fwidth(shape), 0.006);
	float bound = step(0.0, g.x) * step(g.x, 4.0) * step(0.0, g.y) * step(g.y, 5.0);
	silver = (1.0 - smoothstep(-aa, aa, shape)) * bound;
	float bevel = smoothstep(-0.053, 0.0, shape);
	float streak = 0.55 + 0.45 * sin(q.y * 16.0 + q.x * 8.0 + h * 5.0);
	vec3 metal = mix(vec3(0.28, 0.27, 0.25), vec3(0.81, 0.80, 0.74), clamp(streak * 0.55 + bevel * 0.65, 0.0, 1.0));
	metal *= 0.68 + 0.32 * gnoise(p * 76.0);
	vec3 cloth = vec3(0.037, 0.032, 0.033) * (0.8 + 0.24 * gnoise(p * 190.0));
	return mix(cloth, metal, silver);
}

// Fristående andaktsbilder. Figurerna byggs av målade färgfält och konturer.
vec3 devotional(vec2 uv, bool mary) {
	vec2 p = vec2((uv.x - 0.5) * aspect, uv.y);
	vec3 gold = vec3(0.7, 0.5, 0.23) * (0.86 + 0.19 * fbm4(p * 32.0));
	vec3 c = gold * 0.72;
	vec2 h = p - vec2(0.0, 0.65);
	float halo = length(h);
	c = mix(c, gold, (1.0 - smoothstep(0.201, 0.208, halo)));
	c *= 1.0 - 0.32 * (1.0 - smoothstep(0.002, 0.007, abs(halo - 0.187)));
	vec3 robe = mary ? vec3(0.36, 0.10, 0.10) : vec3(0.23, 0.32, 0.38);
	float shoulders = length((p - vec2(0.0, 0.13)) / vec2(0.26, 0.37));
	c = mix(c, robe * (0.86 + 0.18 * cos(p.x * 62.0 + p.y * 8.0)), 1.0 - smoothstep(0.985, 1.01, shoulders));
	float hair = length((h + vec2(0.0, 0.044)) / vec2(0.126, 0.195));
	c = mix(c, mary ? robe : vec3(0.21, 0.13, 0.086), 1.0 - smoothstep(0.97, 1.01, hair));
	float head = length(h / vec2(0.083, 0.12));
	vec3 skin = vec3(0.65, 0.44, 0.28) * (0.92 + 0.18 * fbm2(h * 30.0));
	c = mix(c, skin, 1.0 - smoothstep(0.98, 1.02, head));
	vec2 f = vec2(abs(h.x), h.y);
	float eye = length((f - vec2(0.031, 0.017)) / vec2(0.021, 0.007));
	c = mix(c, vec3(0.22, 0.12, 0.07), 1.0 - smoothstep(0.7, 1.0, eye));
	if (mary) {
		vec2 child = p - vec2(0.105, 0.406);
		c = mix(c, gold * 1.08, 1.0 - smoothstep(0.115, 0.121, length(child)));
		c = mix(c, vec3(0.76, 0.57, 0.29), 1.0 - smoothstep(0.97, 1.03, length((child + vec2(0.03, 0.126)) / vec2(0.091, 0.15))));
		c = mix(c, skin * 1.08, 1.0 - smoothstep(0.95, 1.03, length(child / vec2(0.049, 0.058))));
	} else {
		float beard = length((h + vec2(0.0, 0.079)) / vec2(0.068, 0.064));
		c = mix(c, vec3(0.25, 0.14, 0.09), 1.0 - smoothstep(0.86, 1.0, beard));
		c = mix(c, skin * 0.8, 1.0 - smoothstep(0.8, 1.12, length((h + vec2(0.0, 0.066)) / vec2(0.032, 0.009))));
	}
	return c;
}

// 10: abstrakt affisch i ljusa nordiska färger (cirkel, båge, linje på gräddvitt papper), olika för varje frö
vec3 abstract_print(vec2 uv) {
	vec3 c = vec3(0.93, 0.9, 0.84);
	float s = seed * 7.13;
	vec2 cc = vec2(0.35 + 0.3 * fract(s), 0.55 + 0.2 * fract(s * 3.1));
	float r = 0.18 + 0.08 * fract(s * 5.7);
	c = mix(c, vec3(0.88, 0.62, 0.5), step(length((uv - cc) * vec2(aspect, 1.0)), r));
	vec2 ac = vec2(0.62 - 0.25 * fract(s * 2.3), 0.0);
	float ar = length((uv - ac) * vec2(aspect, 1.0));
	c = mix(c, vec3(0.64, 0.72, 0.62), step(ar, 0.42) * step(0.27, ar));
	c = mix(c, vec3(0.9, 0.76, 0.42), step(abs(uv.y - 0.22 - 0.5 * fract(s * 1.9)), 0.012) * step(0.1, uv.x) * step(uv.x, 0.9));
	c *= 0.97 + 0.03 * gnoise(uv * 200.0);
	return c;
}

// 11: botanisk affisch: en kvist med blad (och en blomma ibland) på gräddvitt papper
vec3 botanical(vec2 uv) {
	vec3 c = vec3(0.94, 0.92, 0.86);
	float s = seed * 3.77;
	float bend = 0.08 * sin(s * 6.0);
	float sx = 0.5 + bend * (uv.y - 0.5) * 2.0;
	float stem = step(abs(uv.x - sx), 0.006) * step(0.12, uv.y) * step(uv.y, 0.82);
	vec3 leaf = vec3(0.46, 0.6, 0.42);
	for (int i = 0; i < 7; i++) {
		float fi = float(i);
		float y = 0.2 + fi * 0.09;
		float side = mod(fi, 2.0) * 2.0 - 1.0;
		vec2 lc = vec2(0.5 + bend * (y - 0.5) * 2.0 + side * 0.085, y + 0.03);
		vec2 d = uv - lc;
		float a = side * 0.6;
		vec2 rd = vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
		float l = step(length(rd * vec2(aspect, 1.0) / vec2(0.1, 0.035)), 1.0);
		c = mix(c, leaf * (0.9 + 0.15 * step(0.0, rd.y)), l);
	}
	c = mix(c, vec3(0.38, 0.5, 0.36), stem);
	if (fract(s) > 0.5) {
		vec2 fc = vec2(0.5 + bend * 0.64, 0.84);
		float fl = step(length((uv - fc) * vec2(aspect, 1.0)), 0.06);
		c = mix(c, vec3(0.93, 0.68, 0.66), fl);
		c = mix(c, vec3(0.95, 0.85, 0.5), step(length((uv - fc) * vec2(aspect, 1.0)), 0.02));
	}
	c *= 0.97 + 0.03 * gnoise(uv * 200.0);
	return c;
}

void fragment() {
	vec2 uv = UV;
	uv.y = 1.0 - uv.y;
	vec2 p = vec2(uv.x * aspect, uv.y) + seed * 0.37;
	vec3 c;
	int sj = int(subject + 0.5);
	float silver = 0.0;
	// målat: kanterna är penseldrag, inte linjer (förskjut bildkoordinaterna med brus)
	if (sj != 2 && sj != 4 && sj != 7 && sj < 10) {
		uv += vec2(gnoise(p * 38.0) - 0.5, gnoise(p * 38.0 + 7.0) - 0.5) * 0.006;
	}
	if (sj == 0) c = landscape(uv, p);
	else if (sj == 1) c = portrait(uv, p);
	else if (sj == 2) c = photo(uv, p);
	else if (sj == 3) c = house1912(uv, p);
	else if (sj == 5) c = boy(uv, p);
	else if (sj == 6) c = reclining(uv, p);
	else if (sj == 7) c = cross_collection(uv, p, silver);
	else if (sj == 8 || sj == 9) c = devotional(uv, sj == 8);
	else if (sj == 10) c = abstract_print(uv);
	else if (sj == 11) c = botanical(uv);
	else {
		// 4: porträttfoto (journalfoto): samma gestalt, sepia, korn och vinjett; ansiktet repat
		vec3 pc = portrait(uv, p);
		float l = dot(pc, vec3(0.3, 0.59, 0.11)) * 1.9 + 0.08;
		l *= 1.0 - 0.5 * pow(length((uv - 0.5) * vec2(1.0, 1.1)) * 1.4, 2.5);
		l += (gnoise(p * 240.0) - 0.5) * 0.08;
		c = mix(vec3(0.1, 0.065, 0.035), vec3(0.82, 0.72, 0.55), clamp(l, 0.0, 1.0));
	}
	float painted = (sj == 2 || sj == 4 || sj == 7 || sj >= 10) ? 0.0 : 1.0;
	float age = sat(aged);
	// penselstruktur och fernissan som gulnat och mörknat, mest där den lagts tjockt
	float br = strokes(p * 4.0, 60.0);
	c *= 1.0 + (br - 0.5) * 0.12 * painted;
	vec3 varnish = vec3(0.92, 0.78, 0.5);
	c = mix(c, c * varnish * 0.85, painted * (0.15 + age * (0.35 + 0.3 * fbm2(p * 3.0))));
	// krakelyr: oljefärgen spricker i oregelbundna celler (avstånd till närmaste cellkant), fint och svagt
	vec2 cg = p * 55.0;
	vec2 ci = floor(cg);
	vec2 cfr = fract(cg);
	float d1 = 9.0;
	float d2 = 9.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec2 pt = o + vec2(hash12(ci + o), hash12(ci + o + 17.0)) * 0.9 - cfr;
			float dd = dot(pt, pt);
			if (dd < d1) { d2 = d1; d1 = dd; } else if (dd < d2) { d2 = dd; }
		}
	}
	float edge = sqrt(d2) - sqrt(d1);
	float crack = smoothstep(0.06, 0.0, edge) * painted * smoothstep(0.35, 0.65, fbm2(p * 2.0 + 3.0));
	crack *= smoothstep(0.6, 0.15, fwidth(cg.x)); // på håll smälter sprickorna ihop till en ton, inte prickar
	c *= 1.0 - crack * 0.22 * age;
	// fukt: rand efter vatten som runnit in uppifrån, mögelprickar
	float wet = fbm4(vec2(p.x * 2.0, p.y * 0.8) + seed * 3.0) + (uv.y - 0.6) * 0.6;
	float tide = (smoothstep(0.6, 0.62, wet) - smoothstep(0.62, 0.66, wet)) * age;
	c = mix(c, c * vec3(0.7, 0.55, 0.35), sat(smoothstep(0.62, 0.8, wet)) * 0.5 * age);
	c *= 1.0 - tide * 0.35;
	// mögel: mjuka fläckar i klungor där fukten varit, tätare prickar bara nära
	float mold = smoothstep(0.62, 0.82, fbm4(p * 3.0 + 11.0)) * smoothstep(0.45, 0.75, wet);
	float mdots = smoothstep(0.7, 0.8, gnoise(p * 60.0)) * smoothstep(0.4, 0.1, fwidth(p.x * 60.0));
	c = mix(c, vec3(0.3, 0.3, 0.22), mold * (0.35 + 0.35 * mdots) * age);
	// dammet: grått och luddigt, tjockast upptill och i kanterna; där handen dragit (wipe) är det borta
	float d = dust * 1.2 * (0.75 + 0.25 * smoothstep(0.3, 1.0, uv.y)) * (0.85 + 0.3 * fbm4(p * 10.0));
	d = min(1.0, d + 0.25 * smoothstep(0.38, 0.5, max(abs(uv.x - 0.5), abs(uv.y - 0.5))));
	float along = wipe_dir > 0.0 ? uv.x : 1.0 - uv.x;
	// handens svep: ett band runt wipe_y som vågar sig, med fingerstrimmor, och som når längre ju högre wipe
	float band = abs(uv.y - wipe_y - 0.06 * sin(along * 5.0 + seed));
	float fingers = 0.5 + 0.5 * sin(uv.y * 140.0 + gnoise(vec2(along * 6.0, uv.y * 20.0)) * 3.0);
	float wr = wipe * 1.25;
	float reach = (1.0 - smoothstep(wr - 0.15, wr, along)) * step(0.001, wipe);
	float swath = smoothstep(0.2, 0.13, band) * reach * step(0.001, wipe);
	float cleared = swath * (0.75 + 0.25 * fingers);
	// dammet som skjutits ihop i svepets slut och kanter
	float pile = ((1.0 - smoothstep(0.2, 0.24, band)) * smoothstep(0.13, 0.2, band) * reach + (smoothstep(wr - 0.15, wr, along) - smoothstep(wr, wr + 0.05, along)) * (1.0 - smoothstep(0.1, 0.2, band))) * step(0.001, wipe);
	d = sat(d * (1.0 - cleared) + pile * 0.3);
	// ljuset har blekt och smutsen dämpat allt: ingen bild här är ljusare än väggen bredvid
	c *= 0.62;
	vec3 dust_c = vec3(0.3, 0.28, 0.24) * (0.9 + 0.2 * gnoise(p * 30.0));
	c = mix(c, dust_c, sat(d) * 0.9);
	ALBEDO = c;
	// glas (fotot): blankt där det är rent, matt under dammet
	ROUGHNESS = glass > 0.5 ? mix(0.08, 0.9, d) : mix(0.55, 0.95, d);
	ROUGHNESS = mix(ROUGHNESS, mix(0.30, 0.90, clamp(d, 0.0, 1.0)), silver);
	METALLIC = silver * 0.68 * (1.0 - clamp(d, 0.0, 1.0));
	SPECULAR = glass > 0.5 ? 0.6 : 0.3;
	// reliefen bara ur lågfrekventa lager (sprickor och penseldrag i normalkartan blir svarta prickar på håll)
	float bump = d * 0.25 + fbm2(p * 6.0) * 0.08 * painted;
	NORMAL_MAP = vec3(0.5 - dFdx(bump) * 2.0, 0.5 + dFdy(bump) * 2.0, 1.0); // xy runt 0.5 = plant (normaliseras inte: det lutar normalen)
}
