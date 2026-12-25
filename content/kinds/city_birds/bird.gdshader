shader_type spatial;
// Fåglar (city_birds): vingarnas spetsar (|x| stort) lyfts och sänks; INSTANCE_CUSTOM.a = fas, .r = slagtakt,
// .g = glid (0 = slår hela tiden, 1 = glider mest). COLOR = fjäderdräkten.
render_mode cull_disabled;

void vertex() {
	float ph = INSTANCE_CUSTOM.a * 6.2831;
	float rate = INSTANCE_CUSTOM.r;
	float glide = INSTANCE_CUSTOM.g;
	// glidperioder: vingarna stilla och lite uppåt
	float g = smoothstep(0.2, 0.6, sin(TIME * 0.7 + ph * 3.0) * glide + (glide > 0.5 ? 0.3 : -0.5));
	float flap = sin(TIME * rate + ph) * (1.0 - g) + 0.15 * g;
	float span = abs(VERTEX.x);
	VERTEX.y += flap * span * 0.9;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
}
