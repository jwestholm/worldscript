shader_type spatial;
// Skugga: svart och tät, men ytan böljar som rök (förskjuts längs normalen av rörligt brus) och fräts
// sönder av hål som öppnar och stänger sig; kanterna trasiga. Hål i stället för halvgenomskinligt: då
// syns inte delarna den är byggd av. Mjukheten kommer från röken runt omkring (smoke.gdshader).
render_mode unshaded, cull_back, depth_draw_opaque;
#include "res://engine/presentation/shaders/noise.gdshaderinc"
uniform float alpha = 1.0;
uniform float rim_k = 1.0;
uniform float cloud = 1.0;
uniform vec3 body_color = vec3(0.006, 0.005, 0.006); // pale: blekt grått (gengångare), annars svart skugga
uniform float glow = 0.0; // pale: ett svagt eget sken och ljus kant
varying vec3 wp;
void vertex() {
	vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = fbm2(vec2(w0.x * 2.3 + w0.z * 1.7, w0.y * 2.0 - TIME * 0.7));
	float n2 = gnoise(vec2(w0.y * 4.0 + TIME * 1.3, w0.x * 3.0 - w0.z * 3.0));
	VERTEX += NORMAL * (max(n - 0.45, 0.0) * 0.32 + (n2 - 0.5) * 0.025) * cloud;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float fres = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// brus i vyrymd (relativt figurens mitt): hålen går rakt igenom alla delar längs synlinjen
	vec3 vp = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	vec3 vo = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec2 q = vp.xy - vo.xy + vec2(MODEL_MATRIX[3].x + MODEL_MATRIX[3].z, 0.0) * 0.37;
	float smoke = fbm4(q * 2.4 + vec2(TIME * 0.25, -TIME * 0.8)); // ~0..1
	float holes = (fbm2(q * 4.5 + vec2(-TIME * 0.5, -TIME * 1.2)) - 0.5) + 0.6 * (gnoise(q * 11.0 + vec2(TIME * 0.9, -TIME * 2.0)) - 0.5);
	// tät mitt, kanten fräts bort; uppåt (huvudet, axlarna) glesare som rök som stiger
	// nära (en armlängd, två): delarna den är byggd av får inte synas. Kanten fräts upp i fint brus och
	// ljuskanten släcks, så att det bara blir ett svart, trasigt tomrum med en antydan om huvud och axel
	float near = 1.0 - smoothstep(1.2, 3.2, length(vo));
	float fine = (fbm2(q * 13.0 + vec2(TIME * 0.6, -TIME * 1.6)) - 0.5) * near;
	float dens = smoothstep(0.1, 0.6, fres + (smoke - 0.5) * 0.9 * cloud + fine * 1.1 - near * 0.12);
	dens *= mix(1.0, smoothstep(-0.3, -0.02, holes + fine * 0.6), 0.92 * cloud);
	dens *= 1.0 - 0.25 * smoothstep(1.4, 1.95, wp.y - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).y) * cloud;
	// tona in och ut genom att fräta (gles prickning), inte genom genomskinlighet
	float dither = hash12(floor(FRAGCOORD.xy)) * 0.6 + 0.2;
	if (dens * alpha < dither) {
		discard;
	}
	float rim = pow(1.0 - fres, 3.0) * smoothstep(0.02, 0.2, fres);
	ALBEDO = body_color * (1.0 - 0.35 * smoke) + vec3(0.04, 0.045, 0.055) * rim * rim_k * (1.0 - 0.85 * near) + body_color * rim * glow * 2.0;
}
