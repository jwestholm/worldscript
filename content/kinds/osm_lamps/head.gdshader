shader_type spatial;
// Gatlyktans armatur (kinden osm_lamps): undersidan lyser när det är mörkt. on = byggd för mörker; annars tänds den
// när motorns skymning (world_dusk) passerar lyktans egen tröskel, så att gatorna tänds lite i taget.
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform float on = 0.0;
global uniform float world_dusk;

varying flat float thr;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	thr = 0.3 + 0.25 * hash12(floor(o.xz / 40.0));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.6;
	float lum = max(on, smoothstep(thr, thr + 0.04, world_dusk));
	// bara undersidan (ljus färg i vertexfärgen) lyser
	float glow = step(0.7, COLOR.r) * lum;
	EMISSION = vec3(1.0, 0.78, 0.48) * 6.0 * glow;
}
