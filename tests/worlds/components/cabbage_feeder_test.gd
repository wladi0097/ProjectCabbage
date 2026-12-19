extends GdUnitTestSuite

const Feeder := preload("res://worlds/components/cabbage_feeder.gd")

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save


func after_test() -> void:
	SaveManager.save = _real_save


func test_the_chute_sends_a_unit_while_the_mat_has_room_and_stock_is_left() -> void:
	assert_bool(Feeder.should_dispense(0, 0, 1, 10)).is_true()
	assert_bool(Feeder.should_dispense(1, 1, 3, 2)).is_true()


func test_a_full_mat_stops_the_chute() -> void:
	assert_bool(Feeder.should_dispense(1, 1, 1, 10)).is_false()
	assert_bool(Feeder.should_dispense(1, 3, 1, 10)).is_false()


func test_the_chute_never_sends_more_units_than_there_is_stock() -> void:
	assert_bool(Feeder.should_dispense(0, 0, 1, 0)).is_false()
	assert_bool(Feeder.should_dispense(1, 1, 3, 1)).is_false()
	assert_bool(Feeder.should_dispense(0, 2, 1, 2)).is_false()


func test_rotten_units_on_the_mat_take_no_place_from_fresh_ones() -> void:
	assert_bool(Feeder.should_dispense(0, 2, 1, 10)).is_true()


func test_the_wait_after_a_sale_spreads_over_half_to_one_and_a_half_times_the_delay() -> void:
	assert_float(Feeder.restock_wait(2.0, 0.0)).is_equal(1.0)
	assert_float(Feeder.restock_wait(2.0, 0.5)).is_equal(2.0)
	assert_float(Feeder.restock_wait(2.0, 1.0)).is_equal(3.0)


func test_at_best_a_one_slot_mat_gets_a_cabbage_per_restock_roll_flight_and_flick() -> void:
	# 0.67 restock + 0.4 roll + 0.8 flight + 1 s flick; a big mat is held to the chute's interval or the restock wait.
	assert_float(Feeder.best_gap(1.0, 0.67, 1, 1.0)).is_equal_approx(2.77, 0.001)
	assert_float(Feeder.best_gap(1.0, 0.67, 10, 1.0)).is_equal_approx(1.0, 0.001)
	assert_float(Feeder.best_gap(0.224, 0.67, 10, 1.0)).is_equal_approx(0.67, 0.001)


func test_no_unit_comes_down_rotten_before_rotten_units_are_unlocked() -> void:
	assert_bool(Feeder.is_rotten(false, 0.0)).is_false()


func test_once_unlocked_one_unit_in_eight_comes_down_rotten() -> void:
	assert_bool(Feeder.is_rotten(true, 0.0)).is_true()
	assert_bool(Feeder.is_rotten(true, 1.0 / Feeder.ROTTEN_EVERY - 0.001)).is_true()
	assert_bool(Feeder.is_rotten(true, 1.0 / Feeder.ROTTEN_EVERY)).is_false()
	assert_bool(Feeder.is_rotten(true, 0.5)).is_false()


func test_with_two_rotten_units_on_the_mat_the_chute_sends_fresh_ones_only() -> void:
	assert_bool(Feeder.is_rotten(true, 0.0, Feeder.MAX_ROTTEN - 1)).is_true()
	assert_bool(Feeder.is_rotten(true, 0.0, Feeder.MAX_ROTTEN)).is_false()


func test_after_bad_cabbages_are_discontinued_no_rotten_cabbage_is_ever_made() -> void:
	var save := SaveGame.new()
	save.rotten_unlocked = true
	assert_bool(Feeder.rotten_comes(save)).is_true()
	save.stamped.append(UpgradeDesk.NO_ROT_CARD)
	assert_bool(Feeder.rotten_comes(save)).is_false()
	for roll in [0.0, 0.05, 0.12]:
		assert_bool(Feeder.is_rotten(Feeder.rotten_comes(save), roll)).is_false()
	assert_bool(save.rotten_unlocked).is_true()  # The bin stays on the desk for the ones already out.


func test_research_units_only_come_once_the_card_is_stamped() -> void:
	assert_bool(Feeder.is_research(false, 0.0, 0.1)).is_false()


func test_a_stamped_research_card_makes_research_chance_of_the_units_research_units() -> void:
	assert_bool(Feeder.is_research(true, 0.05, 0.1)).is_true()
	assert_bool(Feeder.is_research(true, 0.1, 0.1)).is_false()
	assert_bool(Feeder.is_research(true, 0.5, 0.1)).is_false()


## The chute without its scene: records whether each unit rolled was owed as a research unit.
class TestFeeder extends Feeder:
	var rolled: Array[bool] = []

	func _roll() -> void:
		rolled.append(_research_due)
		_research_due = false


func _feeder_on_a_full_mat(save: SaveGame) -> TestFeeder:
	save.stock = 20
	save.desk_capacity = 1
	var feeder: TestFeeder = auto_free(TestFeeder.new())
	var on_mat: Cabbage = auto_free(Cabbage.new())
	feeder._on_desk = [on_mat] as Array[Cabbage]
	feeder._cooldown = 5.0
	return feeder


func test_stamping_the_research_card_rolls_a_research_unit_at_once_even_onto_a_full_mat() -> void:
	var save := SaveGame.new()
	SaveManager.save = save
	var feeder := _feeder_on_a_full_mat(save)
	feeder._physics_process(0.016)
	assert_array(feeder.rolled).is_empty()

	save.stamped.append("research_cabbage")
	feeder._physics_process(0.016)
	feeder._physics_process(0.016)

	assert_array(feeder.rolled).contains_exactly([true])


func test_a_bigger_research_share_rolls_another_research_unit_at_once() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["research_cabbage"])
	SaveManager.save = save
	var feeder := _feeder_on_a_full_mat(save)
	feeder._physics_process(0.016)
	assert_array(feeder.rolled).is_empty()

	save.research_chance += 0.05
	feeder._physics_process(0.016)

	assert_array(feeder.rolled).contains_exactly([true])


func test_a_flung_cabbage_lands_on_its_target_after_the_flight_time() -> void:
	var from := Vector3(1.5, 0.9, 0.8)
	var to := Vector3(0.6, 0.85, 0.5)
	var t := Feeder.FLIGHT_TIME
	var velocity := Feeder.ballistic_velocity(from, to, t)
	var gravity := Vector3.DOWN * float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	assert_vector(from + velocity * t + 0.5 * gravity * t * t).is_equal_approx(to, Vector3.ONE * 0.0001)


## The chute's lip (its global position) in the main world.
func _lip() -> Vector3:
	var state := (load("res://worlds/MainStoryWorld.tscn") as PackedScene).get_state()
	for i in state.get_node_count():
		if state.get_node_name(i) == &"CabbageFeeder":
			for p in state.get_node_property_count(i):
				if state.get_node_property_name(i, p) == &"transform":
					return (state.get_node_property_value(i, p) as Transform3D).origin
	return Vector3.ZERO


func test_a_toss_off_the_chute_lands_on_the_mat_and_peaks_low_enough_to_catch_at_the_hand() -> void:
	var lip := _lip()
	var feeder: BareFeeder = auto_free(BareFeeder.new())
	var area := feeder.landing_area
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var t := Feeder.FLIGHT_TIME
	for corner: Vector3 in [area.position, area.position + Vector3(area.size.x, 0, 0),
			area.position + Vector3(0, 0, area.size.z), area.end]:
		var v := Feeder.ballistic_velocity(lip, corner, t)
		assert_vector(lip + v * t + 0.5 * Vector3.DOWN * g * t * t).is_equal_approx(corner, Vector3.ONE * 0.0001)
		var apex := lip.y + v.y * v.y / (2.0 * g)
		assert_float(apex - 0.76).is_less(0.8)  # Over the desk top (DeskMat at y 0.76).
		assert_float(apex - preload("res://globalScripts/hand.gd").HOVER_HEIGHT).is_less(0.5)


## The chute's script with nothing of its scene running, to fling units by hand.
class BareFeeder extends Feeder:
	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func _physics_process(_delta: float) -> void:
		pass


func _fling_one(catchable: bool) -> Cabbage:
	var feeder: BareFeeder = auto_free(BareFeeder.new())
	add_child(feeder)
	var cabbage: Cabbage = auto_free(preload("res://entities/cabbage/cabbage.tscn").instantiate())
	add_child(cabbage)
	cabbage.freeze = true
	feeder._fling(cabbage, cabbage.get_node("Interactable") as Interactable, catchable)
	return cabbage


func test_a_unit_off_the_chute_is_catchable_in_mid_air() -> void:
	assert_bool(_fling_one(true).in_flight).is_true()


func test_a_cabbage_freed_while_rolling_down_the_ramp_is_simply_not_launched() -> void:
	var feeder: BareFeeder = auto_free(BareFeeder.new())
	add_child(feeder)
	var cabbage := preload("res://entities/cabbage/cabbage.tscn").instantiate() as Cabbage
	# The grip kept alive to watch: _roll disables it until the launch makes the cabbage grabbable.
	var grip: Interactable = auto_free(cabbage.get_node("Interactable"))
	grip.enabled = false
	cabbage.remove_child(grip)
	cabbage.free()

	feeder._fling(cabbage, grip, true)  # A script error here fails the test (gdUnit reports them).

	assert_bool(grip.enabled).override_failure_message("nothing is launched").is_false()


## Every engine error while it is added (OS.add_logger): gdUnit doesn't report those.
class ErrorLog extends Logger:
	var errors: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		errors.append(code + " " + rationale)


func test_a_cabbage_freed_in_mid_air_leaves_nothing_behind_that_runs_on_it() -> void:
	var cabbage := _fling_one(true)
	var errors := ErrorLog.new()
	OS.add_logger(errors)
	cabbage.free()

	await get_tree().create_timer(Feeder.ENTER_TIME + 0.1).timeout
	OS.remove_logger(errors)

	assert_array(errors.errors.filter(func(e: String) -> bool: return e.contains("Lambda"))).is_empty()


func test_a_research_unit_owed_by_a_purchase_lands_without_being_a_catch_or_a_miss() -> void:
	assert_bool(_fling_one(false).in_flight).is_false()


func test_a_blocked_chute_drops_no_units() -> void:
	assert_bool(Feeder.should_dispense(0, 0, 1, 10, true)).is_false()


func test_a_blocked_chute_rolls_nothing_while_stock_piles_up() -> void:
	var save := SaveGame.new()
	save.stock = 20
	save.chute_blocked = true
	SaveManager.save = save
	var feeder: TestFeeder = auto_free(TestFeeder.new())
	for i in 3:
		feeder._physics_process(1.0)
	assert_array(feeder.rolled).is_empty()


func test_lifting_the_lever_lets_units_come_down_again() -> void:
	var save := SaveGame.new()
	save.stock = 20
	save.chute_blocked = true
	SaveManager.save = save
	var feeder: TestFeeder = auto_free(TestFeeder.new())
	feeder._physics_process(1.0)
	save.chute_blocked = false
	feeder._physics_process(1.0)
	assert_array(feeder.rolled).has_size(1)


func test_golden_units_come_down_at_their_share_of_the_stock_left_off_the_mat() -> void:
	# 2 golden of 10 in stock, 2 units on the mat (none golden): 2 of the 8 left are golden.
	assert_bool(Feeder.is_golden(2, 0, 10, 2, 0.24)).is_true()
	assert_bool(Feeder.is_golden(2, 0, 10, 2, 0.26)).is_false()
	assert_bool(Feeder.is_golden(0, 0, 10, 0, 0.0)).is_false()


func test_the_chute_releases_golden_cabbages_in_proportion_to_their_share_of_the_store() -> void:
	# 40 of 100 golden, a golden one holding 4 and a plain one 8: 10 golden releases to 7.5 plain, so
	# the cabbages taken off the store are golden 40 % of the time, as the store is.
	var share := Feeder.golden_share(40, 100, 4, 8)
	assert_float(share).is_equal_approx(10.0 / 17.5, 0.0001)
	assert_float(share * 4 / (share * 4 + (1.0 - share) * 8)).is_equal_approx(0.4, 0.0001)
	assert_bool(Feeder.is_golden(40, 0, 100, 0, 0.56, 4, 8)).is_true()
	assert_bool(Feeder.is_golden(40, 0, 100, 0, 0.58, 4, 8)).is_false()


func test_golden_units_already_on_the_mat_are_not_sent_again() -> void:
	assert_bool(Feeder.is_golden(1, 1, 10, 1, 0.0)).is_false()
	assert_bool(Feeder.is_golden(3, 0, 3, 3, 0.0)).is_false()


func test_the_playtest_clocks_count_time_with_no_stock_a_full_mat_and_a_shut_chute() -> void:
	var save := SaveGame.new()
	save.stock = 0
	Feeder.clock(save, 2.0, false)
	save.stock = 5
	save.chute_blocked = true
	Feeder.clock(save, 3.0, true)
	assert_float(save.empty_seconds).is_equal_approx(2.0, 0.0001)
	assert_float(save.mat_full_seconds).is_equal_approx(3.0, 0.0001)
	assert_float(save.chute_shut_seconds).is_equal_approx(3.0, 0.0001)



func _condensing(nodes: Array = []) -> SaveGame:
	var save := SaveGame.new()
	UpgradeDesk.apply("condense", save)
	save.tree_bought = PackedStringArray(nodes)
	return save


func test_before_the_condense_card_every_cabbage_comes_down_single() -> void:
	assert_int(Feeder.condensed(SaveGame.new(), false, false, false, 10)).is_equal(1)


func test_a_condensed_plain_cabbage_holds_two_cabbages_from_stock() -> void:
	var save := _condensing()
	assert_int(save.condense).is_equal(2)
	assert_int(Feeder.condensed(save, false, false, false, 10)).is_equal(2)


func test_research_and_golden_cabbages_stay_single_until_their_own_chains_start() -> void:
	var save := _condensing()
	assert_int(Feeder.condensed(save, false, false, true, 10)).is_equal(1)  # research
	assert_int(Feeder.condensed(save, false, true, false, 10)).is_equal(1)  # golden
	Projector.apply("condense_research", save)
	assert_int(Feeder.condensed(save, false, false, true, 10)).is_equal(2)
	assert_int(Feeder.condensed(save, false, true, false, 10)).is_equal(1)
	Projector.apply("condense_gold", save)
	assert_int(Feeder.condensed(save, false, true, false, 10)).is_equal(2)


func test_each_cabbage_kind_holds_its_own_condense_number() -> void:
	var save := _condensing()
	save.condense = 12
	save.research_condense = 4
	save.golden_condense = 3
	assert_int(Feeder.condensed(save, false, false, false, 100)).is_equal(12)
	assert_int(Feeder.condensed(save, false, false, true, 100)).is_equal(4)
	assert_int(Feeder.condensed(save, false, true, false, 100)).is_equal(3)


func test_rotten_cabbages_are_never_condensed() -> void:
	var save := _condensing()
	save.condense = 4
	save.research_condense = 4
	save.golden_condense = 4
	assert_int(Feeder.condensed(save, true, false, false, 10)).is_equal(1)


func test_the_chute_drops_a_single_cabbage_when_only_one_is_left() -> void:
	var save := _condensing()
	assert_int(Feeder.condensed(save, false, false, false, 1)).is_equal(1)
	save.condense = 4
	assert_int(Feeder.condensed(save, false, false, false, 3)).is_equal(3)  # What is left, never more.


func test_a_condensed_cabbage_on_the_mat_counts_as_the_stock_it_holds_so_the_chute_never_drops_more_than_there_is() -> void:
	# 2 in stock, both in the one condensed cabbage on a mat with room: nothing more comes down.
	assert_bool(Feeder.should_dispense(1, 2, 3, 2)).is_false()
	assert_bool(Feeder.should_dispense(1, 2, 3, 3)).is_true()


func test_the_mat_never_holds_more_than_eight_cabbages() -> void:
	var save := SaveGame.new()
	for case: Array in [[1, 1], [7, 7], [8, 8], [10, 8], [20, 8]]:
		save.desk_capacity = case[0]
		assert_int(Feeder.mat_room(save)).is_equal(case[1])
	# A full mat of eight: nothing more comes down, whatever the save says it holds.
	assert_bool(Feeder.should_dispense(8, 8, Feeder.mat_room(save), 100)).is_false()


func test_the_plain_condense_chain_starts_off_the_department_and_raises_what_a_cabbage_holds_to_three_then_four() -> void:
	var save := _condensing()
	save.stamped = PackedStringArray(["projector", "family_farm", "big_ideas", "condense", "ops_review_1"])  # III: OPERATIONS REVIEW I.
	save.coins = 100000000
	save.tree_bought.append("coin_limit_2")  # III waits for WALL SAFE: dearer than the cash card's purse.
	for step: Array in [["condense_2", 3], ["condense_3", 4]]:
		assert_bool(Projector.buy(step[0], save)).override_failure_message(step[0]).is_true()
		assert_int(save.condense).is_equal(step[1])


func test_the_stock_counter_shows_up_to_999999_cabbages_with_leading_zeros() -> void:
	assert_int(Feeder.DRUMS).is_equal(6)
	assert_array(Array(TallyMachine.drum_positions(999999.0, Feeder.DRUMS))).is_equal([9.0, 9.0, 9.0, 9.0, 9.0, 9.0])
	assert_array(Array(TallyMachine.drum_positions(120034.0, Feeder.DRUMS))).is_equal([4.0, 3.0, 0.0, 0.0, 2.0, 1.0])
	assert_array(Array(TallyMachine.drum_positions(72.0, Feeder.DRUMS))).is_equal([2.0, 7.0, 0.0, 0.0, 0.0, 0.0])


func test_the_chute_model_has_a_number_drum_for_every_digit() -> void:
	var model: Node = auto_free(load("res://assets/meshes/Machines/supply_ramp.blend").instantiate())
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	for k in Feeder.DRUMS:
		assert_int(skeleton.find_bone("Drum%d" % k)).is_not_equal(-1)
	assert_int(skeleton.find_bone("Drum%d" % Feeder.DRUMS)).is_equal(-1)


func test_no_cabbage_comes_down_the_chute_once_the_gun_is_bought_even_after_a_reload() -> void:
	var save := SaveGame.new()
	assert_bool(Feeder.chute_shut(save)).is_false()
	save.stamped.append(Feeder.Events.GUN_CARD)
	assert_bool(Feeder.chute_shut(save)).is_true()
	# A reload mid-ending reads the same stamp: still shut.
	var reloaded := save.duplicate(true) as SaveGame
	assert_bool(Feeder.chute_shut(reloaded)).is_true()


func test_the_chute_drums_have_a_digital_readout_over_them_in_the_world_scene() -> void:
	var state := (load("res://worlds/MainStoryWorld.tscn") as PackedScene).get_state()
	var found := false
	for i in state.get_node_count():
		if str(state.get_node_path(i)) == "./CabbageFeeder/Model/Readout":
			found = state.get_node_instance(i) == load("res://entities/components/digital_readout.tscn")
	assert_bool(found).is_true()


## Cabbages rolled in `seconds` of steady stock and room, the chute at `rate` a minute (0: full speed).
func _rolled_in(seconds: float, rate: float) -> int:
	var save := SaveGame.new()
	save.stock = 1000
	save.desk_capacity = 8
	save.dispense_interval = 0.5
	save.chute_rate = rate
	SaveManager.save = save
	var feeder: TestFeeder = auto_free(TestFeeder.new())
	for i in roundi(seconds / 0.05):
		feeder._physics_process(0.05)
	return feeder.rolled.size()


func test_a_slower_release_rate_on_the_chute_panel_really_slows_the_chute() -> void:
	assert_int(_rolled_in(10.0, 0.0)).is_between(19, 21)  # One every 0.5 s.
	assert_int(_rolled_in(10.0, 30.0)).is_between(5, 6)  # One every 2 s.


func test_the_chute_never_runs_faster_than_its_conveyors_nor_slower_than_the_panels_minimum() -> void:
	var save := SaveGame.new()
	save.dispense_interval = 0.5
	Feeder.set_rate(save, 1000.0)
	assert_float(save.chute_rate).override_failure_message("at the top it is the top").is_equal(0.0)
	assert_float(Feeder.release_gap(save)).is_equal_approx(0.5, 0.0001)
	Feeder.set_rate(save, 1.0)
	assert_float(Feeder.rate_of(save)).is_equal(Feeder.MIN_RATE)
	assert_float(Feeder.release_gap(save)).is_equal_approx(60.0 / Feeder.MIN_RATE, 0.0001)


func test_a_conveyor_bought_sets_the_chute_back_to_its_new_top_speed() -> void:
	var save := SaveGame.new()
	save.chute_rate = 20.0
	Projector.apply("conveyor_1", save)
	assert_float(save.chute_rate).is_equal(0.0)
	assert_float(Feeder.rate_of(save)).is_equal_approx(80.0, 0.001)  # One every 0.75 s.


func test_the_research_and_rotten_expected_in_stock_follow_the_chutes_chances() -> void:
	var save := SaveGame.new()
	save.stock = 800
	assert_dict(Feeder.expected_kinds(save)).override_failure_message("neither in yet").is_equal({research = 0, rotten = 0})
	save.stamped.append("research_cabbage")
	save.research_chance = 0.1
	assert_dict(Feeder.expected_kinds(save)).is_equal({research = 80, rotten = 0})
	save.rotten_unlocked = true  # One release in 8 rotten, the rest research at 10 %.
	assert_dict(Feeder.expected_kinds(save)).is_equal({research = 70, rotten = 100})
	save.stamped.append(UpgradeDesk.NO_ROT_CARD)
	assert_int(Feeder.expected_kinds(save).rotten).override_failure_message("discontinued").is_equal(0)
	save.golden_stock = 400  # Half the releases golden: half as many research.
	assert_int(Feeder.expected_kinds(save).research).is_equal(40)
	save.golden_stock = 0
	save.condense = 2  # A plain one takes 2: the stock lasts fewer releases.
	assert_int(Feeder.expected_kinds(save).research).is_equal(roundi(800.0 / 1.9 * 0.1))
