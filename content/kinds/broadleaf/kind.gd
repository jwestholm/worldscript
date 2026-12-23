extends "res://content/kinds/birch/kind.gd"
## Lövträd med rund, tät krona (lind/lönn-typ) och mörk bark. Delar björkens bygge.


func shape() -> Dictionary:
	return {"kind": "broadleaf", "h": [9.0, 13.0], "bark": "bark", "bark_dark": "bark_dark", "spots": 0.0,
		"branches": [9.0, 13.0], "branch_t": [0.32, 0.8], "branch_len": [0.22, 0.34], "lean": 0.15,
		"crown": [1.9, 2.7], "leaf_a": "broadleaf_a", "leaf_b": "broadleaf_b", "cards_per_tip": 26.0, "card_size": [0.6, 0.9],
		"radius": 0.02, "tex": "birch"}
