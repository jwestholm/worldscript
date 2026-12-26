shader_type spatial;
// Målad dörr/karm i ett övergivet hus. Trä (steel = 0): ådring och penseldrag syns genom färgen, flagor visar
// grått grundmålat eller mörkt trä. Plåt (steel = 1): bucklor, apelsinskal i lacken, rost i flagorna och i
// rinnränder, repor ner i metallen. Båda: smuts nedtill, sparkmärken, nött och fett kring handtaget, repor och
// slag (damage). Allt i objektrymd (följer bladet), ytan får relief via bump (derivator), så att ljuset från
// lampan glider över ojämnheterna. Vertexfärg = färgen. Per dörr: instance uniforms.
render_mode cull_back;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform float rough = 0.8;
instance uniform float seed = 0.0;
instance uniform float decay = 0.7;
instance uniform float steel = 0.0;
instance uniform float damage = 0.3;
instance uniform vec2 handle = vec2(-9.0, 1.05);
varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

float h1(float x) { return fract(sin(x * 91.17 + seed * 13.7) * 43758.5453); }

// cellbrus (Worley): x = avstånd till närmaste cellpunkt, y = till näst närmaste, z = cellens slumptal
vec3 cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash12(i + g + seed), hash12(i + g + 17.3 + seed));
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; id = hash12(i + g + 5.1); }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec3(d1, d2, id);
}

// en repa: tunn linje i riktning a genom punkten c, längd len
float scratch(vec2 q, vec2 c, float a, float len, float w) {
	vec2 d = vec2(cos(a), sin(a));
	vec2 r = q - c;
	float t = dot(r, d);
	float off = abs(dot(r, vec2(-d.y, d.x)) + sin(t * 23.0) * 0.002);
	return (1.0 - smoothstep(w * 0.4, w, off)) * (1.0 - smoothstep(len * 0.8, len, abs(t)));
}

void fragment() {
	vec3 an = abs(ln);
	// ytans plan (bladets framsida/baksida: xy; kanter: zy eller xz)
	vec2 q = an.z > 0.5 ? lp.xy : (an.x > 0.5 ? lp.zy : lp.xz);
	vec2 qs = q + vec2(seed * 3.17, seed * 1.31);
	vec3 c = COLOR.rgb;
	float st = steel;

	// --- relief ---
	float warp = fbm2(vec2(qs.x * 2.5, qs.y * 0.35)) - 0.5;
	float rings = sin(qs.x * 95.0 + warp * 14.0) * 0.5 + 0.5;
	float fibres = gnoise(vec2(qs.x * 260.0, qs.y * 7.0));
	float grain = rings * 0.65 + fibres * 0.35;
	float brush = gnoise(vec2(qs.x * 70.0, qs.y * 2.5)) * 0.6 + gnoise(vec2(qs.x * 180.0, qs.y * 5.0)) * 0.4;
	float dents = fbm4(qs * 2.6 + 7.0);
	float orange = gnoise(qs * 120.0);
	float h = mix(grain * 0.5 + brush * 0.35, dents * 1.2 + orange * 0.12, st);
	// slag och bucklor (fler med damage): mjuka gropar
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		vec2 p = vec2(h1(fi) * 0.8 - 0.4, 0.25 + h1(fi + 9.0) * 1.6);
		float rr = 0.03 + h1(fi + 3.0) * 0.07;
		float on = step(h1(fi + 5.0), damage);
		h -= on * (1.0 - smoothstep(0.0, rr, length(q - p))) * (0.6 + st);
	}

	// --- färgen: krackelerad (alligatorsprickor), flagor lossnar cell för cell där fläckar av ålder sitter ---
	float n = fbm4(qs * 2.2);
	vec2 qw = qs + (vec2(fbm2(qs * 6.0), fbm2(qs * 6.0 + 5.0)) - 0.5) * 0.08;
	vec3 cl = cells(qw * mix(vec2(16.0, 9.0), vec2(22.0, 22.0), st));
	float edge = cl.y - cl.x;
	float pn = n + (gnoise(qs * 7.0) - 0.5) * 0.25;
	float thr = 0.8 - decay * 0.24;
	float patch = smoothstep(thr, thr + 0.1, pn);
	float rim = patch * (1.0 - smoothstep(0.85, 1.0, patch)); // randen kring en flagnad yta
	// sprickor bara i randzonen och i fläckar av krackelering, inte som ett kakel över allt
	float craz = smoothstep(0.6, 0.8, fbm2(qs * 3.0 + 7.0)) * decay;
	float crack = (1.0 - smoothstep(0.0, 0.035, edge)) * clamp(rim * 1.6 + craz * 0.6, 0.0, 1.0) * (1.0 - patch * step(0.9, patch)) * (1.0 - st * 0.5);
	// inne i en flagnad yta är allt borta; i randen släpper flagor cell för cell (oregelbunden kant)
	float peel = max(step(0.97, patch), step(cl.z, (patch - 0.15) * 1.2) * smoothstep(0.02, 0.05, edge + 0.015 + patch * 0.03));
	float lift = step(cl.z, patch * 1.3) * (1.0 - peel) * step(0.05, patch); // på väg att släppa: ljusare kant
	// lagren under: äldre färg (ett ljusare lager), grundfärg, trä eller metall/rost
	vec3 wood = mix(vec3(0.2, 0.16, 0.12), vec3(0.32, 0.26, 0.19), grain); // gammalt, grånat trä
	vec3 older = mix(vec3(0.72, 0.74, 0.66), vec3(0.62, 0.68, 0.6), step(0.5, hash12(vec2(seed, 3.0))));
	vec3 rustc = mix(vec3(0.2, 0.1, 0.05), vec3(0.34, 0.17, 0.08), gnoise(qs * 30.0) * 0.7 + fbm2(qs * 4.0) * 0.3);
	vec3 metalc = vec3(0.36, 0.36, 0.37);
	float deep = smoothstep(0.45, 0.75, gnoise(qs * 4.0 + 2.0) + patch * 0.3);
	vec3 under = mix(mix(older, wood, deep), mix(mix(metalc, rustc, 0.6), rustc, deep), st);
	// penseldrag och ådring syns genom färgen (trä); apelsinskal på plåt
	c *= mix(0.96 + 0.035 * grain + 0.04 * brush, 0.97 + 0.05 * orange, st);
	c = mix(c, c * 1.06 + 0.02, lift * 0.4);
	c = mix(c, c * 0.45, crack);
	c = mix(c, under, peel);
	h += lift * 0.25 - crack * 0.5 - peel * 0.4;
	// rost på plåt: blåsor under färgen och rinnränder nedåt från dem och från underkanten
	float bl = cells(qs * 6.0 + 3.0).x;
	float blist = st * step(hash12(floor(qs * 6.0 + 3.0) + seed), decay * 0.25) * (1.0 - smoothstep(0.05, 0.22, bl));
	float run = st * decay * smoothstep(0.55, 0.9, gnoise(vec2(qs.x * 16.0, 1.3))) * smoothstep(0.3, 1.0, gnoise(vec2(qs.x * 16.0, qs.y * 1.2)));
	c = mix(c, rustc, clamp(blist + run * 0.6 + st * (1.0 - smoothstep(0.0, 0.25, lp.y)) * decay * 0.7, 0.0, 1.0));
	h += blist * 0.6;
	// repor (fler med damage): ljusa genom färgen, på plåt blanka ner i metallen
	float sc = 0.0;
	for (int k = 0; k < 7; k++) {
		float fk = float(k);
		if (h1(fk + 20.0) > damage * 0.9 + 0.15) continue;
		vec2 cc = vec2(h1(fk + 30.0) * 0.8 - 0.4, 0.3 + h1(fk + 40.0) * 1.5);
		sc = max(sc, scratch(q, cc, h1(fk + 50.0) * 3.14, 0.05 + h1(fk + 60.0) * 0.25, 0.0025 + h1(fk + 70.0) * 0.002));
	}
	c = mix(c, mix(under * 1.25, vec3(0.55, 0.55, 0.56), st), sc * 0.85);
	h -= sc * 0.4;

	// smuts nedtill, rinnränder, sparkmärken
	float low = 1.0 - smoothstep(0.0, 0.85, lp.y);
	float streak = smoothstep(0.6, 0.95, gnoise(vec2(qs.x * 11.0, 0.3))) * (0.4 + 0.6 * gnoise(vec2(qs.x * 3.0, qs.y * 0.5)));
	float grime = clamp(low * 0.5 * clamp(decay * 3.0, 0.15, 1.0) + streak * 0.35 * decay + (fbm2(qs * 0.9) - 0.3) * 0.4 * decay, 0.0, 0.85);
	vec3 gcol = mix(vec3(0.42, 0.38, 0.3), vec3(0.36, 0.22, 0.12), st * streak);
	c *= mix(vec3(1.0), gcol, grime);
	float kick = (1.0 - smoothstep(0.08, 0.42, lp.y)) * smoothstep(0.62, 0.78, gnoise(qs * vec2(9.0, 14.0) + 11.0));
	c *= 1.0 - kick * 0.55 * clamp(decay * 3.0, 0.1, 1.0);
	// kring handtaget: grått och fett (händer i hundra år), glansigare
	float hd = length((q - handle) * vec2(1.0, 0.7));
	float hand = (1.0 - smoothstep(0.03, 0.16, hd)) * (0.6 + 0.4 * gnoise(qs * 40.0));
	c = mix(c, c * vec3(0.72, 0.68, 0.62), hand * 0.7);

	ALBEDO = c * 0.82;
	ROUGHNESS = clamp(mix(rough, 0.55, st * (1.0 - peel)) + grime * 0.15 - hand * 0.3 + peel * 0.2 + crack * 0.2 - sc * 0.3 * st, 0.2, 1.0);
	METALLIC = st * sc * 0.8;
	SPECULAR = 0.3;

	// relief: bump från höjden via skärmrymdsderivator (Mikkelsen)
	float bump = 0.0035 * (1.0 + st * 0.5);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float hx = dFdx(h);
	float hy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (hx * r1 + hy * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * bump);
}
