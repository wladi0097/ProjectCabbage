extends GdUnitTestSuite

const BUTTON := preload("res://ui/elements/button_with_sound.tscn")
const SETTINGS := preload("res://ui/sub/settings_ui.tscn")


## The hover is a dry typewriter key in three takes, set so it peaks near -18 dBFS (files peak at -6).
func _assert_typewriter_tick(player: AudioStreamPlayer) -> void:
	var takes := player.stream as AudioStreamRandomizer
	assert_int(takes.streams_count).is_equal(3)
	assert_str(takes.get_stream(0).resource_path).contains("ui_hover_tick")
	assert_float(player.volume_db).is_between(-14.0, -10.0)
	assert_float(player.pitch_scale).is_equal(1.0)


func test_hovering_a_menu_button_ticks_a_typewriter_key_loud_enough_to_hear() -> void:
	var button: Button = auto_free(BUTTON.instantiate())
	_assert_typewriter_tick(button.get_node("HoverAudio"))


func test_the_settings_rows_hover_with_the_same_typewriter_tick_as_the_menu() -> void:
	var settings: Control = auto_free(SETTINGS.instantiate())
	_assert_typewriter_tick(settings.get_node("HoverSound"))
