extends GdUnitTestSuite

const Memo := preload("res://entities/milestone/milestone_memo.gd")
const ORIGINAL_BONUS_IDS := ["units_25", "units_100", "units_250", "units_1000", "units_2500", "units_10000"]


func _file_all(save: SaveGame) -> PackedStringArray:
	var order := PackedStringArray()
	while not Memo.due(save).is_empty():
		var m := Memo.due(save)
		order.append(m.id)
		Memo.apply(save, m)
	return order


func test_a_fresh_save_has_no_memo_due() -> void:
	assert_dict(Memo.due(SaveGame.new())).is_empty()


func test_the_first_memo_comes_at_exactly_10_units_sold() -> void:
	var save := SaveGame.new()
	save.sold = 9
	assert_dict(Memo.due(save)).is_empty()

	save.sold = 10
	assert_str(Memo.due(save).id).is_equal("units_10")


func test_thresholds_passed_at_once_are_filed_one_after_the_other_in_order() -> void:
	var save := SaveGame.new()
	save.sold = 120
	assert_array(Array(_file_all(save))).is_equal(["units_10", "units_25", "units_100"])


func test_a_filed_memo_is_never_due_again_and_its_bonus_applies_once() -> void:
	var save := SaveGame.new()
	save.sold = 120
	_file_all(save)
	_file_all(save)

	assert_float(save.marketing).is_equal_approx(1.25, 0.0001)
	assert_int(save.findings_per_cabbage).is_equal(2)
	assert_int(save.milestones.size()).is_equal(3)


func test_a_memo_bonus_multiplies_so_it_stacks_with_upgrades() -> void:
	var save := SaveGame.new()
	save.marketing = 1.2
	Memo.apply(save, Memo.memo("units_25"))
	assert_float(save.marketing).is_equal_approx(1.5, 0.0001)


func test_a_bonus_on_a_whole_number_keeps_it_whole() -> void:
	var save := SaveGame.new()
	Memo.apply(save, Memo.memo("units_100"))
	assert_int(typeof(save.findings_per_cabbage)).is_equal(TYPE_INT)
	assert_int(save.findings_per_cabbage).is_equal(2)


func test_a_memo_without_a_bonus_only_files_itself() -> void:
	var save := SaveGame.new()
	var fresh := SaveGame.new()
	Memo.apply(save, Memo.memo("units_10"))

	assert_array(Array(save.milestones)).is_equal(["units_10"])
	assert_float(save.marketing).is_equal(fresh.marketing)
	assert_int(save.findings_per_cabbage).is_equal(fresh.findings_per_cabbage)


func test_memos_kept_off_steam_are_still_filed_in_the_game_with_their_bonus() -> void:
	var off := ["units_10", "units_25", "units_250", "units_2500", "coins_10000", "catches_50", "harvest_1"]
	var save := SaveGame.new()
	save.sold = 2500
	save.coins = 10000
	save.catches = 50
	save.farm_harvests = 1
	_file_all(save)
	for id: String in off:
		assert_bool(Memo.memo(id).get("steam", true)).override_failure_message(id).is_false()
		assert_bool(save.milestones.has(id)).override_failure_message(id).is_true()
	var fresh := SaveGame.new()
	Memo.apply(fresh, Memo.memo("units_25"))
	assert_float(fresh.marketing).is_equal_approx(SaveGame.new().marketing * 1.25, 0.0001)


func test_coin_memos_count_coins_on_hand() -> void:
	var save := SaveGame.new()
	save.coins = 999
	assert_bool(Memo.met(save, Memo.memo("coins_1000"))).is_false()

	save.coins = 1000
	assert_bool(Memo.met(save, Memo.memo("coins_1000"))).is_true()


func test_memos_can_wait_on_a_stat_a_stamped_card_or_a_bought_projector_node() -> void:
	var save := SaveGame.new()
	for id in ["lever_split", "research_directive", "double_findings"]:
		assert_bool(Memo.met(save, Memo.memo(id))).is_false()

	save.tube_split = 0.5
	save.stamped.append("research_inspection")
	save.tree_bought.append("double_findings")
	for id in ["lever_split", "research_directive", "double_findings"]:
		assert_bool(Memo.met(save, Memo.memo(id))).override_failure_message("%s should be met" % id).is_true()


func test_inbox_zero_needs_every_desk_card_stamped_but_the_gun_card_that_ends_the_game() -> void:
	var save := SaveGame.new()
	var last := ""
	for card: Dictionary in UpgradeDesk.CARDS:
		if card.id != Memo.Events.GUN_CARD:
			save.stamped.append(card.id)
			last = card.id
	assert_bool(Memo.met(save, Memo.memo("every_card"))).is_true()

	save.stamped.remove_at(save.stamped.find(last))
	assert_bool(Memo.met(save, Memo.memo("every_card"))).is_false()


func test_the_files_list_the_filed_memos_newest_first_then_the_rest_in_order() -> void:
	var save := SaveGame.new()
	save.sold = 120
	_file_all(save)
	var ids := Memo.files_order(save.milestones).map(func(m: Dictionary) -> String: return m.id)

	assert_int(ids.size()).is_equal(Memo.MEMOS.size())
	assert_array(ids.slice(0, 4)).is_equal(["units_100", "units_25", "units_10", "welcome_desk_4"])


func test_the_memo_earned_last_in_this_save_is_the_first_card_even_if_it_was_filed_long_ago() -> void:
	var filed := PackedStringArray(["units_10", "units_25", "units_100"])  # Profile-wide, first filing order.
	var earned := PackedStringArray(["units_25", "units_10"])  # This save earned units_10 last.
	var ids := Memo.files_order(filed, earned).map(func(m: Dictionary) -> String: return m.id)

	assert_array(ids.slice(0, 2)).is_equal(["units_10", "units_25"])


func test_memos_filed_only_in_other_saves_follow_this_saves_memos_newest_first() -> void:
	var filed := PackedStringArray(["units_10", "units_25", "units_100", "harvest_1"])
	var earned := PackedStringArray(["units_10"])
	var ids := Memo.files_order(filed, earned).map(func(m: Dictionary) -> String: return m.id)

	assert_array(ids.slice(0, 4)).is_equal(["units_10", "harvest_1", "units_100", "units_25"])
	assert_int(ids.size()).is_equal(Memo.files_memos().size())


func test_a_retired_memo_id_in_an_old_save_is_left_out_of_the_files() -> void:
	var save := SaveGame.new()
	save.milestones = PackedStringArray(["retired_memo", "units_10"])

	assert_dict(Memo.memo("retired_memo")).is_empty()
	assert_int(Memo.files_order(save.milestones).size()).is_equal(Memo.MEMOS.size())
	assert_str(Memo.files_order(save.milestones)[0].id).is_equal("units_10")


func test_every_memo_has_its_own_id_one_condition_on_the_save_a_felt_bonus_and_all_its_texts() -> void:
	var save := SaveGame.new()
	var ids := Memo.MEMOS.map(func(m: Dictionary) -> String: return m.id)
	for m: Dictionary in Memo.MEMOS:
		var why := "memo %s" % m.id
		assert_int(ids.count(m.id)).override_failure_message(why).is_equal(1)
		assert_int(int(m.has("stat")) + int(m.has("card")) + int(m.has("node")) + int(m.has("hook")) + int(m.has("when")) + int(m.has("flag"))).override_failure_message(why).is_equal(1)
		if m.has("stat"):
			assert_bool(m.stat in save).override_failure_message(why).is_true()
		if m.has("flag"):
			assert_bool(save.get(m.flag) is bool).override_failure_message(why).is_true()
		if m.has("key"):
			assert_bool(m.key in save and m.has("bonus")).override_failure_message(why).is_true()
			assert_float(float(m.mul)).override_failure_message(why).is_greater_equal(1.25)
		for text in ["re", "how", "note", "icon"]:
			assert_bool(m.has(text)).override_failure_message("%s lacks %s" % [why, text]).is_true()


func test_the_six_original_memos_keep_their_bonus_so_old_saves_never_get_it_twice() -> void:
	for id: String in ORIGINAL_BONUS_IDS:
		assert_bool(Memo.memo(id).has("key")).override_failure_message(id).is_true()


func test_the_street_pays_a_quarter_more_from_8500_cabbages_sold_under_its_old_id() -> void:
	var save := SaveGame.new()
	save.milestones = PackedStringArray(["units_10", "units_25", "units_100", "units_250", "units_1000", "units_2500"])
	save.sold = 8499
	assert_dict(Memo.due(save)).is_empty()
	save.sold = 8500
	assert_str(Memo.due(save).id).is_equal("units_10000")
	var street := save.marketing
	Memo.apply(save, Memo.due(save))
	assert_float(save.marketing).is_equal_approx(street * 1.25, 0.0001)  # Chapter 3: a quarter, never double.


func test_a_memo_unlocks_the_steam_achievement_named_after_its_id_upper_cased() -> void:
	assert_str(preload("res://globalScripts/steam_achievements.gd").api_name("units_25")).is_equal("UNITS_25")


func test_filing_a_memo_without_steam_running_is_safe() -> void:
	assert_object(SteamAchievements.steam).is_null()
	SteamAchievements.unlock("units_25")


func test_the_memo_slides_up_over_its_in_time() -> void:
	assert_float(Memo.slide_at(0.0)).is_equal_approx(0.0, 0.0001)
	assert_float(Memo.slide_at(Memo.IN_TIME)).is_equal_approx(1.0, 0.0001)


func test_the_memo_flies_from_rest_bowing_upward_into_the_folder() -> void:
	var from := Vector2(960, 900)
	var to := Vector2(1850, 1030)
	var mid := Memo.fly_at(0.5, from, to)

	assert_vector(Memo.fly_at(0.0, from, to)).is_equal_approx(from, Vector2.ONE * 0.001)
	assert_vector(Memo.fly_at(1.0, from, to)).is_equal_approx(to, Vector2.ONE * 0.001)
	assert_float(mid.y).is_less(from.y)
	assert_float(mid.x).is_between(from.x, to.x)


func test_the_folder_glow_pulses_while_it_lasts_fades_in_its_last_second_and_is_off_after() -> void:
	assert_float(Memo.glow_at(0.0, 3.0)).is_equal(0.0)
	assert_float(Memo.glow_at(-1.0, 3.0)).is_equal(0.0)
	assert_float(Memo.glow_at(Memo.GLOW_TIME, 3.0)).is_between(0.2, 1.0)
	assert_float(Memo.glow_at(0.5, 0.0)).is_less(Memo.glow_at(5.0, 0.0))


func test_esc_closes_the_open_files_before_the_pause_menu_can_take_it() -> void:
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	memo._files.visible = true
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	memo._input(esc)  # _input runs before any _unhandled_input, so the menu never sees this Esc.
	UiFeel.finish(memo._shade)  # The drawer's slide back.
	assert_bool(memo._files.visible).is_false()
	assert_bool(get_viewport().is_input_handled()).is_true()


func test_the_files_show_the_signed_boss_reports_newest_first() -> void:
	var save := SaveGame.new()
	save.reports = PackedStringArray(["welcome", "retired_report", "mood_drift"])
	assert_array(Memo.reports_order(save)).is_equal(["mood_drift", "welcome"])


func test_the_files_open_on_the_memos_and_the_boss_notes_tab_shows_only_the_boss_notes() -> void:
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	memo._open_files()
	assert_bool(memo._grid.visible).is_true()
	assert_bool(memo._reports.visible).is_false()
	memo._boss_tab.button_pressed = true
	assert_bool(memo._reports.visible).is_true()
	assert_bool(memo._grid.visible).is_false()


## Runs every card's lift tween to its end (a timer races the tween under load).
func _settle(cards: Array[Node]) -> void:
	for c in cards:
		if c.has_meta(&"lifting"):
			(c.get_meta(&"lifting") as Tween).custom_step(1.0)


func _lifted(cards: Array[Node]) -> Array[Node]:
	return cards.filter(func(c: Node) -> bool: return c.get_meta(&"lift", 0.0) > 0.0)


func test_a_files_card_under_the_mouse_lifts_alone_and_settles_back_when_the_mouse_leaves() -> void:
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	memo._open_files()
	var cards: Array[Node] = memo._grid.get_children()
	cards[0].mouse_entered.emit()
	_settle(cards)
	assert_array(_lifted(cards)).is_equal([cards[0]])
	assert_float(cards[0].get_meta(&"lift")).is_equal(1.0)
	cards[0].mouse_exited.emit()
	_settle(cards)
	assert_array(_lifted(cards)).is_empty()
	assert_int(cards[0].z_index).is_equal(0)


func test_moving_from_one_files_card_to_the_next_lowers_the_first_and_lifts_the_second() -> void:
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	memo._open_files()
	var cards: Array[Node] = memo._grid.get_children()
	cards[0].mouse_entered.emit()
	_settle(cards)
	cards[0].mouse_exited.emit()
	cards[1].mouse_entered.emit()
	_settle(cards)
	assert_array(_lifted(cards)).is_equal([cards[1]])
	assert_float(cards[1].get_meta(&"lift")).is_equal(1.0)


func test_filed_memos_stay_filed_after_a_new_game() -> void:
	Profile.clear()
	var save := SaveGame.new()
	save.sold = 30
	while not Memo.due(save).is_empty():
		var m := Memo.due(save)
		Memo.apply(save, m)
		Profile.file(PackedStringArray([m.id]))
	var fresh := SaveGame.new()  # A new game, or a chapter loaded.
	assert_array(Array(fresh.milestones)).is_empty()
	assert_array(Array(Profile.filed())).is_equal(["units_10", "units_25"])
	assert_str(Memo.files_order(Profile.filed())[0].id).is_equal("units_25")
	# Read back from disk, as on the next start.
	Profile._config = null
	assert_array(Array(Profile.filed())).is_equal(["units_10", "units_25"])
	Profile.clear()


func test_a_new_game_with_filed_memos_starts_with_the_folder_on_the_desk() -> void:
	Profile.clear()
	var kept := SaveManager.save
	SaveManager.save = SaveGame.new()
	Profile.file(PackedStringArray(["units_10"]))
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	await await_idle_frame()
	assert_bool(memo._folder.visible).is_true()
	# The folder's introduction, the first memo's paper, never comes again: nothing is queued.
	assert_array(memo._queue).is_empty()
	SaveManager.save = kept
	Profile.clear()


func test_a_new_game_with_no_memo_ever_filed_has_no_folder_yet() -> void:
	Profile.clear()
	var kept := SaveManager.save
	SaveManager.save = SaveGame.new()
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	await await_idle_frame()
	assert_bool(memo._folder.visible).is_false()
	SaveManager.save = kept
	Profile.clear()


func test_a_memo_bonus_still_waits_for_the_new_run_to_earn_it() -> void:
	Profile.clear()
	Profile.file(PackedStringArray(["units_10", "units_25"]))
	var save := SaveGame.new()
	save.sold = 24
	assert_dict(Memo.due(save)).is_not_empty()  # units_10: filed already, earned again quietly.
	Memo.apply(save, Memo.due(save))
	assert_dict(Memo.due(save)).is_empty()
	assert_float(save.marketing).is_equal_approx(1.0, 0.0001)
	save.sold = 25
	Memo.apply(save, Memo.due(save))
	assert_float(save.marketing).is_equal_approx(1.25, 0.0001)
	Profile.clear()


func test_a_replayed_memo_comes_quietly_and_only_a_bonus_gets_a_short_paper() -> void:
	Profile.clear()
	Profile.file(PackedStringArray(["units_10", "units_25"]))
	Profile.write("files", "migrated", true)
	var kept := SaveManager.save
	SaveManager.save = SaveGame.new()
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	SaveManager.save.sold = 25
	memo._file_due(true)
	assert_int(memo._queue.size()).is_equal(1)
	assert_str(memo._queue[0].id).is_equal("units_25")
	assert_float(memo._queue[0].hold).is_equal(Memo.SHORT_HOLD)
	assert_float(SaveManager.save.marketing).is_equal_approx(1.25, 0.0001)
	SaveManager.save = kept
	Profile.clear()


func test_an_old_saves_filed_memos_move_into_the_profile_once() -> void:
	Profile.clear()
	Profile.migrate(PackedStringArray(["units_10", "catches_1"]))
	assert_array(Array(Profile.filed())).is_equal(["units_10", "catches_1"])
	# Later saves (a chapter loaded) bring their own list: it is the run's, not the record's.
	Profile.migrate(PackedStringArray(["units_100"]))
	assert_array(Array(Profile.filed())).is_equal(["units_10", "catches_1"])
	Profile.clear()


func test_an_already_unlocked_memo_still_gives_its_bonus_in_a_new_run() -> void:
	Profile.clear()
	Profile.file(PackedStringArray(["units_10", "units_25", "units_100"]))  # All unlocked before.
	var save := SaveGame.new()  # The new run.
	save.sold = 100
	_file_all(save)
	assert_float(save.marketing).is_equal_approx(1.25, 0.0001)
	assert_int(save.findings_per_cabbage).is_equal(2)
	assert_array(Array(Profile.filed())).is_equal(["units_10", "units_25", "units_100"])
	Profile.clear()


func test_the_memos_tab_counts_the_achievements_filed_of_all_of_them() -> void:
	var filed := PackedStringArray(["units_10", "retired_memo", "closing", "units_25"])
	assert_int(Memo.filed_count(filed)).is_equal(2)  # Retired ids and posted papers never count.
	assert_str(Memo.memos_tab_text("AKTENNOTIZEN", filed)).is_equal("AKTENNOTIZEN  2 / %d" % Memo.MEMOS.size())


func test_opening_the_files_shows_the_profiles_count_on_the_memos_tab() -> void:
	Profile.clear()
	Profile.file(PackedStringArray(["units_10", "catches_1", "coins_1000"]))
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	memo._open_files()
	assert_str(memo._memos_tab.text).ends_with("  3 / %d" % Memo.MEMOS.size())
	Profile.clear()


func test_a_chapter_3_memo_shows_as_a_question_mark_until_chapter_3_is_reached() -> void:
	var m := {id = "some_chapter_3_memo", chapter = 3}
	assert_bool(Memo.hidden(m, PackedStringArray(), 2)).is_true()
	assert_bool(Memo.hidden(m, PackedStringArray(), 3)).is_false()
	assert_bool(Memo.hidden(m, PackedStringArray(["some_chapter_3_memo"]), 1)).is_false()  # Filed: never hidden.
	assert_bool(Memo.hidden({id = "plain"}, PackedStringArray(), 1)).is_false()  # No chapter: chapter 1.


func test_every_chapter_2_farm_memo_is_hidden_at_the_start() -> void:
	for id in ["harvest_1", "golden_1", "promotion", "chapter_2"]:
		assert_bool(Memo.hidden(Memo.memo(id), PackedStringArray(), 1)).override_failure_message(id).is_true()


func test_the_chapter_is_reached_at_the_farm_the_consolidation_the_stars_and_the_gun() -> void:
	var save := SaveGame.new()
	assert_int(Memo.chapter_of(save)).is_equal(1)
	for step: Array in [["family_farm", 2], ["consolidation", 3], ["stars", 4], [Memo.Events.GUN_CARD, 5]]:
		save.stamped.append(step[0])
		assert_int(Memo.chapter_of(save)).override_failure_message(step[0]).is_equal(step[1])


func test_reaching_a_chapter_is_kept_across_a_new_game() -> void:
	Profile.clear()
	assert_int(Profile.reached()).is_equal(1)
	Profile.reach(3)
	Profile.reach(2)  # Never back down: a new game starts in chapter 1 again.
	SaveGame.new()
	Profile._config = null  # Read back from disk, as on the next start.
	assert_int(Profile.reached()).is_equal(3)
	Profile.clear()


func test_a_profile_with_the_chapter_select_unlocked_has_seen_every_chapter() -> void:
	Profile.clear()
	Profile.write("chapter_select", "unlocked", true)
	assert_int(Profile.reached()).is_equal(5)
	Profile.clear()


func test_each_chapter_entered_files_its_memo() -> void:
	var save := SaveGame.new()
	for step: Array in [["family_farm", "chapter_2"], ["consolidation", "chapter_3"], ["stars", "chapter_4"], [Memo.Events.GUN_CARD, "chapter_5"]]:
		assert_bool(Memo.met(save, Memo.memo(step[1]))).override_failure_message(step[1]).is_false()
		save.stamped.append(step[0])
		assert_bool(Memo.met(save, Memo.memo(step[1]))).override_failure_message(step[1]).is_true()


func test_a_hook_memo_is_never_due_from_the_save() -> void:
	var save := SaveGame.new()
	save.stamped.append(Memo.Events.GUN_CARD)
	for m: Dictionary in Memo.MEMOS:
		if m.has("hook"):
			assert_bool(Memo.met(save, m)).override_failure_message(m.id).is_false()


func test_finishing_the_game_files_its_memo() -> void:
	Profile.clear()
	Memo.file_ending(3, 5.0)
	assert_array(Array(Profile.filed())).is_equal(["game_end"])
	Profile.clear()


func test_the_ending_files_its_misses_its_clean_run_and_a_long_wait() -> void:
	assert_array(Array(Memo.ending_memos(Memo.END_MISSES, 10.0))).is_equal(["game_end", "end_misses"])
	assert_array(Array(Memo.ending_memos(0, Memo.END_HOLD))).is_equal(["game_end", "end_marksman", "end_hold"])
	assert_array(Array(Memo.ending_memos(1, Memo.END_HOLD - 1.0))).is_equal(["game_end"])


func test_notifying_a_memo_twice_files_it_once() -> void:
	Profile.clear()
	Memo.notify("end_radio_first")
	Memo.notify("end_radio_first")
	assert_array(Array(Profile.filed())).is_equal(["end_radio_first"])
	Profile.clear()


## The memos of chapter 3 (the map table, the farms, the war), in MEMOS order.
const CHAPTER_3 := ["farms_1", "farms_12", "floor_price", "insults_5", "no_taxes", "wars_won_1", "wars_won_10",
		"wars_lost_1", "war_exemplary", "annexed_1", "annexed_4", "war_skeleton_crew", "war_associates_only",
		"war_quick_retreat", "war_lost_untouched", "condense_32", "merge_10k"]


func test_the_first_and_the_twelfth_farm_owned_each_file_a_memo() -> void:
	var save := SaveGame.new()
	save.farms_owned = PackedStringArray(["K-1"])
	assert_bool(Memo.met(save, Memo.memo("farms_1"))).is_true()
	assert_bool(Memo.met(save, Memo.memo("farms_12"))).is_false()
	for n in 11:
		save.farms_owned.append("x-%d" % n)
	assert_bool(Memo.met(save, Memo.memo("farms_12"))).is_true()


func test_winning_a_war_with_a_single_figure_files_its_memo() -> void:
	var save := SaveGame.new()
	save.solo_wins = 1
	save.wars_won = 1
	assert_array(Array(_file_all(save))).contains(["wars_won_1", "war_skeleton_crew"])


func test_every_chapter_3_memo_is_hidden_until_chapter_3_and_gives_no_bonus() -> void:
	for id: String in CHAPTER_3:
		var m := Memo.memo(id)
		assert_int(int(m.get("chapter", 0))).override_failure_message(id).is_equal(3)
		assert_bool(m.has("key")).override_failure_message(id).is_false()



func test_every_memo_can_be_checked_on_a_fresh_save_whatever_its_condition() -> void:
	var save := SaveGame.new()
	for m: Dictionary in Memo.MEMOS:  # A hook memo or any new condition kind must not read a missing key.
		assert_bool(Memo.met(save, m)).override_failure_message(m.id).is_false()
	assert_dict(Memo.due(save)).is_empty()
	for m: Dictionary in Memo.MEMOS:
		assert_bool(Memo.hidden(m, PackedStringArray(), 1)).override_failure_message(m.id).is_equal(m.get("chapter", 1) > 1)


func test_a_memo_waits_hidden_with_its_clock_stopped_while_the_telescope_is_open() -> void:
	var kept := SaveManager.save
	SaveManager.save = SaveGame.new()
	SaveManager.save.stamped = PackedStringArray(["telescope"])
	var scope: Telescope = auto_free(load("res://entities/telescope/telescope.tscn").instantiate())
	add_child(scope)
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	memo.telescope = scope
	add_child(memo)
	memo.post({re = "MEMO 4-X", note = "Noted.", bonus = "No action is required."})
	memo._process(0.1)
	var paper := memo.get_node("Paper") as Control
	assert_bool(paper.visible).is_true()
	var clock: float = memo._t
	var view := scope.get_node("View/View") as TelescopeView
	view.open()
	memo._process(5.0)
	assert_bool(paper.visible).is_false()
	assert_float(memo._t).is_equal(clock)
	view.close()
	view.visible = false
	memo._process(0.1)
	assert_bool(paper.visible).is_true()
	assert_float(memo._t).is_equal_approx(clock + 0.1, 1e-6)
	SaveManager.save = kept


func test_a_long_memo_body_wraps_and_shrinks_to_fit_the_paper_instead_of_being_cut_off() -> void:
	var width := Memo.SIZE.x - 56.0
	var long := "The following items duplicate the function of other items.\nEffective immediately: removal this shift. Please do not wave at the removal crew, they will not wave back."
	var size := Memo.body_size(long, width)
	assert_int(size).is_greater_equal(Memo.BODY_MIN)
	var drawn := Memo.FONT.get_multiline_string_size(long, HORIZONTAL_ALIGNMENT_LEFT, width, size)
	assert_float(drawn.y).is_less_equal(Memo.BODY_BOTTOM - Memo.BODY_TOP)
	assert_float(drawn.x).is_less_equal(width)
	assert_int(Memo.body_size("Ten cabbages.\nNo action is required.", width)).is_equal(Memo.BODY_SIZE)  # Short: full size.


func test_every_memo_body_and_its_re_line_fit_the_paper_in_every_language() -> void:
	var width := Memo.SIZE.x - 56.0
	var was := TranslationServer.get_locale()
	for locale: String in preload("res://tests/game_locales.gd").all():
		TranslationServer.set_locale(locale)
		for m: Dictionary in Memo.MEMOS + [Memo.DEMO_COMPLETE, Memo.EVERY_PROJECTOR]:
			var line: String = tr("Effective immediately: ") + tr(m.bonus) if m.has("bonus") else tr(Memo.NO_BONUS)
			var body := tr(m.get("note", "")) + "\n" + line
			var drawn := Memo.FONT.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, width, Memo.body_size(body, width))
			assert_float(drawn.y).override_failure_message("%s %s body: %s" % [locale, m.id, body]).is_less_equal(Memo.BODY_BOTTOM - Memo.BODY_TOP)
			var re := Memo.re_line(m)
			var re_size := Num.fit_size(Memo.FONT, re, width, Memo.RE_SIZE, Memo.RE_MIN)
			assert_float(Memo.FONT.get_string_size(re, HORIZONTAL_ALIGNMENT_LEFT, -1, re_size).x).override_failure_message("%s %s RE: %s" % [locale, m.id, re]).is_less_equal(width)
	TranslationServer.set_locale(was)


## The memos of chapter 4 (THE SURVEY), in MEMOS order.
const CHAPTER_4 := ["survey_first_body", "survey_galaxy", "survey_universe", "survey_one_percent", "survey_done",
		"bodies_50", "head_office", "walkout_1", "survey_battle_1", "survey_underdog", "raid_outnumbered", "route_cleared",
		"boost_all_in", "grievance_ignored", "rocket_launched", "launch_delay", "merge_1b",
		"coins_1b", "condense_384", "camps_1"]


func test_every_chapter_4_memo_is_hidden_until_chapter_4_and_gives_no_bonus() -> void:
	for id: String in CHAPTER_4:
		var m := Memo.memo(id)
		assert_int(int(m.get("chapter", 0))).override_failure_message(id).is_equal(4)
		assert_bool(m.has("key")).override_failure_message(id).is_false()
		assert_bool(Memo.hidden(m, PackedStringArray(), 3)).override_failure_message(id).is_true()


func test_the_first_body_converted_and_the_fiftieth_each_file_a_memo() -> void:
	var save := SaveGame.new()
	save.bodies_converted = 1
	assert_array(Array(_file_all(save))).contains(["survey_first_body"]).not_contains(["bodies_50"])
	save.bodies_converted = 50
	assert_array(Array(_file_all(save))).contains(["bodies_50"])


func test_each_survey_tier_filed_files_its_memo() -> void:
	var save := SaveGame.new()
	save.survey_tier = 1
	assert_array(Array(_file_all(save))).contains(["survey_galaxy"]).not_contains(["survey_universe"])
	save.survey_tier = 2
	assert_array(Array(_file_all(save))).contains(["survey_universe"])


func test_one_percent_of_the_universe_and_the_whole_of_it_each_file_a_memo() -> void:
	var save := SaveGame.new()
	save.universe_owned = 0.99
	assert_bool(Memo.met(save, Memo.memo("survey_one_percent"))).is_false()
	save.universe_owned = 1.0
	assert_bool(Memo.met(save, Memo.memo("survey_one_percent"))).is_true()
	assert_bool(Memo.met(save, Memo.memo("survey_done"))).is_false()
	save.survey_done = true
	assert_bool(Memo.met(save, Memo.memo("survey_done"))).is_true()


func test_the_head_office_the_first_walkout_and_the_first_battle_won_each_file_a_memo() -> void:
	var save := SaveGame.new()
	save.directives_issued = 1
	save.walkouts = 1
	save.battles_won = 1
	assert_array(Array(_file_all(save))).contains(["head_office", "walkout_1", "survey_battle_1"])


func test_winning_a_fight_at_long_odds_files_the_risk_appetite_memo() -> void:
	var save := SaveGame.new()
	save.battles_won = 1
	assert_array(Array(_file_all(save))).not_contains(["survey_underdog"])
	save.underdog_wins = 1
	assert_array(Array(_file_all(save))).contains(["survey_underdog"])


func test_holding_off_a_raid_while_outnumbered_files_the_business_continuity_memo() -> void:
	var save := SaveGame.new()
	save.outnumbered_holds = 1
	assert_array(Array(_file_all(save))).contains(["raid_outnumbered"])


func test_cancelling_a_standing_order_files_the_order_rescinded_memo() -> void:
	var save := SaveGame.new()
	save.routes_cleared = 1
	assert_array(Array(_file_all(save))).contains(["route_cleared"])


func test_eight_boost_points_all_in_one_stat_file_the_specialist_memo_and_a_spread_does_not() -> void:
	var save := SaveGame.new()
	save.spec = {conversion = 7}
	assert_bool(Memo.boost_all_in(save)).is_false()  # Not enough points.
	save.spec = {conversion = 8, speed = 1}
	assert_bool(Memo.boost_all_in(save)).is_false()  # One point elsewhere.
	save.spec = {conversion = 8, speed = 0}
	assert_bool(Memo.met(save, Memo.memo("boost_all_in"))).is_true()


func test_a_grievance_left_open_ten_minutes_files_the_grievance_acknowledged_memo() -> void:
	var save := SaveGame.new()
	save.survey_since = PackedFloat64Array([-1.0, 100.0, -1.0])
	save.survey_time = 100.0 + Memo.GRIEVANCE_IGNORED - 1.0
	assert_bool(Memo.met(save, Memo.memo("grievance_ignored"))).is_false()
	save.survey_time = 100.0 + Memo.GRIEVANCE_IGNORED
	assert_bool(Memo.met(save, Memo.memo("grievance_ignored"))).is_true()
	save.survey_since = PackedFloat64Array([-1.0, -1.0, -1.0])  # Answered: no grievance open.
	assert_bool(Memo.met(save, Memo.memo("grievance_ignored"))).is_false()


func test_waiting_five_minutes_facing_the_gun_files_what_are_you_waiting_for() -> void:
	Profile.clear()
	Memo.wait_at_the_end(Memo.END_WAIT - 1.0)
	assert_array(Array(Profile.filed())).is_empty()
	Memo.wait_at_the_end(Memo.END_WAIT)
	Memo.wait_at_the_end(Memo.END_WAIT + 30.0)
	assert_array(Array(Profile.filed())).is_equal(["end_wait"])
	Profile.clear()


func test_a_click_within_two_seconds_of_facing_the_gun_files_no_further_questions() -> void:
	assert_array(Array(Memo.ending_memos(1, Memo.END_PROMPT))).is_equal(["game_end", "end_prompt"])
	assert_array(Array(Memo.ending_memos(1, Memo.END_PROMPT + 0.1))).is_equal(["game_end"])
	assert_array(Array(Memo.ending_memos(1, 0.4))).is_equal(["game_end", "end_prompt"])  # A fresh quick click.


func test_a_click_spammed_through_the_guns_turn_files_no_further_questions() -> void:
	assert_array(Array(Memo.ending_memos(1, 0.0))).is_equal(["game_end"])
	assert_array(Array(Memo.ending_memos(1, Memo.END_PROMPT_LEAST - 0.05))).is_equal(["game_end"])


func test_head_office_telling_you_off_for_an_unstamped_form_files_progress_is_required() -> void:
	var save := SaveGame.new()
	assert_bool(Memo.met(save, Memo.memo("progress_noted"))).is_false()
	save.progress_warned = true
	assert_array(Array(_file_all(save))).contains(["progress_noted"])


func test_the_inaction_memo_has_its_own_headline_not_the_boss_reports() -> void:
	assert_str(Memo.memo("progress_noted").re).is_not_equal(BossReport.Events.EVENTS.progress_required.report.re)


func test_a_memo_waits_hidden_with_its_clock_stopped_while_a_boss_report_is_up() -> void:
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	memo.post({re = "MEMO 4-X", note = "Noted."})
	var paper := memo.get_node("Paper") as Control
	BossReport.up = true
	memo._process(5.0)
	BossReport.up = false
	assert_bool(paper.visible).is_false()
	assert_float(memo._t).is_equal(0.0)
	memo._process(0.1)
	assert_bool(paper.visible).is_true()
	assert_float(memo._t).is_equal_approx(0.1, 1e-6)


func test_launching_the_rocket_files_off_site() -> void:
	var save := SaveGame.new()
	assert_bool(Memo.met(save, Memo.memo("rocket_launched"))).is_false()
	save.rocket_launched = true
	assert_array(Array(_file_all(save))).contains(["rocket_launched"])


func test_the_coin_merge_ladder_and_the_coins_on_hand_ladder_go_on_to_one_billion() -> void:
	var save := SaveGame.new()
	save.merge_top = 1000000000 - 1
	save.coins = 1000000000 - 1
	assert_array(Array(_file_all(save))).not_contains(["merge_1b", "coins_1b"])
	save.merge_top = 1000000000
	save.coins = 1000000000
	assert_array(Array(_file_all(save))).contains(["merge_1b", "coins_1b"])


func test_condensing_384_cabbages_into_one_files_degenerate_matter() -> void:
	var save := SaveGame.new()
	save.condense = 383
	assert_array(Array(_file_all(save))).not_contains(["condense_384"])
	save.condense = 384
	assert_array(Array(_file_all(save))).contains(["condense_384"])


func test_recovering_a_bandit_camp_files_property_recovered() -> void:
	var save := SaveGame.new()
	save.camps_recovered = 1
	assert_array(Array(_file_all(save))).contains(["camps_1"])


func test_ten_minutes_with_the_authorised_rocket_on_the_pad_files_awaiting_clearance() -> void:
	var save := SaveGame.new()
	save.pad_seconds = 599.0
	assert_bool(Memo.met(save, Memo.memo("launch_delay"))).is_false()
	save.pad_seconds = 600.0
	assert_bool(Memo.met(save, Memo.memo("launch_delay"))).is_true()


func test_the_field_line_ringing_two_minutes_files_please_hold() -> void:
	var save := SaveGame.new()
	save.line_rang = 119.0
	assert_bool(Memo.met(save, Memo.memo("please_hold"))).is_false()
	save.line_rang = 120.0
	assert_bool(Memo.met(save, Memo.memo("please_hold"))).is_true()


func test_tractors_out_harvesting_100_hand_pulls_file_made_redundant() -> void:
	var save := SaveGame.new()
	save.hand_harvested = 50
	save.tractor_harvested = 500
	assert_bool(Memo.met(save, Memo.memo("made_redundant"))).is_false()  # Too few by hand to be outdone.
	save.hand_harvested = Memo.REDUNDANT_HANDS
	save.tractor_harvested = Memo.REDUNDANT_HANDS
	assert_bool(Memo.met(save, Memo.memo("made_redundant"))).is_false()  # A tie is not outperformed.
	save.tractor_harvested += 1
	assert_bool(Memo.met(save, Memo.memo("made_redundant"))).is_true()


func test_a_grown_mini_sold_and_a_crate_bought_in_the_squeeze_each_file_a_chapter_2_memo() -> void:
	var save := SaveGame.new()
	save.grown_sold = 1
	save.loss_packs = 1
	assert_array(Array(_file_all(save))).contains(["grown_1", "at_a_loss"])
	for id: String in ["grown_1", "made_redundant", "at_a_loss"]:
		assert_int(int(Memo.memo(id).get("chapter", 0))).override_failure_message(id).is_equal(2)


func test_25_catches_in_a_row_a_lit_crate_hit_and_a_triple_stacked_sale_each_file_a_desk_feat() -> void:
	var save := SaveGame.new()
	save.best_streak = 24
	assert_array(Array(_file_all(save))).not_contains(["combo_25"])
	save.best_streak = 25
	save.target_hits = 1
	save.synergies = 1
	assert_array(Array(_file_all(save))).contains(["combo_25", "target_hit", "synergy"])


func test_settling_a_start_save_earns_what_it_meets_once_without_filing_it() -> void:
	Profile.clear()
	var save := SaveGame.new()
	save.sold = 9000
	Memo.settle(save)
	var street := save.marketing
	assert_array(Array(save.milestones)).contains(["units_10", "units_10000"])
	assert_float(street).is_equal_approx(1.25 * 1.25, 0.0001)  # units_25 and units_10000, each once.
	assert_dict(Memo.due(save)).is_empty()  # The world's first check finds nothing to file.
	Memo.settle(save)
	assert_float(save.marketing).is_equal_approx(street, 0.0001)
	assert_array(Array(Profile.filed())).is_empty()
	Profile.clear()


func test_inbox_zero_needs_every_card_but_the_gun() -> void:
	var save := SaveGame.new()
	var last := ""
	for card: Dictionary in UpgradeDesk.CARDS:
		if card.id != Memo.Events.GUN_CARD:
			save.stamped.append(card.id)
			last = card.id
	assert_bool(Memo.met(save, Memo.memo("every_card"))).is_true()
	save.stamped.remove_at(save.stamped.find(last))
	assert_bool(Memo.met(save, Memo.memo("every_card"))).is_false()


## The save fields each `when` rule in met() reads (a new rule must be listed here to pass).
const WHEN_FIELDS := {
	boost_all_in = ["spec"],
	survey_finished = ["survey_done"],
	grievance_ignored = ["survey_since", "survey_time"],
	made_redundant = ["hand_harvested", "tractor_harvested"],
}


## Every game script (not tests, not debug tools, not the memos themselves): path -> its text.
func _game_sources() -> Dictionary:
	var out := {}
	var dirs := ["res://entities", "res://worlds", "res://globalScripts", "res://ui"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			dirs.append(dir.path_join(sub))
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".gd") and not file.begins_with("debug_") and file != "milestone_memo.gd":
				out[dir.path_join(file)] = FileAccess.get_file_as_string(dir.path_join(file))
	return out


## Whether some game source assigns, adds to, appends to or earns save field `field` (or a projector or
## farm tree node `add`s to it).
func _written(sources: Dictionary, field: String) -> bool:
	var writes := RegEx.create_from_string("\\.%s\\s*(\\+=|-=|=(?!=))|\\.%s\\.append\\(|earn\\(&\"%s\"|add = \\{[^}]*\\b%s = " % [field, field, field, field])
	return sources.values().any(func(text: String) -> bool: return writes.search(text) != null)


func test_every_memo_waits_on_something_the_game_itself_raises_never_only_a_test_or_a_debug_start() -> void:
	var sources := _game_sources()
	var hooks_ending := Array(Memo.ending_memos(Memo.END_MISSES, Memo.END_HOLD)) + Array(Memo.ending_memos(0, Memo.END_PROMPT))
	var calls_ending := sources.values().any(func(text: String) -> bool: return text.contains("Memo.file_ending("))
	var calls_wait := sources.values().any(func(text: String) -> bool: return text.contains("Memo.wait_at_the_end("))
	for m: Dictionary in Memo.MEMOS:
		var fields: Array = []
		if m.has("stat"):
			fields = [m.stat]
		elif m.has("flag"):
			fields = [m.flag]
		elif m.has("when"):
			assert_bool(WHEN_FIELDS.has(m.when)).override_failure_message("%s: list its when rule's fields" % m.id).is_true()
			fields = WHEN_FIELDS.get(m.when, [])
		elif m.has("card"):
			assert_bool(m.card == "*" or not UpgradeDesk.card_data(m.card).is_empty()) \
					.override_failure_message("%s: no desk card %s" % [m.id, m.card]).is_true()
		elif m.has("node"):
			assert_bool(Projector.node_data(m.node).is_empty()).override_failure_message("%s: no projector node %s" % [m.id, m.node]).is_false()
		elif m.has("hook"):
			var notified := sources.values().any(func(text: String) -> bool: return text.contains("notify(\"%s\")" % m.id))
			var filed: bool = (m.id in hooks_ending and calls_ending) or (m.id == "end_wait" and calls_wait)
			assert_bool(notified or filed).override_failure_message("%s: no game code files this hook" % m.id).is_true()
		for field: String in fields:
			assert_bool(SaveGame.new().get(field) != null).override_failure_message("%s: no save field %s" % [m.id, field]).is_true()
			assert_bool(_written(sources, field)).override_failure_message("%s: nothing in the game writes %s" % [m.id, field]).is_true()


func test_the_files_drawer_runs_out_on_open_and_back_in_on_close() -> void:
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	var out := memo.get_node("FilesOut") as AudioStreamPlayer
	var back := memo.get_node("FilesBack") as AudioStreamPlayer
	assert_bool(out.playing).is_false()  # Not on load, when the files start shut.
	memo._open_files()
	assert_bool(out.playing).is_true()
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	memo._input(esc)
	assert_bool(back.playing).is_true()


func test_switching_the_files_tab_flicks_a_cardboard_tab() -> void:
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	memo._open_files()
	var flick := memo.get_node("TabFlick") as AudioStreamPlayer
	assert_bool(flick.playing).is_false()
	memo._boss_tab.button_pressed = true
	assert_bool(flick.playing).is_true()


func after_test() -> void:
	ProjectSettings.set_setting("game/demo", false)


func test_the_demo_files_probation_complete_once_the_family_farm_is_bought_in_family_businesss_place() -> void:
	ProjectSettings.set_setting("game/demo", true)
	var save := SaveGame.new()
	save.sold = 50000
	save.coins = 100000
	assert_array(Array(_file_all(save))).not_contains(["demo_complete"])  # Not before the farm.
	save.stamped.append("family_farm")
	assert_array(Array(_file_all(save))).is_equal(["demo_complete"])  # FAMILY BUSINESS is the full game's.
	assert_str(Memo.memo("demo_complete").re).is_equal("PROBATION COMPLETE")
	assert_dict(Memo.memo("chapter_2")).is_empty()
	assert_int(Memo.memos().size()).is_equal(Memo.MEMOS.size() + 1)  # And NOTHING LEFT TO PROJECT.


func test_the_full_game_has_no_demo_memo_in_its_files_counts_or_steam_list() -> void:
	var save := SaveGame.new()
	save.stamped.append("family_farm")
	assert_array(Array(_file_all(save))).not_contains(["demo_complete"])
	assert_array(Memo.memos().map(func(m: Dictionary) -> String: return m.id)).not_contains(["demo_complete"])
	assert_dict(Memo.memo("demo_complete")).is_empty()
	var filed := PackedStringArray(["units_10", "demo_complete"])  # A profile shared with the demo.
	assert_int(Memo.filed_count(filed)).is_equal(1)
	assert_array(Memo.files_order(filed).map(func(m: Dictionary) -> String: return m.id)).not_contains(["demo_complete"])


func test_a_steam_memo_shows_the_steam_badge_and_a_memo_kept_off_steam_does_not() -> void:
	Profile.clear()
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	memo._open_files()
	var order := Memo.files_order(Profile.filed())
	var cards: Array[Node] = memo._grid.get_children()
	var badge := {}
	for i in order.size():
		badge[order[i].id] = cards[i].get_meta(&"steam")
	assert_bool(badge.units_1000).is_true()
	assert_bool(badge.units_100).is_false()  # CONTRIBUTION NOTED is the demo's only.
	assert_bool(badge.units_10).is_false()
	assert_bool(badge.harvest_1).is_false()
	# The badge in view takes the mouse for its tooltip (the first card's, at the top of the list).
	await await_idle_frame()
	var first: Control = cards[0]
	assert_bool(memo._on_badge(first.global_position + Memo.BADGE.get_center())).is_equal(first.get_meta(&"steam"))


func test_the_badges_tooltip_names_it_a_steam_achievement() -> void:
	assert_str(Memo.STEAM_TIP).contains("Steam achievement")


func test_a_memo_cards_steam_badge_sits_bottom_right_and_its_filed_date_top_right() -> void:
	var card := Rect2(Vector2.ZERO, Memo.CARD)
	assert_bool(card.encloses(Memo.BADGE)).is_true()
	assert_float(Memo.BADGE.end.x).is_greater(Memo.CARD.x * 0.9)
	assert_float(Memo.BADGE.end.y).is_greater(Memo.CARD.y * 0.8)
	assert_float(Memo.DATE_AT.x).is_greater(Memo.CARD.x * 0.9)
	assert_float(Memo.DATE_AT.y).is_less(Memo.CARD.y * 0.2)
	assert_float(Memo.DATE_AT.y).is_less(Memo.BADGE.position.y)  # The two never meet.


func test_a_boss_note_shows_the_signature_signed_on_it_and_one_never_signed_shows_none() -> void:
	var Signatures := preload("res://globalScripts/signatures.gd")
	var real_dir := Signatures.dir
	Signatures.dir = OS.get_temp_dir().path_join("cabbage_files_signatures_test")
	Signatures.clear()
	Signatures.save("welcome", [PackedVector2Array([Vector2(40, 320), Vector2(120, 345), Vector2(200, 330)])] as Array[PackedVector2Array])
	var signed := Signatures.texture("welcome")
	var unsigned := Signatures.texture("supply_squeeze")
	var again := Signatures.texture("welcome")
	Signatures.clear()
	Signatures.dir = real_dir
	assert_object(signed).is_not_null()
	assert_object(unsigned).is_null()
	assert_object(again).is_same(signed)  # Read once, then cached.
	# Drawn small, on the signature line, inside the card.
	var at := Memo.signature_rect(signed.get_size())
	assert_bool(at.size.x <= Memo.SIGN_BOX.x and at.size.y <= Memo.SIGN_BOX.y).is_true()
	assert_bool(Rect2(Vector2.ZERO, Memo.REPORT_CARD).encloses(at)).is_true()
	assert_float(at.end.y).is_greater(Memo.SIGN_LINE.position.y - 1.0)


func test_every_memo_has_an_image_and_a_locked_image() -> void:
	assert_str(Memo.memo_image(Memo.memo("units_100"), false)).is_equal("res://assets/sprites/achievements/UNITS_100.png")
	assert_str(Memo.memo_image(Memo.memo("units_100"), true)).is_equal("res://assets/sprites/achievements/UNITS_100_locked.png")
	for m: Dictionary in Memo.MEMOS + [Memo.DEMO_COMPLETE, Memo.EVERY_PROJECTOR]:
		assert_str(Memo.memo_image(m, false)).override_failure_message(m.id + " has no image").is_not_empty()
		assert_str(Memo.memo_image(m, true)).override_failure_message(m.id + " has no locked image").is_not_empty()


func test_a_memo_kept_off_steam_shows_its_image_but_no_steam_badge() -> void:
	Profile.clear()
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	memo._open_files()
	var order := Memo.files_order(Profile.filed())
	var off_steam := ["units_10", "units_25", "units_250", "units_2500", "coins_10000", "catches_50", "harvest_1"]
	for id: String in off_steam:
		assert_bool(Memo.Achievements.is_steam(Memo.memo(id))).is_false()
		assert_str(Memo.memo_image(Memo.memo(id), false)).is_not_empty()
		var card: Control = memo._grid.get_child(order.find(Memo.memo(id)))
		assert_bool(card.get_meta(&"steam")).override_failure_message(id + " shows the Steam badge").is_false()


func test_a_memos_card_holds_its_image_so_it_is_drawn_not_blank() -> void:
	Profile.clear()
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	memo._open_files()
	await _frames(3)
	var card: Control = memo._grid.get_child(Memo.files_order(Profile.filed()).find(Memo.memo("units_100")))
	assert_object(card.get_meta(&"image", null)).is_instanceof(Texture2D)


func _frames(n: int) -> void:
	for i in n:
		await await_idle_frame()


func test_reopening_the_files_finds_each_tab_scrolled_where_it_was_left() -> void:
	Profile.clear()
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	memo._open_files()
	await _frames(Memo.RESTORE_FRAMES + 2)
	memo._list.scroll_vertical = 600
	memo._close_files()
	UiFeel.finish(memo._shade)
	assert_bool(memo._files.visible).is_false()
	memo._open_files()
	await _frames(Memo.RESTORE_FRAMES + 2)
	assert_int(memo._list.scroll_vertical).is_equal(600)
	memo._boss_tab.button_pressed = true  # The boss notes have their own place: the top.
	await _frames(Memo.RESTORE_FRAMES + 2)
	assert_int(memo._list.scroll_vertical).is_equal(0)
	memo._memos_tab.button_pressed = true
	await _frames(Memo.RESTORE_FRAMES + 2)
	assert_int(memo._list.scroll_vertical).is_equal(600)


func test_filing_a_memo_records_its_time_once_and_never_overwrites_it() -> void:
	Profile.clear()
	Profile.file(PackedStringArray(["units_10"]))
	var first := Profile.filed_at("units_10")
	assert_int(first).is_greater(0)
	var times: Dictionary = Profile.read("files", "times", {})
	times["units_10"] = 5
	Profile.write("files", "times", times)
	Profile.file(PackedStringArray(["units_10", "units_25"]))
	assert_int(Profile.filed_at("units_10")).is_equal(5)
	assert_int(Profile.filed_at("units_25")).is_greater(0)
	Profile.clear()


func test_an_old_saves_memos_moved_into_the_profile_get_no_made_up_time() -> void:
	Profile.clear()
	Profile.migrate(PackedStringArray(["units_10"]))
	assert_int(Profile.filed_at("units_10")).is_equal(0)
	Profile.clear()


func test_signing_a_boss_report_records_its_time_once() -> void:
	var save := SaveGame.new()
	save.file_report("welcome")
	assert_array(Array(save.reports)).is_equal(["welcome"])
	assert_int(save.report_times.welcome).is_greater(0)
	assert_bool(SaveGame.stamp(save.report_times, "welcome", 7)).is_false()
	assert_int(save.report_times.welcome).is_not_equal(7)


func test_an_entry_filed_without_a_time_says_so_and_never_shows_a_made_up_date() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	assert_str(Memo.filed_line(0, 0)).is_equal("FILED: date not recorded")
	# 2026-12-12 13:32 UTC, an hour east of it.
	assert_str(Memo.filed_line(1797082320, 60)).is_equal("FILED 2026-12-12, 14:32")
	TranslationServer.set_locale(locale)


func test_the_demos_files_list_only_the_memos_the_demo_can_earn_and_the_full_game_lists_all() -> void:
	ProjectSettings.set_setting("game/demo", true)
	var demo := Memo.files_order(PackedStringArray(["units_10", "harvest_500"]))
	var tab := Memo.memos_tab_text("MEMOS", PackedStringArray(["units_10", "harvest_500"]))
	ProjectSettings.set_setting("game/demo", false)
	var ids := demo.map(func(m: Dictionary) -> String: return m.id)
	assert_bool(ids.has("demo_complete") and ids.has("units_10")).is_true()
	assert_bool(ids.has("harvest_500") or ids.has("game_end") or ids.has("chapter_2")).is_false()
	assert_bool(demo.all(func(m: Dictionary) -> bool: return m.get("chapter", 1) <= 1)).is_true()
	assert_str(tab).is_equal("MEMOS  1 / %d" % demo.size())
	assert_int(Memo.files_order(PackedStringArray()).size()).is_equal(Memo.MEMOS.size())


## Bonuses for selling or holding enough that land in chapter 3 or later pay at most +25% each
## (user 2026-12-17: the street's x2 at 8,500 sold made chapter 3 "crazy"; chapters 1-2 keep theirs).
func test_no_sales_memo_from_chapter_3_on_pays_more_than_a_quarter() -> void:
	for m: Dictionary in Memo.MEMOS:
		if m.has("mul") and (m.get("chapter", 1) >= 3 or int(m.get("at", 0)) >= 8500):
			assert_float(float(m.mul)).override_failure_message(m.id).is_less_equal(1.25)


func test_welcome_to_desk_4_is_filed_once_the_first_boss_note_is_signed() -> void:
	var save := SaveGame.new()
	assert_bool(Memo.met(save, Memo.memo("welcome_desk_4"))).is_false()
	save.file_report("welcome")
	assert_array(Array(_file_all(save))).is_equal(["welcome_desk_4"])


func test_premium_positioning_needs_a_chalked_price_of_99() -> void:
	var save := SaveGame.new()
	save.sale_price = 98
	assert_bool(Memo.met(save, Memo.memo("price_10"))).is_false()
	save.sale_price = 99
	assert_bool(Memo.met(save, Memo.memo("price_10"))).is_true()


func test_a_price_of_99_can_be_chalked_in_chapter_1_with_its_marketing() -> void:
	# The acceptance meter (x1.2), the street posters (x1.5), OUTPUT OBSERVED (x1.25) and the demo's slogans
	# and campaigns: the slate's top price reaches $99 before the family farm.
	var marketing := 1.2 * 1.5 * 1.25
	for id in Projector.demo_nodes():
		marketing *= Projector.node_data(id).get("mul", {}).get("marketing", 1.0)
	assert_int(PriceSlate.max_price(marketing)).is_greater_equal(99)


func test_the_demo_files_nothing_left_to_project_once_every_demo_projector_upgrade_is_bought() -> void:
	ProjectSettings.set_setting("game/demo", true)
	var save := SaveGame.new()
	var nodes := Projector.demo_nodes()
	save.tree_bought = nodes.slice(0, nodes.size() - 1)
	var short := Memo.met(save, Memo.memo("every_projector"))
	save.tree_bought.append(nodes[-1])
	var full := Memo.met(save, Memo.memo("every_projector"))
	ProjectSettings.set_setting("game/demo", false)
	assert_bool(short).is_false()
	assert_bool(full).is_true()


func test_nothing_left_to_project_is_the_demos_only_and_never_in_the_full_game() -> void:
	assert_dict(Memo.memo("every_projector")).is_empty()
	assert_array(Memo.files_memos().map(func(m: Dictionary) -> String: return m.id)).not_contains(["every_projector"])
	ProjectSettings.set_setting("game/demo", true)
	var demo := Memo.memo("every_projector")
	ProjectSettings.set_setting("game/demo", false)
	assert_str(demo.get("re", "")).is_equal("NOTHING LEFT TO PROJECT")


func test_the_demos_projector_upgrades_are_every_one_little_more_please_can_still_buy_past_the_farm() -> void:
	var nodes := Projector.demo_nodes()
	assert_bool(nodes.has("slogan_1") and nodes.has("pack_1") and nodes.has("conveyor_2")).is_true()
	# Dearer than the desk limits, open once the farm lifts them: the demo plays on and sells them.
	assert_bool(nodes.has("mat_5") and nodes.has("slogan_4") and nodes.has("target_shower")).is_true()
	# Behind a chapter 2 card (UpgradeDesk.needs_farm) the demo never deals.
	assert_bool(nodes.has("mat_6") or nodes.has("conveyor_3")).is_false()
	for id in nodes:
		assert_bool(Projector.node_data(id).get("dept", false)).override_failure_message(id).is_false()
	assert_bool(nodes.has("slogan_6") or nodes.has("stock_100") or nodes.has("double_findings")).is_false()


func test_a_memo_never_covers_the_war_result_paper() -> void:
	var view := Vector2(1920, 1080)
	var report := Rect2(520, 230, 565, 750)  # The after-action report on the map table at 1080p.
	var rest := Memo.rest_at(view, report)
	var paper := Rect2(rest - Memo.SIZE / 2.0, Memo.SIZE)
	assert_bool(paper.intersects(report)).is_false()
	assert_bool(Rect2(Vector2.ZERO, view).encloses(paper)).is_true()
	assert_float(rest.x).is_greater(report.end.x)  # Beside it on the right, where there is room.


func test_a_memo_steps_left_of_a_war_result_paper_with_no_room_on_its_right() -> void:
	var view := Vector2(1920, 1080)
	var report := Rect2(1000, 230, 800, 750)
	var rest := Memo.rest_at(view, report)
	assert_bool(Rect2(rest - Memo.SIZE / 2.0, Memo.SIZE).intersects(report)).is_false()


func test_with_no_war_result_paper_up_a_memo_rests_bottom_centre() -> void:
	assert_vector(Memo.rest_at(Vector2(1920, 1080))).is_equal(Vector2(960, 1080 - Memo.SIZE.y / 2.0 - 40.0))


func test_no_files_card_cuts_off_its_title_or_text_in_any_language() -> void:
	var was := TranslationServer.get_locale()
	var width := Memo.CARD.x - (Memo.CARD.y - 16.0 + 18.0) - 18.0
	var foot_width := Memo.BADGE.position.x - 10.0 - (Memo.CARD.x - 18.0 - width)
	for locale: String in preload("res://tests/game_locales.gd").all():
		TranslationServer.set_locale(locale)
		for m: Dictionary in Memo.files_memos():
			var foot: String = tr("Effective: ") + tr(m.bonus) if m.has("bonus") else tr(m.note)
			for print_line: Array in [[Memo.FONT, tr(m.re), width, Memo.TITLE_SIZE, 1], [Memo.BODY_FONT, tr(m.how), width, Memo.HOW_SIZE, Memo.TEXT_LINES],
					[Memo.FONT, foot, foot_width, Memo.FOOT_SIZE, Memo.TEXT_LINES]]:
				var px := Memo.files_size(print_line[0], print_line[1], print_line[2], print_line[3], print_line[4])
				assert_bool(Num.fits(print_line[0], print_line[1], px, print_line[2], print_line[2], print_line[4])) \
						.override_failure_message("%s %s cut off at %d px: %s" % [locale, m.id, px, print_line[1]]).is_true()
	TranslationServer.set_locale(was)
	assert_int(Memo.files_size(Memo.FONT, "SHORT", width, Memo.TITLE_SIZE, 1)).is_equal(Memo.TITLE_SIZE)
