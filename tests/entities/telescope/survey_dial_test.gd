extends GdUnitTestSuite

const SCENE := preload("res://entities/telescope/survey_dial.tscn")


func _dial(owned: Array[int]) -> SurveyDial:
	var dial: SurveyDial = auto_free(SCENE.instantiate())
	add_child(dial)
	var save := SaveGame.new()
	save.rocket_launched = true
	var survey := Survey.new()
	survey.load_from(save)
	survey.step(0.0)
	for i in owned:
		survey.owner[i] = Survey.OURS
	dial.survey = survey
	dial._process(0.0)
	return dial


func test_the_system_seal_shows_only_with_three_quarters_and_the_sun() -> void:
	var seal := "%Seal"
	assert_bool((_dial([1, 2, 3, 4, 5, 6, 7, 8, 9]).get_node(seal) as Label).visible).is_false()  # No Sun.
	assert_bool((_dial([1, 2, 3, Survey.SUN]).get_node(seal) as Label).visible).is_false()  # Too few.
	assert_bool((_dial([1, 2, 3, 4, 5, 6, 7, 8, Survey.SUN]).get_node(seal) as Label).visible).is_true()


func test_turning_the_dial_to_the_galaxy_is_refused_for_now() -> void:
	var dial := _dial([1, 2, 3, 4, 5, 6, 7, 8, Survey.SUN])
	dial.turn()
	var line := dial.get_node("%Line") as Label
	assert_bool(line.visible).is_true()
	assert_str(line.text).is_equal(SurveyDial.PENDING)
	assert_int(dial.survey.tier).is_equal(0)
	var early := _dial([])
	early.turn()
	assert_str((early.get_node("%Line") as Label).text).is_equal(SurveyDial.REFUSED)
