extends GdUnitTestSuite

const SCENE := preload("res://entities/patience_clock/patience_clock.tscn")
const ROUND_TRIP_PATH := "user://patience_clock_test_round_trip.tres"
const WAITS := ["patience_wait_1", "patience_wait_2", "patience_wait_3", "patience_wait_4"]
const BONUSES := ["patience_bonus_1", "patience_bonus_2", "patience_bonus_3", "patience_bonus_4"]

var _save: SaveGame


## Stands in for the SaleWindow and the QaBay: both keep a `boosts` dictionary.
class Booster extends Node:
	var boosts := {}


func before_test() -> void:
	_save = SaveManager.save
	SaveManager.save = SaveGame.new()


func after_test() -> void:
	SaveManager.save = _save


func _stamped(hands_off: float) -> SaveGame:
	var save := SaveGame.new()
	save.stamped.append(PatienceClock.CARD)
	save.hands_off = hands_off
	return save


func test_two_minutes_without_touching_a_cabbage_pays_fifteen_percent_more_for_sales_and_research() -> void:
	assert_float(PatienceClock.factor(_stamped(119.0))).is_equal(1.0)
	assert_float(PatienceClock.factor(_stamped(120.0))).is_equal_approx(1.15, 0.0001)
	assert_float(PatienceClock.factor(_stamped(600.0))).is_equal_approx(1.15, 0.0001)


func test_without_the_card_waiting_pays_nothing_extra() -> void:
	var save := SaveGame.new()
	save.hands_off = 600.0
	assert_float(PatienceClock.factor(save)).is_equal(1.0)


func test_the_clock_reads_the_time_left_then_the_bonus() -> void:
	assert_str(PatienceClock.readout(_stamped(0.0))).is_equal("2:00")
	assert_str(PatienceClock.readout(_stamped(40.5))).is_equal("1:20")
	assert_str(PatienceClock.readout(_stamped(120.0))).is_equal("+15%")
	assert_float(PatienceClock.progress(_stamped(60.0))).is_equal_approx(0.5, 0.0001)


func test_the_desk_clock_boosts_every_sale_and_findings_token_only_while_the_bonus_is_on() -> void:
	var window: Booster = auto_free(Booster.new())
	var lab: Booster = auto_free(Booster.new())
	window.add_to_group(&"sale_window")
	lab.add_to_group(&"qa_bay")
	add_child(window)
	add_child(lab)
	SaveManager.save = _stamped(119.95)
	var clock: PatienceClock = auto_free(SCENE.instantiate())
	add_child(clock)
	clock._process(0.0)
	assert_dict(window.boosts).is_empty()
	clock._process(0.1)
	assert_float(SaveManager.save.hands_off).is_greater_equal(120.0)
	assert_float(window.boosts[PatienceClock.BOOST_KEY]).is_equal_approx(1.15, 0.0001)
	assert_float(lab.boosts[PatienceClock.BOOST_KEY]).is_equal_approx(1.15, 0.0001)
	SaveManager.save.hands_off = 0.0  # A cabbage was grabbed.
	clock._process(0.1)
	assert_dict(window.boosts).is_empty()
	assert_dict(lab.boosts).is_empty()


func test_the_desk_clock_counts_nothing_and_stays_away_until_its_card_is_stamped() -> void:
	var clock: PatienceClock = auto_free(SCENE.instantiate())
	add_child(clock)
	clock._process(5.0)
	assert_bool(clock.visible).is_false()
	assert_float(SaveManager.save.hands_off).is_equal(0.0)
	SaveManager.save.stamped.append(PatienceClock.CARD)
	clock._process(0.1)
	assert_bool(clock.visible).is_true()


func test_the_patience_ladders_reach_thirty_seconds_and_one_hundred_fifty_percent() -> void:
	var save := _stamped(0.0)
	for id: String in WAITS + BONUSES:
		UpgradeTree.apply_effect(Projector.node_data(id), save)
	assert_float(save.patience_wait).is_equal_approx(30.0, 0.0001)
	assert_float(save.patience_bonus).is_equal_approx(1.5, 0.0001)


## Each step is felt: the wait shrinks by a quarter or more, the hands-off pay rises by 15% or more.
func test_every_patience_step_is_felt() -> void:
	var save := _stamped(0.0)
	for id: String in WAITS:
		var was := save.patience_wait
		UpgradeTree.apply_effect(Projector.node_data(id), save)
		assert_float(save.patience_wait).override_failure_message(id).is_less_equal(was * 0.75 + 0.001)
	for id: String in BONUSES:
		var was := 1.0 + save.patience_bonus
		UpgradeTree.apply_effect(Projector.node_data(id), save)
		assert_float(1.0 + save.patience_bonus).override_failure_message(id).is_greater_equal(was * 1.15)


## PATIENCE is a category of its own (THEMES), opened by the card, and glows green like the nuclear rows.
func test_patience_is_its_own_green_category_opened_by_the_card() -> void:
	var heading := UpgradeTree.theme_of(Projector.THEMES, "patience_wait_1")
	assert_int(heading).is_greater_equal(0)
	assert_str(Projector.THEMES[heading][0]).is_equal("PATIENCE")
	assert_int(UpgradeTree.theme_of(Projector.THEMES, "patience_bonus_1")).is_equal(heading)
	for id: String in WAITS + BONUSES:
		assert_bool(UpgradeTree.is_nuclear(Projector, id)).override_failure_message(id).is_true()
		assert_array(UpgradeTree.theme_members(Projector, heading)).contains([id])
	assert_array(Projector.node_data("patience_wait_1").needs).is_equal([PatienceClock.CARD])
	assert_array(UpgradeDesk.card_data(PatienceClock.CARD).needs).is_equal(["nuclear_research"])


func test_the_hands_off_time_and_the_patience_steps_survive_a_save_and_a_reload() -> void:
	var save := _stamped(77.5)
	save.patience_wait = 45.0
	save.patience_bonus = 1.0
	assert_int(ResourceSaver.save(save, ROUND_TRIP_PATH)).is_equal(OK)
	var loaded := SafeResourceLoader.load(ROUND_TRIP_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	assert_float(loaded.hands_off).is_equal_approx(77.5, 0.0001)
	assert_float(loaded.patience_wait).is_equal_approx(45.0, 0.0001)
	assert_float(loaded.patience_bonus).is_equal_approx(1.0, 0.0001)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ROUND_TRIP_PATH))


func test_the_bonus_readout_fits_the_dial_up_to_one_hundred_fifty_percent() -> void:
	var clock: PatienceClock = auto_free(SCENE.instantiate())
	add_child(clock)
	var save := _stamped(600.0)
	SaveManager.save = save
	for bonus in [0.15, 1.0, 1.5]:
		save.patience_bonus = bonus
		clock._process(0.1)
		var width := clock._readout.get_aabb().size.x * clock._readout.scale.x
		assert_float(width).override_failure_message("+%d%%" % roundi(bonus * 100.0)).is_less(0.06)


func test_the_bonus_dial_animates_only_while_the_bonus_is_on() -> void:
	var clock: PatienceClock = auto_free(SCENE.instantiate())
	add_child(clock)
	var dial := clock._dial.material_override as ShaderMaterial
	SaveManager.save = _stamped(0.0)
	clock._process(0.1)
	assert_float(dial.get_shader_parameter(&"active")).is_equal(0.0)
	SaveManager.save.hands_off = 600.0
	for i in 20:
		clock._process(0.1)
	assert_float(dial.get_shader_parameter(&"active")).is_equal(1.0)
