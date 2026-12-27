shader_type spatial;
// Golv: COLOR.rgb = grundfärg, COLOR.a = 1 - fukt (mer stående vatten), UV2.x = material (0 betong, 1 linoleum, 2 trä, 3 klinker, 4 granit), UV2.y = skräp/damm 0..1
#include "res://engine/presentation/shaders/noise.gdshaderinc"
#include "res://engine/presentation/shaders/ws_mood.gdshaderinc"
varying vec3 wpos;
varying vec2 info;
varying vec4 room; // rummets rektangel i världen (x0, z0, x1, z1), eller 0

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	info = UV2;
	room = CUSTOM0;
}

void fragment() {
	vec2 p = wpos.xz;
	float m = info.x;
	float dust = info.y;
	vec3 c = COLOR.rgb;
	float rough = 0.85;
	float extra_h = 0.0; // relief från mönstret (skarvar, blåsor, rivna kanter)
	float lino = 0.0;
	if (m < 0.5) {
		c *= 0.8 + 0.3 * fbm4(p * 0.8) + 0.1 * gnoise(p * 12.0);
		// betongen spricker i långa, raka bitar som knycker och grenar sig (cellkanter), och bara en del av
		// kanterna har öppnat sig; tunnare där de tar slut
		float open_c = smoothstep(0.48, 0.64, fbm2(p * 0.5 + 21.0));
		if (open_c > 0.0 && length(wpos - CAMERA_POSITION_WORLD) < 20.0) {
			vec2 cw = p * 0.7 + vec2(fbm2(p * 1.4 + 3.0), fbm2(p * 1.4 + 8.0)) * 0.45;
			float crack = (1.0 - smoothstep(0.0, 0.004 + 0.006 * open_c, crack_edge(cw))) * open_c;
			c *= 1.0 - crack * 0.55;
		}
	} else if (m < 1.5) {
		// linoleum: rullar (ca 2 m breda) längs rummets långa led, jaspémönstrat (strimmigt längs våden), skarvarna
		// har öppnat sig och fyllts med smuts; mitt i gångstråket nött ljusare och matt, svarta klackmärken,
		// blåsor där limmet släppt; trasiga flak där mattan rivits upp: svart lim och betong under, en ljus
		// brun kant av juteväven. Vissa rum har i stället gamla plattor (30 cm) i två toner.
		bool along_x = (room.z - room.x) >= (room.w - room.y);
		vec2 o = room.z > room.x + 0.1 ? room.xy : vec2(0.0);
		float u = along_x ? p.x - o.x : p.y - o.y; // längs våden
		float v = along_x ? p.y - o.y : p.x - o.x; // tvärs
		float rh = hash12(floor(o * 3.1) + 7.0);
		float vw = 2.0;
		float vid = floor(v / vw);
		float vf = fract(v / vw);
		if (rh < 0.3) {
			// plattor: 30 cm, två toner, krympta fogar, några plattor saknas
			vec2 tq = vec2(u, v) / 0.3;
			vec2 tid = floor(tq);
			vec2 tf = fract(tq);
			float th = hash12(tid + 3.0);
			c *= mix(0.9, 1.05, step(0.5, fract((tid.x + tid.y) * 0.5))) * (0.93 + 0.12 * th);
			c *= 0.9 + 0.15 * fbm2(vec2(u, v) * 7.0 + th * 9.0);
			float fog = 1.0 - smoothstep(0.0, 0.025, min(min(tf.x, 1.0 - tf.x), min(tf.y, 1.0 - tf.y)));
			c = mix(c, c * 0.45, fog * 0.6);
			// reliefen ur en mjukare fog (en skarp kant ger glittrande normaler i släpljus)
			extra_h -= (1.0 - smoothstep(0.0, 0.09, min(min(tf.x, 1.0 - tf.x), min(tf.y, 1.0 - tf.y)))) * 0.08;
			float miss = step(0.94, th);
			c = mix(c, vec3(0.07, 0.065, 0.06) * (0.8 + 0.4 * fbm2(vec2(u, v) * 12.0)), miss * 0.92);
			rough = mix(0.5, 0.95, miss);
		} else {
			float vh = hash12(vec2(vid, rh * 9.0));
			// jaspé: strimmor längs våden, mjuka moln
			float jas = fbm2(vec2(u * 0.9, v * 7.0) + vh * 13.0) * 0.6 + fbm2(vec2(u * 3.0, v * 22.0)) * 0.4;
			c *= 0.84 + 0.28 * jas;
			c *= 0.97 + 0.06 * vh; // varje våd lite olik (olika rullar)
			// skarven: smal, smutsig, öppen i stycken, kanterna lyfter (relief)
			float sd = min(vf, 1.0 - vf) * vw;
			float gap = 0.002 + 0.006 * smoothstep(0.4, 0.8, fbm2(vec2(u * 1.3, vid)));
			float seam = 1.0 - smoothstep(gap, gap + 0.002, sd);
			c = mix(c, vec3(0.08, 0.07, 0.06), seam * 0.85);
			extra_h += (1.0 - smoothstep(0.0, 0.05, sd)) * smoothstep(0.55, 0.75, fbm2(vec2(u * 0.8, vid + 4.0))) * 0.5 - (1.0 - smoothstep(0.0, 0.02, sd)) * 0.15;
			rough = 0.42 + 0.12 * jas;
			// blåsor: små kupoler där limmet släppt
			vec2 bq = vec2(u, v) / 0.45;
			vec2 bid = floor(bq);
			vec2 bc = (bid + 0.25 + 0.5 * vec2(hash12(bid + 5.0), hash12(bid + 8.0))) * 0.45;
			float br = 0.03 + 0.05 * hash12(bid + 2.0);
			float bl = step(0.85, hash12(bid + 11.0)) * (1.0 - smoothstep(br * 0.6, br, length(vec2(u, v) - bc)));
			extra_h += bl * 0.6;
			// uppriven matta: oftast vid skarvarna och väggarna, flaken har vassa, rivna kanter
			float tn = fbm4(vec2(u, v) * 0.7 + 4.0) + 0.12 * (1.0 - smoothstep(0.0, 0.35, sd)) + fbm2(vec2(u, v) * 9.0) * 0.06;
			float torn = smoothstep(0.69, 0.695, tn);
			float jute = smoothstep(0.672, 0.684, tn) - torn;
			vec3 under = mix(vec3(0.06, 0.055, 0.05), vec3(0.36, 0.34, 0.31), smoothstep(0.4, 0.7, fbm2(vec2(u, v) * 3.0 + 2.0)));
			c = mix(c, vec3(0.42, 0.33, 0.22) * (0.8 + 0.3 * gnoise(vec2(u, v) * 50.0)), jute * 0.8);
			c = mix(c, under * (0.8 + 0.3 * gnoise(vec2(u, v) * 7.0)), torn);
			extra_h += jute * 0.5 - torn * 0.4;
			rough = mix(rough, 0.95, max(torn, jute));
		}
		lino = 1.0;
	} else if (m < 2.5) {
		// trägolv: brädor 14 cm x 1,8 m i förband, ådring längs brädan; i ett välskött hem låg kontrast (ljust
		// lackat golv, och en skjutbanekamera ser fina mörka mönster som hål), i ett förfallet starkare
		bool along_x = (room.z - room.x) >= (room.w - room.y);
		vec2 q = along_x ? p.yx : p;
		vec2 b = q / vec2(0.14, 1.8);
		b.y += hash12(vec2(floor(b.x), 1.0)) * 3.0;
		float h = hash12(floor(b));
		vec2 fb = fract(b);
		float seam = 1.0 - smoothstep(0.0, 0.025, fb.x) * smoothstep(0.0, 0.006, fb.y) * smoothstep(0.0, 0.006, 1.0 - fb.y);
		float amp = mix(0.1, 0.35, clamp(dust * 2.0, 0.0, 1.0));
		float grain = gnoise(vec2(q.x * 40.0 + h * 7.0, q.y * 1.6));
		c *= (1.0 - amp * 0.5 + amp * h) * (1.0 - amp * 0.35 + amp * 0.5 * grain);
		c *= 1.0 - seam * mix(0.12, 0.5, clamp(dust * 2.0, 0.0, 1.0));
		extra_h -= seam * 0.3;
	} else if (m < 3.5) {
		vec2 t = fract(p / 0.2);
		float grout = 1.0 - step(0.06, t.x) * step(0.06, t.y);
		c = mix(c * (0.9 + 0.1 * hash12(floor(p / 0.2))), vec3(0.35, 0.33, 0.30), grout);
		rough = mix(0.35, 0.9, grout);
	} else {
		vec2 g = p / vec2(0.8, 0.4);
		vec2 gf = fract(g);
		float joint = 1.0 - step(0.03, gf.x) * step(0.06, gf.y);
		c *= (0.8 + 0.3 * hash12(floor(g))) * (0.85 + 0.3 * gnoise(p * 40.0));
		c = mix(c, c * 0.5, joint);
	}
	// längs väggarna: dammet och smutsen samlas (ingen går där, ingen sopar), flagor från väggen ligger
	// i en rand vid foten, tätast i hörnen; mitt i rummet och i korridorens gångstråk är golvet nött och mörkare
	float wall_d = 9.0;
	float corner = 0.0;
	if (room.z > room.x + 0.1) {
		vec2 dlo = p - room.xy;
		vec2 dhi = room.zw - p;
		vec2 dm = min(dlo, dhi);
		wall_d = min(dm.x, dm.y);
		corner = (1.0 - smoothstep(0.0, 0.9, dm.x)) * (1.0 - smoothstep(0.0, 0.9, dm.y));
	}
	float wn2 = fbm2(p * 2.0 + 41.0);
	float edge_band = 1.0 - smoothstep(0.05, 0.45 + 0.3 * wn2, wall_d);
	// närmast foten: ljust puts- och färgdamm som rasat ner; utanför det en mörkare smutsrand; hörnen fulla
	float powder = 1.0 - smoothstep(0.0, 0.16 + 0.12 * wn2, wall_d - 0.04 * gnoise(p * 9.0));
	c = mix(c, c * vec3(0.55, 0.51, 0.45), clamp((edge_band - powder) * 0.9 + corner * 0.4, 0.0, 1.0) * (0.5 + 0.5 * dust));
	c = mix(c, vec3(0.56, 0.54, 0.49) * (0.85 + 0.25 * fbm2(p * 14.0)), clamp(powder * 0.65 + corner * 0.25, 0.0, 1.0) * (0.4 + 0.6 * dust));
	rough = mix(rough, 0.97, powder);
	// flagor vid väggfoten: ljusa, kantiga skärvor i en smal rand
	float chips = step(0.78, gnoise(p * 34.0)) * (1.0 - smoothstep(0.02, 0.22 + 0.15 * wn2, wall_d)) * (0.5 + 0.5 * dust);
	c = mix(c, vec3(0.62, 0.6, 0.55) * (0.8 + 0.3 * gnoise(p * 90.0)), chips * 0.75);
	// gångstråket: mitt i, bort från väggarna, slitet och lite blankare
	float lane = smoothstep(0.5, 1.3, wall_d);
	rough -= lane * 0.12 * (1.0 - lino);
	c *= 1.0 - lane * 0.08 * (1.0 - lino);
	if (lino > 0.5) {
		// linoleum i gångstråket: nött ljusare, mönstret borta, matt; svarta klackmärken (korta streck)
		float wear = lane * smoothstep(0.3, 0.7, fbm2(p * 0.6 + 3.0));
		c = mix(c, mix(c, vec3(dot(c, vec3(0.33))), 0.6) * 1.18, wear * 0.55);
		rough = mix(rough, 0.8, wear * 0.7);
		vec2 kq = p / 0.22;
		vec2 kid = floor(kq);
		float ka = hash12(kid + 1.0) * 3.14159;
		vec2 kl = (fract(kq) - 0.5) * 0.22;
		vec2 kr = vec2(cos(ka) * kl.x + sin(ka) * kl.y, -sin(ka) * kl.x + cos(ka) * kl.y);
		float heel = step(0.9, hash12(kid + 6.0)) * (1.0 - smoothstep(0.004, 0.009, abs(kr.y))) * (1.0 - smoothstep(0.02, 0.05, abs(kr.x)));
		c = mix(c, vec3(0.05, 0.045, 0.04), heel * 0.55 * (0.3 + 0.7 * lane));
	}
	// damm, putsflagor, fukt
	float dd = fbm4(p * 0.35 + 11.0);
	c = mix(c, vec3(0.55, 0.52, 0.47) * (0.85 + 0.3 * gnoise(p * 20.0)), smoothstep(0.35, 0.8, dd) * dust * (1.0 - 0.6 * lane + 0.4 * edge_band));
	// putsflagor: små, gråbruna, i drivor (inte jämnt strött konfetti)
	float drift = smoothstep(0.5, 0.72, fbm2(p * 0.7 + 23.0));
	float flakes = step(0.86, gnoise(p * 21.0)) * dust * drift;
	c = mix(c, vec3(0.5, 0.47, 0.42) * (0.8 + 0.3 * gnoise(p * 60.0)), flakes * 0.6);
	// fukt och vattenpölar: en mörk fuktfläck med en blank, plan vattenyta i mitten (speglar fönster
	// och lampor via skärmspeglingen); dammet flyter inte på vattnet utan samlas i en rand runt kanten
	// fuktiga golv (källaren): fler och större pölar, och vatten som står längs väggarna där golvet sjunkit
	float fdamp = 1.0 - COLOR.a;
	float wn = fbm4(p * 0.22 + 70.0) + 0.04 * gnoise(p * 3.0) + fdamp * (0.07 + 0.05 * (1.0 - smoothstep(0.1, 0.7, wall_d)));
	// bara i förfallna eller fuktiga rum (ett välskött golv har inga pölar); stämningens väta lägger till
	float wetk = clamp(dust * 2.5 + fdamp * 2.0 + ws_wet, 0.0, 1.0);
	float damp = smoothstep(0.56, 0.64, wn) * wetk;
	float pool = smoothstep(0.645, 0.65, wn) * wetk;
	float rim = (smoothstep(0.635, 0.645, wn) - smoothstep(0.645, 0.65, wn)) * wetk;
	c *= 1.0 - damp * 0.4;
	c = mix(c, c * vec3(0.7, 0.66, 0.6), rim * 0.8);
	c = mix(c, c * 0.45, pool);
	rough = mix(rough, 0.35, damp * 0.7);
	rough = mix(rough, 0.03, pool);
	// relief: betong och slitna golv får små gropar och sprickor som fångar släpljuset (inte i vattnet)
	float hgt = (fbm2(p * 5.0) * 0.7 + gnoise(p * 18.0) * 0.12) * (1.0 - 0.7 * lino) + flakes * 0.5 + extra_h;
	// tonas ut på avstånd (skärmderivatorna blir brus när en bildpunkt täcker flera cm)
	float near_k = 1.0 - smoothstep(4.0, 12.0, length(wpos - CAMERA_POSITION_WORLD));
	vec2 dh = vec2(dFdx(hgt), dFdy(hgt)) * (m < 0.5 ? 1.6 : 0.8) * (1.0 - pool) * near_k;
	NORMAL_MAP = vec3(0.5 - dh.x, 0.5 + dh.y, 1.0); // xy runt 0.5 = plant (normaliseras inte: det lutar normalen)
	NORMAL_MAP_DEPTH = 1.0;
	c = mood_surface(c, wpos, rough);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(0.35, 0.5, pool);
}
