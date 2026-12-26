shader_type spatial;
// Pendelfönstret i moraklockans midja: mörkt trä därinne, pendelstången och den blanka mässingslinsen som
// svänger förbi (amp i radianer, 0 = stannad; period 2 s, sekundpendel). Ovalt, utanför kastas.
// half = fönstrets halva mått (m), pivot = pendelns upphängning över fönstrets mitt (m).
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"

instance uniform float amp = 0.06;
instance uniform float phase = 0.0;
instance uniform float rest = 0.0;
instance uniform vec2 half = vec2(0.055, 0.09);
instance uniform float pivot = 0.5;
instance uniform float bob_y = -0.02;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 e = UV * 2.0 - 1.0;
	e.y = -e.y;
	if (length(e) > 1.0) {
		discard;
	}
	vec2 p = e * half;
	float a = rest + amp * sin(TIME * 3.14159265 + phase);
	vec2 piv = vec2(0.0, pivot);
	float L = pivot - bob_y;
	vec2 dir = vec2(sin(a), -cos(a));
	vec2 bob = piv + dir * L;
	// mörkt trä inne i lådan, skugga mot kanterna
	vec3 c = vec3(0.07, 0.05, 0.035) * (0.8 + 0.4 * gnoise(vec2(p.x * 40.0, p.y * 4.0) + 3.0));
	c *= 0.55 + 0.45 * smoothstep(1.0, 0.3, length(e));
	// stången: platt mässing
	vec2 rp = p - piv;
	float along = dot(rp, dir);
	float across = abs(dot(rp, vec2(dir.y, -dir.x)));
	float aa = fwidth(p.x) * 1.2;
	float rod = (1.0 - smoothstep(0.0045, 0.0045 + aa, across)) * step(along, L);
	c = mix(c, vec3(0.55, 0.42, 0.2) * (0.75 + 0.25 * sign(dot(rp, vec2(dir.y, -dir.x)))), rod);
	// linsen: rund, välvd, med ett ljust skimmer upptill
	vec2 bq = p - bob;
	float br = length(bq) / 0.05;
	float lens = 1.0 - smoothstep(1.0, 1.0 + aa / 0.05, br);
	vec3 brass = mix(vec3(0.72, 0.56, 0.26), vec3(0.3, 0.21, 0.08), smoothstep(0.2, 1.0, br));
	brass += vec3(0.5, 0.42, 0.25) * smoothstep(0.35, 0.0, length(bq / 0.05 - vec2(-0.3, 0.35)));
	brass *= 1.0 - 0.25 * smoothstep(0.88, 0.97, br);
	c = mix(c, brass, lens);
	float rough = mix(0.8, 0.3, max(lens, rod));
	c = pow(c, vec3(2.2)); // färgerna ovan är sRGB
	c = mood_surface(c, wpos, rough);
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = max(lens, rod) * 0.7;
}
