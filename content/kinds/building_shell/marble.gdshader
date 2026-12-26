shader_type spatial;
// Gamla marmortrappor (1912): vit-grå marmor med ådror, ett steg här och där utbytt (annan ton). Ett sekel
// av fötter har nött ned stegen i gångstråket och polerat dem blanka; kanterna mot väggarna är matta, dammiga
// och smutsiga. Kantstötar och porer. Vertexfärg från _marble_step: r = nötning (blankt), g = smuts (hörn,
// bakkant, sättsteg), b = stegets ton. Inga texturer: ådror och smuts räknas här.
#include "res://engine/presentation/shaders/noise.gdshaderinc"

uniform float seed = 0.0;
uniform float wood = 0.0;                          // 1 = målade trästeg (trähus) i stället för marmor
uniform vec3 paint = vec3(0.16, 0.2, 0.24);        // stegens färg (linjär): blågrå linoljefärg

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// ådror: smala dalar i ett vridet brusfält; fina sidoådror
float veins(vec2 p, float tone) {
	vec2 q = p * 1.3 + seed;
	vec2 warp = vec2(fbm4(q * 1.7), fbm4(q * 1.7 + 4.3)) - 0.5;
	float v = abs(fbm4(q + warp * 1.6 + vec2(tone * 7.0, 0.0)) - 0.5);
	float main = 1.0 - smoothstep(0.0, 0.018, v);
	float halo = (1.0 - smoothstep(0.0, 0.09, v)) * 0.35;
	float v2 = abs(gnoise(q * 6.0 + warp * 4.0) - 0.5);
	float fine = (1.0 - smoothstep(0.0, 0.012, v2)) * smoothstep(0.3, 0.7, fbm2(q * 2.0 + 3.0));
	return clamp(main + halo + fine * 0.5, 0.0, 1.0);
}

// treplanar: tre projektioner viktade efter normalen
float tri_veins(vec3 p, vec3 n, float tone) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return veins(p.zy, tone) * w.x + veins(p.xz, tone) * w.y + veins(p.xy, tone) * w.z;
}

float tri_noise(vec3 p, vec3 n, float f) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return gnoise(p.zy * f) * w.x + gnoise(p.xz * f) * w.y + gnoise(p.xy * f) * w.z;
}

void fragment() {
	float polish = clamp(COLOR.r, 0.0, 1.0);
	float dirt = clamp(COLOR.g, 0.0, 1.0);
	float tone = COLOR.b;
	vec3 n = normalize(wn);
	// grå trappmarmor (inte vit bordsmarmor): molnig grå sten, mörkare moln, ljusa och mörka ådror med låg
	// kontrast, fina korn. Vart femte steg är utbytt (lite varmare eller mörkare grå).
	vec3 base = vec3(0.4, 0.4, 0.39);
	if (tone > 0.82) base = vec3(0.5, 0.48, 0.44);
	else if (tone > 0.72) base = vec3(0.4, 0.41, 0.42);
	float cloud = fbm4(wp.xz * 2.2 + tone * 10.0 + seed);
	base *= 0.8 + 0.35 * cloud;
	float v = tri_veins(wp, n, tone);
	float v2 = tri_veins(wp * 1.7 + 3.1, n, tone + 0.37);
	vec3 c = mix(base, base * 0.62, v * 0.55);           // mörka ådror
	c = mix(c, vec3(0.66, 0.66, 0.64), v2 * 0.3);         // ljusa ådror (kalkspat)
	float grain = tri_noise(wp, n, 260.0);
	c *= 0.92 + 0.16 * grain;
	// nött: lite mörkare, fettig ton där fötterna gått; mattare och smutsigare kanter
	c = mix(c, c * vec3(0.9, 0.88, 0.84), polish * 0.5);
	// damm sedan 1989: tunt, fläckigt, inte i gångstråket (någon har gått här, och fukt drar in)
	float dust = (0.25 + 0.5 * fbm4(wp.xz * 1.5 + 2.0)) * (1.0 - polish * 0.8);
	vec3 dustc = vec3(0.42, 0.41, 0.39);
	c = mix(c, dustc, dust * 0.35);
	// smuts i hörn och mot sättsteget, mörkast i porer och ådror
	float grime = clamp(dirt * (0.6 + 0.6 * fbm4(wp.xz * 4.0 + wp.y)) + v * 0.15 * dirt, 0.0, 1.0);
	c = mix(c, vec3(0.22, 0.2, 0.17), grime * 0.7);
	// kantstötar och porer: små gropar, mörka i botten
	float pits = smoothstep(0.78, 0.9, tri_noise(wp, n, 55.0)) * (0.3 + 0.7 * smoothstep(0.4, 0.8, fbm2(wp.xz * 5.0)));
	c = mix(c, vec3(0.3, 0.28, 0.25), pits * 0.6);
	// fläckar: rost från räckets fötter, vattenränder
	float stain = smoothstep(0.72, 0.9, fbm4(wp.xz * 0.8 + 11.0)) * (1.0 - polish);
	c = mix(c, c * vec3(0.85, 0.75, 0.6), stain * 0.5);

	// relief: groparna, ådrorna lite insjunkna, mikrostruktur som slipas bort där det är nött
	float h = -pits * 1.0 - v * 0.15 + (tri_noise(wp, n, 140.0) - 0.5) * 0.5 * (1.0 - polish);
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * 0.0012);

	// utomhus (vertexfärgens alfa 0.5): lav i fläckar, mossa i fogar och mot kanterna, väderbiten och mörkare
	float outdoor = step(COLOR.a, 0.75);
	if (outdoor > 0.5) {
		c *= 0.82;
		float lichen = smoothstep(0.6, 0.75, fbm4(wp.xz * 6.0 + wp.y * 3.0 + 4.0)) * (1.0 - polish * 0.7);
		c = mix(c, vec3(0.55, 0.56, 0.45), lichen * 0.55);
		float moss = clamp(dirt * 1.3, 0.0, 1.0) * smoothstep(0.35, 0.7, fbm4(wp.xz * 9.0 + 2.0));
		c = mix(c, vec3(0.13, 0.17, 0.08), moss * 0.75);
		float wet = smoothstep(0.5, 0.8, fbm2(wp.xz * 0.8 + 13.0)) * 0.35;
		c *= 1.0 - wet;
		pits = max(pits, lichen * 0.3);
	}
	if (wood > 0.5) {
		// målade trästeg: linoljefärg som nötts ned i gångstråket och på nosen så att furan syns, ådring
		// längs stegen, mörka fogar mellan brädorna, smuts i hörnen
		vec2 gp = abs(n.y) > 0.5 ? wp.xz : (abs(n.x) > 0.5 ? wp.zy : wp.xy);
		float along_x = step(abs(dFdx(wp.x)) + abs(dFdy(wp.x)), abs(dFdx(wp.z)) + abs(dFdy(wp.z)));
		float gr = fbm2(vec2(gp.x * 1.5, gp.y * 26.0) + seed) * 0.6 + gnoise(vec2(gp.x * 3.0, gp.y * 70.0)) * 0.4;
		vec3 pine = vec3(0.34, 0.2, 0.09) * (0.8 + 0.4 * gr);
		vec3 pc = paint * (0.9 + 0.2 * fbm2(wp.xz * 3.0 + tone * 5.0));
		float worn = smoothstep(0.35, 0.85, polish + (fbm4(wp.xz * 9.0 + 3.0) - 0.5) * 0.5);
		c = mix(pc, pine, worn * 0.85);
		c = mix(c, vec3(0.06, 0.05, 0.04), grime * 0.6);
		c = mix(c, c * 0.8, dust * 0.3);
		pits = 0.0;
		ALBEDO = c;
		ROUGHNESS = clamp(mix(0.55, 0.35, worn) + grime * 0.3, 0.2, 1.0);
		SPECULAR = 0.3;
	} else {
	ALBEDO = c;
	// blankt där det är nött (polerat av fötter), matt och dammigt annars; smuts och damm mattar
	ROUGHNESS = clamp(mix(0.62, 0.14, polish) + dust * 0.25 + grime * 0.3 + pits * 0.3 + outdoor * 0.15, 0.1, 1.0);
	SPECULAR = mix(0.4, 0.65, polish);
	}
}
