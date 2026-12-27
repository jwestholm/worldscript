shader_type canvas_item;
// Färgsäker bild för en kamera som letar kulhål i en projicerad duk (skjutbanans colorsafe, samma formel):
// varje kanal lyfts floor + (1 - floor) * x^gamma, och färger med lite grönt (röda, blå, lila) får grönt upp
// mot green_ratio * max(R, B), blandat med green_mix. Ljusa färger ändras knappt; rött ser fortfarande rött ut.
// Kameran ser nästan bara grönt: nivå = 16 R^2.2 + 115 G^2.2 + 35 B^2.2 + 37.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float floor_v = 0.188;   // 48/255
uniform float gamma_v = 0.65;
uniform float green_ratio = 0.5;
uniform float green_mix = 0.6;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;   // sRGB som visas
	vec3 lifted = floor_v + (1.0 - floor_v) * pow(clamp(c, 0.0, 1.0), vec3(gamma_v));
	float want_g = green_ratio * max(lifted.r, lifted.b);
	float g = lifted.g < want_g ? mix(lifted.g, want_g, green_mix) : lifted.g;
	COLOR = vec4(lifted.r, g, lifted.b, 1.0);
}
