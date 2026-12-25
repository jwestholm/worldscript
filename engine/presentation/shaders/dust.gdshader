shader_type spatial;
// Ett svävande dammkorn (motor): runt och mjukt, syns bara där ljus faller (ficklampan, fönster), aldrig i
// mörkret: inget omgivningsljus. Damm sprider ljuset framåt: det glittrar i motljus, svagare med ljuset i ryggen.
// COLOR.a = partikelns tona in/ut.
render_mode ambient_light_disabled, specular_disabled, depth_draw_never, cull_disabled, blend_add;

uniform vec4 tint : source_color = vec4(0.9, 0.86, 0.78, 1.0);
uniform float strength = 2.6;
uniform float opacity = 0.45; // genomskinliga: damm ska anas i ljuset, inte glittra som snö

void vertex() {
	// vänd mot kameran (partikel-billboard, behåller partikelns skala)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
	// närmast kameran tonas bort (stora suddiga korn framför ögat stör)
	float vd = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	COLOR.a *= smoothstep(0.35, 1.2, vd);
}

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d) * 2.0;
	float disc = 1.0 - smoothstep(0.0, 1.0, r); // helt mjukt, ingen skarp kant
	disc *= disc;
	ALBEDO = tint.rgb * strength;
	ALPHA = disc * COLOR.a * opacity;
}

void light() {
	// framåtspridning: ljuset bakom kornet (mot betraktaren) lyser upp det mest
	float fwd = max(dot(LIGHT, -VIEW), 0.0);
	float phase = 0.5 + 1.5 * pow(fwd, 6.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * phase;
}
