shader_type spatial;
// Gammalt papper: gulnat mot kanterna, rostfläckar (foxing), en kaffering, vikning, fingersmuts i hörnen.
// tone: 0 = skrivpapper, 1 = mappens kartong, 2 = fotopapper (baksida/kant vit, bilden ritas av picture-shadern)
#include "res://engine/presentation/shaders/noise.gdshaderinc"

instance uniform float seed = 0.0;
instance uniform float tone = 0.0;
instance uniform vec2 size = vec2(0.21, 0.297);

void fragment() {
	vec2 p = UV * size; // meter
	vec2 q = p + seed * 1.7;
	vec3 base = tone < 0.5 ? vec3(0.8, 0.76, 0.64) : (tone < 1.5 ? vec3(0.62, 0.5, 0.32) : vec3(0.85, 0.83, 0.78));
	vec3 c = base * (0.93 + 0.07 * fbm2(q * 60.0));
	// kanterna gulnar och mörknar
	vec2 e = min(UV, 1.0 - UV) * size;
	float edge = smoothstep(0.025, 0.0, min(e.x, e.y));
	c = mix(c, c * vec3(0.78, 0.66, 0.45), edge * (0.5 + 0.5 * fbm2(q * 40.0)));
	// foxing: rostbruna prickar i klungor
	float fox = smoothstep(0.72, 0.8, gnoise(q * 140.0)) * smoothstep(0.45, 0.7, fbm2(q * 9.0));
	c = mix(c, vec3(0.5, 0.33, 0.17), fox * 0.6);
	// kaffering (ibland)
	vec2 rc = vec2(0.3 + 0.4 * hash12(vec2(seed, 2.0)), 0.25 + 0.5 * hash12(vec2(seed, 5.0))) * size;
	float r = length(p - rc);
	float ring = smoothstep(0.004, 0.0, abs(r - 0.036 - 0.002 * gnoise(p * 200.0))) * step(0.55, hash12(vec2(seed, 9.0)));
	c = mix(c, vec3(0.45, 0.3, 0.16), ring * 0.45);
	// vikning tvärs över mitten: en ljus och en mörk sida
	float fy = (UV.y - 0.5) * size.y;
	c *= 1.0 + 0.06 * smoothstep(0.003, 0.0, abs(fy)) * sign(fy) * step(tone, 0.5);
	// smuts från fingrar nära hörnen
	float thumb = smoothstep(0.05, 0.0, length(p - vec2(size.x - 0.02, size.y - 0.03))) * 0.3;
	c *= 1.0 - thumb * (0.5 + 0.5 * fbm2(q * 30.0));
	ALBEDO = c * 0.85;
	ROUGHNESS = tone > 1.5 ? 0.5 : 0.92;
	SPECULAR = 0.25;
}
