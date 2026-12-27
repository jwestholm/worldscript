shader_type spatial;
// Planglas i det moderna hemmets möbler (home_furn.gd: bordsskivor, vitrindörrar). Klart med lätt grön ton,
// blankt, tätare och speglande i flack vinkel (Fresnel). Vertexfärgens alfa = tätheten: glasets smala kanter
// får hög alfa och grönare färg, så att skivans tjocklek syns som på riktigt glas. Ett enkelt fejkat rum
// speglas (ljust uppåt, mörkt nedåt, ett par fönsterränder) så att glaset lever även utan reflektionsprob.
// (Kärl och lampglas använder home_clear_glass.gdshader.)
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.86, 0.94, 0.91);
uniform float base_alpha = 0.12;

void fragment() {
	vec3 n = normalize(NORMAL);
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);
	vec3 rw = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	float up = smoothstep(-0.35, 0.7, rw.y);
	vec3 env = mix(vec3(0.16, 0.15, 0.14), vec3(0.95, 0.96, 1.0), up);
	float ang = atan(rw.x, rw.z);
	float win = smoothstep(0.06, 0.0, abs(sin(ang * 1.5 + 0.6)) - 0.12) * smoothstep(-0.1, 0.25, rw.y) * (1.0 - smoothstep(0.55, 0.9, rw.y));
	env += vec3(1.0, 0.98, 0.94) * win * 0.9;
	vec3 col = COLOR.rgb * tint;
	ALBEDO = col * 0.4;
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.8;
	EMISSION = env * mix(0.04, 0.7, fres) * mix(vec3(1.0), col, 0.4) * 0.5;
	ALPHA = clamp(base_alpha * COLOR.a * 4.0 + fres * 0.55 + win * 0.06, 0.0, 0.95);
}
