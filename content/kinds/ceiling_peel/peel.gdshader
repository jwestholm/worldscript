shader_type spatial;
// Flagnad takfärg: målad sida (framsidan, vertexfärgen) mot rummet, insidan är puts och smuts som legat mot taket.
render_mode cull_disabled, depth_prepass_alpha;
#include "res://engine/presentation/shaders/noise.gdshaderinc"
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float n = fbm2(lp.xz * 18.0 + lp.y * 7.0);
	vec3 paint = COLOR.rgb * (0.85 + 0.25 * n);
	// gulnad och dammig mot kanten (UV.x = 0..1 tvärs flaket), mörkare mot den fria änden (UV.y)
	paint *= 1.0 - 0.25 * smoothstep(0.35, 0.5, abs(UV.x - 0.5)) - 0.15 * UV.y;
	vec3 back = vec3(0.55, 0.52, 0.47) * (0.7 + 0.35 * n) * (1.0 - 0.3 * UV.y);
	ALBEDO = FRONT_FACING ? paint : back;
	// trasig kant: flaket är rivet, inte klippt (kanterna och den fria änden äts upp av brus)
	float ex = abs(UV.x - 0.5) * 2.0;
	float rag = fbm2(vec2(UV.y * 9.0, UV.x * 3.0) + lp.xz * 4.0) * 0.55 + gnoise(lp.xz * 60.0 + UV.y * 20.0) * 0.25;
	float keep = 1.0 - smoothstep(0.8, 0.86, ex + (rag - 0.4) * 0.45 + smoothstep(0.8, 1.0, UV.y) * 0.4);
	// kal fläck i taket där färgen släppt (vertexfärgens alfa < 0,5): ljusare puts, mörk rand, flikig kant
	if (COLOR.a < 0.5) {
		float d = length(UV - 0.5) * 2.0 + (fbm2(UV * 6.0 + lp.xz) - 0.5) * 0.6 + gnoise(UV * 40.0) * 0.04;
		// puts som legat under färgen: grå, fläckig av fukt, mörkare i mitten
		vec3 plaster = vec3(0.44, 0.42, 0.38) * (0.7 + 0.4 * fbm2(lp.xz * 7.0)) * (0.85 + 0.15 * d);
		float stain = smoothstep(0.55, 0.75, fbm2(lp.xz * 3.0 + 4.0));
		plaster = mix(plaster, plaster * vec3(0.75, 0.68, 0.55), stain);
		// färgkanten: tunn mörk skugga precis innanför
		float edge = smoothstep(0.6, 0.69, d) * (1.0 - smoothstep(0.69, 0.7, d));
		ALBEDO = plaster * (1.0 - 0.45 * edge);
		ROUGHNESS = 0.95;
		BACKLIGHT = vec3(0.0);
		keep = 1.0 - step(0.7, d);
	}
	ALPHA = keep;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = FRONT_FACING ? 0.75 : 0.95;
	SPECULAR = 0.3;
	// genomlysning: tunn färg, ficklampan bakom flaket syns lite igenom
	BACKLIGHT = vec3(0.25) * paint;
}
