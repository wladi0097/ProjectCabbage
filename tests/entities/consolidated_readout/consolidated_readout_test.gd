extends GdUnitTestSuite

const SCENE := "res://entities/consolidated_readout/consolidated_readout.tscn"

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save
	SaveManager.save = SaveGame.new()


func after_test() -> void:
	SaveManager.save = _real_save


func test_the_readout_shows_dollars_findings_cabbages_and_the_universe_share() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var save := SaveManager.save
	save.rocket_launched = true
	save.coins = 1600000
	save.findings = 900000
	save.stock = 49700
	save.universe_owned = 3.2e-20
	var readout: ConsolidatedReadout = auto_free((load(SCENE) as PackedScene).instantiate())
	add_child(readout)
	await await_idle_frame()
	var shown := []
	for line in ["Coins", "Findings", "Stock", "Universe"]:
		shown.append((readout.get_node("Lines/" + line) as Label3D).text)
	TranslationServer.set_locale(locale)
	assert_array(shown).is_equal(["$1.6M", "¶900K", "49.7K CABBAGES", "SHARE " + Num.percent(3.2e-20) + "%"])


func test_the_tape_prints_a_line_per_new_decimal_place() -> void:
	var save := SaveGame.new()
	save.universe_owned = 1e-28
	ConsolidatedReadout.print_places(save)
	assert_int(save.survey_tape.size()).is_equal(0)
	save.universe_owned = 3.2e-25
	ConsolidatedReadout.print_places(save)
	assert_array(Array(save.survey_tape)).is_equal([ConsolidatedReadout.place_line(1),
			ConsolidatedReadout.place_line(2), ConsolidatedReadout.place_line(3)])
	ConsolidatedReadout.print_places(save)
	assert_int(save.survey_tape.size()).is_equal(3)


func test_a_place_line_prints_the_share_at_that_place_with_every_leading_zero() -> void:
	assert_str(ConsolidatedReadout.place_line(1)).is_equal("0." + "0".repeat(26) + "1%")


func test_a_thirty_decimal_share_line_prints_on_one_line_of_the_paper() -> void:
	var readout: Node3D = auto_free(load(SCENE).instantiate())
	var paper := readout.get_node("Tape/Print") as Label3D
	var longest := "0." + "0".repeat(27) + "123%"  # 30 places, the longest the tape prints.
	var wide := paper.font.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, paper.font_size).x
	assert_float(wide).is_less_equal(paper.width)
	assert_int(paper.autowrap_mode).is_equal(TextServer.AUTOWRAP_WORD)  # Never broken mid-number.


func test_the_tape_keeps_only_its_last_forty_lines() -> void:
	var save := SaveGame.new()
	for k in 45:
		ConsolidatedReadout.tape(save, "LINE %d" % k)
	assert_int(save.survey_tape.size()).is_equal(ConsolidatedReadout.TAPE_KEEP)
	assert_str(save.survey_tape[0]).is_equal("LINE 5")


func test_the_seven_segment_glass_is_never_asked_for_a_v_it_cannot_draw() -> void:
	var locale := TranslationServer.get_locale()
	var save := SaveGame.new()
	save.universe_owned = 3.2e-20
	for lang: String in ["en", "de"]:
		TranslationServer.set_locale(lang)
		for line in ConsolidatedReadout.lines(save):
			assert_str(line.to_upper()).override_failure_message(lang + ": " + line).not_contains("V")
	TranslationServer.set_locale(locale)


func test_the_paper_shows_the_five_newest_lines_with_the_newest_at_the_slot() -> void:
	var lines := PackedStringArray()
	for k in 10:
		lines.append("LINE %d" % k)
	var text := ConsolidatedReadout.paper_text(lines)
	assert_str(text.get_slice("\n", 0)).is_equal("LINE 9")
	assert_int(text.get_slice_count("\n")).is_equal(5)


func test_the_tape_prints_with_the_view_closed_once_the_rocket_has_launched() -> void:
	var save := SaveManager.save
	save.rocket_launched = true
	save.universe_owned = 1e-26
	var readout: ConsolidatedReadout = auto_free((load(SCENE) as PackedScene).instantiate())
	add_child(readout)
	await await_idle_frame()
	await await_idle_frame()
	assert_int(save.survey_tape.size()).is_equal(2)
	assert_str((readout.get_node("Tape/Print") as Label3D).text.get_slice("\n", 0)).is_equal(ConsolidatedReadout.place_line(2))
