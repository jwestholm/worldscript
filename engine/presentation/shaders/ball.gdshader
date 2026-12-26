shader_type spatial;
// En gammal gummiboll (steget ball): blekt röd med ett gulnat band runt, skavd och dammig, gråvit av damm i
// skrubbsåren, lite blank där handen har nött. Objektrymd, så mönstret rullar med bollen.
render_mode cull_back;
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform vec3 base = vec3(0.42, 0.075, 0.06);
uniform vec3 band = vec3(0.62, 0.52, 0.25);
uniform float seed = 0.0;
uniform float beach = 0.0; // 1 = badboll: sex klöverblad i rött, vitt, blått och gult, blekta
varying vec3 lp;
void vertex() {
	lp = VERTEX;
}
void fragment() {
	vec3 n = normalize(lp);
	vec2 sp = vec2(atan(n.z, n.x) * 1.2, n.y * 3.0) + seed;
	float stripe = 1.0 - smoothstep(0.2, 0.24, abs(n.y + 0.03 * sin(atan(n.z, n.x) * 3.0)));
	vec3 c = mix(base, band, stripe);
	if (beach > 0.5) {
		// badbollens sex klyftor från pol till pol, vita poler
		float seg = floor(fract(atan(n.z, n.x) / 6.2832 + 0.5) * 6.0);
		vec3 bc[4] = vec3[4](vec3(0.62, 0.1, 0.08), vec3(0.85, 0.84, 0.8), vec3(0.1, 0.25, 0.6), vec3(0.85, 0.66, 0.1));
		c = bc[int(mod(seg, 4.0))];
		c = mix(c, vec3(0.86, 0.85, 0.82), smoothstep(0.88, 0.9, abs(n.y)));
	}
	// blekt: ojämnt urblekt av sol och tid
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.05, 0.95, 0.88), 0.25 + 0.25 * fbm2(sp * 2.0));
	// skrubbsår och repor: gummit är rivet, damm i såren
	float scuff = smoothstep(0.62, 0.78, fbm4(sp * 6.0 + 4.0));
	float scratch = 1.0 - smoothstep(0.0, 0.03, abs(fbm2(sp * vec2(14.0, 3.0)) - 0.5));
	c = mix(c, vec3(0.5, 0.47, 0.43), clamp(scuff * 0.7 + scratch * 0.25, 0.0, 1.0));
	// damm ovanpå (mest där den legat stilla länge), smuts
	c *= 0.75 + 0.25 * fbm2(sp * 9.0 + 2.0);
	c = mix(c, vec3(0.45, 0.43, 0.4), smoothstep(0.55, 0.8, fbm2(sp * 3.0 + 9.0)) * 0.35);
	ALBEDO = c;
	ROUGHNESS = mix(0.62, 0.9, scuff + 0.4 * fbm2(sp * 4.0));
	SPECULAR = 0.35;
}
