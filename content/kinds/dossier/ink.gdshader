shader_type spatial;
render_mode cull_disabled;
// Handskrift: strecken är band med UV.x = när (0..1) pennan drar där. reveal: hur långt pennan kommit.
instance uniform float reveal = 1.0;
uniform vec3 ink : source_color = vec3(0.06, 0.06, 0.1);

void fragment() {
	if (UV.x > reveal) {
		discard;
	}
	// färskt bläck glänser en stund
	float wet = smoothstep(0.06, 0.0, reveal - UV.x) * step(reveal, 0.999);
	// tryck och bläckflöde: lite ojämnt längs strecket
	float flow = 0.8 + 0.2 * sin(UV.x * 900.0 + UV.y * 7.0);
	ALBEDO = ink * flow;
	ROUGHNESS = mix(0.6, 0.1, wet);
	SPECULAR = mix(0.3, 0.8, wet);
}
