extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")

const SCENE := preload("res://entities/telescope/telescope_view.tscn")

var _real_save: SaveGame
var _locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	Mix.reset()


func after_test() -> void:
	Mix.reset()
	BossReport.hold = 0.0  # Static: a launch here must not hold the next suite's papers.
	SaveManager.save = _real_save
	TranslationServer.set_locale(_locale)


## The view on a fresh save, launched or not; past the first open's lesson unless `taught` is false.
func _view(launched := false, taught := true) -> TelescopeView:
	var save := SaveGame.new()
	save.rocket_launched = launched
	save.survey_taught = taught
	SaveManager.save = save
	var layer: CanvasLayer = auto_free(SCENE.instantiate())
	add_child(layer)
	return layer.get_node("View") as TelescopeView


func _esc() -> InputEventAction:
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	return esc


func _universe(view: TelescopeView) -> Universe:
	return view.get_node("%World/Universe") as Universe


func test_a_shortcut_from_another_table_hands_the_quiet_desk_straight_to_the_telescope() -> void:
	var view := _view()
	Mix.set_focus(Mix.Table.FARM, 1.0)  # At the farm TV.
	Mix.set_focus(Mix.Table.FARM, 0.0)  # TO SPACE: the set leaves in the dip ...
	view.open(true)  # ... and the view opens in the same call.
	assert_vector(Mix.depth(&"SfxDesk")).is_equal(Mix.AWAY)
	assert_vector(Mix.depth(&"SfxSpace")).is_equal(Vector2.ZERO)
	await await_idle_frame()
	assert_vector(Mix.depth(&"SfxDesk")).is_equal(Mix.AWAY)  # No frame lets the desk come forward.


func test_a_click_on_the_telescope_eases_the_desk_away_with_the_view() -> void:
	var view := _view()
	view.open()
	assert_vector(Mix.depth(&"SfxDesk")).is_equal(Vector2.ZERO)


func test_the_telescope_view_starts_closed() -> void:
	assert_bool(_view().visible).is_false()


func test_before_the_launch_the_telescope_looks_at_the_launch_site() -> void:
	var view := _view()
	view.open()
	assert_bool(view.showing_universe()).is_false()
	assert_bool((view.get_node("%World/LaunchSite") as Node3D).visible).is_true()
	assert_bool((view.get_node("%Owned") as Control).visible).is_false()


func test_after_the_launch_the_telescope_opens_on_the_universe() -> void:
	var view := _view(true)
	view.open()
	assert_bool(view.showing_universe()).is_true()
	assert_bool((view.get_node("%World/LaunchSite") as Node3D).visible).is_false()
	assert_bool((view.get_node("%Owned") as Control).visible).is_true()


func test_the_rocket_flying_off_books_the_launch_and_refocuses_the_telescope_on_the_universe() -> void:
	var view := _view()
	view.open()
	(view.get_node("%World/LaunchSite") as LaunchSite).launched.emit()
	assert_bool(SaveManager.save.rocket_launched).is_true()
	assert_bool(view.showing_universe()).is_false()  # Not yet: behind the shut iris.
	_step(TelescopeView.CLOSE_TIME + 0.01)
	assert_bool(view.showing_universe()).is_true()


func test_the_operating_instructions_wait_for_the_launch_refocus_to_finish() -> void:
	var view := _view()
	view.open()
	BossReport.hold = 0.0
	(view.get_node("%World/LaunchSite") as LaunchSite).launched.emit()
	assert_float(BossReport.hold).is_equal_approx(TelescopeView.CLOSE_TIME + TelescopeView.HOLD_TIME + TelescopeView.OPEN_TIME, 0.001)


func test_the_slider_sets_the_share_every_drag_sends_in_five_percent_steps() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	var slider := view.get_node("%SendShare") as HSlider
	assert_bool(slider.is_visible_in_tree()).is_true()
	assert_float(slider.min_value).is_equal(5.0)
	assert_float(slider.step).is_equal(5.0)
	slider.value = 35.0
	assert_float(SaveManager.save.survey_send_share).is_equal_approx(0.35, 1e-9)
	view._process(0.0)
	assert_str((view.get_node("%SendLabel") as Label).text).is_equal("SEND 35 %")
	var bar := (view.get_node("%SendBar") as Control).get_global_rect()  # Bottom centre (user 2026-12-20).
	assert_float(bar.get_center().x).is_equal_approx(view.size.x / 2.0, 2.0)
	assert_bool(bar.intersects((view.get_node("%SurveyTab") as Control).get_global_rect())).is_false()
	assert_bool(bar.intersects((view.get_node("%Back") as Control).get_global_rect())).is_false()


func test_the_slider_sits_next_to_its_label_and_a_divider_separates_the_overflow_toggle() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var label := (view.get_node("%SendLabel") as Label).get_global_rect()
	var slider := (view.get_node("%SendShare") as Control).get_global_rect()
	assert_float(slider.position.x - label.end.x).is_between(0.0, 24.0)  # One group, no empty gap.
	var toggle := view.get_node("%OverflowMode") as Button
	if not toggle.visible:
		return
	var divider := view.get_node("%SendDivider") as Control
	assert_bool(divider.visible).is_true()
	var d := divider.get_global_rect()
	assert_bool(d.position.x >= slider.end.x and d.end.x <= toggle.get_global_rect().position.x).is_true()


func test_the_slider_share_survives_a_save_and_reload() -> void:
	var save := SaveGame.new()
	save.survey_send_share = 0.4
	var path := "user://slider_share_test.tres"
	ResourceSaver.save(save, path)
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	DirAccess.remove_absolute(path)
	assert_float(loaded.survey_send_share).is_equal_approx(0.4, 1e-9)
	SaveManager.save = loaded
	var layer: CanvasLayer = auto_free(SCENE.instantiate())
	add_child(layer)
	assert_float((layer.get_node("View/SendBar/Row/SendShare") as HSlider).value).is_equal(40.0)


func test_the_overflow_toggle_shows_on_the_galaxy_once_overflow_is_stamped_and_reads_pressed() -> void:
	var system := _view(true)
	system.open()
	system._process(0.0)
	assert_bool((system.get_node("%OverflowMode") as Button).visible).is_false()  # SYSTEM: no routes.
	var view := _galaxy_view()
	var toggle := view.get_node("%OverflowMode") as Button
	assert_bool(toggle.visible).is_false()  # Not before the card.
	SaveManager.save.stamped.append(Survey.CARD_ORDERS)
	view._process(0.0)
	assert_bool(toggle.visible).is_true()
	assert_str(toggle.text).is_equal(tr("OVERFLOW (FREE)"))  # Routes cost nothing: the button says so.
	assert_bool(toggle.toggle_mode).is_true()
	toggle.button_pressed = true
	var mouse := _universe(view).get_node("SurveyInput") as SurveyInput
	assert_bool(mouse.overflow_on).is_true()
	assert_object(toggle.get_theme_stylebox("pressed")).is_not_equal(toggle.get_theme_stylebox("normal"))


func test_the_survey_header_shows_coins_findings_and_cabbages() -> void:
	var view := _view(true)
	SaveManager.save.coins = 12_345_678
	SaveManager.save.findings = 4_500
	SaveManager.save.stock = 880
	view.open()
	view._process(0.0)
	assert_str((view.get_node("%PurseCoins") as Label).text).is_equal("12.3M")
	assert_str((view.get_node("%PurseFindings") as Label).text).is_equal("4.5K")
	assert_str((view.get_node("%PurseCabbages") as Label).text).is_equal("880")
	SaveManager.save.coins = 99
	view._process(0.0)
	assert_str((view.get_node("%PurseCoins") as Label).text).is_equal("99")  # Live.
	var grid := view.get_node("%PurseCoins").get_parent()  # Each figure beside its sign: $, ¶, the cabbage.
	assert_str((grid.get_node("CoinSign") as Label).text).is_equal("$")
	assert_str((grid.get_node("FindingsSign") as Label).text).is_equal("¶")
	assert_object((grid.get_node("CabbageIcon") as TextureRect).texture).is_not_null()
	var purse := grid.get_parent() as Control
	assert_float(purse.get_combined_minimum_size().x).is_less((view.get_node("%Owned") as Control).size.x)


func test_the_slip_at_the_top_shows_the_universe_owned_to_thirty_decimals() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)  # The board opens: Earth alone, the last digit of the tape.
	assert_str((view.get_node("%OwnedCaption") as Label).text).is_equal("UNIVERSE OWNED")
	assert_str((view.get_node("%OwnedLabel") as Label).text).is_equal("0." + "0".repeat(27) + "1%")
	assert_str((view.get_node("%OwnedOdds") as Label).text).is_equal("= 1 IN 1 NONILLION")
	assert_str(TelescopeView.owned_figure(12.5)).is_equal("12.5%")
	assert_str(TelescopeView.owned_odds(12.5)).is_empty()  # Over 1 %: the figure says enough.
	assert_str(TelescopeView.owned_odds(1e-28)).is_equal("= 1 IN 1 NONILLION")
	# The bar counts the board's bodies we own: Earth, 1 of 13.
	assert_float((view.get_node("%OwnedBar") as ProgressBar).value).is_equal_approx(100.0 / 13.0, 0.0001)


func test_esc_leaves_the_telescope_view_before_the_pause_menu_can_take_it() -> void:
	var view := _view()
	view.open()
	view._input(_esc())
	_step(TelescopeView.FADE_TIME + 0.01)
	assert_bool(view.visible).is_false()


func test_esc_never_interrupts_the_final_directive() -> void:
	var view := _view(true)
	view.open()
	view.finale = true
	view._input(_esc())
	assert_bool(get_viewport().is_input_handled()).is_true()
	await await_millis(int(TelescopeView.FADE_TIME * 1000) + 100)
	assert_bool(view.visible).is_true()


func test_the_final_directive_never_fires_before_the_head_office_is_aimed() -> void:
	# The worst turn: half a circle, then the barrel tipped straight up, at the finale's slow rate.
	var worst := (PI + PI / 2.0) / Universe.FINALE_TURN + TelescopeView.FINALE_CHARGE
	assert_float(TelescopeView.FINALE_LONGEST).is_greater(worst)


func test_esc_first_backs_out_of_a_focused_body_then_leaves() -> void:
	var view := _view(true)
	view.open()
	var universe := _universe(view)
	universe.select(universe.get_node("Tiers/System/Mars") as Planet)
	view._input(_esc())
	assert_object(universe.focus).is_null()
	assert_bool(view.visible).is_true()
	view._input(_esc())
	_step(TelescopeView.FADE_TIME + 0.01)
	assert_bool(view.visible).is_false()


func test_the_to_desk_button_leaves_the_telescope_view() -> void:
	var view := _view()
	view.open()
	(view.get_node("%Back") as Button).pressed.emit()
	_step(TelescopeView.FADE_TIME + 0.01)
	assert_bool(view.visible).is_false()


func test_leaving_the_telescope_puts_the_survey_sheet_away_so_the_next_look_opens_on_the_board() -> void:
	var view := _view(true)
	view.open()
	view.open_sheet(true)
	(view.get_node("%Back") as Button).pressed.emit()
	assert_bool(view.sheet_open()).is_false()
	_step(TelescopeView.FADE_TIME + 0.01)
	view.open()
	assert_bool(view.sheet_open()).is_false()


func test_the_view_hides_the_desk_hand_while_open() -> void:
	assert_bool(_view().is_in_group(&"blocks_hand")).is_true()


func test_the_mouse_on_the_screen_reaches_the_bodies_in_the_telescopes_own_world() -> void:
	var view := _view(true)
	view.open()
	var world := view.get_node("%World") as SubViewport
	assert_bool(world.physics_object_picking).is_true()
	assert_bool(world.own_world_3d).is_true()
	await await_idle_frame()
	await await_idle_frame()
	var universe := _universe(view)
	var jupiter := universe.get_node("Tiers/System/Jupiter") as Planet
	var move := InputEventMouseMotion.new()
	move.position = universe.camera.unproject_position(jupiter.centre())
	move.global_position = move.position
	get_tree().root.push_input(move, true)
	assert_object(universe.hovered).is_same(jupiter)


func test_the_survey_keeps_running_with_the_telescope_closed() -> void:
	var view := _view(true)
	assert_bool(view.visible).is_false()
	view._process(1.0)
	view._process(1.5)
	assert_float(view.survey.time).is_equal_approx(2.5, 1e-9)
	assert_float(SaveManager.save.survey_time).is_equal_approx(2.5, 1e-9)


func test_escape_cancels_the_drag_before_it_leaves() -> void:
	var view := _view(true)
	view.open()
	var drag := _universe(view).get_node("SurveyInput") as SurveyInput
	drag.dragging = _universe(view).get_node("Tiers/System/Earth") as Planet
	view._input(_esc())
	assert_object(drag.dragging).is_null()
	assert_bool(view.visible).is_true()


func test_with_the_sheet_out_the_survey_tab_reads_universe_and_takes_you_back() -> void:
	var view := _view(true)
	view.open()
	var tab := view.get_node("%SurveyTab") as Button
	view.open_sheet(true)
	assert_str(tab.text).is_equal("UNIVERSE")
	assert_object(tab.icon).is_same(view.universe_icon)
	tab.pressed.emit()
	assert_bool(view.sheet_open()).is_false()
	assert_str(tab.text).is_equal("SURVEY")
	assert_object(tab.icon).is_same(view.survey_icon)


func test_escape_closes_the_survey_sheet_before_it_leaves() -> void:
	var view := _view(true)
	view.open()
	view.open_sheet(true)
	view._input(_esc())
	assert_bool(view.sheet_open()).is_false()
	assert_bool(view.visible).is_true()


func test_survey_and_to_desk_are_small_upright_tabs_in_a_row_on_the_bottom_edge() -> void:
	var view := _view(true)
	assert_object(view.get_node_or_null("%Help")).is_null()  # No HELP tab (user 2026-12-20): the memos teach.
	var tabs: Array[Button] = [view.get_node("%SurveyTab"), view.get_node("%Back")]
	for tab in tabs:
		assert_float(tab.rotation).is_equal(0.0)
		assert_float(tab.anchor_top).is_equal(1.0)
		assert_float(tab.anchor_bottom).is_equal(1.0)
		assert_float(tab.offset_bottom).is_equal(-12.0)  # Floating just above the bottom edge, with the send bar.
		# Small (about half the old 220 x 48 footprint) but still readable, the icon shrunk to match.
		assert_float(tab.offset_bottom - tab.offset_top).is_equal(44.0)  # The send bar's height: one bottom strip.
		assert_float(tab.offset_right - tab.offset_left).is_equal(150.0)
		assert_int(tab.get_theme_font_size("font_size")).is_between(16, 20)
		assert_int(tab.get_theme_constant("icon_max_width")).is_less_equal(20)
		assert_object(tab.get_theme_stylebox("normal")).is_same(tabs[0].get_theme_stylebox("normal"))
		assert_object(tab.get_theme_stylebox("hover")).is_same(tabs[0].get_theme_stylebox("hover"))
		assert_int(tab.get_theme_font_size("font_size")).is_equal(tabs[0].get_theme_font_size("font_size"))
		assert_object(tab.icon).is_not_null()
	# SURVEY, TO DESK from left to right, one gap apart, the row ending clear of the right edge.
	assert_float(tabs[1].offset_left - tabs[0].offset_right).is_equal(10.0)
	assert_float(tabs[1].offset_right).is_equal(-24.0)
	assert_float(tabs[0].offset_left).is_greater_equal(-1920.0 / 2.0)  # The right half: clear of the HEAD OFFICE lower left.


func test_the_survey_tab_shows_once_the_self_replication_clause_is_stamped() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	var tab := view.get_node("%SurveyTab") as Button
	assert_bool(tab.visible).is_false()
	SaveManager.save.stamped.append("replication_clause")
	view._process(0.0)
	assert_bool(tab.visible).is_true()
	tab.pressed.emit()
	assert_bool(view.sheet_open()).is_true()


func test_a_body_shows_its_hover_info_and_a_drag_hides_it() -> void:
	var view := _view(true)
	view._process(0.0)
	var universe := _universe(view)
	var input := universe.get_node("SurveyInput") as SurveyInput
	var earth := universe.get_node("Tiers/System/Earth") as Planet
	var mars := universe.get_node("Tiers/System/Mars") as Planet
	assert_str(view.hover_tip(earth)).contains("COMPANY PROPERTY")
	input.dragging = earth
	assert_str(view.hover_tip(mars)).is_empty()
	input.dragging = null


func test_no_hover_info_shows_while_a_drag_is_under_way() -> void:
	var view := _view(true)
	view._process(0.0)
	var universe := _universe(view)
	var input := universe.get_node("SurveyInput") as SurveyInput
	var mars := universe.get_node("Tiers/System/Mars") as Planet
	input.dragging = universe.get_node("Tiers/System/Earth") as Planet
	assert_str(view.hover_tip(mars)).is_empty()
	input.dragging = null
	assert_str(view.hover_tip(mars)).contains("MARS")


func test_the_hover_slip_names_a_body_and_says_whose_it_is() -> void:
	var view := _view(true)
	view._process(0.0)
	var universe := _universe(view)
	var tip := view.survey_tip(universe.get_node("Tiers/System/Mars") as Planet)
	assert_str(tip).contains("MARS").contains("NOT YET CABBAGE").contains("ACQUISITION EFFORT 2")  # Mars: r0 15, so 15 / 8 = 2 interns still to spend.
	tip = view.survey_tip(universe.get_node("Tiers/System/Pluto") as Planet)
	assert_str(tip).contains("OUT OF SCOPE")
	tip = view.survey_tip(universe.get_node("Tiers/System/Earth") as Planet)
	assert_str(tip).contains("COMPANY PROPERTY").contains("INTERNS ON SITE 0")


## A survey on board `tier` for `view`, with drones at home and replication stamped.
func _tier_survey(view: TelescopeView, tier: int) -> Survey:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_taught = true
	save.survey_tier = tier
	save.stamped.append(Survey.CARD_REPLICATION)
	var survey := Survey.new()
	survey.load_from(save)
	survey.load_board(_universe(view).board(tier))
	survey.step(0.0)
	survey.drones[0] = 50.0
	view.survey = survey
	return survey


## User 2026-12-20: "just text nobody will read": hiring is an icon and a figure, full is the stopped icon
## and FULL, on the card as on the map (Survey.hiring_state).
func test_a_hiring_body_says_so_with_an_icon_and_a_figure_never_a_sentence() -> void:
	var view := _view(true)
	var survey := _tier_survey(view, 1)
	var home := _universe(view).board(1)[0]
	var hiring := view.survey_rows(home).filter(func(r: Array) -> bool: return r[4] == &"hiring")
	assert_int(hiring.size()).is_equal(1)
	assert_str(hiring[0][1]).starts_with("+").ends_with("/S")
	assert_int(survey.hiring_state(0)).is_equal(Planet.HIRE_ON)
	survey.drones[0] = survey.hire_cap(0)
	var full := view.survey_rows(home).filter(func(r: Array) -> bool: return r[4] == &"not_hiring")
	assert_int(full.size()).is_equal(1)
	assert_str(full[0][1]).is_equal(tr("FULL"))
	assert_int(survey.hiring_state(0)).is_equal(Planet.HIRE_FULL)
	for row: Array in view.survey_rows(home):
		assert_str(row[1]).not_contains("HIRE")
		assert_str(str(row[0])).is_not_equal("hint")


func test_the_first_open_names_the_first_move_until_drones_go_to_the_moon() -> void:
	var view := _view(true, false)
	view.open()
	view._process(0.0)
	var lesson := view.get_node("%Lesson") as Label
	assert_bool(lesson.visible).is_true()
	assert_str(lesson.text).is_equal(TelescopeView.HINT_PAYLOAD)  # No intern at Earth yet.
	view.survey.drones[0] = 1.0
	view._process(0.0)
	assert_str(lesson.text).is_equal(TelescopeView.HINT_DRAG)
	assert_bool(view.survey.send(0, Survey.MOON)).is_true()
	view._process(0.0)
	assert_bool(lesson.visible).is_false()  # On their way: the hint rests.
	assert_bool(view.survey.redirect(view.survey.fleets[0], 0)).is_true()
	view._process(0.0)
	assert_bool(lesson.visible).is_true()  # Turned back before the Moon was taken: the hint is back.


func test_the_survey_sheet_stays_shut_until_the_moon_is_ours_but_leaving_stays_possible() -> void:
	var view := _view(true, false)
	SaveManager.save.stamped.append(Survey.CARD_REPLICATION)
	view.open()
	view._process(0.0)
	assert_bool(view.survey.teaching()).is_true()
	assert_bool((view.get_node("%SurveyTab") as Button).visible).is_false()
	assert_bool((view.get_node("%Back") as Button).visible).is_true()  # TO DESK.
	assert_str(view.survey_tip(_universe(view).board(0)[7])).contains(Survey.MOON_FIRST)
	view._input(_esc())  # Esc still leaves; the lesson waits for the next look.
	assert_bool(view.visible).is_false()
	view.open()
	view.survey.drones[0] = 1.0
	view.survey.send(0, Survey.MOON)
	var t := 0.0
	while view.survey.owner[Survey.MOON] != Survey.OURS and t < 600.0:
		view.survey.step(0.05)
		t += 0.05
	view._process(0.0)
	assert_bool((view.get_node("%SurveyTab") as Button).visible).is_true()

func test_boss_papers_wait_for_the_zoom_out_when_the_moon_is_ours_not_on_the_send() -> void:
	var view := _view(true, false)
	view.open()
	view._process(0.0)
	view.survey.drones[0] = 1.0
	BossReport.hold = 0.0
	assert_bool(view.survey.send(0, Survey.MOON)).is_true()
	assert_float(BossReport.hold).is_equal(0.0)
	var t := 0.0
	while view.survey.owner[Survey.MOON] != Survey.OURS and t < 600.0:
		view.survey.step(0.05)
		t += 0.05
	assert_int(view.survey.owner[Survey.MOON]).is_equal(Survey.OURS)
	assert_float(BossReport.hold).is_equal_approx(TelescopeView.LESSON_OUT, 0.001)
	assert_bool(view.survey.teaching()).is_false()
	BossReport.hold = 0.0


## User 2026-12-20: the view shows state, not news or memos: no tape, no memo toast, no new-control notes.
func test_the_view_has_no_tape_memo_or_toast() -> void:
	var view := _view(true)
	for path: String in ["%TapeLine", "%Note", "Toasts"]:
		assert_object(view.get_node_or_null(path)).override_failure_message(path).is_null()


func test_no_player_text_points_at_the_bottom_of_the_lens_the_right_edge_or_a_right_drag() -> void:
	var table := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	table.get_csv_line()
	var hits: Array[String] = []  # One assert at the end: one per cell and phrase costs seconds.
	while not table.eof_reached():
		var row := table.get_csv_line()
		for column in range(1, row.size()):
			var text := row[column].to_lower()
			for stale: String in ["bottom of the lens", "right edge of the telescope", "right-drag", "hold shift to send",
					"unten im okular", "rechten rand des teleskops", "rechts von einem unserer"]:
				if text.contains(stale):
					hits.append("%s: %s" % [stale, row[0]])
	assert_array(hits).override_failure_message("\n".join(hits)).is_empty()


func test_the_hiring_rate_has_its_own_line_on_the_slip() -> void:
	var view := _view(true)
	_tier_survey(view, 1)
	var lines := view.survey_tip(_universe(view).board(1)[0]).split("\n")
	assert_bool(Array(lines).any(func(l: String) -> bool: return l.begins_with("+") and l.ends_with("/S"))).is_true()
	assert_bool(Array(lines).any(func(l: String) -> bool: return l.begins_with("BUILDING "))).is_false()


func test_a_picketed_body_says_it_is_hostile_not_its_resistance() -> void:
	var view := _view(true)
	view._process(0.0)
	var mars := _universe(view).get_node("Tiers/System/Mars") as Planet
	view.survey.owner[mars.index] = Survey.UNAFFILIATED
	view.survey.drones[mars.index] = 12.0
	var tip := view.survey_tip(mars)
	assert_str(tip).contains("HOSTILE").contains("PICKETS ON SITE 12")  # Stage 3 (a strike left too long).
	assert_str(tip).not_contains("UNAFFILIATED")  # The rust chip says what it is: hostile, never neutral (user 2026-12-20).
	assert_str(tip).not_contains("ACQUISITION EFFORT")


func test_an_unreachable_target_shows_no_eta() -> void:
	var view := _view(true)
	view._process(0.0)
	var universe := _universe(view)
	(universe.get_node("SurveyInput") as SurveyInput).dragging = universe.get_node("Tiers/System/Earth") as Planet
	assert_str(view.survey_tip(universe.get_node("Tiers/System/Pluto") as Planet)).not_contains("ETA")
	assert_str(view.survey_tip(universe.get_node("Tiers/System/Mars") as Planet)).contains("ETA")


## User 2026-12-20: no stage stamp ("GALAXIE") and no right-hand column: the slip holds the purse and the
## share owned, its bar and body count, and the few live items beside the bar as icons.
func test_the_slip_shows_its_bodies_and_no_stage_stamp() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	assert_str(view.stage_text()).is_equal("1/13 BODIES")  # No speck scale, no stage name.
	assert_object(view.get_node_or_null("%Tier")).is_null()
	assert_object(view.get_node_or_null("%Stage")).is_null()
	assert_str((view.get_node("%Bodies") as Label).text).is_equal("1/13 BODIES")
	assert_bool((view.get_node("Owned/Rows/Columns/Centre/BarRow/Term1") as Control).visible).is_false()  # Nothing else yet.
	assert_float((view.get_node("%Owned") as Control).custom_minimum_size.x).is_less_equal(800.0)  # Narrower than the old three columns.


func test_the_universe_slip_drops_the_speck_scale_and_stays_a_slip_clear_of_the_board() -> void:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 2
	save.station_commissioned = true
	SaveManager.save = save
	var layer: CanvasLayer = auto_free(SCENE.instantiate())
	add_child(layer)
	var view := layer.get_node("View") as TelescopeView
	view.open()
	view._process(0.0)
	view.survey.walk_from = 3
	view.survey.walk_at = view.survey.time + 6.5
	assert_str(view.stage_text()).not_contains("SPECK")
	var slip := view.get_node("%Owned") as Control
	for locale in GameLocales.all():  # The works council and the charge listed under the stamp, in every language.
		TranslationServer.set_locale(locale)
		view._process(0.0)
		await await_idle_frame()
		await await_idle_frame()
		var need := slip.get_combined_minimum_size()
		assert_float(need.y).override_failure_message("%s %s" % [locale, need]).is_equal(slip.custom_minimum_size.y)  # A fixed height.
		assert_float(need.x).override_failure_message("%s %s" % [locale, need]).is_less_equal(1100.0)
	TranslationServer.set_locale("en")


func test_a_large_build_rate_is_written_short() -> void:
	assert_str(TelescopeView.rate_text(0.4)).is_equal("0.4")
	assert_str(TelescopeView.rate_text(2500000.0)).is_equal("2.5M")
	assert_str(TelescopeView.rate_text(1.3e52)).is_equal("13AG")


func test_a_refused_drag_puts_its_reason_on_the_slip() -> void:
	var view := _view(true)
	view.open()
	var drag := _universe(view).get_node("SurveyInput") as SurveyInput
	drag.refusal = Survey.NO_STAFF
	drag.refusal_left = SurveyInput.REFUSAL_TIME
	view._process(0.0)
	assert_str(Hand._lent_tip).starts_with("NO STAFF ON SITE")


## User 2026-12-20: while a drag is under way no hover slip and no cursor pill show; the send's card at its
## target is the only word: a refusal is its note in the refused ink, its outline red.
func test_no_popup_shows_while_dragging_a_send() -> void:
	var view := _galaxy_view()
	var universe := _universe(view)
	var drag := universe.get_node("SurveyInput") as SurveyInput
	var far := universe.board(1)[27]
	drag.dragging = universe.board(1)[0]
	drag._cursor = universe.camera.unproject_position(far.centre())
	universe.hover(far)
	drag.refusal = Survey.NO_STANDING
	drag.refusal_left = SurveyInput.REFUSAL_TIME
	view._process(0.0)
	assert_str(Hand._lent_tip).is_empty()
	var pill := view.get_node("%CursorPill") as Control
	assert_bool(pill.visible).is_false()
	var card := view.get_node("%SendCard") as Control
	assert_bool(card.visible).is_true()
	assert_str(String(card.theme_type_variation)).is_equal("ScopeCardBad")
	assert_str(_card_note(view)).contains(tr(Survey.NO_STANDING))
	var stamp := view.get_node("%SendCard/Body/Lines/Missing") as Label
	assert_object(stamp.get_theme_color(&"font_color")).is_equal(TelescopeView.REFUSED_INK)
	assert_bool((view.get_node("%SendCard/Body/Lines/Interns") as Control).visible).is_false()
	drag.dragging = null  # Released: the slip may show the refusal again.
	view._process(0.0)
	assert_bool(card.visible).is_false()
	assert_str(Hand._lent_tip).contains(tr(Survey.NO_STANDING))


## User 2026-12-20: the hover card reads at a glance: the name on its head, whose it is as a chip, each
## figure by its icon with its value on the right, and what to send as its own line.
## User 2026-12-20: the map said "2 / 177.3K" on a grey body while its card read effort 177.3K, interns 37 and a
## mass: each card figure is now the map's own figure for that state.
func test_the_hover_card_repeats_the_maps_figure_for_each_body_and_drops_mass_once_owned() -> void:
	var view := _galaxy_view()
	var s := view.survey
	var bodies := _universe(view).board(1)
	s.drones[0] = 12.0
	var ours := view.survey_tip(bodies[0])
	assert_str(ours).contains(tr("DRONES ON SITE %s") % Planet.count_text(true, 12.0, s.hire_cap(0)))
	assert_str(ours).not_contains(tr("MASS %s EARTHS").split("%s")[0].strip_edges())
	var j: int = s.board_lanes[0][0]
	assert_str(TelescopeView.effort_text(s, j)).is_equal(Num.big(ceilf(s.needs(j))))  # Nothing spent: the whole.
	s.resist[j] = s.r0(j) * 0.5  # Half converted.
	var grey := TelescopeView.effort_text(s, j)
	assert_str(grey).is_equal("%s / %s" % [Num.big(floorf(s.spent(j))), Num.big(ceilf(s.needs(j)))])
	assert_str(view.survey_tip(bodies[j])).contains(tr("ACQUISITION EFFORT %s") % grey)


## User 2026-12-20: "RAID 353 · YOU HOLD 100%" in alarm red over 81B interns read as a false alarm.
func test_a_raid_a_body_surely_holds_is_a_plain_row_on_its_card_a_risky_one_a_warning() -> void:
	var view := _galaxy_view()
	var s := view.survey
	s.owner[1] = Survey.OURS
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 40.0
	s.raid_next = s.time + 1.0
	var raid_row := func() -> Array:
		for row: Array in view.survey_rows(_universe(view).board(1)[1]):
			if row[4] == &"fight" and String(row[1]).contains(tr("RAID %s").split("%s")[0].strip_edges()):
				return row
		return []
	s.drones[1] = 1.0e6
	assert_bool(s.raid_incoming(1) > 0.0 and Universe.raid_soon(s)).is_true()
	assert_str(String(raid_row.call()[0])).is_equal("row")
	s.drones[1] = 1.0
	assert_str(String(raid_row.call()[0])).is_equal("warn")


func test_a_holdings_sign_offs_are_one_row_its_words_the_key_its_count_the_value() -> void:
	var view := _view(true)
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 2
	var survey := Survey.new()
	survey.load_from(save)
	survey.load_board(_universe(view).board(2))
	survey.step(0.0)
	var row := TelescopeView.signoff_row(survey, 28)  # The largest holding: 3 shots.
	assert_str(row[3]).is_equal("0/3")
	assert_str(row[2]).is_equal("AWAITING SIGN-OFF")


func test_the_hover_card_over_a_hostile_body_has_a_rival_chip_icon_rows_and_the_send_to_win() -> void:
	var view := _galaxy_view()
	var j: int = view.survey.board_lanes[0][0]
	view.survey.owner[j] = Survey.UNAFFILIATED
	view.survey.drones[j] = 705.0
	var rows := view.survey_rows(_universe(view).board(1)[j])
	view._fill_card(rows)
	var card := view.get_node("%PlanetCard")
	var status := card.get_node("Lines/Body/Rows/Status") as Label
	assert_bool(status.visible).is_true()
	assert_str(status.text).is_equal("HOSTILE")
	assert_str(String(status.theme_type_variation)).is_equal("ScopeChipRival")
	var pickets := card.get_node("Lines/Body/Rows/List").get_children().filter(func(n: Node) -> bool:
			return (n as Control).visible and (n.get_node("Key") as Label).text == "PICKETS ON SITE")
	assert_array(pickets).has_size(1)
	assert_str((pickets[0].get_node("Value") as Label).text).is_equal("705")
	assert_object((pickets[0].get_node("Icon") as TextureRect).texture).is_same(TelescopeView.ICONS[&"picket"])
	var send := card.get_node("Lines/Body/Rows/List").get_children().filter(func(n: Node) -> bool:
			return (n as Control).visible and (n.get_node("Key") as Label).text == "FOR 90%: SEND")
	assert_array(send).has_size(1)  # A plain row like the others: nothing on the card looks clickable.
	assert_object((send[0].get_node("Icon") as TextureRect).texture).is_same(TelescopeView.ICONS[&"chance"])
	assert_object(card.get_node_or_null("Lines/Head")).is_null()  # No name on the card: the map names the body.


func test_a_card_line_splits_at_its_figure_whichever_side_the_words_stand() -> void:
	assert_array(TelescopeView.card_row(&"row", "ETA %s s", "4.2")).is_equal([&"row", "ETA 4.2 s", "ETA", "4.2 s", &""])
	TranslationServer.set_locale("de")
	var mass := TelescopeView.card_row(&"row", "MASS %s EARTHS", "7,3M", &"mass")
	TranslationServer.set_locale("en")
	assert_str(mass[2]).is_equal(mass[1].replace("7,3M", "").strip_edges())  # "%s ERDMASSEN": the words are the key.
	assert_str(mass[3]).is_equal("7,3M")


## A GALAXY drag from home onto its first lane neighbour, `coins` in the purse; the view stepped once.
func _short_drag(coins: int) -> TelescopeView:
	var view := _galaxy_view()
	var universe := _universe(view)
	var drag := universe.get_node("SurveyInput") as SurveyInput
	var to: int = view.survey.board_lanes[0][0]
	view.survey.owner[to] = Survey.GREY
	view.survey.drones[0] = maxf(view.survey.hire_cap(0), 1000.0)
	view.survey.save.coins = coins
	drag.dragging = universe.board(1)[0]
	drag._cursor = universe.camera.unproject_position(universe.board(1)[to].centre())
	view._process(0.0)
	return view


## The send card's stamp line (a refusal or what is missing) and its hint under it.
func _card_note(view: TelescopeView) -> String:
	var lines := view.get_node("%SendCard/Body/Lines")
	return "%s\n%s" % [(lines.get_node("Missing") as Label).text, (lines.get_node("Hint") as Label).text]


## User 2026-12-20: a send the company cannot pay reads like a refused desk stamp.
func test_an_unaffordable_send_blinks_red_and_names_what_is_missing() -> void:
	var view := _short_drag(0)
	var drag := view.get_node("%World/Universe/SurveyInput") as SurveyInput
	var short := drag.cursor_missing()
	assert_float(short.coins).is_greater(0.0)
	assert_bool((view.get_node("%SendCard") as Control).visible).is_true()
	assert_str(String((view.get_node("%SendCard") as Control).theme_type_variation)).is_equal("ScopeCardBad")
	var lit := TelescopeView.missing_text(short, 0.0, true)
	var dark := TelescopeView.missing_text(short, 0.0, false)
	assert_str(lit).contains(tr(TelescopeView.MISSING) % ("$" + Num.big(short.coins)))
	assert_str(lit).contains(UpgradeCard.DENIED_RED.to_html(false))
	assert_str(dark).not_contains(UpgradeCard.DENIED_RED.to_html(false))  # It blinks.
	assert_str(_card_note(view)).contains("$" + Num.big(short.coins))


func test_an_unaffordable_send_suggests_sending_fewer() -> void:
	var probe := _short_drag(0)
	var drag := probe.get_node("%World/Universe/SurveyInput") as SurveyInput
	var full: float = drag.cursor_bill().coins
	var view := _short_drag(ceili(full * 0.37))  # Between the 35 % and the 40 % send.
	drag = view.get_node("%World/Universe/SurveyInput") as SurveyInput
	assert_float(drag.cursor_affordable()).is_equal_approx(0.35, 0.001)  # Exact: the price is in step.
	assert_str(_card_note(view)).contains(tr(TelescopeView.SEND_FEWER))
	assert_str(_card_note(view)).contains(tr(TelescopeView.AFFORDABLE) % 35)


func test_no_refusal_shows_over_the_open_survey_sheet() -> void:
	var view := _view(true)
	view.open()
	var drag := _universe(view).get_node("SurveyInput") as SurveyInput
	drag.refusal = Survey.NO_STAFF
	drag.refusal_left = SurveyInput.REFUSAL_TIME
	view.open_sheet(true)
	assert_float(drag.refusal_left).is_equal(0.0)
	drag.refusal_left = SurveyInput.REFUSAL_TIME  # One refused while it is open still stays off it.
	view._process(0.0)
	assert_str(Hand._lent_tip).not_contains("NO STAFF ON SITE")


func test_the_board_is_drawn_only_while_the_view_is_open() -> void:
	var view := _view(true)
	var earth := _universe(view).get_node("Tiers/System/Earth") as Planet
	view._process(1.0)
	assert_bool(earth.driven).is_false()  # Closed: stepped, not drawn.
	view.open()
	assert_bool(earth.driven).is_true()  # Drawn once on opening.
	assert_float(wrapf(earth.rotation.y, -PI, PI)).is_equal_approx(wrapf(view.survey.angle(0), -PI, PI), 1e-4)


## A launched view whose survey can file SYSTEM, with every body ours (it seals at the next step).
func _sealing_view(acquired := true) -> TelescopeView:
	var view := _view(true)
	if acquired:  # ACQUISITION: THE MILKY WAY stamped: a sealed SYSTEM may turn.
		SaveManager.save.stamped.append(UpgradeDesk.GALAXY_CARD)
	view.survey.step(0.0)
	view.survey.owner.fill(Survey.OURS)
	return view


func test_a_sealed_system_waits_for_the_galaxy_card_before_it_turns() -> void:
	var view := _sealing_view(false)
	view._process(0.0)  # Seals.
	view._process(0.0)
	assert_bool(view.survey.sealed).is_true()
	assert_int(view.survey.tier).is_equal(0)  # The tray holds ACQUISITION: THE MILKY WAY meanwhile.
	SaveManager.save.stamped.append(UpgradeDesk.GALAXY_CARD)
	view._process(0.0)
	assert_int(view.survey.tier).is_equal(1)


func test_the_view_turns_to_the_galaxy_when_the_system_files_itself() -> void:
	var view := _sealing_view()
	view.open()
	view._process(0.0)  # Seals.
	view._process(0.0)  # Files itself: the turn starts.
	var universe := _universe(view)
	assert_int(view.survey.tier).is_equal(1)
	assert_int(view.survey.size()).is_equal(38)
	assert_bool(universe.view_of(null).is_equal_approx(Universe.dollied(universe.home_for(0, false)))).is_true()
	assert_bool((universe.get_node("Tiers/System") as Node3D).visible).is_true()  # Shrinks to a dot first.
	view._refocus.custom_step(TelescopeView.TURN_TIME + TelescopeView.HOLD_TIME)
	view._process(0.0)
	assert_bool((universe.get_node("Tiers/Galaxy") as Node3D).visible).is_true()
	assert_bool((universe.get_node("Tiers/System") as Node3D).visible).is_false()
	assert_bool(universe.camera.transform.is_equal_approx(universe.home_for(1, false))).is_true()
	assert_str(view.stage_text()).starts_with("1/38 BODIES")


func test_a_tier_filed_with_the_view_closed_or_loaded_opens_on_the_new_board() -> void:
	var view := _sealing_view()
	view._process(0.0)
	view._process(0.0)
	assert_int(view.survey.tier).is_equal(1)
	assert_object(view._refocus).is_null()  # Closed: no animation.
	view.open()
	var universe := _universe(view)
	assert_bool((universe.get_node("Tiers/Galaxy") as Node3D).visible).is_true()
	assert_bool((universe.get_node("Tiers/System") as Node3D).visible).is_false()
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 1
	SaveManager.save = save
	var layer: CanvasLayer = auto_free(SCENE.instantiate())
	add_child(layer)
	var loaded := layer.get_node("View") as TelescopeView
	loaded.open()
	assert_int(loaded.survey.size()).is_equal(38)
	assert_bool((_universe(loaded).get_node("Tiers/Galaxy") as Node3D).visible).is_true()


## A launched view on the GALAXY board, opened and stepped once.
func _galaxy_view() -> TelescopeView:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 1
	SaveManager.save = save
	var layer: CanvasLayer = auto_free(SCENE.instantiate())
	add_child(layer)
	var view := layer.get_node("View") as TelescopeView
	view.open()
	view._process(0.0)
	return view


func test_a_works_council_forming_shows_on_the_slip_with_its_countdown() -> void:
	var view := _galaxy_view()
	view.survey.owner[25] = Survey.OURS
	view.survey.walk_from = 25
	view.survey.walk_at = view.survey.time + 6.5
	assert_array(view.stage_rows()[1]).is_equal([&"picket", "PEA-SEUS" + TelescopeView.NBSP + "A" + TelescopeView.NBSP + "·"
			+ TelescopeView.NBSP + "7" + TelescopeView.NBSP + "S"])  # The picket sign, the place and its countdown, never wrapped apart.
	view.survey.walk_at = -1.0
	assert_int(view.stage_rows().size()).is_equal(1)


func test_grievances_no_longer_show_on_the_slip() -> void:
	var view := _galaxy_view()
	view.survey.owner[2] = Survey.UNAFFILIATED
	view.survey.since[2] = view.survey.time
	view.survey.time += Survey.GRIEVANCE_OLD + 1.0
	assert_int(view.stage_rows().size()).is_equal(1)


# ---------------------------------------------------------------- UNIVERSE (slice 3)

func test_the_view_turns_to_the_universe_when_the_galaxy_files_itself_and_commissions_the_head_office() -> void:
	var view := _galaxy_view()
	view.survey.save.stamped.append(Survey.CARD_STALK)
	view.survey.owner.fill(Survey.OURS)
	view._process(0.0)  # Seals.
	view._process(0.0)  # Files itself: the turn starts.
	var universe := _universe(view)
	assert_int(view.survey.tier).is_equal(2)
	assert_int(view.survey.size()).is_equal(73)
	assert_bool(universe.commissioning()).is_false()  # Not before the landing.
	view._refocus.custom_step(TelescopeView.TURN_TIME + TelescopeView.HOLD_TIME)
	view._process(0.0)
	assert_bool((universe.get_node("Tiers/Universe") as Node3D).visible).is_true()
	assert_bool((universe.get_node("Tiers/Galaxy") as Node3D).visible).is_false()
	assert_bool(universe.camera.transform.is_equal_approx(universe.home_for(2))).is_true()
	assert_bool(universe.commissioning()).is_true()
	assert_bool(universe.station.visible).is_true()
	assert_float(universe.station.position.y).is_greater(universe._station_home.y)  # It flies in, built.
	assert_str(view.stage_text()).starts_with("1/73 BODIES")


func test_a_universe_turn_filed_with_the_view_closed_commissions_at_the_next_open_and_only_once() -> void:
	var view := _galaxy_view()
	view.survey.save.stamped.append(Survey.CARD_STALK)
	view.close()
	view.survey.owner.fill(Survey.OURS)
	view._process(0.0)
	view._process(0.0)
	assert_int(view.survey.tier).is_equal(2)
	var universe := _universe(view)
	assert_bool(universe.commissioning()).is_false()
	view.open()
	assert_bool(universe.commissioning()).is_true()
	assert_bool(view.survey.save.station_revealed).is_true()
	var seen := _universe_load(true, true)  # Reloaded after the reveal: it never plays twice.
	assert_bool(_universe(seen).commissioning()).is_false()


## A launched UNIVERSE save loaded into a fresh view, stepped once and opened: the station
## `commissioned` or not, its reveal `revealed` on screen already or not.
func _universe_load(commissioned: bool, revealed: bool) -> TelescopeView:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 2
	if commissioned:
		save.stamped.append(Survey.CARD_STALK)
	save.station_revealed = revealed
	SaveManager.save = save
	var layer: CanvasLayer = auto_free(SCENE.instantiate())
	add_child(layer)
	var loaded := layer.get_node("View") as TelescopeView
	loaded._process(0.0)  # The survey steps with the view closed: the station commissions.
	loaded.open()
	return loaded


func test_a_reveal_not_yet_seen_plays_at_the_next_open_after_a_load() -> void:
	var loaded := _universe_load(true, false)  # Chapter start 4c, or a quit before the view was opened.
	assert_int(loaded.survey.size()).is_equal(73)
	assert_bool(_universe(loaded).commissioning()).is_true()
	assert_bool(SaveManager.save.station_revealed).is_true()


func test_without_the_stalk_the_universe_shows_no_commissioned_station_and_refuses_directives() -> void:
	var loaded := _universe_load(false, false)
	var universe := _universe(loaded)
	assert_bool(universe.commissioning()).is_false()
	assert_bool(universe.station.visible).is_false()  # Never seen before it is commissioned.
	assert_bool(loaded.survey.queue_directive(1)).is_false()
	assert_str(loaded.survey.refused).is_equal(Survey.NOT_BUILT)
	assert_bool(loaded.stage_rows().any(func(r: Array) -> bool: return r[0] == &"chance")).is_false()


func test_a_holdings_slip_shows_its_shots_taken_of_those_it_needs() -> void:
	var view := _view(true)
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 2
	var survey := Survey.new()
	survey.load_from(save)
	survey.load_board(_universe(view).board(2))
	survey.step(0.0)
	view.survey = survey
	var tip := view.survey_tip(_universe(view).board(2)[28])  # The largest holding: 3 shots.
	assert_str(tip).contains("AWAITING SIGN-OFF 0/3")
	assert_str(tip).not_contains("ACQUISITION EFFORT")  # A holding has no resistance worth printing.
	survey.signoffs[28] = 1
	var signed := view.survey_tip(_universe(view).board(2)[28])
	assert_str(signed).contains("AWAITING SIGN-OFF 1/3")
	assert_str(signed).not_contains("COUNTERSIGNATURE")
	assert_str(signed).contains("HOLDING · HEAD OFFICE ONLY")


func _contested_view(garrison: float, pickets: float) -> TelescopeView:
	var view := _galaxy_view()
	var s := view.survey
	s.owner[1] = Survey.OURS
	s.resist[1] = 0.0
	s.drones[1] = garrison
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = pickets
	return view


func test_a_fight_in_the_survey_reaches_the_board_in_normal_play() -> void:
	var view := _contested_view(200.0, 40.0)
	view.survey.raid_next = view.survey.time + 0.05
	view._process(0.1)  # The raid is fought in this frame's step.
	assert_int(_universe(view).fights().size()).is_equal(1)


## A launched GALAXY view with OVERFLOW stamped (`stamped`), home holding
## `fill` of its cap; opened and stepped once.
func _overflow_view(stamped := true, fill := 2.0) -> TelescopeView:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 1
	save.stamped.append(Survey.CARD_REPLICATION)
	if stamped:
		save.stamped.append(Survey.CARD_ORDERS)
	SaveManager.save = save
	var layer: CanvasLayer = auto_free(SCENE.instantiate())
	add_child(layer)
	var view := layer.get_node("View") as TelescopeView
	view.survey.step(0.0)
	view.survey.drones[0] = maxf(1.0, view.survey.hire_cap(0) * fill)
	view.open()
	view._process(0.0)
	return view


func _lesson_text(view: TelescopeView) -> String:
	var lesson := view.get_node("%Lesson") as Label
	return lesson.text if lesson.visible else ""


func test_the_overflow_tutorial_starts_the_first_time_the_telescope_opens_after_overflow_is_stamped() -> void:
	assert_str(_lesson_text(_overflow_view(false))).is_empty()
	var view := _overflow_view()
	assert_bool(view.survey.overflow_teaching()).is_true()
	assert_str(_lesson_text(view)).is_equal(TelescopeView.HINT_CLICK)


func test_the_overflow_tutorial_frames_home_close_with_its_target_in_view() -> void:
	var view := _overflow_view()
	var u := _universe(view)
	var home := u.board(1)[0]
	var target := u.board(1)[view.survey.overflow_target()]
	assert_object(u.lesson).is_equal(home)
	assert_object(u.focus).is_null()
	assert_float(u.zoom).is_equal(1.0)
	assert_vector(u.pan).is_equal(Vector3.ZERO)
	var eye := u.to_global(u.view_of(null).origin)
	assert_float(eye.distance_to(home.centre())).is_equal_approx(
			Universe.OVERFLOW_FRAME * home.centre().distance_to(target.centre()), 0.01)


func test_the_overflow_tutorial_locks_the_board_to_its_steps() -> void:
	var view := _overflow_view()
	var mouse := _universe(view).get_node("SurveyInput") as SurveyInput
	assert_bool(mouse.lesson_holds()).is_true()  # No pan, zoom or focus.
	assert_str(mouse.refusal).is_equal(Survey.OVERFLOW_FIRST)
	assert_bool(view.survey.send(0, view.survey.overflow_target())).is_false()
	assert_bool((view.get_node("%SurveyTab") as Button).visible).is_false()  # No SURVEY sheet meanwhile.


func test_the_overflow_lesson_teaches_the_toggle_first() -> void:
	var view := _overflow_view()
	var u := _universe(view)
	var t := view.survey.overflow_target()
	var toggle := view.get_node("%OverflowMode") as Button
	assert_bool(toggle.is_visible_in_tree()).is_true()
	assert_str(_lesson_text(view)).is_equal(TelescopeView.HINT_CLICK)  # Press OVERFLOW first ...
	assert_bool(toggle.modulate != Color.WHITE or not view.survey.overflow_teaching()).is_true()  # ... it pulses.
	assert_int(Universe.flagged(view.survey)).is_equal(-1)
	toggle.button_pressed = true
	view._process(0.0)
	assert_str(_lesson_text(view)).is_equal(tr(TelescopeView.HINT_OVERFLOW) % tr(view.survey.title_of(t)))
	assert_int(Universe.flagged(view.survey)).is_equal(t)  # Then the target pulses.
	assert_bool((u.get_node("Lesson/Line") as Node3D).visible \
			or (u.get_node("Lesson/Tip") as Node3D).visible).is_true()  # The ghost drag runs from home.


func test_the_overflow_tutorial_ends_when_its_route_is_drawn_unlocks_the_board_and_never_shows_again() -> void:
	var view := _overflow_view()
	var mouse := _universe(view).get_node("SurveyInput") as SurveyInput
	var u := _universe(view)
	var t := view.survey.overflow_target()
	mouse.routing = u.board(1)[0]
	mouse.standing_release(u.camera.unproject_position(u.board(1)[t].centre()))
	assert_int(view.survey.standing[0]).is_equal(t)
	assert_bool(view.survey.save.tooltips_seen.has(Survey.OVERFLOW_SEEN)).is_true()
	view._process(0.0)
	assert_str(_lesson_text(view)).is_equal(TelescopeView.HINT_ROUTED)
	assert_bool(mouse.lesson_holds()).is_false()
	assert_bool((view.get_node("%SurveyTab") as Button).visible).is_true()
	mouse._process(SurveyInput.ROUTED_TIME)
	view._process(0.0)
	assert_str(_lesson_text(view)).is_empty()
	view.survey.clear_standing(0)
	view.close()
	view.open()
	view._process(0.0)
	assert_str(_lesson_text(view)).is_empty()


func test_a_save_already_routing_never_gets_the_overflow_tutorial() -> void:
	var view := _overflow_view()
	view.survey.standing[0] = view.survey.overflow_target()
	view._process(0.0)
	assert_str(_lesson_text(view)).is_empty()
	assert_bool(view.survey.save.tooltips_seen.has(Survey.OVERFLOW_SEEN)).is_true()


func test_the_overflow_hints_are_translated_and_say_interns() -> void:
	for hint: String in [TelescopeView.HINT_CLICK, TelescopeView.HINT_OVERFLOW, TelescopeView.HINT_ROUTED,
			Survey.OVERFLOW_FIRST]:
		TranslationServer.set_locale("de")
		var german := TranslationServer.translate(hint)
		TranslationServer.set_locale("en")
		assert_str(german).override_failure_message(hint).is_not_equal(hint)
		assert_str(german).not_contains("DROHNE")


func test_the_hover_slip_tells_the_interns_on_site_from_those_en_route() -> void:
	var view := _view(true)
	view._process(0.0)
	var mars := _universe(view).get_node("Tiers/System/Mars") as Planet
	view.survey.drones[0] = 10.0
	view.survey.send(0, mars.index, 0.5)
	var tip := view.survey_tip(mars)
	assert_str(tip).contains("INTERNS EN ROUTE 5")


func test_a_contested_bodys_slip_says_how_many_interns_win_it() -> void:
	var view := _contested_view(200.0, 40.0)
	var held := _universe(view).board(1)[2]
	var need := view.survey.to_win(2)
	assert_float(Survey.win_chance(view.survey.save, need, 40.0)).is_greater_equal(Survey.SURE)
	assert_float(Survey.win_chance(view.survey.save, need - 1.0, 40.0)).is_less(Survey.SURE)
	assert_str(view.survey_tip(held)).contains("PICKETS ON SITE 40").contains("FOR 90%%: SEND %s" % Num.big(need))


## The `layer` of node `path` in packed scene `scene` (1, CanvasLayer's default, if it sets none).
func _layer_in(scene: String, path: String) -> int:
	var state := (load(scene) as PackedScene).get_state()
	for node in state.get_node_count():
		if str(state.get_node_path(node)) != (path if path == "." else "./" + path):
			continue
		for prop in state.get_node_property_count(node):
			if state.get_node_property_name(node, prop) == &"layer":
				return state.get_node_property_value(node, prop)
		return 1
	assert_bool(false).override_failure_message("no %s in %s" % [path, scene]).is_true()
	return 0


func test_no_desk_paper_shows_over_the_telescope_view_but_the_boss_s_reports_and_cards_do() -> void:
	var lens := _layer_in("res://entities/telescope/telescope_view.tscn", ".")
	var desk := {
		"res://entities/rotten_bin/rotten_bin.tscn": "Notice",
		"res://entities/upgrade_desk/upgrade_desk.tscn": "Note",
		"res://entities/milestone/milestone_memo.tscn": "Files",
		"res://entities/cabbage_gun/cabbage_gun.tscn": "Crosshair",
		"res://entities/consultant/mandate_sheet.tscn": ".",
		"res://entities/hand_schedule/handling_sheet.tscn": ".",
	}
	for scene: String in desk:
		assert_int(_layer_in(scene, desk[scene])).override_failure_message(scene + " shows over the telescope").is_less(lens)
	assert_int(_layer_in("res://entities/upgrade_desk/upgrade_desk.tscn", "Approved")).is_less(lens)
	assert_int(_layer_in("res://entities/boss_report/boss_report.tscn", ".")).is_greater(lens)
	assert_int(_layer_in("res://ui/elements/boss_card/boss_card.tscn", ".")).is_greater(lens)


## The view open and faded all the way in, as after FADE_TIME.
func _covering(view: TelescopeView) -> void:
	view.open()
	view._fade.kill()
	view.modulate.a = 1.0
	view._process(0.0)


func test_the_desk_stops_drawing_its_3d_world_while_the_telescope_covers_it_and_draws_it_again_after() -> void:
	var view := _view(true)
	assert_bool(view.get_viewport().disable_3d).is_false()
	view.open()
	view._process(0.0)
	assert_bool(view.get_viewport().disable_3d).is_false()  # Still fading in: the desk shows through.
	_covering(view)
	assert_bool(view.get_viewport().disable_3d).is_true()
	view.close()
	assert_bool(view.get_viewport().disable_3d).is_false()  # From the first frame of the fade out.


func test_a_hard_cut_away_from_the_telescope_shows_the_desk_on_that_frame() -> void:
	var view := _view(true)
	_covering(view)
	view.hide()  # FINAL DIRECTIVE's cut.
	assert_bool(view.get_viewport().disable_3d).is_false()


func test_the_desk_draws_again_when_the_covering_telescope_leaves_the_tree() -> void:
	var view := _view(true)
	_covering(view)
	var viewport := view.get_viewport()
	view.get_parent().remove_child(view)
	assert_bool(viewport.disable_3d).is_false()
	view.free()


func test_the_telescopes_world_draws_nothing_while_the_view_is_closed() -> void:
	var view := _view(true)
	var world := view.get_node("%World") as SubViewport
	assert_int(world.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)  # Its container hides with the view.
	view.open()
	assert_int(world.render_target_update_mode).is_not_equal(SubViewport.UPDATE_DISABLED)
	view.close()
	assert_int(world.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)


func test_the_eyepiece_copies_the_screen_only_while_it_refocuses() -> void:
	var view := _view(true)
	var eyepiece := view.get_node("Focus") as ColorRect
	assert_bool((eyepiece.material as ShaderMaterial).shader.code.contains("hint_screen_texture")).is_false()
	view._set_defocus(0.4)
	assert_bool((eyepiece.material as ShaderMaterial).shader.code.contains("hint_screen_texture")).is_true()
	view._set_defocus(0.0)
	assert_bool((eyepiece.material as ShaderMaterial).shader.code.contains("hint_screen_texture")).is_false()


## The duck's depth on bus `bus_name`: (dB down, dB more above its shelf; 0 while switched off).
func _duck_on(bus_name: String) -> Vector2:
	var bus := AudioServer.get_bus_index(bus_name)
	var out := Vector2.ZERO
	for i in AudioServer.get_bus_effect_count(bus):
		var effect := AudioServer.get_bus_effect(bus, i)
		if not AudioServer.is_bus_effect_enabled(bus, i):
			continue
		if effect is AudioEffectAmplify:
			out.x = (effect as AudioEffectAmplify).volume_db
		elif effect is AudioEffectHighShelfFilter:
			out.y = 2.0 * linear_to_db((effect as AudioEffectHighShelfFilter).gain)  # The shelf's gain counts twice.
	return out


func _full_duck() -> Vector2:
	return Mix.AWAY


func test_opening_the_telescope_damps_the_desk_sounds_and_dips_the_music() -> void:
	var view := _view()
	view.open()
	view._process(TelescopeView.DAMP_IN / 2.0)
	assert_float(_duck_on("SfxDesk").x).is_equal_approx(Mix.AWAY.x / 2.0, 0.01)  # Easing in.
	view._process(TelescopeView.DAMP_IN / 2.0)
	assert_vector(_duck_on("SfxDesk")).is_equal_approx(_full_duck(), Vector2(0.01, 0.01))
	assert_vector(_duck_on("SfxSpace")).is_equal(Vector2.ZERO)  # The view's own sounds in front,
	assert_vector(_duck_on("Music")).is_equal_approx(Mix.SPACE_MUSIC, Vector2(0.01, 0.01))  # and the music dips under the board.
	view.close()
	view.hide()
	view._process(TelescopeView.DAMP_OUT)


func test_leaving_the_telescope_brings_the_desk_sounds_back() -> void:
	var view := _view()
	view.open()
	view._process(TelescopeView.DAMP_IN)
	view.close()
	view.hide()  # Faded out.
	view._process(TelescopeView.DAMP_OUT / 2.0)
	assert_float(_duck_on("SfxDesk").x).is_equal_approx(Mix.AWAY.x / 2.0, 0.01)  # Easing out.
	view._process(TelescopeView.DAMP_OUT / 2.0)
	assert_vector(_duck_on("SfxDesk")).is_equal(Vector2.ZERO)


func test_leaving_the_scene_from_the_telescope_never_leaves_the_desk_damped() -> void:
	var view := _view()
	view.open()
	view._process(TelescopeView.DAMP_IN)
	assert_float(_duck_on("SfxDesk").x).is_equal_approx(Mix.AWAY.x, 0.01)
	remove_child(view.get_parent())  # A load, the menu: auto_free frees it.
	assert_vector(_duck_on("SfxDesk")).is_equal(Vector2.ZERO)


func test_the_telescope_and_a_war_damping_at_once_take_the_deeper() -> void:
	Mix.hold(&"war", {&"SfxDesk": Mix.AWAY})
	Mix.set_focus(Mix.Table.SPACE, 0.5)
	assert_vector(_duck_on("SfxDesk")).is_equal_approx(_full_duck(), Vector2(0.01, 0.01))
	Mix.release(&"war")  # The war ends: the telescope's damping stays.
	assert_float(_duck_on("SfxDesk").x).is_equal_approx(Mix.AWAY.x / 2.0, 0.01)
	assert_vector(_duck_on("Music")).is_equal_approx(Mix.SPACE_MUSIC / 2.0, Vector2(0.01, 0.01))
	Mix.set_focus(Mix.Table.SPACE, 0.0)
	assert_vector(_duck_on("SfxDesk")).is_equal(Vector2.ZERO)


func test_the_telescope_board_sounds_stay_clear_while_the_desk_is_damped() -> void:
	var view := _view(true)
	var players := view.find_children("*", "AudioStreamPlayer", true, false)
	assert_int(players.size()).is_greater_equal(25)
	for player: AudioStreamPlayer in players:
		assert_str(player.bus).override_failure_message(str(view.get_path_to(player))).is_equal("SfxSpace")
	Mix.set_focus(Mix.Table.SPACE, 1.0)
	assert_vector(_duck_on("SfxSpace")).is_equal(Vector2.ZERO)  # In front while the view shows.


func test_the_sfx_slider_still_sets_the_telescope_sounds() -> void:
	var space := AudioServer.get_bus_index("SfxSpace")
	assert_str(String(AudioServer.get_bus_send(space))).is_equal("SFX")  # Through the slider's bus.
	var sfx := AudioServer.get_bus_index("SFX")
	var settings := SettingsResource.new()
	settings.sfx_volume = 0.5
	assert_float(AudioServer.get_bus_volume_db(sfx)).is_equal_approx(linear_to_db(0.5), 0.01)
	settings.sfx_muted = true
	assert_bool(AudioServer.is_bus_mute(sfx)).is_true()
	settings.sfx_muted = false
	settings.sfx_volume = 1.0


func test_sending_interns_plays_a_sound() -> void:
	var view := _view(true)
	view.open()
	view.get_node("%World/Universe/SurveyInput").gestured.emit(&"Send")
	assert_bool((view.get_node("Sounds/Send") as AudioStreamPlayer).playing).is_true()


func test_the_board_is_silent_while_the_telescope_is_shut() -> void:
	var view := _view(true)
	assert_bool(view.play_sound(&"Captured")).is_false()


func test_a_burst_of_standing_orders_plays_at_most_one_sound_per_beat() -> void:
	var view := _view()
	view.open()
	var standing := Survey.Fleet.new()
	standing.hand = false
	view.survey.sent.emit(standing)
	assert_bool((view.get_node("Sounds/Standing") as AudioStreamPlayer).playing).is_true()
	assert_bool(view.play_sound(&"Standing")).is_false()  # The same beat: dropped.
	view._process(TelescopeView.STANDING_GAP)
	assert_bool(view.play_sound(&"Standing")).is_true()
	view.close()
	view.hide()
	view._process(TelescopeView.DAMP_OUT)


func test_the_view_cannot_be_left_while_the_rocket_launches_and_the_refocus_after_it_runs() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(RocketSite.PARTS + [UpgradeDesk.LAUNCH_CARD])
	save.rocket_assembled = PackedStringArray(RocketSite.PARTS)
	save.survey_taught = true
	SaveManager.save = save
	var layer: CanvasLayer = auto_free(SCENE.instantiate())
	add_child(layer)
	var view := layer.get_node("View") as TelescopeView
	var back := view.get_node("%Back") as Button
	var rocket := view.get_node("%World/LaunchSite/RocketSite/Rocket") as RocketSite
	rocket.countdown_step = 0.05
	rocket.flight_time = 0.1
	view.open()
	rocket.press()
	await await_idle_frame()
	assert_bool(view.launch_locked()).is_true()
	assert_bool(back.visible).is_false()
	view._input(_esc())
	view.close()
	_play_for(TelescopeView.FADE_TIME + 0.1)
	assert_bool(view.visible).is_true()
	_play_for(TelescopeView.CLOSE_TIME + TelescopeView.HOLD_TIME + TelescopeView.OPEN_TIME + 1.0)
	await await_idle_frame()  # A real frame: the view's _process shows TO DESK again.
	assert_bool(view.launch_locked()).is_false()
	assert_bool(back.visible).is_true()
	view._input(_esc())
	_step(TelescopeView.FADE_TIME + 0.01)
	assert_bool(view.visible).is_false()


func test_an_unreachable_grey_holding_says_head_office_only_and_other_bodies_say_no_standing() -> void:
	var view := _view(true)
	var survey := _tier_survey(view, 2)
	var holdings := 0
	var others := 0
	for planet: Planet in _universe(view).board(2):
		var i := planet.index
		if i < 0 or survey.owner[i] != Survey.GREY or survey.reachable(0, i):
			continue
		var tip := view.survey_tip(planet)
		if survey.is_holding(i):
			holdings += 1
			assert_str(tip).contains(Survey.HEAD_OFFICE_ONLY).not_contains(Survey.NO_STANDING)
		else:
			others += 1
			assert_str(tip).contains(Survey.NO_STANDING)
	assert_int(holdings).is_greater(0)
	assert_int(others).is_greater(0)


func test_before_the_launch_the_way_back_is_the_sites_to_desk_sign_and_the_tab_comes_with_the_universe() -> void:
	var view := _view(false)
	view.open()
	view._process(0.016)
	assert_bool((view.get_node("%Back") as Button).visible).is_false()
	(view.get_node("%World/LaunchSite/RocketSite/Rocket") as RocketSite).to_desk.emit()
	_step(TelescopeView.FADE_TIME + 0.01)
	assert_bool(view.visible).is_false()
	var launched := _view(true)
	launched.open()
	launched._process(0.016)
	assert_bool((launched.get_node("%Back") as Button).visible).is_true()


## Steps every running tween `seconds` of game time at once: no frame drops in between.
func _step(seconds: float) -> void:
	for tween in get_tree().get_processed_tweens():
		tween.custom_step(seconds)


## Plays `seconds` of game time in frame-sized steps, so a tween started by another one's callback
## (the launch starting the refocus) runs on too: real-time waits without the wait.
func _play_for(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		_step(minf(left, 1.0 / 60.0))
		left -= 1.0 / 60.0


## Interns in the air from home to body 1, landing long after the test.
func _flight() -> Survey.Fleet:
	var f := Survey.Fleet.new()
	f.target = 1
	f.count = 1.0
	f.arrive = 1e9
	f.path = PackedInt32Array([0, 1])
	return f


func _fight(won: bool, raid := false) -> Survey.Fight:
	var f := Survey.Fight.new()
	f.won = won
	f.raid = raid
	return f


func test_a_lost_clash_plays_the_survey_loss_not_the_farm_war_loss() -> void:
	var view := _view(true)
	assert_str(TelescopeView.fight_result_sound(_fight(false))).is_equal("Lost")
	var lost := (view.get_node("Sounds/Lost") as AudioStreamPlayer).stream as AudioStreamRandomizer
	assert_int(lost.streams_count).is_equal(3)
	for i in lost.streams_count:
		assert_str(lost.get_stream(i).resource_path).contains("survey_lost_")


func test_a_fight_hits_at_first_contact_and_its_result_lands_on_the_stamp() -> void:
	var steps := TelescopeView.fight_sounds(_fight(false, true))
	var contact := Universe.FIGHT_TIME * Universe.CONTACT
	assert_float(contact).is_between(0.3, 0.5)  # The first volley, not the far-off approach.
	assert_array(steps[0]).is_equal([contact, &"Fight"])
	assert_str(steps[1][1]).is_equal("Lost")
	assert_float(steps[0][0] + steps[1][0]).is_equal_approx(Universe.FIGHT_TIME, 0.001)  # On the stamp.
	assert_array(steps[2]).is_equal([TelescopeView.AFTER_FIGHT, &"Taken"])
	assert_int(TelescopeView.fight_sounds(_fight(true)).size()).is_equal(2)


func test_the_fight_sound_runs_from_contact_to_the_end_of_the_clash() -> void:
	var fight := (_view(true).get_node("Sounds/Fight") as AudioStreamPlayer).stream as AudioStreamRandomizer
	for i in fight.streams_count:
		var take := fight.get_stream(i)
		assert_str(take.resource_path).contains("survey_fight_")  # Not the farm war's wood tap.
		assert_float(take.get_length()).is_equal_approx(Universe.FIGHT_TIME * (1.0 - Universe.CONTACT), 0.05)


func test_a_won_fight_is_stamped_approved_not_the_farm_wars_gong() -> void:
	var won := (_view(true).get_node("Sounds/Won") as AudioStreamPlayer).stream
	assert_str(won.resource_path).contains("survey_won")


func test_the_last_seconds_before_a_raid_tick_once_a_second() -> void:
	var view := _galaxy_view()
	var s := view.survey
	var tick := view.get_node("Sounds/RaidTick") as AudioStreamPlayer
	for j in s.board_lanes[2]:  # Its neighbours ours, staffed (not the whole board: that would seal it).
		s.owner[j] = Survey.OURS
		s.drones[j] = 10.0
	s.raid_next = s.time + 2.5
	tick.stop()
	view._process(0.0)
	assert_bool(tick.playing).is_false()  # No grievance to raid from: no raid, so no countdown.
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 40.0
	view._process(0.0)
	assert_bool(tick.playing).is_true()
	tick.stop()
	view._process(0.1)  # Still the same second: no second tick.
	assert_bool(tick.playing).is_false()


func test_converting_bodies_play_no_loop_since_it_runs_nearly_all_the_time() -> void:
	var view := _view(true)
	assert_object(view.get_node_or_null("ConvertLoop")).is_null()
	for player: AudioStreamPlayer in view.get_node("Sounds").get_children() + [view.get_node("Tick")]:  # The board's own.
		var wav := player.stream as AudioStreamWAV
		var loops := wav != null and wav.loop_mode != AudioStreamWAV.LOOP_DISABLED
		assert_bool(loops).override_failure_message(str(view.get_path_to(player))).is_false()


func test_the_board_has_no_sound_nobody_plays() -> void:
	assert_object(_view(true).get_node_or_null("Sounds/Handle")).is_null()


func test_a_lost_raid_files_the_garrison_taken_and_nothing_else_follows_a_fight() -> void:
	assert_str(TelescopeView.fight_extra_sound(_fight(true))).is_equal("")
	assert_str(TelescopeView.fight_extra_sound(_fight(false, true))).is_equal("Taken")
	assert_str(TelescopeView.fight_extra_sound(_fight(false))).is_equal("")


func test_arrivals_tick_at_most_once_per_eighth_of_a_second() -> void:
	var view := _view(true)
	view.open()
	view.survey.noted.emit(Survey.NOTE_LANDED, 5.0)
	assert_bool((view.get_node("Sounds/Arrive") as AudioStreamPlayer).playing).is_true()
	assert_int((view.get_node("Sounds/Arrive") as AudioStreamPlayer).max_polyphony).is_equal(3)
	view._process(0.07)
	assert_bool(view.play_sound(&"Arrive")).is_false()  # Still inside ARRIVE_GAP.
	view._process(TelescopeView.ARRIVE_GAP)
	assert_bool(view.play_sound(&"Arrive")).is_true()


func test_the_first_capture_of_a_tier_plays_the_first_capture_beat() -> void:
	var view := _view(true)
	view.open()
	view.survey.noted.emit(Survey.NOTE_FIRST_CAPTURE, 0.0)
	view.survey.captured.emit(1)
	assert_bool((view.get_node("Sounds/FirstCapture") as AudioStreamPlayer).playing).is_true()
	assert_bool((view.get_node("Sounds/Captured") as AudioStreamPlayer).playing).is_false()
	view._process(TelescopeView.SOUND_GAP)
	view.survey.captured.emit(2)
	assert_bool((view.get_node("Sounds/Captured") as AudioStreamPlayer).playing).is_true()


func test_every_board_milestone_plays_a_sound_of_its_own() -> void:
	var view := _view(true)
	var names := {}
	for what: StringName in TelescopeView.NOTE_SOUNDS:
		var sound: StringName = TelescopeView.NOTE_SOUNDS[what]
		assert_object(view.get_node_or_null(NodePath("Sounds/" + sound))).is_not_null()
		names[sound] = true
	assert_int(names.size()).is_equal(TelescopeView.NOTE_SOUNDS.size())


func test_the_overflow_toggle_clicks_a_switch_on_and_off() -> void:
	var view := _view(true)
	view.open()
	var toggle := view.get_node("%OverflowMode") as Button
	toggle.button_pressed = true
	assert_bool((view.get_node("Sounds/OverflowOn") as AudioStreamPlayer).playing).is_true()
	view._process(TelescopeView.SOUND_GAP)
	toggle.button_pressed = false
	assert_bool((view.get_node("Sounds/OverflowOff") as AudioStreamPlayer).playing).is_true()


# ---------------------------------------------------------------- reading the board at a glance (2026-12-20)

## OVERFLOW on, the whole lens is framed in the routes' ink: every drag draws a route now. Off, no frame.
func test_the_overflow_frame_shows_only_while_overflow_is_on() -> void:
	var view := _galaxy_view()
	view.survey.save.stamped.append(Survey.CARD_ORDERS)
	view.survey.save.tooltips_seen.append(Survey.OVERFLOW_SEEN)
	var frame := view.get_node("%OverflowFrame") as Control
	view._process(0.0)
	assert_bool(frame.visible).is_false()
	(view.get_node("%OverflowMode") as Button).button_pressed = true
	view._process(0.0)
	assert_bool(frame.visible).is_true()
	assert_int(frame.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	(view.get_node("%OverflowMode") as Button).button_pressed = false
	view._process(0.0)
	assert_bool(frame.visible).is_false()


## A send's card (user 2026-12-21: "the text should be next to the unit"): the interns sent on top, then one
## line per currency due, its sign against its amount as one string, in the header purse's colour ($ ink,
## ¶ cyan). A war zone bills both, a galaxy body only $.
func test_a_send_card_lists_the_interns_then_each_currency_with_its_sign_against_the_amount() -> void:
	var view := _galaxy_view()
	var s := view.survey
	s.save.coins = 1_000_000_000_000
	s.save.findings = 1_000_000_000
	var to: int = s.board_lanes[0][0]
	s.owner[to] = Survey.UNAFFILIATED
	s.drones[to] = 40.0
	s.drones[0] = 200.0
	var card := TelescopeView.send_rows(s, 0, to, 1.0)
	assert_str(card.count).is_equal(Num.big(200.0))
	var bill := s.send_price(to, 200.0)
	assert_array(card.lines).is_equal(TelescopeView.currency_lines(bill))
	assert_str(card.lines[0][0]).is_equal("$" + Num.big(bill.coins))
	assert_object(card.lines[0][1]).is_equal(TelescopeView.COIN_INK)
	assert_int(card.verdict).is_equal(-1)
	var war := TelescopeView.currency_lines({coins = 5000.0, findings = 7.0})
	assert_array(war.map(func(c: Array) -> Variant: return c[0])).is_equal(["$" + Num.big(5000.0), "¶" + Num.big(7.0)])
	assert_object(war[1][1]).is_equal(TelescopeView.FINDINGS_INK)
	var galaxy := TelescopeView.currency_lines({coins = 5000.0, findings = 0.0})
	assert_int(galaxy.size()).is_equal(1)
	var shown := auto_free(load("res://entities/telescope/send_card.tscn").instantiate()) as Control
	add_child(shown)
	TelescopeView.fill_send_card(shown, card, 0.0, false)
	assert_str((shown.get_node("Body/Lines/Interns/Count") as Label).text).is_equal(Num.big(200.0))
	assert_str((shown.get_node("Body/Lines/Due1") as Label).text).is_equal(card.lines[0][0])
	assert_bool((shown.get_node("Body/Lines/Missing") as Control).visible).is_false()
	assert_bool((shown.get_node("Body/Lines/Hint") as Control).visible).is_false()


## A send the company cannot pay: the amounts it lacks turn red, then one line names all that is missing
## (every currency on it, sign against amount) and one line says to send fewer with the share that fits.
func test_an_unaffordable_send_reds_its_short_amounts_and_names_them_on_one_line() -> void:
	var bill := {coins = 14100.0, findings = 283.0}
	var short := {coins = 13500.0, findings = 0.0}
	var lines := TelescopeView.currency_lines(bill, short)
	assert_object(lines[0][1]).is_equal(TelescopeView.REFUSED_INK)
	assert_object(lines[1][1]).is_equal(TelescopeView.FINDINGS_INK)  # Paid: its own ink.
	assert_str(TelescopeView.missing_line(short)).is_equal(tr(TelescopeView.MISSING) % ("$" + Num.big(13500.0)))
	var both := {coins = 13500.0, findings = 120.0}
	assert_str(TelescopeView.missing_line(both)).is_equal(
			tr(TelescopeView.MISSING) % ("$" + Num.big(13500.0) + " · ¶" + Num.big(120.0)))
	assert_str(TelescopeView.hint_line(0.35)).is_equal(tr(TelescopeView.SEND_FEWER) + " · " + tr(TelescopeView.AFFORDABLE) % 35)
	assert_str(TelescopeView.hint_line(0.0)).is_equal(tr(TelescopeView.SEND_FEWER))
	var card := auto_free(load("res://entities/telescope/send_card.tscn").instantiate()) as Control
	add_child(card)
	var sent := {count = "900", lines = lines, verdict = TelescopeView.BAD, refusal = "", missing = short}
	TelescopeView.fill_send_card(card, sent, 0.35, true)
	assert_str(String(card.theme_type_variation)).is_equal("ScopeCardBad")
	var stamp := card.get_node("Body/Lines/Missing") as Label
	assert_str(stamp.text).is_equal(TelescopeView.missing_line(short))
	assert_object(stamp.get_theme_color(&"font_color")).is_equal(UpgradeCard.DENIED_RED)
	assert_str((card.get_node("Body/Lines/Hint") as Label).text).is_equal(TelescopeView.hint_line(0.35))
	assert_object((card.get_node("Body/Lines/Due1") as Label).get_theme_color(&"font_color")).is_equal(TelescopeView.REFUSED_INK)
	var wide := card.size.x
	TelescopeView.fill_send_card(card, sent, 0.35, false)  # The blink's dark beat: still red.
	assert_object(stamp.get_theme_color(&"font_color")).is_equal(TelescopeView.REFUSED_INK)
	assert_float(card.size.x).is_equal(wide)


## A card never shrinks while shown: a figure growing from 852,6K to 1,2M leaves the width, and a
## shorter one after it does not narrow it; hiding gives the width back.
func test_a_map_card_keeps_its_width_while_its_figures_change() -> void:
	var card := auto_free(TelescopeView.MAP_CARD.instantiate()) as Control
	add_child(card)
	TelescopeView.fill_map_card(card, [[&"defence", "DEFENDERS", "852,6K / 4,4M"]], "", -1)
	var first := card.size.x
	TelescopeView.fill_map_card(card, [[&"defence", "DEFENDERS", "999,9M / 999,9M / 999,9M / 999,9M"]], "", -1)
	var wide := card.size.x
	assert_float(wide).is_greater(first)
	TelescopeView.fill_map_card(card, [[&"defence", "DEFENDERS", "852,6K / 4,4M"]], "", -1)
	assert_float(card.size.x).is_equal(wide)
	TelescopeView._release_width(card)
	TelescopeView.fill_map_card(card, [[&"defence", "DEFENDERS", "852,6K / 4,4M"]], "", -1)
	assert_float(card.size.x).is_equal(first)


## A free send (SYSTEM) still says how many go: the interns row alone.
func test_a_free_send_shows_only_the_interns() -> void:
	var view := _view(true)
	var s := _tier_survey(view, 0)
	var bill := s.send_price(Survey.MOON, 10.0)
	assert_float(bill.coins + bill.findings).is_equal(0.0)
	var sent := TelescopeView.send_rows(s, 0, Survey.MOON, 1.0)
	assert_str(sent.count).is_not_empty()
	assert_array(sent.lines).is_empty()


## A raid's red card (its note names the raiders): our garrison against the one that holds it at SURE odds,
## the sim's odds that it holds, and the seconds left; a fight over shows its result, then goes. User
## 2026-12-20: "YOU HOLD 40 %" with more defenders than attackers read wrong: raiders fight at THEIRS each,
## so the card sets our garrison against the garrison that holds, never against the bare raider count.
func test_a_raid_card_and_a_fight_result_read_the_sims_figures() -> void:
	var view := _galaxy_view()
	var s := view.survey
	s.owner[1] = Survey.OURS
	s.drones[1] = 200.0
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 40.0
	var rows := TelescopeView.raid_rows(s, 1)
	var need := Survey.sure_count(s.save, s.raid_incoming(1))
	assert_str(rows[0][1]).is_equal(tr("DEFENDERS / NEEDED"))
	assert_str(rows[0][2]).is_equal("200 / " + Num.big(need))
	assert_float(Survey.win_chance(s.save, need, s.raid_incoming(1))).is_greater_equal(Survey.SURE)
	assert_float(Survey.win_chance(s.save, need - 1.0, s.raid_incoming(1))).is_less(Survey.SURE)
	assert_str(rows[1][2]).is_equal("%d %%" % Universe.percent(Survey.win_chance(s.save, 200.0, s.raid_incoming(1))))
	assert_bool(rows.any(func(r: Array) -> bool: return r[1] == tr("ATTACKERS"))).is_false()  # The note says RAID n.
	var f := Survey.Fight.new()
	f.raid = true
	f.won = true
	f.ours_in = 200.0
	f.ours_out = 180.0
	assert_str(TelescopeView.fight_result(f)[0]).is_equal(tr("RETAINED") + " · −20")
	f.won = false
	assert_str(TelescopeView.fight_result(f)[0]).starts_with(tr("LOST"))
	f.raid = false
	f.won = true
	assert_str(TelescopeView.fight_result(f)[0]).is_equal(tr("PICKETS CLEARED"))



func test_the_hover_card_over_a_body_on_strike_shows_the_police_the_clock_to_hostile_and_the_fight() -> void:
	var view := _galaxy_view()
	var j: int = view.survey.board_lanes[0][0]
	view.survey.owner[j] = Survey.STRIKING
	view.survey.since[j] = view.survey.time - 10.0
	view.survey.drones[j] = 300.0
	var text := TelescopeView.rows_text(view.survey_rows(_universe(view).board(1)[j]))
	assert_str(text).contains("ON STRIKE").contains("POLICE ON SITE 0").contains("HOSTILE IN %d S" % int(Survey.STRIKE_TIME - 10.0))
	assert_str(text).contains("FOR 90%: SEND")


func test_the_hover_card_over_a_works_council_shows_its_unrest_and_says_to_click() -> void:
	var view := _galaxy_view()
	var j: int = view.survey.board_lanes[0][0]
	view.survey.owner[j] = Survey.OURS
	view.survey.walk_from = j
	view.survey.walk_at = view.survey.time + Survey.WALK_WARN
	var text := TelescopeView.rows_text(view.survey_rows(_universe(view).board(1)[j]))
	assert_str(text).contains("UNREST 25%").contains("CLICK FAST TO CALM IT")


func test_a_send_card_shows_its_lane_hops_only_past_the_first() -> void:
	var view := _galaxy_view()
	var s := view.survey
	for j: int in s.board_lanes[0]:  # Home's neighbours and theirs ours: bodies three lanes out are in reach.
		s.owner[j] = Survey.OURS
		for k: int in s.board_lanes[j]:
			if k != 0:
				s.owner[k] = Survey.OURS
	s.drones[0] = 1000.0
	var near := -1
	var far := -1
	for j in s.owner.size():
		var hops := s.route(0, j).size() - 1
		if s.owner[j] == Survey.GREY and not s.is_holding(j) and hops == 3:
			far = j
		if s.owner[j] == Survey.OURS and hops == 1:
			near = j
	assert_int(far).is_greater(0)
	var card: Control = auto_free(load("res://entities/telescope/send_card.tscn").instantiate())
	view.add_child(card)
	TelescopeView.fill_send_card(card, TelescopeView.send_rows(s, 0, near, 1.0), 0.0, false)
	assert_bool((card.get_node("Body/Lines/Hops") as Control).visible).is_false()
	var three := TelescopeView.send_rows(s, 0, far, 1.0)
	assert_int(three.hops).is_equal(3)
	TelescopeView.fill_send_card(card, three, 0.0, false)
	assert_bool((card.get_node("Body/Lines/Hops") as Control).visible).is_true()
	assert_str((card.get_node("Body/Lines/Hops/Count") as Label).text).is_equal("×3")
