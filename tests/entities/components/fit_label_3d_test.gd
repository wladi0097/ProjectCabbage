extends GdUnitTestSuite

const FONT := preload("res://assets/fonts/oswald_font.tres")


## A plate `box` m wide holding a FitLabel3D at 64 px, 1 mm a pixel.
func _label(box: float, wrap_px := 0.0, lines := 1) -> FitLabel3D:
	var label: FitLabel3D = auto_free(FitLabel3D.new())
	label.font = FONT
	label.font_size = 64
	label.pixel_size = 0.001
	label.box = box
	label.lines = lines
	if wrap_px > 0.0:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.width = wrap_px
	return label


func _metres(label: FitLabel3D, shown: String) -> float:
	return FONT.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, label.size_for(shown)).x * label.pixel_size


func test_a_3d_word_that_fits_its_plate_keeps_its_scene_size() -> void:
	var label := _label(1.0)
	assert_int(label.size_for("LEDGER")).is_equal(64)


func test_a_3d_word_too_wide_for_its_plate_shrinks_until_it_fits() -> void:
	var label := _label(0.35)
	var wide := FONT.get_string_size("LIBRO DE CUENTAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * 0.001
	assert_float(wide).is_greater(0.35)
	assert_int(label.size_for("LIBRO DE CUENTAS")).is_less(64)
	assert_float(_metres(label, "LIBRO DE CUENTAS")).is_less_equal(0.35)


func test_a_3d_word_never_shrinks_under_six_tenths_of_its_scene_size_so_it_still_reads() -> void:
	assert_float(FitLabel3D.READABLE).is_greater_equal(0.6)
	assert_int(_label(0.01).size_for("A VERY LONG WORD INDEED")).is_equal(ceili(64 * FitLabel3D.READABLE))


func test_each_line_of_a_two_line_3d_word_must_fit_its_plate() -> void:
	var label := _label(0.2)
	var one := label.size_for("PERSONNEL DEPOT")
	assert_int(label.size_for("PERSONNEL\nDEPOT")).is_greater(one)  # Each line is measured, not the pair.
	assert_float(_metres(label, "PERSONNEL")).is_less_equal(0.2)


func test_a_wrapped_3d_word_shrinks_until_it_takes_no_more_lines_than_its_plate_has() -> void:
	var label := _label(0.5, 300.0, 2)
	var shown := "ONE TWO THREE FOUR FIVE"
	var paragraph := TextParagraph.new()
	paragraph.add_string(shown, FONT, 64)
	paragraph.width = 300.0
	assert_int(paragraph.get_line_count()).is_greater(2)
	var px := label.size_for(shown)
	assert_int(px).is_less(64)
	paragraph = TextParagraph.new()
	paragraph.add_string(shown, FONT, px)
	paragraph.width = 300.0
	assert_int(paragraph.get_line_count()).is_less_equal(2)


func test_a_3d_word_refits_when_its_text_changes() -> void:
	var label := _label(0.2)
	add_child(label)
	assert_int(label.font_size).is_equal(64)
	label.text = "LIBRO DE CUENTAS"
	label._process(0.0)
	assert_int(label.font_size).is_less(64)
	label.text = "LEDGER"
	label._process(0.0)
	assert_int(label.font_size).is_equal(64)


func test_a_word_without_spaces_is_never_broken_on_a_wrapped_plate_it_shrinks_onto_one_line() -> void:
	# デスクへ ("to the desk") broke as デスク / へ on the farm TV's two-line keys.
	var label := _label(0.2, 200.0, 2)
	label.text = "デスクへ"
	add_child(label)
	assert_float(FONT.get_string_size("デスクへ", HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * 0.001).is_greater(0.2)
	assert_int(label.autowrap_mode).is_equal(TextServer.AUTOWRAP_OFF)
	assert_int(label.font_size).is_less(64)
	assert_float(_metres(label, "デスクへ")).is_less_equal(0.2)


func test_words_with_spaces_still_wrap_on_their_plate() -> void:
	var label := _label(0.2, 200.0, 2)
	label.text = "TO THE DESK"
	add_child(label)
	assert_int(label.autowrap_mode).is_equal(TextServer.AUTOWRAP_WORD_SMART)


func test_a_word_without_spaces_too_long_for_one_line_even_small_wraps_after_all() -> void:
	var label := _label(0.1, 100.0, 3)
	label.text = "回到办公桌回到办公桌"
	add_child(label)
	assert_int(label.autowrap_mode).is_equal(TextServer.AUTOWRAP_WORD_SMART)
	label.text = "DESK"
	label._process(0.0)
	assert_int(label.autowrap_mode).is_equal(TextServer.AUTOWRAP_OFF)  # Decided again for every text.
