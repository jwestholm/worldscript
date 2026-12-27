shader_type spatial;
// Partiklar när något går sönder (ADR 0007): mjukt runt damm eller glittrande glasflisor.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform int kind = 0;               // 0 damm (mjukt, matt), 1 glitter (vasst, blänker), 2 flisa (ogenomskinlig)
uniform vec3 tint : source_color = vec3(0.85);

varying float vis;

void vertex() {
	// alltid mot kameran
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
	vis = COLOR.a;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (kind == 0) {
		float a = smoothstep(1.0, 0.0, r);
		ALBEDO = tint;
		ALPHA = a * a * 0.45 * vis;
		ROUGHNESS = 1.0;
	} else if (kind == 1) {
		// vass flisa: rombform som blänker
		float d = abs(p.x) * 1.3 + abs(p.y);
		float a = smoothstep(1.0, 0.8, d);
		ALBEDO = tint;
		EMISSION = vec3(0.5) * smoothstep(0.5, 0.0, d);
		ALPHA = a * 0.8 * vis;
		ROUGHNESS = 0.05;
		SPECULAR = 1.0;
	} else {
		float d = max(abs(p.x) * 1.6, abs(p.y));
		ALBEDO = tint;
		ALPHA = smoothstep(1.0, 0.85, d) * vis;
		ROUGHNESS = 0.8;
	}
}
