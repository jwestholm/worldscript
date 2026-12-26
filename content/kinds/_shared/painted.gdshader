shader_type spatial;
// Målat eller oljat trä på gamla möbler (vertexfärgen är färgen): ådring som går längs y (stående virke),
// penseldrag i färgen, där färgen nötts ner syns träet, damm på det som vänder uppåt, smuts nedtill, och
// en svag relief i ådringen. wood = 0 målat, 1 oljat mörkt trä (ådringen syns tydligt, blankare).
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"

uniform float wood = 0.0;
uniform float wear = 0.4;
uniform float dust = 0.5;
uniform vec3 timber : source_color = vec3(0.42, 0.28, 0.16);

varying vec3 op;
varying vec3 wpos;
varying vec3 wn;

void vertex() {
	op = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(1.0 / 2.2)); // räkna i sRGB
	vec3 an = abs(NORMAL);
	// ådringen: årsringar som snedskurna band längs y, förvridna
	vec2 gp = vec2(op.x + op.z * 0.7, op.y);
	float warp = fbm2(gp * vec2(3.0, 0.4)) * 2.0;
	float rings = fract((gp.x * 15.0 + warp * 3.0 + sin(gp.y * 2.0 + gp.x * 5.0) * 0.6));
	float late = smoothstep(0.55, 0.95, rings) * (0.6 + 0.4 * gnoise(gp * vec2(30.0, 2.0)));
	float pores = gnoise(gp * vec2(160.0, 8.0));
	vec3 tw = pow(timber, vec3(1.0 / 2.2)) * (0.85 + 0.2 * fbm2(gp * vec2(1.5, 0.3)));
	tw = mix(tw, tw * 0.55, late * 0.7);
	vec3 c;
	float rough;
	if (wood > 0.5) {
		c = base * (0.82 + 0.3 * (1.0 - late * 0.8)) * (0.95 + 0.1 * pores);
		rough = 0.42 + 0.2 * late;
	} else {
		// färgen: penseldrag längs y, små nötta fläckar där träet syns
		float brush = gnoise(vec2(op.x * 70.0 + op.z * 50.0, op.y * 4.0));
		c = base * (0.95 + 0.07 * brush) * (1.0 - 0.06 * late);
		float n = fbm4(op.xy * 9.0 + op.z * 5.0 + 3.0);
		float worn = smoothstep(0.75 - wear * 0.25, 0.82 - wear * 0.25, n) * (0.4 + 0.6 * smoothstep(0.3, 0.0, op.y - 0.05) + 0.6 * an.y);
		c = mix(c, tw, worn * wear);
		rough = 0.62 - 0.1 * brush + 0.2 * worn;
	}
	// smuts nedtill, fläckar
	float st = smoothstep(0.62, 0.78, fbm4(op.xz * 3.0 + op.y * 2.5 + 11.0));
	c *= 1.0 - 0.18 * st * wear;
	c = mix(c, c * vec3(0.62, 0.58, 0.5), (1.0 - smoothstep(0.0, 0.3, op.y)) * 0.5 * wear);
	// damm uppåt
	float up = smoothstep(0.55, 0.95, wn.y);
	float dd = up * dust * (0.5 + 0.5 * fbm2(op.xz * 6.0));
	c = mix(c, vec3(0.52, 0.5, 0.46), dd * 0.65);
	rough = clamp(rough + dd * 0.3, 0.1, 1.0);
	c = pow(max(c, vec3(0.0)), vec3(2.2));
	c = mood_surface(c, wpos, rough);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	// relief i ådringen
	float h = late * (wood > 0.5 ? 0.5 : 0.15) + pores * 0.1;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * 0.003);
}
