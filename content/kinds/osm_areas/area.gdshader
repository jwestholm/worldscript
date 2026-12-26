shader_type spatial;
// Stadens ytor (kinden osm_areas). COLOR.rgb = färg, COLOR.a = slag/16: 0 gräs, 1 park, 2 skog, 3 parkering,
// 4 idrottsplan, 5 lekplats, 6 torg/gågata (sten), 7 perrong/betong, 8 sand, 9 industri, 10 järnvägsmark (grus),
// 11 byggplats, 12 kyrkogård, 13 odling, 14 bostadsgård, 15 stadsmark, 16 omland (åkrar och skog, långt bort). UV = meter längs ytans långa axel, UV2 = halva längd och bredd.
render_mode cull_disabled;
#include "res://engine/presentation/shaders/noise.gdshaderinc"

varying vec3 wp;
varying vec2 he;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	he = UV2;
}

void fragment() {
	float k = floor(COLOR.a * 16.0 + 0.5);
	vec3 c = COLOR.rgb;
	float n = fbm2(wp.xz * 0.12);
	float fine = gnoise(wp.xz * 4.0);
	float paint = 0.0;
	float rough = 0.92;
	if (k > 15.5) {
		// omland: åkerlappar (förvrängt rutnät ~250 m) i olika gröda, skogspartier där bruset är högt
		vec2 q = wp.xz + 160.0 * vec2(fbm2(wp.xz * 0.0011), fbm2(wp.xz * 0.0011 + 9.0));
		vec2 cell = floor(q / vec2(260.0, 180.0));
		float h = hash12(cell);
		vec3 crop = h < 0.3 ? vec3(0.62, 0.56, 0.3) : (h < 0.55 ? vec3(0.36, 0.46, 0.2) : (h < 0.7 ? vec3(0.42, 0.33, 0.22) : vec3(0.44, 0.48, 0.24)));
		vec2 f = fract(q / vec2(260.0, 180.0));
		float edge = 1.0 - smoothstep(0.0, 0.025, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		float rows = 0.5 + 0.5 * sin(q.x * 1.4 + h * 30.0);
		c = crop * (0.88 + 0.12 * rows * (1.0 - smoothstep(30.0, 300.0, length(wp.xz - CAMERA_POSITION_WORLD.xz) * 0.05))) * (0.85 + 0.25 * n);
		c = mix(c, vec3(0.2, 0.26, 0.12), edge * 0.7);
		float forest = smoothstep(0.52, 0.56, fbm2(wp.xz * 0.0009 + 3.7));
		vec3 fc = vec3(0.09, 0.15, 0.07) * (0.7 + 0.6 * gnoise(wp.xz * 0.12)) * (0.8 + 0.4 * n);
		c = mix(c, fc, forest);
	} else if (k < 1.5) {
		// klippt gräs: ränder från gräsklipparen
		c *= 0.82 + 0.3 * n + 0.06 * fine;
		c *= 1.0 + 0.07 * sign(sin(UV.x * 1.1));
	} else if (k < 2.5) {
		c *= 0.7 + 0.5 * n;
	} else if (k < 3.5) {
		// parkering: asfalt, rutor 2,5 m längs ytans axel med körgång var 16:e meter
		c *= 0.88 + 0.2 * n + 0.05 * fine;
		float row = fract(UV.y / 16.0);
		float stall = step(abs(fract(UV.x / 2.5) - 0.5), 0.02) * (step(row, 0.31) + step(0.69, row));
		paint = stall * step(abs(UV.y) + 1.0, he.y) * step(abs(UV.x) + 1.0, he.x);
	} else if (k < 4.5) {
		// planen: kantlinje, mittlinje, mittcirkel
		c *= 0.9 + 0.15 * n;
		c *= 1.0 + 0.06 * sign(sin(UV.x * 0.6));
		float bx = step(abs(abs(UV.x) - (he.x - 1.5)), 0.06) * step(abs(UV.y), he.y - 1.5);
		float by = step(abs(abs(UV.y) - (he.y - 1.5)), 0.06) * step(abs(UV.x), he.x - 1.5);
		float mid = step(abs(UV.x), 0.06) * step(abs(UV.y), he.y - 1.5);
		float circ = step(abs(length(UV) - min(9.15, he.y * 0.3)), 0.07);
		paint = max(max(bx, by), max(mid, circ));
	} else if (k < 5.5) {
		c *= 0.85 + 0.3 * fine;
	} else if (k < 6.5) {
		// sten i fiskbensmönster
		vec2 q = wp.xz / vec2(0.3, 0.15);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 f = fract(q);
		// stenarna tonar mot sitt medelvärde när de blir mindre än en pixel (annars moaré i bågar på håll)
		float sfade = smoothstep(0.03, 0.09, length(fwidth(wp.xz)));
		float j = max(step(0.9, f.x), step(0.85, f.y));
		c *= mix(0.85 + 0.25 * fract(sin(dot(floor(q), vec2(12.9, 78.2))) * 437.5), 0.975, sfade);
		c = mix(c, c * 0.6, mix(j, 0.24, sfade));
		// granit: stenarna i lite olika varma och kalla grå, mjuka fläckar av slitage och fukt (inget rutnät: det
		// blir jätteplattor på håll när de små stenarna smälter ihop)
		float hs = mix(fract(sin(dot(floor(q), vec2(41.3, 17.9))) * 917.1), 0.5, sfade);
		c *= mix(vec3(1.0), vec3(1.05, 1.0, 0.94), step(0.7, hs)) * mix(vec3(1.0), vec3(0.94, 0.97, 1.03), step(hs, 0.25));
		c *= 0.9 + 0.16 * n;
		// band av mörk granit i ett 7 m-rutnät längs ytans axlar (torgmönster som syns på håll), kantutjämnade
		vec2 gq = abs(fract(UV / 7.0) - 0.5) * 7.0;
		vec2 gw = max(fwidth(UV), vec2(0.001));
		vec2 gb = 1.0 - smoothstep(vec2(0.21) - gw, vec2(0.21) + gw, gq);
		c = mix(c, c * vec3(0.62, 0.63, 0.66), max(gb.x, gb.y) * 0.6);
	} else if (k < 7.5) {
		float pj = max(step(0.97, fract(wp.x / 2.0)), step(0.97, fract(wp.z / 2.0)));
		c *= (0.9 + 0.12 * n) * (1.0 - 0.2 * pj);
		paint = step(abs(abs(UV.y) - (he.y - 0.4)), 0.12);
	} else if (k < 8.5) {
		c *= 0.9 + 0.15 * fine + 0.1 * n;
	} else if (k < 9.5) {
		// industrimark: oregelbundna fält (~45 m, förvrängt rutnät) av asfalt med parkeringsrutor, betong, grus
		// och gräs; mörka fläckar av olja och slitage
		vec2 q = wp.xz + 18.0 * vec2(fbm2(wp.xz * 0.02), fbm2(wp.xz * 0.02 + 5.0));
		vec2 cell = floor(q / 45.0);
		float h = hash12(cell + 3.1);
		vec2 f = fract(q / 45.0);
		float edge = smoothstep(0.0, 0.03, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		vec3 asphalt = vec3(0.25, 0.25, 0.26);
		vec3 concrete = vec3(0.55, 0.54, 0.51);
		vec3 gravel = vec3(0.47, 0.43, 0.37);
		vec3 grass = vec3(0.3, 0.38, 0.17);
		vec3 base = h < 0.42 ? asphalt : (h < 0.62 ? concrete : (h < 0.82 ? gravel : grass));
		base *= 0.85 + 0.3 * n;
		if (h < 0.42) {
			// parkeringsrutor 2,7 m i rader längs fältet
			float row = fract(q.y / 16.0);
			float stall = step(abs(fract(q.x / 2.7) - 0.5), 0.025) * (step(row, 0.3) + step(0.7, row));
			paint = stall * edge * step(0.75, hash12(cell + 9.0)) * 0.7;
			base *= 1.0 - 0.18 * smoothstep(0.55, 0.62, fbm2(wp.xz * 0.15));
		} else if (h < 0.62) {
			// betongplattor 5 m med fogar
			float j = max(step(0.97, fract(q.x / 5.0)), step(0.97, fract(q.y / 5.0)));
			base *= 1.0 - 0.15 * j;
		} else if (h < 0.82) {
			base *= 0.8 + 0.4 * fine;
		}
		// kanten mellan fälten: en remsa gräs och lite skräp (övergången ser annars ritad ut)
		c = mix(grass * (0.8 + 0.3 * n), base, edge);
	} else if (k < 10.5) {
		c *= 0.75 + 0.5 * gnoise(wp.xz * 7.0);
	} else if (k < 11.5) {
		c *= 0.7 + 0.5 * n;
	} else if (k < 12.5) {
		c *= 0.85 + 0.25 * n;
		vec2 g = vec2(fract(UV.x / 2.4), fract(UV.y / 3.2));
		paint = step(abs(g.x - 0.5), 0.12) * step(abs(g.y - 0.5), 0.05) * 0.6;
	} else if (k < 13.5) {
		// odlingslotter: rutor i olika gröna och bruna toner
		vec2 lot = floor(UV / vec2(10.0, 15.0));
		float h = fract(sin(dot(lot, vec2(12.9, 78.2))) * 437.5);
		c = mix(c, vec3(0.36, 0.3, 0.2), step(0.6, h)) * (0.85 + 0.3 * fine);
	} else if (k < 14.5) {
		c *= 0.82 + 0.3 * n;
	} else {
		// stadsmark: asfalt och plattor i fläckar, lite grönt i fogarna
		float tiles = max(step(0.96, fract(wp.x / 1.2)), step(0.96, fract(wp.z / 1.2)));
		float mixp = smoothstep(0.45, 0.55, fbm2(wp.xz * 0.03 + 7.0));
		c = mix(c * (0.62 + 0.2 * n), c * (1.0 - 0.18 * tiles) * (0.9 + 0.15 * fine), mixp);
	}
	ALBEDO = mix(c, vec3(0.86, 0.86, 0.84), paint);
	ROUGHNESS = rough;
}
