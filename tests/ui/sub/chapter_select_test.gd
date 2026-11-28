extends GdUnitTestSuite

const SCENE := preload("res://ui/sub/settings_ui.tscn")
const DebugStarts := preload("res://ui/sub/debug_starts.gd")


func before_test() -> void:
	Profile.clear()


func after_test() -> void:
	Profile.clear()


func _start(index: int) -> SaveGame:
	return ResourceLoader.load(ChapterSelect.STARTS[index], "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame


func _shown_settings() -> Control:
	var menu: Control = auto_free(SCENE.instantiate())
	add_child(menu)
	menu.enable()
	return menu


func test_the_chapter_select_stays_hidden_until_the_game_is_finished() -> void:
	assert_bool(ChapterSelect.is_unlocked()).is_false()
	assert_bool(_shown_settings().get_node("%ChapterSelectRow").visible).is_false()


func test_finishing_the_game_shows_the_chapter_select_in_the_settings() -> void:
	ChapterSelect.unlock()
	assert_bool(_shown_settings().get_node("%ChapterSelectRow").visible).is_true()


func test_the_unlock_survives_loading_a_chapter() -> void:
	ChapterSelect.unlock()
	var kept := SaveManager.save
	SaveManager.save = DebugStarts.prepared(_start(1))  # What a chapter load swaps in.
	assert_bool(ChapterSelect.is_unlocked()).is_true()
	SaveManager.save = SaveGame.new()  # Or a new game.
	assert_bool(ChapterSelect.is_unlocked()).is_true()
	SaveManager.save = kept


func test_the_unlock_survives_a_restart() -> void:
	ChapterSelect.unlock()
	Profile._config = null  # Read back from disk.
	assert_bool(ChapterSelect.is_unlocked()).is_true()


func test_choosing_a_chapter_asks_first_and_cancelling_keeps_the_save() -> void:
	ChapterSelect.unlock()
	var menu := _shown_settings()
	var kept := SaveManager.save
	menu.get_node("%ChapterSelectRow/Chapters/Chapter3").clicked.emit()
	assert_bool(menu.get_node("%ChapterConfirm").visible).is_true()
	assert_int(menu._chapter).is_equal(2)
	menu.get_node("%ChapterConfirm/Panel").cancelled.emit()
	assert_bool(menu.get_node("%ChapterConfirm").visible).is_false()
	assert_object(SaveManager.save).is_same(kept)


func test_there_is_one_start_per_chapter_and_survey_tier_and_chapter_one_is_a_new_game() -> void:
	assert_int(ChapterSelect.STARTS.size()).is_equal(7)
	assert_str(ChapterSelect.STARTS[0]).is_empty()
	for i in range(1, ChapterSelect.STARTS.size()):
		assert_object(_start(i)).override_failure_message(ChapterSelect.STARTS[i]).is_not_null()


func test_chapter_two_starts_with_the_family_farm_card_on_offer() -> void:
	var save := _start(1)
	assert_bool(save.supply_warning).is_true()
	assert_bool(save.stamped.has("family_farm")).is_false()
	assert_bool(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save).has("family_farm")).is_true()


func test_chapter_three_starts_on_the_promotion_paper() -> void:
	var save := _start(2)
	assert_bool(UpgradeDesk.Events.chapter_3(save)).is_true()
	assert_array(BossReport.due(save)).is_equal(["invest_in_growth"])
	assert_int(save.farms_owned.size()).is_equal(0)


func test_chapter_four_starts_with_the_stars_card_ready_to_stamp() -> void:
	var save := _start(3)
	assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)).is_equal(["stars"])
	assert_bool(UpgradeDesk.affords(save, UpgradeDesk.costs(UpgradeDesk.card_data("stars")))).is_true()
	assert_bool(UpgradeDesk.Events.chapter_3_done(save)).is_false()


func test_every_start_has_its_button_in_the_chapter_select() -> void:
	ChapterSelect.unlock()
	assert_int(_shown_settings().get_node("%ChapterSelectRow/Chapters").get_child_count()).is_equal(ChapterSelect.STARTS.size())


func test_every_survey_tier_start_opens_on_its_tier() -> void:
	# 4a: SYSTEM just after the launch, LAUNCH PAYLOAD in the tray. 4b: GALAXY just after SYSTEM files
	# itself, its paper due and DRONE SPECIFICATION open.
	# 4c: UNIVERSE just after GALAXY files itself, its two papers due, the cards up to THE STALK stamped
	# and STANDING DIRECTIVE waiting on the tape.
	for at: Array in [[4, 0, "replication_clause"], [5, 1, "drone_spec"], [6, 2, ""]]:
		var save := _start(at[0])
		var path: String = ChapterSelect.STARTS[at[0]]
		assert_bool(save.rocket_launched).override_failure_message(path).is_true()
		assert_array(Array(save.rocket_assembled)).override_failure_message(path).is_equal(UpgradeDesk.ROCKET_PARTS)
		assert_int(save.survey_tier).override_failure_message(path).is_equal(at[1])
		if at[2] != "":
			assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)).override_failure_message(path).contains([at[2]])
	assert_bool(_start(4).survey_owner.is_empty()).is_true()  # SYSTEM opens fresh at the first step.
	assert_array(BossReport.due(_start(4))).is_empty()
	assert_array(BossReport.due(_start(5))).is_equal(["galaxy_open"])
	assert_bool(_start(5).stamped.has("rezone_sun")).is_true()
	var universe := _start(6)
	assert_array(BossReport.due(universe)).is_equal(["universe_open"])  # The station commissions at the first step.
	universe.station_commissioned = true
	assert_array(BossReport.due(universe)).is_equal(["universe_open", "head_office_operational"])
	universe.station_commissioned = false
	assert_bool(universe.stamped.has("station_stalk")).is_true()
	assert_bool(universe.stamped.has("standing_directive")).is_false()
	assert_bool(UpgradeDesk.survey_waiting(universe)).is_true()


func test_the_universe_start_opens_with_the_galaxys_fleet_as_home_garrison() -> void:
	const GalaxyBoard := preload("res://tests/entities/telescope/galaxy_board.gd")
	var save := _start(6)
	assert_bool(save.survey_owner.is_empty()).is_true()  # The UNIVERSE board opens fresh at the first step.
	var survey := GalaxyBoard.on(Survey.new())  # Any lane board: the fleet lands at home whatever the board.
	survey.load_from(save)
	survey.step(0.001)
	assert_float(survey.drones[0]).is_greater(1e20)  # tools/survey_sim.py: 2.08e20 at the UNIVERSE turn.
	assert_float(save.survey_away).is_equal(0.0)


func test_the_universe_start_holds_the_sims_share_tape_place_and_battles_at_the_turn() -> void:
	var save := _start(6)
	assert_float(save.universe_owned).is_equal(5e-11)  # GALAXY filed whole: 5e17 Earths.
	assert_int(save.survey_tape_place).is_equal(floori(Survey.tape_places(save.universe_owned)))
	assert_int(SurveyTree.level(save, "fleet")).is_equal(4)
	assert_int(save.autonomy_bought).is_equal(2)
	assert_int(save.battles_lost).is_greater(0)


func test_the_galaxy_start_opens_with_systems_fleet_carried_to_the_branch_office() -> void:
	const GalaxyBoard := preload("res://tests/entities/telescope/galaxy_board.gd")
	var save := _start(5)
	var survey := GalaxyBoard.on(Survey.new())
	survey.load_from(save)
	assert_int(survey.owner.size()).is_equal(GalaxyBoard.TITLE.size())
	assert_int(survey.owner.count(Survey.OURS)).is_equal(1)
	assert_int(survey.owner[0]).is_equal(Survey.OURS)
	assert_float(survey.drones[0]).is_greater(10000.0)  # tools/survey_sim.py: ~35K at the GALAXY opening.
	for i in range(1, survey.size()):
		assert_float(survey.resist[i]).is_equal(GalaxyBoard.r0(i))
	assert_int(survey.hand_at.size()).is_equal(survey.size())


func test_the_galaxy_start_holds_the_sims_share_tape_place_and_tree_at_the_galaxy_opening() -> void:
	var save := _start(5)
	assert_float(save.universe_owned).is_equal(3.3345e-23)  # SYSTEM filed whole: 333,450 Earths.
	assert_int(save.survey_tape_place).is_equal(floori(Survey.tape_places(save.universe_owned)))
	assert_int(save.survey_tape_place).is_equal(5)
	assert_int(SurveyTree.level(save, "delegate")).is_equal(1)
	assert_int(SurveyTree.level(save, "onboard")).is_equal(2)


func test_no_chapter_start_carries_a_playtest_log() -> void:
	for i in range(1, ChapterSelect.STARTS.size()):
		assert_array(_start(i).playtest_log).override_failure_message(ChapterSelect.STARTS[i]).is_empty()


func test_the_chapter_starts_ship_in_the_export_and_the_debug_starts_do_not() -> void:
	var presets := ConfigFile.new()
	assert_int(presets.load("res://export_presets.cfg")).is_equal(OK)
	var include: String = presets.get_value("preset.0", "include_filter")
	var exclude: String = presets.get_value("preset.0", "exclude_filter")
	assert_str(include).contains("ressources/save/chapter_starts/*")
	assert_str(exclude).not_contains("chapter_starts")
	assert_str(exclude).contains("ressources/save/debug_starts/*")
	for path: String in ChapterSelect.STARTS:
		assert_bool(path.contains("debug_starts")).is_false()

