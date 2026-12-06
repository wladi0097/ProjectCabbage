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


## "Ours." as a legend line came out as "Unserer." in German: a possessive standing alone as a whole
## sentence, with no noun to belong to. No language may open a sentence with one.
const BARE_POSSESSIVES := ["Unser", "Unserer", "Unsere", "Unseres", "Наше", "Наш", "Наша", "Nuestro", "Nuestra",
		"Nosso", "Nossa", "Nasze", "Nasz", "Nasza", "Naše", "Náš", "Nostro", "Nostra", "À nous", "Bizim", "我们的",
		"当社のもの", "우리 것"]


func _rows() -> Array[PackedStringArray]:
	var table := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	table.get_csv_line()
	var rows: Array[PackedStringArray] = []
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() == LANGUAGES.size() + 1:
			rows.append(row)
	return rows


func test_no_sentence_is_a_possessive_without_its_noun() -> void:
	var lone := RegEx.create_from_string("(?:^|[.!?。]\\s*|\\n)(%s)[.。]" % "|".join(BARE_POSSESSIVES))
	var found: Array[String] = []
	for row in _rows():
		for i in range(2, row.size()):
			var hit := lone.search(row[i])
			if hit:
				found.append("%s: %s" % [LANGUAGES[i - 1], row[i].left(50)])
	assert_array(found).is_empty()


## The manager speaks his quota: "I'll need 40 cabbages in the next 30 seconds." Languages that dodge the
## plural with a form field ("Kapusty: 40. Termin: 30 s.") made him talk like a spreadsheet.
func test_the_manager_asks_for_his_quota_in_a_sentence_not_in_form_fields() -> void:
	var field := RegEx.create_from_string("[^\\s\\d%]: %d")
	var asks: Array = Manager.ASKS + ["A quota of %d cabbages was set. %d were moved."]
	var found: Array[String] = []
	for row in _rows():
		if not asks.has(row[0]):
			continue
		for i in range(1, row.size()):
			if field.search(row[i]):
				found.append("%s: %s" % [LANGUAGES[i - 1], row[i]])
	assert_array(found).is_empty()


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
