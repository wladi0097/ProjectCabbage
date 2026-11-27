extends GdUnitTestSuite

const SHEET := preload("res://entities/telescope/survey_sheet.tscn")
## The tape's place at minute 68 of chapter 4 (research/chapter4-survey.md section 10): before it,
## nothing on the survey is priced in cabbages.
const PLACE_AT_68 := 29.2

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save


func after_test() -> void:
	SaveManager.save = _real_save


## A save with both slice 1 cards stamped, rich, the tape at `place`.
func _save(place: float) -> SaveGame:
	var save := SaveGame.new()
	save.stamped = PackedStringArray([SurveyTree.REPLICATION_CARD, SurveyTree.ORDERS_CARD])
	save.coins = 1000000000
	save.findings = 1000000
	save.universe_owned = SurveyTree.place_pct(place)
	return save


func test_each_survey_branch_opens_only_with_its_paper_card() -> void:
	var save := _save(30.0)
	save.stamped = PackedStringArray()
	for node: Dictionary in SurveyTree.NODES:
		assert_bool(SurveyTree.is_shown(node.id, save)).override_failure_message(node.id).is_false()
		assert_bool(SurveyTree.can_buy(node.id, save)).override_failure_message(node.id).is_false()
	save.stamped = PackedStringArray([SurveyTree.REPLICATION_CARD])
	for id: String in ["employee_month", "fleet_1", "onboard_1"]:
		assert_bool(SurveyTree.can_buy(id, save)).override_failure_message(id).is_true()
	for id: String in ["transit_1", "dispatch_1", "delegate_1"]:
		assert_bool(SurveyTree.is_shown(id, save)).override_failure_message(id).is_false()
	save.stamped.append(SurveyTree.ORDERS_CARD)
	for id: String in ["transit_1", "dispatch_1", "delegate_1"]:
		assert_bool(SurveyTree.can_buy(id, save)).override_failure_message(id).is_true()


func test_a_survey_step_waits_for_its_tape_place() -> void:
	var save := _save(0.0)
	save.survey_tree = {fleet = 1}
	var place: float = SurveyTree.node_data("fleet_2").place
	save.universe_owned = SurveyTree.place_pct(place - 0.01)
	assert_bool(SurveyTree.can_buy("fleet_2", save)).is_false()
	assert_str(SurveyTree.locked_by("fleet_2", save)).is_not_empty()
	assert_str(SurveyTree.requirement("fleet_2", save)[0]).is_equal(SurveyTree.TAPE_WAIT)
	save.universe_owned = SurveyTree.place_pct(place)
	assert_bool(SurveyTree.buy("fleet_2", save)).is_true()
	assert_int(SurveyTree.level(save, "fleet")).is_equal(2)
	assert_float(SurveyTree.mult(save, "fleet")).is_equal_approx(1.5625, 0.0001)


func test_survey_cards_and_steps_gate_on_the_universe_share_not_on_minutes() -> void:
	var save := _save(0.0)
	save.play_seconds = 10 * 3600  # Hours in, nothing surveyed: still nothing.
	assert_bool(SurveyTree.can_buy("fleet_1", save)).is_false()
	var fresh := _save(30.0)  # No time played, the whole universe ours: every first step is open.
	for id: String in ["employee_month", "fleet_1", "onboard_1", "transit_1", "dispatch_1", "delegate_1"]:
		assert_bool(SurveyTree.can_buy(id, fresh)).override_failure_message(id).is_true()
	for node: Dictionary in SurveyTree.NODES:  # Every gate is a tape place, none a minute.
		assert_bool(node.has("place")).override_failure_message(node.id).is_true()
		assert_bool(node.has("minute") or node.has("at_minute")).override_failure_message(node.id).is_false()


func test_no_survey_step_before_minute_sixty_eight_is_priced_in_cabbages() -> void:
	for node: Dictionary in SurveyTree.NODES:
		if node.place < PLACE_AT_68:
			assert_str(UpgradeTree.currency_of(node)).override_failure_message(node.id).is_not_equal("stock")


func test_buying_a_step_pays_its_price_and_raises_its_chain() -> void:
	var save := _save(30.0)
	assert_bool(SurveyTree.buy("dispatch_1", save)).is_true()
	assert_int(save.coins).is_equal(1000000000 - 750000)
	assert_dict(save.survey_tree).is_equal({dispatch = 1})
	assert_bool(SurveyTree.is_bought("dispatch_1", save)).is_true()
	assert_bool(SurveyTree.is_bought("dispatch_2", save)).is_false()
	assert_bool(SurveyTree.buy("dispatch_1", save)).is_false()  # Once.


func test_the_survey_sheet_holds_the_tree_on_its_rules() -> void:
	SaveManager.save = _save(30.0)
	var sheet: SurveyTree = auto_free(SHEET.instantiate())
	add_child(sheet)
	var tree: UpgradeTree = sheet.get_node("Tree")
	assert_object(tree.rules).is_equal(SurveyTree)
	tree._process(0.0)
	assert_bool(tree._shown.has("fleet_1")).is_true()


func test_the_tape_counts_places_from_earth_alone_at_the_launch() -> void:
	assert_float(SurveyTree.tape_places(1e-28)).is_equal_approx(0.0, 0.0001)
	assert_float(SurveyTree.tape_places(1e-18)).is_equal_approx(10.0, 0.0001)
	assert_float(SurveyTree.tape_places(100.0)).is_equal_approx(30.0, 0.0001)
	assert_float(SurveyTree.tape_places(0.0)).is_equal(0.0)
	assert_str(SurveyTree.tape_text(0.29)).is_equal("1.95e-28 %")
