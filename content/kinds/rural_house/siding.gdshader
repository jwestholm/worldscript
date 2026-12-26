shader_type spatial;
// Stående panel (lockpanel): UV = (längs väggen, uppåt) i meter. COLOR.rgb = färg, COLOR.a = väderbitenhet
// (0 nymålat, 1 obehandlat silvergrått trä). Ljusa knutar och foder är egna lådor i vit färg (COLOR.a = 0).
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"
uniform float board_w = 0.2;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	float u = uv.x / board_w;
	float id = floor(u);
	float f = fract(u);
	float bid = hash12(vec2(id, 11.0));
	// lock (smal ribba) över skarven, botten (bred) däremellan
	float batten = 1.0 - smoothstep(0.0, 0.12, abs(f - 0.0)) * (1.0 - smoothstep(0.88, 1.0, f));
	float edge = smoothstep(0.1, 0.14, f) * (1.0 - smoothstep(0.86, 0.9, f));
	vec3 c = COLOR.rgb;
	float raw = COLOR.a;
	vec3 paint = c * (0.92 + 0.12 * bid);
	// målad färg: matt, lite krita och nötning nertill, mörkare under takfoten
	float chalk = smoothstep(0.45, 0.8, fbm2(vec2(uv.x * 2.0, uv.y * 0.3) + 4.0));
	paint = mix(paint, paint * 1.08 + 0.03, chalk * 0.35);
	// obehandlat: silvergrått, brunare och mörkare nertill (stänk), ådring längs brädan
	float grain = fbm2(vec2(uv.x * 30.0, uv.y * 1.5) + bid * 9.0);
	vec3 wood = mix(vec3(0.42, 0.40, 0.37), vec3(0.62, 0.60, 0.56), bid * 0.6 + grain * 0.4);
	wood = mix(wood, vec3(0.30, 0.24, 0.18), smoothstep(1.4, 0.0, uv.y) * 0.6);
	wood = mix(wood, vec3(0.22, 0.19, 0.16), smoothstep(0.6, 0.75, grain) * 0.3);
	c = mix(paint, wood, raw);
	// smuts och alger nertill, stänk från marken
	c *= 1.0 - 0.18 * smoothstep(0.8, 0.0, uv.y) * (0.6 + 0.4 * gnoise(uv * 8.0));
	c = mix(c, c * vec3(0.8, 0.88, 0.7), smoothstep(0.62, 0.8, fbm2(uv * vec2(1.0, 0.4) + 30.0)) * 0.25 * smoothstep(1.2, 0.0, uv.y));
	c *= 0.88 + 0.12 * edge;
	float rough = mix(0.82, 0.92, raw);
	c = mood_surface(c, wpos, rough);
	ALBEDO = c;
	ROUGHNESS = rough;
	float slope = (f < 0.12 ? 1.0 : (f > 0.88 ? -1.0 : 0.0));
	NORMAL_MAP = vec3(0.5 + slope * 0.35 + (grain - 0.5) * 0.08 * raw, 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
}
