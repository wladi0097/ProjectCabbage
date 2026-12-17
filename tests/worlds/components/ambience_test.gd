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


func test_a_minute_of_silence_bought_on_the_survey_sheet_fades_the_music_out_and_back() -> void:
	var real := SaveManager.save
	var bus := AudioServer.get_bus_index(Ambience.MUSIC_BUS)
	var was := AudioServer.get_bus_volume_db(bus)
	Mix.reset()
	var save := SaveGame.new()
	save.stamped.append(SurveyTree.SILENCE_CARD)
	save.findings = SurveyTree.silence_price(save)
	save.play_seconds = 100
	SaveManager.save = save
	var ambience: AudioStreamPlayer = auto_free(Ambience.new())
	assert_bool(SurveyTree.observe_silence(save)).is_true()
	ambience._process(Ambience.FADE)
	assert_float(Mix.depth(Ambience.MUSIC_BUS).x).is_less_equal(linear_to_db(Ambience.QUIET))
	assert_float(AudioServer.get_bus_volume_db(bus)).is_equal(was)  # A Mix hold, never the bus's volume.
	save.play_seconds += SurveyTree.SILENCE_SECONDS  # The minute is over: the music returns.
	ambience._process(Ambience.FADE)
	assert_vector(Mix.depth(Ambience.MUSIC_BUS)).is_equal(Vector2.ZERO)
	SaveManager.save = real
