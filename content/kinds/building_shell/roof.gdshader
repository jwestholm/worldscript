shader_type spatial;
// Takpannor: UV = (längs takfoten, uppför takfallet) i meter. COLOR = pannans färg, COLOR.a = mossa.
#include "res://engine/presentation/shaders/noise.gdshaderinc"
varying vec2 uvm;

void vertex() {
	uvm = UV;
}

void fragment() {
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
