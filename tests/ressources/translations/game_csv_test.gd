extends GdUnitTestSuite
## A comma in an unquoted field splits a row into extra columns, and the German text shows only what
## came before the comma ("2,5K" read as "2": the 2026-12-04 achievement review).


func test_every_translation_row_has_exactly_a_key_an_english_and_a_german_column() -> void:
	var table := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	var broken: Array[String] = []
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue  # The file's last line break.
		if row.size() != 3:
			broken.append(row[0].left(40))
	assert_array(broken).is_empty()
