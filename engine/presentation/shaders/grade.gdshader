shader_type canvas_item;
// Färgkorrigering över hela bilden (stämningarnas "grade"): mättnad, kontrast, ljus, ton, sepia, korn,
// vinjett, kromatisk aberration och flimmer. Allt 0/1 = ingen ändring.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform float brightness = 1.0;
uniform vec3 tint = vec3(1.0);
uniform float sepia = 0.0;
uniform float grain = 0.0;
uniform float vignette = 0.0;
uniform float aberration = 0.0;
uniform float flicker = 0.0;
uniform float time_s = 0.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	vec3 c;
	if (aberration > 0.0) {
		vec2 o = d * aberration * 0.012;
		c = vec3(texture(screen_tex, uv + o).r, texture(screen_tex, uv).g, texture(screen_tex, uv - o).b);
	} else {
		c = texture(screen_tex, uv).rgb;
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	c *= brightness * tint;
	vec3 sep = vec3(l * 1.07 + 0.03, l * 0.93 + 0.02, l * 0.72);
	c = mix(c, sep, sepia);
	c *= 1.0 - vignette * smoothstep(0.25, 0.8, length(d * vec2(1.25, 1.0)));
	if (grain > 0.0) {
		float g = h(floor(uv * vec2(960.0, 540.0)) + fract(time_s * 24.0) * 97.0) - 0.5;
		c += g * grain * 0.18;
	}
	if (flicker > 0.0) {
		c *= 1.0 - flicker * 0.12 * h(vec2(floor(time_s * 18.0), 3.0));
	}
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
