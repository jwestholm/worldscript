extends RefCounted
## Zombie: jägarens rigg med zombiens rörelser (rig.gd). Gråblek hud, ingen mössa eller gevär, kläder efter "role".
## Kläder och hud är ljusa med flit: skjutbanans kamera ska se kulhålen (färgguiden: nivå >= 120 där skotten landar).
## Med MakeHuman-kroppar (ADR 0008) har varje roll några modeller (män och kvinnor, olika skador); vilken det blir
## väljs efter entitetens id, så samma zombie ser alltid likadan ut. "outfit_mesh" i params väljer en bestämd.

const Rig = preload("res://content/kinds/zombie/rig.gd")
const ROLES := {
	"vaktmastare": {"outfit_mesh": "overall", "shirt_color": [0.62, 0.74, 0.8], "trouser_color": [0.5, 0.6, 0.66]},
	"larare": {"outfit_mesh": "randig", "shirt_color": [0.86, 0.8, 0.62], "trouser_color": [0.55, 0.56, 0.5]},
	"personal": {"outfit_mesh": "skjorta", "shirt_color": [0.84, 0.86, 0.8], "trouser_color": [0.56, 0.6, 0.64]},
	"kund": {"outfit_mesh": "skjorta", "shirt_color": [0.9, 0.62, 0.5], "trouser_color": [0.5, 0.58, 0.7]},
	"vakt": {"outfit_mesh": "overall", "shirt_color": [0.6, 0.68, 0.74], "trouser_color": [0.42, 0.46, 0.5]},
	"sjukhus": {"outfit_mesh": "skjorta", "shirt_color": [0.7, 0.86, 0.8], "trouser_color": [0.7, 0.86, 0.8]},
}
const DEFAULTS := {"hat": "none", "rifle": false, "beard": false, "skin_color": [0.6, 0.72, 0.52], "eye_color": [0.95, 0.92, 0.6]}


## Rollernas modeller (tools/mk_body.py MODELS): vaktmästaren är alltid den skållade i overall.
const MODELS := {
	"vaktmastare": ["overall"], "vakt": ["overall"],
	"larare": ["randig", "kofta", "drakt", "kavaj"],
	"personal": ["skjorta", "kofta", "trana", "randig"],
	"kund": ["kavaj", "trana", "drakt", "skjorta", "kofta"],
	"sjukhus": ["skjorta", "kofta", "drakt"],
}


func node(e: Dictionary, p: Dictionary, style: Object, _ctx: Object) -> Node3D:
	var q := DEFAULTS.duplicate()
	var role := String(p.get("role", "personal"))
	q.merge(ROLES.get(role, ROLES["personal"]), true)
	var pick: Array = MODELS.get(role, [])
	if not pick.is_empty():
		q["outfit_mesh"] = pick[absi(hash(String(e.get("id", "")))) % pick.size()]
	q.merge(p, true)
	var rig := Rig.new()
	rig.build(style, q)
	return rig
