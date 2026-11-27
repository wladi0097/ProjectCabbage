extends GdUnitTestSuite

const SCENE := "res://entities/components/digital_readout.tscn"
const CABBAGE := Color(0.48, 0.75, 0.26)

var _real_save: SaveGame
var _locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	SaveManager.save = SaveGame.new()
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	SaveManager.save = _real_save
	TranslationServer.set_locale(_locale)


func _readout() -> DigitalReadout:
	var readout: DigitalReadout = auto_free((load(SCENE) as PackedScene).instantiate())
	readout.mark = "$"
	add_child(readout)
	return readout


func _stamp() -> void:
	SaveManager.save.stamped.append(DigitalReadout.CARD)


func test_the_readout_stays_dark_until_print_larger_numbers_is_stamped() -> void:
	var readout := _readout()
	readout.show_value(1234)
	assert_bool(readout.visible).is_false()
	_stamp()
	readout.show_value(1234)
	assert_bool(readout.visible).is_true()


func test_a_loaded_save_with_the_card_shows_the_readout_at_once() -> void:
	_stamp()
	assert_bool(_readout().visible).is_true()


func test_the_readout_prints_the_value_as_num_text_after_its_sign() -> void:
	_stamp()
	var readout := _readout()
	readout.show_value(1234567)
	assert_str((readout.get_node("Figures/Ink") as Label3D).text).is_equal("$" + Num.text(1234567)).is_equal("$1.2M")


func test_in_german_the_readout_writes_a_decimal_comma() -> void:
	_stamp()
	var readout := _readout()
	TranslationServer.set_locale("de")
	readout.show_value(1234567)
	assert_str((readout.get_node("Figures/Ink") as Label3D).text).is_equal("$1,2M")


func test_the_readout_keeps_counting_past_999_999_999() -> void:
	_stamp()
	var readout := _readout()
	readout.show_value(4500000000)
	assert_str((readout.get_node("Figures/Ink") as Label3D).text).is_equal("$4.5B")
	readout.show_value(12000000000000)
	assert_str((readout.get_node("Figures/Ink") as Label3D).text).is_equal("$12T")


func test_stamped_live_the_figures_flicker_on_in_about_half_a_second() -> void:
	var total := 0.0
	for span in DigitalReadout.FLICKER:
		total += span
	assert_float(total).is_between(0.4, 0.6)
	var readout := _readout()
	_stamp()
	readout.show_value(5)
	var ink := readout.get_node("Figures/Ink") as Label3D
	# The flicker's own clock, stepped by hand (no real frames pass: the same under any load).
	readout.flicker_tween.custom_step(0.01)
	assert_bool(ink.visible).is_false()
	readout.flicker_tween.custom_step(0.29)
	assert_bool(readout.flicker_tween.is_running()).is_true()
	readout.flicker_tween.custom_step(0.4)
	assert_bool(ink.visible).is_true()
	assert_bool(readout.flicker_tween.is_running()).is_false()


func test_the_readout_green_is_pale_and_never_as_saturated_as_the_cabbage() -> void:
	assert_float(DigitalReadout.INK.s).is_less(CABBAGE.s * 0.6)
	assert_float(DigitalReadout.INK.v).is_greater(0.8)
	assert_bool((auto_free(load(SCENE).instantiate()).get_node("Figures/Ink") as Label3D).modulate.is_equal_approx(DigitalReadout.INK)).is_true()


func test_the_ghost_layer_lights_every_cell_of_the_window_right_aligned_with_the_figures() -> void:
	assert_str(DigitalReadout.ghost_for("$4.5B", 6)).is_equal("~.".repeat(6))
	assert_str(DigitalReadout.ghost_for("$4.5B", 2)).is_equal("~.".repeat(4))  # Never fewer cells than figures.
	assert_str(DigitalReadout.ghost_for("¶12", 5)).is_equal("~.~.¶~.~.")
	_stamp()
	var readout := _readout()
	readout.show_value(4500000000)
	assert_str((readout.get_node("Figures/Ghost") as Label3D).text).is_equal(DigitalReadout.ghost_for("$4.5B", readout.cells))


func test_the_readout_font_draws_every_character_it_prints() -> void:
	var font := (auto_free(load(SCENE).instantiate()).get_node("Figures/Ink") as Label3D).font
	var dseg: Font = (font as FontVariation).base_font
	for c in "0123456789KMBTQ$.,~":
		assert_bool(dseg.has_char(c.unicode_at(0))).override_failure_message(c).is_true()
	assert_bool(font.fallbacks.any(func(f: Font) -> bool: return f.has_char("¶".unicode_at(0)))).is_true()


func test_a_retired_readout_never_comes_back_on() -> void:
	_stamp()
	SaveManager.save.rocket_launched = true
	var readout := _readout()
	readout.add_child((load("res://entities/components/retirement.tscn") as PackedScene).instantiate())
	await await_idle_frame()
	readout.show_value(1234)
	assert_bool(readout.visible).is_false()
