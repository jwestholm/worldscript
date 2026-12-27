shader_type spatial;
// Induktionshällens svarta glas (kitchen_unit): fyra kokzoner som tunna grå ringar och en rad med
// pekknappar framtill, ritade ur hällens egna koordinater (ingen textur). Bara ovansidan har tryck.
render_mode specular_schlick_ggx;

uniform vec2 center = vec2(0.0, 0.0);
uniform float on = 0.0;

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

float ring(vec2 p, vec2 c, float r, float w) {
	float d = abs(length(p - c) - r);
	float aa = fwidth(d) + 0.0002;
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + aa, d);
}

float dot_at(vec2 p, vec2 c, float r) {
	float d = length(p - c);
	return 1.0 - smoothstep(r, r + fwidth(d) + 0.0002, d);
}

void fragment() {
	vec3 col = vec3(0.012, 0.012, 0.014);
	float glow = 0.0;
	if (ln.y > 0.9) {
		vec2 p = lp.xz - center;
		float m = 0.0;
		m = max(m, ring(p, vec2(-0.14, -0.09), 0.1, 0.0022));
		m = max(m, ring(p, vec2(0.15, -0.1), 0.08, 0.0022));
		m = max(m, ring(p, vec2(-0.15, 0.115), 0.08, 0.0022));
		m = max(m, ring(p, vec2(0.13, 0.1), 0.095, 0.0022));
		// små hörnmarkeringar i zonernas mitt
		m = max(m, ring(p, vec2(-0.14, -0.09), 0.012, 0.0015) * 0.6);
		m = max(m, ring(p, vec2(0.13, 0.1), 0.012, 0.0015) * 0.6);
		// pekfältet framtill: en rad punkter och en lång reglage-list
		for (int i = 0; i < 4; i++) {
			m = max(m, dot_at(p, vec2(-0.22 + float(i) * 0.03, 0.225), 0.0045));
		}
		float slider = step(abs(p.x - 0.08), 0.1) * step(abs(p.y - 0.225), 0.0012);
		m = max(m, slider);
		col = mix(col, vec3(0.45, 0.45, 0.46), m);
		glow = on * dot_at(p, vec2(-0.22, 0.225), 0.0045);
	}
	ALBEDO = col;
	ROUGHNESS = 0.07;
	SPECULAR = 0.65;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.04;
	EMISSION = vec3(1.0, 0.25, 0.1) * glow * 2.0;
}
