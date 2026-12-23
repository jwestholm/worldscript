shader_type canvas_item;
// Ett penseldrag eller spraystreck (painter.gd). UV.y går tvärs strecket (0..1). Målas förmultiplicerat.
render_mode blend_premul_alpha;

uniform float soft = 0.3;   // mjuk kant (spray) 0 = skarp
uniform float grain = 0.0;  // korn i färgen (sprayprickar, torr pensel)
uniform float seed = 0.0;
uniform float solid = 0.0;  // 1 = ingen kant (prickar, ytor)

float hash(vec2 p) {
	return fract(sin(dot(p + seed, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float a = COLOR.a;
	if (solid < 0.5) {
		float d = abs(UV.y * 2.0 - 1.0);
		a *= 1.0 - smoothstep(1.0 - max(soft, 0.02), 1.0, d);
		if (grain > 0.0) {
			// kornen syns mest i kanten, där sprayen är tunn
			float h = hash(floor(FRAGCOORD.xy));
			float edge = smoothstep(0.3, 1.0, d);
			a *= mix(1.0, step(h, 0.55 + 0.45 * (1.0 - edge)), grain);
		}
	} else if (grain > 0.0) {
		a *= mix(1.0, step(hash(floor(FRAGCOORD.xy)), 0.7), grain);
	}
	COLOR = vec4(COLOR.rgb * a, a);
}
