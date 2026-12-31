shader_type spatial;
// Väggar, fasad och innertak i ett förfallet hus.
// COLOR.rgb = nedre färg (bröstning), COLOR.a = förfall 0..1
// CUSTOM0.rgb = övre färg, CUSTOM0.a = bröstningens höjd (världs-y)
// UV = (golv-y, tak-y) för smuts nertill och fuktfläckar upptill
// UV2.x = läge: 0 målad vägg med bröstning, 1 fasad (granit under CUSTOM0.a), 2 kakel nertill, 3 tak/puts, 4 frilagt tegel,
//   5.x tapet (mönster x/10: 0 blomstänk, 1 damast, 2 rand med blommor, 3 rankor, 4 rutmönster, 5 medaljong),
//   6 pärlspont, 7 stående lockpanel (fasad, väderbiten), 8 brädtak. Trälägena: COLOR.rgb = mönster/färg,
//   CUSTOM0.rgb = tapetens botten (eller färgen ovanför bröstningen när CUSTOM0.a > golvet)
// UV2.y = sot (brand) 0..1 + 2 * fukt i tiondelar (0..10)
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"
uniform vec3 under_paint : source_color = vec3(0.62, 0.70, 0.66);
uniform vec3 plaster : source_color = vec3(0.74, 0.70, 0.62);
uniform vec3 brick : source_color = vec3(0.52, 0.25, 0.17);
uniform vec3 granite : source_color = vec3(0.50, 0.50, 0.49);
uniform float seed = 0.0;

varying vec3 wpos;
varying vec3 wnrm;
varying vec4 upper;
varying vec2 levels;
varying vec2 info;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	upper = CUSTOM0;
	levels = UV;
	info = UV2;
}

vec3 brick_col(vec2 p, out float mortar) {
	// gammalt handslaget tegel: varje sten egen ton (bränd mörkare, vissa gulare eller nästan lila), lite skev,
	// kantstött, med kalkslöja och sot; fogen är insjunken, smutsgrå och ojämn, inte ett ljust rutnät
	vec2 b = p / vec2(0.26, 0.078);
	float row = floor(b.y);
	b.x += step(1.0, mod(row, 2.0)) * 0.5 + (hash12(vec2(row, seed)) - 0.5) * 0.08;
	vec2 id = floor(b);
	vec2 f = fract(b);
	float h = hash12(id + seed);
	float h2 = hash12(id + seed + 31.7);
	// ojämn fog: bredden varierar längs fogen och stenarnas hörn är rundade och stötta
	float jx = 0.045 + 0.03 * fbm2(vec2(b.y * 3.0, id.x * 1.7));
	float jy = 0.08 + 0.05 * fbm2(vec2(b.x * 2.0, row * 1.3));
	vec2 e = min(f, 1.0 - f) / vec2(jx, jy);
	float chip = fbm2(p * 38.0) * 0.6;
	float inside = smoothstep(0.8, 1.2, min(e.x, e.y) + chip * step(min(e.x, e.y), 2.0));
	mortar = 1.0 - inside;
	vec3 c = brick * (0.62 + 0.42 * h);
	c = mix(c, c * vec3(0.55, 0.45, 0.45), step(0.82, h2)); // hårdbränd, mörk
	c = mix(c, vec3(0.62, 0.45, 0.30), step(h2, 0.1) * 0.6); // gulare
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.15, 0.95, 0.82), 0.3); // gammalt tegel: brunare, mindre mättat
	c *= 0.82 + 0.3 * fbm2(p * vec2(9.0, 22.0) + h * 7.0); // ytan i stenen
	c = mix(c, vec3(0.6, 0.58, 0.54), smoothstep(0.55, 0.85, fbm2(p * 2.5 + 4.0)) * 0.35); // kalkslöja
	c *= 1.0 - 0.3 * smoothstep(0.5, 0.8, fbm2(p * 1.2 + 11.0)); // sot och smuts
	vec3 mc = vec3(0.36, 0.35, 0.32) * (0.75 + 0.3 * fbm2(p * 18.0));
	c = mix(c, mc, mortar);
	return c;
}

// trä: längsgående ådring och kvistar (u = längs brädan, v = tvärs)
float wood_grain(vec2 uv, float id) {
	float g = fbm2(vec2(uv.x * 0.7 + id * 13.0, uv.y * 24.0 + id * 3.0));
	float rings = sin((uv.y + g * 0.08) * 160.0 + id * 9.0) * 0.5 + 0.5;
	float knot = smoothstep(0.035, 0.0, length((fract(uv * vec2(0.45, 1.0) + vec2(id * 0.37, 0.0)) - 0.5) * vec2(2.2, 9.0))) * step(0.6, hash12(vec2(id, floor(uv.x * 0.45))));
	return clamp(g * 0.6 + rings * 0.25 - knot * 0.6, 0.0, 1.0);
}

// tapetmönster: 1 = figur, 0 = botten. q i meter längs väggen/uppåt.
float paper_pattern(vec2 q, float pat) {
	if (pat < 0.5) {
		// blomstänk: små fyrbladiga blommor i förskjutet rutnät, med ett litet blad
		vec2 c = q / vec2(0.11, 0.13);
		c.x += step(1.0, mod(floor(c.y), 2.0)) * 0.5;
		vec2 f = fract(c) - 0.5;
		float a = atan(f.y, f.x);
		float r = length(f);
		float petal = smoothstep(0.02, 0.0, r - (0.13 + 0.06 * cos(a * 4.0)));
		float leaf = smoothstep(0.02, 0.0, length((f - vec2(0.16, -0.16)) * vec2(1.0, 2.6)) - 0.06);
		return max(petal, leaf * 0.7);
	} else if (pat < 1.5) {
		// damast: spegelvänd medaljong i diamantgaller, mjuka kanter (tryckt i två toner)
		vec2 c = q / vec2(0.26, 0.36);
		c.x += step(1.0, mod(floor(c.y), 2.0)) * 0.5;
		vec2 f = abs(fract(c) - 0.5) * 2.0;
		float body = smoothstep(0.08, 0.0, f.x * f.x * 1.6 + f.y * f.y * 0.9 - 0.42 + 0.1 * sin(f.y * 14.0) * f.x);
		float hole = smoothstep(0.05, 0.0, length(f - vec2(0.0, 0.25)) - 0.1);
		float curl = smoothstep(0.03, 0.0, abs(length(f - vec2(0.55, 0.62)) - 0.22)) * step(f.y, 0.85);
		return clamp(body - hole * 0.8 + curl * 0.8, 0.0, 1.0);
	} else if (pat < 2.5) {
		// rand: smala ränder med små blommor i varannan
		float u = fract(q.x / 0.18);
		float stripe = smoothstep(0.01, 0.0, abs(u - 0.5) - 0.035);
		vec2 f = vec2(fract(q.x / 0.18) - 0.0, fract(q.y / 0.14)) - vec2(0.0, 0.5);
		float fl = smoothstep(0.015, 0.0, length(vec2(f.x < 0.5 ? f.x : f.x - 1.0, f.y) * vec2(1.4, 1.0)) - 0.05);
		return max(stripe, fl);
	} else if (pat < 3.5) {
		// rankor: slingrande stjälkar uppåt med blad och blommor
		float col = floor(q.x / 0.22);
		float x = q.x - (col + 0.5) * 0.22 - 0.05 * sin(q.y * 9.0 + col * 2.0);
		float stem = smoothstep(0.008, 0.0, abs(x) - 0.006);
		vec2 lq = vec2(x, fract(q.y / 0.12) - 0.5);
		float side = sign(sin(floor(q.y / 0.12) * 3.1 + col));
		float leaf = smoothstep(0.01, 0.0, length((lq - vec2(0.035 * side, 0.0)) * vec2(1.0, 2.2)) - 0.03);
		float bloom = smoothstep(0.01, 0.0, length(vec2(x + 0.06 * side, fract(q.y / 0.36 + col * 0.3) - 0.5)) - 0.035) * 0.9;
		return max(max(stem, leaf), bloom);
	} else if (pat < 4.5) {
		// rutmönster: små romber med en prick
		vec2 c = q / 0.06;
		vec2 f = abs(fract(vec2(c.x + c.y, c.x - c.y) * 0.5) - 0.5);
		float line = smoothstep(0.03, 0.0, min(f.x, f.y) - 0.02);
		float dotp = smoothstep(0.02, 0.0, length(fract(c) - 0.5) - 0.08);
		return max(line * 0.7, dotp);
	}
	// medaljong (1880-tal): en oval pärlram av små prickar runt en liten blomkvist, mellan dem små rosetter
	vec2 c = q / vec2(0.19, 0.26);
	c.x += step(1.0, mod(floor(c.y), 2.0)) * 0.5;
	vec2 f = (fract(c) - 0.5) * vec2(1.0, 0.73);
	float rr = length(f);
	float ang = atan(f.y, f.x);
	// pärlorna: 22 prickar längs ovalen
	float k = (ang / 6.2831853) * 22.0;
	vec2 pd = vec2((fract(k) - 0.5) * 0.074, rr - 0.25);
	float pearls = smoothstep(0.011, 0.004, length(pd));
	// blomkvisten: fyra kronblad och två blad
	vec2 g = f * vec2(1.0, 1.35) + vec2(0.0, 0.01);
	float fa = atan(g.y, g.x);
	float bloom = smoothstep(0.012, 0.0, length(g) - (0.035 + 0.02 * cos(fa * 4.0)));
	float lf1 = smoothstep(0.01, 0.0, length((g - vec2(0.06, -0.05)) * vec2(1.0, 2.4)) - 0.035);
	float lf2 = smoothstep(0.01, 0.0, length((g - vec2(-0.06, -0.05)) * vec2(1.0, 2.4)) - 0.035);
	vec2 sq = fract(c + 0.5) - 0.5;
	float sa = atan(sq.y, sq.x);
	float rosette = smoothstep(0.012, 0.0, length(sq) - (0.025 + 0.012 * cos(sa * 6.0)));
	return max(max(pearls * 0.8, bloom), max(max(lf1, lf2) * 0.65, rosette * 0.55));
}

void fragment() {
	vec2 p = abs(wnrm.x) > 0.5 ? wpos.zy : (abs(wnrm.z) > 0.5 ? wpos.xy : wpos.xz);
	p += vec2(seed * 13.0, 0.0);
	float mode = info.x;
	// robust mot interpolationen (16 kan komma fram som 15.9999): heltalsdelen först, soten är resten
	float damp_q = floor((info.y + 0.5) * 0.5);
	float soot = clamp(info.y - 2.0 * damp_q, 0.0, 1.0);
	float damp = damp_q * 0.1;
	float decay = COLOR.a;
	float floor_y = levels.x;
	float ceil_y = levels.y;
	float above = wpos.y - floor_y;
	float below_ceil = ceil_y - wpos.y;
	vec3 paint = wpos.y < upper.a ? COLOR.rgb : upper.rgb;
	float rough = 0.88;
	float bump = 0.0;
	// kakel nertill
	if (mode > 1.5 && mode < 2.5 && wpos.y < upper.a) {
		// gammalt kakel: gulnad glasyr som skiftar från platta till platta, smutsiga fogar, krackelering,
		// kantstötta hörn, spruckna och bortfallna plattor (fästmassan syns), lite skeva plattor
		vec2 tc = p / 0.15;
		vec2 cell = floor(tc);
		vec2 t = fract(tc);
		float th = hash12(cell + 3.0);
		float th2 = hash12(cell + 11.0);
		float grout = 1.0 - smoothstep(0.035, 0.06, t.x) * smoothstep(0.035, 0.06, t.y) * smoothstep(0.035, 0.06, 1.0 - t.x) * smoothstep(0.035, 0.06, 1.0 - t.y);
		vec3 glaze = mix(vec3(0.8, 0.79, 0.72), vec3(0.74, 0.74, 0.7), th) * (0.92 + 0.1 * th2);
		// kaklets kulör från schemats "lower" (badrummets vita 0,9/0,9/0,88 ger det gamla vita; en skolkorridor grönt)
		glaze *= clamp(COLOR.rgb / vec3(0.787, 0.787, 0.745), vec3(0.0), vec3(1.3));
		glaze = mix(glaze, glaze * vec3(0.93, 0.88, 0.76), smoothstep(0.6, 0.9, fbm2(p * 0.8 + 2.0)) * decay);
		// smutsfilm över allt (tvål, kalk, damm i decennier), tätast nedåt och i fläckar; kalkränder uppifrån
		float film = 0.3 + 0.45 * fbm4(p * 1.3 + 8.0) + 0.25 * (1.0 - smoothstep(0.0, 1.0, above));
		glaze = mix(glaze, glaze * vec3(0.7, 0.66, 0.58), clamp(film, 0.0, 1.0) * (0.4 + 0.6 * decay));
		float lime = smoothstep(0.62, 0.85, fbm2(vec2(p.x * 7.0, p.y * 0.5) + 13.0)) * decay;
		glaze = mix(glaze, glaze * vec3(0.82, 0.8, 0.74), lime * 0.6);
		// krackelering i glasyren: fina sprickor i cellmönster
		vec2 cq = p * 38.0 + th * 9.0;
		float cr = abs(fract(cq.x + 0.3 * sin(cq.y * 1.7)) - 0.5) * abs(fract(cq.y + 0.3 * sin(cq.x * 1.3)) - 0.5);
		float craze = (1.0 - smoothstep(0.0, 0.012, cr)) * decay * step(0.5, th2) * 0.35;
		glaze *= 1.0 - craze;
		// kantstött hörn: grått gods syns
		vec2 ce = min(t, 1.0 - t);
		float chip = step(th2, 0.25 * decay) * (1.0 - smoothstep(0.08, 0.12, ce.x + ce.y + 0.05 * gnoise(p * 90.0)));
		// en spricka rakt över plattan
		float crack = 0.0;
		if (th < 0.12 * decay) {
			float ang = th2 * 6.28;
			vec2 dr = vec2(cos(ang), sin(ang));
			crack = 1.0 - smoothstep(0.0, 0.012, abs(dot(t - 0.5, vec2(-dr.y, dr.x)) + 0.03 * sin(dot(t, dr) * 20.0)));
		}
		// bortfallen platta: fästmassa med kamspår, mörkare, inte blank
		float gone = step(hash12(cell + 29.0), 0.05 * decay);
		vec3 mortar_c = vec3(0.46, 0.45, 0.41) * (0.8 + 0.25 * fbm2(p * 12.0));
		vec3 grout_c = mix(vec3(0.4, 0.38, 0.33), vec3(0.2, 0.18, 0.15), decay * 0.6 + 0.3 * fbm2(p * 3.0));
		vec3 adhesive = vec3(0.5, 0.49, 0.45) * (0.85 + 0.15 * sin(t.y * 60.0));
		paint = mix(glaze, vec3(0.55, 0.53, 0.5), chip);
		paint = mix(paint, grout_c, max(grout, crack * 0.8));
		paint = mix(paint, adhesive, gone);
		rough = mix(mix(0.18, 0.9, max(grout, chip)), 0.95, gone);
		// skeva plattor: små lutningar som får glansen att hoppa mellan plattorna
		bump = (th - 0.5) * 0.04 * (t.x - 0.5) + (th2 - 0.5) * 0.04 * (t.y - 0.5) - grout * 0.05 - gone * 0.08 - chip * 0.03;
	}
	// trähusens ytor: tapet, pärlspont, lockpanel, brädtak (förfall och stämning läggs på nedan som för alla)
	float M = floor(mode + 0.001);
	if (M > 4.5) {
		float pat = floor(fract(mode) * 10.0 + 0.5);
		bool dado_here = upper.a > floor_y + 0.05 && wpos.y < upper.a;
		vec2 q = p - vec2(seed * 13.0, floor_y);
		if (M < 5.5 && !dado_here) {
			// tapet i våder (53 cm), med skarvar där mönstret inte riktigt möts
			float strip = floor(q.x / 0.53);
			vec2 pq = q + vec2(0.0, (hash12(vec2(strip, seed)) - 0.5) * 0.012);
			float fig = paper_pattern(pq, pat);
			vec3 ground = upper.rgb;
			paint = mix(ground, COLOR.rgb, fig * 0.72);
			// trycket är ojämnt och papperet åldras: gulnar upptill, blekt i fläckar, skarven mörkare och lite lyft
			paint *= 0.94 + 0.08 * fbm2(q * 2.0 + 3.0);
			float seam = 1.0 - smoothstep(0.0, 0.003, abs(fract(q.x / 0.53) - 0.0) * 0.53);
			paint *= 1.0 - seam * 0.25;
			bump += seam * 0.15 + fig * 0.04;
			rough = 0.82;
		} else if (M < 6.5 || (M < 5.5 && dado_here)) {
			// pärlspont: 9 cm stående bräder med en pärla och en fog
			float u = q.x / 0.09;
			float f = fract(u);
			float groove = 1.0 - smoothstep(0.0, 0.05, min(f, 1.0 - f));
			float bead = smoothstep(0.2, 0.0, abs(f - 0.12)) * 0.5;
			vec3 col = dado_here ? COLOR.rgb : upper.rgb;
			if (M > 5.5) {
				col = dado_here ? COLOR.rgb : (upper.a > floor_y + 0.05 ? upper.rgb : COLOR.rgb);
			}
			paint = col * (0.96 + 0.06 * hash12(vec2(floor(u), seed))) * (1.0 - groove * 0.45);
			paint *= 0.97 + 0.05 * wood_grain(vec2(q.y, f * 0.09), floor(u)); // ådringen anas under färgen
			bump += bead - groove * 0.6;
			rough = 0.55; // linoljefärg, halvblank
		} else if (M < 7.5) {
			// stående lockpanel: breda bräder (19 cm) med smala lock (5 cm) över skarvarna, omålad och silvergrå
			float u = q.x / 0.24;
			float f = fract(u);
			float bid = floor(u);
			float lock_d = abs(f - 0.0) < 0.5 ? min(f, 1.0 - f) * 0.24 : 0.0;
			float on_lock = 1.0 - smoothstep(0.022, 0.028, lock_d);
			float gr = wood_grain(vec2(q.y, f * 0.24), bid + on_lock * 50.0);
			vec3 base = COLOR.rgb * (0.86 + 0.22 * hash12(vec2(bid, seed + on_lock)));
			// väderbitet: grått och silvrigt där solen och regnet tar, mörkt brunt i skydd under takfoten och nertill,
			// fårad yta med mörka sprickor längs ådringen, lav i fläckar nedtill
			float shelter = smoothstep(1.2, 0.0, below_ceil);
			vec3 dark_wood = vec3(0.26, 0.2, 0.15);
			paint = mix(base, base * vec3(0.78, 0.74, 0.7), gr * 0.5);
			paint = mix(paint, dark_wood, shelter * 0.55);
			paint = mix(paint, dark_wood * 0.8, smoothstep(0.7, 0.0, above) * 0.45);
			float check = smoothstep(0.82, 0.92, fbm2(vec2(q.x * 60.0, q.y * 2.0) + bid)) * (1.0 - on_lock);
			paint *= 1.0 - check * 0.35;
			float lichen = smoothstep(0.66, 0.8, fbm4(q * 1.6 + 5.0)) * smoothstep(1.6, 0.2, above);
			paint = mix(paint, vec3(0.5, 0.55, 0.42), lichen * 0.35);
			// locket kastar en skugglinje på brädan bredvid
			float shadow = smoothstep(0.035, 0.026, lock_d) * (1.0 - on_lock);
			paint *= 1.0 - shadow * 0.35;
			bump += on_lock * 0.9 + gr * 0.15 - check * 0.3;
			rough = 0.9;
			decay = 0.0;
		} else {
			// brädtak: 12 cm bräder med fog, vitmålat
			vec2 tq = abs(wnrm.y) > 0.5 ? wpos.xz : q;
			float u = (M > 8.5 ? tq.y : tq.x) / 0.12;
			float f = fract(u);
			float joint = 1.0 - smoothstep(0.0, 0.04, min(f, 1.0 - f));
			paint = upper.rgb * (0.97 + 0.05 * hash12(vec2(floor(u), seed))) * (1.0 - joint * 0.35);
			bump -= joint * 0.5;
			rough = 0.6;
		}
	}
	// bröstningslist
	if (mode < 0.5 && abs(wpos.y - upper.a) < 0.025) {
		paint *= 0.55;
	}
	vec3 c = paint;
	// fasad: granitsockel under bottenvåningen
	if (mode > 0.5 && mode < 1.5 && wpos.y < upper.a) {
		vec2 g = p / vec2(0.9, 0.42);
		g.x += step(1.0, mod(floor(g.y), 2.0)) * 0.37;
		vec2 gf = fract(g);
		float joint = 1.0 - step(0.025, gf.x) * step(0.05, gf.y);
		float speck = gnoise(p * 40.0);
		c = granite * (0.8 + 0.3 * hash12(floor(g))) * (0.85 + 0.3 * speck);
		c = mix(c, c * 0.5, joint);
		decay = 0.0;
		rough = 0.8;
	}
	// flagnande färg: lager under, puts, tegel
	// tunna, skarpa flagkanter: den fina bruskomponenten ger taggiga kanter, övergångarna är smala
	// skalan: flagor på decimeter, i klungor på metern (som på bilderna från Säter), inte stora öar
	float n = fbm4(p * 1.7) * 0.6 + fbm2(p * 6.5) * 0.3 + fbm2(p * 0.5 + 9.0) * 0.1;
	// fukten tar färgen först: under taket, kring bröstningslisten och nertill vid golvet
	float wet_zone = 0.07 * smoothstep(1.2, 0.0, below_ceil) + 0.05 * exp(-abs(wpos.y - upper.a) * 3.0) + 0.04 * smoothstep(0.6, 0.0, above);
	n += wet_zone * step(0.02, decay);
	// fasad: putsen släpper i stora klungor (där vatten runnit, vid sockeln, kring stuprör), inte jämnt överallt
	if (mode > 0.5 && mode < 1.5) {
		// fasadputsen är tjock: den släpper i större flak än innerväggarnas färg, och bara där vattnet tagit
		n = fbm4(p * 0.8) * 0.6 + fbm2(p * 3.2) * 0.3 + fbm2(p * 0.25 + 9.0) * 0.1 + wet_zone * step(0.02, decay);
		float cluster = fbm2(p * 0.16 + 5.0);
		n += (cluster - 0.5) * 0.5 + 0.08 * smoothstep(1.4, 0.0, above) - 0.035;
	}
	// på håll blir de fina kanterna (trasig flagkant, mörk rand, små tegelbitar) bara pixelbrus: tona ner dem
	float far_k = smoothstep(6.0, 16.0, length(wpos - CAMERA_POSITION_WORLD));
	float edge_n = (fbm2(p * 26.0) * 0.04 + gnoise(p * 70.0) * 0.014) * (1.0 - 0.85 * far_k);
	float n2 = fbm4(p * 1.7 + 17.0) * 0.6 + n * 0.4;
	// mörk oljefärg (isoleringsrummens blå) sitter bättre och kontrasten mot putsen är stor: färre flagor
	float plum = dot(paint, vec3(0.3, 0.55, 0.15));
	float t1 = 1.0 - decay * 0.62 + clamp(0.45 - plum, 0.0, 0.3) * 0.17;
	float t2 = 1.0 - decay * 0.45;
	float t3 = 1.0 - decay * ((mode > 0.5 && mode < 1.5) ? 0.5 : 0.3);
	float aa1 = max(0.002, fwidth(n + edge_n));
	float l1 = smoothstep(t1 - aa1, t1 + aa1, n + edge_n);
	float aa2 = max(0.002, fwidth(n2 + edge_n));
	float l2 = smoothstep(t2 - aa2, t2 + aa2, n2 + edge_n) * l1;
	float l3 = smoothstep(t3 - aa2, t3 + aa2, n2 + edge_n) * l2;
	if (mode < 2.5 || mode > 2.5) {
		vec3 under = (mode > 0.5 && mode < 1.5) ? plaster * 1.08 : under_paint;
		// det som syns under är aldrig rent: damm, fukt och smuts har legat där i årtionden
		vec3 under_dirty = mix(under, under * vec3(0.62, 0.6, 0.55), 0.35 + 0.3 * fbm2(p * 4.0));
		under_dirty = mix(under_dirty, paint * 1.25, 0.45); // äldre lager var ofta samma kulör
		c = mix(c, under_dirty * (0.85 + 0.2 * fbm2(p * 3.0)), l1 * (mode > 2.5 ? 0.0 : 1.0));
		// tak: inga ljusa prickar, i stället mörka fuktfläckar där färgen släppt
		vec3 l2c = mode > 2.5 ? c * vec3(0.7, 0.63, 0.52) : plaster * vec3(0.78, 0.76, 0.72) * (0.75 + 0.3 * fbm2(p * 9.0));
		c = mix(c, l2c, l2);
		float mortar;
		vec3 bc = brick_col(p, mortar);
		// teglet syns bara i klungor (där putsen släppt i större stycken), inte som strödda prickar
		float brick_zone = smoothstep(0.46, 0.62, fbm2(p * 0.32 + 9.0));
		c = mix(c, mix(bc, plaster * 0.8, 0.8 * far_k), l3 * brick_zone * step(0.45, decay) * (mode > 2.5 ? 0.0 : 1.0));
		// reliefen ur mjukare lager (färgskiktet är tunt: en skarp kant ger annars en svart tuschlinje)
		float sl1 = smoothstep(t1 - 0.03, t1 + 0.01, n + edge_n);
		float sl2 = smoothstep(t2 - 0.03, t2 + 0.01, n2 + edge_n) * sl1;
		float sl3 = smoothstep(t3 - 0.03, t3 + 0.01, n2 + edge_n) * sl2;
		bump = (sl1 * 0.3 + sl2 * 0.5 + sl3 * 0.6) * (mode > 2.5 ? 0.15 : 1.0);
		// mörk kant där färgen släppt
		float rim1 = smoothstep(t1 - 0.006, t1, n + edge_n) - smoothstep(t1 - 0.002, t1 + 0.002, n + edge_n);
		float rim2 = (smoothstep(t2 - 0.006, t2, n2 + edge_n) - smoothstep(t2 - 0.002, t2 + 0.002, n2 + edge_n)) * l1;
		float rim = (max(rim1, 0.0) * step(0.02, decay) + max(rim2, 0.0)) * (1.0 - far_k);
		c *= 1.0 - ((mode > 0.5 && mode < 1.5) ? 0.12 : 0.28) * clamp(rim, 0.0, 1.0);
		// färgen som släpper lyfter i kanten: en ljus läpp precis utanför skuggan
		float lift = smoothstep(t1 - 0.012, t1 - 0.006, n + edge_n) - smoothstep(t1 - 0.006, t1 - 0.003, n + edge_n);
		c += vec3(0.12) * max(lift, 0.0) * step(0.02, decay) * step(mode, 2.5) * (1.0 - far_k);
	}
	// frilagt tegel: putsen har fallit, rester av puts och färg upptill och i fläckar
	if (mode > 3.5 && mode < 4.5) {
		float mortar2;
		vec3 bc2 = brick_col(p, mortar2);
		// stora, oregelbundna hål i putsen, mest nertill och mitt på väggen; brusten putskant runt
		float hn = fbm4(p * 0.55 + 3.0) + edge_n * 1.5 - smoothstep(0.8, 0.0, below_ceil) * 0.25;
		float hole = smoothstep(0.545, 0.55, hn);
		float lip = smoothstep(0.52, 0.545, hn) - hole;
		c = mix(c, plaster * 0.75, lip);
		c = mix(c, bc2 * (0.8 + 0.25 * fbm2(p * 4.0)) * (1.0 - 0.3 * smoothstep(0.55, 0.62, hn)), hole);
		bump = mix(bump, 1.0 - mortar2 * 0.8, hole) + lip * 0.4;
		rough = mix(rough, 0.92, hole);
	}
	// den hela färgen är inte jämn: fläckig ton (blekt, smutsig, lagad med annan burk), hårfina sprickor i
	// putsen under färgen (slingrande, i klungor) och penseldrag som syns i strykljus
	if (mode < 0.5 || (mode > 3.5 && mode < 4.5) || (mode > 0.5 && mode < 1.5)) {
		float fac = (mode > 0.5 && mode < 1.5) ? 0.5 : 1.0;
		float intact = 1.0 - l1;
		c *= 1.0 + fac * ((fbm2(p * 0.9 + 40.0) - 0.5) * 0.26 + (fbm2(p * 4.5 + 41.0) - 0.5) * 0.1);
		// smutsigt grått dis i stora moln (händer, rök, damm som fastnat i den gamla färgen)
		c = mix(c, c * vec3(0.8, 0.77, 0.72), smoothstep(0.45, 0.75, fbm2(p * 0.55 + 44.0)) * 0.45 * fac * decay);
		float hz = smoothstep(0.42, 0.62, fbm2(p * 0.35 + 61.0)) * smoothstep(0.05, 0.3, decay);
		// putsen spricker i kantiga, förgrenade nät (cellkanter), inte i slingor; bara en del av kanterna har
		// spruckit upp (bruset släcker resten), så det blir lösa sprickor som grenar sig och tar slut
		// (bara där klungorna finns och nära: på avstånd syns de inte, och cellerna kostar)
		float hair = 0.0;
		float cam_d = length(wpos - CAMERA_POSITION_WORLD);
		if (hz * intact > 0.01 && cam_d < 14.0) {
			vec2 cw = p * 1.3 + vec2(fbm2(p * 2.0 + 62.0), fbm2(p * 2.0 + 63.0)) * 0.6;
			float open1 = smoothstep(0.45, 0.62, fbm2(p * 1.1 + 65.0));
			float hl = (1.0 - smoothstep(0.0, 0.012, crack_edge(cw))) * open1;
			float hl2 = 0.0;
			float open2 = smoothstep(0.5, 0.66, fbm2(p * 2.4 + 67.0));
			if (open2 > 0.0 && cam_d < 6.0) {
				hl2 = (1.0 - smoothstep(0.0, 0.018, crack_edge(p * 3.7 + vec2(fbm2(p * 5.0 + 64.0)) * 0.5 + 9.0))) * open2;
			}
			hair = max(hl, hl2 * 0.6) * hz * intact * (1.0 - smoothstep(9.0, 14.0, cam_d));
		}
		c *= 1.0 - 0.3 * hair * fac;
		bump -= hair * 0.25;
		bump += intact * fac * (gnoise(vec2(p.x * 5.0 + p.y * 1.5, p.y * 32.0)) - 0.5) * 0.04;
		// på nära håll: färgens yta (rollerns apelsinskal, sandkorn i putsen, damm som lagt sig i porerna)
		if (cam_d < 4.0) {
			float near_k = 1.0 - smoothstep(2.0, 4.0, cam_d);
			float st = gnoise(p * 95.0);
			float gr = gnoise(p * 260.0 + 7.0);
			bump += (st * 0.018 + gr * 0.008) * near_k * fac;
			c *= 1.0 + ((st - 0.5) * 0.05 + (gnoise(p * 23.0 + 5.0) - 0.5) * 0.08 - smoothstep(0.7, 0.9, gr) * 0.06) * near_k;
		}
		rough = clamp(rough + (fbm2(p * 2.2 + 70.0) - 0.5) * 0.16 * fac, 0.05, 1.0);
	}
	// smuts nertill, fuktränder uppifrån, mögel i hörn
	float grime = (1.0 - smoothstep(0.0, 0.5 + 0.4 * fbm2(p * 2.0), above)) * 0.35;
	float streak = smoothstep(0.55, 0.8, fbm2(vec2(p.x * 2.6, p.y * 0.18))) * smoothstep(1.8, 0.0, below_ceil) * decay;
	float stain = smoothstep(0.62, 0.7, fbm4(p * 0.45 + 31.0)) * decay;
	float stain_ring_k = smoothstep(2.2, 0.4, below_ceil);
	float stain_ring = smoothstep(0.6, 0.62, fbm4(p * 0.45 + 31.0)) - smoothstep(0.62, 0.64, fbm4(p * 0.45 + 31.0));
	c *= 1.0 - grime;
	c = mix(c, c * vec3(0.72, 0.62, 0.45), streak * 0.6);
	c = mix(c, c * vec3(0.82, 0.74, 0.58), stain * 0.6);
	c *= 1.0 - stain_ring * 0.1 * decay * stain_ring_k;
	// fasaden: vittring som syns även på håll (stora fläckar, regnränder från taket och fönsterblecken,
	// alger och stänk nedtill, mörkare i hörn); allt på meterskala så att det inte jämnas ut på avstånd
	if (mode > 0.5 && mode < 1.5) {
		float big = fbm4(p * 0.11 + 2.0);
		c *= 0.74 + 0.3 * big;
		// en grå smutshinna över allt (avgaser, sot från bränderna, alger): färgen är aldrig ren
		c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.95, 0.92, 0.86), 0.28 + 0.2 * big);
		// regnränder: glesa, där vatten runnit från takfoten och våningsbanden; olika långa, smala i kanten och
		// bredare uppe, och en svag allmän nedsmutsning uppifrån (inte jämna ränder som på en panel)
		float coln = fbm2(vec2(p.x * 1.1, 3.0 + seed));
		float colm = smoothstep(0.52, 0.72, coln);
		float thin = smoothstep(0.3, 0.7, fbm2(vec2(p.x * 6.0, p.y * 0.12 + 4.0)) + 0.15 * smoothstep(0.6, 0.0, below_ceil));
		float rlen = 0.5 + 2.4 * fbm2(vec2(p.x * 0.8, 8.0 + seed));
		float fall = smoothstep(rlen, 0.0, below_ceil);
		float rain = colm * thin * fall * (0.7 + 0.3 * fbm2(p * 2.2)) + 0.22 * smoothstep(2.2, 0.0, below_ceil) * fbm2(p * 0.7 + 3.0);
		c = mix(c, c * vec3(0.55, 0.52, 0.46), clamp(rain, 0.0, 1.0) * 0.7);
		float splash = smoothstep(1.4, 0.0, wpos.y - (floor_y + 1.5)) * (0.5 + 0.5 * fbm2(p * 1.3));
		c = mix(c, vec3(0.2, 0.23, 0.16), splash * 0.55);
		float algae = smoothstep(0.62, 0.8, fbm4(p * 0.6 + 21.0)) * (0.4 + 0.6 * smoothstep(2.5, 0.0, below_ceil));
		c = mix(c, c * vec3(0.55, 0.65, 0.45), algae * 0.6);
	}
	// inomhus: mörkare upptill vid taket (damm och sot från årtionden av lampor och rök, spindelväv i
	// hörnet), och skrapmärken i möbelhöjd där sängar, stolar och vagnar har nött mot väggen
	if (mode < 0.5 || (mode > 3.5 && mode < 7.0)) {
		float top = 1.0 - smoothstep(0.0, 0.45 + 0.3 * fbm2(p * 1.4 + 3.0), below_ceil);
		c *= 1.0 - top * (0.18 + 0.2 * decay);
		float sh = 0.42 + 0.35 * fbm2(vec2(p.x * 0.25, 7.0));
		float band = 1.0 - smoothstep(0.0, 0.035 + 0.03 * gnoise(p * 9.0), abs(above - sh));
		float runs = smoothstep(0.55, 0.7, fbm2(vec2(p.x * 1.2, 3.0)));
		float scuff = band * runs * (0.4 + 0.6 * gnoise(vec2(p.x * 40.0, above * 6.0)));
		c = mix(c, c * vec3(0.55, 0.52, 0.48), scuff * (0.35 + 0.4 * decay));
		// även en hel vägg är aldrig jämn: färgen har mattats ojämnt (fönsterljus, värme från elementen), och
		// den har bättringsmålats i fläckar med en kulör som inte riktigt matchar (rektangulära, penselkanter);
		// gråa avtryck där händer tagit stöd i axelhöjd (gång och trappa), tätare nära hörnen
		if (mode < 0.5) {
			float lo_f = fbm2(p * 0.32 + 81.0);
			c *= 0.9 + 0.13 * lo_f;
			vec2 tcell = floor(p / vec2(1.3, 0.9) + vec2(0.0, 0.37));
			float th = hash12(tcell + 91.0);
			if (th < 0.22) {
				vec2 tf = fract(p / vec2(1.3, 0.9) + vec2(0.0, 0.37));
				vec2 lo = vec2(0.1, 0.12) + 0.2 * vec2(hash12(tcell + 3.0), hash12(tcell + 5.0));
				vec2 hi = vec2(0.9, 0.88) - 0.2 * vec2(hash12(tcell + 7.0), hash12(tcell + 9.0));
				float brush = (fbm2(vec2(p.x * 3.0, p.y * 18.0) + tcell) - 0.5) * 0.06;
				float inside = step(lo.x + brush, tf.x) * step(tf.x, hi.x - brush) * step(lo.y + brush, tf.y) * step(tf.y, hi.y + brush);
				vec3 tint = vec3(1.0) + (vec3(hash12(tcell + 11.0), hash12(tcell + 13.0), hash12(tcell + 17.0)) - 0.5) * 0.12 + 0.06;
				c = mix(c, c * tint, inside * 0.85 * (1.0 - far_k * 0.5));
			}
			float hand_h = 1.0 + 0.35 * fbm2(vec2(p.x * 0.5, 2.0));
			float hb = 1.0 - smoothstep(0.0, 0.25, abs(above - hand_h));
			float smear = smoothstep(0.55, 0.8, fbm2(p * vec2(3.0, 5.0) + 33.0)) * hb;
			c = mix(c, c * vec3(0.72, 0.7, 0.66), smear * 0.5);
		}
	}
	// fukt (källare): vattnet stiger i väggen nedifrån. Under fuktranden mörkt och lite grönt, i överkanten en vit
	// saltrand (utfällningar där vattnet dunstar), och rostränder som runnit från rören och skruvarna i taket
	if (damp > 0.01 && mode != 1.0) {
		float hl = floor_y + (0.55 + 0.5 * fbm2(vec2(p.x * 0.35, 3.0)) + 0.12 * fbm2(vec2(p.x * 2.2, 5.0))) * (0.6 + 0.7 * damp);
		float below = 1.0 - smoothstep(hl - 0.06, hl + 0.01, wpos.y);
		float wetness = below * (0.6 + 0.4 * smoothstep(hl, floor_y, wpos.y));
		c = mix(c, c * vec3(0.42, 0.44, 0.37), wetness * damp * 0.9);
		// vattenfläckar från läckor ovanifrån: stora, brungula, med mörkare torkränder, över hela väggen
		float wsn = fbm4(p * vec2(0.5, 0.3) + 13.0) + 0.25 * smoothstep(1.5, 0.0, below_ceil);
		float wst = smoothstep(0.55, 0.66, wsn);
		float wring = smoothstep(0.53, 0.56, wsn) - smoothstep(0.56, 0.6, wsn);
		c = mix(c, c * vec3(0.72, 0.64, 0.5), wst * damp * 0.7);
		c *= 1.0 - wring * damp * 0.3;
		// smutsen samlas i ytan: ojämn, fläckig, aldrig nymålad
		c *= 0.82 + 0.25 * fbm2(p * 1.1 + 8.0);
		rough = mix(rough, 0.45, wetness * damp * smoothstep(hl, floor_y, wpos.y));
		// saltranden: smal, ojämn, krispig
		// skarp nedåt (där vattnet står), luddig uppåt (saltet kryper), bruten i stycken, aldrig jämn
		float dy = wpos.y - hl;
		float tide = smoothstep(-0.015, 0.0, dy) * (1.0 - smoothstep(0.0, 0.03 + 0.09 * fbm2(p * 4.0), dy));
		tide *= smoothstep(0.42, 0.68, fbm2(p * 1.4 + 4.0)) * (0.5 + 0.5 * fbm2(p * 22.0));
		c = mix(c, vec3(0.74, 0.73, 0.69) * (0.9 + 0.15 * fbm2(p * 18.0)), tide * damp * 0.5);
		bump += tide * damp * 0.3;
		// rost som runnit uppifrån: smala, orangebruna, ljusnar nedåt
		float rx = fbm2(vec2(p.x * 5.0, 11.0));
		float rlen = 0.25 + 1.3 * fbm2(vec2(p.x * 5.0, 2.0));
		float rust = smoothstep(0.7, 0.75, rx) * smoothstep(rlen, 0.0, below_ceil) * (0.6 + 0.4 * fbm2(vec2(p.x * 14.0, p.y * 0.8)));
		c = mix(c, vec3(0.36, 0.17, 0.07) * (0.85 + 0.3 * fbm2(p * 9.0)), rust * damp * 0.6);
		// svart mögel i fläckar i den fuktiga zonen
		float mz = smoothstep(0.6, 0.78, fbm4(p * 1.6 + 2.0)) * below;
		c = mix(c, vec3(0.06, 0.07, 0.05), mz * damp * 0.55);
	}
	float mold = smoothstep(0.7, 0.85, fbm4(p * 2.3 + 7.0)) * (1.0 - smoothstep(0.0, 1.2, above)) * decay;
	c = mix(c, vec3(0.08, 0.1, 0.06), mold * 0.7);
	// sot från branden: underifrån och uppåt, fläckigt
	float s = soot * smoothstep(0.25, 0.75, fbm4(p * 0.7 + 50.0) + (wpos.y - floor_y) * 0.12);
	c = mix(c, vec3(0.03, 0.028, 0.025), clamp(s, 0.0, 1.0));
	// innertak: mörkare än väggarna (ljuset kommer från sidan, taket ligger i skugga och har sot och damm)
	c *= 1.0 - 0.42 * smoothstep(0.3, 0.8, -wnrm.y);
	c = mood_surface(c, wpos, rough);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
	// enkel relief ur förfallsnivåerna
	vec2 dh = vec2(dFdx(bump), dFdy(bump)) * 1.6;
	NORMAL_MAP = vec3(0.5 - dh.x, 0.5 + dh.y, 1.0); // xy runt 0.5 = plant (normaliseras inte: det lutar normalen)
	NORMAL_MAP_DEPTH = 1.0;
}
