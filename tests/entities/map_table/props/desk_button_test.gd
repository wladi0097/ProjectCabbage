extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")
const DeskButton := preload("res://entities/map_table/props/desk_button.gd")


func test_a_pressed_button_goes_in_six_millimetres_fast_and_springs_back_slower() -> void:
	assert_float(DeskButton.depth(0.0)).is_equal(0.0)
	assert_float(DeskButton.depth(DeskButton.DOWN)).is_equal_approx(0.006, 0.00001)
	assert_float(DeskButton.depth(1.0)).is_equal_approx(0.0, 0.00001)
	assert_float(DeskButton.DOWN).is_less(0.5)
	for k: float in [0.1, 0.4, 0.7, 0.9]:
		assert_float(DeskButton.depth(k)).is_between(0.0, DeskButton.TRAVEL)


func test_to_desk_to_farm_and_to_space_stay_on_the_buttons_plate_in_every_language() -> void:
	var locale := TranslationServer.get_locale()
	var button: Node3D = auto_free(load("res://entities/map_table/props/desk_button.tscn").instantiate())
	var stencil := button.get_node("Stencil") as FitLabel3D
	for lang: String in GameLocales.all():
		TranslationServer.set_locale(lang)
		for key: String in ["TO DESK", "TO FARM", "TO SPACE"]:
			var metres := stencil.font.get_string_size(tr(key), HORIZONTAL_ALIGNMENT_LEFT, -1, stencil.size_for(tr(key))).x * stencil.pixel_size
			# The black plate beside the cap is about 16 cm inside: the longest leaves a margin either side.
			assert_float(metres).override_failure_message("%s: %.3f m" % [tr(key), metres]).is_less(0.145)
	TranslationServer.set_locale(locale)
