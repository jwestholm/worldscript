shader_type spatial;
// Andedräkt i kylan (motor): ett mjukt, oregelbundet ångmoln som bara syns där ljus faller (ficklampan), aldrig
// i mörkret (bara lite av omgivningsljuset). Partikel-billboard; COLOR.a = tona in/ut över livet, INSTANCE_CUSTOM.x ger varje moln sitt mönster.
render_mode specular_disabled, depth_draw_never, cull_disabled, blend_mix;

uniform vec4 tint : source_color = vec4(0.86, 0.86, 0.84, 1.0);
uniform float density = 0.38;
varying float seed;

#include "res://engine/presentation/shaders/noise.gdshaderinc"

void vertex() {
	seed = fract(INSTANCE_CUSTOM.x * 7.13 + float(INSTANCE_ID) * 0.373) * 9.0; // litet tal: hashen tappar precision vid stora
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
	// alldeles framför ögat tonas den in (molnet kommer ut ur munnen nedanför bilden)
	float vd = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	COLOR.a *= smoothstep(0.12, 0.4, vd);
}

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d) * 2.0;
	float n = fbm4(UV * 3.0 + vec2(seed, seed * 0.7) + vec2(0.0, TIME * 0.15));
	// trasigt och tunt: bruset bryter upp molnet i slingor, tätast i mitten
	float puff = (1.0 - smoothstep(0.1, 0.95, r + (n - 0.5) * 0.9)) * smoothstep(0.42, 0.8, n + 0.1);
	puff *= 1.0 - smoothstep(0.55, 0.95, r); // aldrig något vid rutans kant
	ALBEDO = tint.rgb;
	ALPHA = clamp(puff * density * COLOR.a, 0.0, 1.0);
}

void light() {
	// ånga sprider ljuset mest framåt, men lampan i handen lyser upp den också (bakåtspridning)
	float fwd = max(dot(LIGHT, -VIEW), 0.0);
	float phase = 0.7 + 1.8 * pow(fwd, 4.0);
	// nära lampan blir den annars kritvit: ånga är tunn, den sprider bara en del av ljuset
	DIFFUSE_LIGHT += LIGHT_COLOR * min(ATTENUATION, 0.6) * phase * 0.45;
}
