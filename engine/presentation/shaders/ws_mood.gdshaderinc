// Stämningarnas globala parametrar (engine/presentation/mood.gd). Inkludera i en kinds shader:
//   #include "res://engine/presentation/shaders/ws_mood.gdshaderinc"
// och anropa mood_surface(albedo, wp, rough) i fragment(). Alla värden är 0 när ingen stämning är satt,
// så shadern ser ut som vanligt utan stämning.
global uniform float ws_age;    // ålder: blekning, gulning, fläckar
global uniform float ws_decay;  // förfall: fukt, mögel, flagor
global uniform float ws_dark;   // mörker: inget eget ljus i lampor, kallare
global uniform float ws_memory; // minne: varmt blekt, mjukt
global uniform float ws_fear;   // skräck: kallt, avmättat, fläckar som rör sig
global uniform float ws_wet;    // väta
global uniform float ws_ghost;  // spöklikhet för uppenbarelser (styrka på kantljus och upplösning)
global uniform vec4 ws_tint;    // färgton över ytor

float ws_hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float ws_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ws_hash(i), ws_hash(i + vec2(1, 0)), f.x), mix(ws_hash(i + vec2(0, 1)), ws_hash(i + vec2(1, 1)), f.x), f.y);
}

// Ytans färg och råhet efter stämningen. wp = världsposition (fläckarnas läge), v = höjdled 0..1 på väggen.
vec3 mood_surface(vec3 c, vec3 wp, inout float m_rough) {
	float n = ws_noise(wp.xz * 1.7 + wp.y * 0.9) * 0.6 + ws_noise(wp.xz * 6.0 + wp.y * 4.0) * 0.4;
	// ålder: gulnar och bleks, fläckar
	c = mix(c, c * vec3(1.02, 0.97, 0.82), ws_age * 0.6);
	c *= 1.0 - ws_age * 0.25 * smoothstep(0.6, 0.8, n);
	// förfall: fuktränder nedtill, mörka mögelfläckar
	float damp = smoothstep(0.9, 0.0, wp.y - floor(wp.y / 2.8) * 2.8) * smoothstep(0.35, 0.7, n);
	c = mix(c, c * vec3(0.55, 0.55, 0.45), ws_decay * damp);
	c *= 1.0 - ws_decay * 0.5 * smoothstep(0.72, 0.8, n);
	// skräck: avmättat, kallt, fläckarna mörknar
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(l) * vec3(0.85, 0.92, 1.0), ws_fear * 0.55);
	c *= 1.0 - ws_fear * 0.3 * smoothstep(0.62, 0.75, n);
	// minne: varmt och blekt
	c = mix(c, vec3(l) * vec3(1.12, 0.98, 0.78) + 0.04, ws_memory * 0.6);
	// väta: mörkare och blankare
	c *= 1.0 - ws_wet * 0.3;
	m_rough = mix(m_rough, m_rough * 0.35, ws_wet);
	return c * ws_tint.rgb;
}

// Uppenbarelse: genomskinlighet och kantljus. Returnerar alfa; emission läggs i em.
float mood_ghost(vec3 normal, vec3 view, vec3 wp, float t, out vec3 em) {
	float fr = pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), 2.5);
	float n = ws_noise(wp.xy * 3.0 + vec2(0.0, t * 0.6)) * 0.5 + ws_noise(wp.zy * 7.0 - vec2(t * 0.3, 0.0)) * 0.5;
	em = vec3(0.55, 0.62, 0.7) * fr * (0.6 + ws_ghost);
	return clamp((0.18 + fr * 0.9) * smoothstep(0.15, 0.5, n + 0.25), 0.0, 1.0);
}
