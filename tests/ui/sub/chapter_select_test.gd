extends GdUnitTestSuite

const SCENE := preload("res://ui/sub/chapter_select.tscn")
const MENU := preload("res://ui/in_game_menu.tscn")
const SETTINGS := preload("res://ui/sub/settings_ui.tscn")
const DebugStarts := preload("res://ui/sub/debug_starts.gd")


var _demo_was: bool


func before_test() -> void:
	Profile.clear()
	_demo_was = ProjectSettings.get_setting("game/demo", false)
	ProjectSettings.set_setting("game/demo", false)


func after_test() -> void:
	Profile.clear()
	ProjectSettings.set_setting("game/demo", _demo_was)


func _start(index: int) -> SaveGame:
	return ResourceLoader.load(ChapterSelect.STARTS[index], "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame


func _shown_page() -> ChapterSelect:
	var page: ChapterSelect = auto_free(SCENE.instantiate())
	add_child(page)
	page.enable()
	return page


func _shown_menu() -> Control:
	var menu: Control = auto_free(MENU.instantiate())
	add_child(menu)
	menu.show()
	return menu


# Pushed through the viewport like a real key press (in_game_menu_test.gd).
func _press_escape() -> void:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	get_tree().root.push_input(event)


func test_the_chapters_entry_stays_hidden_in_the_main_menu_until_the_game_is_finished() -> void:
	assert_bool(ChapterSelect.is_unlocked()).is_false()
	assert_bool(_shown_menu().get_node("%Chapters").visible).is_false()


func test_finishing_the_game_shows_the_chapters_entry_in_the_main_menu() -> void:
	ChapterSelect.unlock()
	assert_bool(_shown_menu().get_node("%Chapters").visible).is_true()


func test_the_demo_never_shows_the_chapters_entry_even_after_the_full_game_was_finished() -> void:
	ChapterSelect.unlock()
	ProjectSettings.set_setting("game/demo", true)
	assert_bool(ChapterSelect.is_unlocked()).is_false()
	assert_bool(_shown_menu().get_node("%Chapters").visible).is_false()


func test_the_chapters_entry_opens_the_chapter_list_in_place_of_the_menu() -> void:
	ChapterSelect.unlock()
	var menu := _shown_menu()
	menu.get_node("%Chapters").clicked.emit()
	assert_bool(menu.chapter_select.visible).is_true()
	assert_bool(menu.page.visible).is_false()


func test_escape_on_the_chapter_list_returns_to_the_main_menu_instead_of_closing_it() -> void:
	ChapterSelect.unlock()
	var menu := _shown_menu()
	menu.get_node("%Chapters").clicked.emit()
	_press_escape()
	assert_bool(menu.chapter_select.visible).is_false()
	assert_bool(menu.page.visible).is_true()
	assert_bool(menu.visible).is_true()


func test_escape_on_the_overwrite_question_cancels_it_back_to_the_chapter_list() -> void:
	ChapterSelect.unlock()
	var menu := _shown_menu()
	menu.get_node("%Chapters").clicked.emit()
	var kept := SaveManager.save
	menu.chapter_select.get_node("%Chapters/Chapter4").clicked.emit()
	assert_bool(menu.chapter_select.get_node("%ChapterConfirm").visible).is_true()
	_press_escape()
	assert_bool(menu.chapter_select.get_node("%ChapterConfirm").visible).is_false()
	assert_bool(menu.chapter_select.visible).is_true()
	assert_object(SaveManager.save).is_same(kept)


func test_the_settings_hold_no_chapter_select() -> void:
	var settings: Control = auto_free(SETTINGS.instantiate())
	assert_object(settings.find_child("Chapter*", true, false)).is_null()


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
	var page := _shown_page()
	var kept := SaveManager.save
	page.get_node("%Chapters/Chapter3").clicked.emit()
	assert_bool(page.get_node("%ChapterConfirm").visible).is_true()
	assert_int(page.chapter).is_equal(2)
	page.get_node("%ChapterConfirm/Panel").cancelled.emit()
	assert_bool(page.get_node("%ChapterConfirm").visible).is_false()
	assert_object(SaveManager.save).is_same(kept)


func test_there_is_one_start_per_chapter_map_and_survey_tier_and_chapter_one_is_a_new_game() -> void:
	assert_int(ChapterSelect.STARTS.size()).is_equal(9)
	assert_str(ChapterSelect.STARTS[8]).ends_with("5_the_office.tres")  # Chapter 5 comes last, after 4D.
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


func test_the_map_chapter_starts_with_the_map_card_in_the_tray_and_the_findings_to_stamp_it() -> void:
	var save := DebugStarts.loaded(ChapterSelect.STARTS[2])
	var card := UpgradeDesk.card_data("market_intelligence")
	assert_array(Array(save.offered)).is_equal(["market_intelligence"])
	assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)).contains(["market_intelligence"])
	assert_bool(UpgradeDesk.affords(save, UpgradeDesk.costs(card))).is_true()
	assert_int(save.findings).is_less(card.price * 2)  # Clearly affordable, not a windfall.
	assert_int(save.migration).is_equal(SaveGame.MIGRATION)
	# Nothing of chapter 3 is open yet: no map table line, no farm, no sheet.
	assert_bool(save.stamped.has("market_intelligence")).is_false()
	assert_int(save.farms_owned.size()).is_equal(0)
	assert_str(save.map_sheet).is_empty()


func test_the_office_chapter_starts_with_the_universe_converted_and_the_gun_card_dealt() -> void:
	var save := DebugStarts.loaded(ChapterSelect.STARTS[8])
	assert_bool(save.survey_done).is_true()
	assert_bool(save.finale_done).is_true()  # FINAL DIRECTIVE has played: the street is cabbage.
	assert_bool(save.stamped.has(FinalDirective.CARD)).is_true()
	assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)).is_equal([UpgradeDesk.Events.GUN_CARD])
	assert_bool(UpgradeDesk.affords(save, UpgradeDesk.costs(UpgradeDesk.card_data(UpgradeDesk.Events.GUN_CARD)))).is_true()
	assert_bool(UpgradeDesk.Events.chapter_5(save)).is_false()  # Stamping the gun card opens the chapter.
	assert_array(BossReport.due(save)).is_empty()  # No chapter 4 paper left over to block the desk.
	assert_int(save.migration).is_equal(SaveGame.MIGRATION)


func test_chapter_three_b_starts_with_the_world_map_just_stamped_and_its_sheets_open() -> void:
	var save := DebugStarts.loaded(ChapterSelect.STARTS[3])
	assert_bool(save.stamped.has(MapTable.WORLD_CARD)).is_true()
	assert_bool(MapTable.sheet_unlocked(MapTable.WORLD, save)).is_true()
	assert_bool(save.stamped.has("no_taxes")).is_false()  # The cards that follow the world map are still to come.
	assert_bool(save.stamped.has("stars")).is_false()
	assert_int(save.farms_owned.size()).is_greater_equal(5)


func test_the_3b_start_matches_an_average_player_at_the_world_map_card() -> void:
	# tools/pace.py ch3: a $4M purse about half full, the field associate research bought, the
	# depot's GENERAL programme still to buy (not a maxed save that buys it all on the first frame).
	var save := DebugStarts.loaded(ChapterSelect.STARTS[3])
	assert_int(save.coin_limit).is_equal(4000000)
	assert_int(save.coins).is_between(1000000, 2500000)
	assert_int(save.findings).is_between(100000, 300000)
	for node: Dictionary in WarRules.RESEARCH:
		assert_bool(save.unit_research.has(node.id)).override_failure_message(node.id).is_equal(node.unit == "field_associate" and not node.has("card"))
	for node: Dictionary in Projector.NODES:  # Nothing bought that is still padlocked (TREASURY's top two).
		if save.tree_bought.has(node.id) and node.has("lock"):
			assert_bool(save.stamped.has(node.lock)).override_failure_message(node.id).is_true()
	for node: Dictionary in DepotResearch.GENERAL:
		assert_bool(save.tree_bought.has(node.id)).override_failure_message(node.id).is_false()


func test_chapter_four_starts_with_the_stars_card_ready_to_stamp() -> void:
	var save := _start(4)
	assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)).is_equal(["stars"])
	assert_bool(UpgradeDesk.affords(save, UpgradeDesk.costs(UpgradeDesk.card_data("stars")))).is_true()
	assert_bool(UpgradeDesk.Events.chapter_3_done(save)).is_false()


func test_every_start_has_its_button_in_the_chapter_list() -> void:
	assert_int(_shown_page().get_node("%Chapters").get_child_count()).is_equal(ChapterSelect.STARTS.size())


func test_every_survey_tier_start_opens_on_its_tier() -> void:
	# 4B: SYSTEM just after the launch, LAUNCH PAYLOAD in the tray. 4C: GALAXY just after SYSTEM files
	# itself, its paper due and DRONE SPECIFICATION open.
	# 4D: UNIVERSE just after GALAXY files itself, its two papers due and THE HEAD OFFICE dealt.
	for at: Array in [[5, 0, "replication_clause"], [6, 1, "drone_spec"], [7, 2, ""]]:
		var save := _start(at[0])
		var path: String = ChapterSelect.STARTS[at[0]]
		assert_bool(save.rocket_launched).override_failure_message(path).is_true()
		assert_array(Array(save.rocket_assembled)).override_failure_message(path).is_equal(UpgradeDesk.ROCKET_PARTS)
		assert_int(save.survey_tier).override_failure_message(path).is_equal(at[1])
		if at[2] != "":
			assert_array(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)).override_failure_message(path).contains([at[2]])
	assert_bool(_start(5).survey_owner.is_empty()).is_true()  # SYSTEM opens fresh at the first step.
	assert_array(BossReport.due(_start(5))).is_empty()
	assert_array(BossReport.due(_start(6))).is_empty()  # The galaxy opens without a paper of its own.
	assert_bool(_start(6).stamped.has("rezone_sun")).is_true()
	var universe := _start(7)
	assert_array(BossReport.due(universe)).is_equal(["universe_open"])  # No station before THE HEAD OFFICE is stamped.
	universe.station_commissioned = true
	assert_array(BossReport.due(universe)).is_equal(["universe_open", "head_office_operational"])
	universe.station_commissioned = false
	assert_bool(universe.stamped.has("station_stalk")).is_false()  # THE HEAD OFFICE is dealt at the turn.
	assert_array(UpgradeDesk.next_cards(universe.stamped, UpgradeDesk.OFFERED, universe)).contains(["station_stalk"])
	assert_int(universe.bodies_converted).is_equal(59)  # SYSTEM and GALAXY: ORBITAL ALLOTMENTS pays for them.
	assert_bool(universe.stamped.has("standing_directive")).is_false()
	assert_bool(UpgradeDesk.survey_waiting(universe)).is_false()  # Nothing waits on the tape: the station is dealt at once.


func test_the_universe_start_opens_with_the_galaxys_fleet_as_home_garrison() -> void:
	const GalaxyBoard := preload("res://tests/entities/telescope/galaxy_board.gd")
	var save := _start(7)
	assert_bool(save.survey_owner.is_empty()).is_true()  # The UNIVERSE board opens fresh at the first step.
	var survey := GalaxyBoard.on(Survey.new())  # Any lane board: the fleet lands at home whatever the board.
	survey.load_from(save)
	survey.step(0.001)
	assert_float(survey.drones[0]).is_greater(1e20)  # tools/survey_sim.py: 2.08e20 at the UNIVERSE turn.
	assert_float(save.survey_away).is_equal(0.0)


func test_the_universe_start_holds_the_sims_share_and_battles_at_the_turn() -> void:
	var save := _start(7)
	assert_float(save.universe_owned).is_equal(5e-11)  # GALAXY filed whole: 5e17 Earths.
	assert_int(SurveyTree.level(save, "fleet")).is_equal(4)
	assert_int(save.autonomy_bought).is_equal(2)
	assert_int(Survey.spec_points(save, "replication")).is_equal(1)  # The sim's split: REPLICATION, then CONVERSION.
	assert_int(Survey.spec_points(save, "conversion")).is_equal(1)
	assert_int(save.battles_lost).is_greater(0)


func test_the_galaxy_start_opens_with_systems_fleet_carried_to_the_branch_office() -> void:
	const GalaxyBoard := preload("res://tests/entities/telescope/galaxy_board.gd")
	var save := _start(6)
	assert_bool(save.survey_owner.is_empty()).is_true()  # The GALAXY board opens fresh at the first step, whatever its size.
	var survey := GalaxyBoard.on(Survey.new())
	survey.load_from(save)
	survey.step(0.001)
	assert_int(survey.owner.size()).is_equal(GalaxyBoard.TITLE.size())
	assert_int(survey.owner.count(Survey.OURS)).is_equal(1)
	assert_int(survey.owner[0]).is_equal(Survey.OURS)
	assert_float(survey.drones[0]).is_greater(10000.0)  # tools/survey_sim.py: ~35K at the GALAXY opening.
	for i in range(1, survey.size()):
		assert_float(survey.resist[i]).is_equal(GalaxyBoard.r0(i))
	assert_int(survey.standing.size()).is_equal(survey.size())


func test_the_galaxy_start_holds_the_sims_share_and_tree_at_the_galaxy_opening() -> void:
	var save := _start(6)
	assert_float(save.universe_owned).is_equal(3.3345e-23)  # SYSTEM filed whole: 333,450 Earths.
	assert_int(SurveyTree.level(save, "transit")).is_equal(1)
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


func test_the_chapters_entry_and_the_chapter_list_fit_a_1080p_screen_in_every_language() -> void:
	const GameLocales := preload("res://tests/game_locales.gd")
	const SCREEN := Vector2(1920, 1080)
	ChapterSelect.unlock()
	var locale := TranslationServer.get_locale()
	for code in GameLocales.all():
		TranslationServer.set_locale(code)
		var menu := _shown_menu()
		var card: Vector2 = menu.get_node("Page/Card").get_combined_minimum_size()
		assert_bool(card.x <= SCREEN.x and card.y <= SCREEN.y).override_failure_message("%s: menu %s" % [code, card]).is_true()
		# The page hugs its content, so its own minimum size is the whole list, nothing scrolls.
		var page: Vector2 = menu.chapter_select.get_node("Center/Page").get_combined_minimum_size()
		var room := SCREEN - Vector2(480, 180)  # The margins the settings page keeps.
		assert_bool(page.x <= room.x and page.y <= room.y).override_failure_message("%s: page %s over %s" % [code, page, room]).is_true()
		remove_child(menu)  # Done with it: the next languages' changes don't relayout it.
	TranslationServer.set_locale(locale)


func test_the_chapter_page_is_only_as_wide_as_its_content_and_centred_in_every_language() -> void:
	const GameLocales := preload("res://tests/game_locales.gd")
	const SETTINGS_WIDTH := 1920.0 - 480.0  # The settings page at 1080p: full width minus its margins.
	var locale := TranslationServer.get_locale()
	var screen := _shown_page()
	for code in GameLocales.all():
		TranslationServer.set_locale(code)
		await get_tree().process_frame
		var page: Control = screen.get_node("Center/Page")
		var content: float = page.get_node("Layout").get_combined_minimum_size().x + page.get_theme_stylebox("panel").get_minimum_size().x
		assert_float(page.size.x).override_failure_message("%s: page %s for content %s" % [code, page.size.x, content]).is_equal_approx(content, 1.0)
		assert_float(page.size.x).override_failure_message("%s: page %s" % [code, page.size.x]).is_less(SETTINGS_WIDTH * 0.75)
		var centre := page.get_global_rect().get_center()
		assert_vector(centre).override_failure_message("%s: centre %s" % [code, centre]).is_equal_approx(screen.get_global_rect().get_center(), Vector2.ONE)
	TranslationServer.set_locale(locale)
