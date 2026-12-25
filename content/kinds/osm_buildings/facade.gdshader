shader_type spatial;
// Stadshusens fasad (kinden osm_buildings): putsens färg ur vertexfärgen, fönster i rader per våning ur UV
// (u = meter längs väggen, v = meter upp). UV2: x = husets frö, y = våningshöjd. En kväll lyser en del fönster varmt.
render_mode cull_back;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform float lit_share = 0.38;
uniform float lit_strength = 2.2;

varying vec2 sd;

void vertex() {
	sd = UV2;
}

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec3 base = COLOR.rgb;
	float fh = max(sd.y, 2.4);
	vec2 cell = vec2(UV.x / 3.1, UV.y / fh);
	vec2 id = floor(cell);
	vec2 f = fract(cell);
	// sockel och takfot
	float plinth = 1.0 - step(0.6, UV.y);
	// fönster: mitt i cellen, inte i sockeln; ibland en blind cell (trapphus, vägg)
	float hw = 0.26 + 0.08 * h2(vec2(sd.x, 3.0));
	float win = step(abs(f.x - 0.5), hw) * step(0.3, f.y) * step(f.y, 0.82) * (1.0 - plinth);
	win *= step(0.12, h2(id + sd.x * 0.37));
	// putsens variation och smuts nertill
	float n = fbm2(UV * 0.35 + sd.x);
	vec3 wall = base * (0.88 + 0.2 * n) * mix(0.82, 1.0, smoothstep(0.0, 2.5, UV.y));
	wall = mix(wall, base * 0.55, plinth);
	float lit = step(1.0 - lit_share, h2(id * 1.7 + sd.x * 1.31));
	vec3 warm = mix(vec3(1.0, 0.72, 0.42), vec3(0.95, 0.85, 0.7), h2(id + 9.0));
	vec3 glass = vec3(0.05, 0.06, 0.07);
	ALBEDO = mix(wall, glass, win);
	ROUGHNESS = mix(0.9, 0.15, win);
	SPECULAR = mix(0.3, 0.7, win);
	EMISSION = warm * lit_strength * lit * win * (0.6 + 0.4 * h2(id + 4.0));
}
