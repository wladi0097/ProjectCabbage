extends GdUnitTestSuite

const SHEET := preload("res://entities/telescope/survey_sheet.tscn")
## The tape's place at minute 68 of chapter 4 (research/chapter4-survey.md section 10): before it,
## nothing on the survey is priced in cabbages.
const PLACE_AT_68 := 29.2

var _real_save: SaveGame
var _locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	SaveManager.save = _real_save
	TranslationServer.set_locale(_locale)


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
	for id: String in ["employee_month", "fleet_1", "onboard_1", "transit_1"]:  # Faster drones help the hand.
		assert_bool(SurveyTree.can_buy(id, save)).override_failure_message(id).is_true()
	for id: String in ["dispatch_1", "delegate_1"]:
		assert_bool(SurveyTree.is_shown(id, save)).override_failure_message(id).is_false()
	save.stamped.append(SurveyTree.ORDERS_CARD)
	for id: String in ["dispatch_1", "delegate_1"]:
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
	assert_str(SurveyTree.tape_text(0.29)).is_equal("1 IN 512 OCTILLION")  # 1.95e-28 %, in words.
	TranslationServer.set_locale("de")
	assert_str(SurveyTree.tape_text(0.29)).is_equal("1 VON 512 QUADRILLIARDEN")


## A late save: every card that opens a survey branch stamped.
func test_the_sheet_corner_shows_the_balance_of_each_currency_its_nodes_on_show_cost() -> void:
	var save := _save(30.0)  # Cash and Findings nodes only.
	assert_str(SurveyTree.balance_text(save)).is_equal("ON HAND: $%s · ¶%s FINDINGS" % [Num.text(save.coins), Num.text(save.findings)])  # The ¶ is named.
	save = _late_save()
	save.commendations = 1500
	assert_str(SurveyTree.balance_text(save)).contains(Num.text(1500) + " COMMENDATIONS")
	assert_str(SurveyTree.balance_text(save)).contains("%s CABBAGES" % Num.text(save.stock))


func test_every_survey_node_not_yet_bought_carries_its_price_in_its_currency() -> void:
	var tree := _tree_in(Vector2(1920, 1080))
	assert_bool(tree.show_prices).is_true()
	assert_str(UpgradeTree.price_tag("coins", 500000)).is_equal("$" + Num.text(500000))
	assert_str(UpgradeTree.price_tag("findings", 1)).is_equal("¶1")
	assert_str(UpgradeTree.price_tag("stock", 400000)).is_equal(Num.text(400000) + " CABBAGES")


func test_a_rule_and_a_darker_column_part_the_tree_from_the_side_panel() -> void:
	SaveManager.save = _save(30.0)
	var tree := _tree_in(Vector2(1920, 1080))
	var sheet := tree.get_parent() as SurveyTree
	var rule := sheet.get_node("Rule") as ColorRect
	var side := sheet.get_node("SideBacking") as ColorRect
	var paper := sheet.get_node("Paper") as ColorRect
	assert_float(rule.anchor_left).is_equal(tree.anchor_right)
	assert_float(side.anchor_left).is_equal(tree.anchor_right)
	assert_float(rule.size.x).is_greater_equal(2.0)
	assert_float(side.color.get_luminance()).is_less(paper.color.get_luminance())
	assert_bool(tree.clip_contents).is_true()  # Nothing on the tree runs under the rule.


func _late_save() -> SaveGame:
	var save := _save(30.0)
	save.stamped = PackedStringArray([SurveyTree.REPLICATION_CARD, SurveyTree.ORDERS_CARD, SurveyTree.INCIDENTS_CARD,
			SurveyTree.AGILE_CARD, SurveyTree.ALLOTMENTS_CARD, SurveyTree.STALK_CARD, DroneSpec.CARD])
	return save


## The sheet's Tree laid out in a view `view` px big (the sheet stops 48 px short of the view's bottom
## edge, for the tab row), at its home view.
func _tree_in(view: Vector2) -> UpgradeTree:
	var host: Control = auto_free(Control.new())
	add_child(host)
	host.size = view
	var sheet: SurveyTree = SHEET.instantiate()
	host.add_child(sheet)
	sheet.size = view - Vector2(0.0, 34.0)
	return sheet.get_node("Tree")


## Node `id`s on show in the sheet's Tree, in a view `view` px big, that do not fit inside the Tree's
## rect at its home view.
func _clipped(view: Vector2) -> Array[String]:
	var tree := _tree_in(view)
	var wheel := tree._wheel()
	var inside := Rect2(Vector2.ZERO, tree.size).grow(-float(wheel[2]))
	var out: Array[String] = []
	for id: String in SurveyTree.shown_ids(SaveManager.save):
		if not inside.has_point(wheel[0] + SurveyTree.node_data(id).at * wheel[1]):
			out.append(id)
	if tree.zoom_home < 0.5:
		out.append("zoom %.2f" % tree.zoom_home)  # Fits only by shrinking past reading size.
	return out


func test_every_survey_node_on_show_fits_inside_the_sheets_tree_at_its_home_zoom_and_stays_readable() -> void:
	for save in [_save(30.0), _late_save()]:  # The whole sheet, then two thirds beside the spec panel.
		SaveManager.save = save
		for view in [Vector2(1152, 648), Vector2(1920, 1080), Vector2(2520, 1080)]:
			var clipped := _clipped(view)
			assert_array(clipped).override_failure_message("%s clipped at %s" % [clipped, view]).is_empty()


func test_the_survey_tree_keeps_the_left_two_thirds_beside_the_drone_panel_from_the_start() -> void:
	SaveManager.save = _save(30.0)  # No DRONE SPECIFICATION yet: the fact sheet stands there.
	var tree := _tree_in(Vector2(1920, 1080))
	var sheet := tree.get_parent() as SurveyTree
	sheet._process(0.0)
	assert_float(tree.size.x).is_equal_approx(sheet.size.x * SurveyTree.SIDE_SHARE, 1.0)
	assert_bool((sheet.get_node("Side/Spec") as Control).visible).is_true()


func test_the_open_sheet_reaches_the_screen_edge_behind_the_survey_tab() -> void:
	var view: Node = auto_free(load("res://entities/telescope/telescope_view.tscn").instantiate())
	var sheet := view.get_node("View/SurveySheet") as Control
	var paper := sheet.get_node("Paper") as Control
	assert_float(sheet.offset_bottom).is_less(0.0)  # The sheet stops short for the tab row...
	assert_float(paper.offset_bottom + sheet.offset_bottom).is_equal(0.0)  # ...its paper doesn't.


func test_the_survey_tab_fills_the_gap_the_sheet_leaves_and_stays_small_but_readable() -> void:
	var view: Node = auto_free(load("res://entities/telescope/telescope_view.tscn").instantiate())
	var sheet := view.get_node("View/SurveySheet") as Control
	var tab := view.get_node("View/SurveyTab") as Button
	# Upright on the bottom edge, the tab is exactly as tall as the gap, flush with the edge.
	assert_float(tab.offset_top).is_equal(sheet.offset_bottom)
	assert_float(tab.offset_bottom).is_equal(0.0)
	assert_float(tab.offset_bottom - tab.offset_top).is_equal(-sheet.offset_bottom)
	assert_float(tab.offset_right - tab.offset_left).is_between(120.0, 170.0)
	assert_int(tab.get_theme_font_size("font_size")).is_greater_equal(16)


func test_the_survey_tree_zooms_out_as_its_cards_land() -> void:
	var early := _save(30.0)
	early.stamped = PackedStringArray([SurveyTree.REPLICATION_CARD])
	SaveManager.save = early
	var tree := _tree_in(Vector2(1920, 1080))
	var first := tree.zoom_home
	SaveManager.save = _late_save()
	(tree.get_parent() as SurveyTree)._process(0.0)
	# (EXPEDITED TRANSIT opens with the clause, so the first sheet already reaches out to the clock face.)
	assert_float(tree.zoom_home).is_less(first - 0.03)


func test_the_head_office_opens_with_the_stalk_and_the_supply_line_with_orbital_allotments() -> void:
	var save := _save(30.0)
	save.coins = 3000000000
	save.stock = 10000000
	var office := ["notice_1", "pivot_1", "countersign_1", "open_door"]
	for id: String in office + ["allot_1"]:
		assert_bool(SurveyTree.is_shown(id, save)).override_failure_message(id).is_false()
	save.stamped.append(SurveyTree.STALK_CARD)
	for id: String in office:
		assert_bool(SurveyTree.can_buy(id, save)).override_failure_message(id).is_true()
	assert_bool(SurveyTree.is_shown("allot_1", save)).is_false()
	save.stamped.append(SurveyTree.ALLOTMENTS_CARD)
	assert_bool(SurveyTree.can_buy("allot_1", save)).is_true()


func test_the_head_office_steps_charge_sooner_turn_faster_and_shorten_the_countersignature_wait() -> void:
	var save := SaveGame.new()
	save.survey_tree = {notice = 3, pivot = 5, countersign = 2}
	assert_float(22.0 * SurveyTree.mult(save, "notice")).is_equal_approx(11.3, 0.05)
	assert_float(4.0 * SurveyTree.mult(save, "pivot")).is_equal_approx(12.2, 0.05)
	assert_float(20.0 * SurveyTree.mult(save, "countersign")).is_equal_approx(11.25, 0.01)


func test_allotment_yield_is_paid_in_cabbages_and_waits_for_the_tape_after_minute_sixty_eight() -> void:
	var save := _save(PLACE_AT_68)
	save.stamped.append(SurveyTree.ALLOTMENTS_CARD)
	save.stock = 500000
	assert_bool(SurveyTree.can_buy("allot_1", save)).is_false()  # The tape is not there yet.
	save.universe_owned = SurveyTree.place_pct(SurveyTree.node_data("allot_1").place)
	var coins := save.coins
	assert_bool(SurveyTree.buy("allot_1", save)).is_true()
	assert_int(save.stock).is_equal(100000)
	assert_int(save.coins).is_equal(coins)
	assert_float(SurveyTree.mult(save, "allot")).is_equal_approx(1.6, 0.0001)


func test_every_survey_step_after_minute_sixty_eight_costs_its_planned_price() -> void:
	var prices := {pivot_3 = 550000000, pivot_4 = 800000000,
			pivot_5 = 1100000000, countersign_1 = 1200000000, countersign_2 = 1600000000, allot_1 = 400000,
			allot_2 = 800000, allot_3 = 1200000}
	for id: String in prices:
		assert_int(SurveyTree.price_of(id, SaveGame.new())).override_failure_message(id).is_equal(prices[id])
		assert_float(SurveyTree.node_data(id).place).override_failure_message(id).is_greater_equal(PLACE_AT_68 - 0.05)


func test_a_minutes_silence_is_held_for_the_staff_of_the_last_incident_lost() -> void:
	var save := SaveGame.new()
	assert_str(SurveyTree.dedication(save)).is_empty()  # Nobody lost yet.
	save.last_lost_incident = "TRUST FALL"
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var english := SurveyTree.dedication(save)
	TranslationServer.set_locale("de")
	var german := SurveyTree.dedication(save)  # The name is kept untranslated and read in the player's language.
	TranslationServer.set_locale(locale)
	assert_str(english).is_equal("FOR THE STAFF OF TRUST FALL")
	assert_str(german).is_equal("FÜR DIE BELEGSCHAFT · VERTRAUENSÜBUNG")


func test_a_minutes_silence_costs_four_million_findings_then_a_quarter_more_each_time_up_to_eight_million() -> void:
	var save := SaveGame.new()
	var prices: Array[int] = []
	for n in 5:
		save.silences = n
		prices.append(SurveyTree.silence_price(save))
	assert_array(prices).is_equal([4000000, 5000000, 6250000, 7812500, 8000000])


func test_a_minutes_silence_grants_a_thousand_commendations_and_silences_the_music_for_a_minute() -> void:
	var save := SaveGame.new()
	save.findings = 9000000
	save.play_seconds = 5000
	assert_bool(SurveyTree.observe_silence(save)).is_false()  # Not before its card.
	save.stamped = PackedStringArray([SurveyTree.SILENCE_CARD])
	assert_bool(SurveyTree.observe_silence(save)).is_true()
	assert_int(save.findings).is_equal(5000000)
	assert_int(save.commendations).is_equal(1000)
	assert_int(save.silences).is_equal(1)
	assert_int(save.silence_until).is_equal(5060)
	assert_bool(SurveyTree.is_silent(save)).is_true()
	assert_bool(SurveyTree.observe_silence(save)).is_false()  # One minute at a time.
	save.play_seconds = 5060
	assert_bool(SurveyTree.is_silent(save)).is_false()
	assert_bool(SurveyTree.observe_silence(save)).is_true()
	assert_int(save.findings).is_equal(0)


func test_the_silence_button_shows_on_the_sheet_only_once_its_card_is_stamped() -> void:
	SaveManager.save = _save(30.0)
	SaveManager.save.findings = 10000000
	var sheet: SurveyTree = auto_free(SHEET.instantiate())
	add_child(sheet)
	sheet._process(0.0)
	var tag := sheet.get_node("Side/Silence") as Control
	assert_bool(tag.visible).is_false()
	SaveManager.save.stamped.append(SurveyTree.SILENCE_CARD)
	sheet._process(0.0)
	assert_bool(tag.visible).is_true()
	assert_bool((sheet.get_node("%Observe") as Button).disabled).is_false()


func test_every_survey_step_and_branch_has_german_text() -> void:
	var german := {}
	var table := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() >= 3 and not row[2].is_empty():
			german[row[0]] = row[2]
	var texts := []
	for node: Dictionary in SurveyTree.NODES:
		texts.append_array([node.title, node.body])
	for heading: Array in SurveyTree.THEMES:
		texts.append_array([heading[0], heading[3]])
	for text: String in texts:
		assert_bool(german.has(text)).override_failure_message("no German for %s" % text).is_true()
		assert_bool(text.to_lower().contains("unit")).override_failure_message("says units: %s" % text).is_false()


func test_the_survey_sheet_is_a_dark_star_chart_drawn_in_pale_ink() -> void:
	var sheet: Node = auto_free(SHEET.instantiate())
	var paper := sheet.get_node("Paper") as ColorRect
	assert_str(((paper.material as ShaderMaterial).shader as Shader).resource_path).ends_with("survey_chart.gdshader")
	var tree := sheet.get_node("Tree") as UpgradeTree
	assert_float(tree.ground.get_luminance()).is_less(0.15)
	assert_float(tree.ink.get_luminance()).is_greater(tree.ground.get_luminance() + 0.4)
	assert_float(tree.ink.s).is_less(0.2)  # Cold and pale: the cabbage green stays the only colour.


func test_each_delegated_authority_step_doubles_the_standing_orders_share() -> void:
	assert_float(SurveyTree.STEP.delegate).is_equal(2.0)
	for id: String in ["delegate_1", "delegate_2"]:
		assert_str(SurveyTree.node_data(id).body).contains("%")
	assert_str(SurveyTree.node_data("delegate_1").body).contains("4%").contains("2%")
	assert_str(SurveyTree.node_data("delegate_2").body).contains("8%").contains("4%")
