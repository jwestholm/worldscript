shader_type spatial;
render_mode cull_disabled;
// Spets och tyg: UV = (längs tyget, nedåt) i meter. COLOR.rgb = färg, COLOR.a = spets (1) eller tätt tyg (0).
// Spetsen: fint nät med blomrutor och bårder. Kanterna kantutjämnas (fwidth) och på avstånd, där nätet är
// finare än en bildpunkt, blir det sin medeltäthet: alpha-to-coverage (MSAA) ger då ett mjukt, halvgenomskinligt
// tyg i stället för gryn.
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float aa_band(float d, float w, float fw) {
	return 1.0 - smoothstep(w - fw, w + fw, d);
}

void fragment() {
	// nätet (1.6 cm rutor), som tunna trådar
	vec2 q = UV * 62.0;
	vec2 c = fract(q) - 0.5;
	float fwn = max(fwidth(q.x), fwidth(q.y));
	float net = aa_band(min(abs(c.x), abs(c.y)), 0.08, fwn);
	// blomrutor (var 9:e cm): sexbladig blomma i en pärlring, tätt broderad
	vec2 mq = UV * 11.0;
	vec2 m = fract(mq) - 0.5;
	float fwm = max(fwidth(mq.x), fwidth(mq.y)) * 1.2;
	float r = length(m);
	float petals = 0.16 + 0.07 * cos(atan(m.y, m.x) * 6.0);
	float flower = aa_band(r, petals, fwm);
	float ring = aa_band(abs(r - 0.36), 0.025, fwm);
	float eye = aa_band(r, 0.04, fwm);
	float motif = clamp(max(max(flower - eye, ring), 0.0), 0.0, 1.0);
	// tätare broderade band med jämna mellanrum nedåt
	float band = aa_band(abs(fract(UV.y * 2.2) - 0.5), 0.035, fwidth(UV.y * 2.2) * 1.5);
	float lace = max(max(net, motif), band * 0.9);
	// medeltäthet när mönstret blir finare än bildpunkterna (ingen moaré, inget gryn)
	float far = smoothstep(0.25, 0.7, fwn);
	lace = mix(lace, 0.62, far);
	float a = mix(1.0, lace, COLOR.a);
	vec3 col = COLOR.rgb * (0.88 + 0.12 * gnoise(UV * 30.0));
	float rough = 0.95;
	col = mood_surface(col, wpos, rough);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.1;
	BACKLIGHT = col * 0.6;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
}
