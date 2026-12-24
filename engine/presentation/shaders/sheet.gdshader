shader_type spatial;
// Ett gammalt lakan (motor): smutsvitt bomullstyg, gulnat och fläckigt efter årtionden, tunt (ljuset lyser
// igenom lite), vävens struktur nära. Dubbelsidigt. Lokala koordinater (meter) för fläckarna.
render_mode cull_disabled;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform vec4 cloth : source_color = vec4(0.74, 0.72, 0.66, 1.0);
uniform vec4 stain : source_color = vec4(0.52, 0.44, 0.3, 1.0);
uniform float dirt = 0.6;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 p = lp.xz + vec2(lp.y * 0.7);
	vec3 c = cloth.rgb * (0.92 + 0.12 * fbm2(p * 3.0));
	// gulnat i stora moln, fläckar med mörkare ränder (fukt, rost från sängen), smutsigt nertill
	float y = smoothstep(0.35, 0.8, fbm4(p * 1.3 + 7.0));
	c = mix(c, c * vec3(0.92, 0.85, 0.66), y * dirt);
	float s = fbm4(p * 2.2 + 3.0);
	float st = smoothstep(0.62, 0.7, s);
	float ring = smoothstep(0.6, 0.62, s) - smoothstep(0.62, 0.64, s);
	c = mix(c, stain.rgb, st * 0.35 * dirt);
	c *= 1.0 - ring * 0.25 * dirt;
	c *= 1.0 - smoothstep(0.0, -0.3, lp.y) * 0.25;
	// vävens trådar (syns bara nära)
	float weave = sin(lp.x * 900.0) * sin(lp.z * 900.0);
	ALBEDO = c * (0.97 + 0.03 * weave);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.22);
}
