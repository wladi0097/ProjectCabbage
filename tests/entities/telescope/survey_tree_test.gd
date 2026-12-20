extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")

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
	save.stamped = PackedStringArray([SurveyTree.REPLICATION_CARD, Survey.CARD_ORDERS])
	save.coins = 1000000000
	save.findings = 1000000
	save.storage_cap = 2000000
	save.stock = 1000000
	save.universe_owned = SurveyTree.place_pct(place)
	return save


## The tape place (log10 of the converted Earths) node or card `entry`'s systems or galaxies stand for.
func _place_of(entry: Dictionary) -> float:
	var unit := SurveyGate.unit_of(entry)
	return log(float(entry[unit]) * SurveyGate.EARTHS[unit]) / log(10.0) if unit != "planets" else 0.0


## `save` on the SYSTEM board with its first `ours` bodies ours (Earth first).
func _bodies(save: SaveGame, ours: int) -> SaveGame:
	var board := PackedByteArray()
	board.resize(13)
	for i in ours:
		board[i] = Survey.OURS
	save.survey_owner = board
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


func test_a_survey_step_waits_for_its_count() -> void:
	var save := _bodies(_save(0.0), 11)
	save.survey_tree = {fleet = 1}
	assert_int(SurveyTree.node_data("fleet_2").planets).is_equal(12)
	assert_bool(SurveyTree.can_buy("fleet_2", save)).is_false()
	assert_str(SurveyTree.locked_by("fleet_2", save)).is_not_empty()
	assert_array(SurveyTree.requirement("fleet_2", save)).is_empty()  # The count has a line of its own (SurveyGate.line).
	assert_bool(SurveyGate.line(SurveyTree.node_data("fleet_2"), save).met).is_false()
	_bodies(save, 12)
	assert_bool(SurveyTree.buy("fleet_2", save)).is_true()
	assert_int(SurveyTree.level(save, "fleet")).is_equal(2)
	assert_float(SurveyTree.mult(save, "fleet")).is_equal_approx(1.5625, 0.0001)


func test_survey_cards_and_steps_gate_on_the_universe_share_not_on_minutes() -> void:
	var save := _save(0.0)
	save.play_seconds = 10 * 3600  # Hours in, nothing surveyed: still nothing.
	assert_bool(SurveyTree.can_buy("fleet_1", save)).is_false()
	var fresh := _save(30.0)  # No time played, the whole universe ours: every first step is open.
	for id: String in ["employee_month", "fleet_1", "onboard_1", "transit_1"]:
		assert_bool(SurveyTree.can_buy(id, fresh)).override_failure_message(id).is_true()
	for node: Dictionary in SurveyTree.NODES:  # Every gate is a count, none a minute.
		assert_str(SurveyGate.unit_of(node)).override_failure_message(node.id).is_not_empty()
		assert_bool(node.has("minute") or node.has("at_minute")).override_failure_message(node.id).is_false()


func test_no_survey_step_costs_money_and_both_cabbages_and_findings_are_drained() -> void:
	# User 2026-12-20: the telescope's upgrades are a drain in cabbages and Findings; money goes on the
	# manual intern sends.
	var paid_in := {}
	for node: Dictionary in SurveyTree.NODES:
		for currency: String in UpgradeTree.bill(node, node.price):
			assert_str(currency).override_failure_message(node.id).is_not_equal("coins")
			paid_in[currency] = true
	assert_bool(paid_in.has("stock") and paid_in.has("findings")).is_true()
	for card: Dictionary in UpgradeDesk.CARDS:
		if card.get("survey", false):
			assert_bool(UpgradeDesk.costs(card).has("coins")).override_failure_message(card.id).is_false()


func test_each_survey_step_costs_about_double_the_one_before_so_a_full_store_or_archive_covers_two_or_three() -> void:
	for node: Dictionary in SurveyTree.NODES:
		var parent := SurveyTree.node_data(node.parent) if node.parent != "" else {}
		if not parent.is_empty() and UpgradeTree.currency_of(parent) == UpgradeTree.currency_of(node) and parent.price >= 100000:
			assert_float(float(node.price) / parent.price).override_failure_message(node.id).is_greater_equal(1.4)


func test_buying_a_step_pays_its_price_and_raises_its_chain() -> void:
	var save := _save(30.0)
	var findings := save.findings
	var stock := save.stock
	assert_bool(SurveyTree.buy("transit_1", save)).is_true()
	assert_int(save.findings).is_equal(findings - 200000)
	assert_int(save.stock).is_equal(stock - 30000)
	assert_dict(save.survey_tree).is_equal({transit = 1})
	assert_bool(SurveyTree.is_bought("transit_1", save)).is_true()
	assert_bool(SurveyTree.is_bought("transit_2", save)).is_false()
	assert_bool(SurveyTree.buy("transit_1", save)).is_false()  # Once.


func test_the_survey_sheet_holds_the_tree_on_its_rules() -> void:
	SaveManager.save = _save(30.0)
	var sheet: SurveyTree = auto_free(SHEET.instantiate())
	add_child(sheet)
	var tree: UpgradeTree = sheet.get_node("Tree")
	assert_object(tree.rules).is_equal(SurveyTree)
	tree._process(0.0)
	assert_bool(tree._shown.has("fleet_1")).is_true()


func test_human_resources_opens_with_the_drone_specification_and_cross_functional_with_agile() -> void:
	var save := _save(30.0)
	save.commendations = 10000
	var hr := ["commend_1", "hazard_1", "retention_1", "suggestion_box", "raise_cap_1"]
	save.survey_tree = {employee_month = 1}
	for id: String in hr + ["crossfunc"]:
		assert_bool(SurveyTree.is_shown(id, save)).override_failure_message(id).is_false()
	save.stamped.append(SurveyTree.HR_CARD)
	for id: String in hr:
		assert_bool(SurveyTree.can_buy(id, save)).override_failure_message(id).is_true()
	assert_bool(SurveyTree.is_shown("crossfunc", save)).is_false()
	save.survey_tree = {employee_month = 1, hazard = 1}
	save.stamped.append(SurveyTree.AGILE_CARD)
	save.findings = 5000000  # CROSS-FUNCTIONAL costs ¶3M.
	assert_bool(SurveyTree.can_buy("crossfunc", save)).is_true()


func test_raise_the_cap_paid_in_commendations_raises_the_autonomy_cap() -> void:
	var save := _save(30.0)
	save.stamped.append(SurveyTree.HR_CARD)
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


func test_early_steps_count_planets_later_ones_systems_then_galaxies() -> void:
	assert_float(Survey.tape_places(SurveyTree.place_pct(10.0))).is_equal_approx(10.0, 0.0001)
	# SYSTEM's steps (opened by the clause, met on SYSTEM) count planets; GALAXY's systems; UNIVERSE's galaxies.
	var expect := {employee_month = "planets", fleet_1 = "planets", fleet_2 = "planets", onboard_2 = "planets",
			transit_2 = "systems", fleet_4 = "systems", open_door = "systems", notice_2 = "galaxies", notice_3 = "galaxies"}
	for id: String in expect:
		assert_str(SurveyGate.unit_of(SurveyTree.node_data(id))).override_failure_message(id).is_equal(expect[id])
	# Each unit is the stage's: systems' places lie on GALAXY's stretch of the tape, galaxies' past it.
	for node: Dictionary in SurveyTree.NODES:
		var unit := SurveyGate.unit_of(node)
		if unit == "systems":
			assert_float(_place_of(node)).override_failure_message(node.id).is_between(5.52, 17.7)
		elif unit == "galaxies":
			assert_float(_place_of(node)).override_failure_message(node.id).is_greater_equal(17.7)
		else:
			assert_int(node.planets).override_failure_message(node.id).is_between(2, 13)  # The board's 13 bodies.


func test_a_step_shows_its_count_with_progress_the_icon_of_what_it_counts_and_a_box_ticked_once_met() -> void:
	var save := _bodies(_save(0.0), 3)
	var line := SurveyGate.line(SurveyTree.node_data("fleet_1"), save)
	assert_str(line.text).is_equal("3/7")  # The icon names the unit: no word beside it.
	assert_object(line.icon).is_same(SurveyGate.ICON.planets)
	assert_bool(line.met).is_false()
	assert_object(SurveyGate.box(line.met)).is_same(SurveyGate.BOX_OFF)
	_bodies(save, 9)
	line = SurveyGate.line(SurveyTree.node_data("fleet_1"), save)
	assert_str(line.text).is_equal("7/7")  # Never past the need.
	assert_object(SurveyGate.box(line.met)).is_same(SurveyGate.BOX_ON)
	assert_object(SurveyGate.line(SurveyTree.node_data("fleet_3"), save).icon).is_same(SurveyGate.ICON.systems)
	assert_object(SurveyGate.line(SurveyTree.node_data("notice_2"), save).icon).is_same(SurveyGate.ICON.galaxies)
	assert_str(SurveyGate.text(SurveyTree.node_data("fleet_3"), save)).is_equal("SYSTEMS: 0/18")
	TranslationServer.set_locale("de")
	assert_str(SurveyGate.text(SurveyTree.node_data("fleet_3"), save)).is_equal("SYSTEME: 0/18")


func test_every_steps_count_line_fits_its_popup_in_every_language() -> void:
	var save := _save(30.0)  # Every count met: the widest text, need over need.
	var room := UpgradeTree.POPUP_TEXT - UpgradeTree.GATE_TEXT
	for locale: String in GameLocales.all():
		TranslationServer.set_locale(locale)
		for node: Dictionary in SurveyTree.NODES:
			var text := SurveyGate.text(node, save)
			var wide := UpgradeTree.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UpgradeTree.POPUP_BODY).x
			assert_float(wide).override_failure_message("%s %s: %s" % [node.id, locale, text]).is_less_equal(room)


## A late save: every card that opens a survey branch stamped.
func test_the_sheet_corner_shows_the_balance_of_each_currency_its_nodes_on_show_cost() -> void:
	var save := _save(30.0)  # Findings and cabbage nodes only: no money (user 2026-12-20).
	assert_str(SurveyTree.balance_text(save)).is_equal("ON HAND: ¶%s FINDINGS · %s CABBAGES" % [Num.text(save.findings), Num.text(save.stock)])  # The ¶ is named.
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
	save.stamped = PackedStringArray([SurveyTree.REPLICATION_CARD, Survey.CARD_ORDERS, SurveyTree.HR_CARD,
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


func test_at_its_home_view_no_survey_title_runs_under_the_sheets_heading_or_hint() -> void:
	SaveManager.save = _late_save()
	for view in [Vector2(1920, 1080), Vector2(2520, 1080)]:
		var tree := _tree_in(view)
		var sheet := tree.get_parent() as SurveyTree
		var heading := (sheet.get_node("%Balance") as Control).get_rect().end.y
		var wheel := tree._wheel()
		var r: float = wheel[2]
		for id: String in SurveyTree.shown_ids(SaveManager.save):
			var at: Vector2 = wheel[0] + SurveyTree.node_data(id).at * wheel[1]
			var title_top := at.y - r - 8.0 - clampf(r * 0.6, 9.0, 34.0)
			assert_float(title_top).override_failure_message("%s under the heading at %s" % [id, view]).is_greater_equal(heading)
			assert_float(at.y + r).override_failure_message("%s under the hint at %s" % [id, view]).is_less_equal(tree.size.y - SurveyTree.HINT_ROOM)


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
	var office := ["notice_1", "open_door"]
	for id: String in office + ["allot_1"]:
		assert_bool(SurveyTree.is_shown(id, save)).override_failure_message(id).is_false()
	save.stamped.append(SurveyTree.STALK_CARD)
	for id: String in office:
		assert_bool(SurveyTree.can_buy(id, save)).override_failure_message(id).is_true()
	assert_bool(SurveyTree.is_shown("allot_1", save)).is_false()
	save.stamped.append(SurveyTree.ALLOTMENTS_CARD)
	assert_bool(SurveyTree.can_buy("allot_1", save)).is_true()


func test_the_head_office_steps_charge_sooner() -> void:
	var save := SaveGame.new()
	save.survey_tree = {notice = 3, pivot = 5, countersign = 2}  # The retired chains an old save kept do nothing.
	assert_float(22.0 * SurveyTree.mult(save, "notice")).is_equal_approx(11.3, 0.05)
	assert_float(SurveyTree.mult(save, "pivot")).is_equal(1.0)
	assert_float(SurveyTree.mult(save, "countersign")).is_equal(1.0)
	for id: String in ["pivot_1", "countersign_1"]:
		assert_bool(SurveyTree.node_data(id).is_empty()).override_failure_message(id).is_true()


func test_fleet_and_onboarding_each_get_a_fifth_step() -> void:
	for id: String in ["fleet_5", "onboard_5"]:
		var node := SurveyTree.node_data(id)
		assert_bool(node.is_empty()).override_failure_message(id).is_false()
		assert_str(SurveyGate.unit_of(node)).override_failure_message(id).is_equal("systems")
	var save := SaveGame.new()
	save.survey_tree = {fleet = 5}
	assert_float(SurveyTree.mult(save, "fleet")).is_equal_approx(pow(1.25, 5), 1e-9)


func test_allotment_yield_is_paid_in_cabbages_and_waits_for_the_tape_after_minute_sixty_eight() -> void:
	var save := _save(PLACE_AT_68)
	save.stamped.append(SurveyTree.ALLOTMENTS_CARD)
	save.stock = 600000
	assert_bool(SurveyTree.can_buy("allot_1", save)).is_false()  # The tape is not there yet.
	save.universe_owned = SurveyTree.place_pct(_place_of(SurveyTree.node_data("allot_1")))
	var coins := save.coins
	assert_bool(SurveyTree.buy("allot_1", save)).is_true()
	assert_int(save.stock).is_equal(100000)
	assert_int(save.coins).is_equal(coins)
	assert_float(SurveyTree.mult(save, "allot")).is_equal_approx(1.6, 0.0001)


func test_every_survey_step_after_minute_sixty_eight_costs_its_planned_price() -> void:
	var prices := {allot_1 = 500000, allot_2 = 900000, allot_3 = 1600000}
	for id: String in prices:
		assert_int(SurveyTree.price_of(id, SaveGame.new())).override_failure_message(id).is_equal(prices[id])
		assert_float(_place_of(SurveyTree.node_data(id))).override_failure_message(id).is_greater_equal(PLACE_AT_68 - 0.05)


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


func test_overflow_opens_only_the_five_lean_staffing_steps_and_has_no_boost_stat() -> void:
	var opened: Array = []
	for node: Dictionary in SurveyTree.NODES:
		if node.card == Survey.CARD_ORDERS:
			opened.append(node.id)
	assert_array(opened).contains_exactly(["reserve_1", "reserve_2", "reserve_3", "reserve_4", "reserve_5"])
	assert_int(Survey.RESERVE.size()).is_equal(6)
	assert_array(DroneSpec.STATS).not_contains(["orders"])


# --- Layout: drawn as the sheet draws it (UpgradeTree._draw_layer), in pixels, for each of
# _layout_views: node radius 24 px (about the whole tree's home view on 1920×1080) and 18 px (zoomed out
# a little: the titles grow against the radius), each at a wheel scale of r × (14.6..16, 10): the
# sheet's tree spreads 1.46 (16:9) to 1.6 (wide screens) times wider than tall. Every node unbought, so
# its price tag shows too.

## Air kept round every label, circle and line, in pixels.
const LAYOUT_AIR := 3.0


## [wheel scale (px per unit), node radius] for each view the layout must stay clear in.
func _layout_views() -> Array:
	var out := []
	for r: float in [24.0, 18.0]:
		for wide: float in [14.6, 16.0]:
			out.append([Vector2(wide, 10.0) * r, r])
	return out


## Each label on the tree: [owner, rect, kind]; a node's "title" over it and its "tag" (price) on its
## right, a heading's "plate" (owner "T" + its index).
func _labels(unit: Vector2, r: float) -> Array:
	var title := int(clampf(r * 0.6, 9.0, 34.0))
	var tag := int(clampf(r * 0.55, 9.0, 30.0))
	var out := []
	for node: Dictionary in SurveyTree.NODES:
		var at: Vector2 = node.at * unit
		var shown := Num.home_size(node.title, title, UpgradeTree.FONT)  # A longer translation shrinks, as drawn.
		var wide := UpgradeTree.FONT.get_string_size(tr(node.title), HORIZONTAL_ALIGNMENT_LEFT, -1, shown).x
		out.append([node.id, Rect2(at.x - wide / 2.0, at.y - r - 8.0 - shown, wide, shown), "title"])
		var text := UpgradeTree.price_tag(UpgradeTree.currency_of(node), node.price)
		var tag_wide := UpgradeTree.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag).x
		out.append([node.id, Rect2(at.x + r + 6.0, at.y - tag * 0.5, tag_wide, tag), "tag"])
	for i in SurveyTree.THEMES.size():
		out.append(["T%d" % i, UpgradeTree.theme_plate(SurveyTree.THEMES[i], unit, r), "plate"])
	return out


## Each circle: [owner, centre, radius]: the nodes and the hub.
func _circles(unit: Vector2, r: float) -> Array:
	var out := [["hub", Vector2.ZERO, r * 1.1]]
	for node: Dictionary in SurveyTree.NODES:
		out.append([node.id, node.at * unit, r])
	return out


## Each line as drawn, rim to rim: [from, to, from owner, to owner]. A branch's first node hangs off
## its heading, the heading off the hub (or the parent).
func _lines(unit: Vector2, r: float) -> Array:
	var out := []
	var seen := {}
	for node: Dictionary in SurveyTree.NODES:
		var from: Vector2 = Vector2.ZERO if node.parent == "" else SurveyTree.node_data(node.parent).at * unit
		var from_id: String = "hub" if node.parent == "" else node.parent
		var branch := UpgradeTree.theme_of(SurveyTree.THEMES, node.id)
		var hops := []
		if branch >= 0:
			var spot: Vector2 = SurveyTree.THEMES[branch][1] * unit
			hops.append([from, spot, from_id, "T%d" % branch])
			from = spot
			from_id = "T%d" % branch
		hops.append([from, node.at * unit, from_id, node.id])
		for hop: Array in hops:
			if seen.has(hop[2] + ">" + hop[3]):
				continue
			seen[hop[2] + ">" + hop[3]] = true
			var dir: Vector2 = hop[0].direction_to(hop[1])
			out.append([hop[0] + dir * _rim(hop[2], r), hop[1] - dir * _rim(hop[3], r), hop[2], hop[3]])
	return out


func _rim(end: String, r: float) -> float:
	return 0.0 if end.begins_with("T") else r * 1.1 if end == "hub" else r


func _crosses_rect(from: Vector2, to: Vector2, box: Rect2) -> bool:
	if box.has_point(from) or box.has_point(to):
		return true
	var corners := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(from, to, corners[i], corners[(i + 1) % 4]) != null:
			return true
	return false


func _circle_hits_rect(centre: Vector2, radius: float, box: Rect2) -> bool:
	return centre.distance_to(centre.clamp(box.position, box.end)) < radius


func test_no_survey_tree_line_passes_through_another_node_or_label() -> void:
	var hits: Array[String] = []
	for locale: String in GameLocales.all():
		TranslationServer.set_locale(locale)
		for view: Array in _layout_views():
			var circles := _circles(view[0], view[1])
			var labels := _labels(view[0], view[1])
			for line: Array in _lines(view[0], view[1]):
				var ends := [line[2], line[3]]
				for circle: Array in circles:
					if circle[0] not in ends and Geometry2D.get_closest_point_to_segment(circle[1], line[0], line[1]).distance_to(circle[1]) < circle[2] + LAYOUT_AIR:
						hits.append("%s>%s through %s (r %d)" % [line[2], line[3], circle[0], view[1]])
				for label: Array in labels:
					# A node's own title may sit over its own line; a heading's plate hides where its lines meet.
					var own: bool = label[0] in ends and label[2] != "tag"
					if not own and _crosses_rect(line[0], line[1], label[1].grow(LAYOUT_AIR)):
						hits.append("%s>%s over the %s of %s (%s, r %d)" % [line[2], line[3], label[2], label[0], locale, view[1]])
	assert_array(hits).override_failure_message("\n".join(hits)).is_empty()


func test_no_two_survey_tree_lines_cross() -> void:
	var hits: Array[String] = []
	for view: Array in _layout_views():
		var lines := _lines(view[0], view[1])
		for i in lines.size():
			for j in range(i + 1, lines.size()):
				var a: Array = lines[i]
				var b: Array = lines[j]
				if a[2] in [b[2], b[3]] or a[3] in [b[2], b[3]]:
					continue  # They meet at a node or heading they share.
				if Geometry2D.segment_intersects_segment(a[0], a[1], b[0], b[1]) != null:
					hits.append("%s>%s crosses %s>%s" % [a[2], a[3], b[2], b[3]])
	assert_array(hits).override_failure_message("\n".join(hits)).is_empty()


func test_no_two_survey_tree_labels_overlap_and_none_covers_a_node() -> void:
	var hits: Array[String] = []
	for locale: String in GameLocales.all():
		TranslationServer.set_locale(locale)
		for view: Array in _layout_views():
			var labels := _labels(view[0], view[1])
			var circles := _circles(view[0], view[1])
			for i in labels.size():
				for j in range(i + 1, labels.size()):
					if labels[i][0] != labels[j][0] and labels[i][1].grow(LAYOUT_AIR).intersects(labels[j][1]):
						hits.append("the %s of %s and the %s of %s (%s, r %d)" % [labels[i][2], labels[i][0], labels[j][2], labels[j][0], locale, view[1]])
				for circle: Array in circles:
					if circle[0] != labels[i][0] and _circle_hits_rect(circle[1], circle[2] + LAYOUT_AIR, labels[i][1]):
						hits.append("the %s of %s covers %s (%s, r %d)" % [labels[i][2], labels[i][0], circle[0], locale, view[1]])
			for i in circles.size():
				for j in range(i + 1, circles.size()):
					if circles[i][1].distance_to(circles[j][1]) < circles[i][2] + circles[j][2] + LAYOUT_AIR * 2.0:
						hits.append("%s touches %s" % [circles[i][0], circles[j][0]])
	assert_array(hits).override_failure_message("\n".join(hits)).is_empty()


func test_each_survey_heading_sits_on_its_branch_between_the_hub_and_its_first_nodes() -> void:
	# As drawn (half again as wide as tall): the line in from the hub bends at most 30 degrees on to the
	# middle of the branch's first nodes.
	var unit := Vector2(1.5, 1.0)
	for heading: Array in SurveyTree.THEMES:
		var spot: Vector2 = heading[1] * unit
		var toward := Vector2.ZERO
		for id: String in heading[2]:
			toward += SurveyTree.node_data(id).at * unit / heading[2].size()
		var bend := absf(rad_to_deg(spot.angle_to(toward - spot)))
		assert_float(bend).override_failure_message("%s bends %d degrees" % [heading[0], bend]).is_less_equal(30.5)


func test_survey_upgrades_have_no_grey_flavour_line_and_a_short_effect_in_any_language() -> void:
	var locale := TranslationServer.get_locale()
	for lang in GameLocales.all():
		TranslationServer.set_locale(lang)
		for node: Dictionary in SurveyTree.NODES:
			var text := TranslationServer.translate(node.body)
			assert_str(PaperNote.flavour_split(text)[0]).override_failure_message("%s %s: %s" % [lang, node.id, text]).is_empty()
			if lang == "en":
				assert_int(text.length()).override_failure_message(node.id).is_less(100)
	TranslationServer.set_locale(locale)

func test_buying_silence_or_a_spec_point_on_the_survey_sheet_sounds_its_approval() -> void:
	var sheet: SurveyTree = auto_free(SHEET.instantiate())
	assert_str(sheet.approve_sound.resource_path).ends_with("projector_approve.wav")


func test_the_cash_on_hand_rolls_to_a_new_total_and_ends_exactly_on_it() -> void:
	var save := _save(PLACE_AT_68)
	SaveManager.save = save
	var sheet: SurveyTree = auto_free(SHEET.instantiate())
	add_child(sheet)
	sheet._process(0.0)
	save.coins = 1234
	sheet._process(0.0)
	assert_bool(sheet._coins.rolling()).is_true()
	sheet._coins._roll.custom_step(1.0)
	sheet._process(0.0)
	assert_str((sheet.get_node("%Balance") as Label).text).is_equal(SurveyTree.balance_text(save))


func test_a_survey_pills_title_reads_in_ink_on_its_paper() -> void:
	var tree: UpgradeTree = auto_free(SHEET.instantiate()).get_node("Tree")
	var light := maxf(tree.paper.get_luminance(), tree.ink.get_luminance())
	var dark := minf(tree.paper.get_luminance(), tree.ink.get_luminance())
	assert_float((light + 0.05) / (dark + 0.05)).is_greater_equal(4.5)
