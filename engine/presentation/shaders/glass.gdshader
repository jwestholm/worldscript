shader_type spatial;
// Glas: genomskinligt, speglar mer i flack vinkel (Fresnel). Mörkt bakom glaset = spegelbilden dominerar,
// som ett fönster på natten. Utan kamerabild: tonat glas.
render_mode cull_disabled, blend_mix, depth_draw_never;

#include "res://engine/presentation/shaders/reflect.gdshaderinc"

uniform float glass_alpha = 0.3;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = rf_uv();
	float w = rf_wear(uv);
	vec3 r = texture(refl, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres = 0.35 + 0.65 * pow(1.0 - ndv, 4.0);
	float k = clamp(live * strength * fres * (1.0 - w * 0.7), 0.0, 0.95);
	ALBEDO = mix(base.rgb, vec3(0.12, 0.11, 0.09), w * 0.5);
	ROUGHNESS = mix(0.05, 0.6, w);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	EMISSION = r * k / max(glass_alpha + k, 0.01);
	ALPHA = clamp(glass_alpha + k + w * 0.25, 0.0, 1.0);
}
