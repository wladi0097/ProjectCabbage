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
	assert_bool(bar.intersects((view.get_node("%Help") as Control).get_global_rect())).is_false()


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
	assert_str((view.get_node("%PurseCoins") as Label).text).is_equal("$12.3M")
	assert_str((view.get_node("%PurseFindings") as Label).text).is_equal("¶4.5K")
	assert_str((view.get_node("%PurseCabbages") as Label).text).is_equal("880")
	SaveManager.save.coins = 99
	view._process(0.0)
	assert_str((view.get_node("%PurseCoins") as Label).text).is_equal("$99")  # Live.
	var purse := view.get_node("%PurseCoins").get_parent() as Control
	assert_float(purse.get_combined_minimum_size().x).is_less((view.get_node("%Owned") as Control).size.x)


func test_the_slip_at_the_top_shows_the_universe_owned_to_thirty_decimals() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)  # The board opens: Earth alone, the last digit of the tape.
	assert_str((view.get_node("%OwnedLabel") as Label).text).is_equal(
			"UNIVERSE OWNED 0." + "0".repeat(27) + "1%\n= 1 IN 1 NONILLION")
	assert_str(view.owned_text(12.5)).is_equal("UNIVERSE OWNED 12.5%")
	assert_str(view.owned_text(1e-28)).is_equal("UNIVERSE OWNED 0." + "0".repeat(27) + "1%\n= 1 IN 1 NONILLION")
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


func test_a_double_click_on_the_screen_focuses_a_body_in_the_telescopes_own_world() -> void:
	var view := _view(true)
	view.open()
	var world := view.get_node("%World") as SubViewport
	assert_bool(world.physics_object_picking).is_true()
	assert_bool(world.own_world_3d).is_true()
	await await_idle_frame()
	await await_idle_frame()
	var universe := _universe(view)
	var jupiter := universe.get_node("Tiers/System/Jupiter") as Planet
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.double_click = true
	click.position = universe.camera.unproject_position(jupiter.centre())
	click.global_position = click.position
	get_tree().root.push_input(click, true)
	assert_object(universe.focus).is_same(jupiter)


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


func test_survey_to_desk_and_help_are_small_upright_tabs_in_a_row_on_the_bottom_edge() -> void:
	var view := _view(true)
	var tabs: Array[Button] = [view.get_node("%SurveyTab"), view.get_node("%Back"), view.get_node("%Help")]
	for tab in tabs:
		assert_float(tab.rotation).is_equal(0.0)
		assert_float(tab.anchor_top).is_equal(1.0)
		assert_float(tab.anchor_bottom).is_equal(1.0)
		assert_float(tab.offset_bottom).is_equal(0.0)  # Sitting on the bottom edge.
		# Small (about half the old 220 x 48 footprint) but still readable, the icon shrunk to match.
		assert_float(tab.offset_bottom - tab.offset_top).is_equal(34.0)
		assert_float(tab.offset_right - tab.offset_left).is_equal(150.0)
		assert_int(tab.get_theme_font_size("font_size")).is_between(16, 20)
		assert_int(tab.get_theme_constant("icon_max_width")).is_less_equal(20)
		assert_object(tab.get_theme_stylebox("normal")).is_same(tabs[0].get_theme_stylebox("normal"))
		assert_object(tab.get_theme_stylebox("hover")).is_same(tabs[0].get_theme_stylebox("hover"))
		assert_int(tab.get_theme_font_size("font_size")).is_equal(tabs[0].get_theme_font_size("font_size"))
		assert_object(tab.icon).is_not_null()
	# SURVEY, TO DESK, HELP from left to right, one gap apart, the row ending clear of the right edge.
	assert_float(tabs[1].offset_left - tabs[0].offset_right).is_equal(10.0)
	assert_float(tabs[2].offset_left - tabs[1].offset_right).is_equal(10.0)
	assert_float(tabs[2].offset_right).is_equal(-24.0)
	assert_float(tabs[0].offset_left).is_greater_equal(-1920.0 / 2.0)  # The right half: clear of the HEAD OFFICE lower left.


func test_the_help_panel_opens_above_its_tab_and_a_click_elsewhere_closes_it() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	var help := view.get_node("%Help") as Button
	var panel := view.get_node("%HelpPanel") as Control
	assert_bool(help.visible).is_true()  # On the board from the first look.
	assert_float(panel.anchor_bottom).is_equal(1.0)
	assert_float(panel.offset_right).is_equal(help.offset_right)  # Flush with the tab's right side...
	assert_float(panel.offset_bottom).is_less(help.offset_top)  # ...standing above it.
	assert_int(panel.grow_vertical).is_equal(Control.GROW_DIRECTION_BEGIN)
	help.pressed.emit()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = help.get_global_rect().get_center()
	view._input(click)
	assert_bool(panel.visible).is_true()  # A click on the tab is the tab's own (it toggles).
	click.position = Vector2(10.0, 10.0)
	view._input(click)
	assert_bool(panel.visible).is_false()


func test_opening_the_help_panel_is_counted_for_the_operating_manual_memo() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	var opened := SaveManager.save.help_opened
	(view.get_node("%Help") as Button).pressed.emit()
	assert_int(SaveManager.save.help_opened).is_equal(opened + 1)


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


func test_a_selected_body_still_shows_its_hover_info_and_a_drag_hides_it() -> void:
	var view := _view(true)
	view._process(0.0)
	var universe := _universe(view)
	var input := universe.get_node("SurveyInput") as SurveyInput
	var earth := universe.get_node("Tiers/System/Earth") as Planet
	var mars := universe.get_node("Tiers/System/Mars") as Planet
	input.selected = earth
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


func test_the_send_hint_only_shows_on_the_tiers_where_dragging_sends_half() -> void:
	var view := _view(true)
	var tips: Array[String] = []
	for tier in 3:
		_tier_survey(view, tier)
		tips.append(view.survey_tip(_universe(view).board(tier)[0]))
	assert_str(tips[0]).contains(TelescopeView.HINT_SEND)
	assert_str(tips[1]).contains(TelescopeView.HINT_SEND)
	assert_str(tips[2]).not_contains(TelescopeView.HINT_SEND)
	for tip in tips:  # The first drag is taught by the lesson's line, never on the slip.
		assert_str(tip).not_contains(TelescopeView.HINT_DRAG)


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
	assert_bool((view.get_node("%Help") as Button).visible).is_true()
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


func test_the_bottom_line_names_the_wheel_to_look_closer_on_every_tier() -> void:
	var view := _view(true)
	for tier in 3:
		_tier_survey(view, tier)
		assert_str(view.controls_text()).contains("DOUBLE-CLICK A BODY OR TURN THE WHEEL: ZOOM IN / OUT")


func test_the_bottom_line_starts_with_only_the_three_core_controls() -> void:
	var view := _view(true)
	_tier_survey(view, 0)
	view.survey.save.stamped.clear()
	assert_array(TelescopeView.controls(view.survey)).is_equal(TelescopeView.CONTROLS_CORE)
	assert_int(TelescopeView.CONTROLS_CORE.size()).is_equal(3)


func test_send_half_and_cancel_join_with_the_replication_clause_and_redirect_after_the_first_conversion() -> void:
	var view := _view(true)
	var survey := _tier_survey(view, 0)
	survey.save.stamped.clear()
	survey.save.stamped.append(Survey.CARD_REPLICATION)
	assert_array(TelescopeView.controls(survey)).contains([TelescopeView.CONTROLS_CANCEL])
	assert_array(TelescopeView.controls(survey)).not_contains([TelescopeView.CONTROLS_REDIRECT])
	survey.save.bodies_converted = 1
	assert_array(TelescopeView.controls(survey)).contains([TelescopeView.CONTROLS_REDIRECT])


func test_directives_join_the_bottom_line_only_once_the_head_office_is_up() -> void:
	var view := _view(true)
	var survey := _tier_survey(view, 2)
	assert_array(TelescopeView.controls(survey)).not_contains([TelescopeView.CONTROLS_DIRECTIVE])
	survey.save.station_commissioned = true
	assert_array(TelescopeView.controls(survey)).contains([TelescopeView.CONTROLS_DIRECTIVE])


func test_a_new_control_is_introduced_by_its_short_name_one_at_a_time_and_the_help_tab_pulses_while_it_is_new() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	var note := view.get_node("%Note") as Label
	assert_bool(note.visible).is_false()  # The three core controls are never announced.
	view.survey.save.stamped.append(Survey.CARD_REPLICATION)
	view._process(0.1)
	assert_bool(note.visible).is_true()
	assert_str(note.text).is_equal("NEW CONTROL: SHIFT + DRAG · SEE HELP")  # One at a time; the rule itself is in HELP.
	var help := view.get_node("%Help") as Button
	view._process(0.37)
	assert_float(help.modulate.r).is_greater(1.0)  # It pulses brighter...
	assert_float(help.modulate.a).is_equal(1.0)  # ...never fainter: a clickable tab never looks greyed out.
	view._process(TelescopeView.NOTE_TIME)
	assert_str(note.text).is_equal("NEW CONTROL: ESC / RIGHT-CLICK · SEE HELP")  # The second waits for the first.
	view._process(TelescopeView.NOTE_TIME)
	view._process(0.1)
	assert_bool(note.visible).is_false()  # Seen (save.tooltips_seen): never announced again.
	assert_object(help.modulate).is_equal(Color.WHITE)
	assert_bool(view.survey.save.tooltips_seen.has(TelescopeView.CONTROLS_CANCEL)).is_true()


func test_the_board_has_no_controls_line_the_help_tab_carries_the_controls() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	assert_object(view.get_node_or_null("Controls")).is_null()
	assert_object(view.find_child("ControlsText", true, false)).is_null()
	for node in view.find_children("*", "RichTextLabel", true, false):
		assert_str((node as RichTextLabel).text).not_contains(TelescopeView.CONTROLS_CORE[0])
	assert_bool((view.get_node("%Help") as Button).visible).is_true()


## The gesture column of the HELP panel's rows, in order.
func _help_gestures(view: TelescopeView) -> Array:
	return view.get_node("%HelpControls").get_children().map(func(row: Node) -> String: return (row.get_node("Gesture") as Label).text)


## The gestures of the HELP panel's rows marked NEW.
func _help_new_marks(view: TelescopeView) -> Array:
	return view.get_node("%HelpControls").get_children().filter(func(row: Node) -> bool: return (row.get_node("New") as Label).visible) \
			.map(func(row: Node) -> String: return (row.get_node("Gesture") as Label).text)


func test_every_control_has_a_two_column_help_row_a_bold_caps_gesture_and_a_short_sentence() -> void:
	var view := _view(true)
	var survey := _tier_survey(view, 2)
	survey.save.stamped.append(Survey.CARD_ORDERS)
	survey.save.station_commissioned = true
	var keys := TelescopeView.controls(survey)
	keys.append_array([TelescopeView.CONTROLS_REDIRECT, TelescopeView.CONTROLS_ROUTE])  # Other tiers' gestures too.
	for key in keys:
		assert_bool(TelescopeView.CONTROLS_HELP.has(key)).override_failure_message(key).is_true()
		var pair: Array = TelescopeView.CONTROLS_HELP[key]
		assert_str(pair[0]).is_equal(pair[0].to_upper())
		assert_bool(pair[1][0] == pair[1][0].to_upper() and pair[1] != pair[1].to_upper()).is_true()  # Sentence case.
		assert_int(pair[1].length()).is_less_equal(90)


func test_the_help_panel_with_everything_unlocked_fits_a_1080_high_screen_and_reads_at_20_px() -> void:
	var view := _view(true)
	var survey := _tier_survey(view, 2)
	survey.save.stamped.append(Survey.CARD_ORDERS)
	survey.save.station_commissioned = true
	survey.save.tooltips_seen.append_array(PackedStringArray(TelescopeView.LEGEND.keys()))  # Every board row too.
	view.open()
	(view.get_node("%Help") as Button).pressed.emit()
	var panel := view.get_node("%HelpPanel") as Control
	for locale in GameLocales.all():  # German runs longer.
		TranslationServer.set_locale(locale)
		view._process(0.0)
		view._fill_help()
		await await_idle_frame()
		await await_idle_frame()
		assert_float(panel.get_combined_minimum_size().y).override_failure_message("%s: %d px high, %d px fit" % [locale, panel.get_combined_minimum_size().y, 1080.0 + panel.offset_bottom - 24.0]).is_less_equal(1080.0 + panel.offset_bottom - 24.0)  # Above the tabs, clear of the top.
	var row := view.get_node("%HelpControls").get_child(0)
	assert_int((row.get_node("Effect") as Label).get_theme_font_size("font_size")).is_greater_equal(20)
	assert_int((row.get_node("Gesture") as Label).get_theme_font_size("font_size")).is_greater_equal(20)


## User 2026-12-20 ("not properly aligned in other languages"): each ON THE BOARD row's text starts level
## with its chip, however many lines its neighbour in the row runs to; each control's sentence level with
## its gesture.
func test_every_help_row_lines_its_text_up_with_its_chip_in_every_language() -> void:
	var view := _view(true)
	var survey := _tier_survey(view, 2)
	survey.save.stamped.append(Survey.CARD_ORDERS)
	survey.save.station_commissioned = true
	survey.save.tooltips_seen.append_array(PackedStringArray(TelescopeView.LEGEND.keys()))
	view.open()
	(view.get_node("%Help") as Button).pressed.emit()
	var legend := view.get_node("%HelpPanel/Rows/Legend")
	var was := TranslationServer.get_locale()
	var off := ""
	for locale in GameLocales.all():
		TranslationServer.set_locale(locale)
		view._process(0.0)
		view._fill_help()
		await await_idle_frame()
		await await_idle_frame()
		for memo: String in TelescopeView.LEGEND:
			var chip := legend.get_node(TelescopeView.LEGEND[memo][0]) as Control
			var text := legend.get_node(TelescopeView.LEGEND[memo][1]) as Control
			if absf(text.get_global_rect().position.y - chip.get_global_rect().position.y) > 1.0:
				off += "%s %s; " % [locale, memo]
		for row: Node in view.get_node("%HelpControls").get_children():
			var gesture := row.get_node("Gesture") as Control
			if absf((row.get_node("Effect") as Control).get_global_rect().position.y - gesture.get_global_rect().position.y) > 1.0:
				off += "%s %s; " % [locale, (gesture as Label).text]
	TranslationServer.set_locale(was)
	assert_str(off).is_empty()


func test_the_help_panel_lists_every_unlocked_control_and_no_locked_one() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	var help := view.get_node("%HelpPanel") as Control
	assert_bool(help.visible).is_false()
	(view.get_node("%Help") as Button).pressed.emit()
	view._process(0.0)
	assert_bool(help.visible).is_true()
	var gesture := func(key: String) -> String: return TelescopeView.CONTROLS_HELP[key][0]
	assert_array(_help_gestures(view)).is_equal(TelescopeView.CONTROLS_CORE.map(gesture))  # Nothing unlocked yet.
	assert_array(_help_new_marks(view)).is_empty()  # The core is never NEW.
	view.survey.save.stamped.append(Survey.CARD_REPLICATION)
	view.survey.save.bodies_converted = 1
	for i in 3:  # One introduction per memo line.
		view._process(TelescopeView.NOTE_TIME)
	var rows := _help_gestures(view)
	assert_array(rows).contains([gesture.call(TelescopeView.CONTROLS_SHIFT), gesture.call(TelescopeView.CONTROLS_REDIRECT)])
	assert_array(rows).not_contains([gesture.call(TelescopeView.CONTROLS_DIRECTIVE)])
	assert_array(_help_new_marks(view)).is_equal([gesture.call(TelescopeView.CONTROLS_SHIFT),
			gesture.call(TelescopeView.CONTROLS_CANCEL), gesture.call(TelescopeView.CONTROLS_REDIRECT)])
	view._process(600.0)
	assert_array(_help_new_marks(view)).has_size(3)  # NEW until HELP is closed, however long that takes.
	view._input(_esc())
	assert_bool(help.visible).is_false()  # Esc closes it first, the view stays.
	assert_bool(view.visible).is_true()
	view.show_help(true)
	view._process(0.0)
	assert_array(_help_new_marks(view)).is_empty()  # Seen: plain from the next look.


func test_help_explains_the_ring_the_tick_our_count_the_pickets_and_the_number_suffixes() -> void:
	var legend := _view(true).get_node("%HelpPanel/Rows/Legend")
	assert_str((legend.get_node("Progress") as Label).text).contains("ring")
	assert_str((legend.get_node("TickChip/Tick") as Label).text).is_equal("0 ✓")
	assert_str((legend.get_node("Done") as Label).text).contains("A 0 means")
	assert_str((legend.get_node("Headcount") as Label).text).starts_with("Pale green number: your interns on that body")
	assert_str((legend.get_node("Suffixes") as Label).text).contains("K thousand, M million, B billion, T trillion")
	assert_str((legend.get_node("ClearedChip/Tag") as Label).text).is_equal("PICKETS CLEARED")
	var odds := (legend.get_node("Pickets") as Label).text
	assert_str(odds).contains("Even numbers are a coin toss").contains("3×")
	assert_str(odds).not_contains("more interns than that")  # 2.4× still loses one fight in five.


func test_a_click_on_the_tape_line_takes_the_camera_to_the_body_it_names() -> void:
	var view := _galaxy_view()
	var universe := _universe(view)
	var line := view.get_node("%TapeLine") as Label
	assert_int(line.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	assert_bool(view.follow_tape()).is_false()  # Nothing named yet: the camera stays.
	view.survey._tape("8.9K INTERNS WALKED OUT OF PEA-SEUS A TO PICKET SAGITTARADISH A", 33)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	line.gui_input.emit(click)
	assert_object(universe.focus).is_same(universe.board(1)[33])
	universe.select(null)
	view.survey.time += Universe.FLAG_TIME + 1.0
	assert_bool(view.follow_tape()).is_false()  # An old line no longer leads anywhere.
	assert_object(universe.focus).is_null()


func test_the_tape_is_one_line_of_news_and_at_most_one_memo_line_in_every_language() -> void:
	var view := _view(true)
	var tape := view.get_node("%TapeLine") as Label
	var note := view.get_node("%Note") as Label
	for label: Label in [tape, note]:
		assert_int(label.autowrap_mode).is_equal(TextServer.AUTOWRAP_OFF)
		assert_int(label.text_overrun_behavior).is_equal(TextServer.OVERRUN_TRIM_ELLIPSIS)  # Never a second line.
	var width := (view.get_node("%Owned") as Control).custom_minimum_size.x - 36.0  # The paper's margins.
	var all_new := Array(TelescopeView.CONTROLS_HELP.keys()).filter(func(key: String) -> bool: return not TelescopeView.CONTROLS_CORE.has(key))
	for locale in GameLocales.all():
		TranslationServer.set_locale(locale)
		var lines: Array = TelescopeView.NOTES.map(func(memo: String) -> String: return TranslationServer.translate(memo))
		lines.append_array(all_new.map(func(key: String) -> String:  # A new control, by its HELP name.
				return TranslationServer.translate(TelescopeView.CONTROL_TAPE) % TranslationServer.translate(TelescopeView.CONTROLS_HELP[key][0])))
		for line: String in lines:
			var size := note.get_theme_font_size("font_size")
			assert_float(note.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) \
					.override_failure_message(locale + " " + line).is_less_equal(width)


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
	assert_bool(Array(lines).any(func(l: String) -> bool: return l.begins_with("HIRES ") and l.ends_with(" INTERNS/S"))).is_true()
	assert_bool(Array(lines).any(func(l: String) -> bool: return l.begins_with("BUILDING "))).is_false()


func test_a_picketed_body_says_it_is_on_strike_not_its_resistance() -> void:
	var view := _view(true)
	view._process(0.0)
	var mars := _universe(view).get_node("Tiers/System/Mars") as Planet
	view.survey.owner[mars.index] = Survey.UNAFFILIATED
	view.survey.drones[mars.index] = 12.0
	var tip := view.survey_tip(mars)
	assert_str(tip).contains("UNAFFILIATED · ON STRIKE").contains("PICKETS ON SITE 12")
	assert_str(tip).not_contains("ACQUISITION EFFORT")


func test_an_unreachable_target_shows_no_eta() -> void:
	var view := _view(true)
	view._process(0.0)
	var universe := _universe(view)
	(universe.get_node("SurveyInput") as SurveyInput).dragging = universe.get_node("Tiers/System/Earth") as Planet
	assert_str(view.survey_tip(universe.get_node("Tiers/System/Pluto") as Planet)).not_contains("ETA")
	assert_str(view.survey_tip(universe.get_node("Tiers/System/Mars") as Planet)).contains("ETA")


func test_the_slip_names_the_stage_its_bodies_and_what_a_speck_stands_for() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	assert_str((view.get_node("%Stage") as Label).text).is_equal("SYSTEM · 1/13 BODIES · 1 SPECK = 1 INTERN")
	assert_str(view.speck_text(1)).is_equal("1 SPECK = 5 INTERNS")
	assert_str(view.speck_text(2)).is_equal("1 SPECK = 25 INTERNS")
	assert_object(view.get_node_or_null("%Dial")).is_null()  # The tiers file themselves: no dial.


func test_the_universe_slip_drops_the_speck_scale_and_fits_the_paper_on_one_line() -> void:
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
	var text := view.stage_text()
	assert_str(text).not_contains("SPECK")
	var stage := view.get_node("%Stage") as Label
	var width := stage.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, stage.get_theme_font_size("font_size")).x
	assert_float(width).is_less((view.get_node("%Owned") as Control).custom_minimum_size.x - 40.0)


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


## User 2026-12-20: while a drag is under way no hover slip shows; a refusal is the cursor pill's own
## line (in the refused ink), and the send's price sits in the same pill.
func test_no_popup_shows_while_dragging_a_send() -> void:
	var view := _galaxy_view()
	var universe := _universe(view)
	var drag := universe.get_node("SurveyInput") as SurveyInput
	var far := universe.board(1)[35]
	drag.dragging = universe.board(1)[0]
	drag._cursor = universe.camera.unproject_position(far.centre())
	universe.hover(far)
	drag.refusal = Survey.NO_STANDING
	drag.refusal_left = SurveyInput.REFUSAL_TIME
	view._process(0.0)
	assert_str(Hand._lent_tip).is_empty()
	var pill := view.get_node("%CursorPill") as Control
	assert_bool(pill.visible).is_true()
	var text := (pill.get_node("Row/Text") as RichTextLabel).text
	assert_str(text).contains(tr(Survey.NO_STANDING))
	assert_str(text).contains(TelescopeView.REFUSED_INK.to_html(false))
	drag.dragging = null  # Released: the slip may show the refusal again.
	view._process(0.0)
	assert_bool(pill.visible).is_false()
	assert_str(Hand._lent_tip).contains(tr(Survey.NO_STANDING))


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


func _pill_text(view: TelescopeView) -> String:
	return (view.get_node("%CursorPill/Row/Text") as RichTextLabel).text


## User 2026-12-20: a send the company cannot pay reads like a refused desk stamp.
func test_an_unaffordable_send_blinks_red_and_names_what_is_missing() -> void:
	var view := _short_drag(0)
	var drag := view.get_node("%World/Universe/SurveyInput") as SurveyInput
	var short := drag.cursor_missing()
	assert_float(short.coins).is_greater(0.0)
	assert_bool((view.get_node("%CursorPill") as Control).visible).is_true()
	var lit := TelescopeView.missing_text(short, 0.0, true)
	var dark := TelescopeView.missing_text(short, 0.0, false)
	assert_str(lit).contains(tr(TelescopeView.MISSING) % ("$" + Num.big(short.coins)))
	assert_str(lit).contains(UpgradeCard.DENIED_RED.to_html(false))
	assert_str(dark).not_contains(UpgradeCard.DENIED_RED.to_html(false))  # It blinks.
	assert_str(_pill_text(view)).contains("$" + Num.big(short.coins))


func test_an_unaffordable_send_suggests_sending_fewer() -> void:
	var probe := _short_drag(0)
	var drag := probe.get_node("%World/Universe/SurveyInput") as SurveyInput
	var full: float = drag.cursor_bill().coins
	var view := _short_drag(ceili(full * 0.37))  # Between the 35 % and the 40 % send.
	drag = view.get_node("%World/Universe/SurveyInput") as SurveyInput
	assert_float(drag.cursor_affordable()).is_equal_approx(0.35, 0.001)  # Exact: the price is in step.
	assert_str(_pill_text(view)).contains(tr(TelescopeView.SEND_FEWER))
	assert_str(_pill_text(view)).contains(tr(TelescopeView.AFFORDABLE) % 35)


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
	assert_int(view.survey.size()).is_equal(48)
	assert_bool(universe.view_of(null).is_equal_approx(Universe.dollied(universe.home_for(0, false)))).is_true()
	assert_bool((universe.get_node("Tiers/System") as Node3D).visible).is_true()  # Shrinks to a dot first.
	view._refocus.custom_step(TelescopeView.TURN_TIME + TelescopeView.HOLD_TIME)
	view._process(0.0)
	assert_bool((universe.get_node("Tiers/Galaxy") as Node3D).visible).is_true()
	assert_bool((universe.get_node("Tiers/System") as Node3D).visible).is_false()
	assert_bool(universe.camera.transform.is_equal_approx(universe.home_for(1, false))).is_true()
	assert_str((view.get_node("%Stage") as Label).text).starts_with("GALAXY · 1/48 BODIES")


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
	assert_int(loaded.survey.size()).is_equal(48)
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


func test_the_overflow_gesture_joins_the_controls_once_overflow_is_stamped() -> void:
	var view := _galaxy_view()
	assert_str(view.controls_text()).not_contains(TelescopeView.CONTROLS_ROUTE)
	view.survey.save.stamped.append(Survey.CARD_ORDERS)
	assert_str(view.controls_text()).contains(TelescopeView.CONTROLS_ROUTE)


func test_a_works_council_forming_shows_on_the_slip_with_its_countdown() -> void:
	var view := _galaxy_view()
	view.survey.owner[33] = Survey.OURS
	view.survey.walk_from = 33
	view.survey.walk_at = view.survey.time + 6.5
	assert_str(view.stage_text().replace(TelescopeView.NBSP, " ")).ends_with("WORKS COUNCIL FORMING AT PEA-SEUS A · 7 S")
	assert_str(view.stage_text()).contains("PEA-SEUS A" + TelescopeView.NBSP + "·" + TelescopeView.NBSP + "7" + TelescopeView.NBSP + "S")  # Never wraps apart.
	view.survey.walk_at = -1.0
	assert_str(view.stage_text()).not_contains("WORKS COUNCIL")


func test_grievances_older_than_a_minute_show_on_the_slip() -> void:
	var view := _galaxy_view()
	view.survey.owner[2] = Survey.UNAFFILIATED
	view.survey.since[2] = view.survey.time
	assert_str(view.stage_text()).not_contains("GRIEVANCES")
	view.survey.time += Survey.GRIEVANCE_OLD + 1.0
	assert_str(view.stage_text()).ends_with("OUTSTANDING GRIEVANCES: 1")


func test_the_newest_tape_line_shows_under_the_slip_for_four_seconds() -> void:
	var view := _galaxy_view()
	var line := view.get_node("%TapeLine") as Label
	assert_bool(line.visible).is_false()
	view.survey._tape("INCIDENT 4,117: TOWN HALL. LOST.")
	view._process(0.1)
	assert_bool(line.visible).is_true()
	assert_str(line.text).is_equal("INCIDENT 4,117: TOWN HALL. LOST.")
	view._process(TelescopeView.TAPE_TIME)
	assert_bool(line.visible).is_false()
	assert_float(TelescopeView.TAPE_TIME).is_equal(4.0)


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
	assert_str((view.get_node("%Stage") as Label).text).starts_with("UNIVERSE · 1/73 BODIES")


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
	assert_str(loaded.stage_text()).not_contains("DIRECTIVE CHARGE")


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


func test_the_stage_line_shows_the_directive_charge_in_whole_percent_never_rounded_up() -> void:
	var view := _view(true)
	assert_str(view.charge_text(0.645)).is_equal("DIRECTIVE CHARGE 64%")
	assert_str(view.charge_text(0.999)).is_equal("DIRECTIVE CHARGE 99%")
	assert_str(view.charge_text(1.0)).is_equal("DIRECTIVE CHARGE 100%")


func test_the_help_says_a_drag_sends_the_sliders_share_and_shift_sends_half() -> void:
	assert_str(TelescopeView.CONTROLS_HELP[TelescopeView.CONTROLS_CORE[0]][1]).contains("slider")
	assert_str(TelescopeView.CONTROLS_HELP[TelescopeView.CONTROLS_SHIFT][1]).contains("half")
	assert_str(TelescopeView.HINT_SEND).contains("SLIDER")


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


func test_the_won_or_lost_line_waits_until_the_fight_has_played_out() -> void:
	var view := _contested_view(200.0, 40.0)
	var line := view.get_node("%TapeLine") as Label
	view.survey.raid_next = view.survey.time + 0.05
	view._process(0.1)
	var f := _universe(view).fights()[0]
	assert_bool(line.visible and line.text.contains("WON")).is_false()  # The clash is still on screen.
	view.survey.time = f.at + Universe.FIGHT_TIME * 0.9
	view._process(0.0)
	assert_bool(line.visible and line.text.contains("WON")).is_false()
	view.survey.time = f.at + Universe.FIGHT_TIME
	view._process(0.0)
	assert_bool(line.visible).is_true()
	assert_str(line.text).contains("WON")


func test_other_tape_lines_still_show_at_once() -> void:
	var view := _galaxy_view()
	view.survey._tape("60 SECONDS OBSERVED.")
	view._process(0.0)
	assert_str((view.get_node("%TapeLine") as Label).text).is_equal("60 SECONDS OBSERVED.")


func test_each_status_word_is_explained_once_the_first_time_it_shows() -> void:
	var view := _galaxy_view()
	var note := view.get_node("%Note") as Label
	var s := view.survey
	s.owner[1] = Survey.OURS
	assert_str(TelescopeView.status_note(s)).is_empty()
	s.drones[5] = Survey.headcount(s.save, s.r0(5)) + 10.0
	s.owner[5] = Survey.GREY
	assert_bool(s.overstaffed(5)).is_true()
	view._process(0.0)
	assert_bool(note.visible).is_true()
	assert_str(note.text).contains("OVERSTAFFED")
	assert_bool(s.save.tooltips_seen.has(TelescopeView.NOTE_OVERSTAFFED)).is_true()  # Remembered in the save.
	view._process(TelescopeView.NOTE_TIME)
	assert_bool(note.visible).is_false()
	assert_str(TelescopeView.status_note(s)).is_empty()  # Never twice.


func test_employee_of_the_month_and_the_directive_charge_each_have_a_memo() -> void:
	var view := _galaxy_view()
	var s := view.survey
	assert_str(TelescopeView.status_note(s)).is_empty()
	s.save.survey_tree["employee_month"] = 1
	assert_str(TelescopeView.status_note(s)).is_equal(TelescopeView.NOTE_EMPLOYEE)
	for memo: String in TelescopeView.NOTES:
		assert_str(memo).contains("MEMO")
		TranslationServer.set_locale("de")
		var german := TranslationServer.translate(memo)
		TranslationServer.set_locale("en")
		assert_str(german).override_failure_message(memo).is_not_equal(memo)
		assert_str(TranslationServer.translate(memo)).not_contains("DRONE")  # Player text says interns.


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
	view.survey.send(0, mars.index, Survey.SHARE)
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


func test_opening_the_telescope_damps_the_desk_sounds_but_not_the_music() -> void:
	var view := _view()
	view.open()
	view._process(TelescopeView.DAMP_IN / 2.0)
	assert_float(_duck_on("SfxDesk").x).is_equal_approx(Mix.AWAY.x / 2.0, 0.01)  # Easing in.
	view._process(TelescopeView.DAMP_IN / 2.0)
	assert_vector(_duck_on("SfxDesk")).is_equal_approx(_full_duck(), Vector2(0.01, 0.01))
	assert_vector(_duck_on("SfxSpace")).is_equal(Vector2.ZERO)  # The view's own sounds in front,
	assert_vector(_duck_on("Music")).is_equal(Vector2.ZERO)  # and the music goes on as usual.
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
	assert_vector(_duck_on("Music")).is_equal(Vector2.ZERO)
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


## The ON THE BOARD lines HELP shows now (their node names, in order).
func _legend_shown(view: TelescopeView) -> Array:
	view._fill_help()
	return view.get_node("%HelpPanel/Rows/Legend").get_children() \
			.filter(func(n: Node) -> bool: return n is Label and not String(n.name).ends_with("New") and (n as Control).visible) \
			.map(func(n: Node) -> String: return String(n.name))


func test_the_survey_opens_with_only_the_basics_in_help() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	view.show_help(true)
	assert_array(_legend_shown(view)).is_equal(["Ours", "Grey", "Progress", "Headcount"])
	assert_array(_help_gestures(view)).has_size(TelescopeView.CONTROLS_CORE.size())
	assert_bool((view.get_node("%Note") as Label).visible).is_false()  # Nothing to introduce yet.


func test_a_feature_is_explained_once_the_first_time_it_happens() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	var note := view.get_node("%Note") as Label
	view.survey.fleets.append(_flight())  # The first interns in the air.
	view._process(0.1)
	assert_bool(note.visible).is_true()
	assert_str(note.text).is_equal(TelescopeView.NOTE_COMING)
	view.show_help(true)
	assert_array(_legend_shown(view)).contains(["Coming"])  # Its row joins HELP ...
	assert_float((view.get_node("%HelpPanel/Rows/Legend/ComingNew") as Control).modulate.a).is_equal(1.0)  # ... marked NEW.
	view._process(TelescopeView.NOTE_TIME)
	assert_bool(note.visible).is_false()
	assert_str(TelescopeView.status_note(view.survey)).is_empty()  # Never twice, though the flight is still out.


func test_only_one_new_explanation_shows_at_a_time() -> void:
	var view := _view(true)
	view.open()
	view._process(0.0)
	var note := view.get_node("%Note") as Label
	var s := view.survey
	s.save.stamped.append(Survey.CARD_REPLICATION)  # Two gestures ...
	s.save.bodies_converted = 1  # ... a third, and the tick ...
	s.fleets.append(_flight())  # ... and a flight, all at once.
	var shown: Array[String] = []
	for i in 5:
		view._process(TelescopeView.NOTE_TIME)
		shown.append(note.text)
	var control := func(key: String) -> String: return TelescopeView.CONTROL_TAPE % TelescopeView.CONTROLS_HELP[key][0]
	assert_array(shown).contains_exactly([control.call(TelescopeView.CONTROLS_SHIFT), control.call(TelescopeView.CONTROLS_CANCEL),
			control.call(TelescopeView.CONTROLS_REDIRECT), TelescopeView.NOTE_COMING, TelescopeView.NOTE_DONE])
	view._process(TelescopeView.NOTE_TIME)
	assert_bool(note.visible).is_false()  # The queue is empty.


func test_an_old_save_past_the_survey_gets_the_full_help_without_notes() -> void:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_taught = true
	save.survey_tier = 2  # Saved before the survey taught one thing at a time.
	SaveManager.save = save
	var layer: CanvasLayer = auto_free(SCENE.instantiate())
	add_child(layer)
	var view := layer.get_node("View") as TelescopeView
	view.open()
	view._process(0.0)
	view.show_help(true)
	assert_array(TelescopeView.legend_rows(save)).has_size(TelescopeView.LEGEND.size())
	assert_array(_legend_shown(view)).has_size(4 + TelescopeView.LEGEND.size())
	view._process(TelescopeView.NOTE_TIME)
	assert_bool((view.get_node("%Note") as Label).visible).is_false()  # No flood of memos.
	for memo: String in TelescopeView.LEGEND:
		assert_float((view.get_node("%HelpPanel/Rows/Legend/" + TelescopeView.LEGEND[memo][1] + "New") as Control).modulate.a).is_equal(0.0)


func test_a_save_loaded_with_a_body_already_converted_files_the_tick_without_its_memo() -> void:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_taught = true
	save.bodies_converted = 1
	SaveManager.save = save
	var layer: CanvasLayer = auto_free(SCENE.instantiate())
	add_child(layer)
	var view := layer.get_node("View") as TelescopeView
	view._process(0.0)
	assert_array(TelescopeView.legend_rows(save)).contains_exactly([TelescopeView.NOTE_DONE])
	assert_str(TelescopeView.status_note(view.survey)).is_not_equal(TelescopeView.NOTE_DONE)


## Interns in the air from home to body 1, landing long after the test.
func _flight() -> Survey.Fleet:
	var f := Survey.Fleet.new()
	f.target = 1
	f.count = 1.0
	f.arrive = 1e9
	f.path = PackedInt32Array([0, 1])
	return f


func test_the_lesson_hint_waits_while_help_is_open_and_returns_when_it_closes() -> void:
	var view := _view(true, false)  # The first open's Moon lesson.
	view.open()
	view._process(0.0)
	var lesson := view.get_node("%Lesson") as Label
	assert_bool(lesson.visible).is_true()
	view.show_help(true)
	view._process(0.0)
	assert_bool(lesson.visible).is_false()  # Never drawn across the HELP sheet.
	view.show_help(false)
	view._process(0.0)
	assert_bool(lesson.visible).is_true()


func _fight(won: bool, paid := 0, raid := false) -> Survey.Fight:
	var f := Survey.Fight.new()
	f.won = won
	f.paid = paid
	f.raid = raid
	return f


func test_a_lost_clash_plays_the_survey_loss_not_the_farm_war_loss() -> void:
	var view := _view(true)
	assert_str(TelescopeView.fight_result_sound(_fight(false))).is_equal("Lost")
	var lost := (view.get_node("Sounds/Lost") as AudioStreamPlayer).stream as AudioStreamRandomizer
	assert_int(lost.streams_count).is_equal(3)
	for i in lost.streams_count:
		assert_str(lost.get_stream(i).resource_path).contains("survey_lost_")


func test_a_won_fight_that_paid_rings_commendations_and_a_lost_raid_files_the_garrison_taken() -> void:
	assert_str(TelescopeView.fight_extra_sound(_fight(true, 40))).is_equal("Commendations")
	assert_str(TelescopeView.fight_extra_sound(_fight(true, 0))).is_equal("")
	assert_str(TelescopeView.fight_extra_sound(_fight(false, 0, true))).is_equal("Taken")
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
