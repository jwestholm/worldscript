shader_type spatial;
// Stadshusens fasad (kinden osm_buildings). UV = (meter längs väggen, meter upp), UV2 = (husets frö, våningshöjd).
// UV2.x = frö (0–996) + 1000 * takfotens höjd i dm (gesimsen under takfoten).
// COLOR.rgb = väggens färg, COLOR.a = (stil + 16 * butiksplan) / 64. Stilar: 0 puts (innerstad), 1 tegel (flerbostadshus),
// 2 träpanel (villa, radhus), 3 plåt (industri, hall), 4 glas (kontor, torn), 5 monumental (kyrka, offentligt),
// 6 betong/skivor (miljonprogram). En kväll lyser en del fönster varmt.
render_mode cull_back;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform float lit_share = 0.3;
uniform float lit_strength = 1.6;
// motorns skymning under en tur (0 = som världen byggdes, 1 = mörkt): fler fönster tänds, ett i taget
global uniform float world_dusk;

varying flat vec2 sd;
varying flat float sty;
varying vec3 wn;
varying vec3 wpos;
varying flat float eave;

void vertex() {
	sd = vec2(mod(UV2.x, 1000.0), UV2.y);
	eave = floor(UV2.x / 1000.0) * 0.1;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sty = COLOR.a * 64.0;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

float h2(vec2 p) { return hash12(p + 0.37); }

void fragment() {
	// pixelns storlek i meter på väggen: fina mönster tonar mot sitt medelvärde när de blir mindre än en pixel
	float px = max(length(fwidth(UV)), 0.0001);
	float fine_fade = smoothstep(0.012, 0.045, px);
	float win_fade = smoothstep(0.35, 1.0, px);
	float st = floor(sty + 0.5);
	float shop = step(15.5, st);
	st = st - 16.0 * shop;
	vec3 base = COLOR.rgb;
	float fh = max(sd.y, 2.4);
	float seed = sd.x;
	// fönsterrutnät: bredd per stil
	float pitch = st < 0.5 ? 3.3 : (st < 1.5 ? 3.6 : (st < 2.5 ? 4.2 : (st < 3.5 ? 7.0 : (st < 4.5 ? 1.6 : (st < 5.5 ? 4.5 : 3.0)))));
	pitch *= 0.9 + 0.25 * h2(vec2(seed, 1.0));
	vec2 cell = vec2(UV.x / pitch, UV.y / fh);
	vec2 id = floor(cell);
	vec2 f = fract(cell);
	float ground = 1.0 - step(fh, UV.y);
	float hw = st < 0.5 ? 0.22 : (st < 1.5 ? 0.3 : (st < 2.5 ? 0.17 : (st < 3.5 ? 0.3 : (st < 4.5 ? 0.46 : (st < 5.5 ? 0.12 : 0.33)))));
	float y0 = st < 3.5 ? 0.3 : (st < 4.5 ? 0.04 : 0.2);
	float y1 = st < 3.5 ? 0.82 : (st < 4.5 ? 0.96 : 0.9);
	if (st > 2.5 && st < 3.5) {
		// hall: ett band högt upp, inga fönster nere
		y0 = 0.62; y1 = 0.85;
	}
	float win = step(abs(f.x - 0.5), hw) * step(y0, f.y) * step(f.y, y1);
	// monumentalt: höga rundbågar
	if (st > 4.5 && st < 5.5) {
		vec2 q = vec2((f.x - 0.5) / hw, (f.y - 0.2) / 0.62);
		float arch = step(q.y, 0.75) + step(length(vec2(q.x, (q.y - 0.75) * 2.6)), 1.0) * step(0.75, q.y);
		win = step(abs(q.x), 1.0) * step(0.0, q.y) * min(arch, 1.0);
	}
	// sockel; ibland blinda fält (trapphus, gavel)
	float plinth = 1.0 - step(0.55, UV.y);
	win *= 1.0 - plinth;
	win *= step(0.1, h2(id + seed * 0.37));
	// butiksplan i innerstaden: stora skyltfönster, mörk list ovanför
	if (shop > 0.5 && ground > 0.5) {
		float sf = step(abs(f.x - 0.5), 0.42) * step(0.12, UV.y / fh) * step(UV.y / fh, 0.78);
		win = sf;
	}
	// fönstret sitter in i väggen: glaset ses genom smygen, förskjutet efter blickens vinkel (parallax).
	// Utanför glaset i öppningen syns smygen: överkanten i skugga, bleck nertill, sidorna halvmörka.
	float depth_m = st < 0.5 ? 0.24 : (st < 1.5 ? 0.2 : (st < 2.5 ? 0.08 : (st < 3.5 ? 0.06 : (st < 4.5 ? 0.0 : (st < 5.5 ? 0.38 : 0.14)))));
	if (shop > 0.5 && ground > 0.5) {
		depth_m = 0.12;
	}
	vec3 nw = normalize(wn);
	vec3 tw = vec3(-nw.z, 0.0, nw.x);
	vec3 vw = normalize(CAMERA_POSITION_WORLD - wpos);
	float vn = max(dot(vw, nw), 0.12);
	vec2 off = -vec2(dot(vw, tw), vw.y) / vn * depth_m;
	vec2 fg = f + off / vec2(pitch, fh);
	float near_f = 1.0 - smoothstep(0.06, 0.22, px);
	float in_glass = step(abs(fg.x - 0.5), hw) * step(y0, fg.y) * step(fg.y, y1);
	if (shop > 0.5 && ground > 0.5) {
		in_glass = step(abs(fg.x - 0.5), 0.42) * step(0.12, fg.y) * step(fg.y, 0.78);
	}
	float reveal = win * (1.0 - in_glass) * near_f * step(0.001, depth_m);
	float rv_shade = fg.y > y1 ? 0.42 : (fg.y < y0 ? 0.95 : 0.66);
	vec3 wall = base;
	float n = fbm2(UV * 0.35 + seed);
	if (st < 0.5) {
		// puts: list mellan våningarna, mjuk fläckighet
		float band = smoothstep(0.03, 0.0, abs(f.y - 0.98)) * 0.12;
		wall = base * (0.9 + 0.14 * n) + band;
	} else if (st < 1.5) {
		// tegel: förband och fogar
		vec2 bq = vec2(UV.x / 0.25, UV.y / 0.075);
		bq.x += 0.5 * mod(floor(bq.y), 2.0);
		vec2 bf = fract(bq);
		float joint = max(step(0.88, bf.x), step(0.82, bf.y));
		float var_b = h2(floor(bq)) * 0.16;
		wall = mix(base * (0.86 + var_b), vec3(0.62, 0.6, 0.56), joint * 0.55);
		wall = mix(wall, mix(base * 0.94, vec3(0.62, 0.6, 0.56), 0.13), fine_fade);
		// balkonger: mörkare nischer i vissa fönsterkolumner, plattor vid golven
		float balc = step(0.6, h2(vec2(id.x, seed))) * (1.0 - ground);
		float slab = step(abs(f.y - 0.02), 0.03) * balc * step(abs(f.x - 0.5), 0.45);
		wall = mix(wall, wall * 0.55, balc * step(abs(f.x - 0.5), 0.45) * step(0.05, f.y) * step(f.y, 0.3));
		wall = mix(wall, vec3(0.75, 0.74, 0.7), slab);
	} else if (st < 2.5) {
		// träpanel: stående bräder, skarvar
		float bd = fract(UV.x / 0.14);
		wall = base * (0.9 + 0.1 * n) * (1.0 - 0.18 * mix(step(0.9, bd), 0.1, fine_fade));
	} else if (st < 3.5) {
		// korrugerad plåt
		wall = base * (0.82 + 0.18 * mix(0.5 + 0.5 * sin(UV.x * 37.0), 0.5, fine_fade)) * (0.92 + 0.1 * n);
	} else if (st < 4.5) {
		// glas: mörka rutor med ljusa profiler
		wall = base * 0.85;
	} else if (st < 5.5) {
		wall = base * (0.88 + 0.16 * n);
	} else {
		// betongskivor med fogar
		float pj = max(step(0.97, fract(UV.x / 2.4)), step(0.97, fract(UV.y / (fh * 0.5))));
		wall = base * (0.9 + 0.12 * n) * (1.0 - 0.25 * pj);
	}
	// fönsterfoder i ljust (inte glas, plåt)
	float frame = 0.0;
	if (st < 2.5 || st > 4.5) {
		float fwx = max(0.035, px * 1.1 / pitch);
		float fwy = max(0.028, px * 1.1 / fh);
		float wf = step(abs(f.x - 0.5), hw + fwx) * step(y0 - fwy, f.y) * step(f.y, y1 + fwy) * (1.0 - plinth) * step(0.1, h2(id + seed * 0.37));
		frame = wf * (1.0 - win) * (1.0 - smoothstep(0.1, 0.3, px));
	}
	wall = mix(wall, base * 0.5 + vec3(0.32), frame * 0.8);
	// fönsterbleck under fönstren (ljus plåt/sten), syns på medelavstånd
	if (st < 2.5 || st > 4.5) {
		float sill = step(abs(f.y - (y0 - 0.035)), 0.022) * step(abs(f.x - 0.5), hw + 0.05) * (1.0 - plinth) * step(0.1, h2(id + seed * 0.37));
		sill *= (1.0 - ground * shop) * (1.0 - smoothstep(0.12, 0.35, px));
		wall = mix(wall, vec3(0.78, 0.77, 0.74), sill * 0.85);
	}
	wall = mix(wall, wall * 0.55, plinth);
	// gesims under takfoten (puts, monumentalt): ljus list med skuggrand under, tunnare på håll
	if ((st < 0.5 || (st > 4.5 && st < 5.5)) && eave > 4.0) {
		float te = eave - UV.y;
		float corn = step(0.0, te) * step(te, 0.55);
		float shad = step(0.55, te) * step(te, 0.75);
		wall = mix(wall, base * 0.6 + vec3(0.3), corn * 0.8);
		wall = mix(wall, wall * 0.5, shad * (1.0 - fine_fade * 0.6));
		win *= 1.0 - step(te, 0.8) * step(0.0, te);
	}
	wall *= mix(0.8, 1.0, smoothstep(0.0, 2.5, UV.y)); // smuts nertill
	// glaset speglar himlen lite (uppåt ljusare), rutor i olika toner
	float share = max(lit_share, mix(0.0, 0.42, world_dusk));
	float strength = max(lit_strength, 2.8 * smoothstep(0.0, 0.5, world_dusk));
	float lit = step(1.0 - share, h2(id * 1.7 + seed * 1.31));
	vec3 warm = mix(vec3(1.0, 0.7, 0.4), vec3(0.95, 0.88, 0.75), h2(id + 9.0));
	vec3 glass = mix(vec3(0.05, 0.06, 0.075), vec3(0.2, 0.26, 0.32), 0.35 + 0.4 * h2(id + 3.3));
	if (st > 3.5 && st < 4.5) {
		glass = mix(vec3(0.05, 0.09, 0.14), vec3(0.15, 0.23, 0.31), f.y);
		lit *= step(0.4, h2(id * 0.3 + 2.0));
	}
	// glaset: himlen speglas mer i flack vinkel och uppåt i rutan; gardiner i en del fönster
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	glass += vec3(0.42, 0.5, 0.6) * (0.1 + 0.42 * fres) * (0.6 + 0.4 * f.y) * (st > 3.5 && st < 4.5 ? 0.55 : 1.0);
	float wx = (f.x - 0.5) / max(hw, 0.01);
	float curt = step(0.55, h2(id * 2.3 + seed)) * step(0.55, abs(wx)) * step(st, 2.5) * (1.0 - shop * ground);
	glass = mix(glass, mix(vec3(0.85, 0.8, 0.7), vec3(0.6, 0.25, 0.2), step(0.8, h2(id + 7.7))) * 0.75, curt * (1.0 - fine_fade));
	float mull = 0.0;
	if (st < 2.5) {
		mull = step(abs(mix(f.x, fg.x, near_f) - 0.5), 0.014) * win; // mittpost
		mull = max(mull, step(abs(mix(f.y, fg.y, near_f) - mix(y0, y1, 0.68)), 0.012) * win * step(st, 0.5)); // tvärpost
	}
	// skyltfönster: mörka aluminiumprofiler (poster var 1,2–1,8 m, överljus), mörkare inre, varor och hyllor
	float shop_prof = 0.0;
	if (shop > 0.5 && ground > 0.5) {
		float sp = 1.2 + 0.6 * h2(vec2(id.x, seed + 5.0));
		float gx = UV.x + off.x * near_f;
		float gy = fg.y;
		shop_prof = max(step(fract(gx / sp), 0.05 / sp), step(abs(gy - 0.66), 0.018));
		shop_prof = max(shop_prof, step(abs(gy - 0.13), 0.02));
		shop_prof *= win * (1.0 - smoothstep(0.08, 0.25, px));
		float shelf = step(0.5, fract(gy * 9.0)) * step(gy, 0.6) * step(0.2, gy);
		glass = mix(glass * 0.55, glass * 0.55 + vec3(0.07, 0.05, 0.04) * h2(floor(vec2(gx * 2.0, gy * 9.0))), shelf * near_f);
	}
	// glaset skuggas av smygens överkant: mörkare upptill i rutan nära
	glass *= mix(1.0, 0.55 + 0.45 * smoothstep(y1, y1 - 0.25, fg.y), near_f * step(0.001, depth_m));
	// på avstånd: fönstren blir en jämn ton (andelen glas i rutnätet), inget flimmer
	float cover = 2.0 * hw * (y1 - y0) * 0.9 * (1.0 - plinth);
	float winv = mix(win * (1.0 - mull * (1.0 - smoothstep(0.005, 0.02, px))), cover, win_fade);
	lit = mix(lit, share * 0.6, win_fade);
	vec3 rv_col = (st < 1.5 ? base * 0.9 + vec3(0.08) : base) * rv_shade;
	winv *= 1.0 - shop_prof;
	wall = mix(wall, vec3(0.08, 0.085, 0.09), shop_prof);
	ALBEDO = mix(mix(wall, glass, winv), rv_col, reveal);
	// glaset: blankt nog att solens blänk blir smal (0,32 gav en vit ruta när solen stod bakom kameran)
	ROUGHNESS = mix(0.88, st > 3.5 && st < 4.5 ? 0.08 : 0.14, winv);
	METALLIC = mix(st > 2.5 && st < 3.5 ? 0.35 : 0.0, 0.2, winv);
	SPECULAR = mix(0.3, 0.55, winv);
	float shop_glow = shop * ground * win * 0.9 * (0.18 + 0.82 * smoothstep(0.0, 0.6, world_dusk)); // butikerna lyser mest i skymningen
	EMISSION = warm * strength * (lit * winv * (0.55 + 0.45 * h2(id + 4.0)) + shop_glow) * (1.0 - reveal);
	ROUGHNESS = mix(ROUGHNESS, 0.9, reveal);
	SPECULAR = mix(SPECULAR, 0.3, reveal);
}
