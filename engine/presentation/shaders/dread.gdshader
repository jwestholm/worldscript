shader_type canvas_item;
// Rädsla (engine/player/dread.gd): synfältet drar ihop sig och pulserar med hjärtat, färgen dras ur, och nära
// en närvaro kommer bildfel: gröna ränder och ett suddigt parti, som på fotona från Säter.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float level = 0.0;     // 0..1
uniform float beat = 0.0;      // 0..1, toppen av hjärtslaget
uniform float glitch = 0.0;    // 0..1
uniform vec3 glitch_mul = vec3(0.55, 1.25, 0.6); // rändernas färg (grönt som i Säter; grått = vec3(0.9))
uniform vec3 glitch_add = vec3(0.0, 0.05, 0.02);
uniform vec3 glitch_cast = vec3(0.85, 1.08, 0.88); // tonen över hela bilden medan det pågår
uniform float seed = 0.0;
uniform vec2 blur_at = vec2(0.5);
uniform float ache = 0.0;      // 0..1 huvudvärk: kanterna blir suddiga och bilden pulserar

float h11(float x) { return fract(sin(x * 91.7 + seed) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	// ränder: tunna vågräta band som hoppar i sidled, grönstick
	float band = 0.0;
	if (glitch > 0.0) {
		float row = floor(uv.y * 90.0);
		float tt = floor(TIME * 14.0);
		float on = step(1.0 - glitch * 0.22, h11(row + tt * 7.3));
		band = on;
		uv.x += on * (h11(row * 1.7 + tt) - 0.5) * 0.04 * glitch;
	}
	// suddigt parti kring närvaron
	float bd = length((uv - blur_at) * vec2(1.6, 1.0));
	float blur = glitch * (1.0 - smoothstep(0.05, 0.28, bd));
	float edge_r = length((SCREEN_UV - 0.5) * vec2(1.25, 1.0));
	blur = max(blur, ache * smoothstep(0.15, 0.55, edge_r) * (0.8 + 0.2 * sin(TIME * 2.2)));
	vec3 c = textureLod(screen_tex, uv, blur * 4.5).rgb;
	if (band > 0.0) {
		c = mix(c, c * glitch_mul + glitch_add, 0.85);
	}
	// grön ton över hela bilden när det är som värst
	c = mix(c, c * glitch_cast, glitch * 0.35);
	// färgen dras ur och synfältet drar ihop sig, med hjärtslaget
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(lum), level * 0.4);
	vec2 q = (SCREEN_UV - 0.5) * vec2(1.25, 1.0);
	float r = length(q);
	float inner = 0.6 - level * 0.3 - beat * level * 0.05;
	float vig = mix(1.0, 0.1, smoothstep(inner, inner + 0.5, r));
	c *= mix(1.0, vig, level);
	COLOR = vec4(c, 1.0);
}
