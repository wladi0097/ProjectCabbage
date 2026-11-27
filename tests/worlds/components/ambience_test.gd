extends GdUnitTestSuite

const Ambience := preload("res://worlds/components/ambience.gd")


func test_ambience_plays_only_while_the_radio_is_off() -> void:
	var save := SaveGame.new()
	save.radio_on = true
	assert_bool(Ambience.plays(save)).is_true()  # on, but not bought yet: no music
	save.stamped.append("radio")
	assert_bool(Ambience.plays(save)).is_false()
	save.radio_on = false
	assert_bool(Ambience.plays(save)).is_true()


func test_a_minutes_silence_turns_the_music_off_for_sixty_seconds() -> void:
	var now := 1234.5  # The survey clock when the button is pressed.
	var until := now + Ambience.SILENCE
	assert_float(Ambience.SILENCE).is_equal(60.0)
	assert_bool(Ambience.silent(until, now)).is_true()
	assert_bool(Ambience.silent(until, now + 59.9)).is_true()
	assert_bool(Ambience.silent(until, now + 60.0)).is_false()  # The music returns.


func test_a_save_without_a_silence_never_silences_the_music() -> void:
	assert_bool(Ambience.silenced(SaveGame.new())).is_false()
