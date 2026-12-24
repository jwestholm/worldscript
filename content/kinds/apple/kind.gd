extends "res://content/kinds/birch/kind.gd"
## Gammalt äppelträd: lågt, knotigt och lutande, breda grenar nära marken, äpplen kvar på grenarna och
## nedfallna i gräset. Delar björkens bygge (shape + frukt).


func shape() -> Dictionary:
	return {"kind": "apple", "h": [3.4, 5.2], "bark": "bark_dark", "bark_dark": "bark_dark", "spots": 0.0,
		"branches": [6.0, 9.0], "branch_t": [0.22, 0.6], "branch_len": [0.36, 0.56], "lean": 0.38,
		"crown": [1.2, 1.8], "leaf_a": "broadleaf_a", "leaf_b": "broadleaf_b", "cards_per_tip": 18.0, "card_size": [0.35, 0.55],
		"radius": 0.04, "tex": "birch",
		"fruit": {"per_tip": [0, 2], "ground": [5, 14], "colors": [[0.62, 0.12, 0.08], [0.7, 0.55, 0.16], [0.55, 0.2, 0.1]]}}
