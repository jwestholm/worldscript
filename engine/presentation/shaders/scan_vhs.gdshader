shader_type canvas_item;
// Skanningen efter ett skott (engine/player/remote_shots.gd): den frysta bilden som ett pausat VHS-band - grönstick,
// ränder som hoppar i sidled, linjer och lite oskärpa, olika varje gång (seed). Bara kosmetik: värdens mätning
// använder bara den gråa randens kärna, som ritas helt täckande ovanpå det här lagret.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float on = 0.0;          // 0..1
uniform float seed = 0.0;
uniform vec3 tint = vec3(0.55, 1.2, 0.6);
uniform float stripes = 0.2;     // andel rader som hoppar
uniform float shift = 0.03;      // hur långt de hoppar
uniform float blur = 1.5;        // mip-nivå
uniform float lines = 0.25;      // linjernas mörker

float h11(float x) { return fract(sin(x * 91.7 + seed * 13.1) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	float row = floor(uv.y * 72.0);
	float tt = floor(TIME * 12.0);
	float hop = step(1.0 - stripes, h11(row + tt * 7.3)) * on;
	uv.x += hop * (h11(row * 1.7 + tt) - 0.5) * shift;
	// ett brett band som vaggar långsamt i sidled (bandet slirar)
	float wob = sin(uv.y * 9.0 + TIME * 3.0 + seed) * 0.003 * on;
	uv.x += wob;
	float ca = 0.004 * on * (0.5 + h11(seed + 3.0));
	vec3 c;
	c.r = textureLod(screen_tex, uv + vec2(ca, 0.0), blur * on).r;
	c.g = textureLod(screen_tex, uv, blur * on).g;
	c.b = textureLod(screen_tex, uv - vec2(ca, 0.0), blur * on).b;
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 mono = vec3(lum) * tint;
	vec3 o = mix(c, mono, 0.75 * on);
	if (hop > 0.0) {
		o = mix(o, o * vec3(0.6, 1.3, 0.65) + vec3(0.0, 0.06, 0.02), 0.6);
	}
	float sl = 0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159 * 0.66);
	o *= 1.0 - lines * on * sl;
	float n = fract(sin(dot(FRAGCOORD.xy + tt, vec2(12.9898, 78.233))) * 43758.5453);
	o += (n - 0.5) * 0.06 * on;
	COLOR = vec4(o, 1.0);
}
