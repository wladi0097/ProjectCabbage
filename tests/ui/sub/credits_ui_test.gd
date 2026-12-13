extends GdUnitTestSuite

const CreditsUi := preload("res://ui/sub/credits_ui.gd")
const SAMPLE := "Game\n\n# ---- Made by\nStudio\n\nhey@studio.com\n\n# --- Music\n\"Song\" Someone\nLicensed under CC BY 4.0\n\n"


func test_the_line_before_the_first_heading_is_the_game_title() -> void:
	assert_str(CreditsUi.parse(SAMPLE).title).is_equal("Game")


func test_a_hash_line_opens_a_section_named_without_its_dashes() -> void:
	var names: Array = CreditsUi.parse(SAMPLE).sections.map(func(s): return s.name)
	assert_array(names).is_equal(["Made by", "Music"])


func test_blank_lines_split_a_section_into_entries_and_trailing_blanks_add_none() -> void:
	var sections: Array = CreditsUi.parse(SAMPLE).sections
	assert_array(sections[0].entries).is_equal([PackedStringArray(["Studio"]), PackedStringArray(["hey@studio.com"])])
	assert_array(sections[1].entries).is_equal([PackedStringArray(["\"Song\" Someone", "Licensed under CC BY 4.0"])])


func test_license_lines_and_links_are_fine_print_but_names_are_not() -> void:
	assert_bool(CreditsUi.is_fine_print("Licensed under the MIT License")).is_true()
	assert_bool(CreditsUi.is_fine_print("http://creativecommons.org/licenses/by/4.0/")).is_true()
	assert_bool(CreditsUi.is_fine_print("ZapSplat (zapsplat.com)")).is_false()
	assert_bool(CreditsUi.is_fine_print("Steam and the Steam logo are trademarks of Valve Corporation")).is_true()


func test_the_shipped_credits_have_no_todo_and_every_section_credits_someone() -> void:
	var text := FileAccess.get_file_as_string(CreditsUi.CREDITS_PATH)
	assert_str(text).not_contains("TODO")
	for section in CreditsUi.parse(text).sections:
		assert_bool(section.entries.is_empty()).override_failure_message(section.name).is_false()


func test_a_logo_line_is_an_image_and_the_settings_credits_show_it_in_ink() -> void:
	assert_str(CreditsUi.image_of("[logo] res://assets/sprites/ui/no_more_sleep_logo.png")).is_equal("res://assets/sprites/ui/no_more_sleep_logo.png")
	assert_str(CreditsUi.image_of("No more Sleep")).is_empty()
	var page: Control = auto_free((load("res://ui/sub/credits_ui.tscn") as PackedScene).instantiate())
	add_child(page)
	var logos := page.find_children("*", "TextureRect", true, false).filter(func(n: Node) -> bool:
		return (n as TextureRect).texture != null and (n as TextureRect).texture.resource_path.ends_with("no_more_sleep_logo.png"))
	assert_int(logos.size()).is_equal(1)
	assert_float((logos[0] as TextureRect).self_modulate.get_luminance()).is_less(0.3)  # Dark on the paper.


func _section(lines: int) -> Dictionary:
	var entry := PackedStringArray()
	for i in lines:
		entry.append("Name %d" % i)
	return {"name": "S", "entries": [entry]}


func test_the_sections_fill_the_columns_in_reading_order_with_about_as_many_lines_each() -> void:
	var sections: Array[Dictionary] = [_section(1), _section(1), _section(1), _section(1), _section(10), _section(10)]
	assert_array(Array(CreditsUi.columns_of(sections, 3))).is_equal([0, 0, 0, 0, 1, 2])
	var equal: Array[Dictionary] = [_section(3), _section(3), _section(3), _section(3)]
	assert_array(Array(CreditsUi.columns_of(equal, 4))).is_equal([0, 1, 2, 3])
	var one: Array[Dictionary] = [_section(40)]
	assert_array(Array(CreditsUi.columns_of(one, 4))).is_equal([0])


func test_no_credits_column_stays_empty_while_sections_are_left_for_it() -> void:
	var skewed: Array[Dictionary] = [_section(3), _section(3), _section(40)]
	assert_array(Array(CreditsUi.columns_of(skewed, 3))).is_equal([0, 1, 2])
	var late: Array[Dictionary] = [_section(40), _section(1), _section(1), _section(1)]
	assert_array(Array(CreditsUi.columns_of(late, 3))).is_equal([0, 1, 1, 2])


func test_a_long_credit_line_weighs_as_the_rows_it_wraps_to() -> void:
	var long_line: Array[Dictionary] = [
		{"name": "A", "entries": [PackedStringArray(["x".repeat(CreditsUi.CHARS_PER_ROW * 6)])]},
		_section(1), _section(1), _section(1)]
	assert_array(Array(CreditsUi.columns_of(long_line, 2))).is_equal([0, 1, 1, 1])


func test_the_whole_credits_page_with_its_back_button_fits_a_16_by_9_screen() -> void:
	var page: Control = auto_free((load("res://ui/sub/credits_ui.tscn") as PackedScene).instantiate())
	add_child(page)
	page.size = Vector2(1920, 1080)
	await await_idle_frame()
	await await_idle_frame()
	var screen := Rect2(Vector2.ZERO, page.size)
	assert_bool(screen.encloses((page.get_node("Page") as Control).get_global_rect())).is_true()
	var shown := 0
	for column in page.get_node("%Sections").get_children():
		shown += column.get_child_count()
	assert_int(shown).is_equal(CreditsUi.parse(FileAccess.get_file_as_string(CreditsUi.CREDITS_PATH)).sections.size())



func test_the_credits_name_kenneys_particle_pack() -> void:
	var text := FileAccess.get_file_as_string(CreditsUi.CREDITS_PATH)
	assert_str(text).contains("Particle Pack by Kenney Vleugels")
	assert_str(text).contains("kenney.nl")
