extends RefCounted
## Procedurell ljudsyntes: recept (namn + parametrar + seed) -> PCM -> AudioStreamWAV.
## Rent deterministiskt och utan externa ljudfiler. Körs i bakgrundstrådar (inga scen-noder här).
## Ett recept är en statisk funktion som returnerar PackedFloat32Array (mono, SR).

const Rng = preload("res://engine/core/rng.gd")

const SR := 22050
const VERSION := 13 # höj när ett recept ändras (ogiltigförklarar cachen)
const RECIPES := ["wind", "drone", "step", "drip", "slam", "knock", "creak", "metal", "whisper",
	"far_steps", "music_box", "breath", "moan", "trickle", "bird", "caw", "hoot", "water", "scrape", "squeak", "glass", "hum", "giggle", "rain", "thunder", "ring", "scream", "stinger", "bell", "sob", "baby",
	"shot", "pop", "shatter", "crack", "rip", "ricochet", "groan", "roar"]


static func render(recipe: String, p: Dictionary, seed_value: int) -> PackedFloat32Array:
	var rs := Rng.Stream.new(seed_value)
	var x: PackedFloat32Array
	match recipe:
		"wind": x = _wind(p, rs)
		"drone": x = _drone(p, rs)
		"step": x = _step(p, rs)
		"drip": x = _drip(p, rs)
		"slam": x = _slam(p, rs)
		"knock": x = _knock(p, rs)
		"creak": x = _creak(p, rs)
		"metal": x = _metal(p, rs)
		"whisper": x = _whisper(p, rs)
		"far_steps": x = _far_steps(p, rs)
		"music_box": x = _music_box(p, rs)
		"breath": x = _breath(p, rs)
		"moan": x = _moan(p, rs)
		"scream": x = _scream(p, rs)
		"sob": x = _sob(p, rs)
		"baby": x = _baby(p, rs)
		"stinger": x = _stinger(p, rs)
		"trickle": x = _trickle(p, rs)
		"bird": x = _bird(p, rs)
		"caw": x = _caw(p, rs)
		"hoot": x = _hoot(p, rs)
		"water": x = _water(p, rs)
		"scrape": x = _scrape(p, rs)
		"squeak": x = _squeak(p, rs)
		"glass": x = _glass(p, rs)
		"hum": x = _hum(p, rs)
		"giggle": x = _giggle(p, rs)
		"rain": x = _rain(p, rs)
		"thunder": x = _thunder(p, rs)
		"ring": x = _ring(p, rs)
		"bell": x = _bell(p, rs)
		"shot": x = _shot(p, rs)
		"pop": x = _pop(p, rs)
		"shatter": x = _shatter(p, rs)
		"crack": x = _crack(p, rs)
		"rip": x = _rip(p, rs)
		"ricochet": x = _ricochet(p, rs)
		"groan": x = _groan(p, rs)
		"roar": x = _roar(p, rs)
		_:
			x = PackedFloat32Array()
			x.resize(SR / 10)
	var lp: float = p.get("lp_hz", {"wind": 1800.0, "creak": 4500.0, "moan": 3000.0, "groan": 3200.0, "roar": 5000.0, "scream": 1100.0, "sob": 2600.0, "baby": 2200.0}.get(recipe, 0.0))
	if lp > 0.0:
		_lowpass(x, lp)
	if p.get("loop", false):
		x = _make_loop(x, int(float(p.get("xfade_s", 1.5)) * SR))
	elif p.has("swell"):
		# engångsljud ur en ljudmatta (vindstöt): sväller upp till "swell" (andel av längden) och dör ut
		var pk := clampf(float(p["swell"]), 0.05, 0.95)
		var n := x.size()
		for i in n:
			var t := float(i) / maxf(1.0, float(n - 1))
			var env := sin(t / pk * PI * 0.5) if t < pk else cos((t - pk) / (1.0 - pk) * PI * 0.5)
			x[i] *= env * env
	_normalize(x, float(p.get("peak", 0.9)))
	return x


## Dörrklocka: två avklingande elektroniska toner med mjuk attack och en svag överton.
static func door_chime() -> AudioStreamWAV:
	var x := _buf(0.64)
	for note in 2:
		var start := int(float(note) * 0.23 * SR)
		var hz := 1040.0 if note == 0 else 780.0
		var duration := 0.32 if note == 0 else 0.41
		for i in int(duration * SR):
			var t := float(i) / SR
			var phase := TAU * hz * t
			var env := smoothstep(0.0, 0.005, t) * exp(-t / 0.105) * (1.0 - smoothstep(duration - 0.06, duration, t))
			x[start + i] += (sin(phase) + sin(phase * 2.0) * 0.16) * env * 0.68
	return to_wav(x, false)


static func to_wav(x: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(x.size() * 2)
	for i in x.size():
		data.encode_s16(i * 2, int(clampf(x[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = x.size()
	return w


# ---------- hjälpare ----------

static func _buf(seconds: float) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(int(seconds * SR))
	return x


static func _normalize(x: PackedFloat32Array, peak: float) -> void:
	var m := 0.0
	for v in x:
		m = maxf(m, absf(v))
	if m < 1e-6:
		return
	var k := peak / m
	for i in x.size():
		x[i] *= k


static func _lowpass(x: PackedFloat32Array, hz: float) -> void:
	var a := 1.0 - exp(-TAU * hz / SR)
	var y1 := 0.0
	var y2 := 0.0
	for i in x.size():
		y1 += a * (x[i] - y1)
		y2 += a * (y1 - y2)
		x[i] = y2


## Gör en loop: svansen (xf prover) tonas in över början.
static func _make_loop(x: PackedFloat32Array, xf: int) -> PackedFloat32Array:
	xf = mini(xf, x.size() / 3)
	var n := x.size() - xf
	var y := PackedFloat32Array()
	y.resize(n)
	for i in n:
		y[i] = x[i]
	for i in xf:
		var t := float(i) / xf
		y[i] = x[i] * sqrt(t) + x[n + i] * sqrt(1.0 - t)
	return y


## State variable filter (Chamberlin). Tillstånd i en Array [low, band]. Returnerar [low, band, high].
static func _svf_step(s: PackedFloat32Array, inp: float, f: float, q: float) -> void:
	# f = 2 sin(pi fc / SR), q = 1/Q
	var low := s[0] + f * s[1]
	var high := inp - low - q * s[1]
	var band := f * high + s[1]
	s[0] = low
	s[1] = band
	s[2] = high


static func _fc(hz: float) -> float:
	return 2.0 * sin(PI * minf(hz, SR * 0.22) / SR)


static func _env(t: float, a: float, d: float) -> float:
	if t < 0.0:
		return 0.0
	if t < a:
		return t / a
	return exp(-(t - a) / d)


## Ett "slag" med brus + resonanser in i x vid tiden t0. Används av steg, knackningar, smällar.
static func _hit(x: PackedFloat32Array, t0: float, p: Dictionary, rs: Rng.Stream, amp: float) -> void:
	var i0 := int(t0 * SR)
	var thump_hz: float = float(p.get("thump_hz", 90.0)) * rs.rng(0.85, 1.15)
	var thump_d: float = p.get("thump_d", 0.05)
	var noise_hz: float = float(p.get("noise_hz", 2500.0)) * rs.rng(0.8, 1.2)
	var noise_d: float = p.get("noise_d", 0.03)
	var click: float = p.get("click", 0.3)
	var grains := int(p.get("grains", 0))
	var len_s: float = maxf(thump_d, noise_d) * 6.0 + 0.02 + float(p.get("grain_s", 0.0))
	var n := mini(int(len_s * SR), x.size() - i0)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var f := _fc(noise_hz)
	var ph := 0.0
	var fade := maxf(1.0, n * 0.25)
	for i in n:
		var t := float(i) / SR
		var nz := rs.rng(-1.0, 1.0)
		_svf_step(s, nz, f, 0.9)
		var tail := minf(1.0, (n - i) / fade)
		var v := s[1] * _env(t, 0.001, noise_d) * 1.4
		var fr := thump_hz * (1.0 + 0.6 * exp(-t / 0.01))
		ph += TAU * fr / SR
		v += sin(ph) * _env(t, 0.002, thump_d)
		if t < 0.003:
			v += nz * click * (1.0 - t / 0.003)
		x[i0 + i] += v * amp * tail
	# korn: grus, puts, glas
	if grains > 0:
		var gs: float = p.get("grain_s", 0.12)
		var gf := _fc(float(p.get("grain_hz", 3500.0)))
		for g in grains:
			var tg := t0 + rs.rng(0.0, gs) * rs.f()
			var ig := int(tg * SR)
			var ga := amp * rs.rng(0.15, 0.5)
			var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
			for i in mini(int(0.012 * SR), x.size() - ig):
				_svf_step(s2, rs.rng(-1.0, 1.0), gf, 0.5)
				x[ig + i] += s2[1] * ga * exp(-float(i) / (0.0025 * SR))


# ---------- recept ----------

## Vind i byar: brus genom ett bandpass som svajar, ett svagt ylande.
static func _wind(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var x := _buf(float(p.get("seconds", 18.0)))
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
	var lo: float = p.get("low_hz", 220.0)
	var hi: float = p.get("high_hz", 900.0)
	var howl: float = p.get("howl", 0.25)
	var ph := [rs.rng(0, TAU), rs.rng(0, TAU), rs.rng(0, TAU)]
	var br := 0.0
	for i in x.size():
		var t := float(i) / SR
		var g := 0.55 + 0.25 * sin(TAU * 0.07 * t + ph[0]) + 0.2 * sin(TAU * 0.19 * t + ph[1]) * sin(TAU * 0.031 * t + ph[2])
		g = clampf(g, 0.05, 1.0)
		var nz := rs.rng(-1.0, 1.0)
		br = br * 0.985 + nz * 0.15
		_svf_step(s, br + nz * 0.2, _fc(lerpf(lo, hi, g * g)), 0.7)
		_svf_step(s2, nz, _fc(lerpf(500.0, 820.0, g) * (1.0 + 0.03 * sin(TAU * 0.5 * t))), 0.04)
		x[i] = (s[1] * 1.2 + s[0] * 0.5) * g + s2[1] * howl * g * g * g * 0.4
	return x


## Rumston / drön: låga svävande sinus och muller. Ger "något är fel"-känslan.
static func _drone(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var x := _buf(float(p.get("seconds", 20.0)))
	var base: float = p.get("base_hz", 46.0)
	var parts := [[1.0, 1.0], [1.0137, 0.8], [1.498, 0.45], [2.01, 0.3], [2.996, 0.12], [4.03, 0.06]]
	var ph := PackedFloat32Array()
	for k in parts.size():
		ph.append(rs.rng(0, TAU))
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var rumble: float = p.get("rumble", 0.5)
	for i in x.size():
		var t := float(i) / SR
		var v := 0.0
		for k in parts.size():
			var pk: Array = parts[k]
			ph[k] += TAU * base * float(pk[0]) / SR
			v += sin(ph[k]) * float(pk[1]) * (0.7 + 0.3 * sin(TAU * (0.05 + 0.013 * k) * t + k))
		_svf_step(s, rs.rng(-1.0, 1.0), _fc(120.0), 0.8)
		x[i] = v * 0.35 + s[0] * rumble * 2.0
	return x


## Fotsteg: materialet styr dunsen, bruset och kornen. Hälen + tån.
static func _step(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var x := _buf(0.5)
	# häl och tå, med lite olika styrka och avstånd varje gång
	var heel := rs.rng(0.75, 1.0)
	_hit(x, 0.005, p, rs, heel)
	_hit(x, 0.005 + rs.rng(0.03, 0.075), p, rs, float(p.get("toe", 0.5)) * rs.rng(0.6, 1.2))
	# trä: golvet klingar som en låda (ihålig resonans i plankorna och bjälklaget), inget metalliskt
	var body: float = p.get("body_hz", 0.0)
	if body > 0.0:
		var src := x.duplicate()
		var s1 := PackedFloat32Array([0.0, 0.0, 0.0])
		var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
		var f1 := _fc(body * rs.rng(0.85, 1.15))
		var f2 := _fc(body * rs.rng(2.3, 2.9))
		for i in x.size():
			_svf_step(s1, src[i], f1, 0.07)
			_svf_step(s2, src[i], f2, 0.12)
			x[i] = src[i] * 0.45 + s1[1] * 0.5 + s2[1] * 0.25
	# knarr: friktion (stick-slip) genom en träresonans, kort
	var creak: float = p.get("creak", 0.0)
	if creak > 0.0 and rs.f() < float(p.get("creak_chance", 0.6)):
		_creak_into(x, int(0.03 * SR), rs.rng(0.15, 0.3), rs.rng(60.0, 120.0), rs.rng(450.0, 800.0), creak * 0.5, rs)
	return x


## Kort knarr (stick-slip) in i x från prov i0.
static func _creak_into(x: PackedFloat32Array, i0: int, dur: float, rate: float, res: float, amp: float, rs: Rng.Stream) -> void:
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
	var ph := 0.0
	var n := int(dur * SR)
	for i in n:
		if i0 + i >= x.size():
			break
		var u := float(i) / n
		ph += rate * (0.7 + 0.8 * sin(PI * u)) * (1.0 + rs.rng(-0.15, 0.15)) / SR
		var imp := 0.0
		if ph >= 1.0:
			ph -= 1.0
			imp = rs.rng(0.6, 1.0)
		_svf_step(s, imp, _fc(res * (1.0 + 0.15 * u)), 0.05)
		_svf_step(s2, imp, _fc(res * 2.4), 0.09)
		x[i0 + i] += (s[1] + s2[1] * 0.35) * sin(PI * u) * amp


## Droppe: liten bubbla med stigande ton.
static func _drip(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var x := _buf(0.4)
	var f0: float = float(p.get("hz", 1100.0)) * rs.rng(0.7, 1.4)
	var ph := 0.0
	for i in x.size():
		var t := float(i) / SR
		ph += TAU * f0 * (1.0 + 2.5 * t / 0.05 if t < 0.05 else 3.5) / SR
		x[i] = sin(ph) * _env(t, 0.0008, 0.025)
	_hit(x, 0.0, {"thump_hz": 300.0, "thump_d": 0.005, "noise_hz": 5000.0, "noise_d": 0.004, "click": 0.6}, rs, 0.3)
	return x


## Dörrsmäll / tung duns: lågt dån, brett brus, efterskrammel.
static func _slam(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var x := _buf(float(p.get("seconds", 1.6)))
	_hit(x, 0.01, {"thump_hz": p.get("thump_hz", 55.0), "thump_d": 0.18, "noise_hz": p.get("noise_hz", 900.0), "noise_d": 0.09, "click": 0.8}, rs, 1.0)
	var rattle: float = p.get("rattle", 0.4)
	if rattle <= 0.0:
		return x
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	for i in mini(int(0.6 * SR), x.size() - int(0.06 * SR)):
		var t := float(i) / SR
		_svf_step(s, rs.rng(-1.0, 1.0), _fc(2200.0), 0.4)
		var am := 0.5 + 0.5 * sin(TAU * 31.0 * t) * sin(TAU * 13.0 * t + 1.0)
		x[int(0.06 * SR) + i] += s[1] * am * rattle * _env(t, 0.01, 0.12)
	return x


## Knackningar: 2–5 slag på trä, ibland ojämnt.
static func _knock(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	# gap_k, amp_k < 1: varje slag kommer tätare och svagare (en boll som studsar ut); noise_hz, click: ljudets karaktär
	var n := int(p.get("count", 3)) + (1 if rs.f() < 0.4 and not p.has("gap_k") else 0)
	var x := _buf(float(p.get("gap_s", 0.3)) * 1.3 * n + 0.8)
	var t := 0.02
	var gap := float(p.get("gap_s", 0.3))
	var amp := 1.0
	for k in n:
		_hit(x, t, {"thump_hz": p.get("thump_hz", 170.0), "thump_d": float(p.get("thump_d", 0.045)), "noise_hz": float(p.get("noise_hz", 1400.0)),
			"noise_d": 0.018, "click": float(p.get("click", 0.5))}, rs, rs.rng(0.7, 1.0) * amp)
		t += gap * rs.rng(0.8, 1.25) if not p.has("gap_k") else gap
		gap *= float(p.get("gap_k", 1.0))
		amp *= float(p.get("amp_k", 1.0))
	return x


## Knarr: stick-slip, pulståg genom en resonans, tonhöjden glider.
static func _creak(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = float(p.get("seconds", 1.8)) * rs.rng(0.8, 1.2)
	var x := _buf(dur + 0.3)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
	var r0: float = float(p.get("rate_hz", 45.0)) * rs.rng(0.8, 1.2)
	var res: float = float(p.get("res_hz", 850.0)) * rs.rng(0.85, 1.15)
	var ph := 0.0
	var c1 := rs.rng(0.0, TAU)
	# steady: jämnt gnissel utan in/uttoning (en slinga som spelas medan dörren rör sig)
	var steady: bool = p.get("steady", false)
	var r2: float = float(p.get("res2", 2.7))
	var m2: float = float(p.get("mix2", 0.4))
	var jit: float = float(p.get("jitter", 0.08))
	for i in int(dur * SR):
		var t := float(i) / SR
		var u := t / dur
		var shape := (0.75 + 0.2 * sin(TAU * 1.7 * u + c1) + 0.12 * sin(TAU * 4.3 * u)) if steady else (0.6 + 1.2 * sin(PI * u) + 0.25 * sin(TAU * 2.3 * u + c1))
		var rate := r0 * shape * (1.0 + rs.rng(-jit, jit))
		ph += rate / SR
		var imp := 0.0
		if ph >= 1.0:
			ph -= 1.0
			imp = rs.rng(0.7, 1.0) if steady else 1.0
		_svf_step(s, imp, _fc(res * (1.0 + (0.06 * sin(TAU * 0.9 * u) if steady else 0.2 * u))), 0.06)
		_svf_step(s2, imp, _fc(res * r2), 0.1)
		x[i] = (s[1] + s2[1] * m2) * (1.0 if steady else sin(PI * u))
	return x


## Metall: oharmoniska delton (rör, säng, plåt) som klingar ut.
static func _metal(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 3.0)
	var x := _buf(dur)
	var f0: float = float(p.get("hz", 310.0)) * rs.rng(0.8, 1.25)
	var ratios := [1.0, 2.76, 5.40, 8.93, 13.3]
	var amps := [1.0, 0.6, 0.35, 0.2, 0.1]
	for k in ratios.size():
		var ph := rs.rng(0, TAU)
		var fk: float = f0 * float(ratios[k]) * rs.rng(0.99, 1.01)
		var dk: float = dur * 0.35 / (1.0 + k * 0.7)
		for i in x.size():
			var t := float(i) / SR
			ph += TAU * fk / SR
			x[i] += sin(ph) * float(amps[k]) * _env(t, 0.001, dk) * (1.0 + 0.08 * sin(TAU * 3.0 * t))
	_hit(x, 0.0, {"thump_hz": f0 * 0.5, "thump_d": 0.02, "noise_hz": 4000.0, "noise_d": 0.01, "click": 1.0}, rs, 0.6)
	return x


## Viskning: brus genom två formanter som byter "stavelse"; väsljud emellanåt. Inga ord.
static func _whisper(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = float(p.get("seconds", 2.4)) * rs.rng(0.8, 1.3)
	var x := _buf(dur + 0.2)
	var s1 := PackedFloat32Array([0.0, 0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
	var s3 := PackedFloat32Array([0.0, 0.0, 0.0])
	var t_next := 0.0
	var f1 := 600.0
	var f2 := 1600.0
	var tf1 := 600.0
	var tf2 := 1600.0
	var syl_a := 0.0
	var sib := 0.0
	var syl_len := 0.2
	var syl_t := 0.0
	for i in int(dur * SR):
		var t := float(i) / SR
		if t >= t_next:
			syl_len = rs.rng(0.1, 0.26)
			t_next = t + syl_len
			syl_t = t
			tf1 = rs.rng(350.0, 850.0)
			tf2 = rs.rng(1100.0, 2400.0)
			sib = 1.0 if rs.f() < 0.28 else 0.0
			syl_a = rs.rng(0.4, 1.0) if rs.f() > 0.12 else 0.0
		f1 += (tf1 - f1) * 0.002
		f2 += (tf2 - f2) * 0.002
		var nz := rs.rng(-1.0, 1.0)
		_svf_step(s1, nz, _fc(f1), 0.12)
		_svf_step(s2, nz, _fc(f2), 0.12)
		_svf_step(s3, nz, _fc(6200.0), 0.3)
		var u := (t - syl_t) / syl_len
		var e := sin(PI * clampf(u, 0.0, 1.0))
		var v := (s1[1] + s2[1] * 0.7) * syl_a * e * (1.0 - sib)
		v += s3[1] * sib * e * 0.6
		x[i] = v * sin(PI * t / dur)
	return x


## Avlägsna steg: en rad steg, långsamt, som närmar sig eller går bort. Lågpassade.
static func _far_steps(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var n := int(p.get("count", 7))
	var gap: float = p.get("gap_s", 0.62)
	var x := _buf(n * gap + 1.0)
	var approach := rs.f() < 0.5
	var t := 0.05
	for k in n:
		var u := float(k) / maxf(1.0, n - 1)
		var a := lerpf(0.3, 1.0, u) if approach else lerpf(1.0, 0.25, u)
		_hit(x, t, {"thump_hz": 70.0, "thump_d": 0.06, "noise_hz": 700.0, "noise_d": 0.03, "click": 0.1}, rs, a)
		_hit(x, t + 0.05, {"thump_hz": 90.0, "thump_d": 0.03, "noise_hz": 900.0, "noise_d": 0.015, "click": 0.05}, rs, a * 0.4)
		t += gap * rs.rng(0.92, 1.1) * (1.0 + (0.6 if rs.f() < 0.12 else 0.0))
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	for i in x.size():
		_svf_step(s, x[i], _fc(900.0), 0.9)
		x[i] = s[0]
	return x


## Speldosa: en egen, slumpad melodi i moll som saktar in och dör ut. Tin-partialer 1, 5.4, 11.2.
static func _music_box(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var notes := int(p.get("notes", 9))
	var x := _buf(notes * 0.6 + 2.5)
	var scale := [0, 2, 3, 5, 7, 8, 11, 12, 14, 15]
	var root: float = p.get("root_hz", 523.25)
	var t := 0.05
	var step := 0.36
	var deg := 4
	for k in notes:
		deg = clampi(deg + int(rs.rng(-3.0, 3.99)), 0, scale.size() - 1)
		var f := root * pow(2.0, float(scale[deg]) / 12.0) * (1.0 + 0.004 * sin(k * 1.7))
		var i0 := int(t * SR)
		var ph1 := 0.0
		var ph2 := 0.0
		var ph3 := 0.0
		for i in mini(int(1.6 * SR), x.size() - i0):
			var tt := float(i) / SR
			ph1 += TAU * f / SR
			ph2 += TAU * f * 5.4 / SR
			ph3 += TAU * f * 11.2 / SR
			x[i0 + i] += (sin(ph1) * _env(tt, 0.001, 0.6) + sin(ph2) * 0.25 * _env(tt, 0.0005, 0.08) + sin(ph3) * 0.1 * _env(tt, 0.0003, 0.02)) * rs.rng(0.98, 1.0)
		t += step
		step *= 1.0 + float(p.get("slow", 0.06)) # mekanismen saktar in
	return x


## Andning nära: in (ljusare, stigande) och ut (mörkare).
static func _breath(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var x := _buf(3.2)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
	for i in x.size():
		var t := float(i) / SR
		var nz := rs.rng(-1.0, 1.0)
		var inh := sin(PI * clampf(t / 1.1, 0.0, 1.0))
		var exh := sin(PI * clampf((t - 1.5) / 1.4, 0.0, 1.0))
		_svf_step(s, nz, _fc(1100.0 + 500.0 * t / 1.1), 0.5)
		_svf_step(s2, nz, _fc(650.0), 0.6)
		x[i] = s[1] * inh * inh * 0.7 + s2[1] * exh * exh
	return x


## Ylande / jämmer: resonant brus som glider långsamt, som vind genom en springa eller något värre.
static func _moan(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = float(p.get("seconds", 5.0)) * rs.rng(0.8, 1.2)
	var x := _buf(dur)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
	var f0: float = float(p.get("hz", 260.0)) * rs.rng(0.85, 1.2)
	var c := rs.rng(0, TAU)
	for i in x.size():
		var t := float(i) / SR
		var u := t / dur
		var f := f0 * (1.0 + 0.45 * sin(PI * u) + 0.08 * sin(TAU * 0.7 * t + c))
		var nz := rs.rng(-1.0, 1.0)
		_svf_step(s, nz, _fc(f), 0.025)
		_svf_step(s2, nz, _fc(f * 2.02), 0.05)
		x[i] = (s[1] + s2[1] * 0.3) * pow(sin(PI * u), 1.5)
	return x


## Ett skrik långt bort (genom väggar): en röst, glottispulser med darr genom tre formanter (vokalen "a" som
## glider mot "e"), tonhöjden kastas upp, håller och spricker nedåt på slutet; brus av luft. Låg-passas av
## receptets lp_hz så att det låter instängt.
static func _scream(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = float(p.get("seconds", 2.2)) * rs.rng(0.8, 1.25)
	var x := _buf(dur + 0.2)
	var f0: float = float(p.get("hz", 420.0)) * rs.rng(0.8, 1.25)
	var bank := [PackedFloat32Array([0.0, 0.0, 0.0]), PackedFloat32Array([0.0, 0.0, 0.0]), PackedFloat32Array([0.0, 0.0, 0.0])]
	var ph := 0.0
	var jit := 0.0
	var brk := rs.rng(0.6, 0.85)
	for i in int(dur * SR):
		var t := float(i) / SR
		var u := t / dur
		# tonhöjd: snabbt upp, håller med vibrato, bryts ner mot slutet
		var pitch := f0 * (0.55 + 0.45 * minf(1.0, u / 0.08)) * (1.0 + 0.03 * sin(TAU * 5.5 * t))
		if u > brk:
			pitch *= 1.0 - 0.45 * (u - brk) / (1.0 - brk)
		if i % 200 == 0:
			jit = rs.rng(-0.04, 0.04)
		ph += pitch * (1.0 + jit) / SR
		var src := (fmod(ph, 1.0) * 2.0 - 1.0) * 0.7 + rs.rng(-1.0, 1.0) * 0.25
		var vow := clampf(u * 1.3, 0.0, 1.0)
		var y := 0.0
		var fs := [lerpf(850.0, 600.0, vow), lerpf(1250.0, 1900.0, vow), 2700.0]
		var gs := [1.0, 0.7, 0.35]
		for k in 3:
			_svf_step(bank[k], src, _fc(fs[k]), 0.12)
			y += bank[k][1] * gs[k]
		var env := minf(1.0, t / 0.05) * minf(1.0, (dur - t) / 0.25)
		x[i] = tanh(y * 2.5) * env
	return x


## Ett strupläte (en sjuk människa som stönar, utan ord): låga glottispulser med knarrröst (stort darr och
## varannan puls svagare, så att tonen halveras ibland) genom formanterna för ett "ö" som öppnas mot "a", ett
## rossel (oregelbunden amplitud, 15-30 Hz) och luft; ett eller två läten, ibland ett kort andetag in först.
## Parametrar: hz (grundton), seconds, rattle (0-1, hur mycket det rosslar).
static func _groan(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = float(p.get("seconds", 2.2)) * rs.rng(0.75, 1.3)
	var x := _buf(dur + 0.3)
	var f0: float = float(p.get("hz", 85.0)) * rs.rng(0.8, 1.2)
	var rattle: float = float(p.get("rattle", 0.6))
	var bank := [PackedFloat32Array([0.0, 0.0, 0.0]), PackedFloat32Array([0.0, 0.0, 0.0]), PackedFloat32Array([0.0, 0.0, 0.0])]
	var air := PackedFloat32Array([0.0, 0.0, 0.0])
	var t0 := 0.0
	if rs.f() < 0.4:
		# andetag in: kort, hest brus
		var ni := int(rs.rng(0.25, 0.45) * SR)
		for i in ni:
			var u := float(i) / ni
			_svf_step(air, rs.rng(-1.0, 1.0), _fc(1400.0), 0.6)
			x[i] += air[1] * 0.25 * sin(PI * u)
		t0 = float(ni) / SR + rs.rng(0.05, 0.15)
	var parts := 1 if rs.f() < 0.55 else 2
	var plen := (dur - t0) / parts
	for k in parts:
		var a0 := t0 + k * plen
		var seg := plen * rs.rng(0.75, 0.95)
		var ph := 0.0
		var jit := 0.0
		var odd := false
		var gate := 1.0
		var pf := f0 * rs.rng(0.9, 1.15) * (1.0 if k == 0 else 0.92)
		var open_to := rs.rng(0.4, 1.0)
		for i in int(seg * SR):
			var t := float(i) / SR
			var u := t / seg
			var pitch := pf * (1.0 + 0.12 * sin(PI * minf(u * 1.4, 1.0)) - 0.18 * u)
			var prev := ph
			ph += pitch * (1.0 + jit) / SR
			if floor(ph) != floor(prev):
				# ny glottispuls: knarrigt darr, ibland en svag (period-dubblering), rosslet grindar
				jit = rs.rng(-0.12, 0.12)
				odd = not odd and rs.f() < 0.5
				gate = 1.0 - rattle * 0.8 * float(rs.f() < 0.35)
			var fr := fmod(ph, 1.0)
			var pulse := exp(-fr * 9.0) * (0.45 if odd else 1.0) * gate
			var src := pulse + rs.rng(-1.0, 1.0) * (0.03 + 0.1 * pulse)
			var vow := clampf(u * 1.6, 0.0, 1.0) * open_to
			var fs := [lerpf(420.0, 700.0, vow), lerpf(950.0, 1150.0, vow), 2450.0]
			var gs := [1.0, 0.55, 0.22]
			var y := 0.0
			for b in 3:
				_svf_step(bank[b], src, _fc(fs[b]), 0.16)
				y += bank[b][1] * gs[b]
			var env := minf(1.0, t / 0.12) * pow(maxf(0.0, 1.0 - u), 0.6)
			var j := int((a0 + t) * SR)
			if j < x.size():
				x[j] += tanh(y * 3.0) * env
	return x


## Ett vrål (anfallet): två röster, en grov och en en oktav under (djupt, omänskligt), med kraftigt darr och
## period-dubblering (knarr), brusig källa genom formanterna för ett öppet "a" som glider mot "ä", hårt mättat
## (som ett skrik som spricker); tonhöjden kastas upp, håller, och bryts ned i ett rossel på slutet.
## Parametrar: hz (grundton), seconds, growl (0-1, hur mycket den undre rösten och knarret tar), break (0-1, när
## rösten bryts; annars slumpat 0,55-0,75), fall (hur mycket tonhöjden sjunker efter brottet, 0,5).
static func _roar(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = float(p.get("seconds", 1.5)) * rs.rng(0.8, 1.2)
	var x := _buf(dur + 0.2)
	var f0: float = float(p.get("hz", 150.0)) * rs.rng(0.85, 1.15)
	var growl: float = float(p.get("growl", 0.7))
	var bank := [PackedFloat32Array([0.0, 0.0, 0.0]), PackedFloat32Array([0.0, 0.0, 0.0]), PackedFloat32Array([0.0, 0.0, 0.0]),
		PackedFloat32Array([0.0, 0.0, 0.0])]
	var ph := 0.0
	var ph2 := 0.0
	var jit := 0.0
	var odd := false
	var brk := rs.rng(0.55, 0.75)
	if p.has("break"):
		brk = float(p["break"]) # dödsvrålet: rösten bryts tidigt och glider ned länge
	var fall: float = float(p.get("fall", 0.5))
	for i in int(dur * SR):
		var t := float(i) / SR
		var u := t / dur
		var pitch := f0 * (0.6 + 0.4 * minf(1.0, u / 0.1)) * (1.0 + 0.05 * sin(TAU * 7.0 * t))
		if u > brk:
			pitch *= 1.0 - fall * (u - brk) / (1.0 - brk)
		var prev := ph
		ph += pitch * (1.0 + jit) / SR
		ph2 += pitch * 0.5 * (1.0 - jit) / SR
		if floor(ph) != floor(prev):
			jit = rs.rng(-0.15, 0.15)
			odd = not odd
		var p1 := (fmod(ph, 1.0) * 2.0 - 1.0) * (1.0 - growl * 0.5 * float(odd))
		var p2 := exp(-fmod(ph2, 1.0) * 6.0) * 2.0 - 0.4
		var src := p1 * 0.6 + p2 * 0.5 * growl + rs.rng(-1.0, 1.0) * (0.35 + 0.4 * maxf(0.0, u - brk))
		var vow := clampf(u * 1.5, 0.0, 1.0)
		var fs := [lerpf(780.0, 650.0, vow), lerpf(1250.0, 1700.0, vow), 2600.0, 320.0]
		var gs := [1.0, 0.7, 0.3, 0.8 * growl]
		var y := 0.0
		for k in 4:
			_svf_step(bank[k], src, _fc(fs[k]), 0.2)
			y += bank[k][1] * gs[k]
		var env := minf(1.0, t / 0.04) * minf(1.0, (dur - t) / 0.3)
		x[i] = tanh(y * 5.0) * env
	return x


## Gråt (en kvinna som gråter tyst, i ett annat rum): snyftningar i stötar, varje stöt ett kort andetag in
## (brus) och ett utandat, darrande läte som glider ner i tonhöjd genom formanterna för "o"/"u"; ibland ett
## längre klagande läte. Mjukt och nära viskning, aldrig ett skrik.
static func _sob(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = float(p.get("seconds", 6.0)) * rs.rng(0.85, 1.15)
	var x := _buf(dur + 0.4)
	var f0: float = float(p.get("hz", 330.0)) * rs.rng(0.88, 1.12)
	var bank := [PackedFloat32Array([0.0, 0.0, 0.0]), PackedFloat32Array([0.0, 0.0, 0.0]), PackedFloat32Array([0.0, 0.0, 0.0])]
	var nz := PackedFloat32Array([0.0, 0.0, 0.0])
	var t0 := 0.15
	while t0 < dur - 0.4:
		var inhale := rs.rng(0.12, 0.3)
		var cry := rs.rng(0.35, 1.1) if rs.f() < 0.8 else rs.rng(1.4, 2.2)
		var amp := rs.rng(0.5, 1.0)
		var pitch0 := f0 * rs.rng(0.9, 1.25)
		var ph := 0.0
		# inandning: hackigt brus (två-tre små ryck)
		var n_in := int(inhale * SR)
		var i0 := int(t0 * SR)
		for i in n_in:
			if i0 + i >= x.size():
				break
			var u := float(i) / n_in
			var hitch := 0.6 + 0.4 * absf(sin(u * PI * 3.0))
			_svf_step(nz, rs.rng(-1.0, 1.0), _fc(1800.0), 0.3)
			x[i0 + i] += nz[1] * 0.25 * amp * sin(PI * u) * hitch
		i0 += n_in
		var n_cry := int(cry * SR)
		for i in n_cry:
			if i0 + i >= x.size():
				break
			var t := float(i) / SR
			var u := float(i) / n_cry
			var pitch := pitch0 * (1.0 - 0.28 * u) * (1.0 + 0.05 * sin(TAU * 7.5 * t) * u)
			ph += pitch / SR
			var src := (fmod(ph, 1.0) * 2.0 - 1.0) * 0.45 + rs.rng(-1.0, 1.0) * 0.4
			var fs := [lerpf(520.0, 420.0, u), lerpf(900.0, 780.0, u), 2500.0]
			var gs := [1.0, 0.55, 0.15]
			var y := 0.0
			for k in 3:
				_svf_step(bank[k], src, _fc(fs[k]), 0.1)
				y += bank[k][1] * gs[k]
			var env := minf(1.0, t / 0.04) * pow(1.0 - u, 1.4)
			x[i0 + i] += tanh(y * 1.8) * env * amp * 0.7
		t0 += inhale + cry + rs.rng(0.15, 0.7)
	return x


## Spädbarnsgråt (långt bort): "uä-uä" i stötar; hög tonhöjd som stiger och faller i varje stöt, raspig
## röst (snabbt darr och brus), vokal från "u" till "ä"; korta andetag emellan, ibland ett hulkande.
static func _baby(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = float(p.get("seconds", 5.0)) * rs.rng(0.85, 1.15)
	var x := _buf(dur + 0.3)
	var f0: float = float(p.get("hz", 470.0)) * rs.rng(0.9, 1.12)
	var bank := [PackedFloat32Array([0.0, 0.0, 0.0]), PackedFloat32Array([0.0, 0.0, 0.0]), PackedFloat32Array([0.0, 0.0, 0.0])]
	var t0 := 0.1
	while t0 < dur - 0.3:
		var ln := rs.rng(0.5, 1.2)
		var amp := rs.rng(0.6, 1.0)
		var ph := 0.0
		var i0 := int(t0 * SR)
		var n := int(ln * SR)
		var jit := 0.0
		for i in n:
			if i0 + i >= x.size():
				break
			var t := float(i) / SR
			var u := float(i) / n
			if i % 90 == 0:
				jit = rs.rng(-0.06, 0.06)
			var pitch := f0 * (0.85 + 0.35 * sin(PI * minf(u * 1.3, 1.0))) * (1.0 + jit)
			ph += pitch / SR
			var src := (fmod(ph, 1.0) * 2.0 - 1.0) * 0.75 + rs.rng(-1.0, 1.0) * 0.3
			var vow := smoothstep(0.0, 0.35, u)
			var fs := [lerpf(500.0, 1000.0, vow), lerpf(1100.0, 1900.0, vow), 3300.0]
			var gs := [1.0, 0.8, 0.4]
			var y := 0.0
			for k in 3:
				_svf_step(bank[k], src, _fc(fs[k]), 0.09)
				y += bank[k][1] * gs[k]
			var env := minf(1.0, t / 0.03) * minf(1.0, (ln - t) / 0.12)
			x[i0 + i] += tanh(y * 2.2) * env * amp
		t0 += ln + rs.rng(0.25, 0.6)
	return x


## Chock (skräckfilmens "stinger"): allt på en gång i samma ögonblick: en smäll av brus, ett kluster av
## falska stråkar (sågtänder i små sekunder) som glider nedåt, metalliskt skrik (oharmoniska delton) och ett
## basdunk som känns i magen. Klingar av på ett par sekunder.
static func _stinger(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = float(p.get("seconds", 2.0))
	var x := _buf(dur)
	var base: float = float(p.get("hz", 233.0)) * rs.rng(0.9, 1.1)
	var cl := [1.0, 1.059, 1.335, 1.414, 2.0, 2.12]
	var ph := PackedFloat32Array()
	ph.resize(cl.size())
	var mt := [1.0, 2.76, 5.4, 8.93]
	var mph := PackedFloat32Array()
	mph.resize(mt.size())
	var hp := PackedFloat32Array([0.0, 0.0, 0.0])
	var sub := 0.0
	for i in x.size():
		var t := float(i) / SR
		var bend := 1.0 - 0.18 * (1.0 - exp(-t * 1.6))
		var y := 0.0
		for k in cl.size():
			ph[k] += base * float(cl[k]) * bend * (1.0 + 0.004 * sin(TAU * (5.0 + k) * t)) / SR
			y += (fmod(ph[k], 1.0) * 2.0 - 1.0) * (0.22 if k < 4 else 0.12)
		y *= exp(-t * 1.4) * minf(1.0, t / 0.004)
		var m := 0.0
		for k in mt.size():
			mph[k] += base * 3.1 * float(mt[k]) / SR
			m += sin(TAU * mph[k]) / (1.0 + k)
		y += m * 0.35 * exp(-t * 3.0)
		var nz := rs.rng(-1.0, 1.0)
		_svf_step(hp, nz, _fc(3000.0), 0.7)
		y += (nz - hp[0]) * exp(-t * 28.0) * 0.9
		sub += 46.0 * (1.0 - 0.4 * t / dur) / SR
		y += sin(TAU * sub) * exp(-t * 2.2) * 0.9
		x[i] = tanh(y * 1.6)
	return x


## Rasande puts/grus: korn som faller tätare och glesare.
static func _trickle(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 1.6)
	var x := _buf(dur + 0.3)
	var n := int(p.get("grains", 60))
	for k in n:
		var u := pow(rs.f(), 1.6)
		_hit(x, u * dur, {"thump_hz": rs.rng(200, 600), "thump_d": 0.004, "noise_hz": rs.rng(1500, 5000), "noise_d": 0.006, "click": 0.4}, rs, rs.rng(0.1, 1.0) * (1.0 - u * 0.6))
	if p.get("chunk", true):
		_hit(x, 0.02, {"thump_hz": 80.0, "thump_d": 0.05, "noise_hz": 1200.0, "noise_d": 0.03, "click": 0.5}, rs, 1.0)
	return x


## Småfågel: en fras av snabba tonsvep (2–6 kHz) med amplitudmodulering. Varianten ger en egen "art".
static func _bird(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var syl := int(p.get("syllables", 5)) + int(rs.rng(0.0, 4.0))
	var x := _buf(syl * 0.16 + 0.6)
	var base: float = float(p.get("hz", 3800.0)) * rs.rng(0.75, 1.3)
	var shape := rs.rng(-1.0, 1.0) # svepets riktning för hela frasen
	var t := 0.02
	var ph := 0.0
	for k in syl:
		var d := rs.rng(0.04, 0.11)
		var f0 := base * rs.rng(0.85, 1.15)
		var sweep := rs.rng(0.25, 0.7) * (shape if rs.f() < 0.8 else -shape)
		var trill := rs.rng(0.0, 1.0) < 0.3
		var i0 := int(t * SR)
		for i in mini(int(d * SR), x.size() - i0):
			var u := float(i) / (d * SR)
			var f := f0 * (1.0 + sweep * (u - 0.5)) * (1.0 + (0.08 * sin(TAU * 60.0 * u * d) if trill else 0.0))
			ph += TAU * f / SR
			x[i0 + i] += sin(ph) * pow(sin(PI * u), 1.5) * (1.0 + 0.3 * sin(TAU * 140.0 * u * d))
		t += d + rs.rng(0.02, 0.09)
	return x


## Kråka: hes, surrande "kraa" i 1–4 stötar.
static func _caw(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var n := int(p.get("count", 2)) + int(rs.rng(0.0, 2.99))
	var x := _buf(n * 0.55 + 0.5)
	var t := 0.02
	for k in n:
		var d := rs.rng(0.28, 0.42)
		var f0: float = float(p.get("hz", 520.0)) * rs.rng(0.9, 1.1)
		var i0 := int(t * SR)
		var ph := 0.0
		var s := PackedFloat32Array([0.0, 0.0, 0.0])
		var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
		for i in mini(int(d * SR), x.size() - i0):
			var u := float(i) / (d * SR)
			var f := f0 * (1.0 + 0.25 * sin(PI * u) - 0.15 * u)
			ph += TAU * f / SR
			var buzz := 1.0 if fmod(ph, TAU) < 1.2 else -0.3 # pulståg = hes stämma
			buzz += rs.rng(-0.5, 0.5)
			_svf_step(s, buzz, _fc(1250.0), 0.25)
			_svf_step(s2, buzz, _fc(2300.0), 0.3)
			x[i0 + i] += (s[1] + s2[1] * 0.6) * pow(sin(PI * clampf(u * 1.15, 0.0, 1.0)), 0.6)
		t += d + rs.rng(0.12, 0.25)
	return x


## Uggla: två–tre dova hoande toner med vibrato.
static func _hoot(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var x := _buf(3.2)
	var f0: float = float(p.get("hz", 380.0)) * rs.rng(0.92, 1.08)
	var parts := [[0.0, 0.45, 1.0], [0.75, 0.25, 0.9], [1.15, 0.9, 0.95]]
	for pt in parts:
		var i0 := int(float(pt[0]) * SR)
		var d: float = pt[1]
		var ph := 0.0
		for i in mini(int(d * SR), x.size() - i0):
			var u := float(i) / (d * SR)
			var f := f0 * float(pt[2]) * (1.0 + 0.012 * sin(TAU * 6.0 * u * d)) * (1.0 - 0.04 * u)
			ph += TAU * f / SR
			x[i0 + i] += (sin(ph) + 0.15 * sin(2.0 * ph)) * pow(sin(PI * u), 0.8)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	for i in x.size():
		_svf_step(s, rs.rng(-1.0, 1.0), _fc(f0), 0.3)
		x[i] += s[1] * 0.04
	return x


## Rinnande vatten ur en kran: bubblande brus (många små resonanser) + ett lågt rörbrus. Rör hostar först.
static func _water(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 6.0)
	var x := _buf(dur)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
	var cough: float = p.get("cough_s", 0.8)
	for i in x.size():
		var t := float(i) / SR
		var on := clampf((t - cough) / 0.4, 0.0, 1.0) * clampf((dur - t) / 0.6, 0.0, 1.0)
		var nz := rs.rng(-1.0, 1.0)
		_svf_step(s, nz, _fc(900.0 + 500.0 * sin(t * 7.0) + rs.rng(-300, 300)), 0.25)
		_svf_step(s2, nz, _fc(180.0), 0.4)
		x[i] = (s[1] * 0.7 + s2[1] * 0.5) * on
	# luft i rören: ryck och spurt innan vattnet kommer
	for k in 7:
		var tk := rs.rng(0.0, cough + 0.3)
		_hit(x, tk, {"thump_hz": rs.rng(60, 140), "thump_d": 0.06, "noise_hz": rs.rng(500, 1500), "noise_d": 0.04, "click": 0.2}, rs, rs.rng(0.4, 1.0))
	# droppar och bubblor
	for k2 in int(dur * 25.0):
		var tb := rs.rng(cough, dur - 0.3)
		_hit(x, tb, {"thump_hz": rs.rng(500, 1400), "thump_d": 0.006, "noise_hz": 3000.0, "noise_d": 0.003, "click": 0.0}, rs, rs.rng(0.05, 0.25))
	return x


## Skrap: en stol eller säng som dras över golvet. Ryckig friktion (stick-slip) genom en trä- eller metallresonans.
static func _scrape(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = float(p.get("seconds", 0.9)) * rs.rng(0.7, 1.3)
	var x := _buf(dur + 0.2)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
	var res: float = float(p.get("res_hz", 420.0)) * rs.rng(0.85, 1.15)
	var rate: float = float(p.get("rate_hz", 90.0)) * rs.rng(0.8, 1.2)
	var ph := 0.0
	for i in int(dur * SR):
		var t := float(i) / SR
		var u := t / dur
		var env := sin(PI * pow(u, 0.6))
		ph += rate * (0.7 + 0.6 * sin(TAU * 3.0 * u)) * (1.0 + rs.rng(-0.3, 0.3)) / SR
		var imp := rs.rng(-0.15, 0.15)
		if ph >= 1.0:
			ph -= 1.0
			imp += 1.0
		_svf_step(s, imp, _fc(res), 0.12)
		_svf_step(s2, rs.rng(-1.0, 1.0), _fc(2200.0), 0.7)
		x[i] = (s[1] + s2[1] * 0.25) * env
	return x


## Gnissel: en kedja eller ett gångjärn i metall, tonsvep upp och ner (lampa som gungar, rullstol).
static func _squeak(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var n := int(p.get("count", 3))
	var gap: float = p.get("gap_s", 1.1)
	var x := _buf(n * gap + 0.6)
	var hz: float = float(p.get("hz", 1300.0)) * rs.rng(0.85, 1.15)
	for k in n:
		var t0 := k * gap * rs.rng(0.9, 1.1)
		var d := rs.rng(0.18, 0.35)
		var ph := 0.0
		var dirk := 1.0 if k % 2 == 0 else -1.0
		for i in int(d * SR):
			var t := float(i) / SR
			var u := t / d
			var f := hz * (1.0 + dirk * 0.25 * (u - 0.5)) * (1.0 + 0.04 * sin(t * 180.0))
			ph += TAU * f / SR
			var j := int(t0 * SR) + i
			if j < x.size():
				x[j] += (sin(ph) + 0.4 * sin(ph * 2.01) + 0.2 * sin(ph * 3.7)) * sin(PI * u) * (1.0 - 0.15 * k)
	return x


## Glas: ett skarpt knäpp och klingande, ibland skärvor som faller.
static func _glass(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 1.6)
	var x := _buf(dur)
	var modes := [2900.0, 4300.0, 5600.0, 7100.0]
	for i in x.size():
		var t := float(i) / SR
		var v := 0.0
		for m in modes.size():
			v += sin(TAU * float(modes[m]) * rs.rng(0.995, 1.005) * t) * exp(-t / (0.25 / (m + 1))) / (m + 1)
		x[i] = v * 0.5
	_hit(x, 0.0, {"thump_hz": 300.0, "thump_d": 0.01, "noise_hz": 5000.0, "noise_d": 0.01, "click": 1.0}, rs, 1.0)
	if p.get("shards", true):
		for k in 14:
			_hit(x, rs.rng(0.15, dur - 0.3), {"thump_hz": rs.rng(2000, 5000), "thump_d": 0.01, "noise_hz": 6000.0, "noise_d": 0.004, "click": 0.3}, rs, rs.rng(0.1, 0.4))
	return x


## Surr: en lysrörsglimt eller elektriskt brum (50 Hz med övertoner) som tänds och slocknar.
static func _hum(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 2.5)
	var x := _buf(dur)
	var on := 0.0
	for i in x.size():
		var t := float(i) / SR
		if i % 400 == 0:
			on = 1.0 if rs.f() < 0.75 else 0.1
		var env := clampf(t / 0.05, 0.0, 1.0) * clampf((dur - t) / 0.2, 0.0, 1.0) * on
		var v := 0.0
		for h in [1, 2, 3, 5, 7]:
			v += sin(TAU * 50.0 * h * t) / h
		x[i] = v * env + rs.rng(-0.05, 0.05) * env
	return x


## Ringningar i öronen (huvudvärk, tryck): en hög ren ton som sväller upp och dör bort, svävning mellan två
## nästan lika toner, och ett tryckande sus under.
static func _ring(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = float(p.get("seconds", 7.0))
	var x := _buf(dur)
	var f0: float = float(p.get("hz", 3800.0)) * rs.rng(0.94, 1.06)
	var beat: float = rs.rng(1.5, 4.0)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	for i in x.size():
		var t := float(i) / SR
		var env := sin(PI * clampf(t / dur, 0.0, 1.0))
		env = env * env
		var tone := sin(TAU * f0 * t) * 0.6 + sin(TAU * (f0 + beat) * t) * 0.4
		_svf_step(s, rs.rng(-1.0, 1.0), _fc(320.0), 0.7)
		x[i] = tone * env * 0.22 + s[0] * env * float(p.get("press", 0.5))
	return x


## Ringklocka (gammal telefon, väckarklocka): en hammare slår växelvis på två små klockor strike_hz gånger i
## sekunden i on_s sekunder, sedan klingar de ut. Klockorna är metall (inharmoniska deltoner); den andra är
## stämd lite lägre. Ett anslag är skarpt med ett litet klick av hammaren.
static func _bell(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var on_s: float = float(p.get("on_s", 1.0)) * rs.rng(0.95, 1.05)
	var x := _buf(on_s + 1.4)
	var f0: float = float(p.get("hz", 1150.0)) * rs.rng(0.98, 1.02)
	var fb := [f0, f0 * float(p.get("second", 0.89))]
	var ratios := [1.0, 2.32, 4.25, 6.63]
	var amps := [1.0, 0.45, 0.22, 0.1]
	var rate: float = float(p.get("strike_hz", 19.0))
	var n := int(on_s * rate)
	for k in n:
		var t0 := float(k) / rate + rs.rng(-0.002, 0.002)
		var f: float = fb[k % 2]
		var a := rs.rng(0.8, 1.0)
		var i0 := int(t0 * SR)
		var len := mini(int(1.2 * SR), x.size() - i0)
		for m in ratios.size():
			var fk: float = f * float(ratios[m])
			var dk: float = 0.35 / (1.0 + m * 1.2)
			var ph := rs.rng(0.0, TAU)
			for i in len:
				var tt := float(i) / SR
				x[i0 + i] += sin(ph + TAU * fk * tt) * float(amps[m]) * a * exp(-tt / dk) * 0.25
		# hammarens klick
		for i in mini(int(0.004 * SR), x.size() - i0):
			x[i0 + i] += rs.rng(-1.0, 1.0) * 0.15 * (1.0 - float(i) / (0.004 * SR))
	return x


## Fnitter: ett barns korta skratt, långt bort. Formantfiltrerat brus med glottala pulser i stötar.
static func _giggle(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var n: int = int(p.get("count", 4)) + int(rs.f() * 3.0)
	var x := _buf(n * 0.19 + 0.5)
	var f0: float = float(p.get("f0", 380.0)) * rs.rng(0.9, 1.1)
	var s1 := PackedFloat32Array([0.0, 0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
	var ph := 0.0
	for k in n:
		var t0 := 0.05 + k * rs.rng(0.15, 0.21)
		var d := rs.rng(0.07, 0.11)
		var fk := f0 * (1.0 - 0.06 * k) * rs.rng(0.95, 1.05)
		for i in int(d * SR):
			var t := float(i) / SR
			var u := t / d
			ph += fk * (1.0 + 0.15 * (1.0 - u)) / SR
			var pulse := 0.0
			if ph >= 1.0:
				ph -= 1.0
				pulse = 1.0
			var src := pulse + rs.rng(-0.3, 0.3)
			_svf_step(s1, src, _fc(900.0), 0.15)
			_svf_step(s2, src, _fc(2600.0), 0.2)
			var j := int(t0 * SR) + i
			if j < x.size():
				x[j] += (s1[1] + s2[1] * 0.6) * sin(PI * u)
	return x


## Regn: väsande brus plus ett tåg av små nedslag (envelope-tåg genom resonansfilter, O(n)).
## density = droppar per sekund, hiss = brus, drum = dova slag mot plåt/tak, gusts = byar.
static func _rain(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var x := _buf(float(p.get("seconds", 16.0)))
	var dens: float = p.get("density", 900.0)
	var hiss: float = p.get("hiss", 0.5)
	var drum: float = p.get("drum", 0.0)
	var gusts: float = p.get("gusts", 0.0)
	var sh := PackedFloat32Array([0.0, 0.0, 0.0])
	var sd := PackedFloat32Array([0.0, 0.0, 0.0])
	var sb := PackedFloat32Array([0.0, 0.0, 0.0])
	var env_d := 0.0
	var env_b := 0.0
	var fd := 2500.0
	var ph := rs.rng(0, TAU)
	var dk := exp(-1.0 / (0.004 * SR))
	var bk := exp(-1.0 / (0.03 * SR))
	for i in x.size():
		var t := float(i) / SR
		var g := clampf(1.0 - gusts * 0.5 + gusts * 0.5 * sin(TAU * 0.09 * t + ph) * sin(TAU * 0.023 * t), 0.15, 1.2)
		var nz := rs.rng(-1.0, 1.0)
		if rs.f() < dens * g / SR:
			env_d += rs.rng(0.2, 1.0)
			fd = rs.rng(1400.0, 5200.0)
		if drum > 0.0 and rs.f() < dens * 0.25 * g / SR:
			env_b += rs.rng(0.3, 1.0)
		env_d *= dk
		env_b *= bk
		_svf_step(sh, nz, _fc(3000.0), 0.5)
		_svf_step(sd, nz * env_d, _fc(fd), 0.15)
		_svf_step(sb, nz * env_b, _fc(220.0), 0.12)
		x[i] = sh[1] * hiss * 0.35 * g + sd[1] * 0.9 + sb[1] * drum * 1.6
	return x


## Åska: near 1 = skarp knall och tungt muller strax efter, 0 = bara dovt rullande långt bort.
static func _thunder(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 9.0)
	var x := _buf(dur)
	var near: float = p.get("near", 0.5)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
	var sc := PackedFloat32Array([0.0, 0.0, 0.0])
	var rolls: Array = []
	for k in 4 + int(rs.f() * 4.0):
		rolls.append([rs.rng(0.2, dur * 0.6), rs.rng(0.3, 1.4), rs.rng(0.4, 1.0)])
	var br := 0.0
	var att := lerpf(1.2, 0.05, near)
	for i in x.size():
		var t := float(i) / SR
		var a := 0.0
		for r in rolls:
			var u: float = (t - float(r[0])) / float(r[1])
			a += float(r[2]) * exp(-u * u)
		a *= clampf(t / att, 0.0, 1.0) * clampf((dur - t) / 2.0, 0.0, 1.0) * (0.4 + 0.6 * exp(-t / (dur * 0.5)))
		var nz := rs.rng(-1.0, 1.0)
		br = br * 0.995 + nz * 0.08
		_svf_step(s, br, _fc(lerpf(90.0, 220.0, near) * (1.0 + 0.3 * sin(t * 3.0))), 0.5)
		_svf_step(s2, nz, _fc(lerpf(250.0, 700.0, near)), 0.3)
		var crack := 0.0
		if near > 0.0 and t < 0.6:
			_svf_step(sc, nz, _fc(lerpf(5000.0, 900.0, t / 0.6)), 0.7)
			crack = (nz * 0.3 + sc[1]) * exp(-t / 0.07) * 0.9 + sc[0] * exp(-t / 0.3) * 1.2
		x[i] = (s[0] * 2.2 + s[1] * 0.8 + s2[1] * 0.25 * near) * a + crack * near
	return x


## Skott (ADR 0007): skarp knall, kort tryckstöt och mekaniskt klick. power 0..1 (luftgevär .. krut).
static func _shot(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 0.9)
	var x := _buf(dur)
	var power: float = p.get("power", 0.7)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var s2 := PackedFloat32Array([0.0, 0.0, 0.0])
	var ph := 0.0
	for i in x.size():
		var t := float(i) / SR
		var nz := rs.rng(-1.0, 1.0)
		_svf_step(s, nz, _fc(3800.0), 0.7)
		_svf_step(s2, nz, _fc(900.0), 0.8)
		var crack := (s[2] * 1.2 + nz * 0.4) * exp(-t / (0.004 + 0.006 * power))
		var body := s2[1] * exp(-t / (0.03 + 0.05 * power)) * power
		ph += TAU * (70.0 + 120.0 * exp(-t / 0.01)) / SR
		var thump := sin(ph) * exp(-t / (0.04 + 0.05 * power)) * (0.4 + 0.8 * power)
		x[i] = crack + body * 0.8 + thump
	# mekaniken: ett litet metalliskt klick strax före
	_hit(x, 0.0, {"thump_hz": 2400.0, "thump_d": 0.004, "noise_hz": 6000.0, "noise_d": 0.003, "click": 0.6}, rs, 0.25)
	return x


## Något spänt som brister (ballong, bubbelplast): en skarp brusknall utan mekanik, en kort tryckduns och
## flikarna som fladdrar några millisekunder efteråt. p: seconds, bright_hz (knallens färg), thump_hz, flutter.
static func _pop(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 0.4)
	var x := _buf(dur)
	var bright: float = p.get("bright_hz", 2600.0) * rs.rng(0.85, 1.15)
	var thump_hz: float = p.get("thump_hz", 140.0) * rs.rng(0.9, 1.1)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var ph := 0.0
	for i in x.size():
		var t := float(i) / SR
		var nz := rs.rng(-1.0, 1.0)
		_svf_step(s, nz, _fc(bright), 0.9)
		var crack := (s[1] * 1.4 + nz * 0.5) * exp(-t / 0.006)
		ph += TAU * thump_hz / SR
		var thump := sin(ph) * exp(-t / 0.018) * 0.6
		x[i] = crack + thump
	# flikarna: några korta smattrande knäppar som tystnar
	var flutter: float = p.get("flutter", 0.5)
	var n := int(3 + flutter * 6)
	for k in n:
		var t0 := 0.008 + rs.rng(0.0, 0.05) * (1.0 + float(k) * 0.3)
		_hit(x, t0, {"thump_hz": rs.rng(500.0, 1400.0), "thump_d": 0.003, "noise_hz": rs.rng(3000.0, 6000.0), "noise_d": 0.002, "click": 0.3}, rs, 0.12 * flutter * exp(-float(k) * 0.35))
	return x


## Något sprött som splittras: inharmoniska toner (glas högt och långt, porslin lägre och kort),
## ett brak, och skärvor som faller och klirrar en stund efteråt.
static func _shatter(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 1.6)
	var x := _buf(dur)
	var modes: Array = p.get("modes", [2900.0, 4300.0, 5600.0, 7100.0])
	var ring: float = p.get("ring_s", 0.22)
	for i in x.size():
		var t := float(i) / SR
		var v := 0.0
		for m in modes.size():
			v += sin(TAU * float(modes[m]) * rs.rng(0.997, 1.003) * t + float(m)) * exp(-t / (ring / (m + 1))) / (m + 1)
		x[i] = v * float(p.get("ring_amp", 0.45))
	_hit(x, 0.0, {"thump_hz": p.get("thump_hz", 260.0), "thump_d": p.get("thump_d", 0.02), "noise_hz": p.get("noise_hz", 5000.0),
		"noise_d": p.get("noise_d", 0.025), "click": 1.0, "grains": int(p.get("grains", 40)), "grain_s": p.get("grain_s", 0.25),
		"grain_hz": p.get("grain_hz", 6000.0)}, rs, 1.0)
	var lo: float = p.get("shard_lo", 2500.0)
	var hi: float = p.get("shard_hi", 6500.0)
	var n := int(p.get("shards", 18))
	for k in n:
		var tk := rs.rng(0.12, dur - 0.25) * (0.35 + 0.65 * rs.f())
		_hit(x, tk, {"thump_hz": rs.rng(lo, hi), "thump_d": float(p.get("shard_d", 0.012)), "noise_hz": hi, "noise_d": 0.004, "click": 0.4},
			rs, rs.rng(0.08, 0.35) * (1.0 - tk / dur))
	return x


## Trä som spricker: en serie torra knäppar genom en resonans, ibland ett utdraget knak.
static func _crack(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 0.8)
	var x := _buf(dur)
	var hz: float = p.get("hz", 900.0)
	var n := int(p.get("snaps", 7))
	var t := 0.0
	for k in n:
		var a := rs.rng(0.4, 1.0) * (1.0 if k == 0 else 0.7)
		_hit(x, t, {"thump_hz": hz * rs.rng(0.5, 1.4), "thump_d": float(p.get("snap_d", 0.012)), "noise_hz": hz * 3.0,
			"noise_d": 0.008, "click": 0.9, "grains": 6, "grain_s": 0.05, "grain_hz": hz * 4.0}, rs, a)
		t += rs.rng(0.006, 0.05) * (1.0 + float(k) * 0.4)
		if t > dur - 0.2:
			break
	# det tunga: själva stycket som släpper
	_hit(x, 0.0, {"thump_hz": float(p.get("body_hz", 140.0)), "thump_d": 0.05, "noise_hz": 1200.0, "noise_d": 0.03, "click": 0.3}, rs, float(p.get("body", 0.6)))
	return x


## Tyg eller papper som rivs: korniga, filtrerade brusstötar som avtar.
static func _rip(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 0.45)
	var x := _buf(dur)
	var hz: float = p.get("hz", 2600.0)
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var grain := 0.0
	for i in x.size():
		var t := float(i) / SR
		if rs.f() < 0.004:
			grain = rs.rng(0.4, 1.0)
		grain *= 0.9985
		_svf_step(s, rs.rng(-1.0, 1.0), _fc(hz * (1.0 - 0.3 * t / dur)), 0.6)
		x[i] = s[1] * (0.25 + grain) * _env(t, 0.01, dur * 0.45)
	_hit(x, 0.0, {"thump_hz": 400.0, "thump_d": 0.01, "noise_hz": hz, "noise_d": 0.01, "click": 0.6}, rs, 0.5)
	return x


## Rikoschett: en hård smäll mot ytan och kulan som tumlar iväg, ett vinande som faller i tonhöjd
## (dopplern när den far bort) och fladdrar (kulan snurrar ojämnt).
static func _ricochet(p: Dictionary, rs: Rng.Stream) -> PackedFloat32Array:
	var dur: float = p.get("seconds", 0.7)
	var x := _buf(dur)
	var hz0: float = p.get("hz", 2400.0) * rs.rng(0.85, 1.15)
	var hz1: float = hz0 * rs.rng(0.32, 0.45)
	var flutter: float = rs.rng(40.0, 90.0)
	var ph := 0.0
	var s := PackedFloat32Array([0.0, 0.0, 0.0])
	var start := 0.012
	for i in x.size():
		var t := float(i) / SR
		if t < start:
			continue
		var u := (t - start) / (dur - start)
		var hz := lerpf(hz0, hz1, pow(u, 0.6))
		ph += TAU * hz / SR
		var wob := 0.6 + 0.4 * sin(TAU * flutter * t)
		_svf_step(s, rs.rng(-1.0, 1.0), _fc(hz), 0.08)
		var tone := sin(ph) * 0.6 + s[1] * 0.5
		var env := minf(1.0, (t - start) / 0.01) * pow(1.0 - u, 1.6)
		x[i] = tone * wob * env * 0.55
	_hit(x, 0.0, {"thump_hz": 900.0, "thump_d": 0.01, "noise_hz": 5000.0, "noise_d": 0.012, "click": 1.0}, rs, 1.0)
	return x
