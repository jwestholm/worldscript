shader_type spatial;
// 3D-läge (motor, av som standard): världen ritas en gång från mittögat; den här skärmtäckande ytan bygger två
// ögons bilder ur färgen och djupbufferten. Parallaxen är noll vid zero_m (skärmplanet), korsad (framför skärmen)
// närmare och okorsad (bakom) längre bort, högst disp_px bildpunkter. Lägen:
//   1 anaglyf röd/grön (grön lins vänster öga, röd höger: som skjutbanans glasögon), gråskalan bevaras
//   2 anaglyf röd/cyan (röd lins vänster, cyan höger), halvfärg
//   3 radvis (passiva polariserade 3D-skärmar: jämna rader vänster öga, udda höger)
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform int mode = 1;
uniform float disp_px = 4.0;
uniform float zero_m = 3.0;
uniform bool rows_swap = false;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0); // hela skärmen, oavsett kamera
}

float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

// parallax i uv för en punkt på avståndet z: + för vänster öga
float parallax(float z, float px_w) {
	float p = clamp(1.0 - zero_m / max(z, 0.05), -1.5, 1.0); // nära: negativt (korsat), långt: mot 1
	return p * disp_px * 0.5 * px_w;
}

vec3 eye_view(vec2 uv, float side, mat4 inv_proj, float px_w) {
	// bakåt: djupet där pixeln hamnar ungefär (två steg räcker för några bildpunkter)
	float z = lin_depth(uv, inv_proj);
	vec2 q = uv + vec2(side * parallax(z, px_w), 0.0);
	z = lin_depth(q, inv_proj);
	q = uv + vec2(side * parallax(z, px_w), 0.0);
	return texture(screen_tex, clamp(q, vec2(0.0), vec2(1.0))).rgb;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float px_w = 1.0 / VIEWPORT_SIZE.x;
	vec3 l = eye_view(uv, 1.0, INV_PROJECTION_MATRIX, px_w);
	vec3 r = eye_view(uv, -1.0, INV_PROJECTION_MATRIX, px_w);
	vec3 c;
	if (mode == 1) {
		float ll = dot(l, vec3(0.299, 0.587, 0.114));
		float rl = dot(r, vec3(0.299, 0.587, 0.114));
		c = vec3(rl, ll, 0.5 * (ll + rl));
	} else if (mode == 2) {
		float ll = dot(l, vec3(0.299, 0.587, 0.114));
		c = vec3(ll, r.g, r.b);
	} else {
		bool even = mod(floor(FRAGCOORD.y), 2.0) < 0.5;
		c = (even != rows_swap) ? l : r;
	}
	ALBEDO = c;
}
