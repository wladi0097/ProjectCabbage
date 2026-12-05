extends GdUnitTestSuite

const FONT := preload("res://assets/fonts/oswald_font.tres")


## A FitLabel `width` px wide printing at 40 px.
func _label(width: float, wrapped := false, lines := 0) -> FitLabel:
	var label: FitLabel = auto_free(FitLabel.new())
	label.add_theme_font_override(&"font", FONT)
	label.add_theme_font_size_override(&"font_size", 40)
	label.lines = lines
	if wrapped:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	label.size = Vector2(width, 300.0)
	return label


func _wide(shown: String, px: int) -> float:
	return FONT.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func test_a_line_that_fits_its_box_keeps_its_theme_size() -> void:
	assert_int(_label(600.0).size_for("START HAGGLING")).is_equal(40)


func test_a_line_too_wide_for_its_box_shrinks_until_it_fits() -> void:
	var label := _label(250.0)
	assert_float(_wide("IN THE PURSE $10M", 40)).is_greater(250.0)
	var px := label.size_for("IN THE PURSE $10M")
	assert_int(px).is_less(40)
	assert_float(_wide("IN THE PURSE $10M", px)).is_less(250.0)


func test_a_line_never_shrinks_under_three_quarters_of_its_size_so_it_still_reads() -> void:
	assert_float(FitLabel.READABLE).is_greater_equal(0.75)
	assert_int(_label(20.0).size_for("A VERY LONG LINE INDEED")).is_equal(ceili(40 * FitLabel.READABLE))


func test_a_wrapped_label_shrinks_only_for_a_word_wider_than_its_box() -> void:
	var label := _label(300.0, true)
	assert_int(label.size_for("MANY SHORT WORDS ON MANY LINES OF A LONG SENTENCE")).is_equal(40)
	var word := "SUPERCALIFRAGILISTIC"
	var room := _wide(word, 36) + 0.5  # A box the word fits at 36 px, not at 37.
	label.size = Vector2(room, 300.0)
	assert_int(label.size_for(word)).is_equal(36)


func test_a_wrapped_label_with_a_line_limit_shrinks_onto_that_many_lines() -> void:
	var label := _label(560.0, true, 1)
	var px := label.size_for("PROCES-VERBAL DE NEGOCIATION")
	assert_float(_wide("PROCES-VERBAL DE NEGOCIATION", px)).is_less_equal(560.0)


func test_a_label_refits_when_its_text_changes_and_reprints_its_page() -> void:
	var page: SubViewport = auto_free(SubViewport.new())
	page.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(page)
	var label: FitLabel = FitLabel.new()
	label.add_theme_font_override(&"font", FONT)
	label.add_theme_font_size_override(&"font_size", 40)
	page.add_child(label)
	label.size = Vector2(250.0, 60.0)
	label.text = "IN THE PURSE $10M"
	label._process(0.0)
	assert_int(label.get_theme_font_size(&"font_size")).is_less(40)
	assert_int(page.render_target_update_mode).is_equal(SubViewport.UPDATE_ONCE)
	label.text = "PURSE"
	label._process(0.0)
	assert_int(label.get_theme_font_size(&"font_size")).is_equal(40)
