## The languages the game's own text is written in: game.csv's columns after `keys` (en, de, and every
## language added later). Fit tests loop over these, so a new column is checked the day it lands.

const CSV := "res://ressources/translations/game.csv"


static func all() -> PackedStringArray:
	return FileAccess.open(CSV, FileAccess.READ).get_csv_line().slice(1)


## Every text in `locale`'s column of game.csv.
static func column(locale: String) -> PackedStringArray:
	var table := FileAccess.open(CSV, FileAccess.READ)
	var at := table.get_csv_line().find(locale)
	var texts := PackedStringArray()
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() > at:
			texts.append(row[at])
	return texts
