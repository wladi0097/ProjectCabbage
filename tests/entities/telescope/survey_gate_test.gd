extends GdUnitTestSuite

const SystemBoard := preload("res://tests/entities/telescope/system_board.gd")
const GalaxyBoard := preload("res://tests/entities/telescope/galaxy_board.gd")

var _locale: String


func before_test() -> void:
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	TranslationServer.set_locale(_locale)


## A SYSTEM board with its first `ours` bodies ours (Earth first).
func _bodies(ours: int) -> SaveGame:
	var board := PackedByteArray()
	board.resize(SystemBoard.MASS.size())
	for i in ours:
		board[i] = Survey.OURS
	var save := SaveGame.new()
	save.survey_owner = board
	return save


func test_a_whole_system_board_is_one_solar_system_and_a_whole_galaxy_board_one_galaxy() -> void:
	assert_float(SurveyGate.EARTHS.systems).is_equal(SystemBoard.TOTAL)
	assert_float(SurveyGate.EARTHS.galaxies).is_equal(GalaxyBoard.TOTAL)
	var save := SaveGame.new()
	save.universe_owned = 100.0 * SystemBoard.TOTAL / Survey.UNIVERSE_TOTAL  # GALAXY's start: SYSTEM sealed.
	assert_str(SurveyGate.text({systems = 2}, save)).is_equal("SYSTEMS: 1/2")
	save.universe_owned = 100.0 * GalaxyBoard.TOTAL / Survey.UNIVERSE_TOTAL  # UNIVERSE's start.
	assert_str(SurveyGate.text({galaxies = 2}, save)).is_equal("GALAXIES: 1/2")


func test_planets_count_the_bodies_of_ours_on_the_system_board_and_every_planet_once_it_has_sealed() -> void:
	assert_bool(SurveyGate.met({planets = 3}, _bodies(2))).is_false()
	assert_bool(SurveyGate.met({planets = 3}, _bodies(3))).is_true()
	var sealed := _bodies(10)
	sealed.survey_sealed = true  # The Sun is ours with three bodies still grey: the system counts whole.
	assert_bool(SurveyGate.met({planets = 13}, sealed)).is_true()
	var galaxy := SaveGame.new()
	galaxy.survey_tier = 1  # The board is GALAXY's now: SYSTEM's counts stay met.
	assert_bool(SurveyGate.met({planets = 13}, galaxy)).is_true()
	assert_str(SurveyGate.text({planets = 13}, galaxy)).is_equal("PLANETS: 13/13")


func test_an_entry_without_a_count_is_always_met_and_prints_no_line() -> void:
	assert_bool(SurveyGate.met({}, SaveGame.new())).is_true()
	assert_dict(SurveyGate.line({price = 5}, SaveGame.new())).is_empty()


func test_big_counts_print_short_like_every_other_number() -> void:
	var save := SaveGame.new()
	save.universe_owned = 25.0
	assert_str(SurveyGate.text({galaxies = 500000000000}, save)).is_equal("GALAXIES: 500B/500B")
	assert_bool(SurveyGate.met({galaxies = 500000000000}, save)).is_true()
	assert_bool(SurveyGate.met({galaxies = 600000000000}, save)).is_false()
