shader_type spatial;
// Ögon i mörkret (steget eyes): en liten reflex mot kameran, en het prick med ett mjukt sken runt. Ljuset kommer
// bara när ficklampan träffar (lit, sätts per bildruta); lid 0..1 är ögonlocket (1 = stängt, blinkar).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float lit = 0.0;
uniform float lid = 0.0;
uniform float half_m = 0.035; // halva fyrkantens sida i meter (innan den växer med avståndet)
uniform vec3 tint = vec3(0.7, 0.05, 0.02); // två små röda prickar (vita glober såg overkliga ut)
varying float sc;
varying float dist;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	// skenet växer med avståndet (som i ett objektiv), men själva reflexen håller sig till en bildpunkt eller två,
	// så att två ögon på några meters håll fortfarande är två
	dist = length(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD);
	sc = max(1.0, dist / 2.0);
	VERTEX *= sc;
}
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * half_m * sc; // meter
	float open = max(1.0 - lid, 0.0);
	float rh = max(0.0028, dist * 0.0008);
	// ögonlocket kniper ihop reflexen uppifrån och nerifrån (lite mandelform, inte en rund lampa)
	vec2 q = vec2(p.x, p.y / max(open * 0.65, 0.02)) / rh;
	float core = exp(-dot(q, q) * 0.69);
	vec2 h = p / (half_m * sc);
	float halo = exp(-dot(h, h) * 18.0) * 0.025 * open;
	ALBEDO = tint * (core * 2.2 + halo) * lit;
}
