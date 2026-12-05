extends GdUnitTestSuite
## A comma in an unquoted field splits a row into extra columns, and the German text shows only what
## came before the comma ("2,5K" read as "2": the 2026-12-04 achievement review).

const LANGUAGES: Array[String] = ["en", "de", "ru", "zh", "es", "ja", "pt", "pl", "fr", "ko", "tr", "it", "cs", "uk"]


func test_the_game_text_has_a_column_for_every_language_the_menus_have() -> void:
	var game := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	var menus := FileAccess.open("res://ressources/translations/translations.csv", FileAccess.READ)
	var header := Array(menus.get_csv_line())
	assert_array(Array(game.get_csv_line())).is_equal(header)
	assert_array(Array(LANGUAGES)).is_equal(header.slice(1))


func test_every_translation_row_has_a_key_and_one_text_per_language() -> void:
	var table := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	var broken: Array[String] = []
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue  # The file's last line break.
		if row.size() != LANGUAGES.size() + 1:
			broken.append(row[0].left(40))
	assert_array(broken).is_empty()


func test_no_translation_is_left_empty() -> void:
	var table := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	table.get_csv_line()
	var empty: Array[String] = []
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue
		for i in range(1, row.size()):
			if row[i].strip_edges().is_empty():
				empty.append("%s: %s" % [LANGUAGES[i - 1], row[0].left(40)])
	assert_array(empty).is_empty()
