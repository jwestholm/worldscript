extends SceneTree
## Skriver ett ljud ur katalogen som wav (för att lyssna på eller analysera syntesen utan att starta spelet).
## godot4 --headless --path . --script res://tools/sound_wav.gd -- sound.scream_far ut.wav [variant]

const Synth = preload("res://engine/audio/synth.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var sid: String = a[0]
	var path := "res://content/sounds/%s.json" % sid.trim_prefix("sound.")
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var v := int(a[2]) if a.size() > 2 else 0
	var x := Synth.render(String(m["recipe"]), m.get("synth", {}), hash(sid) + v * 7919)
	var wav := Synth.to_wav(x, false)
	wav.save_to_wav(a[1])
	print("WAV %s %.2f s -> %s" % [sid, float(x.size()) / float(Synth.SR), a[1]])
	quit()
