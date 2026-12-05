class_name MapFixtures
extends RefCounted
## Mapas y leyenda minimos para tests de overworld puros (sin leer data/maps).

const LEGEND := {"chars": {
	",": {"ts": "field", "atlas": [1, 4]},
	"#": {"ts": "nature", "atlas": [4, 10], "under": ",", "tall_grass": true},
	"~": {"ts": "water", "atlas": [1, 1], "solid": true},
	"T": {"ts": "nature", "atlas": [0, 0], "size": [2, 2], "solid": true},
	"H": {"ts": "house", "atlas": [0, 0], "size": [4, 3], "solid": true, "open": [[1, 2]]},
	"X": {"solid": true},
}}


static func map(extra: Dictionary = {}) -> MapData:
	var d: Dictionary = {
		"id": "t", "encounter_zone": "zona", "outdoor": true, "fill": ",",
		"layers": {
			"ground": [
				"..........",
				"..#.......",
				"..........",
				"........~.",
				"..........",
				"..........",
			],
			"over": [
				"T.........",
				"..........",
				"..........",
				"...H......",
				"..........",
				"..........",
			],
		},
		"warps": [{"at": [4, 5], "to": "otro", "to_at": [1, 1], "facing": "up"}],
		"signs": [{"at": [8, 0], "text": "cartel"}],
		"triggers": [{"rect": [6, 2, 2, 1], "script": "intro", "if_not_flag": "visto"}],
	}
	d.merge(extra, true)
	return MapData.parse(d, LEGEND)
