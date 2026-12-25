extends RefCounted
## Fågelflockar (en entitet = en flock kring sin punkt). Meshen är kropp och två vingar; bird.gdshader slår med
## vingarna. Banorna räknas i flock.gd (Lissajous-kurvor med olika faser kring mitten, mjukt brus).

const BIRD = preload("res://content/kinds/city_birds/bird.gdshader")
const Flock = preload("res://content/kinds/city_birds/flock.gd")
const Geo = preload("res://engine/presentation/geo.gd")

const SPEC := {"gull": [Color(0.92, 0.92, 0.9), Color(0.55, 0.57, 0.6), 1.3, 7.0, 0.85],
	"pigeon": [Color(0.5, 0.52, 0.56), Color(0.36, 0.37, 0.42), 0.65, 11.0, 0.2],
	"jackdaw": [Color(0.1, 0.1, 0.11), Color(0.16, 0.16, 0.18), 0.7, 9.5, 0.3]}


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var sp := String(p["species"])
	var spec: Array = SPEC.get(sp, SPEC["gull"])
	var mesh: Mesh = style.cached("bird_" + sp, func() -> Mesh: return _mesh(spec))
	var f := Flock.new()
	f.name = "Flock"
	var hv: Array = p["height_m"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(e.get("id", sp)))
	var mat := ShaderMaterial.new()
	mat.shader = BIRD
	f.setup(mesh, mat, int(p["count"]), float(p["radius_m"]), float(hv[0]), float(hv[1]), float(p["speed_mps"]), float(spec[3]), float(spec[4]), rng)
	return f


static func _mesh(spec: Array) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := float(spec[2])
	var top: Color = (spec[0] as Color).srgb_to_linear()
	var tip: Color = (spec[1] as Color).srgb_to_linear()
	# kropp (en smal romb), vingar (två trianglar med mörkare spetsar), stjärt
	var pts := [
		[Vector3(0, 0, 0.32 * s), Vector3(0.06 * s, 0, 0), Vector3(-0.06 * s, 0, 0), top],
		[Vector3(0.06 * s, 0, 0), Vector3(0, 0, -0.3 * s), Vector3(-0.06 * s, 0, 0), top],
		[Vector3(0.05 * s, 0, 0.1 * s), Vector3(0.5 * s, 0, -0.06 * s), Vector3(0.05 * s, 0, -0.1 * s), top],
		[Vector3(-0.05 * s, 0, 0.1 * s), Vector3(-0.05 * s, 0, -0.1 * s), Vector3(-0.5 * s, 0, -0.06 * s), top],
		[Vector3(0.3 * s, 0, 0.0), Vector3(0.5 * s, 0, -0.06 * s), Vector3(0.32 * s, 0, -0.08 * s), tip],
		[Vector3(-0.3 * s, 0, 0.0), Vector3(-0.32 * s, 0, -0.08 * s), Vector3(-0.5 * s, 0, -0.06 * s), tip],
		[Vector3(0, 0, -0.25 * s), Vector3(0.08 * s, 0, -0.4 * s), Vector3(-0.08 * s, 0, -0.4 * s), top]]
	for t in pts:
		for k in 3:
			st.set_normal(Vector3.UP)
			st.set_color(t[3])
			st.add_vertex(t[k])
	return st.commit()
