shader_type spatial;
// Trådglas i ett titthål, översprejat. Smutsigt glas (fläckar, rinnränder, fingeravtryck) med trådnät i;
// sprejfärg i ett par snabba drag: tät mitt, dimmig kant (sprut i små prickar), rinningar nedåt där färgen
// låg tjockt. Glipor där man kan lysa in. UV 0..1 över glaset (u åt sidan, v nedåt). Inga texturer: allt räknas.
render_mode blend_mix, cull_disabled, depth_draw_always;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform vec4 paint : source_color = vec4(0.6, 0.07, 0.06, 1.0);
uniform float spray = 0.6;
uniform vec2 size = vec2(0.26, 0.32); // glasets mått i meter (för nätet och sprutet)
instance uniform float seed = 0.0;

float h1(float x) { return fract(sin(x * 78.233 + seed * 9.1) * 43758.5453); }

// ett sprejdrag: mittlinjens höjd vid x (vinglig hand), och dragets bredd
float path_y(float x, float k) {
	float a = (h1(k) - 0.5) * 1.1;
	float y0 = 0.15 + h1(k + 1.0) * 0.7;
	return y0 + (x - 0.5) * tan(a) + sin(x * (3.0 + h1(k + 2.0) * 4.0) + k * 5.0) * 0.05 + (gnoise(vec2(x * 4.0, k * 3.1)) - 0.5) * 0.08;
}
float path_w(float x, float k) {
	return (0.07 + 0.08 * h1(k + 4.0)) * (0.6 + 0.8 * gnoise(vec2(x * 2.5 + k * 7.0, k)));
}

// täthet från alla drag: gaussisk kärna och svans (sprejdimma), summerad
float density(vec2 p, float passes) {
	float acc = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i) * 3.7;
		if (float(i) >= passes) break;
		float d = p.y - path_y(p.x, k);
		float w = path_w(p.x, k);
		// dragen börjar och slutar inte exakt vid kanten: burken trycks in och släpps
		float x0 = h1(k + 6.0) * 0.25 - 0.1;
		float x1 = 1.1 - h1(k + 7.0) * 0.25;
		float span = smoothstep(x0, x0 + 0.08, p.x) * (1.0 - smoothstep(x1 - 0.08, x1, p.x));
		acc += span * (exp(-d * d / (w * w)) * 2.4 + exp(-d * d / (w * w * 6.0)) * 0.35);
	}
	return 1.0 - exp(-acc);
}

void fragment() {
	vec2 p = UV;
	vec2 m = p * size; // meter
	// glaset: grått, smutsigt, mer smuts nedtill och i rinnränder
	float dirt = fbm4(m * 9.0 + seed) * 0.6 + smoothstep(0.4, 1.0, p.y) * 0.3;
	float runs = smoothstep(0.6, 0.95, gnoise(vec2(m.x * 40.0, seed))) * smoothstep(0.2, 1.0, p.y);
	vec3 col = mix(vec3(0.33, 0.35, 0.33), vec3(0.24, 0.22, 0.18), dirt);
	float alpha = 0.22 + dirt * 0.35 + runs * 0.2;
	float rough = 0.08 + dirt * 0.5;
	// trådnätet (25 mm rutor), tunn mörk tråd, lite ojämnt
	vec2 g = m / 0.025 + vec2(gnoise(m * 7.0), gnoise(m * 7.0 + 3.0)) * 0.08;
	vec2 gf = abs(fract(g) - 0.5);
	float wire = 1.0 - smoothstep(0.035, 0.07, min(gf.x, gf.y));
	col = mix(col, vec3(0.12, 0.12, 0.12), wire * 0.8);
	alpha = max(alpha, wire * 0.85);
	// sprejfärgen: två till fyra drag
	float passes = 1.0 + floor(spray * 4.0);
	float dens = density(p, passes);
	dens *= 0.8 + 0.35 * fbm4(p * 5.0 + seed); // ojämnt tryck
	// sprut: små prickar där dimman är tunn; tätt blir heltäckande
	float spk = hash12(floor(m * 1100.0) + seed);
	float spk2 = hash12(floor(m * 420.0) + seed + 3.0);
	float solid = smoothstep(0.55, 0.8, dens);
	float mist = step(1.0 - dens * 0.55, spk) * step(0.1, dens) + step(0.985 - dens * 0.15, spk2) * step(0.03, dens);
	// rinningar: tunna stråk nedåt under dragens täta mitt, smalnar av och slutar i en droppe
	float drip = 0.0;
	float colw = 1.0 / 30.0;
	float ci = floor(p.x / colw);
	for (int i = 0; i < 4; i++) {
		float k = float(i) * 3.7;
		if (float(i) >= passes) break;
		float on = step(0.62, h1(ci * 1.37 + k * 11.0 + 40.0));
		float xc = (ci + 0.3 + 0.4 * h1(ci + k + 41.0)) * colw;
		float ys = path_y(xc, k) + path_w(xc, k) * 0.4;
		float len = 0.05 + h1(ci + k + 43.0) * 0.3 * spray;
		float t = (p.y - ys) / len;
		float wdt = 0.0035 * (1.0 - 0.5 * clamp(t, 0.0, 1.0));
		float inx = 1.0 - smoothstep(wdt * 0.6, wdt, abs(p.x - xc));
		float bead = 1.0 - smoothstep(0.004, 0.007, length(vec2(p.x - xc, (p.y - ys - len) * 0.8)));
		drip = max(drip, on * max(inx * step(0.0, t) * step(t, 1.0), bead));
	}
	float pc = clamp(max(solid, max(mist * 0.85, drip)), 0.0, 1.0);
	// tunnare färg är ljusare och mer genomskinlig, tjock färg mörkare (och rinner)
	vec3 pcol = paint.rgb * (0.8 + 0.25 * gnoise(p * 40.0)) * mix(1.1, 0.85, smoothstep(0.8, 1.0, dens) + drip * 0.5);
	col = mix(col, pcol, pc);
	alpha = mix(alpha, mix(0.75, 0.98, solid + drip), pc);
	rough = mix(rough, 0.55, pc);
	float spec = mix(0.6, 0.25, pc);
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
	ROUGHNESS = rough;
	SPECULAR = spec;
}
