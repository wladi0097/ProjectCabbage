## The languages the game's own text is written in: game.csv's columns after `keys` (en, de, and every
## language added later). Fit tests loop over these, so a new column is checked the day it lands.

const CSV := "res://ressources/translations/game.csv"


static func all() -> PackedStringArray:
	return FileAccess.open(CSV, FileAccess.READ).get_csv_line().slice(1)


## Every language's column of game.csv (locale -> its texts), read in one pass.
static func columns() -> Dictionary:
	var table := FileAccess.open(CSV, FileAccess.READ)
	var head := table.get_csv_line()
	var out := {}
	for at in range(1, head.size()):
		out[head[at]] = []
	while not table.eof_reached():
		var row := table.get_csv_line()
		for at in range(1, mini(row.size(), head.size())):
			out[head[at]].append(row[at])
	return out
