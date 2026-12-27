shader_type spatial;
// Glas i det moderna hemmet (home_*): genomskinligt och lätt tonat, blankt med skarpa högdagrar. Kanter och
// flack vinkel blir tätare och speglar mer (Fresnel), så att formen syns som på riktigt glas. Ett enkelt
// fejkat rum speglas (ljust uppåt, mörkt nedåt, ett par fönsterljus) så att glaset lever även utan
// reflektionsprob. Dubbelväggiga kärl (utsida och insida) ger två lager, som riktigt glas.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.92, 0.97, 0.96, 1.0);
uniform float base_alpha = 0.12;
uniform float edge_alpha = 0.8;
uniform float glow = 0.0;
uniform vec3 glow_color : source_color = vec3(1.0, 0.8, 0.55);

void fragment() {
	vec3 n = normalize(NORMAL);
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);
	vec3 rv = reflect(-VIEW, n);
	vec3 rw = (INV_VIEW_MATRIX * vec4(rv, 0.0)).xyz;
	// fejkat rum: ljus himmel/tak uppåt, golv nedåt, två fönsterränder i sidled
	float up = smoothstep(-0.35, 0.7, rw.y);
	vec3 env = mix(vec3(0.16, 0.15, 0.14), vec3(0.95, 0.96, 1.0), up);
	float ang = atan(rw.x, rw.z);
	float win = smoothstep(0.06, 0.0, abs(sin(ang * 1.5 + 0.6)) - 0.12) * smoothstep(-0.1, 0.25, rw.y) * (1.0 - smoothstep(0.55, 0.9, rw.y));
	env += vec3(1.0, 0.98, 0.94) * win * 0.9;
	vec3 col = tint.rgb * COLOR.rgb;
	ALBEDO = col * 0.35;
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.75;
	float refl = mix(0.05, 0.85, fres);
	EMISSION = env * refl * mix(vec3(1.0), col, 0.35) * 0.55 + glow_color * glow;
	ALPHA = clamp(mix(base_alpha, edge_alpha, fres) * tint.a + win * 0.08 + glow * 0.3, 0.0, 1.0);
}
