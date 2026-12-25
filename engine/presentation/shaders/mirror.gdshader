shader_type spatial;
// Spegel: ogenomskinlig. Utan kamerabild är den blank metall (fångar rumsprober och ljus); med kamerabild
// lyser bilden ut som egen strålning så att spegeln visar rummet bakom en.
render_mode cull_back;

#include "res://engine/presentation/shaders/reflect.gdshaderinc"

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = rf_uv();
	float w = rf_wear(uv);
	vec3 r = texture(refl, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	float k = live * strength * (1.0 - w * 0.85);
	ALBEDO = mix(base.rgb * (1.0 - k * 0.92), vec3(0.018, 0.016, 0.015), clamp(w * 1.1, 0.0, 1.0)); // bakom silvret: svart lack
	// glaset framför är slätt; det är silvret bakom som släpper (mörka fläckar), och glaset blir disigt med åren
	METALLIC = (1.0 - w) * (1.0 - k);
	ROUGHNESS = mix(0.06, 0.3, wear * 0.6 + w * 0.3);
	SPECULAR = 0.5 * (1.0 - k);
	EMISSION = r * k;
}
