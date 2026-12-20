extends GdUnitTestSuite

const SHEET := preload("res://entities/telescope/survey_sheet.tscn")
## The most Findings the save can ever hold (the projector's DECAY ARCHIVE tops out at ¶10M).
const FINDINGS_LIMIT_TOP := 10000000


var _real_save: SaveGame
var _locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	SaveManager.save = _real_save
	TranslationServer.set_locale(_locale)


## A save with the DRONE SPECIFICATION card stamped and `findings` to spend.
func _save(findings := 100000000) -> SaveGame:
	var save := SaveGame.new()
	save.stamped = PackedStringArray([DroneSpec.CARD])
	save.findings = findings
	save.findings_limit = findings
	return save


func test_every_boost_point_costs_less_than_the_findings_limit() -> void:
	assert_int(DroneSpec.price_of(1)).is_equal(200000)
	assert_int(DroneSpec.price_of(2)).is_equal(450000)
	var most := DroneSpec.CAP + 2 * DroneSpec.CAP_STEP
	assert_int(most).is_equal(16)
	assert_int(DroneSpec.price_of(most)).is_equal(3950000)
	for n in range(1, most + 1):
		assert_int(DroneSpec.price_of(n)).is_less(FINDINGS_LIMIT_TOP)


func test_buying_a_point_pays_its_findings() -> void:
	var save := _save(500000)
	assert_bool(DroneSpec.buy_point(save)).is_true()
	assert_int(DroneSpec.bought(save)).is_equal(1)
	assert_int(save.findings).is_equal(300000)
	assert_bool(DroneSpec.buy_point(save)).is_false()  # Point 2 costs ¶450K.
	assert_int(DroneSpec.bought(save)).is_equal(1)


func test_boost_points_cannot_exceed_the_cap() -> void:
	var save := _save()
	for i in 20:
		DroneSpec.buy_point(save)
	assert_int(DroneSpec.bought(save)).is_equal(8)
	assert_bool(DroneSpec.can_buy_point(save)).is_false()
	for stat in DroneSpec.STATS:
		while DroneSpec.raise(save, stat):
			pass
	assert_int(DroneSpec.assigned(save)).is_equal(8)  # Every point placed, none conjured.


func test_reallocating_a_point_is_free() -> void:
	var save := _save()
	DroneSpec.buy_point(save)
	DroneSpec.buy_point(save)
	var findings := save.findings
	assert_bool(DroneSpec.raise(save, "speed")).is_true()
	assert_bool(DroneSpec.raise(save, "speed")).is_true()
	assert_bool(DroneSpec.raise(save, "conversion")).is_false()  # Both points are placed.
	assert_bool(DroneSpec.lower(save, "speed")).is_true()
	assert_bool(DroneSpec.raise(save, "conversion")).is_true()
	assert_int(DroneSpec.points_in(save, "speed")).is_equal(1)
	assert_int(DroneSpec.points_in(save, "conversion")).is_equal(1)
	assert_bool(DroneSpec.lower(save, "replication")).is_false()  # Nothing to take back.
	assert_int(save.findings).is_equal(findings)
	assert_int(DroneSpec.bought(save)).is_equal(2)


func test_each_point_in_a_stat_adds_a_quarter_and_shows_in_bodies_per_minute() -> void:
	var save := _save()
	var base := DroneSpec.bodies_per_minute(save)
	DroneSpec.buy_point(save)
	DroneSpec.raise(save, "replication")
	assert_float(Survey.spec_mult(save, "replication")).is_equal_approx(1.25, 0.0001)
	assert_float(DroneSpec.bodies_per_minute(save)).is_greater(base)


func test_in_the_universe_the_readout_shows_the_survey_clash_strength() -> void:
	var save := _save()
	for i in 2:
		DroneSpec.buy_point(save)
	DroneSpec.raise(save, "conversion")
	DroneSpec.raise(save, "speed")
	save.stamped.append(SurveyTree.AGILE_CARD)
	save.survey_tree = {crossfunc = 1, hazard = 1}
	save.spec["combat"] = 1
	save.survey_tier = DroneSpec.UNIVERSE_TIER
	SaveManager.save = save
	var sheet: Node = auto_free(SHEET.instantiate())
	add_child(sheet)
	var panel := sheet.get_node("Side/Spec") as DroneSpec
	panel._process(0.0)
	assert_str((panel.get_node("%ReadoutTitle") as Label).text).is_equal(panel.tr("CLASH STRENGTH"))
	assert_str((panel.get_node("%Readout") as Label).text).is_equal("x%.2f" % (1.25 * 1.25))


func test_the_drone_fact_sheet_shows_before_the_configurator_and_the_configurator_joins_it() -> void:
	var save := _save()
	save.stamped = PackedStringArray()
	save.survey_drones = PackedFloat64Array([12.0, 3.0])
	save.survey_owner = PackedByteArray([Survey.OURS, Survey.GREY])
	save.survey_away = 5.0
	SaveManager.save = save
	var sheet: Node = auto_free(SHEET.instantiate())
	add_child(sheet)
	var panel := sheet.get_node("Side/Spec") as DroneSpec
	panel._process(0.0)
	assert_bool(panel.visible).is_true()
	assert_bool((panel.get_node("%Config") as Control).visible).is_false()
	assert_str((panel.get_node("%Form") as Label).text).is_equal("FORM SV-2 · INTERN FACT SHEET")
	assert_str((panel.get_node("%Drones") as Label).text).is_equal("20")
	assert_str((panel.get_node("%Travel") as Label).text).is_equal("%.1f S" % (1.0 / Survey.SPEED))
	assert_str((panel.get_node("%Orders") as Label).text).is_equal("NOT ISSUED")
	assert_bool(DroneSpec.buy_point(save)).is_false()  # Nothing to buy without the card.
	save.stamped.append(DroneSpec.CARD)
	panel._process(0.0)
	assert_bool((panel.get_node("%Config") as Control).visible).is_true()
	assert_bool((panel.get_node("%Drones") as Label).is_visible_in_tree()).is_true()  # The facts stay on top.
	assert_str((panel.get_node("%Form") as Label).text).is_equal("FORM SV-2 · JOB DESCRIPTION")
	assert_str((panel.get_node("%Points") as Label).text).is_equal("0 / 8")


func test_the_fact_sheet_counts_travel_per_lane_hop_on_the_galaxy() -> void:
	var save := _save()
	save.survey_tier = 1
	assert_float(DroneSpec.travel_seconds(save)).is_equal_approx(Survey.HOP[1] / (Survey.SPEED * 0.5), 1e-9)
	save.survey_tree = {transit = 1}
	assert_float(DroneSpec.travel_seconds(save)).is_equal_approx(Survey.HOP[1] / (Survey.SPEED * 0.5) / 1.5, 1e-9)


func test_the_overflow_switch_shows_with_the_card_and_writes_the_save() -> void:
	var save := _save()
	SaveManager.save = save
	var sheet: Node = auto_free(SHEET.instantiate())
	add_child(sheet)
	var panel := sheet.get_node("Side/Spec") as DroneSpec
	var switch := panel.get_node("%Autopilot") as Control
	var in_force := panel.get_node("%InForce") as Button
	var suspended := panel.get_node("%Suspended") as Button
	panel._process(0.0)
	assert_bool(switch.visible).is_false()
	save.stamped.append(Survey.CARD_ORDERS)
	panel._process(0.0)
	assert_bool(switch.visible).is_true()
	assert_bool(in_force.button_pressed).is_true()  # On from the stamp.
	assert_bool(suspended.button_pressed).is_false()
	suspended.button_pressed = true  # A click on SUSPENDED: the group lets IN FORCE go.
	assert_bool(save.survey_autopilot).is_false()
	assert_bool(Survey.autopilot_on(save)).is_false()
	panel._process(0.0)
	assert_str((panel.get_node("%Orders") as Label).text).is_equal("SUSPENDED")
	assert_bool(in_force.button_pressed).is_false()
	in_force.button_pressed = true
	assert_bool(save.survey_autopilot).is_true()
	assert_bool(suspended.button_pressed).is_false()


func test_nothing_invisible_on_the_sheet_blocks_clicks_on_the_tree() -> void:
	var sheet: Control = auto_free(SHEET.instantiate())
	assert_int((sheet.get_node("Side") as Control).mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	var tree := sheet.get_node("Tree") as Control
	assert_float(tree.anchor_right).is_less_equal((sheet.get_node("Side") as Control).anchor_left)


func test_the_spec_panel_sits_in_the_sheets_free_right_third() -> void:
	var sheet: Node = auto_free(SHEET.instantiate())
	var side := sheet.get_node("Side") as Control
	assert_object(sheet.get_node("Side/Spec")).is_not_null()
	assert_float(side.anchor_left).is_greater_equal(SurveyTree.SIDE_SHARE)  # The tree's share once the panel is open.


func test_on_a_small_screen_the_spec_and_silence_panels_stack_without_overlapping() -> void:
	SaveManager.save = _save()
	SaveManager.save.stamped.append(SurveyTree.SILENCE_CARD)
	SaveManager.save.stamped.append(Survey.CARD_ORDERS)  # The tallest panel: the switch on show too.
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = Vector2i(1920, 1032)  # 1152 × 648 stretches the 1920 × 1080 canvas (canvas_items), minus the tab row.
	add_child(screen)
	var sheet: Control = SHEET.instantiate()
	screen.add_child(sheet)
	var spec := sheet.get_node("Side/Spec") as Control
	var silence := sheet.get_node("Side/Silence") as Control
	for locale: String in TranslationServer.get_loaded_locales():  # The longest language must fit too.
		TranslationServer.set_locale(locale)
		await await_idle_frame()
		assert_bool(spec.visible and silence.visible).is_true()
		await await_idle_frame()
		assert_bool(spec.get_global_rect().intersects(silence.get_global_rect())).override_failure_message(locale).is_false()
		assert_float(silence.get_global_rect().end.y).override_failure_message(locale).is_less_equal(1032.0 - 24.0)  # Inside the Side column, clear of the screen edge.


func test_bodies_per_minute_steps_each_target_six_times_on_the_system_and_ten_times_on_the_galaxy() -> void:
	var save := _save()
	var build := Survey.BUILD * Survey.build_mult(save) * Survey.spec_mult(save, "replication")
	for at: Array in [[0, 6.0], [1, 10.0]]:
		save.survey_tier = at[0]
		var flight := Survey.HOP[1] / Survey.flight_speed(save, at[0])
		var capture := sqrt(2.0 * at[1] / (Survey.conversion_rate(save) * build))
		assert_float(DroneSpec.bodies_per_minute(save)).is_equal_approx(60.0 / (capture + flight), 1e-9)


func test_the_pips_fill_the_row_for_the_cap_in_force() -> void:
	var save := _save()
	assert_float(DroneSpec.pip_cell(240.0, save)).is_equal(240.0 / DroneSpec.CAP)
	save.survey_tree = {raise_cap = 2}
	assert_float(DroneSpec.pip_cell(240.0, save)).is_equal(240.0 / (DroneSpec.CAP + 2 * DroneSpec.CAP_STEP))


func test_assertiveness_is_a_fourth_stat_row_taking_points_like_the_others() -> void:
	var save := _save()
	SaveManager.save = save
	var sheet: Node = auto_free(SHEET.instantiate())
	add_child(sheet)
	var panel := sheet.get_node("Side/Spec") as DroneSpec
	assert_array(DroneSpec.STATS).contains(["combat"])
	assert_str((panel._row("combat").get_node("Head/Name") as Label).text).is_equal("ASSERTIVENESS")
	DroneSpec.buy_point(save)
	assert_bool(DroneSpec.raise(save, "combat")).is_true()
	assert_int(Survey.spec_points(save, "combat")).is_equal(1)
	assert_int(DroneSpec.assigned(save)).is_equal(1)
	assert_bool(DroneSpec.raise(save, "speed")).is_false()  # The point is spent on it.
	assert_bool(DroneSpec.lower(save, "combat")).is_true()


func test_hovering_plus_previews_the_stat_and_what_it_drives_by_the_real_rules_and_changes_nothing() -> void:
	var save := _save()
	DroneSpec.buy_point(save)
	var travel := Num.fixed(DroneSpec.travel_seconds(save), 1)
	var spec := save.spec
	var tip := DroneSpec.preview(save, "speed", 1)
	assert_object(save.spec).is_same(spec)  # Worked out on a copy: nothing moved.
	DroneSpec.raise(save, "speed")
	assert_str(tip).is_equal("SPEED +0%% → +25%%\nTRAVEL, ACROSS THE CHART %s S → %s S" % [travel, Num.fixed(DroneSpec.travel_seconds(save), 1)])
	assert_str(DroneSpec.preview(save, "speed", 1)).is_empty()  # No point left to assign.


func test_hovering_minus_on_assertiveness_previews_the_clash_strength_by_the_real_rule() -> void:
	var save := _save()
	DroneSpec.buy_point(save)
	DroneSpec.raise(save, "combat")
	var now := Survey.strength(save)
	var tip := DroneSpec.preview(save, "combat", -1)
	DroneSpec.lower(save, "combat")
	assert_str(tip).is_equal("ASSERTIVENESS +10%% → +0%%\nCLASH STRENGTH x%s → x%s" % [Num.fixed(now, 2), Num.fixed(Survey.strength(save), 2)])
	assert_str(DroneSpec.preview(save, "combat", -1)).is_empty()  # Nothing to take back.


func test_hovering_the_overflow_switch_previews_it_before_and_after() -> void:
	var save := _save()
	save.stamped.append(Survey.CARD_ORDERS)
	save.survey_autopilot = true
	var running := DroneSpec.orders_text(save)
	assert_str(DroneSpec.orders_preview(save, false)).is_equal("OVERFLOW %s → SUSPENDED" % running)
	assert_bool(save.survey_autopilot).is_true()  # A preview only.
	assert_str(DroneSpec.orders_preview(save, true)).is_empty()  # Already in force.


func test_the_panel_is_titled_boost() -> void:
	SaveManager.save = _save()
	var sheet: Node = auto_free(SHEET.instantiate())
	add_child(sheet)
	var panel := sheet.get_node("Side/Spec") as DroneSpec
	assert_str((panel.get_node("Rows/Config/Boost/Title") as Label).text).is_equal("BOOST")


func test_assertiveness_shows_its_real_strength_per_point() -> void:
	var save := _save()
	save.spec = {combat = 1}
	assert_str(DroneSpec.bonus_text(save, "combat")).is_equal("+10%")  # Survey.combat_point, not POINT.
	save.stamped.append(SurveyTree.AGILE_CARD)
	assert_str(DroneSpec.bonus_text(save, "combat")).is_equal("+15%")
	save.survey_tree = {crossfunc = 1}
	save.spec = {combat = 2}
	assert_str(DroneSpec.bonus_text(save, "combat")).is_equal("+50%")
	assert_float(Survey.strength(save)).is_equal_approx(1.5, 1e-9)  # What the row says is what fights.


func test_the_tempo_stats_show_a_quarter_a_point() -> void:
	var save := _save()
	save.spec = {speed = 2, replication = 1}
	assert_str(DroneSpec.bonus_text(save, "speed")).is_equal("+50%")
	assert_str(DroneSpec.bonus_text(save, "replication")).is_equal("+25%")
	assert_str(DroneSpec.bonus_text(save, "conversion")).is_equal("+0%")


func test_the_overflow_facts_count_the_routes_drawn_and_the_reserve_kept() -> void:
	var save := _save()
	assert_str(DroneSpec.orders_text(save)).is_equal("NOT ISSUED")
	save.stamped.append(Survey.CARD_ORDERS)
	save.survey_owner = PackedByteArray([Survey.OURS, Survey.OURS, Survey.GREY])
	save.survey_standing = PackedInt32Array([1, 2, 0])  # The grey body's route does not count.
	assert_str(DroneSpec.orders_text(save)).is_equal("ROUTES: 2 · RESERVE 80%")
	save.survey_tree["reserve"] = 5
	assert_str(DroneSpec.orders_text(save)).is_equal("ROUTES: 2 · RESERVE 10%")
	save.survey_autopilot = false
	assert_str(DroneSpec.orders_text(save)).is_equal("SUSPENDED")


func test_an_old_saves_standing_orders_points_come_back_unassigned() -> void:
	var save := _save()
	save.spec = {orders = 3, speed = 1}
	assert_array(DroneSpec.STATS).not_contains(["orders"])
	assert_int(DroneSpec.assigned(save)).is_equal(1)


func test_each_stat_row_says_in_a_line_what_it_does() -> void:
	SaveManager.save = _save()
	var sheet: Node = auto_free(SHEET.instantiate())
	add_child(sheet)
	var panel := sheet.get_node("Side/Spec") as DroneSpec
	for stat in DroneSpec.STATS:
		var line := panel._row(stat).get_node("Head/Desc") as Label
		assert_str(line.text).override_failure_message(stat).is_not_empty()


func test_the_panel_says_points_speed_up_walkouts_from_the_second() -> void:
	SaveManager.save = _save()
	var sheet: Node = auto_free(SHEET.instantiate())
	add_child(sheet)
	var panel := sheet.get_node("Side/Spec") as DroneSpec
	assert_str((panel.get_node("Rows/Config/Note") as Label).text).contains("walkouts").contains("point 2")
	assert_int(Survey.DRIFT_POINTS).is_equal(2)  # The note's "point 2" is the rule's.


func test_the_boost_pips_are_grey_not_research_cyan() -> void:
	assert_float(DroneSpec.PIP_FILL.s).is_less(0.15)
	assert_float(DroneSpec.PIP_INK.s).is_less(0.15)
	var scene := load("res://entities/telescope/drone_spec_panel.tscn") as PackedScene
	var panel: Node = auto_free(scene.instantiate())
	var on := (panel.get_node("%InForce") as Button).get_theme_stylebox("pressed") as StyleBoxFlat
	assert_bool(DroneSpec.PIP_FILL.is_equal_approx(on.bg_color)).is_true()  # The grey of the OVERFLOW switch.


func test_the_job_description_shows_the_commendations_on_hand() -> void:
	var save := _save()
	save.commendations = 1250
	SaveManager.save = save
	var sheet: Node = auto_free(SHEET.instantiate())
	add_child(sheet)
	var panel := sheet.get_node("Side/Spec") as DroneSpec
	panel._process(0.0)
	var shown := panel.get_node("%Commendations") as Label
	assert_str(shown.text).is_equal(Num.text(1250))
	assert_str(UpgradeTree.price_tag("commendations", save.commendations)).contains(shown.text)  # The ON HAND figure.
	save.commendations += 3  # Live: the next frame shows the new amount.
	panel._process(0.0)
	assert_str(shown.text).is_equal(Num.text(1253))


func test_a_click_on_a_greyed_out_buy_gets_the_shared_refusal() -> void:
	SaveManager.save = _save(0)
	var sheet: Node = auto_free(SHEET.instantiate())
	add_child(sheet)
	var panel := sheet.get_node("Side/Spec") as DroneSpec
	panel._process(0.0)
	var buy := panel.get_node("%Buy") as Button
	assert_bool(buy.disabled).is_true()
	UiFeel.get_node("Denied").stop()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	buy.gui_input.emit(click)
	assert_bool(UiFeel.get_node("Denied").playing).is_true()
	UiFeel.finish(buy)


func test_buying_a_boost_point_stamps_it_approved_and_a_refused_buy_stays_silent() -> void:
	SaveManager.save = _save(500000)
	var sheet: Node = auto_free(SHEET.instantiate())
	add_child(sheet)
	var panel := sheet.get_node("Side/Spec") as DroneSpec
	var bought := panel.get_node("Bought") as AudioStreamPlayer
	panel._on_buy()
	assert_bool(bought.playing).is_true()
	bought.stop()
	panel._on_buy()  # Point 2 costs ¶450K: refused.
	assert_bool(bought.playing).is_false()
