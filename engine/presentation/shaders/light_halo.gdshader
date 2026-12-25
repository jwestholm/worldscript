shader_type spatial;
// Ljusgloria: en quad (UV -1..1, alla hörn i ljusets mitt) som vänder sig mot kameran och växer med avståndet,
// ungefär konstant storlek i bild, så att ljus syns som gnistor på långt håll (en stad i skymning). Färg = COLOR.
// Tänds när on = 1, eller när world_dusk (motorns skymning under en tur) passerar en tröskel; stagger sprider
// tröskeln mellan instanser efter läge (40 m-rutor), så att lamporna tänds lite i taget.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform float on = 0.0;
uniform float threshold = 0.3;
uniform float stagger = 0.25;
uniform float size_k = 0.0042;
uniform float size_min = 0.9;
uniform float size_max = 4.0;
uniform float gain = 1.3;
global uniform float world_dusk;

varying flat float lum;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float thr = threshold + stagger * hash12(floor(o.xz / 40.0));
	lum = max(on, smoothstep(thr, thr + 0.04, world_dusk));
	vec3 c = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sz = clamp(length(c) * size_k, size_min, size_max) * lum;
	c.xy += UV * sz;
	POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
}

void fragment() {
	float r = length(UV);
	float g = exp(-r * r * 5.0) * (1.0 - smoothstep(0.8, 1.0, r));
	ALBEDO = COLOR.rgb * g * gain * lum;
	ALPHA = 1.0;
}
