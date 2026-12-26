shader_type spatial;
// Åldrade föremål (motor): vertexfärgen med det som årtionden i ett övergivet hus gör med allt. Damm på det
// som vänder uppåt, smuts och fukt nedtill (objektets y, origo vid golvet), fläckar, fina repor, färgen
// skiftar lite över ytan, glansen är ojämn och ytan har en svag relief. Inga texturer: brus i objektrymd,
// varje föremål får sitt eget mönster ur sin plats i världen.
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"
uniform float rough = 0.75;
uniform float dust = 0.6;     // hur dammigt (0..1)
uniform float grime = 0.85;     // smuts nedtill och fläckar (0..1)
varying vec3 op;
varying vec3 wn;
varying float sd;
varying vec3 wp;

void vertex() {
	op = VERTEX;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 o = MODEL_MATRIX[3].xyz;
	sd = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453) * 40.0;
}

void fragment() {
	vec3 an = abs(NORMAL);
	vec3 p = op + vec3(sd);
	vec3 c = COLOR.rgb;
	// färgen skiftar över ytan (blekt, smutsad) och ett fint korn
	float lo = fbm2(p.xz * 2.2 + p.y * 1.3);
	c *= 0.88 + 0.2 * lo + 0.05 * (gnoise(p.xy * 60.0 + p.z * 31.0) - 0.5);
	// fläckar: oregelbundna, mörkare och brunare
	float sn = fbm4(p.xz * 2.4 + p.y * 2.0 + 7.0);
	float st = smoothstep(0.56, 0.72, sn) * grime;
	c = mix(c, c * vec3(0.6, 0.52, 0.4), st * 0.75);
	// fuktringar: en mörkare kant runt fläcken, där vattnet torkade (syns mest på ljusa, liggande ytor)
	float ring = (smoothstep(0.53, 0.56, sn) - smoothstep(0.56, 0.6, sn)) * grime;
	c *= 1.0 - ring * 0.35;
	// smuts nedtill (fukt och golvdamm stänker upp)
	float low = 1.0 - smoothstep(0.0, 0.35, op.y);
	c = mix(c, c * vec3(0.6, 0.57, 0.5), low * grime * 0.6);
	// repor: fina ljusa linjer i slumpade riktningar
	vec2 sq = (an.y > 0.5 ? p.xz : (an.x > 0.5 ? p.zy : p.xy)) * vec2(1.0, 7.0);
	float scr = smoothstep(0.93, 0.98, gnoise(sq * 18.0)) * smoothstep(0.4, 0.7, fbm2(sq * 0.6));
	c = mix(c, c * 1.25 + 0.04, scr * 0.5);
	// damm på det som vänder uppåt: grått, matt, i drivor
	float up = smoothstep(0.55, 0.95, wn.y);
	// stämningens förfall lägger på damm (natten i ett övergivet hus), minnet tar bort det
	float dust_k = clamp(dust + ws_decay * 0.25 - ws_memory * 0.3, 0.0, 1.0);
	float dd = up * dust_k * (0.55 + 0.45 * fbm2(p.xz * 5.0));
	c = mix(c, vec3(0.5, 0.48, 0.44) * (0.9 + 0.2 * lo), dd * 0.7);
	float rg = clamp(rough + 0.15 * dd + 0.1 * st - 0.1 * scr + 0.08 * (lo - 0.5), 0.15, 1.0);
	c = mood_surface(c, wp, rg);
	ALBEDO = c;
	ROUGHNESS = rg;
	SPECULAR = mix(0.35, 0.1, smoothstep(0.8, 0.92, rough)); // tyg och matta ytor: nästan ingen glans (himlen speglas annars blå i flack vinkel)
	// svag relief: bucklor och ojämnheter fångar släpljuset från lampan
	float h = fbm2(sq * 3.0) * 0.6 + st * 0.3 - scr * 0.2;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * 0.004);
}
