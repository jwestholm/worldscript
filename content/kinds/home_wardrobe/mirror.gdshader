shader_type spatial;
// Spegel i sovrummets möbler (PANG!: home_wardrobe, home_dresser, home_decor). Opakt glas som speglar en
// fejkad bild av ett ljust rum: golv nedåt, väggar runt om med ett fönsterljus, tak uppåt. Riktiga ljus ger
// blänk (låg råhet). Vertexfärgens alfa: 1 = spegelns framsida, 0 = slipad gröngrå kant.
render_mode specular_schlick_ggx;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 rw = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	float up = rw.y;
	vec3 floor_c = vec3(0.42, 0.31, 0.2);
	vec3 wall_c = vec3(0.78, 0.77, 0.74);
	vec3 ceil_c = vec3(0.92, 0.92, 0.91);
	vec3 env = mix(floor_c, wall_c, smoothstep(-0.45, -0.25, up));
	env = mix(env, ceil_c, smoothstep(0.45, 0.7, up));
	float ang = atan(rw.x, rw.z);
	float win = smoothstep(0.05, 0.0, abs(sin(ang * 0.5 + 0.9)) - 0.18) * smoothstep(-0.2, 0.0, up) * (1.0 - smoothstep(0.35, 0.5, up));
	env = mix(env, vec3(1.0, 0.99, 0.96) * 1.3, win);
	// mörkare fält (möbler, dörrkarm) så att spegelbilden inte blir platt
	float furn = smoothstep(0.02, 0.0, abs(sin(ang * 1.0 + 2.2)) - 0.35) * smoothstep(-0.25, -0.1, up) * (1.0 - smoothstep(0.05, 0.2, up));
	env = mix(env, vec3(0.35, 0.33, 0.3), furn * 0.6);
	float m = COLOR.a;
	ALBEDO = mix(COLOR.rgb * 0.5, COLOR.rgb * 0.04, m);
	ROUGHNESS = mix(0.35, 0.03, m);
	METALLIC = 0.0;
	SPECULAR = mix(0.5, 1.0, m);
	EMISSION = env * COLOR.rgb * 0.62 * m;
}
