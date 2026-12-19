extends GdUnitTestSuite

const CHAINS := ["war_time_", "war_training_", "war_cap_"]


## Every desk card stamped except `card` and those that cannot come before it.
func _before_card(card: String) -> SaveGame:
	var late := [card]
	var found := true
	while found:
		found = false
		for other: Dictionary in UpgradeDesk.CARDS:
			if other.id not in late and other.get("needs", []).any(func(need: String) -> bool: return need in late):
				late.append(other.id)
				found = true
	var save := SaveGame.new()
	for other: Dictionary in UpgradeDesk.CARDS:
		if other.id not in late:
			save.stamped.append(other.id)
	return save


## Buys the cheapest open GENERAL step, again and again, while the Findings last: how many it got.
func _buy_programme(save: SaveGame) -> int:
	var bought := 0
	while true:
		var pick := ""
		for node: Dictionary in DepotResearch.GENERAL:
			if DepotResearch.can_buy(node.id, save) and (pick == "" or node.price < DepotResearch.node_data(pick).price):
				pick = node.id
		if pick == "":
			return bought
		DepotResearch.buy(pick, save)
		bought += 1
	return bought


func test_a_full_archive_at_the_war_card_buys_at_most_three_programme_steps() -> void:
	var save := _before_card("war_mode")
	UpgradeDesk.apply("cash_holding", save)
	save.coins = 1000000000
	save.findings = 1000000000
	for i in 6:  # Every projector node on sale before the war, TREASURY with it.
		for node: Dictionary in Projector.NODES:
			Projector.buy(node.id, save)
	save.coins = save.coin_limit - UpgradeDesk.card_data("war_mode").price
	save.findings = save.findings_limit
	save.stamped.append("war_mode")
	assert_int(_buy_programme(save)).is_less_equal(3)


func test_the_general_programme_is_paid_in_findings_not_coins() -> void:
	var save := _before_card("tactics")
	save.coins = 1000000000
	save.findings = DepotResearch.price_of("war_time_1", save) - 1
	assert_bool(DepotResearch.can_buy("war_time_1", save)).is_false()  # Coins alone buy nothing.
	save.findings += 1
	assert_bool(DepotResearch.buy("war_time_1", save)).is_true()
	assert_int(save.findings).is_equal(0)
	assert_int(save.coins).is_equal(1000000000)


func test_each_war_chains_second_step_waits_for_tactics_and_its_third_for_the_pult_crews() -> void:
	var save := _before_card("tactics")
	save.findings = 1000000000
	save.stock = 1000000  # The headcount steps take cabbages too.
	for chain: String in CHAINS:
		assert_bool(DepotResearch.buy(chain + "1", save)).override_failure_message(chain).is_true()
		assert_bool(DepotResearch.can_buy(chain + "2", save)).override_failure_message(chain).is_false()
		assert_array(DepotResearch.requirement(chain + "2", save)).contains(["LOCKED", "AUTHORISE TACTICAL ADJUSTMENTS"])
	save.stamped.append_array(["tactics", "unit_senior"])
	for chain: String in CHAINS:
		assert_bool(DepotResearch.buy(chain + "2", save)).override_failure_message(chain).is_true()
		assert_bool(DepotResearch.can_buy(chain + "3", save)).override_failure_message(chain).is_false()
	save.stamped.append("unit_pult")
	for chain: String in CHAINS:
		assert_bool(DepotResearch.buy(chain + "3", save)).override_failure_message(chain).is_true()


func test_field_headcount_is_padlocked_until_the_field_workforce_form_is_stamped() -> void:
	var save := _before_card("bigger_armies")
	save.findings = 1000000000  # The GENERAL programme is paid in Findings.
	save.stock = 1000000  # FIELD HEADCOUNT takes cabbages too.
	assert_bool(DepotResearch.is_reachable("war_cap_1", save)).is_true()
	assert_bool(DepotResearch.can_buy("war_cap_1", save)).is_false()
	assert_array(DepotResearch.requirement("war_cap_1", save)).contains(["LOCKED", "EXPAND THE FIELD WORKFORCE"])
	assert_bool(DepotResearch.buy("war_cap_1", save)).is_false()
	save.stamped.append("bigger_armies")
	assert_array(DepotResearch.requirement("war_cap_1", save)).is_empty()
	assert_bool(DepotResearch.buy("war_cap_1", save)).is_true()


func test_field_headcount_costs_60k_findings_and_25k_cabbages_regional_division_120k_and_35k() -> void:
	for pinned: Array in [["war_cap_1", 60000, 25000], ["war_cap_2", 120000, 35000]]:
		assert_dict(UpgradeTree.bill(DepotResearch.node_data(pinned[0]), DepotResearch.price_of(pinned[0], SaveGame.new()))) \
				.override_failure_message(pinned[0]).is_equal({findings = pinned[1], stock = pinned[2]})


func test_field_headcount_cannot_be_bought_without_its_cabbages_and_takes_both() -> void:
	var save := _before_card("tactics")
	save.findings = 60000
	save.stock = 24999
	assert_bool(DepotResearch.can_buy("war_cap_1", save)).is_false()
	save.stock = 25000
	assert_bool(DepotResearch.buy("war_cap_1", save)).is_true()
	assert_int(save.findings).is_equal(0)
	assert_int(save.stock).is_equal(0)


func test_the_headcount_steps_cabbages_fit_the_storage_on_sale_before_their_forms() -> void:
	# FIELD HEADCOUNT shows with EXPAND THE FIELD WORKFORCE ($1.4M), REGIONAL DIVISION with TACTICAL
	# ADJUSTMENTS: by then the purse has passed PETTY CASH TIN, so OCEAN-GOING FREIGHTER (60K) is on sale.
	var save := SaveGame.new()
	for id: String in ["stock_40", "stock_50", "storage_1", "stock_100", "stock_125", "stock_160", "storage_2", "storage_3",
			"stock_1000", "storage_4", "stock_2000", "stock_3000", "storage_5", "stock_6000", "storage_6", "stock_15000",
			"stock_30000", "stock_60000"]:
		UpgradeTree.apply_effect(Projector.node_data(id), save)
	assert_int(save.storage_cap).is_greater_equal(DepotResearch.node_data("war_cap_2").also.stock)


func test_field_headcount_bought_before_the_field_workforce_form_stays_bought() -> void:
	var save := _before_card("bigger_armies")
	save.tree_bought = PackedStringArray(["war_cap_1"])
	assert_bool(DepotResearch.is_bought("war_cap_1", save)).is_true()
	assert_array(DepotResearch.requirement("war_cap_1", save)).is_empty()


func test_a_step_bought_before_its_lock_stays_bought() -> void:
	var save := _before_card("tactics")
	save.tree_bought = PackedStringArray(["war_time_1", "war_time_2"])
	assert_bool(DepotResearch.is_bought("war_time_2", save)).is_true()
	assert_array(DepotResearch.requirement("war_time_2", save)).is_empty()


func test_the_civil_unrest_programmes_later_steps_wait_for_the_rebel_camps_unrest_level() -> void:
	var save := _before_card("degenerate_matter")
	save.coins = 100000000000
	save.findings = 1000000000
	save.tree_bought = PackedStringArray(["war_cap_1", "war_cap_2", "war_cap_3", "war_cap_4", "war_time_1", "war_time_2",
			"war_time_3", "war_drill_1"])
	save.unit_research = PackedStringArray(["fa_hp_0", "fa_hp_1", "fa_speed_1", "fa_damage_1", "fa_hp_2", "fa_hp_3", "fa_damage_2"])
	assert_bool(save.stamped.has("civil_unrest")).is_true()
	for id: String in ["war_cap_5", "war_drill_2", "fa_hp_4"]:  # UNREST LEVEL 3: two camps recovered.
		assert_bool(DepotResearch.can_buy(id, save)).override_failure_message(id).is_false()
		assert_array(DepotResearch.requirement(id, save)).override_failure_message(id).is_equal(["REQUIRES:", tr(BanditCamp.LEVEL_TEXT) % 3])
	save.camps_recovered = 2
	for id: String in ["war_cap_5", "war_drill_2", "fa_hp_4"]:
		assert_bool(DepotResearch.buy(id, save)).override_failure_message(id).is_true()
	for id: String in ["war_drill_3", "fa_damage_3"]:  # UNREST LEVEL 5.
		assert_bool(DepotResearch.can_buy(id, save)).override_failure_message(id).is_false()
	save.camps_recovered = 4
	for id: String in ["war_drill_3", "fa_damage_3"]:
		assert_bool(DepotResearch.buy(id, save)).override_failure_message(id).is_true()


func test_a_full_purse_archive_and_store_at_civil_unrest_buy_only_the_first_two_steps_of_each_research_chain() -> void:
	var save := _before_card("degenerate_matter")
	save.findings = 1000000000
	save.coins = 100000000000
	save.stock = 100000000
	for node: Dictionary in WarRules.RESEARCH:
		if not node.has("card"):
			save.unit_research.append(node.id)
	var bought := 0
	for i in 20:
		for node: Dictionary in WarRules.RESEARCH:
			bought += int(WarRules.buy_research(save, node.id))
	assert_int(bought).is_equal(2 * WarRules.UNITS.size())


func test_the_resurvey_button_waits_for_unrest_level_2_one_camp_recovered() -> void:
	assert_int(DepotResearch.unrest_of(BanditCamp.RESURVEY_NODE)).is_equal(2)
	var save := SaveGame.new()
	assert_bool(WarRules.unrest_reached(save, DepotResearch.unrest_of(BanditCamp.RESURVEY_NODE))).is_false()
	save.camps_recovered = 1
	assert_bool(WarRules.unrest_reached(save, DepotResearch.unrest_of(BanditCamp.RESURVEY_NODE))).is_true()


func test_every_chapter_3_unit_step_says_how_much_it_raises_its_units_hire_price() -> void:
	for node: Dictionary in DepotResearch.ALL:
		var unit := DepotResearch.unit_of(node.id)
		var says := "Hire price +%s cabbages." % Num.text(WarRules.hire_step(unit), "en")
		if WarRules.research_node(node.id).has("card"):  # CIVIL UNREST steps leave the price alone.
			assert_str(node.body).override_failure_message(node.id).not_contains("Hire price")
		else:
			assert_str(node.body).override_failure_message(node.id).ends_with(says)
