shader_type spatial;
// Schematisk karta ritad över globens UV med kustlinjer, poler och gradnät.
#include "res://engine/presentation/shaders/noise.gdshaderinc"

float island(vec2 uv, vec2 center, vec2 extent, float slant) {
	vec2 p = uv - center;
	p.x -= p.y * slant;
	float coast = length(p / extent) + 0.16 * fbm4(uv * 115.0);
	return 1.0 - smoothstep(0.91, 1.0, coast);
}

void fragment() {
	vec2 p = UV;
	float land = island(p, vec2(0.21, 0.35), vec2(0.105, 0.15), -0.22);
	land = max(land, island(p, vec2(0.31, 0.65), vec2(0.067, 0.207), -0.21));
	land = max(land, island(p, vec2(0.64, 0.32), vec2(0.218, 0.115), 0.43));
	land = max(land, island(p, vec2(0.52, 0.52), vec2(0.076, 0.17), -0.14));
	land = max(land, island(p, vec2(0.84, 0.72), vec2(0.07, 0.074), 0.24));
	land = max(land, island(p, vec2(0.345, 0.21), vec2(0.046, 0.063), -0.2));
	land = max(land, smoothstep(0.9, 0.99, p.y + fbm4(p * 30.0) * 0.07));
	vec3 sea = vec3(0.25, 0.48, 0.57);
	vec3 paper = mix(vec3(0.62, 0.58, 0.3), vec3(0.75, 0.67, 0.39), fbm4(p * 75.0));
	vec2 grid = abs(fract(p * vec2(24.0, 12.0) + 0.5) - 0.5);
	float ink = 1.0 - smoothstep(0.009, 0.027, min(grid.x, grid.y));
	vec3 color = mix(sea, paper, land);
	ALBEDO = pow(color * (1.0 - ink * 0.37), vec3(2.2));
	ROUGHNESS = 0.69;
}
