shader_type spatial;
// Ljusglorian runt en tänd gatlykta (kinden osm_lamps): en quad som alltid vänder sig mot kameran och växer med
// avståndet (ungefär konstant storlek i bild), så att en stad i skymning gnistrar även på långt håll. Tänds som
// armaturen (on eller world_dusk över lyktans tröskel). UV = -1..1 över quaden.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform float on = 0.0;
global uniform float world_dusk;

varying flat float lum;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float thr = 0.3 + 0.25 * hash12(floor(o.xz / 40.0));
	lum = max(on, smoothstep(thr, thr + 0.04, world_dusk));
	vec3 c = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(c);
	float sz = clamp(d * 0.0042, 0.9, 4.0) * lum;
	c.xy += UV * sz;
	POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
}

void fragment() {
	float r = length(UV);
	float g = exp(-r * r * 5.0) * (1.0 - smoothstep(0.8, 1.0, r));
	ALBEDO = vec3(1.0, 0.62, 0.3) * g * 1.3 * lum;
	ALPHA = 1.0;
}
