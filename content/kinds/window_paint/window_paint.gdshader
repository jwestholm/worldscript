shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Målad fönsterruta (content/kinds/window_paint): naiva bilder i tempera direkt på glaset, mörka konturer,
// flagnat där färgen har släppt. motif 0 blommor, 1 sol, 2 båt, 3 kyrkfönsterrutor, 4 fåglar.
uniform int motif = 0;
uniform float seed = 0.0;
uniform float condition = 0.6;
uniform vec2 size = vec2(1.0, 1.5);

const vec3 PAL[8] = vec3[](vec3(0.85, 0.18, 0.12), vec3(0.95, 0.72, 0.12), vec3(0.15, 0.45, 0.8), vec3(0.2, 0.6, 0.25),
	vec3(0.6, 0.25, 0.6), vec3(0.95, 0.5, 0.15), vec3(0.4, 0.75, 0.85), vec3(0.95, 0.9, 0.8));

float h11(float x) { return fract(sin(x * 127.1 + seed * 3.7) * 43758.5453); }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * vn(p); p = p * 2.03 + 1.7; a *= 0.5; } return s; }
vec3 pal(float k) { return PAL[int(mod(floor(k), 8.0))]; }

// fyller col/edge om punkten ligger i formen (d < 0), konturen där d är nära 0
void shape(float d, vec3 c, inout vec3 col, inout float a, inout float edge) {
	float w = 0.012;
	if (d < 0.0) { col = c; a = 1.0; }
	edge = max(edge, 1.0 - smoothstep(0.0, w, abs(d)));
}

void fragment() {
	vec2 uv = UV;
	uv.y = 1.0 - uv.y;
	vec2 p = uv * size; // meter, origo nere till vänster
	// penseldrag: kanterna darrar
	vec2 q = p + (vec2(vn(p * 14.0), vn(p * 14.0 + 5.0)) - 0.5) * 0.012;
	vec3 col = vec3(0.0);
	float a = 0.0;
	float edge = 0.0;
	if (motif == 0) {
		// blommor: stjälkar och runda kronblad, gräs nertill
		for (int i = 0; i < 4; i++) {
			float fi = float(i);
			float x = size.x * (0.15 + 0.7 * (fi + h11(fi) * 0.6) / 4.0);
			float top = size.y * (0.45 + 0.3 * h11(fi + 9.0));
			shape(max(abs(q.x - x) - 0.012, max(-q.y, q.y - top)), PAL[3], col, a, edge);
			vec2 fc = vec2(x, top);
			float pr = 0.06 + 0.03 * h11(fi + 4.0);
			float ang = atan(q.y - fc.y, q.x - fc.x);
			float rr = length(q - fc);
			shape(rr - pr * (0.75 + 0.35 * cos(ang * 5.0)), pal(h11(fi + 2.0) * 8.0), col, a, edge);
			shape(rr - pr * 0.3, PAL[1], col, a, edge);
		}
		shape(q.y - size.y * 0.12 - 0.03 * sin(q.x * 40.0), PAL[3] * 0.8, col, a, edge);
	} else if (motif == 1) {
		// sol med strålar över kullar
		vec2 sc = vec2(size.x * (0.3 + 0.4 * h11(1.0)), size.y * 0.72);
		float rr = length(q - sc);
		float ang = atan(q.y - sc.y, q.x - sc.x);
		shape(rr - (0.2 + 0.05 * step(0.0, sin(ang * 12.0))) * min(size.x, 1.0), PAL[5], col, a, edge);
		shape(rr - 0.14 * min(size.x, 1.0), PAL[1], col, a, edge);
		shape(q.y - size.y * 0.25 - 0.08 * sin(q.x * 6.0 + seed), PAL[3], col, a, edge);
		shape(q.y - size.y * 0.15 - 0.06 * sin(q.x * 9.0 + 2.0), PAL[3] * 0.7, col, a, edge);
	} else if (motif == 2) {
		// båt på vågor, segel och måne
		float wy = size.y * 0.3 + 0.03 * sin(q.x * 18.0);
		shape(q.y - wy, PAL[2], col, a, edge);
		vec2 bc = vec2(size.x * 0.5, wy + 0.02);
		float hull = max(abs(q.x - bc.x) - (0.24 - (q.y - bc.y) * 1.2), max(bc.y - q.y - 0.0, q.y - bc.y - 0.1));
		shape(hull, PAL[0], col, a, edge);
		float sail = max(max(bc.x - q.x, q.y - bc.y - 0.55), (q.x - bc.x) - (0.5 - (q.y - bc.y - 0.1)) * 0.45);
		shape(max(sail, bc.y + 0.12 - q.y), PAL[7], col, a, edge);
		shape(length(q - vec2(size.x * 0.82, size.y * 0.85)) - 0.08, PAL[1], col, a, edge);
	} else if (motif == 3) {
		// kyrkfönster: rutor i starka färger med blyspröjsar emellan
		vec2 g = q / vec2(size.x / 4.0, size.y / 6.0);
		vec2 gi = floor(g + vec2(0.0, step(1.0, mod(floor(g.x), 2.0)) * 0.5));
		vec2 gf = fract(g + vec2(0.0, step(1.0, mod(floor(g.x), 2.0)) * 0.5));
		col = pal(h21(gi) * 8.0);
		a = 1.0;
		edge = 1.0 - smoothstep(0.03, 0.06, min(min(gf.x, 1.0 - gf.x), min(gf.y, 1.0 - gf.y)));
	} else {
		// fåglar (m-formade streck) på en blå himmel, ett hus nertill
		shape(-1.0, PAL[6], col, a, edge);
		edge = 0.0;
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			vec2 bc = vec2(size.x * (0.15 + 0.7 * h11(fi + 20.0)), size.y * (0.55 + 0.35 * h11(fi + 30.0)));
			vec2 d = q - bc;
			float wing = abs(d.y - 0.04 * abs(sin(d.x * 18.0)) * 1.0 + 0.0) - 0.008;
			if (abs(d.x) < 0.09 && wing < 0.0) { col = vec3(0.08); }
		}
		float house = max(abs(q.x - size.x * 0.5) - 0.22, max(-q.y, q.y - size.y * 0.25));
		shape(house, PAL[0], col, a, edge);
		float roof = max(abs(q.x - size.x * 0.5) - (0.3 - (q.y - size.y * 0.25)), max(size.y * 0.25 - q.y, q.y - size.y * 0.25 - 0.25));
		shape(roof, vec3(0.3, 0.15, 0.1), col, a, edge);
	}
	col = mix(col, vec3(0.06, 0.05, 0.05), edge);
	a = max(a, edge);
	// flagnat: färgen har släppt i fläckar, mest i kanterna och nertill (kondens)
	float fl = fbm(p * 7.0 + seed) + (1.0 - uv.y) * 0.15 + (1.0 - min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)) * 6.0) * 0.08;
	float keep = 1.0 - smoothstep(1.02 - condition * 0.55, 1.08 - condition * 0.55, fl);
	// smuts och blekt
	col *= 0.82 + 0.18 * vn(p * 30.0);
	col = mix(col, col * vec3(0.95, 0.9, 0.78), condition * 0.5);
	ALBEDO = col;
	ALPHA = a * keep * 0.94;
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
}
