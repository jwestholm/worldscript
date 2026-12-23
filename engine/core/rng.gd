extends RefCounted
## hash32-v1: deterministisk slump. Varje värde är en ren funktion av (seed, salt, a, b),
## så det finns ingen gemensam ström som kan rubbas av byggordning eller nya lager.

const M32 := 0xFFFFFFFF
const VERSION := "hash32-v1"

var value: int


func _init(seed_value: int) -> void:
	value = seed_value & M32


static func mul32(a: int, b: int) -> int:
	a &= M32
	b &= M32
	var lo := (a * (b & 0xFFFF)) & M32
	var hi := ((a * (b >> 16)) & 0xFFFF) << 16
	return (lo + hi) & M32


static func hash32(x: int) -> int:
	x &= M32
	x ^= x >> 16
	x = mul32(x, 0x7feb352d)
	x ^= x >> 15
	x = mul32(x, 0x846ca68b)
	x ^= x >> 16
	return x


## FNV-1a över text, för att härleda under-seeds ur namn (lager-ID, kind).
static func hash_str(t: String) -> int:
	var h := 0x811C9DC5
	for c in t.to_utf8_buffer():
		h = mul32(h ^ c, 0x01000193)
	return h


static func from_hex(t: String) -> int:
	return t.hex_to_int() & M32


## Ny oberoende ström för ett namn (t.ex. ett lager-ID).
func derive(name: String) -> RefCounted:
	return get_script().new(hash32(value ^ hash_str(name)))


func f(salt: int, a: int = 0, b: int = 0) -> float:
	var h := hash32(value ^ mul32(salt, 0x9E3779B1))
	h = hash32(h ^ (a & M32))
	h = hash32(h ^ (b & M32))
	return float(h) / 4294967296.0


func range_f(salt: int, lo: float, hi: float, a: int = 0, b: int = 0) -> float:
	return lo + (hi - lo) * f(salt, a, b)


func pick(salt: int, n: int, a: int = 0, b: int = 0) -> int:
	return mini(int(f(salt, a, b) * n), n - 1)


func noise_seed(salt: int) -> int:
	return hash32(value ^ mul32(salt, 0x9E3779B1)) & 0x7FFFFFFF


## Sekventiell ström (för mesh-detaljer i presentationen, inte för layout).
class Stream:
	const R = preload("res://engine/core/rng.gd")
	var s: int

	func _init(seed_value: int) -> void:
		s = seed_value & 0xFFFFFFFF

	func f() -> float:
		s = R.hash32(s + 0x6D2B79F5)
		return float(s) / 4294967296.0

	func rng(a: float, b: float) -> float:
		return a + (b - a) * f()
