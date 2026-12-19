extends GdUnitTestSuite

const DebugStarts := preload("res://ui/sub/debug_starts.gd")
## The space phase's start points (tools/build_space_starts.gd), in play order.
const SPACE := ["951_rocket_parts_arriving", "952_rocket_ready_to_launch", "953_system_first_open_moon_lesson",
		"954_system_replicating", "955_galaxy_first_open", "956_galaxy_overflow_card_in_tray",
		"957_galaxy_overflow_just_stamped", "958_galaxy_raid_incoming", "959_universe_head_office_card",
		"960_universe_station_built", "961_universe_holding_mid_shots", "962_universe_nearly_sealed"]


func _key(physical: Key, keycode: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = physical
	key.keycode = keycode
	key.pressed = true
	return key


func test_the_key_left_of_one_opens_the_start_points_on_any_layout() -> void:
	assert_bool(DebugStarts.is_toggle(_key(KEY_QUOTELEFT, KEY_NONE))).is_true()
	assert_bool(DebugStarts.is_toggle(_key(KEY_NONE, KEY_ASCIICIRCUM))).is_true()
	assert_bool(DebugStarts.is_toggle(_key(KEY_1, KEY_1))).is_false()


func test_start_points_are_listed_in_file_name_order() -> void:
	var list := DebugStarts.entries()
	assert_int(list.size()).is_greater(0)
	var sorted := list.duplicate()
	sorted.sort()
	assert_array(Array(list)).is_equal(Array(sorted))


func test_every_prepared_start_point_still_loads_as_a_save() -> void:
	for path in DebugStarts.entries():
		var save := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
		assert_object(save).override_failure_message("%s does not load" % path).is_not_null()


func test_no_start_point_holds_a_condense_step_whose_desk_card_is_not_stamped() -> void:
	var paths: Array = Array(DebugStarts.entries())
	paths.append_array(ChapterSelect.STARTS.filter(func(path: String) -> bool: return path != ""))
	for path: String in paths:
		var save := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
		UpgradeDesk.migrate(save)
		for id: String in save.tree_bought:
			if id.begins_with("condense_"):
				assert_bool(Projector._stamped(Projector.node_data(id), save)).override_failure_message("%s: %s" % [path, id]).is_true()


func test_a_start_points_label_keeps_its_number_and_reads_as_words() -> void:
	assert_str(DebugStarts.label_of("res://x/20_farm_just_bought.tres")).is_equal("20  Farm Just Bought")
	assert_str(DebugStarts.label_of("res://x/late_game.tres")).is_equal("Late Game")


func test_a_typed_name_becomes_a_safe_file_name() -> void:
	assert_str(DebugStarts.stem_for("  30 Farm CH2!/.. ")).is_equal("30_farm_ch2")


func test_a_saved_start_point_drops_the_playtest_log_but_keeps_the_rest() -> void:
	var save := SaveGame.new()
	save.coins = 1234
	save.playtest_log = [{kind = "snapshot"}]
	var copy := DebugStarts.prepared(save)
	assert_int(copy.coins).is_equal(1234)
	assert_array(copy.playtest_log).is_empty()
	assert_array(save.playtest_log).has_size(1)


func test_the_consolidated_growth_start_point_is_the_moment_chapter_3_opens() -> void:
	var path := DebugStarts.START_DIR.path_join("50_consolidated_growth_bought.tres")
	assert_array(Array(DebugStarts.entries())).contains([path])
	assert_str(DebugStarts.label_of(path)).is_equal("50  Consolidated Growth Bought")
	var save := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	var card := UpgradeDesk.card_data("consolidation")
	assert_bool(save.stamped.has("consolidation")).is_true()
	assert_bool(UpgradeDesk.Events.chapter_3(save)).is_true()
	assert_bool(MapTable.unlocked(save)).is_true()
	# Everything the card waits for is there: its cards, and storage for the cabbages it costs.
	for need: String in card.needs:
		assert_bool(save.stamped.has(need)).override_failure_message("%s is not stamped" % need).is_true()
	assert_int(save.storage_cap).is_greater_equal(int(card.price))
	assert_bool(save.tree_bought.has("stock_2000")).is_true()
	assert_bool(FarmTv.bought(save)).is_true()
	# Just paid: what is left of each currency is less than the card took, and fits the store.
	assert_int(save.stock).is_less_equal(save.storage_cap - int(card.price))
	assert_int(save.coins).is_less(int(card.also.coins))
	assert_int(save.findings).is_less(int(card.also.findings))


func test_the_consolidated_growth_start_point_opens_on_the_promotion_paper_alone_with_chapter_threes_first_card_in_the_tray() -> void:
	var path := DebugStarts.START_DIR.path_join("50_consolidated_growth_bought.tres")
	var save := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	assert_array(BossReport.due(save)).is_equal(["invest_in_growth"])
	assert_str(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)[0]).is_equal("market_intelligence")
	# Chapter 3 is all ahead: the console still stands, no farm is owned, the alpha has not ended.
	assert_bool(SupplyConsole.retired(save)).is_false()
	assert_bool(save.farms_owned.is_empty()).is_true()
	assert_bool(save.alpha_end).is_false()
	assert_bool(AlphaEnd.due(save)).is_false()


func test_the_five_farms_start_point_has_the_war_card_in_the_tray_ready_to_stamp() -> void:
	var path := DebugStarts.START_DIR.path_join("60_five_farms_owned.tres")
	assert_array(Array(DebugStarts.entries())).contains([path])
	assert_str(DebugStarts.label_of(path)).is_equal("60  Five Farms Owned")
	var save := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	assert_int(save.farms_owned.size()).is_equal(UpgradeDesk.Events.HOME_SELLERS)
	assert_array(Array(save.stamped)).contains(["negotiation", "bribery"])  # The cards its farms were bought behind.
	assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)).is_equal([FarmRegister.WAR_CARD])
	assert_bool(UpgradeDesk.affords(save, UpgradeDesk.costs(UpgradeDesk.card_data(FarmRegister.WAR_CARD)))).is_true()
	assert_int(save.stock).is_less_equal(save.storage_cap)
	assert_array(BossReport.due(save)).is_empty()  # Every paper is signed: nothing in the way.
	# No war yet, and the world sheet is still locked: stamping the card is what this start is for.
	assert_bool(FarmRegister.war_ready(save, &"K-6")).is_false()
	assert_bool(MapTable.sheet_unlocked(&"world", save)).is_false()
	assert_str(MapTable.start_sheet(save)).is_equal(&"kohlmark")


func test_the_home_country_start_point_opens_in_the_world_phase_with_the_first_law_in_the_tray() -> void:
	var path := DebugStarts.START_DIR.path_join("70_home_country_owned.tres")
	assert_array(Array(DebugStarts.entries())).contains([path])
	assert_str(DebugStarts.label_of(path)).is_equal("70  Home Country Owned")
	var save := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	var world: GDScript = load("res://entities/map_table/world_register.gd")
	# Every home farm and nothing abroad; the world sheet is in the holder over the home sheet.
	assert_int(UpgradeDesk.Events.home_farms(save)).is_equal(UpgradeDesk.Events.HOME_SITES)
	assert_int(save.farms_owned.size()).is_equal(UpgradeDesk.Events.HOME_SITES)
	assert_int(save.farm_squares.size()).is_equal(save.farms_owned.size())  # Each farm has its square.
	assert_array(Array(save.stamped)).contains([FarmRegister.WAR_CARD, MapTable.WORLD_CARD])
	assert_bool(MapTable.sheet_unlocked(&"world", save)).is_true()
	assert_str(MapTable.start_sheet(save)).is_equal(&"kohlmark")
	assert_array(BossReport.due(save)).is_empty()  # Every paper is signed, THE COUNTRY IS OURS too.
	assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)).is_equal(["no_taxes", "route_planning"])  # The war line beside it and its first card (REVIEW I waits for the senior assets).
	assert_bool(UpgradeDesk.affords(save, UpgradeDesk.costs(UpgradeDesk.card_data("no_taxes")))).is_true()
	# A neighbour's farm can be attacked at once; the sea is still closed.
	var war := FarmRegister.war_bill(save, &"ostrevia-1")
	assert_dict(war).is_not_empty()
	assert_bool(UpgradeDesk.affords(save, war)).is_true()
	assert_str(world.reach(save, &"grauland")).is_equal(world.NOT_ADJACENT)
	assert_bool(save.stamped.has(world.SEA_CARD)).is_false()


## The desk cards that wait for the stars card (chapter 4's), directly or through another.
func _chapter_4_cards() -> Array:
	var out := ["stars"]
	var found := true
	while found:
		found = false
		for card: Dictionary in UpgradeDesk.CARDS:
			if card.id not in out and card.get("needs", []).any(func(need: String) -> bool: return need in out):
				out.append(card.id)
				found = true
	out.erase("stars")
	return out


## Whether node `id` of tree `rules` (or one above it) needs one of `cards`.
func _waits_for(rules: Variant, id: String, cards: Array) -> bool:
	var node: Dictionary = rules.node_data(id)
	return node.get("needs", []).any(func(card: String) -> bool: return card in cards) \
			or (node.parent != "" and _waits_for(rules, node.parent, cards))


func test_the_chapter_4_card_start_point_sorts_before_the_space_phase_with_everything_bought_and_the_stars_card_ready_to_stamp() -> void:
	var path := DebugStarts.START_DIR.path_join("950_chapter_4_card.tres")
	var list := Array(DebugStarts.entries())
	assert_str(list[list.find(path) + 1]).is_equal(DebugStarts.START_DIR.path_join(SPACE[0] + ".tres"))
	assert_str(list[-1]).is_equal(DebugStarts.START_DIR.path_join("990_chapter_5_the_gun.tres"))
	assert_str(DebugStarts.label_of(path)).is_equal("950  Chapter 4 Card")
	var save := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	# Every farm in the world, each on its own square.
	assert_int(save.farms_owned.size()).is_equal(UpgradeDesk.Events.FARMS)
	assert_int(save.farm_squares.size()).is_equal(save.farms_owned.size())
	# Every chapter 3 card but the last is stamped (chapter 4's wait behind it); every node of every
	# tree is bought but chapter 4's.
	var ahead := _chapter_4_cards()
	for card: Dictionary in UpgradeDesk.CARDS:
		assert_bool(save.stamped.has(card.id)).override_failure_message("%s is not stamped" % card.id).is_equal(card.id != "stars" and card.id not in ahead)
	for node: Dictionary in Projector.NODES:
		if not Projector.is_dept(node.id) and not _waits_for(Projector, node.id, ahead):
			assert_bool(Projector.is_bought(node.id, save)).override_failure_message("projector %s" % node.id).is_true()
	for node: Dictionary in FarmTree.NODES:
		if not FarmTree.is_dept(node.id) and not _waits_for(FarmTree, node.id, ahead):
			assert_bool(FarmTree.is_bought(node.id, save)).override_failure_message("farm tree %s" % node.id).is_true()
	for node: Dictionary in DepotResearch.NODES:
		if not DepotResearch.is_dept(node.id) and DepotResearch.card_of(node.id) not in ahead:
			assert_bool(DepotResearch.is_bought(node.id, save)).override_failure_message("depot %s" % node.id).is_true()
	# The stars card alone in the tray, paid at once, nothing in the way; chapter 3 not over yet.
	assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)).is_equal(["stars"])
	assert_bool(UpgradeDesk.affords(save, UpgradeDesk.costs(UpgradeDesk.card_data("stars")))).is_true()
	assert_array(BossReport.due(save)).is_empty()
	assert_bool(UpgradeDesk.Events.chapter_3_done(save)).is_false()
	assert_bool(save.alpha_end).is_false()


func test_no_start_point_holds_more_than_its_limits_and_each_has_the_limits_its_upgrades_give() -> void:
	for path in DebugStarts.entries():
		var save := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
		assert_int(save.coins).override_failure_message("%s: coins over the limit" % path).is_less_equal(save.coin_limit)
		assert_int(save.findings).override_failure_message("%s: findings over the limit" % path).is_less_equal(save.findings_limit)
		var fresh := SaveGame.new()  # The limits its cards and nodes add up to.
		for card: String in ["cash_holding", "archive_capacity"]:
			if save.stamped.has(card):
				UpgradeDesk.apply(card, fresh)
		# Chapter 4's print_numbers multiplies the coin limit chapter 3 left; the CAPITAL steps behind it add on top.
		for after_numbers in [false, true]:
			if after_numbers and save.stamped.has("print_numbers"):
				UpgradeDesk.apply("print_numbers", fresh)
			for node: Dictionary in Projector.NODES:
				# An ARCHIVE step from before it moved to the projector is still in farm_bought (save.migration 8 moves it).
				var bought: bool = save.tree_bought.has(node.id) or (node.id.begins_with("archive_") and save.farm_bought.has(node.id))
				if (node.get("add", {}).has("coin_limit") or node.get("add", {}).has("findings_limit")) and bought \
						and _waits_for(Projector, node.id, ["print_numbers"]) == after_numbers:
					UpgradeTree.apply_effect(node, fresh)
		assert_int(save.coin_limit).override_failure_message(path).is_equal(fresh.coin_limit)
		assert_int(save.findings_limit).override_failure_message(path).is_equal(fresh.findings_limit)


func test_the_chapter_5_start_point_opens_the_ending_with_the_gun_card_stamped() -> void:
	var save := ResourceLoader.load(DebugStarts.START_DIR.path_join("990_chapter_5_the_gun.tres"), "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	assert_bool(Ending.due(save)).is_true()
	assert_bool(save.stamped.has("stars")).is_true()
	assert_bool(AlphaEnd.due(save)).is_false()  # No alpha popup over the ending.


func test_loading_any_start_files_no_memo_for_free_and_applies_each_bonus_once() -> void:
	var memo := preload("res://entities/milestone/milestone_memo.gd")
	var paths := Array(DebugStarts.entries()) + Array(ChapterSelect.STARTS).filter(func(p: String) -> bool: return not p.is_empty())
	for path: String in paths:
		var save := DebugStarts.loaded(path)
		var raw := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
		assert_dict(memo.due(save)).override_failure_message(path).is_empty()  # Nothing left for the world to file.
		var street := 1.0
		for m: Dictionary in memo.MEMOS:
			if m.get("key", "") == "marketing" and not raw.milestones.has(m.id) and save.milestones.has(m.id):
				street *= m.mul
		assert_float(save.marketing).override_failure_message(path).is_equal_approx(raw.marketing * street, 0.0001)


func test_no_chapter_or_debug_start_holds_more_coins_or_findings_than_its_limit() -> void:
	var paths := Array(DebugStarts.entries()) + Array(ChapterSelect.STARTS).filter(func(p: String) -> bool: return not p.is_empty())
	for path: String in paths:
		var save := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
		for field: StringName in SaveGame.LIMITS:
			assert_int(save.get(field)).override_failure_message("%s: %s over its limit" % [path, field]).is_less_equal(save.limit(field))


func _space(stem: String) -> SaveGame:
	return DebugStarts.loaded(DebugStarts.START_DIR.path_join(stem + ".tres"))


## The survey of `save` on its tier's real board (universe.tscn's Planets).
func _survey(save: SaveGame, universe: Universe) -> Survey:
	var survey := Survey.new()
	survey.load_from(save)
	survey.load_board(universe.board(save.survey_tier))
	return survey


func test_every_debug_start_loads_into_a_valid_save_whose_survey_arrays_match_its_board() -> void:
	var universe := auto_free(load("res://entities/telescope/universe.tscn").instantiate()) as Universe
	for path in DebugStarts.entries():
		var save := DebugStarts.loaded(path)
		assert_object(save).override_failure_message("%s does not load" % path).is_not_null()
		if save.survey_owner.is_empty():  # Not started: the board opens at the first step after the launch.
			continue
		var n := universe.board(save.survey_tier).size()
		for field: String in ["survey_owner", "survey_resist", "survey_drones", "survey_since", "survey_standing", "survey_signoffs"]:
			assert_int(save.get(field).size()).override_failure_message("%s: %s" % [path, field]).is_equal(n)
		assert_int(save.survey_owner[0]).override_failure_message(path).is_equal(Survey.OURS)
		for i in n:
			assert_bool(save.survey_owner[i] in [Survey.GREY, Survey.OURS, Survey.UNAFFILIATED]).is_true()
			assert_bool(save.survey_owner[i] != Survey.OURS or save.survey_resist[i] == 0.0).override_failure_message("%s: %d" % [path, i]).is_true()
		assert_bool(save.rocket_launched).is_true()


func test_the_space_phase_debug_starts_sort_in_play_order() -> void:
	var list := Array(DebugStarts.entries()).map(func(p: String) -> String: return p.get_file().get_basename())
	var at := list.find(SPACE[0])
	assert_array(list.slice(at, at + SPACE.size())).is_equal(SPACE)
	var previous: SaveGame = null
	for stem: String in SPACE:
		var save := _space(stem)
		if previous != null:  # Nothing goes backwards: the rocket, the tier, the cards, the share.
			assert_int(save.rocket_assembled.size()).override_failure_message(stem).is_greater_equal(previous.rocket_assembled.size())
			assert_int(int(save.rocket_launched)).override_failure_message(stem).is_greater_equal(int(previous.rocket_launched))
			assert_int(save.survey_tier).override_failure_message(stem).is_greater_equal(previous.survey_tier)
			assert_bool(Array(previous.stamped).all(func(id: String) -> bool: return save.stamped.has(id) or id == "standing_orders")) \
					.override_failure_message(stem).is_true()  # OVERFLOW is dealt at the galaxy: older chapter starts had it early.
			assert_float(save.universe_owned).override_failure_message(stem).is_greater_equal(previous.universe_owned)
		assert_array(BossReport.due(save)).override_failure_message(stem).is_empty()  # Playable at once.
		for id: String in save.stamped:  # Every card stamped behind the cards it needs.
			for need: String in UpgradeDesk.card_data(id).get("needs", []):
				assert_bool(save.stamped.has(need)).override_failure_message("%s: %s without %s" % [stem, id, need]).is_true()
		previous = save


func test_each_space_phase_debug_start_is_the_moment_its_name_says() -> void:
	var universe := auto_free(load("res://entities/telescope/universe.tscn").instantiate()) as Universe
	var parts := _space("951_rocket_parts_arriving")
	assert_bool(parts.rocket_launched).is_false()
	assert_bool(UpgradeDesk.ROCKET_PARTS.any(func(id: String) -> bool: return parts.stamped.has(id) and not parts.rocket_assembled.has(id))).is_true()  # A part lies on the grass.
	var built := _space("952_rocket_ready_to_launch")
	assert_int(built.rocket_assembled.size()).is_equal(UpgradeDesk.ROCKET_PARTS.size())
	assert_bool(built.stamped.has(UpgradeDesk.LAUNCH_CARD) and not built.rocket_launched).is_true()
	assert_bool(_survey(_space("953_system_first_open_moon_lesson"), universe).teaching()).is_true()
	var system := _survey(_space("954_system_replicating"), universe)
	assert_bool(system.save.stamped.has(Survey.CARD_REPLICATION) and system.tier == 0 and system.owner.count(Survey.OURS) > 2).is_true()
	var galaxy := _space("955_galaxy_first_open")
	assert_int(galaxy.survey_tier).is_equal(1)
	assert_int(galaxy.survey_owner.count(Survey.OURS)).is_equal(1)
	var tray := _space("956_galaxy_overflow_card_in_tray")
	assert_array(UpgradeDesk.next_cards(tray.stamped, UpgradeDesk.OFFERED, tray)).contains([Survey.CARD_ORDERS])
	assert_bool(UpgradeDesk.affords(tray, UpgradeDesk.costs(UpgradeDesk.card_data(Survey.CARD_ORDERS)))).is_true()
	assert_bool(_space("957_galaxy_overflow_just_stamped").stamped.has(Survey.CARD_ORDERS)).is_true()
	var raid := _survey(_space("958_galaxy_raid_incoming"), universe)
	assert_bool(raid.owner.has(Survey.UNAFFILIATED) and not raid.raid_targets().is_empty()).is_true()
	var head := _space("959_universe_head_office_card")
	assert_array(UpgradeDesk.next_cards(head.stamped, UpgradeDesk.OFFERED, head)).contains([Survey.CARD_STALK])
	assert_bool(UpgradeDesk.affords(head, UpgradeDesk.costs(UpgradeDesk.card_data(Survey.CARD_STALK)))).is_true()
	var station := _survey(_space("960_universe_station_built"), universe)
	assert_bool(station.station_on() and station.owner.count(Survey.OURS) > 1).is_true()
	var shots := _survey(_space("961_universe_holding_mid_shots"), universe)
	assert_bool(range(shots.size()).any(func(i: int) -> bool: return shots.is_holding(i) and shots.owner[i] != Survey.OURS \
			and shots.signoffs[i] > 0 and shots.signoffs[i] < shots.signoffs_needed(i))).is_true()
	var last := _survey(_space("962_universe_nearly_sealed"), universe)
	var left := range(last.size()).filter(func(i: int) -> bool: return last.is_holding(i) and last.owner[i] != Survey.OURS)
	assert_int(left.size()).is_equal(1)
	assert_bool(last.eligible(left[0])).is_true()  # One directive from the seal.
	assert_bool(not last.sealed and last.owner.count(Survey.OURS) + 1 >= last.seal_needs()).is_true()


func test_the_debug_start_list_shows_its_entries_in_two_columns() -> void:
	var list := auto_free(load("res://ui/sub/debug_starts.tscn").instantiate()) as Control
	add_child(list)
	list._fill()
	var left := list.get_node("%Left") as VBoxContainer
	var right := list.get_node("%Right") as VBoxContainer
	var count := DebugStarts.entries().size()
	assert_int(left.get_child_count()).is_equal(ceili(count / 2.0))
	assert_int(left.get_child_count() + right.get_child_count()).is_equal(count)
	# Top to bottom in the left column first, then the right one.
	assert_str((left.get_child(0) as Button).text).is_equal(DebugStarts.label_of(DebugStarts.entries()[0]))
	assert_str((right.get_child(0) as Button).text).is_equal(DebugStarts.label_of(DebugStarts.entries()[ceili(count / 2.0)]))
	assert_bool(right.get_child_count() >= left.get_child_count() - 1).is_true()


func test_every_start_past_chapter_two_holds_the_gold_clearances_as_stamped_cards_not_projector_nodes() -> void:
	# They were projector nodes once (UpgradeDesk.migrate_gold_hands): a later start has them filed, never in the tray.
	for path: String in Array(DebugStarts.entries()) + ChapterSelect.STARTS.filter(func(p: String) -> bool: return not p.is_empty()):
		var save := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
		for id: String in [Associate.GOLD_SALE, Associate.GOLD_LAB]:
			assert_bool(save.tree_bought.has(id)).override_failure_message("%s: %s" % [path, id]).is_false()
			if save.stamped.has("consolidation"):
				assert_bool(save.stamped.has(id)).override_failure_message("%s: %s" % [path, id]).is_true()
