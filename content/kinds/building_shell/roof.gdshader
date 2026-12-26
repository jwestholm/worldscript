shader_type spatial;
// Takpannor: UV = (längs takfoten, uppför takfallet) i meter. COLOR = pannans färg, COLOR.a = mossa.
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"
uniform float metal = 0.0; // 1 = falsad plåt (bandtäckt), annars pannor
varying vec2 uvm;

void vertex() {
	uvm = UV;
}

void fragment() {
	if (metal > 0.5) {
		// falsad plåt: 60 cm breda våder med upphöjda falsar uppför takfallet, blekt färg, rostränder från falsarna
		float u = uvm.x / 0.6;
		float f = fract(u);
		float seam = 1.0 - smoothstep(0.0, 0.025, min(f, 1.0 - f));
		float pid = hash12(vec2(floor(u), 3.0));
		vec3 c = COLOR.rgb * (0.9 + 0.12 * pid);
		c = mix(c, c * vec3(1.05, 1.03, 0.98) + 0.03, smoothstep(0.4, 0.8, fbm2(uvm * vec2(0.4, 0.15))) * 0.4); // blekt
		float rust = smoothstep(0.7, 0.85, fbm2(vec2(uvm.x * 3.0, uvm.y * 0.3) + 7.0)) * smoothstep(0.08, 0.0, min(f, 1.0 - f) * 0.6);
		c = mix(c, vec3(0.38, 0.2, 0.1), rust * 0.5);
		float moss2 = smoothstep(0.6, 0.8, fbm4(uvm * 0.8)) * COLOR.a * smoothstep(1.5, 0.0, uvm.y);
		c = mix(c, vec3(0.22, 0.25, 0.12), moss2 * 0.5);
		float rough = 0.45 + 0.3 * fbm2(uvm * 0.7);
		c = mood_surface(c, vec3(uvm.x, 0.0, uvm.y), rough);
		ALBEDO = c * (1.0 - seam * 0.15);
		ROUGHNESS = rough;
		METALLIC = 0.55;
		NORMAL_MAP = vec3(0.5 + (f < 0.5 ? -1.0 : 1.0) * seam * 0.35, 0.5, 1.0);
	} else {
	vec2 t = uvm / vec2(0.21, 0.34);
	float row = floor(t.y);
	t.x += mod(row, 2.0) * 0.5;
	vec2 f = fract(t);
	float wave = sin(f.x * 6.2831) * 0.5 + 0.5;
	float lip = smoothstep(0.82, 1.0, f.y);
	float h = hash12(floor(t));
	vec3 c = COLOR.rgb * (0.75 + 0.4 * h) * (0.8 + 0.25 * wave);
	c *= 1.0 - lip * 0.45;
	float moss = smoothstep(0.55, 0.75, fbm4(uvm * 0.8)) * COLOR.a;
	c = mix(c, vec3(0.2, 0.24, 0.1) * (0.7 + 0.5 * gnoise(uvm * 9.0)), moss);
	ALBEDO = c;
	ROUGHNESS = 0.78;
	NORMAL_MAP = vec3(0.5 + cos(f.x * 6.2831) * 0.25, 0.5 + lip * 0.3, 1.0); // xy runt 0.5 = plant (normaliseras inte: det lutar normalen)
}
}
