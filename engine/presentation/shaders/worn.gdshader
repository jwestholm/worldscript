shader_type spatial;
// Slitet material (motor): porslin, emalj, lack, plast eller metall som åldras. Allt räknas i objektets egna
// koordinater, så att mönstret följer föremålet. Samma material kan delas av många föremål: `seed` sätts per
// föremål (instance uniform).
//   wear 0 = nytt (blankt, rent), 1 = förstört. grime = smuts och kalk. rust = rost (metall, eller rinner från
//   streak_pos). chips = kantstötar (emaljen borta, mörk metall under). cracks = sprickor (porslin).
//   yellow = gulnar med åren. Glansen sjunker med slitaget, så nytt och gammalt ser olika ut i olika ljus.

uniform vec4 base_color : source_color = vec4(0.9, 0.9, 0.88, 1.0);
uniform float metal = 0.0;
uniform float gloss_new = 0.92;
uniform float wear = 0.0;
uniform float grime = 0.0;
uniform vec4 grime_color : source_color = vec4(0.32, 0.28, 0.2, 1.0);
uniform float rust = 0.0;
uniform vec4 rust_color : source_color = vec4(0.42, 0.2, 0.08, 1.0);
uniform float chips = 0.0;
uniform vec4 under_color : source_color = vec4(0.08, 0.08, 0.09, 1.0);
uniform float cracks = 0.0;
uniform float yellow = 0.0;
uniform vec3 streak_pos = vec3(0.0, -10.0, 0.0);
uniform float streak = 0.0;
instance uniform float seed = 0.0;

varying vec3 lp;
varying vec3 ln;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.0) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), u.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), u.x), u.y);
}

// oktaverna vrids mot varandra, så att värdebruset inte blir rutigt
float fbm(vec2 p) {
	mat2 m = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float a = vn(p) * 0.45;
	p = m * p * 2.03 + 1.7;
	a += vn(p) * 0.27;
	p = m * p * 2.01 + 3.1;
	a += vn(p) * 0.17;
	p = m * p * 2.02 + 5.3;
	a += vn(p) * 0.11;
	return a;
}

// avstånd till närmaste cellkant (för sprickor)
float cell_edge(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(h21(i + g), h21(i + g + 3.1));
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	// projektion efter normalen: tre plan blandas
	vec3 an = abs(ln);
	vec2 uv = an.y > max(an.x, an.z) ? lp.xz : (an.x > an.z ? lp.zy : lp.xy);
	vec3 col = base_color.rgb;
	// gulnad, blekt
	col = mix(col, col * vec3(1.0, 0.93, 0.78), yellow);
	float rough = mix(1.0 - gloss_new, 0.75, wear * 0.8);
	float met = metal;
	// smuts: samlas i fläckar och nertill, mer på vågräta ytor
	// (två skalor, så att det inte blir stora kamouflagefläckar på stora föremål)
	float g = fbm(uv * 9.0 + seed) * 0.6 + fbm(uv * 33.0 + seed * 1.7) * 0.4;
	float low = (0.25 - clamp(lp.y, 0.0, 1.0)) * 0.6;
	float gm = smoothstep(0.7 - grime * 0.32, 0.95, g + (1.0 - an.y) * 0.04 + low) * grime;
	col = mix(col, grime_color.rgb, gm * 0.75);
	rough = mix(rough, 0.9, gm);
	// rinnande rost eller kalk under en punkt (kranen)
	if (streak > 0.0) {
		float dx = abs(lp.x - streak_pos.x) + abs(lp.z - streak_pos.z) * 0.3;
		float below = streak_pos.y - lp.y;
		float s = exp(-dx * dx / (0.0006 + below * 0.004)) * step(0.0, below) * exp(-below * 2.2);
		s *= 0.6 + 0.4 * vn(vec2(lp.x * 80.0, lp.y * 6.0));
		col = mix(col, rust_color.rgb * 0.9, clamp(s * streak * 1.6, 0.0, 0.9));
		rough = mix(rough, 0.8, s * streak);
	}
	// rost på metall
	if (rust > 0.0 && metal > 0.5) {
		float r = smoothstep(0.7 - rust * 0.5, 0.9, fbm(uv * 22.0 + 3.0));
		col = mix(col, rust_color.rgb, r);
		met = mix(met, 0.1, r);
		rough = mix(rough, 0.95, r);
	}
	// målad metall (gjutjärn): färgen har släppt i flagor och rosten under syns, med en brun rand av rost
	// som trängt in under färgen runt varje flaga; mest nertill och på kanterna
	if (rust > 0.0 && metal < 0.5) {
		float f = fbm(uv * 13.0 + seed * 0.7) * 0.75 + fbm(uv * 41.0 + seed) * 0.25 + low * 0.5;
		float th = 0.74 - rust * 0.22;
		float halo = smoothstep(th - 0.1, th, f);
		float flake = smoothstep(th, th + 0.012, f);
		col = mix(col, rust_color.rgb * 0.95, halo * 0.45);
		col = mix(col, mix(rust_color.rgb * 0.6, under_color.rgb, vn(uv * 90.0)), flake);
		rough = mix(rough, 0.95, flake);
	}
	// kantstötar: emaljen borta, mörkt under
	if (chips > 0.0) {
		float c = smoothstep(1.0 - chips * 0.14, 1.0 - chips * 0.12, fbm(uv * 30.0 + 7.0)) * step(0.5, fbm(uv * 5.0));
		col = mix(col, under_color.rgb, c);
		rough = mix(rough, 0.7, c);
	}
	// sprickor i porslin: hårfina, slingrande linjer som tunnas ut och tar slut, brunt av smuts som sugits in
	// (en svag gloria runt), och ett fint nät av krackelering i glasyren där sprickorna går
	if (cracks > 0.0) {
		vec2 wuv = uv * 7.0 + seed + vec2(vn(uv * 9.0), vn(uv * 9.0 + 5.0)) * 0.45;
		float e = cell_edge(wuv);
		float w = 0.006 + 0.016 * vn(uv * 13.0 + 2.0);
		float line = 1.0 - smoothstep(0.0, w, e);
		float halo = 1.0 - smoothstep(0.0, w * 5.0, e);
		float zone = smoothstep(1.0 - cracks, 1.0 - cracks + 0.18, vn(uv * 3.0 + 11.0));
		float broken = smoothstep(0.32, 0.55, vn(uv * 10.0 + 3.0));
		float craze = 1.0 - smoothstep(0.0, 0.025, cell_edge(uv * 26.0 + seed * 3.0));
		col = mix(col, grime_color.rgb * 0.9, halo * zone * broken * 0.22);
		col = mix(col, grime_color.rgb * 0.5, line * zone * broken * 0.7);
		col = mix(col, grime_color.rgb * 0.8, craze * zone * 0.12);
	}
	ALBEDO = col;
	METALLIC = met;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	SPECULAR = mix(0.5, 0.35, wear);
	if (metal < 0.5) {
		CLEARCOAT = (1.0 - wear) * 0.6;
		CLEARCOAT_ROUGHNESS = 0.1 + wear * 0.5;
	}
}
