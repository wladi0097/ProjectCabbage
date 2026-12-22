extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")
const DESK_SCENE := preload("res://entities/upgrade_desk/upgrade_desk.tscn")
const WorldRegister := preload("res://entities/map_table/world_register.gd")

const BEFORE_RADIO := ["price_slate", "desk_space", "junior_associate", "acceptance_meter"]
const THROUGH_QA := ["price_slate", "radio", "desk_space", "acceptance_meter", "junior_associate", "quality_assurance"]
const THROUGH_MINI_TUBE := ["price_slate", "radio", "desk_space", "acceptance_meter", "junior_associate", "quality_assurance",
		"mini_cabbages", "street_posters", "projector", "research_inspection", "pricing_consultant", "catch_combo",
		"research_cabbage", "mini_tube"]


var _real_save: SaveGame
var _demo_was: bool


func before_test() -> void:
	_real_save = SaveManager.save
	_demo_was = ProjectSettings.get_setting("game/demo", false)
	ProjectSettings.set_setting("game/demo", false)


func after_test() -> void:
	SaveManager.save = _real_save
	ProjectSettings.set_setting("game/demo", _demo_was)


func _next(stamped: Array, count := UpgradeDesk.OFFERED, save: SaveGame = null) -> Array[String]:
	return UpgradeDesk.next_cards(PackedStringArray(stamped), count, save)


func _warned() -> SaveGame:
	var save := SaveGame.new()
	save.supply_warning = true
	return save


func _all_ids() -> Array:
	return UpgradeDesk.CARDS.map(func(card: Dictionary) -> String: return card.id)


func test_only_the_price_slate_is_offered_on_a_fresh_desk() -> void:
	assert_array(_next([])).is_equal(["price_slate"])


func test_the_price_slate_is_affordable_the_moment_the_tray_drops() -> void:
	assert_int(UpgradeDesk.card_data("price_slate").price).is_less_equal(UpgradeDesk.TRAY_COINS)


func test_the_price_slate_opens_the_radio_alone() -> void:
	assert_array(_next(["price_slate"])).is_equal(["radio"])


func test_the_radio_opens_desk_space_the_junior_associate_and_the_meter() -> void:
	assert_array(_next(["price_slate", "radio"])).is_equal(["desk_space", "junior_associate", "acceptance_meter"])


func test_a_stamped_card_leaves_the_offer_and_quality_assurance_waits_for_the_junior() -> void:
	assert_array(_next(["price_slate", "radio", "desk_space"])).is_equal(["junior_associate", "acceptance_meter"])


func test_the_junior_opens_quality_assurance_and_the_minis_and_no_hire_card_follows() -> void:
	assert_array(_next(["price_slate", "radio", "desk_space", "acceptance_meter", "junior_associate"])) \
			.is_equal(["quality_assurance", "mini_cabbages"])


func test_quality_assurance_opens_the_posters_and_the_projector() -> void:
	assert_array(_next(THROUGH_QA)).is_equal(["mini_cabbages", "street_posters", "projector"])


func test_the_projector_opens_the_inspection_research() -> void:
	assert_array(_next(THROUGH_QA + ["projector", "street_posters"])).contains(["research_inspection"])


func test_inspection_consultant_and_combo_open_the_review_the_spoilage_memo_and_the_lab_assistant() -> void:
	assert_array(_next(THROUGH_MINI_TUBE)).is_equal(["performance_review", "spoilage_memo", "research_assistant"])


func test_the_waste_bin_is_never_a_card_to_buy() -> void:
	assert_array(_all_ids()).not_contains(["rotten_bin"])
	assert_dict(UpgradeDesk.card_data("rotten_bin")).is_empty()


func test_the_desk_never_offers_more_cards_than_asked_for() -> void:
	assert_array(_next(["price_slate", "radio"], 1)).is_equal(["desk_space"])
	assert_array(_next(["price_slate", "radio"], 0)).is_empty()


func test_the_family_farm_is_never_dealt_before_the_boss_warns_of_the_supply_shock() -> void:
	var everything_else := _all_ids().filter(func(id: String) -> bool: return id != "family_farm")

	assert_array(_next(everything_else, UpgradeDesk.OFFERED, SaveGame.new())).is_empty()
	assert_array(_next(everything_else)).is_empty()


func test_once_the_boss_warns_the_farm_card_is_dealt_before_the_rest() -> void:
	assert_array(_next([], UpgradeDesk.OFFERED, _warned())).is_equal(["family_farm", "price_slate"])
	assert_array(_next(THROUGH_QA, UpgradeDesk.OFFERED, _warned())).is_equal(["family_farm", "mini_cabbages", "street_posters"])


func test_stamping_whatever_stampable_card_is_dealt_first_eventually_deals_every_card() -> void:
	var due := _warned()  # Every timed card due: the warning given, the storage it waits for bought, every farm owned.
	due.tree_bought = PackedStringArray(["storage_1"])
	due.rocket_assembled = PackedStringArray(UpgradeDesk.ROCKET_PARTS)  # The rocket on the pad (its launch paperwork).
	due.rocket_launched = true  # And the survey's: the rocket up, the whole universe ours.
	due.universe_owned = 100.0
	due.survey_tier = 2  # Past GALAXY, with battles enough for its cards.
	due.battles_won = 8
	due.survey_done = true  # And the finale's: THE SURVEY complete, FINAL DIRECTIVE played out.
	due.finale_done = true
	for i in UpgradeDesk.Events.FARMS:
		due.farms_owned.append("F-%d" % i)
	for start: Array in [[], BEFORE_RADIO]:
		var stamped := PackedStringArray(start)
		due.stamped = stamped  # Card-started events (the promotion) see what is stamped.
		while true:  # A card dealt ahead of what it waits for (`waits`) lies there unstamped meanwhile.
			var stampable := UpgradeDesk.next_cards(stamped, UpgradeDesk.OFFERED, due).filter(func(id: String) -> bool:
				return UpgradeDesk.share_reached(UpgradeDesk.card_data(id), due))
			if stampable.is_empty():
				break
			stamped.append(stampable[0])
			due.stamped = stamped

		assert_int(stamped.size()).override_failure_message("softlocked from %s" % [start]).is_equal(UpgradeDesk.CARDS.size())


func test_an_old_save_that_stamped_cards_before_the_radio_existed_is_dealt_the_radio_first() -> void:
	assert_str(_next(BEFORE_RADIO)[0]).is_equal("radio")


func test_every_card_only_needs_or_waits_for_cards_earlier_in_the_queue() -> void:
	# A card dealt ahead of its `waits` comes after them in the queue, so they always reach the tray before it takes a slot.
	for i in UpgradeDesk.CARDS.size():
		var earlier := _all_ids().slice(0, i)
		for need: String in UpgradeDesk.CARDS[i].get("needs", []) + UpgradeDesk.CARDS[i].get("waits", []):
			assert_array(earlier).override_failure_message("%s needs %s, which is not before it" % [UpgradeDesk.CARDS[i].id, need]) \
					.contains([need])


func test_every_card_has_its_own_id_a_title_a_body_and_a_positive_price_unless_it_only_counts_farms() -> void:
	var ids := _all_ids()
	for card: Dictionary in UpgradeDesk.CARDS:
		assert_int(ids.count(card.id)).override_failure_message("%s is not unique" % card.id).is_equal(1)
		assert_str(card.title).is_not_empty()
		assert_str(card.body).is_not_empty()
		if card.id in ["home_review", "survey_drone", UpgradeDesk.LAUNCH_CARD, UpgradeDesk.GALAXY_CARD] + FINALE:  # Free: the farms are only counted; the drone came with the rocket; the launch and the galaxy are paperwork; the finale is correspondence.
			assert_int(card.price).is_equal(0)
			continue
		assert_int(card.price).override_failure_message(card.id).is_greater(0)


func test_cards_are_paid_in_coins_unless_marked_findings() -> void:
	for card: Dictionary in UpgradeDesk.CARDS:
		assert_array(["coins", "findings", "stock"]).contains([card.get("currency", "coins")])
	assert_str(UpgradeDesk.card_data("junior_associate").get("currency", "coins")).is_equal("coins")
	assert_str(UpgradeDesk.card_data("window_targets").get("currency")).is_equal("findings")
	assert_int(UpgradeDesk.card_data("projector").price).is_equal(75)


func test_stage_two_cards_are_paid_in_findings_the_farm_in_coins_and_the_farms_big_steps_in_units() -> void:
	for id: String in ["chute_control", "farm_terminal", "farm_readout", "mini_thinning", "micro_samples", "mini_station"]:
		assert_str(UpgradeDesk.card_data(id).get("currency", "coins")).override_failure_message(id).is_equal("findings")
	assert_str(UpgradeDesk.card_data("family_farm").get("currency", "coins")).is_equal("coins")
	for id: String in ["seasonal_workforce", "golden_cabbage", "mechanisation"]:
		assert_str(UpgradeDesk.card_data(id).get("currency", "coins")).override_failure_message(id).is_equal("stock")


func test_the_farm_terminal_is_the_cheapest_findings_card_of_stage_two_after_the_chute_lever_so_it_comes_next() -> void:
	var terminal: int = UpgradeDesk.card_data("farm_terminal").price
	assert_int(UpgradeDesk.card_data("chute_control").price).is_less(terminal)
	for card: Dictionary in _stage_two_findings_cards():
		if card.id not in ["chute_control", "farm_terminal"]:
			assert_int(card.price).override_failure_message(card.id).is_greater_equal(terminal)


## Stage 2's cards paid in Findings: those waiting on the family farm, directly or through another
## stage 2 card (chapter 2's last card ends the stage, so nothing past it counts).
func _stage_two_findings_cards() -> Array[Dictionary]:
	var stage := {"family_farm": true}
	var grew := true
	while grew:
		grew = false
		for card: Dictionary in UpgradeDesk.CARDS:
			if card.id != "consolidation" and not stage.has(card.id) \
					and card.get("needs", []).any(func(id: String) -> bool: return stage.has(id)):
				stage[card.id] = true
				grew = true
	var found: Array[Dictionary] = []
	for card: Dictionary in UpgradeDesk.CARDS:
		if stage.has(card.id) and card.get("currency") == "findings":
			found.append(card)
	return found


func test_every_findings_card_of_stage_two_costs_at_least_the_stage_two_minimum() -> void:
	var cards := _stage_two_findings_cards()
	assert_bool(cards.any(func(c: Dictionary) -> bool: return c.id == "chute_control")).is_true()
	for card: Dictionary in cards:
		assert_int(card.price).override_failure_message(card.id).is_greater_equal(UpgradeDesk.STAGE_TWO_FINDINGS_MIN)


func _farm_card_bill(findings: int) -> Dictionary:
	var save := SaveGame.new()
	save.findings = findings
	return UpgradeDesk.costs(UpgradeDesk.card_data(UpgradeDesk.FARM_CARD), save)


func test_the_family_farm_also_takes_half_the_findings_banked_when_stamped() -> void:
	assert_dict(_farm_card_bill(904)).is_equal({coins = 1600, findings = 452})
	assert_dict(_farm_card_bill(1000)).is_equal({coins = 1600, findings = 500})
	assert_dict(_farm_card_bill(901)).is_equal({coins = 1600, findings = 450})  # Rounded down.
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data(UpgradeDesk.FARM_CARD))).is_equal({coins = 1600})  # As printed: the fee prints apart (fee_line).


func test_the_farms_fee_is_at_least_100_findings_so_a_poorer_archive_cannot_stamp_it() -> void:
	assert_int(_farm_card_bill(150).findings).is_equal(100)
	assert_int(_farm_card_bill(0).findings).is_equal(100)
	var save := SaveGame.new()
	save.coins = 1600
	save.findings = 100
	var card := UpgradeDesk.card_data(UpgradeDesk.FARM_CARD)
	assert_bool(UpgradeDesk.affords(save, UpgradeDesk.costs(card, save))).is_true()
	save.findings = 99
	assert_bool(UpgradeDesk.affords(save, UpgradeDesk.costs(card, save))).is_false()


func test_no_card_but_the_family_farm_charges_a_fee() -> void:
	var save := SaveGame.new()
	save.findings = 5000
	for card: Dictionary in UpgradeDesk.CARDS:
		if card.id != UpgradeDesk.FARM_CARD:
			assert_dict(UpgradeDesk.costs(card, save)).override_failure_message(card.id).is_equal(UpgradeDesk.costs(card))
			assert_str(UpgradeDesk.fee_line(card, save)).override_failure_message(card.id).is_empty()


func test_the_farm_card_prints_its_fee_short_as_half_the_findings_and_its_paper_explains_it_with_todays_amount() -> void:
	var save := SaveGame.new()
	save.findings = 904
	var farm := UpgradeDesk.card_data(UpgradeDesk.FARM_CARD)
	for locale: String in GameLocales.all():
		TranslationServer.set_locale(locale)
		var line := UpgradeDesk.fee_line(farm, save)
		assert_str(line).override_failure_message(locale).contains("¶").contains("50").contains("%")
		assert_bool(line.contains("452") or line.contains("%%") or line.length() > 10).override_failure_message(locale + ": " + line).is_false()
		var note := UpgradeDesk.fee_note(farm, save)
		assert_str(note).override_failure_message(locale).contains("50").contains("%").contains("¶452")
		assert_bool(note.contains("%%") or note == UpgradeDesk.FARM_FEE_NOTE).override_failure_message(locale + ": " + note).is_false()
		assert_str(UpgradeDesk.fee_note(UpgradeDesk.card_data("radio"), save)).is_empty()
	TranslationServer.set_locale("en")


func test_hovering_the_farm_card_ends_its_paper_with_the_fee_explained() -> void:
	var save := _all_stamped_but(["family_farm", "golden_lamp"])
	save.supply_warning = true
	save.tray_unlocked = true
	save.findings = 904
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	var farm: UpgradeCard = desk._offered.filter(func(card: UpgradeCard) -> bool: return card.id == UpgradeDesk.FARM_CARD).front()
	desk._on_card_hover(farm, true, false)
	assert_str(desk.get_node("Note/Center/Paper")._note).is_equal(UpgradeDesk.fee_note(UpgradeDesk.card_data(UpgradeDesk.FARM_CARD), save))
	var other: UpgradeCard = desk._offered.filter(func(card: UpgradeCard) -> bool: return card.id != UpgradeDesk.FARM_CARD).front()
	desk._on_card_hover(other, true, false)
	assert_str(desk.get_node("Note/Center/Paper")._note).is_empty()


func test_chapter_ones_full_archive_after_the_farms_fee_pays_for_at_most_three_of_the_findings_cards_the_farm_deals() -> void:
	var save := SaveGame.new()
	save.findings = SaveGame.DESK_LIMITS[&"findings"]
	var left := save.findings - UpgradeDesk.farm_fee(save)
	var prices: Array[int] = []
	for card: Dictionary in UpgradeDesk.CARDS:
		if card.get("currency") == "findings" and card.get("needs", []).has("family_farm"):
			prices.append(int(card.price))
	prices.sort()
	assert_int(prices.size()).is_greater_equal(4)
	assert_int(prices[0] + prices[1]).is_less_equal(left)  # The lever and the terminal come at once.
	assert_int(prices[0] + prices[1] + prices[2] + prices[3]).is_greater(left)


func test_stamping_the_family_farm_takes_its_fee_and_logs_the_findings_paid() -> void:
	var save := _warned()
	save.tray_unlocked = true
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	var card: UpgradeCard = desk._offered.filter(func(c: UpgradeCard) -> bool: return c.id == UpgradeDesk.FARM_CARD).front()
	save.coins = 1600
	save.findings = 904
	desk._on_press = card
	desk._bottom_out()
	assert_bool(save.stamped.has(UpgradeDesk.FARM_CARD)).is_true()
	assert_array([save.coins, save.findings]).is_equal([0, 452])
	var paid := save.playtest_log.filter(func(e: Dictionary) -> bool: return e.kind == "card" and e.id == UpgradeDesk.FARM_CARD)
	assert_array(paid.map(func(e: Dictionary) -> Array: return [e.currency, e.price])).is_equal([["coins", 1600], ["findings", 452]])


func test_the_first_farm_hand_costs_more_cabbages_than_the_off_site_locker_holds_and_fits_the_corridor_overflow() -> void:
	var price: int = UpgradeDesk.card_data("seasonal_workforce").price
	assert_int(price).is_greater(Projector.cap_at("stock_100"))
	assert_int(price).is_less_equal(Projector.cap_at("stock_125") - 12)  # A full mat's units on top can't pay.
	assert_int(price).is_less(UpgradeDesk.card_data("golden_cabbage").price)  # Before the golden card, which waits for it.


func test_research_directives_are_paid_in_findings_and_titled_research() -> void:
	for card: Dictionary in UpgradeDesk.CARDS:
		if card.get("research", false):
			assert_str(card.get("currency", "coins")).is_equal("findings")
			assert_str(card.title).starts_with("RESEARCH: ")


func test_the_ledger_is_a_findings_card_but_not_research() -> void:
	var ledger := UpgradeDesk.card_data("stats_ledger")

	assert_str(ledger.get("currency", "coins")).is_equal("findings")
	assert_bool(ledger.get("research", false)).is_false()


func test_retired_and_unknown_cards_have_no_entry() -> void:
	for id in ["regional_billboard", "bulk_procurement", "hire_associate", "no_such_card"]:
		assert_dict(UpgradeDesk.card_data(id)).is_empty()


func test_the_price_slate_card_unlocks_the_slate() -> void:
	var save := SaveGame.new()
	UpgradeDesk.apply("price_slate", save)
	assert_bool(save.slate_unlocked).is_true()


func test_desk_space_lets_the_chute_keep_one_more_unit_on_the_mat() -> void:
	var save := SaveGame.new()
	UpgradeDesk.apply("desk_space", save)
	assert_int(save.desk_capacity).is_equal(2)


func test_the_junior_associate_hires_one_hand_but_never_takes_hands_away() -> void:
	var save := SaveGame.new()
	UpgradeDesk.apply("junior_associate", save)
	assert_int(save.hands).is_equal(1)

	save.hands = 3
	UpgradeDesk.apply("junior_associate", save)
	assert_int(save.hands).is_equal(3)


func test_the_meter_and_the_posters_raise_marketing_and_stack_multiplicatively() -> void:
	var save := SaveGame.new()
	save.marketing = 1.25
	UpgradeDesk.apply("acceptance_meter", save)
	UpgradeDesk.apply("street_posters", save)
	assert_float(save.marketing).is_equal_approx(1.25 * 1.2 * 1.5, 0.0001)


func test_the_time_and_motion_study_halves_the_hands_interval() -> void:
	var save := SaveGame.new()
	UpgradeDesk.apply("performance_review", save)
	assert_float(save.associate_interval).is_equal_approx(4.0, 0.0001)


func test_the_coin_recovery_card_docks_one_robot_and_the_lab_card_hires_one_lab_hand() -> void:
	var save := SaveGame.new()
	UpgradeDesk.apply("coin_collector", save)
	UpgradeDesk.apply("research_assistant", save)
	assert_int(save.vacuums).is_equal(1)
	assert_int(save.research_hands).is_equal(1)

	save.vacuums = 2
	UpgradeDesk.apply("coin_collector", save)
	assert_int(save.vacuums).is_equal(2)


func test_buying_the_family_farm_after_the_shock_starts_the_wholesalers_squeeze_for_good() -> void:
	var save := SaveGame.new()
	save.supply_shock = true
	save.stamped.append("family_farm")
	UpgradeDesk.apply("family_farm", save)
	assert_bool(SupplyConsole.squeezing(save)).is_true()


func test_stamping_every_card_once_adds_up_to_the_listed_effects_and_nothing_else() -> void:
	var save := SaveGame.new()
	var interval := save.associate_interval
	for card: Dictionary in UpgradeDesk.CARDS:
		UpgradeDesk.apply(card.id, save)

	assert_bool(save.slate_unlocked).is_true()
	assert_int(save.desk_capacity).is_equal(3)  # desk_space and the mat allowance: one each
	assert_int(save.pack_size).is_equal(SaveGame.new().pack_size)
	assert_int(save.hands).is_equal(1)
	assert_float(save.marketing).is_equal_approx(1.2 * 1.5 * UpgradeDesk.TAX_FREE, 0.0001)  # The meter, the posters, no taxes.
	assert_float(save.associate_interval).is_equal_approx(interval * 0.5, 0.0001)
	assert_int(save.research_hands).is_equal(1)
	assert_int(save.farm_hands).is_equal(1)
	assert_int(save.farm_tractors).is_equal(1)
	assert_float(save.own_sale).is_equal_approx(1.2, 0.0001)
	assert_float(save.own_lab).is_equal_approx(1.2, 0.0001)
	assert_int(save.coins).is_equal(0)
	assert_int(save.findings).is_equal(0)


func test_migrating_an_old_save_restores_the_hand_the_meter_bonus_the_pack_and_caps_the_price() -> void:
	var old := SaveGame.new()
	old.stamped = PackedStringArray(["price_slate", "junior_associate", "acceptance_meter", "bulk_procurement"])
	old.sale_price = 999
	UpgradeDesk.migrate(old)

	assert_int(old.hands).is_equal(1)
	assert_float(old.marketing).is_equal_approx(1.2, 0.0001)
	assert_array(Array(old.tree_bought)).contains(["pack_1"])
	assert_int(old.sale_price).is_equal(PriceSlate.max_price(1.2))
	assert_int(old.migration).is_equal(SaveGame.MIGRATION)


func test_a_save_that_filed_the_street_memo_at_double_keeps_only_a_quarter_more_once() -> void:
	var old := SaveGame.new()
	old.migration = 12
	old.milestones = PackedStringArray(["units_25", "units_10000"])
	old.marketing = 1.25 * 2.0 * 3.0  # units_25, the old x2 and some slogans.
	old.sale_price = 999
	UpgradeDesk.migrate(old)
	assert_float(old.marketing).is_equal_approx(1.25 * 1.25 * 3.0, 0.0001)
	assert_int(old.sale_price).is_equal(PriceSlate.max_price(old.marketing))  # The chalk follows the street down.
	UpgradeDesk.migrate(old)
	assert_float(old.marketing).is_equal_approx(1.25 * 1.25 * 3.0, 0.0001)
	var never := SaveGame.new()
	never.migration = 12
	never.marketing = 3.0
	UpgradeDesk.migrate(never)
	assert_float(never.marketing).is_equal_approx(3.0, 0.0001)  # Not filed yet: nothing to take back.


func test_the_migration_takes_the_street_memo_to_the_bonus_it_pays_today() -> void:
	var memo: Dictionary = preload("res://entities/milestone/milestone_memo.gd").MEMOS.filter(func(m: Dictionary) -> bool: return m.id == UpgradeDesk.MEMO_STREET)[0]
	assert_float(float(memo.mul)).is_equal_approx(UpgradeDesk.MEMO_NOW, 0.0001)


func test_migration_runs_only_once() -> void:
	var old := SaveGame.new()
	old.stamped = PackedStringArray(["acceptance_meter", "bulk_procurement"])
	UpgradeDesk.migrate(old)
	UpgradeDesk.migrate(old)

	assert_float(old.marketing).is_equal_approx(1.2, 0.0001)
	assert_int(old.tree_bought.size()).is_equal(1)


func test_a_meter_stamp_the_log_shows_already_paid_out_gets_no_second_bonus() -> void:
	var logged := SaveGame.new()
	logged.stamped = PackedStringArray(["acceptance_meter"])
	logged.playtest_log.append(logged.log_entry(10, "session"))
	logged.marketing = 1.2
	logged.playtest_log.append(logged.log_entry(20, "card", "acceptance_meter", 40, "coins"))
	UpgradeDesk.migrate(logged)

	assert_float(logged.marketing).is_equal_approx(1.2, 0.0001)


func test_a_logged_meter_stamp_that_left_marketing_flat_still_counts_as_unpaid() -> void:
	var save := SaveGame.new()
	save.playtest_log.append(save.log_entry(10, "session"))
	save.playtest_log.append(save.log_entry(20, "card", "acceptance_meter", 40, "coins"))

	assert_bool(UpgradeDesk.meter_logged(save.playtest_log)).is_false()


func test_migration_leaves_a_price_under_the_cap_alone() -> void:
	var save := SaveGame.new()
	save.sale_price = 5
	UpgradeDesk.migrate(save)
	assert_int(save.sale_price).is_equal(5)


func test_the_spike_shows_a_few_some_or_many_sheets_under_the_top_paper() -> void:
	assert_array([1, 2, 4, 5, 11, 12, 40].map(UpgradeDesk.sheets_under)).is_equal([0, 2, 2, 5, 5, 10, 10])


func test_the_spike_stack_mesh_is_built_once_per_sheet_count_and_none_for_zero() -> void:
	assert_object(UpgradeDesk.stack_mesh(0)).is_null()
	assert_object(UpgradeDesk.stack_mesh(5)).is_same(UpgradeDesk.stack_mesh(5))


func test_the_approved_list_on_the_spike_shows_the_newest_card_first_and_skips_retired_ones() -> void:
	var save := SaveGame.new()
	save.stamped.append("price_slate")
	save.stamped.append("retired_card")
	save.stamped.append("radio")
	assert_array(UpgradeDesk.approved_newest_first(save)).is_equal(["radio", "price_slate"])


func test_the_supply_shock_switches_the_standing_order_off_and_the_player_may_switch_it_back_on() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["auto_procurement"])
	UpgradeDesk.start_warning(save)
	assert_bool(save.auto_buy).is_true()
	UpgradeDesk.start_shock(save)
	assert_bool(save.auto_buy).is_false()
	save.auto_buy = true
	UpgradeDesk.migrate(save)
	assert_bool(save.auto_buy).is_true()


func test_a_shock_before_the_standing_order_is_stamped_leaves_it_on_for_when_it_is() -> void:
	var save := SaveGame.new()
	UpgradeDesk.start_warning(save)
	UpgradeDesk.start_shock(save)
	assert_bool(save.auto_buy).is_true()


func test_the_mat_allowance_card_waits_for_desk_space() -> void:
	assert_array(UpgradeDesk.card_data("mat_allowance").needs).contains(["desk_space", "coin_collector"])


func test_making_room_never_pushes_out_the_card_in_the_players_hand() -> void:
	var save := _all_stamped_but(["family_farm", "golden_lamp", "mat_allowance", "stats_ledger", "spoilage_memo", "lab_priority", "hand_schedule"])
	save.tray_unlocked = true
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	var held := desk._offered[-1]
	held._held = true  # Picked up, mid-drag.
	held.set_process(false)  # No camera here for the hand to follow.
	var gone := desk._offered[-2]

	desk._make_room()

	assert_array(desk._offered).contains([held])
	assert_array(desk._offered).not_contains([gone])  # The next card back sinks out instead.


func test_the_tray_never_shows_more_cards_than_offered_however_many_are_open() -> void:
	var save := _all_stamped_but(["family_farm", "golden_lamp", "mat_allowance", "stats_ledger", "spoilage_memo", "lab_priority", "hand_schedule"])
	save.tray_unlocked = true
	assert_int(_next(save.stamped, UpgradeDesk.CARDS.size(), save).size()).is_greater(UpgradeDesk.OFFERED)
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	assert_int(desk._offered.size()).is_equal(UpgradeDesk.OFFERED)

	desk._deal(false)

	assert_int(desk._offered.size()).is_equal(UpgradeDesk.OFFERED)


func test_a_stamped_cards_slot_goes_to_the_farm_card_once_the_warning_is_ready() -> void:
	var save := _all_stamped_but(["family_farm", "golden_lamp", "mat_allowance", "stats_ledger"])
	save.tray_unlocked = true
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	desk._shock_in = INF  # Only the stamp may start the warning here.
	var stamped := desk._offered[0]
	var kept := _ids(desk._offered).slice(1)
	assert_bool(UpgradeDesk.Events.warning_ready(save)).is_true()
	# What the press does on a stamp (_bottom_out), then the card has been shown long enough.
	save.stamped.append(stamped.id)
	desk._offered.erase(stamped)
	desk._leaving = stamped
	desk._shown = UpgradeDesk.SHOW_TIME

	desk._process(0.0)

	assert_bool(save.supply_warning).is_true()
	assert_array(_ids(desk._offered)).is_equal(kept + ["family_farm"])


func test_every_sales_event_has_a_desk_card() -> void:
	for id: String in ["golden_lamp", "catch_combo", "window_targets"]:
		assert_dict(UpgradeDesk.card_data(id)).override_failure_message("card " + id).is_not_empty()


func _ids(cards: Array[UpgradeCard]) -> Array:
	return cards.map(func(card: UpgradeCard) -> String: return card.id)


func _all_stamped_but(ids: Array) -> SaveGame:
	var save := SaveGame.new()
	for card: Dictionary in UpgradeDesk.CARDS:
		if card.id not in ids:
			save.stamped.append(card.id)
	return save


func test_a_double_click_right_after_dropping_a_card_stamps_it_free_only_in_a_debug_build() -> void:
	assert_bool(UpgradeDesk.debug_free(true, 0.3)).is_true()
	assert_bool(UpgradeDesk.debug_free(true, UpgradeDesk.DEBUG_DOUBLE + 0.5)).is_false()
	assert_bool(UpgradeDesk.debug_free(false, 0.3)).is_false()


func test_a_save_that_bought_grace_period_as_a_timer_gets_its_new_half_kept_on_a_miss() -> void:
	var save := SaveGame.new()
	save.tree_bought.append("combo_window")
	UpgradeDesk.migrate(save)
	assert_float(save.miss_keep).is_equal(0.5)


func test_a_save_that_bought_frictionless_handling_as_weightless_keeps_its_new_light_carry() -> void:
	var save := SaveGame.new()
	save.tree_bought.append("free_carry")
	save.carry_weight = 0.0
	UpgradeDesk.migrate(save)
	assert_float(save.carry_weight).is_equal_approx(0.4, 0.0001)


func _farmed(first_harvest: float, seconds: float) -> SaveGame:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["family_farm"])
	save.farm_first_harvest = first_harvest
	save.farm_seconds = seconds
	return save


func test_the_chute_lever_then_the_farm_terminal_are_dealt_right_after_the_farm_is_bought() -> void:
	assert_array(_next([], UpgradeDesk.CARDS.size())).not_contains(["farm_terminal"])
	# Every card up to the farm stamped, no harvest yet: the lever, then the terminal, are next in the row.
	var save := _farmed(-1.0, 0.0)
	for card: Dictionary in UpgradeDesk.CARDS:
		save.stamped.append(card.id)
		if card.id == "family_farm":
			break
	assert_array(_next(save.stamped, 2, save)).is_equal(["chute_control", "farm_terminal"])


func test_the_workforce_waits_for_off_site_storage_and_green_thumb_and_the_golden_card_wait_for_the_workforce() -> void:
	assert_array(_next(["family_farm"], UpgradeDesk.CARDS.size())).not_contains(["seasonal_workforce", "green_thumb"])
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["family_farm", "farm_terminal", "chute_control"])
	save.tree_bought = PackedStringArray(["storage_1"])
	# The lever alone is not enough: without off-site storage the store never holds the hand's 110.
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["seasonal_workforce", "green_thumb"])
	save.stamped.append("offsite_storage")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["seasonal_workforce"])
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["green_thumb", "golden_cabbage"])
	save.stamped.append("seasonal_workforce")  # GREEN THUMB and the golden card come after the first farm hand.
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["green_thumb", "golden_cabbage"])
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["mechanisation"])
	save.overripe = true  # The rot alone deals nothing.
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["mechanisation"])
	save.overripe = false
	save.stamped.append("golden_cabbage")  # Dealt right after the golden card, before the rot starts.
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["mechanisation"])


func test_no_upgrade_card_waits_on_a_timer() -> void:
	for card: Dictionary in UpgradeDesk.CARDS:
		assert_bool(card.has("after_harvest")).override_failure_message("%s waits on farm time" % card.id).is_false()
		if card.has("event"):
			assert_array(UpgradeDesk.UNTIMED_EVENTS).override_failure_message("%s waits on the event %s" % [card.id, card.event]) 					.contains([card.event])
	assert_array(UpgradeDesk.UNTIMED_EVENTS).is_equal(["supply_warning", "promotion", "invest_in_growth", "no_more_sellers", "bigger_armies_memo"])
	# The promotions start on a stamp alone, never on a flag a clock could set.
	assert_bool(UpgradeDesk.Events.EVENTS.promotion.has("flag")).is_false()
	assert_bool(UpgradeDesk.Events.EVENTS.invest_in_growth.has("flag")).is_false()


func test_the_farm_telemetry_card_is_dealt_once_the_farm_is_bought_before_any_harvest() -> void:
	var save := _farmed(-1.0, 0.0)
	save.stamped.append("farm_terminal")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["farm_readout"])


func test_the_standing_seed_order_is_dealt_with_mechanisation_once_the_golden_card_is_stamped_and_is_paid_in_units_the_annex_holds() -> void:
	var save := _all_stamped_but(["standing_seed_order", "mechanisation", "golden_cabbage", "consolidation"])
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["standing_seed_order"])
	save.stamped.append("golden_cabbage")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["mechanisation", "standing_seed_order"])
	var card := UpgradeDesk.card_data("standing_seed_order")
	assert_str(card.currency).is_equal("stock")
	assert_int(card.price).is_less(Projector.cap_at("storage_2"))  # Below the cap: a full store still has the mat's units on top.


func test_green_thumb_costs_1000_coins_and_70_cabbages_that_fit_the_stock_room() -> void:
	var bill := UpgradeDesk.costs(UpgradeDesk.card_data("green_thumb"))
	assert_dict(bill).is_equal({coins = 1000, stock = 70})
	assert_int(bill.stock).is_less_equal(Projector.cap_at("storage_1"))


func test_the_golden_card_waits_for_the_workforce_not_a_projector_node_and_costs_more_than_the_stock_room_holds() -> void:
	var save := _all_stamped_but(["golden_cabbage", "seasonal_workforce"])
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["golden_cabbage"])
	save.stamped.append("seasonal_workforce")  # No storage node bought: the card alone deals it.
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["golden_cabbage"])
	# The workforce's 110 took CORRIDOR OVERFLOW: by then the store holds the golden card's units.
	assert_int(UpgradeDesk.card_data("golden_cabbage").price).is_less_equal(Projector.cap_at("stock_125"))
	assert_int(UpgradeDesk.card_data("seasonal_workforce").price).is_greater(Projector.cap_at("stock_100"))
	var stock_room := Projector.cap_at("storage_1")
	var annex := Projector.cap_at("storage_2")
	for id: String in ["golden_cabbage", "mechanisation"]:
		assert_int(UpgradeDesk.card_data(id).price).override_failure_message(id).is_greater(stock_room)
		assert_int(UpgradeDesk.card_data(id).price).override_failure_message(id).is_less_equal(annex)


func test_the_overripe_event_starts_a_minute_of_farm_time_after_the_golden_card() -> void:
	var save := SaveGame.new()
	save.farm_seconds = 500.0
	assert_bool(UpgradeDesk.Events.overripe_due(save)).is_false()
	UpgradeDesk.apply("golden_cabbage", save)
	assert_float(save.golden_at).is_equal(500.0)
	save.farm_seconds = 559.0
	assert_bool(UpgradeDesk.Events.overripe_due(save)).is_false()
	save.farm_seconds = 560.0
	assert_bool(UpgradeDesk.Events.overripe_due(save)).is_true()
	save.overripe = true
	assert_bool(UpgradeDesk.Events.overripe_due(save)).is_false()
	assert_bool(UpgradeDesk.Events.due("overripe", save)).is_true()


func test_a_save_with_the_golden_card_but_no_clock_gets_the_overripe_event_a_minute_after_loading() -> void:
	var old := SaveGame.new()
	old.stamped = PackedStringArray(["golden_cabbage"])
	old.farm_seconds = 900.0
	UpgradeDesk.migrate(old)
	assert_float(old.golden_at).is_equal(900.0)


func test_an_old_save_that_stamped_mechanisation_before_the_rot_keeps_it_and_its_tractor() -> void:
	var old := SaveGame.new()
	old.stamped = PackedStringArray(["family_farm", "farm_terminal", "mechanisation"])
	old.farm_tractors = 1
	UpgradeDesk.migrate(old)
	assert_bool(old.stamped.has("mechanisation")).is_true()
	assert_int(old.farm_tractors).is_equal(1)
	assert_array(_next(old.stamped, UpgradeDesk.CARDS.size(), old)).not_contains(["mechanisation"])


func test_paying_in_cabbages_takes_golden_ones_at_a_third_of_their_share_of_the_store() -> void:
	var save := SaveGame.new()
	save.stock = 150
	save.golden_stock = 12
	UpgradeDesk.pay(save, "stock", 120)  # 8 % golden: a third of that, 3.2 of the 120, rounds to 3.
	assert_int(save.stock).is_equal(30)
	assert_int(save.golden_stock).is_equal(9)
	UpgradeDesk.pay(save, "stock", 25)  # The plain ones run out: golden ones pay the rest.
	assert_int(save.golden_stock).is_equal(5)


func test_a_store_paid_down_bill_after_bill_does_not_end_up_mostly_golden() -> void:
	var save := SaveGame.new()
	save.stock = 100000
	save.golden_stock = 10000
	for i in 1000:  # Bills of 2,000, each refilled by a harvest a tenth golden: it settles near 30 %.
		UpgradeDesk.pay(save, "stock", 2000)
		save.stock += 2000
		save.golden_stock += 200
	assert_float(float(save.golden_stock) / save.stock).is_between(0.25, 0.32)


func test_an_old_save_more_than_a_quarter_golden_turns_the_excess_plain_once() -> void:
	var old := SaveGame.new()
	old.migration = 17
	old.storage_cap = 120000
	old.stock = 56388
	old.golden_stock = 24173
	UpgradeDesk.migrate(old)
	assert_int(old.stock).is_equal(56388)
	assert_int(old.golden_stock).is_equal(14097)
	old.golden_stock = 30000  # Migrated once: never again.
	UpgradeDesk.migrate(old)
	assert_int(old.golden_stock).is_equal(30000)


func test_units_on_the_mat_cannot_pay_a_card_only_the_ones_still_in_the_store() -> void:
	var save := SaveGame.new()
	save.stock = 62
	assert_int(UpgradeDesk.spendable(save, "stock", Vector2i(3, 0))).is_equal(59)
	assert_int(UpgradeDesk.spendable(save, "coins", Vector2i(3, 0))).is_equal(int(save.coins))


func test_paying_in_units_leaves_the_mat_its_units_and_their_gold() -> void:
	var save := SaveGame.new()
	save.stock = 10  # 3 on the mat (1 golden), 7 in the store (2 golden).
	save.golden_stock = 3
	UpgradeDesk.pay(save, "stock", 7, Vector2i(3, 1))
	assert_int(save.stock).is_equal(3)
	assert_int(save.golden_stock).is_equal(1)


func test_only_stock_units_still_in_stock_count_as_out_of_the_chute() -> void:
	var save := SaveGame.new()
	var plain: Cabbage = auto_free(Cabbage.new())
	var gold: Cabbage = auto_free(Cabbage.new())
	gold.golden = true
	var tiny: Cabbage = auto_free(Cabbage.new())
	tiny.mini = true
	var sold: Cabbage = auto_free(Cabbage.new())
	sold.leave_stock(save)
	assert_that(UpgradeDesk.units_out([plain, gold, tiny, sold])).is_equal(Vector2i(2, 1))


func test_no_card_is_dealt_before_the_dropping_tray_has_landed() -> void:
	var save := SaveGame.new()
	save.coins = UpgradeDesk.TRAY_COINS
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)

	desk._process(0.0)

	assert_bool(save.tray_unlocked).is_true()
	assert_array(_ids(desk._offered)).is_empty()


func test_the_consolidation_card_waits_for_the_golden_card_even_on_an_old_save_with_mechanisation() -> void:
	var save := _all_stamped_but(["golden_cabbage", "consolidation"])
	assert_bool(UpgradeDesk.share_reached(UpgradeDesk.card_data("consolidation"), save)).is_false()
	save.stamped.append("golden_cabbage")
	assert_bool(UpgradeDesk.share_reached(UpgradeDesk.card_data("consolidation"), save)).is_true()


func test_the_workforce_card_sends_one_farm_hand_and_mechanisation_one_tractor_never_fewer() -> void:
	var save := SaveGame.new()
	UpgradeDesk.apply("seasonal_workforce", save)
	UpgradeDesk.apply("mechanisation", save)
	assert_int(save.farm_hands).is_equal(1)
	assert_int(save.farm_tractors).is_equal(1)
	save.farm_hands = 3
	UpgradeDesk.apply("seasonal_workforce", save)
	assert_int(save.farm_hands).is_equal(3)


func test_an_old_save_with_the_farm_hand_and_tractor_gets_their_cards_and_workers() -> void:
	var old := SaveGame.new()
	old.migration = 3
	old.stamped = PackedStringArray(["family_farm"])
	old.farm_bought = PackedStringArray(["seed_contract", "farm_hand", "tractor"])
	UpgradeDesk.migrate(old)
	UpgradeDesk.migrate(old)
	assert_int(old.stamped.count("seasonal_workforce")).is_equal(1)
	assert_int(old.stamped.count("mechanisation")).is_equal(1)
	assert_int(old.farm_hands).is_equal(1)
	assert_int(old.farm_tractors).is_equal(1)
	assert_bool(old.farm_bought.has("seed_contract")).is_true()


func test_an_old_save_with_only_the_farm_hand_gets_no_tractor() -> void:
	var old := SaveGame.new()
	old.migration = 3
	old.farm_bought = PackedStringArray(["farm_hand"])
	UpgradeDesk.migrate(old)
	assert_bool(old.stamped.has("mechanisation")).is_false()
	assert_int(old.farm_tractors).is_equal(0)


func test_the_chute_lever_is_dealt_with_the_farm_and_paid_in_findings() -> void:
	assert_array(_next(THROUGH_QA, 10)).not_contains(["chute_control"])
	assert_array(_next(["family_farm"], UpgradeDesk.CARDS.size())).contains(["chute_control"])
	assert_str(UpgradeDesk.card_data("chute_control").currency).is_equal("findings")


func test_every_card_paid_in_cabbages_waits_for_the_chute_lever_and_the_lever_is_not_paid_in_cabbages() -> void:
	# Only units in storage pay a card in cabbages, and an open chute keeps emptying storage onto the mat.
	assert_bool(UpgradeDesk.costs(UpgradeDesk.card_data("chute_control")).has("stock")).is_false()
	for card: Dictionary in UpgradeDesk.CARDS:
		if not UpgradeDesk.costs(card).has("stock"):  # Paid in units, alone or with other currencies.
			continue
		var reached := {}
		var open: Array = card.get("needs", []).duplicate()
		while not open.is_empty():
			var id: String = open.pop_back()
			if not reached.has(id):
				reached[id] = true
				open.append_array(UpgradeDesk.card_data(id).get("needs", []))
		assert_bool(reached.has("chute_control")).override_failure_message(card.id).is_true()


func test_no_card_paid_in_cabbages_is_dealt_before_storage_for_its_price_can_be_bought() -> void:
	# Only the cards it needs or waits for (and theirs) are sure to be stamped when it can be: they alone
	# must unlock enough of the storage chain, or the tray can freeze on a card nobody can pay.
	for card: Dictionary in UpgradeDesk.CARDS:
		if not UpgradeDesk.costs(card).has("stock"):
			continue
		var stamped := {}
		var open: Array = card.get("needs", []) + card.get("waits", [])
		while not open.is_empty():
			var id: String = open.pop_back()
			stamped[id] = true
			open.append_array(UpgradeDesk.card_data(id).get("needs", []) + UpgradeDesk.card_data(id).get("waits", []))
		var cap := SaveGame.new().storage_cap
		for node: Dictionary in Projector.NODES:  # The storage chain, in order: it stops at the first lock.
			if not node.get("add", {}).has("storage_cap"):
				continue
			if [node.get("lock", ""), node.get("research", "")].any(func(lock: String) -> bool: return lock != "" and not stamped.has(lock)):
				break
			cap = Projector.cap_at(node.id)
		assert_int(UpgradeDesk.costs(card).stock).override_failure_message("%s costs more cabbages than storage can reach" % card.id) \
				.is_less_equal(cap)


class MemoSpy extends Node:
	var posted: Array[Dictionary] = []

	func post(m: Dictionary) -> void:
		posted.append(m)


func _desk_with_spy(save: SaveGame) -> Array:
	SaveManager.save = save
	var memo: MemoSpy = auto_free(MemoSpy.new())
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	desk.memo = memo
	add_child(desk)
	return [desk, memo]


func _file_new(desk: UpgradeDesk, id: String) -> void:
	SaveManager.save.stamped.append(id)
	var card := UpgradeCard.create(UpgradeDesk.card_data(id))
	desk.add_child(card)
	desk._count_spiked(card)
	desk._file(card)


func test_the_first_card_ever_filed_posts_one_memo_that_the_spike_holds_every_approval_and_the_pile_hops() -> void:
	var save := SaveGame.new()
	var made := _desk_with_spy(save)
	var desk: UpgradeDesk = made[0]
	var memo: MemoSpy = made[1]

	_file_new(desk, "price_slate")

	assert_array(memo.posted).is_equal([UpgradeDesk.SPIKE_MEMO])
	assert_bool(desk._riffling.is_running()).is_true()  # Every landing hops the pile.
	_file_new(desk, "radio")
	assert_int(memo.posted.size()).is_equal(1)
	assert_bool(desk._riffling.is_running()).is_true()


func test_a_loaded_save_with_approved_cards_never_posts_the_spike_memo_again() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["price_slate"])
	var memo: MemoSpy = _desk_with_spy(save)[1]
	assert_array(memo.posted).is_empty()


func test_an_old_save_with_off_site_storage_but_no_chute_lever_is_still_dealt_the_lever() -> void:
	var old := SaveGame.new()
	old.stamped = PackedStringArray(["family_farm", "offsite_storage"])
	old.tree_bought = PackedStringArray(["storage_1"])
	UpgradeDesk.migrate(old)
	assert_array(UpgradeDesk.next_cards(old.stamped, UpgradeDesk.OFFERED, old)).contains(["chute_control"])


func test_an_old_save_with_the_first_three_bin_rebates_gets_five_dollars_a_rotten_unit() -> void:
	var old := SaveGame.new()
	old.tree_bought = PackedStringArray(["bin_mouth", "bin_rebate", "bin_rebate_2", "bin_rebate_3"])
	UpgradeDesk.migrate(old)
	assert_int(old.bin_coins).is_equal(5)


func test_off_site_storage_is_dealt_without_the_stock_room_and_costs_1000_coins_and_60_cabbages() -> void:
	var save := _all_stamped_but(["offsite_storage"])  # No projector node bought.
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["offsite_storage"])
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("offsite_storage"))).is_equal({coins = 1000, stock = 60})


func test_the_farm_terminal_is_dealt_before_off_site_storage() -> void:
	var save := _all_stamped_but(["family_farm", "chute_control", "farm_terminal", "offsite_storage"])
	save.stamped.append("family_farm")
	save.stamped.append("chute_control")
	var queue := _next(save.stamped, UpgradeDesk.CARDS.size(), save)
	assert_int(queue.find("farm_terminal")).is_less(queue.find("offsite_storage"))


func test_off_site_storages_cabbages_fit_only_once_the_stock_room_is_bought() -> void:
	var stock: int = UpgradeDesk.costs(UpgradeDesk.card_data("offsite_storage")).stock
	assert_int(stock).is_greater(Projector.cap_at(Projector.node_data("storage_1").parent))
	assert_int(stock).is_less_equal(Projector.cap_at("storage_1"))


func test_the_storage_past_the_stock_room_shows_but_waits_for_off_site_storage() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector"])
	save.tree_bought = PackedStringArray(["stock_40", "stock_50", "storage_1"])
	assert_bool(Projector.is_shown("stock_100", save)).is_true()
	assert_str(Projector.locked_by("stock_100", save)).is_equal("offsite_storage")
	save.stamped.append("offsite_storage")
	assert_str(Projector.locked_by("stock_100", save)).is_empty()


func test_an_old_save_past_the_stock_room_gets_off_site_storage_stamped() -> void:
	var old := SaveGame.new()
	old.tree_bought = PackedStringArray(["pack_1", "storage_1", "storage_2"])
	UpgradeDesk.migrate(old)
	assert_bool(old.stamped.has("offsite_storage")).is_true()


func test_a_loaded_save_never_holds_more_stock_than_storage_allows() -> void:
	var old := SaveGame.new()
	old.stock = 500
	UpgradeDesk.migrate(old)
	assert_int(old.stock).is_equal(old.storage_cap)
	assert_int(UpgradeDesk.clamp_stock(12, 20)).is_equal(12)


func test_the_chute_lever_comes_with_the_family_farm_and_off_site_storage_after_the_lever() -> void:
	var save := _all_stamped_but(["offsite_storage", "chute_control", "family_farm"])
	save.tree_bought = PackedStringArray(["pack_1", "storage_1"])
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["offsite_storage", "chute_control"])
	save.stamped.append("family_farm")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["chute_control"])
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["offsite_storage"])
	save.stamped.append("chute_control")
	assert_str(_next(save.stamped, UpgradeDesk.CARDS.size(), save)[0]).is_equal("offsite_storage")


func test_an_old_save_that_stamped_off_site_storage_before_the_farm_keeps_it() -> void:
	var old := SaveGame.new()
	old.stamped = PackedStringArray(["offsite_storage"])
	old.tree_bought = PackedStringArray(["pack_1", "storage_1"])
	UpgradeDesk.migrate(old)
	assert_bool(old.stamped.has("offsite_storage")).is_true()


## Chapter 2's cards (the mini cards aside: they need optional stage-1 cards).
const CHAPTER_2 := ["family_farm", "offsite_storage", "chute_control", "farm_terminal", "farm_readout", "green_thumb",
	"seasonal_workforce", "golden_cabbage", "mechanisation", "standing_seed_order"]


func test_chapter_twos_last_card_can_be_stamped_only_once_every_other_chapter_two_card_is() -> void:
	# Its needs and waits, and their needs, reach every chapter-2 card: none can be left unstamped when it is stamped.
	var card := UpgradeDesk.card_data("consolidation")
	var reached := {}
	var open: Array = card.needs + card.waits
	while not open.is_empty():
		var id: String = open.pop_back()
		reached[id] = true
		open.append_array(UpgradeDesk.card_data(id).get("needs", []))
	for id: String in CHAPTER_2:
		assert_bool(reached.has(id)).override_failure_message(id).is_true()
	for id: String in card.needs:
		var missing := _all_stamped_but([id, "consolidation"])
		assert_array(_next(missing.stamped, UpgradeDesk.CARDS.size())).override_failure_message(id).not_contains(["consolidation"])
	for id: String in card.waits:  # Dealt, but the press refuses it.
		var missing := _all_stamped_but([id, "consolidation"])
		assert_array(_next(missing.stamped, UpgradeDesk.CARDS.size(), missing)).override_failure_message(id).contains(["consolidation"])
		assert_bool(UpgradeDesk.share_reached(card, missing)).override_failure_message(id).is_false()
	var save := _all_stamped_but(["consolidation", "mini_thinning", "micro_samples", "mini_station"])
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size())).contains(["consolidation"])
	assert_bool(UpgradeDesk.share_reached(card, save)).is_true()


func test_chapter_twos_last_card_shows_up_beside_the_last_farm_forms_and_prints_the_first_one_still_to_approve() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var save := _all_stamped_but(["golden_cabbage", "mechanisation", "standing_seed_order", "consolidation", "own_sales", "own_research"])
	assert_array(_next(save.stamped, UpgradeDesk.OFFERED, save)).is_equal(["golden_cabbage", "consolidation"])
	var card := UpgradeDesk.card_data("consolidation")
	assert_str(UpgradeDesk.share_wait(card, save)).is_equal("APPROVE FIRST: PILOT SCHEME: PREMIUM CABBAGES +2")
	save.stamped.append("golden_cabbage")  # Its two farm forms come in beside it.
	assert_array(_next(save.stamped, UpgradeDesk.OFFERED, save)).is_equal(["mechanisation", "standing_seed_order", "consolidation"])
	save.stamped.append_array(["mechanisation"])
	assert_str(UpgradeDesk.share_wait(card, save)).is_equal("APPROVE FIRST: STANDING SEED ORDER")
	TranslationServer.set_locale("de")
	assert_str(UpgradeDesk.share_wait(card, save)).starts_with("ZUERST GENEHMIGEN: ")
	TranslationServer.set_locale(locale)
	save.stamped.append("standing_seed_order")
	assert_str(UpgradeDesk.share_wait(card, save)).is_empty()
	assert_bool(UpgradeDesk.share_reached(card, save)).is_true()


func test_chapter_twos_last_card_costs_more_cabbages_than_the_regional_depot_holds_and_fits_the_aircraft_hangar() -> void:
	var card := UpgradeDesk.card_data("consolidation")
	assert_str(card.currency).is_equal("stock")
	assert_int(card.price).is_greater(Projector.cap_at(Projector.node_data("stock_2000").parent))
	# A harvest only goes in whole, and the mat's cabbages can't pay: a hangar one hand harvest short
	# of full, with a full mat, still pays it (else the chapter never ends).
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["green_thumb"])
	save.farm_bought = PackedStringArray(["irrigation"])
	save.hand_yield = 3.0  # GREEN THUMB with EMPLOYEE OF THE MONTH
	var room := Projector.cap_at("stock_2000") - FarmScreen.harvest_yield(save, true) - Projector.MAT_MAX
	assert_int(card.price).is_less_equal(room)


func test_nothing_waits_on_the_golden_age_card_but_gold_standard_and_its_own_chain() -> void:
	# DECLARE A GOLDEN AGE is the last of its line: no card, farm node or event needs it, and no projector
	# node but GOLD STANDARD (optional, it only extends the Golden Age to golden cabbages) and the first
	# of its own optional chain (REVALUATION, then PROLONGED PROSPERITY and BOOM CYCLE).
	for card: Dictionary in UpgradeDesk.CARDS:
		assert_array(card.get("needs", [])).override_failure_message(card.id).not_contains(["golden_lamp"])
	for node: Dictionary in Projector.NODES + FarmTree.NODES:
		if not node.id in [SaleWindow.GOLD_AGE, "lamp_mult"]:
			assert_array(node.get("needs", [])).override_failure_message(node.id).not_contains(["golden_lamp"])
		for key: String in ["lock", "research", "after", "parent"]:
			assert_str(str(node.get(key, ""))).override_failure_message(node.id).is_not_equal("golden_lamp")
	for event: String in UpgradeDesk.Events.EVENTS:
		assert_str(str(UpgradeDesk.Events.EVENTS[event].get("card", ""))).override_failure_message(event).is_not_equal("golden_lamp")


func test_chapter_twos_last_card_is_the_dearest_card_paid_in_units_up_to_it() -> void:
	for card: Dictionary in UpgradeDesk.CARDS.slice(0, _all_ids().find("consolidation")):  # Chapter 3's world map card costs more.
		if card.get("currency") == "stock":
			assert_int(card.price).override_failure_message(card.id).is_less(UpgradeDesk.card_data("consolidation").price)


func test_stamping_chapter_twos_last_card_starts_the_invest_in_growth_event_and_chapter_3() -> void:
	var save := _all_stamped_but(["consolidation"])
	assert_bool(UpgradeDesk.Events.due("invest_in_growth", save)).is_false()
	assert_bool(UpgradeDesk.Events.chapter_3(save)).is_false()
	save.stamped.append("consolidation")
	assert_bool(UpgradeDesk.Events.due("invest_in_growth", save)).is_true()
	assert_bool(UpgradeDesk.Events.chapter_3(save)).is_true()


func test_the_promotion_deals_both_managerial_cards_once_mechanisation_is_stamped() -> void:
	var save := _all_stamped_but(["mechanisation", "standing_seed_order", "own_sales", "own_research", "consolidation"])
	assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["own_sales", "own_research"])
	save.stamped.append("mechanisation")
	assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save).slice(0, 2)).is_equal(["own_sales", "own_research"])
	for id: String in ["own_sales", "own_research"]:
		assert_str(UpgradeDesk.card_data(id).event).is_equal("promotion")


func test_sold_by_a_manager_costs_1500_coins_and_150_cabbages_and_researched_by_a_manager_800_findings_and_150_cabbages() -> void:
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("own_sales"))).is_equal({coins = 1500, stock = 150})
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("own_research"))).is_equal({findings = 800, stock = 150})


func test_the_golden_hand_clearances_are_dealt_after_their_manager_cards_and_cost_cabbages_on_top() -> void:
	var save := _all_stamped_but(["own_sales", "own_research", Associate.GOLD_SALE, Associate.GOLD_LAB])
	var queue := _next(save.stamped, UpgradeDesk.CARDS.size(), save)
	assert_array(queue).not_contains([Associate.GOLD_SALE, Associate.GOLD_LAB])
	save.stamped.append("own_sales")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains([Associate.GOLD_SALE]).not_contains([Associate.GOLD_LAB])
	save.stamped.append("own_research")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains([Associate.GOLD_SALE, Associate.GOLD_LAB])
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data(Associate.GOLD_SALE))).is_equal({coins = 7000, stock = 400})
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data(Associate.GOLD_LAB))).is_equal({findings = 1500, stock = 400})


func test_consolidation_is_dealt_and_stamped_without_the_golden_hand_clearances_and_they_come_after_it() -> void:
	var save := _all_stamped_but(["consolidation", Associate.GOLD_SALE, Associate.GOLD_LAB])
	assert_array(_next(save.stamped, UpgradeDesk.OFFERED, save)).is_equal(["consolidation", Associate.GOLD_SALE, Associate.GOLD_LAB])
	assert_bool(UpgradeDesk.share_reached(UpgradeDesk.card_data("consolidation"), save)).is_true()


func test_an_old_save_that_bought_a_golden_hand_node_keeps_it_as_a_stamped_card() -> void:
	var old := SaveGame.new()
	old.tree_bought = PackedStringArray(["gold_sale_1", Associate.GOLD_SALE, Associate.GOLD_LAB])
	UpgradeDesk.migrate(old)
	assert_array(old.tree_bought).contains_exactly(["gold_sale_1"])
	assert_array(old.stamped).contains([Associate.GOLD_SALE, Associate.GOLD_LAB])
	assert_bool(Associate.takes_golden(old, false) and Associate.takes_golden(old, true)).is_true()


func test_the_managerial_cards_raise_the_players_own_sales_and_research_by_a_fifth() -> void:
	var save := SaveGame.new()
	UpgradeDesk.apply("own_sales", save)
	assert_float(save.own_sale).is_equal_approx(1.2, 0.0001)
	assert_float(save.own_lab).is_equal(1.0)
	UpgradeDesk.apply("own_research", save)
	assert_float(save.own_lab).is_equal_approx(1.2, 0.0001)


func test_chapter_twos_last_card_costs_1900_cabbages_4000_findings_and_20000_coins_at_once() -> void:
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("consolidation"))).is_equal({coins = 20000, findings = 4000, stock = 1900})
	# A card in one currency costs just that.
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("projector"))).is_equal({coins = 75})
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("street_posters"))).is_equal({findings = 10})


func test_a_card_in_several_currencies_is_affordable_only_when_every_one_is_covered_units_from_the_store() -> void:
	var bill := UpgradeDesk.costs(UpgradeDesk.card_data("consolidation"))
	var save := SaveGame.new()
	save.stock = 1900
	save.findings = 4000
	save.coins = 20000
	assert_bool(UpgradeDesk.affords(save, bill)).is_true()
	assert_bool(UpgradeDesk.affords(save, bill, Vector2i(1, 0))).override_failure_message("one unit on the mat").is_false()
	for short: String in ["coins", "findings", "stock"]:
		var poorer := save.duplicate() as SaveGame
		poorer.set(short, int(poorer.get(short)) - 1)
		assert_bool(UpgradeDesk.affords(poorer, bill)).override_failure_message(short).is_false()


func test_the_press_refuses_a_card_in_several_currencies_one_short_and_pays_them_all_at_once_when_covered() -> void:
	var save := _all_stamped_but(["consolidation"])
	save.tray_unlocked = true
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	save.storage_cap = Projector.cap_at("stock_2000")
	save.stock = 1950  # After loading: the desk's migrate clamps stock to storage.
	save.findings = 4100
	save.coins = 19999
	var card := desk._offered[0]
	assert_str(card.id).is_equal("consolidation")
	desk._on_press = card

	desk._bottom_out()  # A coin short: refused, nothing paid.

	assert_bool(save.stamped.has("consolidation")).is_false()
	assert_array([save.stock, save.findings, save.coins]).is_equal([1950, 4100, 19999])
	save.coins = 20100
	desk._bottom_out()

	assert_bool(save.stamped.has("consolidation")).is_true()
	assert_array([save.stock, save.findings, save.coins]).is_equal([50, 100, 100])


## A desk with a tray of affordable forms (cards dealt after the slate and the radio, coins to spare).
func _progress_desk() -> UpgradeDesk:
	var save := SaveGame.new()
	save.tray_unlocked = true
	save.stamped = PackedStringArray(["price_slate", "radio"])
	save.coins = 1000000
	save.findings = 1000000
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	desk.set_process(false)
	return desk


func _tick(desk: UpgradeDesk, seconds: float) -> void:
	for i in roundi(seconds / 0.5):
		desk._tick_progress(SaveManager.save, 0.5)


func test_a_form_left_affordable_on_the_desk_for_five_minutes_warns_that_progress_is_required() -> void:
	var desk := _progress_desk()
	_tick(desk, UpgradeDesk.Events.PROGRESS_AFTER - 1.0)
	assert_bool(SaveManager.save.progress_warned).is_false()
	_tick(desk, 1.0)
	assert_bool(SaveManager.save.progress_warned).is_true()


## Plays `seconds` through the desk's own frame (_process), as the game does, in ordinary uneven
## frames (a 0.1 s one, then 1/60 s ones), never a frame past it.
func _play(desk: UpgradeDesk, seconds: float) -> void:
	var played := 0.0
	var i := 0
	while true:
		var frame := 0.1 if i % 4 == 0 else 1.0 / 60.0
		if played + frame > seconds + 0.0001:
			break
		desk._process(frame)
		played += frame
		i += 1


func test_the_five_minutes_run_while_the_player_plays() -> void:
	var desk := _progress_desk()
	_play(desk, 60.0)
	assert_float(SaveManager.save.progress_wait).is_equal_approx(60.0, 0.5)
	_play(desk, UpgradeDesk.Events.PROGRESS_AFTER - 61.0)
	assert_bool(SaveManager.save.progress_warned).is_false()  # Not a second early...
	_play(desk, 1.5)
	assert_bool(SaveManager.save.progress_warned).is_true()  # ...nor late.


func test_the_five_minutes_stand_still_while_a_boss_report_is_up_or_the_menu_is_open() -> void:
	var menu: Control = auto_free(Control.new())
	menu.name = "InGameMenu"
	menu.visible = false
	add_child(menu)
	var desk := _progress_desk()
	var report_was := BossReport.up
	_play(desk, 30.0)
	var wait := SaveManager.save.progress_wait
	assert_float(wait).is_greater(0.0)

	BossReport.up = true
	_play(desk, 60.0)
	BossReport.up = report_was
	assert_float(SaveManager.save.progress_wait).is_equal(wait)

	menu.visible = true
	_play(desk, 60.0)
	assert_float(SaveManager.save.progress_wait).is_equal(wait)

	menu.visible = false
	_play(desk, 30.0)
	assert_float(SaveManager.save.progress_wait).is_greater(wait)


func test_approving_any_form_on_the_desk_restarts_the_five_minutes() -> void:
	var desk := _progress_desk()
	_tick(desk, 200.0)
	SaveManager.save.stamped.append("desk_space")
	_tick(desk, 200.0)
	assert_bool(SaveManager.save.progress_warned).is_false()
	assert_float(SaveManager.save.progress_wait).is_less(200.0)


func test_the_progress_clock_does_not_run_while_no_form_on_the_desk_is_affordable() -> void:
	var desk := _progress_desk()
	SaveManager.save.coins = 0
	SaveManager.save.findings = 0
	_tick(desk, 600.0)
	assert_float(SaveManager.save.progress_wait).is_equal(0.0)
	assert_bool(SaveManager.save.progress_warned).is_false()


func test_no_progress_warning_after_the_chapters_last_form() -> void:
	var desk := _progress_desk()
	SaveManager.save.stamped.append(UpgradeDesk.Events.EVENTS.invest_in_growth.card)
	_tick(desk, 600.0)
	assert_bool(SaveManager.save.progress_warned).is_false()


func test_the_warning_changes_nothing_but_the_paperwork() -> void:
	var desk := _progress_desk()
	var save := SaveManager.save
	var skip := ["progress_wait", "progress_warned", "playtest_log"]
	var was := {}
	for property in save.get_property_list():
		if property.usage & PROPERTY_USAGE_STORAGE and property.name not in skip:
			was[property.name] = str(save.get(property.name))
	_tick(desk, UpgradeDesk.Events.PROGRESS_AFTER + 30.0)
	assert_bool(save.progress_warned).is_true()
	for field: String in was:
		assert_str(str(save.get(field))).override_failure_message(field).is_equal(was[field])


func test_the_reminder_slip_appears_on_the_tray_once_the_progress_warning_is_signed() -> void:
	var desk := _progress_desk()
	_tick(desk, UpgradeDesk.Events.PROGRESS_AFTER + 1.0)
	desk._process(1.0)
	assert_bool(desk._slip.visible).is_false()  # Warned, but the note is still up, unsigned.

	SaveManager.save.reports.append("progress_required")
	desk._process(1.0)
	assert_bool(desk._slip.visible).is_true()


func test_a_save_that_already_signed_the_warning_shows_the_slip_on_load() -> void:
	var save := SaveGame.new()
	save.tray_unlocked = true
	save.progress_warned = true
	save.reports = PackedStringArray(["welcome", "progress_required"])
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	assert_bool(desk._slip.visible).is_true()


func test_a_desk_that_never_got_the_warning_has_no_slip() -> void:
	var desk := _progress_desk()
	desk._process(1.0)
	assert_bool(desk._slip.visible).is_false()
	assert_bool(UpgradeDesk.slip_shown(SaveGame.new())).is_false()


func test_the_reminder_slips_big_word_stays_inside_the_slip_in_every_language() -> void:
	var locale := TranslationServer.get_locale()
	var desk := _progress_desk()
	var word: FitLabel3D = desk.get_node("Tray/Slip/Word")
	var slip: Vector2 = (desk._slip.mesh as PlaneMesh).size
	for lang in GameLocales.all():
		TranslationServer.set_locale(lang)
		var px := word.size_for(tr(word.text))  # A long word shrinks to the slip (FitLabel3D).
		var drawn := UpgradeCard.TITLE_FONT.get_string_size(tr(word.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px) * word.pixel_size
		assert_float(drawn.x).override_failure_message("%s: %s is %.3f m at %d px on a %.3f m slip" % [lang, tr(word.text), drawn.x, px, UpgradeDesk.SLIP_BOX.x]).is_less_equal(UpgradeDesk.SLIP_BOX.x)
		# Capitals only: they stand within the font's ascent.
		assert_float(UpgradeCard.TITLE_FONT.get_ascent(px) * word.pixel_size).override_failure_message(lang).is_less_equal(UpgradeDesk.SLIP_BOX.y)
	TranslationServer.set_locale(locale)
	assert_float(UpgradeDesk.SLIP_BOX.x).is_less(slip.x)
	assert_float(UpgradeDesk.SLIP_BOX.y).is_less(slip.y)


func test_hovering_the_reminder_slip_opens_the_same_paper_as_a_form_does_explaining_that_every_form_must_be_approved_to_progress() -> void:
	var desk := _progress_desk()
	var hover: Interactable = desk.get_node("Tray/Slip/Hit/Interactable")
	var shape: CollisionShape3D = desk.get_node("Tray/Slip/Hit/Shape")
	assert_bool(hover.enabled).is_false()
	assert_bool(shape.disabled).is_true()

	SaveManager.save.reports.append("progress_required")
	desk._process(1.0)
	assert_bool(hover.enabled).is_true()
	assert_bool(shape.disabled).is_false()
	assert_str(hover.tooltip).is_empty()  # No hand tooltip: the form's own paper.
	hover.hovered.emit()
	var paper: PaperNote = desk.get_node("Note/Center/Paper")
	assert_str(paper._title).is_equal(tr("NOTICE"))
	assert_str(paper._form).is_equal(tr(UpgradeDesk.NOTICE.form))
	assert_bool(paper._bill.is_empty()).is_true()
	assert_str(UpgradeDesk.NOTICE.body).contains("Every form on this desk must be approved")
	assert_str(UpgradeDesk.NOTICE.body).contains("projector is optional")
	# Only a paper to read: nothing to press.
	assert_bool(hover.pressable).is_false()
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("de")
	for key: String in [UpgradeDesk.NOTICE.form, UpgradeDesk.NOTICE.title, UpgradeDesk.NOTICE.body]:
		assert_str(tr(key)).override_failure_message(key).is_not_equal(key)
	TranslationServer.set_locale(locale)


func test_the_pad_asks_for_a_form_until_the_first_form_is_ever_stamped() -> void:
	assert_int(UpgradeDesk.first_stamp_hint(false, true, false, false)).is_equal(UpgradeDesk.Hint.NUDGE)


func test_the_affordable_form_stops_nudging_while_the_hand_holds_something_but_the_pad_still_asks() -> void:
	assert_int(UpgradeDesk.first_stamp_hint(false, true, false, true)).is_equal(UpgradeDesk.Hint.PAD)


func test_the_stamp_asks_to_be_pressed_once_a_form_lies_on_the_pad() -> void:
	assert_int(UpgradeDesk.first_stamp_hint(false, true, true, false)).is_equal(UpgradeDesk.Hint.STAMP)
	assert_int(UpgradeDesk.first_stamp_hint(false, true, true, true)).is_equal(UpgradeDesk.Hint.STAMP)


func test_no_hint_shows_while_no_form_is_affordable() -> void:
	assert_int(UpgradeDesk.first_stamp_hint(false, false, false, false)).is_equal(UpgradeDesk.Hint.NONE)


func test_no_hint_shows_once_any_form_has_been_stamped() -> void:
	for on_pad: bool in [false, true]:
		for holding: bool in [false, true]:
			assert_int(UpgradeDesk.first_stamp_hint(true, true, on_pad, holding)).is_equal(UpgradeDesk.Hint.NONE)


## A fresh desk with the tray down and the price slate dealt, `coins` on the tally.
func _first_desk(coins: int) -> UpgradeDesk:
	var save := SaveGame.new()
	save.tray_unlocked = true
	save.coins = coins
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	desk.set_process(false)
	return desk


func test_a_fresh_desk_shows_the_ghost_form_on_the_pad_once_the_first_form_is_affordable() -> void:
	var desk := _first_desk(0)
	desk._hint(SaveManager.save)
	assert_bool(desk._ghost.visible).is_false()
	SaveManager.save.coins = UpgradeDesk.TRAY_COINS
	desk._hint(SaveManager.save)
	assert_bool(desk._ghost.visible).is_true()
	assert_bool(desk._tag.visible).is_false()


func test_a_form_on_the_pad_swaps_the_ghost_for_the_stamp_tag_and_taking_it_off_brings_the_ghost_back() -> void:
	var desk := _first_desk(UpgradeDesk.TRAY_COINS)
	var card := desk._offered[0]
	card.position = desk._pad()
	desk._on_dropped(card)
	assert_array([desk._ghost.visible, desk._tag.visible]).is_equal([false, true])
	card.position = desk._slot(0)
	desk._on_dropped(card)
	assert_array([desk._ghost.visible, desk._tag.visible]).is_equal([true, false])


func test_the_first_stamp_hides_the_hint_for_good() -> void:
	var desk := _first_desk(UpgradeDesk.TRAY_COINS)
	desk._on_press = desk._offered[0]
	desk._hint(SaveManager.save)
	desk._bottom_out()
	assert_array([desk._ghost.visible, desk._tag.visible, desk._hinting]).is_equal([false, false, false])


func test_a_loaded_save_with_a_stamped_form_never_looks_at_the_hint() -> void:
	var save := SaveGame.new()
	save.tray_unlocked = true
	save.coins = 1000
	save.stamped = PackedStringArray(["price_slate"])
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	assert_array([desk._hinting, desk._ghost.visible, desk._tag.visible]).is_equal([false, false, false])


func test_the_ghost_form_draws_its_outline_on_from_nothing_the_moment_it_appears() -> void:
	var desk := _first_desk(UpgradeDesk.TRAY_COINS)
	var ink := desk._ghost.mesh.surface_get_material(0) as ShaderMaterial
	ink.set_shader_parameter(&"draw", 1.0)
	desk._hint(SaveManager.save)
	assert_float(ink.get_shader_parameter(&"draw")).is_equal(0.0)
	_step(UpgradeDesk.GHOST_DRAW)
	assert_float(ink.get_shader_parameter(&"draw")).is_equal(1.0)


func test_the_nudged_form_lifts_and_slides_toward_the_pad_then_settles_back() -> void:
	var desk := _first_desk(UpgradeDesk.TRAY_COINS)
	var card := desk._offered[0]
	var toward := desk._pad() - card.position
	card.nudge(toward)
	card._lifting.custom_step(UpgradeCard.NUDGE_OUT)
	var look: Node3D = card.get_node("Look")
	assert_float(look.position.y).is_greater(UpgradeCard.HOVER_LIFT)
	assert_float(Vector2(look.position.x, look.position.z).dot(Vector2(toward.x, toward.z))).is_greater(0.0)
	card._lifting.custom_step(UpgradeCard.NUDGE_OUT + UpgradeCard.NUDGE_STEP * 4.0)
	assert_vector(look.position).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.001)


func test_a_form_leaving_hover_in_the_tray_never_sinks_below_its_rest_into_the_tray() -> void:
	var desk := _first_desk(UpgradeDesk.TRAY_COINS)
	var card := desk._offered[0]
	var look: Node3D = card.get_node("Look")
	card.lift(true)
	card._lifting.custom_step(UpgradeCard.HOVER_TIME + 0.01)
	assert_float(look.position.y).is_equal_approx(UpgradeCard.HOVER_LIFT, 0.0001)
	card.lift(false)
	var lowest := look.position.y
	for i in 40:
		card._lifting.custom_step(UpgradeCard.HOVER_TIME / 30.0)
		lowest = minf(lowest, look.position.y)
	assert_float(lowest).is_greater_equal(-0.00001)
	assert_float(look.position.y).is_equal_approx(0.0, 0.0001)


func test_the_spiked_stack_leaving_hover_never_sinks_below_its_rest() -> void:
	var desk := _first_desk(UpgradeDesk.TRAY_COINS)
	if desk._top == null:  # A paper on the spike, so its top paper settles too.
		var card := UpgradeCard.create(UpgradeDesk.CARDS[0])
		desk.add_child(card)
		card.position = desk._spike_spot(UpgradeDesk.sheets_under(desk._spiked))
		desk._land(card)
	desk._riffle(true)
	desk._riffling.custom_step(UpgradeDesk.RIFFLE_TIME + 0.01)
	desk._riffle(false)
	var top_rest := desk._spike_spot(UpgradeDesk.sheets_under(desk._spiked)).y
	var lowest := desk._stack.position.y
	var top_lowest := desk._top.position.y - top_rest
	for i in 40:
		desk._riffling.custom_step(UpgradeDesk.RIFFLE_TIME / 30.0)
		lowest = minf(lowest, desk._stack.position.y)
		top_lowest = minf(top_lowest, desk._top.position.y - top_rest)
	assert_float(lowest).is_greater_equal(-0.00001)
	assert_float(top_lowest).override_failure_message("top paper").is_greater_equal(-0.00001)


func test_the_stamp_tag_tells_the_player_to_pull_the_handle() -> void:
	var desk := _first_desk(UpgradeDesk.TRAY_COINS)
	assert_str((desk._tag as Label3D).text).is_equal("PULL TO STAMP")


func test_the_stamp_tag_stays_on_a_16_by_9_screen_in_every_language() -> void:
	# 16:9 is the narrowest view (FramedCamera keeps that width on narrower screens). The tag is a
	# billboard and the world camera has no yaw, so its text runs along world X.
	var state := (load("res://worlds/MainStoryWorld.tscn") as PackedScene).get_state()
	var view := Transform3D.IDENTITY
	var fov := 0.0
	for n in state.get_node_count():
		if state.get_node_name(n) == "Camera3D":
			for p in state.get_node_property_count(n):
				match state.get_node_property_name(n, p):
					"transform": view = state.get_node_property_value(n, p)
					"fov": fov = state.get_node_property_value(n, p)
	var half_width := tan(deg_to_rad(fov) / 2.0) * 16.0 / 9.0
	var desk := _first_desk(UpgradeDesk.TRAY_COINS)
	var tag := desk._tag as Label3D
	var was := TranslationServer.get_locale()
	for lang in GameLocales.all():
		TranslationServer.set_locale(lang)
		var width := (tag.font.get_string_size(TranslationServer.translate(tag.text), HORIZONTAL_ALIGNMENT_LEFT, -1,
				tag.font_size).x + tag.outline_size) * tag.pixel_size
		var right := tag.global_position.x - width * (tag.horizontal_alignment / 2.0) + width
		for x in [right - width, right]:
			var seen := view.affine_inverse() * Vector3(x, tag.global_position.y, tag.global_position.z)
			assert_float(absf(seen.x / -seen.z)).override_failure_message("%s tag edge off screen" % lang).is_less(half_width)
	TranslationServer.set_locale(was)


const CHAPTER_3 := ["market_intelligence", "cash_holding", "big_ideas", "archive_capacity", "map_readout", "condense", "structured_farm", "negotiation", "research_light", "bribery", "home_review", "war_mode", "world_map", "no_taxes", "sea_lanes", "route_planning", "unit_charge", "bigger_armies", "tactics", "unit_senior", "ops_review_1", "unit_pult", "retreat", "ops_review_2", "unit_courier", "stars", "annexed_grid", "farm_shortcut", "coin_merge", "token_merge", "chute_panel"]
## Chapter 3's main line as it is dealt: stamping each entry's first list (in that order) leaves its second on offer.
const CHAPTER_3_DEALS := [[[], ["market_intelligence"]], [["market_intelligence"], ["cash_holding", "big_ideas", "archive_capacity"]],
		[["cash_holding", "big_ideas", "archive_capacity"], ["condense", "structured_farm"]], [["condense"], ["structured_farm", "negotiation"]],
		[["structured_farm", "negotiation"], ["bribery", "home_review"]], [["bribery", "home_review"], ["war_mode"]],
		[["war_mode"], ["world_map"]], [["world_map"], ["no_taxes"]], [["no_taxes"], ["sea_lanes", "stars"]], [["sea_lanes", "stars"], []]]
## Its optional cards, beside the chain: nothing waits for them.
const CHAPTER_3_OPTIONAL := ["map_readout", "research_light", "annexed_grid", "farm_shortcut", "coin_merge", "token_merge", "chute_panel"]
## The operations reviews: beside the war line, each before the unit card past it (Projector.GATE_CARDS).
const CHAPTER_3_REVIEWS := ["ops_review_1", "ops_review_2"]
## The war line, beside the main line from the first law on, one card after the other; stars waits for it.
const CHAPTER_3_WAR := ["route_planning", "unit_charge", "tactics", "unit_senior", "unit_pult", "retreat", "unit_courier"]
## The war line's card dealt by the boss's paper.
const WAR_EVENT_CARD := "bigger_armies"


func test_the_market_intelligence_card_comes_only_after_chapter_twos_last_card_and_first_in_the_tray() -> void:
	var save := _all_stamped_but(["consolidation"] + CHAPTER_3)
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(CHAPTER_3)
	save.stamped.append("consolidation")
	assert_str(_next(save.stamped, UpgradeDesk.OFFERED, save)[0]).is_equal("market_intelligence")
	var card := UpgradeDesk.card_data("market_intelligence")
	assert_str(card.event).is_equal("invest_in_growth")  # Dealt by the promotion paper's event.
	assert_dict(UpgradeDesk.costs(card)).is_equal({findings = 1500})


func test_a_card_that_needs_five_farms_cannot_be_stamped_with_four() -> void:
	var bill := UpgradeDesk.costs({id = "x", price = 10, farms = 5})
	assert_dict(bill).is_equal({farms = 5, coins = 10})
	var save := SaveGame.new()
	save.coins = 10
	save.farms_owned = PackedStringArray(["K-1", "K-2", "K-3", "K-4"])
	assert_bool(UpgradeDesk.affords(save, bill)).is_false()
	save.farms_owned.append("K-5")
	assert_bool(UpgradeDesk.affords(save, bill)).is_true()
	save.coins = 9  # The farms alone do not pay its price.
	assert_bool(UpgradeDesk.affords(save, bill)).is_false()


func test_the_press_refuses_the_stars_card_one_farm_short_and_stamping_it_takes_the_price_but_no_farm() -> void:
	var save := _all_stamped_but(["stars"])
	save.tray_unlocked = true
	var price: int = UpgradeDesk.card_data("stars").price
	var findings: int = UpgradeDesk.card_data("stars").also.findings
	save.coin_limit = price * 2
	save.coins = price + 100000
	save.findings_limit = findings * 2
	save.findings = findings + 50
	var stock: int = UpgradeDesk.card_data("stars").also.stock  # 65K cabbages too (user 2026-12-19).
	save.storage_cap = Projector.cap_at("stock_120000")  # The desk's load clamps stock to the store: DRAINED RESERVOIR holds it.
	save.stock = stock + 10
	for i in UpgradeDesk.Events.FARMS:
		save.farms_owned.append("F-%d" % i)
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	var card := desk._offered[0]
	assert_str(card.id).is_equal("stars")  # Dealt with every farm owned.
	desk._on_press = card
	save.farms_owned.remove_at(0)  # One lost again (nothing does that in play): the press still counts them.

	desk._bottom_out()  # 23 farms: refused, nothing paid.

	assert_bool(save.stamped.has("stars")).is_false()
	assert_int(save.coins).is_equal(price + 100000)
	save.farms_owned.append("F-last")
	desk._bottom_out()

	assert_bool(save.stamped.has("stars")).is_true()
	assert_int(save.coins).is_equal(100000)
	assert_int(save.findings).is_equal(50)
	assert_int(save.stock).is_equal(10)
	assert_int(save.farms_owned.size()).is_equal(UpgradeDesk.Events.FARMS)


func test_the_stars_card_needs_the_top_vault_step_and_under_half_the_full_archive_so_it_comes_after_everything_else() -> void:
	# Chapter 3 ends with everything bought (designer 2026-11-19): only the top TREASURY step holds the
	# coins, and saving most of the vault is the last lap. The Findings stay under half the archive:
	# the war line's last research empties it just before (tools/pace.py ch3, 2026-12-17).
	var top := SaveGame.new()
	UpgradeDesk.apply("cash_holding", top)
	UpgradeDesk.apply("archive_capacity", top)
	for node: Dictionary in Projector.NODES:
		if (node.get("add", {}).has("coin_limit") or node.get("add", {}).has("findings_limit")) and not _nuclear_node(node.id):
			UpgradeTree.apply_effect(node, top)
	var card := UpgradeDesk.card_data("stars")
	var below_top: int = top.coin_limit - int(Projector.node_data("coin_limit_5").add.coin_limit)
	assert_int(int(card.price)).is_greater(below_top).is_less_equal(top.coin_limit)  # $9M of $16M.
	assert_int(int(card.also.findings)).is_less_equal(roundi(top.findings_limit * 0.5))  # ¶400K of ¶900K.



func test_big_minds_is_dealt_with_the_cash_holding_card_and_costs_cabbages() -> void:
	var save := _all_stamped_but(CHAPTER_3)
	save.stamped.append("market_intelligence")
	assert_array(_next(save.stamped, UpgradeDesk.OFFERED, save)).contains(["cash_holding", "big_ideas"])
	save.stamped.append("big_ideas")  # Stamped first: the cash card stays on offer.
	assert_array(_next(save.stamped, UpgradeDesk.OFFERED, save)).contains(["cash_holding"])
	assert_str(UpgradeDesk.card_data("big_ideas").title).is_equal("BIG MINDS HAVE BIG IDEAS")
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("big_ideas"))).is_equal({stock = 800})


func test_the_world_map_card_needs_five_farms_its_cabbages_and_its_findings_and_nothing_else() -> void:
	var card := UpgradeDesk.card_data("world_map")
	var bill := UpgradeDesk.costs(card)
	assert_dict(bill).is_equal({farms = UpgradeDesk.Events.HOME_SELLERS, findings = 3000, stock = 13000})
	var save := SaveGame.new()
	save.findings = 3000
	save.farms_owned = PackedStringArray(["K-1", "K-2", "K-3", "K-4", "K-5"])
	save.storage_cap = 15000
	save.stock = 12999
	assert_bool(UpgradeDesk.affords(save, bill)).is_false()
	save.stock = 13000
	assert_bool(UpgradeDesk.affords(save, bill)).is_true()
	save.farms_owned.remove_at(0)  # The cabbages alone do not do it.
	assert_bool(UpgradeDesk.affords(save, bill)).is_false()


func test_the_world_map_cards_cabbages_fit_the_biggest_store_with_a_full_mat_of_condensed_cabbages_out() -> void:
	var biggest := SaveGame.new().storage_cap
	for node: Dictionary in Projector.NODES:
		if not _nuclear_node(node.id):  # Chapter 4's LEAD LINING comes long after.
			biggest += int(node.get("add", {}).get("storage_cap", 0))
	assert_int(biggest).is_equal(999999)
	# A full mat of eight cabbages holding 32 each cannot pay (UpgradeDesk.spendable).
	assert_int(Projector.MAT_MAX).is_equal(8)
	assert_int(int(UpgradeDesk.card_data("world_map").price) + Projector.MAT_MAX * 32).is_less_equal(biggest)


func test_stamping_the_world_map_card_takes_its_cabbages_and_findings_and_no_farm() -> void:
	var save := _all_stamped_but(["world_map", "stars"])
	save.farms_owned = PackedStringArray(["K-1", "K-2", "K-3", "K-4", "K-5"])
	save.storage_cap = 15000
	save.stock = 13500
	save.findings = 3100
	var bill := UpgradeDesk.costs(UpgradeDesk.card_data("world_map"))
	for paid_in: String in bill:
		UpgradeDesk.pay(save, paid_in, bill[paid_in])
	assert_int(save.stock).is_equal(500)
	assert_int(save.findings).is_equal(100)
	assert_int(save.farms_owned.size()).is_equal(5)


func test_the_annexed_grid_card_comes_after_operations_review_two_at_twenty_farms_and_opens_condense_five() -> void:
	var card := UpgradeDesk.card_data(Projector.GRID_CARD)
	assert_int(card.farms).is_equal(20)
	assert_array(card.needs).contains(["condense", "ops_review_2"])  # User 2026-12-19: only after REVIEW II.
	assert_array(UpgradeDesk.Events.DRY_LEFT).contains([Projector.GRID_CARD])  # A reward: nothing waits for it.
	var save := SaveGame.new()
	save.coin_limit = card.price * 2
	save.coins = card.price
	save.findings_limit = card.also.findings * 2
	save.findings = card.also.findings
	for i in 19:
		save.farms_owned.append("F-%d" % i)
	assert_bool(UpgradeDesk.affords(save, UpgradeDesk.costs(card))).is_false()
	save.farms_owned.append("F-19")
	assert_bool(UpgradeDesk.affords(save, UpgradeDesk.costs(card))).is_true()
	save.condense = 6  # After CONDENSE IV (REVIEW II's).
	UpgradeDesk.apply(Projector.GRID_CARD, save)
	assert_int(save.condense).is_equal(8)
	# It opens CONDENSE V (12) and VII to IX: 16, 24, 32.
	assert_array(Projector.node_data("condense_5").needs).is_equal([Projector.GRID_CARD])
	assert_str(Projector.node_data("condense_7").parent).is_equal("condense_5")
	assert_array(Projector.node_data("condense_7").needs).contains([Projector.GRID_CARD])
	assert_str(Projector.node_data("condense_8").parent).is_equal("condense_7")
	assert_str(Projector.node_data("condense_9").parent).is_equal("condense_8")


func test_stamping_condense_cabbages_makes_a_dropped_cabbage_hold_two() -> void:
	var save := SaveGame.new()
	assert_int(save.condense).is_equal(1)
	UpgradeDesk.apply("condense", save)
	assert_int(save.condense).is_equal(2)
	UpgradeDesk.apply("condense", save)  # Never more from the card itself.
	assert_int(save.condense).is_equal(2)


func test_a_condensed_cabbage_out_of_the_chute_counts_as_two_cabbages_that_cannot_pay_a_card() -> void:
	var dense: Cabbage = auto_free(Cabbage.new())
	dense.units = 2
	var gold: Cabbage = auto_free(Cabbage.new())
	gold.golden = true
	gold.units = 3
	assert_that(UpgradeDesk.units_out([dense, gold, auto_free(Cabbage.new())])).is_equal(Vector2i(6, 3))


func _home_farms(count: int) -> PackedStringArray:
	var out := PackedStringArray()
	for n in count:
		out.append("%s%d" % [UpgradeDesk.Events.HOME_PREFIX, n + 1])
	return out


func test_chapter_threes_main_line_deals_two_or_three_cards_at_once_wherever_the_story_allows() -> void:
	var at := _all_ids().find("consolidation")
	assert_array(_all_ids().slice(at + 1).filter(func(id: String) -> bool: return id not in NUCLEAR + ROCKET + [UpgradeDesk.LAUNCH_CARD] + SURVEY + FINALE and id not in [BanditCamp.CARD, Associate.GOLD_SALE, Associate.GOLD_LAB])).is_equal(CHAPTER_3)  # Every card after chapter 2's last one, in order (chapter 4's aside, and chapter 2's gold clearances listed after it).
	var chain := []
	for deal: Array in CHAPTER_3_DEALS:
		chain.append_array(deal[0])
	assert_array(chain + CHAPTER_3_OPTIONAL + CHAPTER_3_WAR + CHAPTER_3_REVIEWS + [WAR_EVENT_CARD]).contains_exactly_in_any_order(CHAPTER_3)
	# The opening card, the war card (the boss's paper) and the world map still come alone: story beats.
	assert_array(CHAPTER_3_DEALS.filter(func(deal: Array) -> bool: return deal[1].size() == 1).map(func(deal: Array) -> String: return deal[1][0])) \
			.is_equal(["market_intelligence", "war_mode", "world_map", "no_taxes"])
	var save := _all_stamped_but(chain)  # The optional cards and the war line out of the way.
	save.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SELLERS)
	for deal: Array in CHAPTER_3_DEALS:
		save.stamped.append_array(deal[0])
		assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).override_failure_message("after %s" % [deal[0]]).is_equal(deal[1])


func test_the_three_cards_after_market_intelligence_fill_the_tray_together_and_any_of_them_can_be_stamped_first() -> void:
	var save := _all_stamped_but(CHAPTER_3)
	save.stamped.append("market_intelligence")
	assert_array(_next(save.stamped, UpgradeDesk.OFFERED, save)).is_equal(["cash_holding", "big_ideas", "archive_capacity"])
	for id: String in ["cash_holding", "big_ideas", "archive_capacity"]:
		assert_array(UpgradeDesk.card_data(id).needs).override_failure_message(id).is_equal(["market_intelligence"])
		# Each is paid under the limits the desk starts with, so none has to wait for another.
		var bill := UpgradeDesk.costs(UpgradeDesk.card_data(id))
		assert_int(bill.get("coins", 0)).override_failure_message(id).is_less_equal(SaveGame.new().coin_limit)
		assert_int(bill.get("findings", 0)).override_failure_message(id).is_less_equal(SaveGame.new().findings_limit)


func test_the_holdings_indicator_is_requisitioned_after_the_map_arrives() -> void:
	var card := UpgradeDesk.card_data("map_readout")
	assert_str(card.title).is_equal("REQUISITION A HOLDINGS INDICATOR")
	assert_array(card.needs).is_equal(["market_intelligence"])  # The card that brings the map table.
	assert_bool(UpgradeDesk.timed(card)).is_false()
	var save := _all_stamped_but(CHAPTER_3)
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["map_readout"])
	save.stamped.append("market_intelligence")
	assert_bool(MapTable.unlocked(save)).is_true()
	# Open with the three cards, behind them in the queue: it takes the first slot one of them frees.
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["cash_holding", "big_ideas", "archive_capacity", "map_readout", "farm_shortcut"])
	save.stamped.append("big_ideas")
	assert_array(_next(save.stamped, UpgradeDesk.OFFERED, save)).is_equal(["cash_holding", "archive_capacity", "map_readout"])
	# A comfort: coins only, no farm, and within the purse the desk starts with.
	assert_dict(UpgradeDesk.costs(card)).is_equal({coins = int(card.price)})
	assert_int(card.price).is_less_equal(SaveGame.new().coin_limit)
	var stamped := SaveGame.new()
	UpgradeDesk.apply("map_readout", stamped)  # No number changes: the map table reads the stamp.
	assert_int(stamped.coin_limit).is_equal(SaveGame.new().coin_limit)


func test_an_old_save_already_at_the_map_table_keeps_its_holdings_indicator() -> void:
	var old := SaveGame.new()  # From before the tally was a card: it stood at the map table from the start.
	old.migration = 4
	old.stamped = PackedStringArray(["consolidation", "market_intelligence"])
	UpgradeDesk.migrate(old)
	UpgradeDesk.migrate(old)
	assert_int(Array(old.stamped).count("map_readout")).is_equal(1)
	var early := SaveGame.new()  # Not at the map table yet: the card comes like for anyone.
	early.migration = 4
	early.stamped = PackedStringArray(["consolidation"])
	UpgradeDesk.migrate(early)
	assert_bool(early.stamped.has("map_readout")).is_false()
	var fresh := SaveGame.new()  # A save of this build that has just stamped the map's card pays for its tally.
	fresh.migration = SaveGame.MIGRATION
	fresh.stamped = PackedStringArray(["consolidation", "market_intelligence"])
	UpgradeDesk.migrate(fresh)
	assert_bool(fresh.stamped.has("map_readout")).is_false()


func test_nothing_waits_on_the_holdings_indicator() -> void:
	assert_array(UpgradeDesk.Events.DRY_LEFT).contains(["map_readout"])
	for other: Dictionary in UpgradeDesk.CARDS:
		assert_bool(other.get("needs", []).has("map_readout")).override_failure_message(other.id + " waits for it").is_false()
	for node: Dictionary in Projector.NODES + FarmTree.NODES:
		assert_bool(node.get("needs", []).has("map_readout")).override_failure_message(node.id + " waits for it").is_false()
	# Left in the tray to the end, the chain still runs through beside it.
	var save := _all_stamped_but(CHAPTER_3)
	save.stamped.append_array(CHAPTER_3_WAR + CHAPTER_3_REVIEWS + [WAR_EVENT_CARD])  # The war line beside the chain, out of the way.
	save.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SELLERS)  # The war card's event.
	for deal: Array in CHAPTER_3_DEALS:
		for id: String in deal[0]:
			assert_array(_next(save.stamped, UpgradeDesk.OFFERED, save)).override_failure_message(id).contains([id])
			save.stamped.append(id)
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(CHAPTER_3_OPTIONAL)


func test_only_chapter_threes_first_card_the_war_card_and_the_workforce_card_are_dealt_by_an_event() -> void:
	for id: String in CHAPTER_3:
		var card := UpgradeDesk.card_data(id)
		assert_bool(card.has("event")).override_failure_message(id).is_equal(id in ["market_intelligence", "war_mode", WAR_EVENT_CARD])
		assert_bool(card.has("tree")).override_failure_message(id).is_false()


func test_the_stars_card_is_dealt_with_the_sea_lanes_once_the_first_law_is_stamped_and_stamped_only_after_the_war_line() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var save := _all_stamped_but(["no_taxes", "sea_lanes", "stars"])
	for i in UpgradeDesk.Events.FARMS:
		save.farms_owned.append("F-%d" % i)
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["no_taxes"])
	save.stamped.append("no_taxes")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["sea_lanes", "stars"])  # The sea lanes first in the queue.
	var stars := UpgradeDesk.card_data("stars")
	assert_bool(UpgradeDesk.share_reached(stars, save)).is_false()
	assert_str(UpgradeDesk.share_wait(stars, save)).is_equal("APPROVE FIRST: SEA LANES")
	save.stamped.append("sea_lanes")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["stars"])
	assert_bool(UpgradeDesk.share_reached(stars, save)).is_true()
	var war := _all_stamped_but(["retreat", "unit_courier", "stars"])  # The war line's last two still to come.
	assert_str(UpgradeDesk.share_wait(stars, war)).is_equal("APPROVE FIRST: STRATEGIC WITHDRAWAL PROTOCOL +1")
	TranslationServer.set_locale(locale)
	# Everything chapter 3 used to wait for is still behind it: in its needs or waits, or theirs.
	var behind: Array = _ancestors("stars") + stars.waits
	for id: String in stars.waits:
		behind.append_array(_ancestors(id))
	for id: String in ["market_intelligence", "big_ideas", "condense", "negotiation", "bribery", "war_mode", "world_map", "no_taxes", "sea_lanes", "bigger_armies", "retreat", "unit_courier"]:
		assert_array(behind).override_failure_message(id).contains([id])
	# Chapter 3's last card; only an optional card (which nothing waits for) and chapter 4's may come after it.
	var chain := UpgradeDesk.CARDS.filter(func(c: Dictionary) -> bool: return not c.id in UpgradeDesk.Events.DRY_LEFT and not c.id in NUCLEAR + ROCKET + [UpgradeDesk.LAUNCH_CARD] + SURVEY + FINALE)
	assert_dict(chain[-1]).is_equal(UpgradeDesk.card_data("stars"))


func test_only_chapter_changing_cards_are_priority_forms() -> void:
	for card: Dictionary in UpgradeDesk.CARDS:
		assert_bool(card.get("priority", false)).override_failure_message(card.id).is_equal(card.id in ["family_farm", "consolidation", "stars"] + FINALE)


func test_sea_lanes_needs_almost_all_farms_of_the_starting_continent() -> void:
	var card := UpgradeDesk.card_data("sea_lanes")
	assert_str(card.title).is_equal("SEA LANES")
	assert_str(WorldRegister.SEA_CARD).is_equal("sea_lanes")
	# The starting continent: the home country and the three it reaches by land.
	var continent := 0
	var least := 99
	for country: StringName in [&"kohlmark", &"ostrevia", &"veldmark", &"sulvania"]:
		continent += int(WorldRegister.COUNTRIES[country].farms)
		least = mini(least, int(WorldRegister.COUNTRIES[country].farms))
	assert_int(continent).is_equal(15)
	# Almost all: one of the small neighbours may be left for later, Sulvania (where the lanes start) may not.
	assert_int(card.farms).is_equal(continent - least)
	assert_int(card.farms).is_greater(continent - int(WorldRegister.COUNTRIES[&"sulvania"].farms))
	# Paid in Findings and coins, the farms only needed.
	assert_array(UpgradeDesk.costs(card).keys()).is_equal(["farms", "coins", "findings"])


func test_a_card_that_needs_farms_waits_in_the_tray_until_they_are_owned() -> void:
	var save := _all_stamped_but(["condense", "world_map", "no_taxes", "stars"])
	save.tray_unlocked = true
	save.coins = 30000
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	var card := desk._offered[0]
	assert_str(card.id).is_equal("condense")  # In the tray with no farm owned.
	assert_dict(card.costs).is_equal({farms = 1, coins = 30000})
	desk._on_press = card

	desk._bottom_out()  # No farm: refused, nothing paid.

	assert_bool(save.stamped.has("condense")).is_false()
	assert_int(save.coins).is_equal(30000)
	save.farms_owned.append("K-1")
	desk._bottom_out()

	assert_bool(save.stamped.has("condense")).is_true()
	assert_int(save.coins).is_equal(0)
	assert_int(save.farms_owned.size()).is_equal(1)


func test_the_world_map_card_needs_as_many_farms_as_are_sold_at_home_and_the_war_card() -> void:
	assert_int(UpgradeDesk.card_data("world_map").farms).is_equal(UpgradeDesk.Events.HOME_SELLERS)
	assert_array(UpgradeDesk.card_data("world_map").needs).is_equal([FarmRegister.WAR_CARD])  # Abroad nothing is bought.
	assert_array(_ancestors("stars")).contains(["war_mode", "world_map", "no_taxes"])


func test_the_home_portfolio_review_waits_in_the_tray_for_the_fifth_farm_and_costs_nothing() -> void:
	var card := UpgradeDesk.card_data("home_review")
	assert_str(card.title).is_equal("HOME PORTFOLIO REVIEW")
	assert_array(card.needs).is_equal(["negotiation"])
	assert_bool(UpgradeDesk.timed(card)).is_false()  # Dealt with BRIBERY once NEGOTIATION is stamped, long before the fifth farm.
	assert_bool(card.get("priority", false)).is_false()  # Plain stock.
	var bill := UpgradeDesk.costs(card)
	assert_dict(bill).is_equal({farms = UpgradeDesk.Events.HOME_SELLERS})  # Nothing spent.
	var save := _all_stamped_but(["home_review", "war_mode", "world_map", "no_taxes", "sea_lanes", "stars"])
	save.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SELLERS - 1)
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["home_review"])
	assert_bool(UpgradeDesk.affords(save, bill)).is_false()
	save.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SELLERS)
	assert_bool(UpgradeDesk.affords(save, bill)).is_true()
	var held := [save.coins, save.findings, save.stock]
	for paid_in: String in bill:
		UpgradeDesk.pay(save, paid_in, bill[paid_in])
	assert_array([save.coins, save.findings, save.stock]).is_equal(held)
	assert_int(save.farms_owned.size()).is_equal(UpgradeDesk.Events.HOME_SELLERS)


func test_the_war_card_is_dealt_once_the_home_portfolio_review_is_stamped_not_by_the_fifth_farm() -> void:
	var card := UpgradeDesk.card_data(FarmRegister.WAR_CARD)
	assert_str(card.title).is_equal("AUTHORISE HOSTILE ACQUISITIONS")
	assert_str(card.event).is_equal("no_more_sellers")
	assert_array(card.needs).is_equal(["bribery"])
	assert_bool(card.has("farms")).is_false()  # The review counted them already.
	assert_dict(UpgradeDesk.costs(card)).is_equal({coins = int(card.price), findings = 2000, stock = 5000})  # The war's first harvest, and research.
	var save := _all_stamped_but(["home_review", "war_mode", "world_map", "no_taxes", "sea_lanes", "stars"])
	save.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SELLERS)
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["home_review"])  # Five farms alone deal no war.
	save.stamped.append("home_review")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["war_mode"])


func test_an_old_save_whose_war_already_started_has_the_home_portfolio_review_filed() -> void:
	for past: String in ["report", "offered", "stamped"]:
		var old := SaveGame.new()
		old.migration = 9
		old.stamped = PackedStringArray(["negotiation", "bribery"])
		old.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SELLERS)
		match past:
			"report":  # The boss's paper read under the old rule (the fifth farm started it).
				old.reports.append("no_more_sellers")
			"offered":  # The war card dealt.
				old.offered.append(FarmRegister.WAR_CARD)
			"stamped":
				old.stamped.append(FarmRegister.WAR_CARD)
		UpgradeDesk.migrate(old)
		UpgradeDesk.migrate(old)
		assert_int(Array(old.stamped).count("home_review")).override_failure_message(past).is_equal(1)
		assert_array(_next(old.stamped, UpgradeDesk.CARDS.size(), old)).override_failure_message(past).not_contains(["home_review"])
	var due := SaveGame.new()  # Five farms and the war not started: the review comes like for anyone.
	due.migration = 9
	due.stamped = PackedStringArray(["negotiation", "bribery"])
	due.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SELLERS)
	UpgradeDesk.migrate(due)
	assert_bool(due.stamped.has("home_review")).is_false()
	assert_array(_next(due.stamped, UpgradeDesk.CARDS.size(), due)).contains(["home_review"])


func test_an_old_save_keeps_its_lamp_upgrades_on_the_new_scale_of_two_and_a_half_to_six() -> void:
	var bought := SaveGame.new()
	bought.migration = 10
	bought.lamp_mult = 8.0
	bought.lab_lamp_mult = 8.0
	UpgradeDesk.migrate(bought)
	UpgradeDesk.migrate(bought)
	assert_float(bought.lamp_mult).is_equal(6.0)
	assert_float(bought.lab_lamp_mult).is_equal(6.0)
	var fresh := SaveGame.new()
	fresh.migration = 10
	fresh.lamp_mult = 5.0
	UpgradeDesk.migrate(fresh)
	assert_float(fresh.lamp_mult).is_equal(2.5)
	assert_float(fresh.lab_lamp_mult).is_equal(2.5)


func test_an_old_save_with_the_single_revaluation_keeps_its_golden_age_at_six_times_with_both_steps_bought() -> void:
	var bought := SaveGame.new()
	bought.migration = 11
	bought.tree_bought = PackedStringArray(["lamp_mult"])
	bought.lamp_mult = 6.0
	UpgradeDesk.migrate(bought)
	UpgradeDesk.migrate(bought)
	assert_float(bought.lamp_mult).is_equal(6.0)
	assert_int(bought.tree_bought.count("lamp_mult_2")).is_equal(1)
	var none := SaveGame.new()
	none.migration = 11
	UpgradeDesk.migrate(none)
	assert_bool(none.tree_bought.has("lamp_mult_2")).is_false()
	assert_float(none.lamp_mult).is_equal(2.5)


func test_an_old_save_past_the_war_card_before_it_existed_has_it_filed_and_keeps_its_farms() -> void:
	for owned: Array in [["world_map"], []]:
		var old := SaveGame.new()
		old.migration = 5
		old.stamped = PackedStringArray(["negotiation", "bribery"] + owned)
		old.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SELLERS + (0 if owned else 1))
		UpgradeDesk.migrate(old)
		UpgradeDesk.migrate(old)
		assert_int(Array(old.stamped).count(FarmRegister.WAR_CARD)).is_equal(1)
		assert_int(old.farms_owned.size()).is_greater_equal(UpgradeDesk.Events.HOME_SELLERS)
	var due := SaveGame.new()  # Five farms and no further: the card comes like for anyone.
	due.migration = 5
	due.stamped = PackedStringArray(["negotiation", "bribery"])
	due.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SELLERS)
	UpgradeDesk.migrate(due)
	assert_bool(due.stamped.has(FarmRegister.WAR_CARD)).is_false()


func test_the_no_taxes_card_needs_every_farm_of_the_home_country_not_just_eight_farms() -> void:
	var card := UpgradeDesk.card_data("no_taxes")
	var bill := UpgradeDesk.costs(card)
	assert_dict(bill).is_equal({home_farms = UpgradeDesk.Events.HOME_SITES, coins = int(card.price), findings = int(card.also.findings)})
	var save := SaveGame.new()
	save.coins = int(card.price)
	save.findings = int(card.also.findings)
	save.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SITES - 1)
	save.farms_owned.append_array(["W-1", "W-2", "W-3"])  # Ten farms, but one at home is missing.
	assert_bool(UpgradeDesk.affords(save, bill)).is_false()
	save.farms_owned.append("%s%d" % [UpgradeDesk.Events.HOME_PREFIX, UpgradeDesk.Events.HOME_SITES])
	assert_bool(UpgradeDesk.affords(save, bill)).is_true()
	save.coins -= 1  # The farms alone do not pay it.
	assert_bool(UpgradeDesk.affords(save, bill)).is_false()
	# The same farms the boss's THE COUNTRY IS OURS paper waits for.
	assert_int(UpgradeDesk.Events.EVENTS.home_country.home_farms).is_equal(card.home_farms)


func test_paying_the_no_taxes_card_takes_its_coins_and_findings_and_no_farm() -> void:
	var card := UpgradeDesk.card_data("no_taxes")
	var save := SaveGame.new()
	save.coins = int(card.price) + 5
	save.findings = int(card.also.findings) + 7
	save.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SITES)
	var bill := UpgradeDesk.costs(card)
	for paid_in: String in bill:
		UpgradeDesk.pay(save, paid_in, bill[paid_in])
	assert_int(save.coins).is_equal(5)
	assert_int(save.findings).is_equal(7)
	assert_int(save.farms_owned.size()).is_equal(UpgradeDesk.Events.HOME_SITES)


func test_with_no_taxes_a_cabbage_sells_for_19_percent_more_and_as_easily_as_before() -> void:
	var save := SaveGame.new()
	save.marketing = 40.0
	save.sale_price = 100
	var chance := PriceSlate.acceptance(save)
	var full := PriceSlate.ref_price(save.marketing, 1.0)

	UpgradeDesk.apply("no_taxes", save)

	assert_int(save.sale_price).is_equal(119)  # The chalked price: what a sale pays.
	assert_float(PriceSlate.ref_price(save.marketing, 1.0)).is_equal_approx(full * 1.19, 0.001)
	assert_float(PriceSlate.acceptance(save)).is_equal_approx(chance, 0.01)  # The street buys as before.
	assert_float(UpgradeDesk.TAX_FREE).is_equal(1.19)


func test_with_no_taxes_the_chalked_price_never_goes_past_the_slates_top_price() -> void:
	var save := SaveGame.new()
	save.sale_price = PriceSlate.max_price(save.marketing)
	UpgradeDesk.apply("no_taxes", save)
	assert_int(save.sale_price).is_less_equal(PriceSlate.max_price(save.marketing))
	assert_int(save.sale_price).is_greater(PriceSlate.max_price(save.marketing / 1.19) - 1)


func test_condense_cabbages_and_structured_farm_are_dealt_together_once_the_three_cards_before_them_are_stamped() -> void:
	var trio := ["cash_holding", "big_ideas", "archive_capacity"]
	var save := _all_stamped_but(trio + ["condense", "structured_farm", "negotiation", "bribery", "war_mode", "world_map", "no_taxes", "sea_lanes", "stars"])
	for last: String in trio:  # Whichever of the three is still missing holds both back.
		var two := save.duplicate(true) as SaveGame
		two.stamped.append_array(trio.filter(func(id: String) -> bool: return id != last))
		assert_array(_next(two.stamped, UpgradeDesk.CARDS.size(), two)).override_failure_message(last).is_equal([last])
	save.stamped.append_array(trio)
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["condense", "structured_farm"])
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("archive_capacity"))).is_equal({findings = 2000})
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("condense"))).is_equal({farms = 1, coins = 30000})
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("structured_farm"))).is_equal({farms = 1, findings = 12000, stock = 1000})


func test_negotiation_follows_condense_cabbages_beside_structured_farm_and_needs_the_first_farm() -> void:
	var save := _all_stamped_but(["condense", "structured_farm", "negotiation", "bribery", "home_review", "war_mode", "world_map", "no_taxes", "stars"])
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["condense", "structured_farm"])
	var farm_first := save.duplicate(true) as SaveGame
	farm_first.stamped.append("structured_farm")  # STRUCTURED FARM alone deals nothing.
	assert_array(_next(farm_first.stamped, UpgradeDesk.CARDS.size(), farm_first)).is_equal(["condense"])
	save.stamped.append("condense")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["structured_farm", "negotiation"])
	var card := UpgradeDesk.card_data("negotiation")
	assert_array(card.needs).is_equal(["condense"])
	assert_dict(UpgradeDesk.costs(card)).is_equal({farms = 1, coins = int(card.price)})


func test_bribery_follows_negotiation_and_needs_four_farms() -> void:
	var save := _all_stamped_but(["bribery", "war_mode", "world_map", "no_taxes", "stars"])
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["bribery"])
	var card := UpgradeDesk.card_data("bribery")
	var bill := UpgradeDesk.costs(card)
	assert_dict(bill).is_equal({farms = 4, coins = int(card.price), stock = 6000})  # The pinned store pays a part.
	assert_int(int(card.price)).is_less_equal(1500000)  # Within WALL SAFE: no STRONGROOM first.
	save.coins = int(card.price)
	save.stock = 6000
	save.farms_owned = _home_farms(3)
	assert_bool(UpgradeDesk.affords(save, bill)).is_false()
	save.farms_owned = _home_farms(4)
	assert_bool(UpgradeDesk.affords(save, bill)).is_true()


func test_recover_rejected_goods_is_gone_and_negotiation_deals_bribery_the_research_light_and_the_review_together() -> void:
	assert_bool(UpgradeDesk.card_data("rejected_goods").is_empty()).is_true()
	var save := _all_stamped_but(["negotiation", "research_light", "bribery", "home_review", "war_mode", "world_map", "no_taxes", "sea_lanes", "stars"])  # FASTER TO OUR FARMS comes with the map card.
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["negotiation"])
	save.stamped.append("negotiation")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["research_light", "bribery", "home_review"])
	assert_array(_next(save.stamped, UpgradeDesk.OFFERED, save)).is_equal(["research_light", "bribery", "home_review", "farm_shortcut"].slice(0, UpgradeDesk.OFFERED))


func test_an_old_save_that_bought_recover_rejected_goods_gets_its_coins_back_past_the_limit_and_its_cabbages_as_far_as_the_store_holds() -> void:
	var old := SaveGame.new()
	old.migration = 13
	old.stamped = PackedStringArray(["negotiation", "rejected_goods", "bribery"])
	old.coins = old.coin_limit
	old.storage_cap = 10000
	old.stock = 1000
	UpgradeDesk.migrate(old)
	UpgradeDesk.migrate(old)  # Once only.
	assert_bool(old.stamped.has("rejected_goods")).is_false()
	assert_bool(old.stamped.has("bribery")).is_true()
	assert_int(old.coins).is_equal(old.coin_limit + 120000)
	assert_int(old.stock).is_equal(1000 + 2500)
	assert_int(old.migration).is_equal(SaveGame.MIGRATION)
	var full := SaveGame.new()  # A full store keeps what it holds: the rest of the cabbages are not filed.
	full.migration = 13
	full.stamped = PackedStringArray(["rejected_goods"])
	full.storage_cap = 2000
	full.stock = 1000
	UpgradeDesk.migrate(full)
	assert_int(full.stock).is_equal(2000)
	assert_int(full.coins).is_equal(SaveGame.new().coins + 120000)
	var never := SaveGame.new()  # A save that never had it gets nothing.
	never.migration = 13
	never.stamped = PackedStringArray(["negotiation", "bribery"])
	UpgradeDesk.migrate(never)
	assert_int(never.coins).is_equal(SaveGame.new().coins)
	assert_int(never.stock).is_equal(SaveGame.new().stock)
	assert_bool(never.stamped.has("rejected_goods")).is_false()


func test_the_war_card_comes_after_bribery_and_the_world_map_after_the_war_card() -> void:
	var save := _all_stamped_but(["negotiation", "bribery", "war_mode", "world_map", "no_taxes", "stars"])
	save.farms_owned = _home_farms(5)  # Even with the five farms owned.
	for deal: Array in [[["negotiation"], "negotiation"], [["bribery"], "bribery"], [["war_mode"], "war_mode"], [["world_map"], "world_map"]]:
		assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(deal[0])
		save.stamped.append(deal[1])


func test_the_cards_that_open_the_farms_cost_coins_and_no_farm() -> void:
	for id: String in ["negotiation", "bribery"]:
		var card := UpgradeDesk.card_data(id)
		var save := SaveGame.new()
		save.coins = int(card.price) + 7
		save.farms_owned = _home_farms(4)
		var bill := UpgradeDesk.costs(card)
		for paid_in: String in bill:
			UpgradeDesk.pay(save, paid_in, bill[paid_in])
		assert_int(save.coins).is_equal(7)
		assert_int(save.farms_owned.size()).is_equal(4)


func test_an_old_save_that_bought_farms_before_their_cards_existed_has_those_cards_filed() -> void:
	var two := SaveGame.new()
	two.farms_owned = _home_farms(2)
	UpgradeDesk.migrate(two)
	assert_bool(two.stamped.has("negotiation")).is_true()
	assert_bool(two.stamped.has("bribery")).is_false()
	assert_bool(FarmRegister.for_sale(two, &"K-8")).is_true()  # It goes on buying.
	var five := SaveGame.new()
	five.farms_owned = _home_farms(5)
	UpgradeDesk.migrate(five)
	UpgradeDesk.migrate(five)
	assert_int(Array(five.stamped).count("negotiation")).is_equal(1)
	assert_int(Array(five.stamped).count("bribery")).is_equal(1)
	var one := SaveGame.new()
	one.farms_owned = _home_farms(1)
	UpgradeDesk.migrate(one)
	assert_bool(one.stamped.has("negotiation")).is_false()  # The first farm needed no card.


func test_structured_farm_is_dealt_with_condense_and_costs_findings_cabbages_and_one_farm() -> void:
	var card := UpgradeDesk.card_data("structured_farm")
	assert_str(card.title).is_equal("STRUCTURED FARM")
	assert_array(card.needs).is_equal(UpgradeDesk.card_data("condense").needs)
	assert_array(UpgradeDesk.card_data("research_light").needs).contains(["structured_farm"])
	assert_dict(UpgradeDesk.costs(card)).is_equal({farms = 1, findings = 12000, stock = 1000})
	# Stamping it changes no number: the farm tree reads the stamp (FarmTree.wide).
	var save := SaveGame.new()
	var slots := save.farm_slots
	UpgradeDesk.apply("structured_farm", save)
	assert_int(save.farm_slots).is_equal(slots)
	assert_bool(FarmTree.wide(save)).is_false()
	save.stamped.append("structured_farm")
	assert_bool(FarmTree.wide(save)).is_true()


func test_structured_farm_is_affordable_under_the_findings_limit_the_archive_card_gives() -> void:
	var save := SaveGame.new()
	UpgradeDesk.apply("archive_capacity", save)
	assert_int(UpgradeDesk.card_data("structured_farm").price).is_less_equal(save.findings_limit)


func test_faster_to_our_farms_is_dealt_once_the_map_table_and_the_farm_tv_both_exist_as_a_comfort_paid_in_coins() -> void:
	var card := UpgradeDesk.card_data("farm_shortcut")
	assert_str(card.title).is_equal("FASTER TO OUR FARMS")
	assert_array(card.needs).is_equal(["market_intelligence"])  # The field line: the way to the map table.
	assert_bool(UpgradeDesk.needs_farm(card)).is_true()  # The farm TV is there too.
	assert_dict(UpgradeDesk.costs(card)).is_equal({coins = int(card.price)})
	assert_int(card.price).is_less_equal(SaveGame.new().coin_limit)  # Within the purse chapter 3 starts with.
	assert_int(card.get("farms", 0)).is_equal(0)
	assert_str(MapTable.SHORTCUT_CARD).is_equal("farm_shortcut")
	var save := _all_stamped_but(CHAPTER_3)
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["farm_shortcut"])
	save.stamped.append("market_intelligence")
	# Behind the three cards dealt together and the holdings indicator: it takes the next free slot.
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["cash_holding", "big_ideas", "archive_capacity", "map_readout", "farm_shortcut"])
	assert_array(_next(save.stamped, UpgradeDesk.OFFERED, save)).is_equal(["cash_holding", "big_ideas", "archive_capacity"])
	var stamped := SaveGame.new()
	UpgradeDesk.apply("farm_shortcut", stamped)  # No number changes: the map table and the TV read the stamp.
	assert_int(stamped.coin_limit).is_equal(SaveGame.new().coin_limit)


func test_nothing_waits_on_faster_to_our_farms() -> void:
	assert_array(UpgradeDesk.Events.DRY_LEFT).contains(["farm_shortcut"])
	for other: Dictionary in UpgradeDesk.CARDS:
		assert_bool(other.get("needs", []).has("farm_shortcut")).override_failure_message(other.id + " waits for it").is_false()
	for node: Dictionary in Projector.NODES + FarmTree.NODES:
		assert_bool(node.get("needs", []).has("farm_shortcut")).override_failure_message(node.id + " waits for it").is_false()


## The war line: from the world map on (the home farms 6 to 8 are fought with field associates alone),
## one card after the other beside the first law and the sea lanes, never behind them, each needing
## more farms; stars waits for its end.
func test_the_war_line_starts_with_the_world_map_and_deals_one_card_at_a_time_without_waiting_for_the_first_law() -> void:
	var save := _all_stamped_but(["no_taxes", "sea_lanes", "stars", WAR_EVENT_CARD, "ops_review_1"] + CHAPTER_3_WAR)
	save.farms_owned = _home_farms(UpgradeDesk.Events.HOME_SITES)  # Every home farm: no paper for bigger armies yet.
	var line := CHAPTER_3_WAR.duplicate()
	line.insert(line.find("unit_pult"), "ops_review_1")  # The review between the senior assets and the pult crews.
	for id: String in line:  # NO MORE TAXES left on the desk: the war line goes on without it.
		assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).override_failure_message(id).is_equal(["no_taxes", id])
		save.stamped.append(id)
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["no_taxes"])
	save.stamped.append("no_taxes")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["sea_lanes", "stars"])
	save.stamped.append("sea_lanes")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["stars"])
	assert_bool(UpgradeDesk.share_reached(UpgradeDesk.card_data("stars"), save)).is_false()  # stars waits for the workforce card.
	var farms := 0
	for id: String in CHAPTER_3_WAR:  # Spread over the farms taken by war, the home ones' tutorials past.
		var card := UpgradeDesk.card_data(id)
		assert_int(card.farms).override_failure_message(id).is_greater(farms)
		assert_array(UpgradeDesk.costs(card).keys().slice(0, 3)).override_failure_message(id).is_equal(["farms", "coins", "findings"])  # Some take cabbages too.
		farms = card.farms
	assert_int(farms).is_less(UpgradeDesk.Events.FARMS)
	# The route overlay comes first and early (the sixth farm); the first unit card needs every home
	# farm: the tutorials (6 to 8) are fought with field associates alone.
	assert_int(UpgradeDesk.card_data(CHAPTER_3_WAR[0]).farms).is_less_equal(6)
	assert_int(UpgradeDesk.card_data(CHAPTER_3_WAR[1]).farms).is_greater_equal(UpgradeDesk.Events.HOME_SITES)
	assert_array(UpgradeDesk.card_data("stars").waits).contains([CHAPTER_3_WAR[-1], WAR_EVENT_CARD])


## Each unit card can land before the country whose maps teach it (research/war-maps.md, in the
## countries' order: home 8, Veldmark 2, Ostrevia 2, Sulvania 3, Grauland 2, the Lower Provinces 2).
func test_each_unit_card_is_due_before_the_country_that_teaches_it() -> void:
	assert_int(UpgradeDesk.card_data("unit_charge").farms).is_less_equal(8)  # Veldmark's masonry ring.
	assert_int(UpgradeDesk.card_data("unit_senior").farms).is_less_equal(12)  # Sulvania's gun line.
	assert_int(UpgradeDesk.card_data("unit_pult").farms).is_less_equal(15)  # Grauland's shredders, across the sea.
	assert_int(UpgradeDesk.card_data("unit_courier").farms).is_less_equal(19)  # Morrow.
	for id: String in CHAPTER_3_WAR:
		for card: String in ["no_taxes", "sea_lanes"]:
			assert_array(UpgradeDesk.card_data(id).needs).override_failure_message(id + " waits for " + card).not_contains([card])

func test_each_unit_card_hires_the_unit_type_the_war_rules_give_it() -> void:
	for unit: String in WarRules.UNITS:
		var card := UpgradeDesk.card_data(WarRules.UNIT_CARD[unit])
		assert_dict(card).override_failure_message(unit).is_not_empty()
		if unit != "field_associate":
			assert_array(CHAPTER_3_WAR).override_failure_message(unit).contains([card.id])


func test_the_bigger_armies_memo_deals_the_workforce_card() -> void:
	var card := UpgradeDesk.card_data(WAR_EVENT_CARD)
	assert_str(card.title).is_equal("EXPAND THE FIELD WORKFORCE")
	assert_str(card.event).is_equal("bigger_armies_memo")
	assert_dict(UpgradeDesk.costs(card)).is_equal({farms = UpgradeDesk.Events.BIGGER_ARMIES, coins = int(card.price), findings = int(card.also.findings)})
	var save := _all_stamped_but([WAR_EVENT_CARD, "stars"])
	for i in UpgradeDesk.Events.BIGGER_ARMIES - 1:
		save.farms_owned.append("F-%d" % i)
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["stars"])  # One farm short: no paper, no card (stars lies there, waiting).
	save.farms_owned.append("F-last")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal([WAR_EVENT_CARD, "stars"])
	assert_bool(UpgradeDesk.share_reached(UpgradeDesk.card_data("stars"), save)).is_false()
	save.stamped.append(WAR_EVENT_CARD)
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["stars"])
	assert_bool(UpgradeDesk.share_reached(UpgradeDesk.card_data("stars"), save)).is_true()


func test_the_war_cards_are_forms_with_no_effect_of_their_own_the_war_rules_read_the_stamps() -> void:
	for id: String in CHAPTER_3_WAR + [WAR_EVENT_CARD]:
		var save := SaveGame.new()
		var untouched := inst_to_dict(save)
		UpgradeDesk.apply(id, save)
		assert_dict(inst_to_dict(save)).override_failure_message(id).is_equal(untouched)
		assert_bool(UpgradeDesk.card_data(id).get("priority", false)).override_failure_message(id).is_false()


func test_every_war_card_and_its_paper_have_english_and_german_text() -> void:
	var german := _german()
	for id: String in CHAPTER_3_WAR + [WAR_EVENT_CARD]:
		var card := UpgradeDesk.card_data(id)
		for text: String in [card.title, card.body]:
			assert_bool(german.has(text)).override_failure_message("%s: no German for %s" % [id, text]).is_true()
			var own := text
			for node: Dictionary in Projector.NODES:  # A projector step's name it opens (FIFTH UNIT: a coin robot) is not the card's word.
				own = own.replace(str(node.get("title", "")), "") if node.has("title") else own
			assert_bool(own.to_lower().contains("unit")).override_failure_message("%s says units" % id).is_false()
	var paper: Dictionary = UpgradeDesk.Events.EVENTS.bigger_armies_memo.report
	assert_bool(german.has(paper.re) and german.has(paper.body)).is_true()


## English key -> German, from the translation table.
func _german() -> Dictionary:
	var out := {}
	var table := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() >= 3 and not row[2].is_empty():
			out[row[0]] = row[2]
	return out


func test_esc_closes_the_approved_list_before_the_pause_menu_can_take_it() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["price_slate"])
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	desk._open_approved()
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	desk._input(esc)  # _input runs before any _unhandled_input, so the menu never sees this Esc.
	assert_bool(get_viewport().is_input_handled()).is_true()
	# It slides out, then hides. Waited for (not a fixed wall-clock wait) so a slow frame on a
	# loaded machine can't fail it; a panel that never hides still does.
	var approved: CanvasLayer = desk.get_node("Approved")
	var deadline := Time.get_ticks_msec() + roundi(UiFeel.PANEL_OUT * 1000.0) + 2000
	while approved.visible and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	assert_bool(approved.visible).is_false()


func test_an_old_save_that_has_been_to_the_map_finds_the_field_line_quiet_and_one_that_has_not_hears_it_ring() -> void:
	var farmer := SaveGame.new()
	farmer.migration = 8
	farmer.farms_owned = PackedStringArray(["K-1"])
	UpgradeDesk.migrate(farmer)
	assert_bool(farmer.field_line_answered).is_true()
	var browser := SaveGame.new()
	browser.migration = 8
	browser.map_sheet = "world"
	UpgradeDesk.migrate(browser)
	assert_bool(browser.field_line_answered).is_true()
	var newcomer := SaveGame.new()
	newcomer.migration = 8
	UpgradeDesk.migrate(newcomer)
	assert_bool(newcomer.field_line_answered).is_false()


func test_an_old_save_with_farm_rounds_gets_the_estate_permit_it_now_hangs_under_so_its_hands_keep_planting_farms() -> void:
	var old := SaveGame.new()
	old.migration = 9
	old.farm_bought = PackedStringArray(["hand_route", "hand_route_2"])
	UpgradeDesk.migrate(old)
	assert_array(old.farm_bought).contains([FarmScreen.PLANT_PERMIT])
	var fresh := SaveGame.new()
	fresh.farm_bought = PackedStringArray(["hand_route"])
	UpgradeDesk.migrate(fresh)
	assert_array(fresh.farm_bought).not_contains([FarmScreen.PLANT_PERMIT])


## The user's save at the launch (2026-12-20) had LEAD-LINED STORAGE, a card since removed, in its tray.
func test_a_removed_card_on_offer_in_an_old_save_leaves_the_tray_and_the_others_keep_their_place() -> void:
	var old := SaveGame.new()
	old.migration = 19
	old.offered = PackedStringArray(["isotope_seed", "lead_storage", "extended_survey"])
	UpgradeDesk.migrate(old)
	assert_array(Array(old.offered)).is_equal(["isotope_seed", "extended_survey"])


func test_a_save_that_stamped_reactor_powered_machinery_and_the_seed_keeps_its_rows_through_the_seed() -> void:
	var old := SaveGame.new()
	old.migration = 19
	old.stamped = PackedStringArray(["nuclear_research", "isotope_seed", "reactor_machinery"])
	UpgradeDesk.migrate(old)
	assert_array(Array(old.stamped)).is_equal(["nuclear_research", "isotope_seed"])
	assert_int(old.coins).is_equal(0)  # Both paid, both kept: no refund.
	for needs: Array in [Projector.node_data("tongs_1").needs, FarmTree.node_data("hand_drive_1").needs]:
		for id: String in needs:
			assert_bool(old.stamped.has(id)).override_failure_message(id).is_true()


func test_an_old_save_with_only_reactor_machinery_does_not_get_isotope_seed_for_free() -> void:
	var old := SaveGame.new()
	old.migration = 19
	old.storage_cap = 1_000_000
	old.stamped = PackedStringArray(["nuclear_research", "reactor_machinery"])
	old.offered = PackedStringArray(["reactor_machinery", "isotope_seed"])
	old.tree_bought = PackedStringArray(["tongs_1", "conveyor_5"])
	UpgradeDesk.migrate(old)
	assert_array(Array(old.stamped)).is_equal(["nuclear_research"])
	assert_array(Array(old.offered)).contains(["isotope_seed"])  # Still on offer, at its price.
	assert_int(old.coins).is_equal(UpgradeDesk.RETIRED_REACTOR_PRICE.coins)  # The reactor card's price back.
	assert_int(old.findings).is_equal(UpgradeDesk.RETIRED_REACTOR_PRICE.findings)
	assert_int(old.stock).is_equal(10 + UpgradeDesk.RETIRED_REACTOR_PRICE.stock)
	assert_bool(old.tree_bought.has("tongs_1")).is_true()  # What it bought stays bought.
	assert_bool(Projector.is_reachable("tongs_3", old)).is_true()  # A ladder it started goes on.
	assert_bool(Projector.is_reachable("conveyor_6", old)).is_false()  # A row it never opened waits for the seed.
	UpgradeDesk.migrate(old)
	assert_int(old.coins).is_equal(UpgradeDesk.RETIRED_REACTOR_PRICE.coins)  # Refunded once.


func test_an_old_save_that_bought_the_retired_commendation_tree_points_and_the_silence_gets_its_findings_and_cabbages_back_once() -> void:
	var old := SaveGame.new()
	old.migration = 20
	old.storage_cap = 1_000_000
	old.stamped = PackedStringArray(["drone_spec", "minute_silence"])
	old.offered = PackedStringArray(["minute_silence"])
	old.survey_tree = {employee_month = 1, commend = 1, suggestion_box = 1, raise_cap = 2, hazard = 1}
	old.silences = 2  # Two minutes observed: 4M and 5M.
	old.commendations = 700  # Not refunded: nothing was paid in them.
	UpgradeDesk.migrate(old)
	assert_array(Array(old.stamped)).is_equal(["drone_spec"])
	assert_array(Array(old.offered)).is_empty()  # The retired card leaves the tray.
	assert_dict(old.survey_tree).is_equal({employee_month = 1, hazard = 1})  # What they did not touch stays bought.
	assert_int(old.findings).is_equal(900000 + 1 + 1500000 + 4000000 + 5000000)
	assert_int(old.stock).is_equal(10 + 300000)
	assert_int(old.coins).is_equal(0)
	UpgradeDesk.migrate(old)
	assert_int(old.findings).is_equal(900000 + 1 + 1500000 + 4000000 + 5000000)  # Refunded once.


func test_an_old_save_that_bought_the_nuclear_family_keeps_its_workers_and_gets_the_price_back_once() -> void:
	var old := SaveGame.new()
	old.migration = 21
	old.storage_cap = 1_000_000
	old.stamped = PackedStringArray(["nuclear_research", "isotope_seed", "nuclear_family"])
	old.offered = PackedStringArray(["nuclear_family"])
	old.farm_hands = 8
	UpgradeDesk.migrate(old)
	assert_array(Array(old.stamped)).is_equal(["nuclear_research", "isotope_seed"])
	assert_array(Array(old.offered)).is_empty()
	assert_int(old.farm_hands).is_equal(8)
	for id: String in FarmTree.node_data("hand_6").needs:  # The seed alone opens the sixth hand now.
		assert_bool(old.stamped.has(id)).override_failure_message(id).is_true()
	assert_int(old.coins).is_equal(45000000)
	assert_int(old.findings).is_equal(7400000)
	assert_int(old.stock).is_equal(10 + 835000)
	UpgradeDesk.migrate(old)
	assert_int(old.coins).is_equal(45000000)  # Refunded once.


func test_an_old_save_with_the_nuclear_family_only_on_offer_just_loses_the_offer() -> void:
	var old := SaveGame.new()
	old.migration = 21
	old.stamped = PackedStringArray(["nuclear_research", "isotope_seed"])
	old.offered = PackedStringArray(["nuclear_family", "enrichment_cascade"])
	UpgradeDesk.migrate(old)
	assert_array(Array(old.offered)).is_equal(["enrichment_cascade"])
	assert_int(old.coins).is_equal(0)
	assert_int(old.findings).is_equal(0)


func test_an_old_save_that_bought_degenerate_matter_keeps_what_it_opened_and_gets_the_price_back_once() -> void:
	var old := SaveGame.new()
	old.migration = 22
	old.storage_cap = 10_000_000
	old.stamped = PackedStringArray(["enrichment_cascade", "pressure_vessel", "degenerate_matter"])
	old.tree_bought = PackedStringArray(["condense_16", "isomer_premium_1"])
	UpgradeDesk.migrate(old)
	assert_array(Array(old.stamped)).is_equal(["enrichment_cascade", "pressure_vessel"])
	assert_array(Array(old.tree_bought)).contains(["condense_16", "isomer_premium_1"])
	assert_int(old.coins).is_equal(150000000)
	assert_int(old.findings).is_equal(3000000)
	assert_int(old.stock).is_equal(10 + 1400000)
	UpgradeDesk.migrate(old)
	assert_int(old.coins).is_equal(150000000)  # Refunded once.


func test_an_old_save_with_degenerate_matter_only_on_offer_loses_the_offer_and_pressure_vessel_opens_its_steps() -> void:
	var old := SaveGame.new()
	old.migration = 22
	old.stamped = PackedStringArray(["enrichment_cascade", "pressure_vessel"])
	old.offered = PackedStringArray(["degenerate_matter"])
	UpgradeDesk.migrate(old)
	assert_array(Array(old.offered)).is_empty()
	assert_int(old.coins).is_equal(0)
	for id: String in ["condense_16", "isomer_premium_1"]:
		assert_array(Projector.node_data(id).needs).override_failure_message(id).is_equal(["pressure_vessel"])


func test_an_old_save_that_discontinued_bad_cabbages_gets_its_coins_back_once_and_rotten_ones_again() -> void:
	var old := SaveGame.new()
	old.migration = 22
	old.rotten_unlocked = true
	old.stamped = PackedStringArray(["no_bad_cabbages"])
	UpgradeDesk.migrate(old)
	assert_array(Array(old.stamped)).is_empty()
	assert_int(old.coins).is_equal(300000000)
	assert_bool(preload("res://worlds/components/cabbage_feeder.gd").rotten_comes(old)).is_true()
	UpgradeDesk.migrate(old)
	assert_int(old.coins).is_equal(300000000)  # Refunded once.


## A save from before migration 23 in the middle of the survey, its share counted whole at the stage turn.
func _false_share() -> SaveGame:
	var old := SaveGame.new()
	old.migration = 22
	old.survey_tier = 2
	old.survey_owner = PackedByteArray([1, 0, 0])
	old.universe_owned = 100.0
	old.reports = PackedStringArray(["universe_open", "one_percent"])
	old.milestones = PackedStringArray(["survey_universe", "survey_one_percent"])
	return old


func test_the_one_percent_paper_and_memo_shown_on_a_false_share_wait_for_the_real_one_percent() -> void:
	var old := _false_share()
	UpgradeDesk.migrate(old)
	assert_float(old.universe_owned).is_equal(0.0)  # The survey's next tick writes the real share.
	assert_array(Array(old.reports)).is_equal(["universe_open"])
	assert_array(Array(old.milestones)).is_equal(["survey_universe"])
	old.universe_owned = 1.0
	UpgradeDesk.migrate(old)
	assert_float(old.universe_owned).is_equal(1.0)  # Once.


func test_a_real_one_percent_stays_read_and_a_finished_survey_keeps_its_share() -> void:
	var old := _false_share()
	old.one_percent = true
	UpgradeDesk.migrate(old)
	assert_array(Array(old.reports)).contains(["one_percent"])
	assert_array(Array(old.milestones)).contains(["survey_one_percent"])
	var done := _false_share()
	done.survey_done = true
	UpgradeDesk.migrate(done)
	assert_float(done.universe_owned).is_equal(100.0)


func test_an_old_save_that_bought_none_of_the_commendation_system_gets_nothing_back() -> void:
	var old := SaveGame.new()
	old.migration = 20
	old.survey_tree = {fleet = 2}
	UpgradeDesk.migrate(old)
	assert_int(old.findings).is_equal(0)
	assert_dict(old.survey_tree).is_equal({fleet = 2})


func test_a_save_that_bought_raise_the_cap_keeps_its_boost_points() -> void:
	var old := SaveGame.new()
	old.migration = 20
	old.survey_tree = {raise_cap = 2}
	old.autonomy_bought = 16
	UpgradeDesk.migrate(old)
	assert_int(DroneSpec.bought(old)).is_equal(16)
	assert_int(DroneSpec.cap(old)).is_equal(16)  # Every bought point stays on show.
	assert_int(old.findings).is_equal(0)  # It was paid in commendations: nothing to refund.


func test_migrating_drops_figures_of_retired_unit_types_from_the_army_training_and_a_war_under_way() -> void:
	var old := SaveGame.new()
	old.migration = 6
	old.army = {field_associate = 2, compliance_officer = 1}
	old.army_training = [{unit = "compliance_officer", left = 4.0}, {unit = "field_associate", left = 5.0}]
	old.war_pending = {compliance_officer = 2, courier = 1}
	UpgradeDesk.migrate(old)
	assert_dict(old.army).is_equal({field_associate = 2})
	assert_array(old.army_training).is_equal([{unit = "field_associate", left = 5.0}])
	assert_dict(old.war_pending).is_equal({courier = 1})


func test_from_the_farm_on_chapter_threes_cards_drain_cabbages_from_stock_some_with_coins_or_findings_on_top() -> void:
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("big_ideas"))).is_equal({stock = 800})
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("structured_farm"))).is_equal({farms = 1, findings = 12000, stock = 1000})
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("route_planning"))).is_equal({farms = 6, coins = 250000, findings = 5000, stock = 10000})
	var cabbage_cards := UpgradeDesk.CARDS.filter(func(c: Dictionary) -> bool: return UpgradeDesk.costs(c).has("stock"))
	assert_int(cabbage_cards.size()).is_greater_equal(16)


func test_stamping_a_card_paid_in_cabbages_takes_them_from_the_store_and_its_coins_from_the_purse() -> void:
	var save := SaveGame.new()
	save.storage_cap = 30000
	save.stock = 3500
	save.coins = 200000
	save.farms_owned.append_array(["K-1", "K-2"])
	var bill := UpgradeDesk.costs({id = "x", price = 120000, also = {stock = 2500}, farms = 2})
	assert_dict(bill).is_equal({farms = 2, coins = 120000, stock = 2500})
	var on_mat := Vector2i(1500, 0)  # Out of the chute: those can't pay.
	assert_bool(UpgradeDesk.affords(save, bill, on_mat)).is_false()
	assert_bool(UpgradeDesk.affords(save, bill)).is_true()
	for paid_in: String in bill:
		UpgradeDesk.pay(save, paid_in, bill[paid_in])
	assert_int(save.stock).is_equal(1000)
	assert_int(save.coins).is_equal(80000)
	assert_int(save.farms_owned.size()).is_equal(2)  # Farms are needed, never spent.


## The cards dealt once the war has started: the war card (dealt by the boss's THIS MEANS WAR paper)
## and every card that waits on it, however far down the chain, to chapter 3's end (chapter 4's
## NUCLEAR and ROCKET cards are a new chapter's). Not the coins-only reading cards (COINS_ONLY).
func _war_phase_cards() -> Array[Dictionary]:
	var dealt := [FarmRegister.WAR_CARD]
	var out: Array[Dictionary] = [UpgradeDesk.card_data(FarmRegister.WAR_CARD)]
	var grew := true
	while grew:
		grew = false
		for card: Dictionary in UpgradeDesk.CARDS:
			if card.id not in dealt and card.id not in NUCLEAR + ROCKET and card.get("needs", []).any(func(n: String) -> bool: return n in dealt):
				dealt.append(card.id)
				if card.id not in COINS_ONLY:
					out.append(card)
				grew = true
	return out


## War-phase cards the user priced in coins only (2026-12-19): the chute panel, a cheap reading card.
const COINS_ONLY := ["chute_panel"]


func test_after_the_war_starts_every_new_desk_card_costs_findings_on_top_of_its_coins_or_cabbages() -> void:
	var cards := _war_phase_cards()
	var ids := cards.map(func(c: Dictionary) -> String: return c.id)
	assert_array(ids).contains(["war_mode", "world_map", "no_taxes", "sea_lanes", "stars", WAR_EVENT_CARD] + CHAPTER_3_WAR)
	assert_str(UpgradeDesk.card_data(FarmRegister.WAR_CARD).event).is_equal("no_more_sellers")
	for card: Dictionary in cards:
		var bill := UpgradeDesk.costs(card)
		assert_bool(bill.has("findings")).override_failure_message(card.id).is_true()
		# Its old price stays: coins, or cabbages for the cartographers.
		assert_bool(bill.has("coins") or bill.has("stock")).override_failure_message(card.id).is_true()
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("world_map"))).is_equal({farms = UpgradeDesk.Events.HOME_SELLERS, findings = 3000, stock = 13000})
	# Before it, the way into the war costs no Findings.
	assert_bool(UpgradeDesk.costs(UpgradeDesk.card_data("bribery")).has("findings")).is_false()


func test_every_war_phase_card_fits_the_biggest_findings_archive_and_the_biggest_store() -> void:
	var archive := SaveGame.new().findings_limit * UpgradeDesk.LIMIT_RAISE
	for node: Dictionary in Projector.NODES:
		archive += int(node.get("add", {}).get("findings_limit", 0))
	var store := SaveGame.new().storage_cap
	for node: Dictionary in Projector.NODES:
		store += int(node.get("add", {}).get("storage_cap", 0))
	for card: Dictionary in _war_phase_cards():
		var bill := UpgradeDesk.costs(card)
		assert_int(bill.get("findings", 0)).override_failure_message(card.id).is_less_equal(archive)
		# A full mat of eight cabbages holding 32 each cannot pay (UpgradeDesk.spendable).
		assert_int(bill.get("stock", 0) + Projector.MAT_MAX * 32).override_failure_message(card.id).is_less_equal(store)


## The war cards in the order they come (the war line, then the laws and the end).
const WAR_RAMP := ["war_mode", "world_map", "route_planning", "unit_charge", "tactics",
		"unit_senior", "ops_review_1", "unit_pult", "retreat", "ops_review_2", "no_taxes", "bigger_armies", "sea_lanes", "unit_courier", "annexed_grid", "stars"]


func test_the_war_cards_findings_climb_card_by_card_from_a_few_thousand() -> void:
	assert_array(WAR_RAMP).contains_exactly_in_any_order(_war_phase_cards().map(func(c: Dictionary) -> String: return c.id))
	var last := 0
	for id: String in WAR_RAMP:
		var findings: int = UpgradeDesk.costs(UpgradeDesk.card_data(id)).findings
		if id == "ops_review_1":  # Pacing review 2026-12-19: ¶75K plus 15,000 cabbages, a dip on purpose.
			assert_int(findings).is_less(last)
			continue
		assert_int(findings).override_failure_message(id).is_greater_equal(last)
		last = findings
	assert_int(UpgradeDesk.costs(UpgradeDesk.card_data(WAR_RAMP[0])).findings).is_less_equal(5000)


func test_the_first_war_cards_fit_the_archive_card_alone_and_the_middle_ones_need_the_projectors_cabinets() -> void:
	var archive := SaveGame.new().findings_limit * UpgradeDesk.LIMIT_RAISE  # EXTEND THE ARCHIVE, no cabinet bought.
	for id: String in WAR_RAMP.slice(0, 5):  # Up to TACTICAL ADJUSTMENTS: a player who left research alone can pay.
		assert_int(UpgradeDesk.costs(UpgradeDesk.card_data(id)).findings).override_failure_message(id).is_less_equal(roundi(archive * 0.5))
	var past := WAR_RAMP.filter(func(id: String) -> bool: return UpgradeDesk.costs(UpgradeDesk.card_data(id)).findings > archive)
	assert_str(past[0]).is_equal("unit_senior")  # Half-way: the first that needs a cabinet.


func test_the_quarantine_and_merging_cards_are_optional_comforts_the_merging_ones_in_chapter_3() -> void:
	for id: String in ["rotten_shield", "coin_merge", "token_merge"]:
		assert_array(UpgradeDesk.Events.DRY_LEFT).contains([id])
	assert_array(UpgradeDesk.card_data("rotten_shield").needs).contains(["catch_combo"])
	# The merging cards are chapter 3's, dealt with the wide sheet their projector chains are on.
	var ids: Array = UpgradeDesk.CARDS.map(func(c: Dictionary) -> String: return c.id)
	for id: String in ["coin_merge", "token_merge"]:
		assert_array(UpgradeDesk.card_data(id).needs).contains(["big_ideas"])
		assert_int(ids.find(id)).is_greater(ids.find("market_intelligence"))
	assert_array(UpgradeDesk.card_data("token_merge").needs).contains(["token_recovery"])
	assert_int(UpgradeDesk.card_data("cash_holding").price).is_equal(10000)
	assert_int(UpgradeDesk.card_data("condense").price).is_equal(30000)


func test_the_research_light_card_is_an_optional_findings_card_dealt_with_bribery_after_structured_farm() -> void:
	var card := UpgradeDesk.card_data("research_light")
	assert_array(UpgradeDesk.Events.DRY_LEFT).contains(["research_light"])
	assert_array(card.needs).contains_exactly_in_any_order(["structured_farm", "negotiation"])
	var bill := UpgradeDesk.costs(card)
	assert_int(bill.findings).is_between(20000, 30000)
	assert_int(bill.size()).is_equal(1)  # Findings only: coins are what the wait for BRIBERY is short of.
	var german := _german()
	for text: String in [card.title, card.body]:
		assert_bool(german.has(text)).override_failure_message("no German for " + text).is_true()


# ---- Chapter 4, part 0: NUCLEAR ----

const NUCLEAR := ["print_numbers", "critical_mass", "nuclear_research", "inaction", "isotope_seed",
		"enrichment_cascade", "pressure_vessel"]
## Chapter 4's small tree (2026-11-20, reordered 2026-11-28; HALF-LIFE ACCOUNTING and LEAD-LINED STORAGE
## dropped 2026-12-20, their rows open with NUCLEAR RESEARCH): what each card needs.
const NUCLEAR_TREE := {print_numbers = ["stars"], critical_mass = ["stars"],
		nuclear_research = ["critical_mass", "print_numbers"], inaction = ["nuclear_research"], isotope_seed = ["nuclear_research"],
		enrichment_cascade = ["isotope_seed"],
		pressure_vessel = ["enrichment_cascade"]}


## Every card `id` waits for, all the way up its `needs`.
func _ancestors(id: String) -> Array:
	var out := []
	for need: String in UpgradeDesk.card_data(id).get("needs", []):
		out.append(need)
		out.append_array(_ancestors(need))
	return out


func test_the_nuclear_cards_grow_as_a_small_tree_from_the_stars_card() -> void:
	for id: String in NUCLEAR_TREE:
		assert_array(UpgradeDesk.card_data(id).needs).override_failure_message(id).is_equal(NUCLEAR_TREE[id])
	assert_array(NUCLEAR_TREE.keys()).contains_exactly_in_any_order(NUCLEAR)
	# Every card is dealt once its needs are stamped, whatever branch the player takes first.
	var stamped := _all_ids().filter(func(id: String) -> bool: return id not in NUCLEAR)
	for id: String in NUCLEAR:
		assert_bool(id in _next(stamped, 99)).override_failure_message(id).is_true()
		stamped.append(id)


func test_the_stars_card_opens_chapter_four_with_three_forms_the_rockets_first_part_among_them() -> void:
	var stamped := _all_ids().filter(func(id: String) -> bool: return id not in NUCLEAR + ROCKET + ["stars"])
	assert_bool("rocket_engine" in _next(stamped, 99)).is_false()
	stamped.append("stars")
	assert_array(_next(stamped)).is_equal(["rocket_engine", "print_numbers", "critical_mass"])  # The rocket first (user 2026-12-20).


func test_stamping_the_stars_card_puts_the_telescope_at_the_window_with_no_form_of_its_own() -> void:
	assert_dict(UpgradeDesk.card_data(Telescope.CARD)).is_empty()
	var save := SaveGame.new()
	assert_bool(Telescope.bought(save)).is_false()
	save.stamped.append("stars")
	UpgradeDesk.apply("stars", save)
	assert_bool(Telescope.bought(save)).is_true()
	UpgradeDesk.apply("stars", save)  # Never filed twice.
	assert_int(Array(save.stamped).count(Telescope.CARD)).is_equal(1)
	# The stars card says so (translated).
	var card := UpgradeDesk.card_data("stars")
	assert_str(card.body).contains("telescope")
	assert_bool(_german().has(card.body)).override_failure_message("no German for " + card.body).is_true()


func test_a_save_past_the_stars_card_from_when_the_telescope_was_its_own_form_has_the_telescope() -> void:
	var old := SaveGame.new()
	old.stamped = PackedStringArray(["stars"])
	old.offered = PackedStringArray(["print_numbers", Telescope.CARD])  # Its form still in the tray.
	UpgradeDesk.migrate(old)
	assert_bool(Telescope.bought(old)).is_true()
	var fresh := SaveGame.new()  # Not there yet: no telescope.
	UpgradeDesk.migrate(fresh)
	assert_bool(Telescope.bought(fresh)).is_false()


func test_critical_mass_comes_before_nuclear_research() -> void:
	var stamped := _all_ids().filter(func(id: String) -> bool: return id not in NUCLEAR)
	stamped.append("print_numbers")
	assert_array(_next(stamped, 99)).contains(["critical_mass"])
	assert_array(_next(stamped, 99)).not_contains(["nuclear_research"])
	stamped.append("critical_mass")
	assert_array(_next(stamped, 99)).contains(["nuclear_research"])
	stamped.erase("print_numbers")  # And only once PRINT LARGER NUMBERS is too: past it the numbers outgrow the drums.
	assert_array(_next(stamped, 99)).not_contains(["nuclear_research"])


func test_the_hours_cards_cost_more_in_the_order_the_player_meets_them() -> void:
	var path := ["print_numbers", "critical_mass", "nuclear_research", "isotope_seed"]
	for i in range(1, path.size()):
		assert_int(UpgradeDesk.card_data(path[i]).price).override_failure_message(path[i]) \
				.is_greater(UpgradeDesk.card_data(path[i - 1]).price)


func test_after_nuclear_research_two_or_three_nuclear_forms_lie_in_the_tray_at_once() -> void:
	var stamped := _all_ids().filter(func(id: String) -> bool: return id not in NUCLEAR)
	stamped.append_array(["print_numbers", "critical_mass", "nuclear_research"])
	assert_array(_next(stamped)).contains(["inaction", "isotope_seed"])
	stamped.append_array(["inaction", "isotope_seed"])
	assert_array(_next(stamped)).contains(["enrichment_cascade"])


func test_the_chapter_4_tray_offers_two_or_more_forms_most_of_the_way_to_the_launch_and_the_last_join() -> void:
	# A player who always stamps the cheapest form on offer (coins), from the stars card to PRESSURE
	# VESSEL and the launch's paperwork; the camps' form left aside.
	var save := SaveGame.new()
	save.stamped = PackedStringArray(_all_ids().filter(func(id: String) -> bool:
		return id not in NUCLEAR + ROCKET + [UpgradeDesk.LAUNCH_CARD] + SURVEY + FINALE))
	save.stamped.append(BanditCamp.CARD)
	save.rocket_assembled = PackedStringArray(ROCKET)
	var steps := 0
	var two_or_more := 0
	while true:
		var dealt := _next(save.stamped, UpgradeDesk.OFFERED, save)
		if dealt.is_empty():
			break
		steps += 1
		two_or_more += 1 if dealt.size() >= 2 else 0
		dealt.sort_custom(func(a: String, b: String) -> bool: return UpgradeDesk.card_data(a).price < UpgradeDesk.card_data(b).price)
		save.stamped.append(dealt[0])
	assert_int(steps).is_equal(NUCLEAR.size() + ROCKET.size() + 1)
	assert_float(float(two_or_more) / steps).is_greater(0.6)


func test_printing_larger_numbers_lets_the_purse_hold_two_and_a_half_times_as_much() -> void:
	var save := SaveGame.new()
	save.coin_limit = 16000000
	UpgradeDesk.apply("print_numbers", save)
	assert_int(save.coin_limit).is_equal(40000000)


func test_each_nuclear_card_fits_the_limits_the_cards_and_nodes_before_it_give() -> void:
	# Coins: $16M until print_numbers, $40M from it; Findings: chapter 3's ¶900K before the decay archive (nuclear_research).
	for id: String in ["print_numbers", "critical_mass"]:  # Dealt together by the stars card: either may come first.
		assert_int(UpgradeDesk.card_data(id).price).override_failure_message(id).is_less_equal(16000000)
	for id: String in ["critical_mass", "nuclear_research"]:
		assert_int(UpgradeDesk.card_data(id).price).override_failure_message(id).is_less_equal(40000000)
	for id: String in ["critical_mass", "nuclear_research"]:
		assert_int(UpgradeDesk.card_data(id).get("also", {}).get("findings", 0)).override_failure_message(id).is_less(900000)
	for id: String in NUCLEAR.slice(1):
		var bill := UpgradeDesk.costs(UpgradeDesk.card_data(id))
		assert_int(bill.get("findings", 0)).override_failure_message(id).is_less(10000000)
		# More than 999,999 cabbages only behind NUCLEAR RESEARCH (its LEAD LINING takes the store past that).
		var lined := "nuclear_research" in _ancestors(id)
		assert_int(bill.get("stock", 0)).override_failure_message(id).is_less(10000000 if lined else 999999)


func test_nuclear_research_also_takes_eighty_thousand_cabbages_from_the_store() -> void:
	assert_int(UpgradeDesk.costs(UpgradeDesk.card_data("nuclear_research")).get("stock", 0)).is_equal(80000)


func test_no_nuclear_card_is_a_priority_form_while_chapter_4_has_no_end_card() -> void:
	for id: String in NUCLEAR:
		assert_bool(UpgradeDesk.card_data(id).get("priority", false)).override_failure_message(id).is_false()
	assert_dict(UpgradeDesk.card_data("star_programme")).is_empty()


# ---- Chapter 4, part 1: the ROCKET ----

## The part cards, bottom to top (entities/rocket/ uses the same ids).
const ROCKET := ["rocket_engine", "rocket_fins", "rocket_tank_lower", "rocket_tank_upper", "rocket_guidance", "rocket_nose"]


func test_the_six_rocket_part_cards_exist_bottom_to_top_in_the_queue() -> void:
	assert_array(UpgradeDesk.ROCKET_PARTS).is_equal(ROCKET)
	var ids := _all_ids()
	for i in ROCKET.size():
		assert_dict(UpgradeDesk.card_data(ROCKET[i])).override_failure_message(ROCKET[i]).is_not_empty()
		if i > 0:
			assert_int(ids.find(ROCKET[i])).is_greater(ids.find(ROCKET[i - 1]))
	# The rocket starts first (user 2026-12-20): the engine and fins before PRINT LARGER NUMBERS, the rest
	# right after NUCLEAR RESEARCH (which they need) and before the hour's other cards.
	assert_int(ids.find(ROCKET[1])).is_less(ids.find("print_numbers"))
	assert_int(ids.find(ROCKET[2])).is_greater(ids.find("nuclear_research"))
	assert_int(ids.find(ROCKET[5])).is_less(ids.find("inaction"))


func test_the_first_rocket_part_needs_the_stars_card_that_brings_the_telescope_and_each_next_part_the_one_before_it() -> void:
	assert_array(UpgradeDesk.card_data(ROCKET[0]).needs).is_equal(["stars"])
	for i in range(1, ROCKET.size()):
		assert_array(UpgradeDesk.card_data(ROCKET[i]).needs).override_failure_message(ROCKET[i]).contains([ROCKET[i - 1]])


func test_the_rocket_is_complete_before_the_nuclear_hours_second_half() -> void:
	# The space stage runs beside the nuclear hour: no part waits for a card after CRITICAL MASS.
	var late := ["isotope_seed", "enrichment_cascade", "pressure_vessel"]
	for id: String in ROCKET:
		for need: String in _ancestors(id):
			assert_bool(need in late).override_failure_message("%s waits for %s" % [id, need]).is_false()


func test_each_rocket_part_costs_more_coins_than_the_one_before_it() -> void:
	for i in range(1, ROCKET.size()):
		assert_int(UpgradeDesk.card_data(ROCKET[i]).price).override_failure_message(ROCKET[i]) 				.is_greater(UpgradeDesk.card_data(ROCKET[i - 1]).price)


func test_every_rocket_part_also_costs_more_cabbages_than_the_one_before_it() -> void:
	var stock := 0
	for id: String in ROCKET:
		var bill := UpgradeDesk.costs(UpgradeDesk.card_data(id))
		assert_int(bill.get("stock", 0)).override_failure_message(id).is_greater(stock)
		stock = bill.stock
	# Felt, never a wall: no part asks for more than a tenth of the store chapter 4 starts with.
	assert_int(stock).is_less_equal(99999)


func test_a_rocket_part_is_dealt_beside_two_open_nuclear_cards() -> void:
	var stamped := _all_ids().filter(func(id: String) -> bool: return id not in NUCLEAR + ROCKET)
	stamped.append_array(["print_numbers", "critical_mass", "nuclear_research", "rocket_engine", "rocket_fins"])
	# The next part first (the rocket starts first, user 2026-12-20), then INACTION IS ALSO A DECISION.
	assert_array(_next(stamped)).is_equal(["rocket_tank_lower", "inaction", "isotope_seed"])
	stamped.append("inaction")
	assert_array(_next(stamped)).is_equal(["rocket_tank_lower", "isotope_seed"])


## Everything stamped but the launch's paperwork, the survey and the finale, `on` parts on the pad.
func _on_the_pad(on: int) -> SaveGame:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(_all_ids().filter(func(id: String) -> bool: return id not in [UpgradeDesk.LAUNCH_CARD] + SURVEY + FINALE))
	save.rocket_assembled = PackedStringArray(ROCKET.slice(0, on))
	return save


func test_launch_authorisation_is_dealt_once_the_nose_cone_is_stamped_but_stamped_only_once_all_six_parts_are_on_the_pad() -> void:
	var save := _on_the_pad(0)
	var unstamped := Array(save.stamped).filter(func(id: String) -> bool: return id != "rocket_nose")
	assert_array(_next(unstamped, 99, save)).not_contains([UpgradeDesk.LAUNCH_CARD])
	assert_array(_next(save.stamped, 99, save)).contains([UpgradeDesk.LAUNCH_CARD])
	var launch := UpgradeDesk.card_data(UpgradeDesk.LAUNCH_CARD)
	assert_bool(UpgradeDesk.share_reached(launch, _on_the_pad(5))).is_false()
	assert_bool(UpgradeDesk.share_reached(launch, _on_the_pad(6))).is_true()
	save = _on_the_pad(6)
	assert_array(_next(save.stamped, 99, save)).contains([UpgradeDesk.LAUNCH_CARD])
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data(UpgradeDesk.LAUNCH_CARD))).is_empty()  # The stamp is the price.
	assert_array(UpgradeDesk.card_data("survey_drone").needs).contains([UpgradeDesk.LAUNCH_CARD])
	var german := _german()
	var card := UpgradeDesk.card_data(UpgradeDesk.LAUNCH_CARD)
	for text: String in [card.title, card.body]:
		assert_bool(german.has(text)).override_failure_message("no German for " + text).is_true()


func test_launch_authorisation_prints_that_it_needs_the_rocket_built_until_all_six_parts_are_on_the_pad() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var launch := UpgradeDesk.card_data(UpgradeDesk.LAUNCH_CARD)
	assert_str(UpgradeDesk.share_wait(launch, _on_the_pad(5))).is_equal("NEEDS THE ROCKET BUILT ON THE PAD")
	assert_str(UpgradeDesk.share_wait(launch, _on_the_pad(6))).is_empty()
	TranslationServer.set_locale("de")
	assert_str(UpgradeDesk.share_wait(launch, _on_the_pad(2))).is_equal("BENÖTIGT DIE FERTIGE RAKETE AUF DER STARTRAMPE")
	TranslationServer.set_locale(locale)


func test_the_self_replication_clause_says_every_planet_builds_its_own_rockets_and_hires_its_own_interns() -> void:
	var body: String = UpgradeDesk.card_data("replication_clause").body
	assert_str(body).contains("builds its own rockets").contains("hires its own interns").not_contains("drone")
	var german: String = _german()[body]
	assert_str(german).contains("Raketen").contains("Praktikanten")


func test_an_old_launched_save_has_its_launch_authorisation_filed() -> void:
	var save := _on_the_pad(6)
	UpgradeDesk.migrate(save)
	assert_array(Array(save.stamped)).not_contains([UpgradeDesk.LAUNCH_CARD])  # Not launched: it is dealt.
	save.rocket_launched = true
	UpgradeDesk.migrate(save)
	assert_array(Array(save.stamped)).contains([UpgradeDesk.LAUNCH_CARD])


func test_every_rocket_part_card_has_english_and_german_text() -> void:
	var german := _german()
	for id: String in ROCKET:
		var card := UpgradeDesk.card_data(id)
		for text: String in [card.title, card.body]:
			assert_bool(german.has(text)).override_failure_message("no German for " + text).is_true()


## Whether projector node `id` (or one above it) waits for a chapter 4 card.
func _nuclear_node(id: String) -> bool:
	var node := Projector.node_data(id)
	return node.get("needs", []).any(func(card: String) -> bool: return card in NUCLEAR) \
			or (node.parent != "" and _nuclear_node(node.parent))


# ---- Chapter 4, part 2: THE SURVEY ----

const SURVEY := ["survey_drone", "replication_clause", "standing_orders", "extended_survey", "allotments", "rezone_sun",
		"acquire_galaxy", "drone_spec", "agile", "station_stalk"]


## Everything stamped but the survey cards, the rocket launched.
func _launched() -> SaveGame:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(_all_ids().filter(func(id: String) -> bool: return id not in SURVEY + FINALE))
	save.rocket_launched = true
	return save


func test_nothing_waits_on_the_survey_before_the_launch() -> void:
	var save := _launched()
	save.rocket_launched = false
	assert_array(_next(save.stamped, 99, save)).not_contains(["survey_drone"])
	assert_bool(UpgradeDesk.survey_waiting(save)).is_false()


## `save` on the SYSTEM board with its first `ours` bodies ours (Earth first).
func _bodies(save: SaveGame, ours: int) -> SaveGame:
	var board := PackedByteArray()
	board.resize(13)
	for i in ours:
		board[i] = Survey.OURS
	save.survey_owner = board
	return save


func test_a_count_gated_card_shows_before_its_count_is_reached() -> void:
	var save := _bodies(_launched(), 1)  # Earth alone.
	save.stamped.append("survey_drone")
	assert_array(_next(save.stamped, 99, save)).contains(["replication_clause"])
	assert_bool(UpgradeDesk.survey_waiting(save)).is_true()  # It lies in the tray, waiting: the telescope nods.
	_bodies(save, 2)  # The Moon is ours.
	assert_bool(UpgradeDesk.survey_waiting(save)).is_false()
	# The count is only checked, never spent: the card costs Findings and cabbages.
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("replication_clause"))).is_equal({findings = 200000, stock = 40000})


func test_every_survey_card_drains_findings_and_cabbages_and_never_money() -> void:
	# Free paperwork aside (user 2026-12-20): the manual intern sends take the money; the cards are a
	# drain of Findings and cabbages, each a few minutes or more of the real save's ~¶156K a minute.
	for id: String in SURVEY:
		var costs := UpgradeDesk.costs(UpgradeDesk.card_data(id))
		if costs.is_empty():
			continue
		assert_dict(costs).override_failure_message(id).contains_keys(["findings", "stock"]).not_contains_keys(["coins"])
		assert_int(costs.findings).override_failure_message(id).is_greater_equal(200000)


func test_a_count_gated_card_cannot_be_stamped_until_the_count_is_reached() -> void:
	var card := UpgradeDesk.card_data("replication_clause")
	assert_bool(UpgradeDesk.share_reached(card, _bodies(SaveGame.new(), 1))).is_false()
	assert_bool(UpgradeDesk.share_reached(card, _bodies(SaveGame.new(), 2))).is_true()
	assert_bool(UpgradeDesk.share_reached(UpgradeDesk.card_data("rocket_nose"), SaveGame.new())).is_true()  # No count, no wait.


func test_a_count_gated_card_prints_its_count_until_it_is_met() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var save := _bodies(SaveGame.new(), 1)
	assert_str(UpgradeDesk.share_wait(UpgradeDesk.card_data("replication_clause"), save)).is_equal("PLANETS: 1/2")
	assert_str(UpgradeDesk.share_wait(UpgradeDesk.card_data("station_stalk"), save)).is_equal("GALAXIES: 0/1")
	save.universe_owned = 0.1  # 2 billion galaxies' worth.
	assert_str(UpgradeDesk.share_wait(UpgradeDesk.card_data("station_stalk"), save)).is_empty()
	assert_str(UpgradeDesk.share_wait(UpgradeDesk.card_data("drone_spec"), SaveGame.new())).is_empty()  # No count.
	TranslationServer.set_locale("de")
	assert_str(UpgradeDesk.share_wait(UpgradeDesk.card_data("replication_clause"), _bodies(SaveGame.new(), 1))).is_equal("PLANETEN: 1/2")
	TranslationServer.set_locale(locale)


func test_survey_cards_count_planets_then_systems_then_galaxies_at_the_tape_places_of_the_plan() -> void:
	# SYSTEM's cards count bodies (tools/survey_sim.py's run: the count when the plan's place is reached);
	# the later ones the plan's place (section 7's column, 10^p converted Earths) in systems or galaxies.
	var planets := {replication_clause = 2, extended_survey = 3, allotments = 9, rezone_sun = 11}
	for id: String in planets:
		assert_int(UpgradeDesk.card_data(id).get("planets", 0)).override_failure_message(id).is_equal(planets[id])
	var office := UpgradeDesk.card_data("station_stalk")  # THE HEAD OFFICE: one whole galaxy, the GALAXY board filed.
	assert_str(SurveyGate.unit_of(office)).is_equal("galaxies")
	assert_int(office.galaxies).is_equal(1)

func test_every_stampable_survey_card_comes_but_only_one_still_short_of_its_count() -> void:
	var save := _bodies(_launched(), 13)  # Every planet ours: EXTENDED SURVEY and ORBITAL ALLOTMENTS can both be stamped.
	save.stamped.append_array(["survey_drone", "replication_clause"])
	assert_array(_next(save.stamped, 99, save)).contains(["extended_survey", "allotments"])
	_bodies(save, 2)  # Both short of their planets: one waits in the tray, the other behind it.
	var dealt := _next(save.stamped, 99, save)
	assert_int(dealt.filter(func(id: String) -> bool: return id in SURVEY).size()).is_equal(1)
	assert_array(dealt).contains(["extended_survey"])
	# The one on offer keeps its place when one earlier in the queue opens beside it.
	save.offered = PackedStringArray(["allotments"])
	dealt = _next(save.stamped, 99, save)
	assert_array(dealt).contains(["allotments"])
	assert_array(dealt).not_contains(["extended_survey"])
	save.stamped.append("allotments")
	assert_array(_next(save.stamped, 99, save)).contains(["extended_survey"])


func test_a_survey_card_short_of_its_share_never_keeps_a_stampable_one_off_the_desk() -> void:
	var save := _launched()
	save.stamped.append_array(SURVEY.slice(0, SURVEY.find("drone_spec") + 1))
	save.survey_tier = 1
	save.battles_won = 8  # AGILE TRANSFORMATION is ready.
	var dealt := _next(save.stamped, 99, save)
	assert_array(dealt).contains(["agile"])
	assert_array(dealt).not_contains(["station_stalk"])  # THE HEAD OFFICE waits for the UNIVERSE turn.


func test_the_launch_files_the_survey_drone_stamped_so_no_free_form_waits_on_the_desk() -> void:
	var save := _launched()
	save.rocket_launched = false
	UpgradeDesk.launch(save)
	assert_bool(save.rocket_launched).is_true()
	assert_array(Array(save.stamped)).contains(["survey_drone"])
	assert_array(_next(save.stamped, 99, save)).not_contains(["survey_drone"])
	assert_array(_next(save.stamped, 99, save)).contains(["replication_clause"])  # The survey's first form follows.
	UpgradeDesk.launch(save)
	assert_int(Array(save.stamped).count("survey_drone")).is_equal(1)  # Never twice.


func test_an_old_launched_save_gets_its_survey_drone_stamped_but_never_before_the_launch() -> void:
	var save := _launched()
	UpgradeDesk.migrate(save)
	assert_array(Array(save.stamped)).contains(["survey_drone"])
	save = _launched()
	save.rocket_launched = false
	UpgradeDesk.migrate(save)
	assert_array(Array(save.stamped)).not_contains(["survey_drone"])


func test_standing_orders_are_not_dealt_before_the_survey_reaches_galaxy() -> void:
	# SYSTEM is played by hand: the autopilot's card waits for the dial to turn, however far the tape is.
	var save := _launched()
	save.stamped.append_array(["survey_drone", "replication_clause", "extended_survey", "allotments", "rezone_sun"])
	save.universe_owned = 1.0
	save.survey_tier = 0
	assert_array(_next(save.stamped, 99, save)).not_contains(["standing_orders"])
	assert_bool(UpgradeDesk.survey_waiting(save)).is_true()  # The telescope nods: something is coming.
	save.survey_tier = 1
	save.stamped.append_array([UpgradeDesk.GALAXY_CARD, "drone_spec"])
	assert_array(_next(save.stamped, 99, save)).contains(["standing_orders"])


func test_every_survey_card_has_english_and_german_text() -> void:
	var german := _german()
	for id: String in SURVEY:
		var card := UpgradeDesk.card_data(id)
		for text: String in [card.title, card.body]:
			assert_bool(german.has(text)).override_failure_message("no German for " + text).is_true()


func test_the_galaxy_card_is_dealt_once_the_system_seals_and_only_its_stamp_turns_the_survey() -> void:
	var save := _launched()
	save.stamped.append_array(SURVEY.slice(0, SURVEY.find("rezone_sun") + 1))
	assert_array(_next(save.stamped, 99, save)).not_contains([UpgradeDesk.GALAXY_CARD])  # The Sun not ours yet.
	assert_bool(UpgradeDesk.survey_waiting(save)).is_true()  # The telescope nods: finish the system.
	save.survey_sealed = true
	assert_array(_next(save.stamped, 99, save)).contains([UpgradeDesk.GALAXY_CARD])
	assert_bool(UpgradeDesk.tier_turns(save, 0)).is_false()  # Sealed, SYSTEM waits for the stamp.
	assert_bool(UpgradeDesk.tier_turns(save, 1)).is_true()  # GALAXY files itself as before.
	save.stamped.append(UpgradeDesk.GALAXY_CARD)
	assert_bool(UpgradeDesk.tier_turns(save, 0)).is_true()
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data(UpgradeDesk.GALAXY_CARD))).is_empty()
	assert_array(UpgradeDesk.card_data("drone_spec").needs).contains([UpgradeDesk.GALAXY_CARD])


func test_an_old_save_past_the_system_has_its_galaxy_card_filed() -> void:
	var save := _launched()
	save.stamped.append_array(SURVEY.slice(0, SURVEY.find("rezone_sun") + 1))
	UpgradeDesk.migrate(save)
	assert_array(Array(save.stamped)).not_contains([UpgradeDesk.GALAXY_CARD])
	save.survey_tier = 1
	UpgradeDesk.migrate(save)
	assert_array(Array(save.stamped)).contains([UpgradeDesk.GALAXY_CARD])


## A GALAXY board's desk: everything up to ACQUISITION: THE MILKY WAY stamped, the survey turned to
## GALAXY, no share yet (so no `pct` card is due).
func _galaxy() -> SaveGame:
	var save := _launched()
	save.stamped.append_array(SURVEY.slice(0, SURVEY.find(UpgradeDesk.GALAXY_CARD) + 1))
	save.survey_tier = 1
	return save


func test_drone_specification_is_not_dealt_before_the_survey_turns_to_the_galaxy() -> void:
	var save := _galaxy()
	save.survey_tier = 0
	assert_array(_next(save.stamped, 99, save)).not_contains(["drone_spec"])
	assert_bool(UpgradeDesk.survey_waiting(save)).is_true()
	save.survey_tier = 1
	assert_array(_next(save.stamped, 99, save)).contains(["drone_spec"])
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("drone_spec"))).is_equal({findings = 900000, stock = 200000})


func test_an_old_save_that_stamped_file_the_incidents_still_loads_and_plays_on() -> void:
	var save := _galaxy()
	save.stamped.append_array(["drone_spec", "file_incidents"])
	save.offered = PackedStringArray(["file_incidents"])
	UpgradeDesk.migrate(save)
	save.battles_won = 8
	var dealt := _next(save.stamped, 99, save)
	assert_array(dealt).contains(["agile"]).not_contains(["file_incidents"])
	assert_dict(UpgradeDesk.card_data("file_incidents")).is_empty()  # Skipped on the spike, like the other retired ids.


func test_agile_transformation_is_not_dealt_before_eight_battles_won() -> void:
	var save := _galaxy()
	save.stamped.append_array(["drone_spec"])
	save.battles_won = 7
	assert_array(_next(save.stamped, 99, save)).not_contains(["agile"])
	save.battles_won = 8
	assert_array(_next(save.stamped, 99, save)).contains(["agile"])
	# The battles are only counted, never spent.
	assert_dict(UpgradeDesk.costs(UpgradeDesk.card_data("agile"))).is_equal({findings = 1250000, stock = 250000})


func test_the_head_office_is_one_card_dealt_at_the_universe_turn() -> void:
	var save := _galaxy()
	save.stamped.append("drone_spec")
	save.universe_owned = 1.0  # Every share met: only the tier holds it back.
	assert_array(_next(save.stamped, 99, save)).not_contains(["station_stalk"])  # GALAXY: the station is never seen.
	save.survey_tier = 2
	assert_array(_next(save.stamped, 99, save)).contains(["station_stalk"])
	assert_str(UpgradeDesk.card_data("station_stalk").title).is_equal("THE HEAD OFFICE")
	for retired: String in ["station_heart", "station_leaves", "standing_directive", "sweeping_reforms"]:
		assert_bool(UpgradeDesk.card_data(retired).is_empty()).override_failure_message(retired).is_true()


func test_a_save_that_stamped_the_retired_head_office_cards_still_deals_the_rest() -> void:
	var save := _galaxy()
	save.stamped.append_array(["drone_spec", "station_heart", "station_leaves"])
	save.survey_tier = 2
	save.universe_owned = 1.0
	assert_array(_next(save.stamped, 99, save)).contains(["station_stalk"])


## A UNIVERSE board's desk: everything up to THE HEAD OFFICE stamped, the survey turned to UNIVERSE, no share.
func _universe() -> SaveGame:
	var save := _launched()
	save.stamped.append_array(SURVEY.slice(0, SURVEY.find("station_stalk") + 1))
	save.survey_tier = 2
	return save


func test_the_telescope_nods_while_a_survey_card_waits_for_its_battles() -> void:
	var save := _universe()
	save.stamped.remove_at(save.stamped.find("agile"))
	save.battles_won = 7
	assert_bool(UpgradeDesk.survey_waiting(save)).is_true()  # Only AGILE TRANSFORMATION is left, one win short.
	save.battles_won = 8
	assert_bool(UpgradeDesk.survey_waiting(save)).is_false()


func test_a_card_gated_on_the_survey_being_done_waits_for_survey_done_not_the_share() -> void:
	var card := {id = "after_survey", done = true}
	var save := SaveGame.new()
	assert_bool(UpgradeDesk.timed(card)).is_true()
	save.universe_owned = 100.0  # The share alone never deals it.
	assert_bool(UpgradeDesk.due(card, save)).is_false()
	save.survey_done = true
	assert_bool(UpgradeDesk.due(card, save)).is_true()


# ---- THE FINALE (research/chapter4-survey.md §6, slice 4) ----

## The memo chain, FINAL DIRECTIVE and chapter 5's gun card, in the order they are dealt.
const FINALE := ["memo_1", "memo_2", "memo_3", "memo_4", "memo_5", "final_directive", "cabbage_gun"]


## THE SURVEY complete: every survey card stamped, the survey done.
func _survey_done() -> SaveGame:
	var save := _universe()
	save.universe_owned = 100.0
	save.survey_done = true
	return save


func test_the_five_memos_deal_in_order_and_the_last_deals_the_final_directive() -> void:
	var save := _survey_done()
	save.survey_done = false
	assert_array(_next(save.stamped, 99, save)).not_contains(["memo_1"])  # 100% of the share alone deals nothing.
	save.survey_done = true
	for k in 6:
		var dealt := _next(save.stamped, 99, save)
		assert_str(dealt[0]).override_failure_message("step %d" % k).is_equal(FINALE[k])  # First in the queue.
		for later: String in FINALE.slice(k + 1):
			assert_array(dealt).override_failure_message("step %d" % k).not_contains([later])
		assert_int(UpgradeDesk.costs(UpgradeDesk.card_data(FINALE[k])).size()).is_equal(0)  # Free.
		save.stamped.append(FINALE[k])


func test_the_finale_never_waits_behind_an_unbought_survey_card() -> void:
	var save := _survey_done()
	save.stamped.remove_at(save.stamped.find("agile"))
	save.offered = PackedStringArray(["agile"])  # A survey card on offer, never bought.
	save.battles_won = 8  # Its share reached: it could be stamped any time.
	assert_array(_next(save.stamped, 99, save)).contains(["memo_1", "agile"])
	assert_str(_next(save.stamped, 1, save)[0]).is_equal("memo_1")  # The finale's paper is dealt first.


func test_the_gun_card_waits_until_the_final_directive_has_played_out() -> void:
	var save := _survey_done()
	save.stamped.append_array(FINALE.slice(0, 6))
	assert_array(_next(save.stamped, 99, save)).not_contains(["cabbage_gun"])  # Stamped, still playing.
	save.finale_done = true
	assert_str(_next(save.stamped, 99, save)[0]).is_equal(UpgradeDesk.Events.GUN_CARD)


func test_a_full_tray_makes_room_for_the_finale_papers() -> void:
	var save := _survey_done()
	save.stamped.remove_at(save.stamped.find("civil_unrest"))
	save.offered = PackedStringArray(["civil_unrest", "farm_shortcut", "coin_merge"])
	assert_bool(UpgradeDesk.pushes_in(save)).is_true()
	save.offered = PackedStringArray(["memo_1", "farm_shortcut", "coin_merge"])
	assert_bool(UpgradeDesk.pushes_in(save)).is_false()  # On offer already.
	save.survey_done = false
	save.offered = PackedStringArray(["civil_unrest", "farm_shortcut", "coin_merge"])
	assert_bool(UpgradeDesk.pushes_in(save)).is_false()  # Nothing of the finale due.


func test_the_former_staffs_memos_are_typed_crooked_on_plain_dyed_stock_and_the_boards_is_not() -> void:
	for id: String in FINALE:
		var card := UpgradeDesk.card_data(id)
		assert_bool(card.get("priority", false)).override_failure_message(id).is_true()
		assert_object(UpgradeCard.paper_of(card)).override_failure_message(id).is_not_same(UpgradeCard.SPACE_MATERIAL)
		assert_bool(card.get("crooked", false)).override_failure_message(id).is_equal(id in ["memo_1", "memo_2", "memo_3", "memo_4"])


func test_the_boards_memo_states_the_policy_line() -> void:
	assert_str(UpgradeDesk.card_data("memo_5").body).contains("THE HEAD OFFICE DOES NOT FIRE ON THE HEAD OFFICE.")


func test_every_finale_paper_reads_in_english_and_german() -> void:
	var german := _german()
	for id: String in FINALE:
		var card := UpgradeDesk.card_data(id)
		var texts: Array = [card.title, card.body]
		if card.has("form"):
			texts.append(card.form)
		for text: String in texts:
			assert_bool(german.has(text)).override_failure_message("no German for " + text).is_true()
			assert_bool(text.to_lower().contains("unit")).override_failure_message(id + " says units").is_false()


func test_no_card_dealt_before_the_family_farm_costs_more_than_the_desk_limits() -> void:
	var cards: Array[String] = preload("res://tests/entities/projector/projector_test.gd").before_the_farm()
	assert_bool(cards.has("golden_lamp")).is_true()  # ¶1,000: just fits the desk archive.
	assert_bool(cards.has("mat_allowance")).is_true()
	for id: String in cards:
		var bill := UpgradeDesk.costs(UpgradeDesk.card_data(id))
		for field: StringName in SaveGame.LIMITS:
			assert_int(int(bill.get(String(field), 0))).override_failure_message("%s: %s" % [id, field]) \
					.is_less_equal(SaveGame.DESK_LIMITS[field])


## Chapter 4 and 5's desk forms (the nuclear hour, the rocket, the survey, the finale) and CIVIL UNREST.
static func _chapter_4_and_5_cards() -> Array:
	var ids := UpgradeDesk.CARDS.map(func(card: Dictionary) -> String: return card.id)
	var out := UpgradeDesk.CARDS.slice(ids.find("print_numbers"), ids.find("cabbage_gun") + 1)
	out.append(UpgradeDesk.card_data("civil_unrest"))
	return out


func test_chapter_4_and_5_forms_have_no_grey_flavour_line_in_any_language_only_the_staff_letters_keep_theirs() -> void:
	var locale := TranslationServer.get_locale()
	for lang in GameLocales.all():
		TranslationServer.set_locale(lang)
		for card: Dictionary in _chapter_4_and_5_cards():
			var text := TranslationServer.translate(card.body)
			# The finale's letters (a `form` of their own) keep the letter on top of their one effect line.
			var flavour := PaperNote.flavour_split(text)[0]
			if card.has("form"):
				assert_int(text.count("\n")).override_failure_message("%s %s" % [lang, card.id]).is_equal(1)
			else:
				assert_str(flavour).override_failure_message("%s %s: %s" % [lang, card.id, flavour]).is_empty()
	TranslationServer.set_locale(locale)


func test_a_chapter_4_or_5_form_says_what_it_does_in_under_190_english_characters() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	for card: Dictionary in _chapter_4_and_5_cards():
		var effect := PaperNote.flavour_split(TranslationServer.translate(card.body))[1]
		assert_int(effect.length()).override_failure_message("%s: %s" % [card.id, effect]).is_less(190)
	TranslationServer.set_locale(locale)

func test_the_approved_list_lifts_its_papers_off_the_spike_and_drops_them_back_on_close() -> void:
	SaveManager.save = SaveGame.new()
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	var lift := desk.get_node("Pickup") as SoundCue
	var drop := desk.get_node("Land") as SoundCue
	desk._open_approved()
	assert_bool(lift.playing).is_true()
	assert_bool(drop.playing).is_false()
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	desk._input(esc)
	assert_bool(drop.playing).is_true()
	_step(UiFeel.PANEL_OUT + 0.01)
	assert_bool((desk.get_node("Approved") as CanvasLayer).visible).is_false()


func test_hovering_the_reminder_slip_rustles_like_a_form_in_the_tray() -> void:
	SaveManager.save = SaveGame.new()
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	var rustle := desk.get_node("Hover") as SoundCue
	desk._on_slip_hover(true)
	assert_bool(rustle.playing).is_true()


func test_the_hovered_papers_start_lays_it_corner_on_corner_over_its_card_on_screen() -> void:
	var rest := Rect2(700, 300, 800, 500)
	# A card seen at an angle: a slanted parallelogram, smaller than the paper.
	var quad := PackedVector2Array([Vector2(100, 600), Vector2(260, 610), Vector2(250, 700), Vector2(90, 690)])
	var fit := UpgradeDesk.quad_fit(rest, quad)
	var corners := [rest.position, Vector2(rest.end.x, rest.position.y), rest.end, Vector2(rest.position.x, rest.end.y)]
	for i in 4:
		assert_vector(fit * corners[i]).is_equal_approx(quad[i], Vector2.ONE * 0.01)


func _hover_desk() -> Array:
	SaveManager.save = SaveGame.new()
	SaveManager.save.tray_unlocked = true
	SaveManager.save.stamped.append_array(["price_slate", "radio"])  # Three forms in the tray.
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.look_at_from_position(Vector3(0.5, 2.0, 1.5), Vector3(0.0, 0.75, 0.0))
	camera.make_current()
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	var card := desk._offered[0]
	card.position = desk._slot(0)
	return [desk, card, camera]


func _on_card(desk: UpgradeDesk, card: UpgradeCard, camera: Camera3D) -> Transform2D:
	var paper := card.get_node("Look/Paper") as MeshInstance3D
	var size: Vector2 = desk.get_node("Note/Center/Paper").get_combined_minimum_size()
	var rest := UpgradeDesk.rest_rect(desk._note.size, size)
	return UpgradeDesk.quad_fit(rest, UpgradeDesk.screen_quad(camera, paper.global_transform, (paper.mesh as PlaneMesh).size))


func test_a_hovered_cards_paper_lifts_out_of_the_card_and_comes_to_rest_mid_screen() -> void:
	var parts := _hover_desk()
	var desk: UpgradeDesk = parts[0]
	var card: UpgradeCard = parts[1]
	desk._on_card_hover(card, true, false)
	var layer := desk.get_node("Note") as CanvasLayer
	var start := layer.transform
	assert_vector(start.origin).is_equal_approx(_on_card(desk, card, parts[2]).origin, Vector2.ONE * 2.0)
	assert_float(start.x.length()).is_less(0.6)  # Card-sized, not full size.
	_step(UpgradeDesk.NOTE_GROW)
	assert_bool(layer.transform.is_equal_approx(Transform2D.IDENTITY)).is_true()
	assert_float(desk._note.modulate.a).is_equal_approx(1.0, 0.001)


func test_an_unhovered_cards_paper_drops_back_onto_the_card() -> void:
	var parts := _hover_desk()
	var desk: UpgradeDesk = parts[0]
	var card: UpgradeCard = parts[1]
	desk._on_card_hover(card, true, false)
	_step(UpgradeDesk.NOTE_GROW)
	desk._on_card_hover(card, false, false)
	var back := _on_card(desk, card, parts[2])  # Where the card is as it is let go.
	_step(UpgradeDesk.NOTE_SHRINK)
	var layer := desk.get_node("Note") as CanvasLayer
	assert_vector(layer.transform.origin).is_equal_approx(back.origin, Vector2.ONE * 2.0)
	assert_vector(layer.transform.x).is_equal_approx(back.x, Vector2.ONE * 0.02)
	assert_float(desk._note.modulate.a).is_equal_approx(0.0, 0.001)


func test_hovering_another_card_while_the_paper_is_up_swaps_its_text_in_place_with_a_quick_fade() -> void:
	var parts := _hover_desk()
	var desk: UpgradeDesk = parts[0]
	var other: UpgradeCard = desk._offered[1]
	other.position = desk._slot(1)
	desk._on_card_hover(parts[1], true, false)
	_step(UpgradeDesk.NOTE_GROW)
	desk._on_card_hover(parts[1], false, false)  # The hand leaves one card and finds the next, same frame.
	desk._on_card_hover(other, true, false)
	var layer := desk.get_node("Note") as CanvasLayer
	assert_bool(layer.transform.is_equal_approx(Transform2D.IDENTITY)).is_true()  # Not flown from the new card.
	assert_float(desk._note.modulate.a).is_less(UpgradeDesk.NOTE_SWAP_DIP + 0.001)
	_step(UpgradeDesk.NOTE_FADE)
	assert_bool(layer.transform.is_equal_approx(Transform2D.IDENTITY)).is_true()
	assert_float(desk._note.modulate.a).is_equal_approx(1.0, 0.001)


func test_the_hovered_paper_shows_its_full_text_with_no_blank_sheet_over_it() -> void:
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	var paper := desk.get_node("Note/Center/Paper")
	assert_object(paper.get_node_or_null("Blank")).is_null()
	assert_object(paper.find_child("Scan", true, false)).is_null()


func _count_nodes(node: Node) -> int:
	return node.find_children("*", "", true, false).size()


func test_a_stamp_bursts_ink_and_a_dust_ring_once_on_the_heads_contact_and_a_refused_thud_does_not() -> void:
	var desk := _progress_desk()
	for path: String in ["Press/Ink", "Press/Burst"]:
		var burst: CPUParticles3D = desk.get_node(path)
		assert_bool(burst.one_shot and not burst.emitting).is_true()
	desk._bottom_out()  # Nothing on the pad: a dry thud.
	for path: String in ["Press/Ink", "Press/Burst"]:
		assert_bool((desk.get_node(path) as CPUParticles3D).emitting).override_failure_message(path).is_false()
	desk._on_press = desk._offered[0]
	desk._bottom_out()
	for path: String in ["Press/Ink", "Press/Burst"]:
		assert_bool((desk.get_node(path) as CPUParticles3D).emitting).override_failure_message(path).is_true()


func test_the_stamps_ink_ring_ends_hidden_and_fully_faded() -> void:
	var desk := _progress_desk()
	var ring: MeshInstance3D = desk.get_node("Press/Ring")
	var tween := desk._ring()
	assert_bool(ring.visible).is_true()
	tween.custom_step(UpgradeDesk.RING_TIME + 0.01)
	assert_bool(ring.visible).is_false()
	assert_float((ring.material_override as StandardMaterial3D).albedo_color.a).is_equal(0.0)


func test_a_stamps_impact_creates_no_nodes_and_every_effect_is_short() -> void:
	var desk := _progress_desk()
	var nodes := _count_nodes(desk)
	desk._on_press = desk._offered[0]
	desk._bottom_out()
	assert_bool(SaveManager.save.stamped.has(desk._leaving.id)).is_true()
	assert_int(_count_nodes(desk)).is_equal(nodes)
	for path: String in ["Press/Ink", "Press/Puff", "Press/Burst"]:
		assert_float((desk.get_node(path) as CPUParticles3D).lifetime).is_less_equal(0.4)
	assert_float(UpgradeDesk.RING_TIME).is_less_equal(0.4)


func test_a_form_taps_once_the_first_time_the_bank_covers_it_and_never_again() -> void:
	var desk := _progress_desk()
	var save := SaveManager.save
	save.coins = 0
	desk._tap_affordable(save)
	for card in desk._offered:
		assert_object(card._lifting).override_failure_message(card.id + " tapped while too dear").is_null()
	save.coins = 1000000
	desk._tap_affordable(save)
	for card in desk._offered:
		assert_bool(card._lifting.is_running()).override_failure_message(card.id + " did not tap").is_true()
		card._lifting.kill()
	save.coins = 0  # Dipping under the price and climbing back over it taps no more.
	desk._tap_affordable(save)
	save.coins = 1000000
	desk._tap_affordable(save)
	for card in desk._offered:
		assert_bool(card._lifting.is_valid()).override_failure_message(card.id + " tapped twice").is_false()


func test_the_affordable_tap_is_half_the_first_stamp_nudge() -> void:
	SaveManager.save = SaveGame.new()
	var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("radio")))
	add_child(card)
	card.nudge(Vector3.ZERO, UpgradeDesk.TAP_STRENGTH)
	card._lifting.custom_step(UpgradeCard.NUDGE_OUT)
	assert_float(card._look.position.y).is_equal_approx(UpgradeCard.NUDGE_LIFT * 0.5, 0.0001)


func test_the_approved_list_slides_in_with_its_first_papers_dealt_one_by_one_and_slides_out() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(THROUGH_MINI_TUBE)
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	var shade := desk.get_node("Approved/Shade") as Control
	var rest := shade.position
	desk._open_approved()
	assert_float(shade.modulate.a).is_less(1.0)
	await await_millis(20)
	var papers := desk._papers.get_children()
	assert_float((papers[0] as Control).modulate.a).is_less(1.0)
	assert_float((papers[UpgradeDesk.STAGGERED - 1] as Control).modulate.a).is_equal(0.0)
	assert_float((papers[UpgradeDesk.STAGGERED] as Control).modulate.a).is_equal(1.0)
	_step(UiFeel.PANEL_IN + UpgradeDesk.STAGGER * UpgradeDesk.STAGGERED + 0.01)
	assert_float(shade.modulate.a).is_equal(1.0)
	for paper: Control in papers:
		assert_float(paper.modulate.a).is_equal(1.0)
	desk._close_approved()
	assert_bool((desk.get_node("Approved") as CanvasLayer).visible).override_failure_message("cut, not slid out").is_true()
	_step(UiFeel.PANEL_OUT + 0.01)
	assert_bool((desk.get_node("Approved") as CanvasLayer).visible).is_false()
	assert_vector(shade.position).is_equal(rest)
	assert_float(shade.modulate.a).is_equal(1.0)


## The shortfall tags showing, top to bottom: what each prints ({text, icon}).
func _tags_up(desk: UpgradeDesk) -> Array:
	return desk.get_node("Shortfall/At/Tags").get_children().filter(func(tag: ShortfallTag) -> bool: return tag.visible) \
			.map(func(tag: ShortfallTag) -> Dictionary: return tag.printed())


func test_a_refused_stamp_tags_each_missing_thing_with_its_amount_and_icon_as_the_card_prints_them() -> void:
	var save := _all_stamped_but(["consolidation"])
	save.tray_unlocked = true
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	save.storage_cap = Projector.cap_at("stock_2000")
	save.stock = 1800  # 100 cabbages short.
	save.findings = 4100  # Covered: no tag.
	save.coins = 18800  # $1,200 short.
	var card := desk._offered[0]
	desk._on_press = card

	desk._bottom_out()

	assert_array(_tags_up(desk)).is_equal([
		{text = "−" + UpgradeCard.price_text(1200, "coins"), icon = null},
		{text = "−" + UpgradeCard.price_text(100, "stock"), icon = UpgradeCard.ICON}])
	save.coins = 20000  # Refused again, only the cabbages short now: the tags are replaced, never stacked.
	desk._bottom_out()
	assert_array(_tags_up(desk)).is_equal([{text = "−" + UpgradeCard.price_text(100, "stock"), icon = UpgradeCard.ICON}])


func test_a_form_short_of_farms_or_still_waiting_on_forms_says_so_and_nothing_it_has() -> void:
	var save := _all_stamped_but(["consolidation", "farm_readout"])
	save.stock = 5000
	save.findings = 5000
	save.coins = 50000
	var card := UpgradeDesk.card_data("consolidation")
	assert_array(UpgradeDesk.shortfalls(card, UpgradeDesk.costs(card), save)).is_equal([
		{paid_in = "wait", text = UpgradeDesk.share_wait(card, save)}])
	var condense := UpgradeDesk.card_data("condense")
	save.coins = 0
	assert_array(UpgradeDesk.shortfalls(condense, UpgradeDesk.costs(condense), save)).is_equal([
		{paid_in = "farms", amount = 1}, {paid_in = "coins", amount = 30000}])
	save.coins = 30000
	save.farms_owned = PackedStringArray(["K-1"])
	assert_array(UpgradeDesk.shortfalls(condense, UpgradeDesk.costs(condense), save)).is_empty()


func test_a_shortfall_tag_prints_farms_with_the_farm_icon_after_the_count() -> void:
	var tag: ShortfallTag = auto_free(load("res://entities/upgrade_desk/shortfall_tag.tscn").instantiate())
	add_child(tag)
	tag.say({paid_in = "farms", amount = 2})
	assert_dict(tag.printed()).is_equal({text = "−2", icon = UpgradeCard.FARM_ICON})
	assert_bool(tag.get_node("Row/After").visible).is_true()
	assert_bool(tag.get_node("Row/Before").visible).is_false()


## A current camera that counts its shakes and keeps the last strength, standing in for the world's FramedCamera.
func _shake_counter() -> Camera3D:
	var counter := GDScript.new()
	counter.source_code = "extends Camera3D\nvar shaken := 0\nvar strength := 0.0\nfunc shake(how_hard := 1.0) -> void:\n\tshaken += 1\n\tstrength = how_hard\n"
	counter.reload()
	var camera: Camera3D = auto_free(Camera3D.new())
	camera.set_script(counter)
	add_child(camera)
	camera.make_current()
	return camera


func test_only_a_successful_stamp_shakes_the_view_never_a_refusal() -> void:
	var save := _all_stamped_but(["consolidation"])
	save.tray_unlocked = true
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	var camera := _shake_counter()
	save.storage_cap = Projector.cap_at("stock_2000")
	save.stock = 1950
	save.findings = 4100
	save.coins = 19999
	desk._on_press = desk._offered[0]
	desk._bottom_out()  # Refused.
	assert_int(camera.get(&"shaken")).is_equal(0)
	save.coins = 20100
	desk._bottom_out()  # Stamped.
	assert_int(camera.get(&"shaken")).is_equal(1)
	assert_float(camera.get(&"strength")).is_equal(UpgradeDesk.STAMP_SHAKE)
	assert_array(_tags_up(desk)).is_empty()


## Every chapter-1 form plus the family farm stamped: the farm's own cards are open now.
func _farm_stamped() -> SaveGame:
	var save := SaveGame.new()
	for card: Dictionary in UpgradeDesk.CARDS:
		if not UpgradeDesk.needs_farm(card):
			save.stamped.append(card.id)
	return save


func test_the_demo_never_deals_a_card_that_needs_the_family_farm_even_after_little_more_please() -> void:
	var save := _farm_stamped()
	ProjectSettings.set_setting("game/demo", true)
	var dealt := UpgradeDesk.next_cards(save.stamped, UpgradeDesk.CARDS.size(), save)
	ProjectSettings.set_setting("game/demo", false)
	assert_array(dealt).is_empty()
	save.stamped.remove_at(save.stamped.find("golden_lamp"))  # A chapter-1 form left over still comes.
	ProjectSettings.set_setting("game/demo", true)
	assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.CARDS.size(), save)).is_equal(["golden_lamp"])


func test_the_full_game_deals_the_family_farms_cards_once_it_is_stamped() -> void:
	var save := _farm_stamped()
	assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["chute_control", "farm_terminal", "farm_readout"])


func test_only_the_family_farm_and_what_follows_it_count_as_needing_the_farm() -> void:
	assert_bool(UpgradeDesk.needs_farm(UpgradeDesk.card_data("family_farm"))).is_false()
	assert_bool(UpgradeDesk.needs_farm(UpgradeDesk.card_data("golden_lamp"))).is_false()
	for id: String in CHAPTER_2.slice(1) + ["consolidation", "market_intelligence"] + CHAPTER_3:
		assert_bool(UpgradeDesk.needs_farm(UpgradeDesk.card_data(id))).override_failure_message(id).is_true()


## Steps every running tween `seconds` of game time at once: no frame drops in between.
func _step(seconds: float) -> void:
	for tween in get_tree().get_processed_tweens():
		tween.custom_step(seconds)


## A unit card names the new staff first, exactly as the depot spells it (the depot explains what it
## does), then what it opens on the projector and channel 2 (user 2026-12-18), no flavour. The pult
## crews open nothing more (user 2026-12-19: what they opened is OPERATIONS REVIEW I's).
func test_unit_cards_just_name_the_new_unit() -> void:
	for unit: String in WarRules.UNIT_CARD:
		if unit != "field_associate":
			var card: String = WarRules.UNIT_CARD[unit]
			var body: String = UpgradeDesk.card_data(card).body
			# One line, no flavour above it: the new unit first, then what it opens.
			assert_str(body).not_contains("\n").starts_with("New staff in the personnel depot: %s." % DepotSheet.NAMES[unit])
			if card in Projector.GATE_CARDS:
				assert_str(body).contains(". Opens on the projector: ").contains("On channel 2: ")
			else:
				assert_str(body).is_equal("New staff in the personnel depot: %s." % DepotSheet.NAMES[unit])
	assert_array(Projector.GATE_CARDS).not_contains(["unit_pult"])


## Mid-war (a 2026-12-19 save): the pult crews stamped at 14 farms, OPERATIONS REVIEW I never was.
func _mid_war() -> SaveGame:
	var save := _all_stamped_but(["ops_review_1", "sea_lanes", "retreat", "ops_review_2", "unit_courier", "annexed_grid", "stars"]
			+ NUCLEAR + ROCKET + [UpgradeDesk.LAUNCH_CARD] + SURVEY + FINALE)
	var size := -1
	while size != save.stamped.size():  # Nothing stamped past what is missing (the review aside, as in that save).
		size = save.stamped.size()
		save.stamped = PackedStringArray(Array(save.stamped).filter(func(id: String) -> bool: return UpgradeDesk.card_data(id).get("needs", []) \
				.all(func(need: String) -> bool: return save.stamped.has(need) or need == "ops_review_1")))
	save.tray_unlocked = true
	save.farms_owned = _home_farms(14)
	return save


func test_a_card_whose_conditions_are_met_is_dealt_even_when_the_war_line_keeps_the_tray_busy() -> void:
	var save := _mid_war()
	save.stamped.append("ops_review_1")  # Not open yet: the tray fills with forms still short of their farms.
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	assert_array(_ids(desk._offered)).contains_exactly_in_any_order(["sea_lanes", "retreat", "stars"])
	assert_bool(UpgradeDesk.starved(save)).is_false()  # The sea lanes can be stamped; nothing else is open.
	save.stamped.remove_at(save.stamped.find("ops_review_1"))  # Opens now: the tray is full.
	assert_bool(UpgradeDesk.farms_short(UpgradeDesk.card_data("ops_review_1"), save)).is_false()
	assert_bool(UpgradeDesk.starved(save)).is_true()
	desk._shock_in = 0.0
	desk._process(0.0)
	assert_array(_ids(desk._offered)).contains(["ops_review_1", "sea_lanes"])  # One still short of its farms made way.
	assert_int(desk._offered.size()).is_equal(UpgradeDesk.OFFERED)
	assert_bool(UpgradeDesk.starved(save)).is_false()
	desk._shock_in = 0.0
	desk._process(0.0)  # And it stays: no card goes back and forth.
	assert_array(_ids(desk._offered)).contains(["ops_review_1", "sea_lanes"])


func test_an_old_save_with_the_pult_crews_but_without_operations_review_one_gets_it_offered() -> void:
	var save := _mid_war()
	save.offered = PackedStringArray(["sea_lanes", "stars", "retreat"])  # The tray it was saved with.
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	assert_array(_ids(desk._offered)).contains(["ops_review_1"])
	assert_bool(save.stamped.has("ops_review_1")).is_false()  # Offered, not filed: it is paid for like any form.
	assert_array(save.offered).contains(["ops_review_1"])


func test_a_save_past_chapter_three_from_before_the_operations_reviews_has_them_filed() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["condense", "annexed_grid", "stars"])
	UpgradeDesk.migrate(save)
	UpgradeDesk.migrate(save)  # Safe to rerun.
	for card: String in Projector.REVIEW_CARDS:
		assert_int(Array(save.stamped).count(card)).override_failure_message(card).is_equal(1)
	var mid := SaveGame.new()  # Still in chapter 3: they come by the tray.
	mid.stamped = PackedStringArray(["war_mode", "world_map"])
	UpgradeDesk.migrate(mid)
	assert_bool(mid.stamped.has("ops_review_1")).is_false()


func test_operations_review_one_is_dealt_only_after_promote_senior_assets_and_the_pult_crews_wait_for_it() -> void:
	# User 2026-12-19: the review holds what the pult crews opened, and comes after the senior assets.
	var save := _all_stamped_but(["unit_senior", "ops_review_1", "unit_pult"])
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["ops_review_1", "unit_pult"])
	save.stamped.append("unit_senior")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["ops_review_1"]).not_contains(["unit_pult"])
	save.stamped.append("ops_review_1")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["unit_pult"])
	assert_array(UpgradeDesk.card_data("unit_senior").needs).not_contains(["ops_review_1"])


func test_bribery_costs_350k_so_the_fifth_farm_follows_the_fourth_within_about_ten_minutes() -> void:
	assert_int(UpgradeDesk.card_data("bribery").price).is_equal(350000)  # The user's pick (2026-12-19 playtest).


func test_the_chute_panel_card_is_dealt_after_promote_senior_assets_for_200k_coins_as_an_office_form() -> void:
	var save := _all_stamped_but(["unit_senior", "chute_panel"])
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).not_contains(["chute_panel"])
	save.stamped.append("unit_senior")
	assert_array(_next(save.stamped, UpgradeDesk.CARDS.size(), save)).contains(["chute_panel"])
	var card := UpgradeDesk.card_data("chute_panel")
	assert_dict(UpgradeDesk.costs(card)).is_equal({coins = 200000})
	assert_int(UpgradeCard.kind_of(card)).is_equal(UpgradeCard.Kind.OFFICE)


func test_the_approved_lists_x_closes_it() -> void:
	SaveManager.save = _all_stamped_but([])
	var desk: UpgradeDesk = auto_free(DESK_SCENE.instantiate())
	add_child(desk)
	desk._open_approved()
	(desk.get_node("Approved/Shade/Close") as Button).pressed.emit()
	assert_bool(UiFeel.closing(desk.get_node("Approved/Shade") as Control)).is_true()
