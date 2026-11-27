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


func test_human_resources_opens_with_file_the_incidents_and_cross_functional_with_agile() -> void:
	var save := _save(30.0)
	save.commendations = 10000
	var hr := ["commend_1", "hazard_1", "retention_1", "suggestion_box", "raise_cap_1"]
	save.survey_tree = {employee_month = 1}
	for id: String in hr + ["crossfunc"]:
		assert_bool(SurveyTree.is_shown(id, save)).override_failure_message(id).is_false()
	save.stamped.append(SurveyTree.INCIDENTS_CARD)
	for id: String in hr:
		assert_bool(SurveyTree.can_buy(id, save)).override_failure_message(id).is_true()
	assert_bool(SurveyTree.is_shown("crossfunc", save)).is_false()
	save.survey_tree = {employee_month = 1, hazard = 1}
	save.stamped.append(SurveyTree.AGILE_CARD)
	assert_bool(SurveyTree.can_buy("crossfunc", save)).is_true()


func test_raise_the_cap_paid_in_commendations_raises_the_autonomy_cap() -> void:
	var save := _save(30.0)
	save.stamped.append(SurveyTree.INCIDENTS_CARD)
	save.survey_tree = {employee_month = 1}
	save.commendations = 999
	assert_int(DroneSpec.cap(save)).is_equal(8)
	assert_bool(SurveyTree.buy("raise_cap_1", save)).is_false()  # Coins do not count.
	save.commendations = 2500
	assert_bool(SurveyTree.buy("raise_cap_1", save)).is_true()
	assert_int(save.commendations).is_equal(1500)
	assert_int(DroneSpec.cap(save)).is_equal(12)
	assert_bool(SurveyTree.buy("raise_cap_2", save)).is_true()
	assert_int(save.commendations).is_equal(0)
	assert_int(DroneSpec.cap(save)).is_equal(16)


func test_a_step_popup_writes_its_tape_place_as_a_share_of_the_universe() -> void:
	assert_float(Survey.tape_places(SurveyTree.place_pct(10.0))).is_equal_approx(10.0, 0.0001)
	assert_str(SurveyTree.tape_text(0.29)).is_equal("1.95e-28 %")


## Node `id`s in the sheet's Tree, laid out in a view `view` px big (the sheet stops 48 px short of
## the view's right edge, for the SURVEY tab), that do not fit inside the Tree's rect at its home zoom.
func _clipped(view: Vector2) -> Array[String]:
	var host: Control = auto_free(Control.new())
	add_child(host)
	host.size = view
	var sheet: SurveyTree = SHEET.instantiate()
	host.add_child(sheet)
	sheet.size = view - Vector2(48.0, 0.0)
	var tree: UpgradeTree = sheet.get_node("Tree")
	var wheel := tree._wheel()
	var inside := Rect2(Vector2.ZERO, tree.size).grow(-float(wheel[2]))
	var out: Array[String] = []
	for node: Dictionary in SurveyTree.NODES:
		if not inside.has_point(wheel[0] + node.at * wheel[1]):
			out.append(node.id)
	if tree.zoom_home < 0.5:
		out.append("zoom %.2f" % tree.zoom_home)  # Fits only by shrinking past reading size.
	return out


func test_every_survey_node_fits_inside_the_sheets_tree_at_its_home_zoom_and_stays_readable() -> void:
	SaveManager.save = _save(30.0)
	var sheet: Node = auto_free(SHEET.instantiate())
	assert_float((sheet.get_node("Tree") as Control).anchor_right).is_equal_approx(0.667, 0.001)  # The right third stays free.
	for view in [Vector2(1152, 648), Vector2(1920, 1080), Vector2(2520, 1080)]:
		assert_array(_clipped(view)).override_failure_message("clipped at %s" % view).is_empty()


func test_the_survey_sheet_is_a_dark_star_chart_drawn_in_pale_ink() -> void:
	var sheet: Node = auto_free(SHEET.instantiate())
	var paper := sheet.get_node("Paper") as ColorRect
	assert_str(((paper.material as ShaderMaterial).shader as Shader).resource_path).ends_with("survey_chart.gdshader")
	var tree := sheet.get_node("Tree") as UpgradeTree
	assert_float(tree.ground.get_luminance()).is_less(0.15)
	assert_float(tree.ink.get_luminance()).is_greater(tree.ground.get_luminance() + 0.4)
	assert_float(tree.ink.s).is_less(0.2)  # Cold and pale: the cabbage green stays the only colour.
