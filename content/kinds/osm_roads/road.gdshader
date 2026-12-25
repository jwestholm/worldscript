shader_type spatial;
// Gatan (kinden osm_roads): asfalt med slitage, UV.x = -1..1 tvärs, UV.y = meter längs. COLOR.a = markeringar:
// 0 inga, 0.5 streckad mittlinje, 1 kantlinjer och streckad mitt (motorväg, större gator). COLOR.rgb = ytans färg.
render_mode cull_disabled, depth_draw_opaque;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb * (0.85 + 0.25 * fbm2(wp.xz * 0.6));
	c *= 0.92 + 0.08 * gnoise(wp.xz * 7.0);
	float m = COLOR.a;
	float x = UV.x;
	float paint = 0.0;
	if (m > 0.25) {
		// streckad mittlinje (3 m streck, 9 m mellanrum)
		paint = step(abs(x), 0.03) * step(fract(UV.y / 12.0), 0.25);
	}
	if (m > 0.75) {
		paint = max(paint, step(0.9, abs(x)) * step(abs(x), 0.95));
	}
	// hjulspår lite mörkare
	float rut = exp(-pow((abs(x) - 0.5) / 0.12, 2.0)) * 0.08;
	c *= 1.0 - rut;
	ALBEDO = mix(c, vec3(0.85, 0.85, 0.8), paint * 0.9);
	ROUGHNESS = mix(0.86, 0.6, paint);
}
