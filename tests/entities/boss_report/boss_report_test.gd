extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")

const Report := preload("res://entities/boss_report/boss_report.gd")
const Events := preload("res://globalScripts/game_events.gd")

var _locale: String


func before_test() -> void:
	_locale = TranslationServer.get_locale()


func after_test() -> void:
	TranslationServer.set_locale(_locale)
	ProjectSettings.set_setting("game/demo", false)
	Events.Demo.extra = false


func test_a_new_game_opens_with_the_welcome_report_alone() -> void:
	assert_array(Report.due(SaveGame.new())).is_equal(["welcome"])


func test_a_filed_report_never_comes_again() -> void:
	var save := SaveGame.new()
	save.reports.append("welcome")
	assert_array(Report.due(save)).is_empty()
	save.buy_unlocked = true
	save.reports.append("pack_pressure")
	assert_array(Report.due(save)).is_empty()


func test_a_report_comes_for_each_started_event_in_event_order_after_the_welcome() -> void:
	var save := SaveGame.new()
	save.supply_warning = true
	save.supply_shock = true
	save.stamped.append("family_farm")
	save.buy_unlocked = true
	save.slate_unlocked = true
	assert_array(Report.due(save)).is_equal(["welcome", "mood_drift", "pack_pressure", "supply_warning", "supply_shock", "supply_squeeze"])


func test_the_supply_shock_report_comes_with_the_shock_and_the_squeeze_report_with_the_farm() -> void:
	var save := SaveGame.new()
	save.reports.append("welcome")
	save.supply_warning = true
	assert_array(Report.due(save)).is_equal(["supply_warning"])
	save.reports.append("supply_warning")
	save.supply_shock = true
	assert_array(Report.due(save)).is_equal(["supply_shock"])
	save.reports.append("supply_shock")
	save.stamped.append("family_farm")
	assert_array(Report.due(save)).is_equal(["supply_squeeze"])


func test_every_event_has_a_report_with_a_headline_and_a_body() -> void:
	for id: String in Events.EVENTS:
		var report := Report.report(id)
		assert_str(report.re).is_not_empty()
		assert_str(report.body).is_not_empty()


func test_no_report_carries_a_stamp() -> void:
	for id: String in ["welcome", "demo_end", "transfer"] + Events.EVENTS.keys():
		assert_bool(Report.report(id).has("stamp")).is_false()


func test_the_demo_end_report_has_buttons_instead_of_a_signature() -> void:
	assert_bool(Report.report("demo_end").get("buttons", false)).is_true()
	assert_bool(Report.report("transfer").get("buttons", false)).is_true()
	assert_bool(Report.report("welcome").get("buttons", false)).is_false()


func test_ink_is_the_length_of_the_stroke() -> void:
	assert_float(Report.ink_of(PackedVector2Array([Vector2(0, 0), Vector2(3, 4), Vector2(3, 10)]))).is_equal_approx(11.0, 0.0001)
	assert_float(Report.ink_of(PackedVector2Array([Vector2(5, 5)]))).is_equal(0.0)


func test_one_stroke_across_the_signature_field_is_enough_ink_to_sign() -> void:
	assert_float(Report.SIGN_BOX.grow(-4.0).size.x).is_greater(Report.SIGN_INK)


func test_the_ok_and_wishlist_buttons_lie_clear_of_the_signature_field_and_each_other() -> void:
	assert_bool(Report.OK_BOX.intersects(Report.SIGN_BOX)).is_false()
	assert_float(Report.OK_BOX.position.y).is_greater_equal(Report.BUTTONS_Y)
	assert_bool(Rect2(Vector2.ZERO, Report.SIZE).encloses(Report.OK_BOX)).is_true()
	assert_bool(Rect2(Vector2.ZERO, Report.SIZE).encloses(Report.SIGN_BOX)).is_true()


func test_every_report_text_fits_its_paper_in_every_language() -> void:
	var ids: Array = ["transfer", "closing", "welcome", "demo_end"] + Events.EVENTS.keys()
	for lang in GameLocales.all():
		TranslationServer.set_locale(lang)
		for id: String in ids:
			var fit := Report.layout(Report.report(id))
			assert_bool(fit.fits).override_failure_message("%s report '%s' overflows: %s" % [lang, id, fit]).is_true()
			assert_int(fit.body).is_greater_equal(Report.BODY_MIN)


func test_a_farm_bought_before_the_shock_gets_the_squeeze_report_only_with_the_shock() -> void:
	var save := SaveGame.new()
	save.reports = PackedStringArray(["welcome", "supply_warning"])
	save.supply_warning = true
	save.stamped.append("family_farm")
	assert_array(Report.due(save)).is_empty()
	save.supply_shock = true
	assert_array(Report.due(save)).is_equal(["supply_shock", "supply_squeeze"])


func test_a_report_held_back_comes_up_only_when_the_hold_has_run_out() -> void:
	var real := SaveManager.save
	SaveManager.save = SaveGame.new()  # The welcome is due.
	var boss: Report = auto_free(load("res://entities/boss_report/boss_report.tscn").instantiate())
	add_child(boss)
	Report.hold = 1.0
	boss._process(0.6)
	assert_bool(Report.up).is_false()
	boss._process(0.6)
	assert_bool(Report.up).is_true()
	SaveManager.save = real
	Report.up = false


func test_the_demos_end_waits_until_the_probation_complete_memo_has_been_shown() -> void:
	var real := SaveManager.save
	var save := SaveGame.new()
	save.reports = PackedStringArray(["welcome"])
	save.stamped.append("family_farm")
	save.milestones.append("demo_complete")
	SaveManager.save = save
	ProjectSettings.set_setting("game/demo", true)
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	var boss: Report = auto_free(load("res://entities/boss_report/boss_report.tscn").instantiate())
	boss.memo = memo
	add_child(boss)
	memo.post(Report.Memo.DEMO_COMPLETE)
	boss._process(0.6)
	assert_bool(Report.up).is_false()  # The memo's paper first: DONE on the end quits the demo.
	memo._queue.clear()
	boss._process(0.6)
	ProjectSettings.set_setting("game/demo", false)
	SaveManager.save = real
	assert_bool(Report.up).is_true()
	Report.up = false


func test_the_new_game_after_the_ending_opens_with_the_closing_paper_then_the_welcome() -> void:
	var save := SaveGame.new()
	save.closing_paper = true
	assert_array(Report.due(save)).is_equal(["closing", "welcome"])
	assert_str(Report.report("closing").re).is_equal(Report.CLOSING.re)


func test_the_closing_paper_shows_once() -> void:
	var save := SaveGame.new()
	save.closing_paper = true
	save.reports.append("closing")
	assert_array(Report.due(save)).is_equal(["welcome"])


func test_a_game_not_started_by_the_ending_never_gets_the_closing_paper() -> void:
	assert_bool(Report.due(SaveGame.new()).has("closing")).is_false()


# ---- Chapter 4, THE SURVEY ----

## A SYSTEM board just after the launch: Earth ours, the other twelve bodies grey (Survey's order).
func _system_board() -> SaveGame:
	var save := SaveGame.new()
	save.reports.append_array(["welcome", "survey_open"])  # The survey's instructions signed at the launch.
	save.rocket_launched = true
	save.survey_owner = PackedByteArray([Survey.OURS, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	return save


func test_the_moon_report_comes_once_the_moon_is_ours() -> void:
	var save := _system_board()
	assert_array(Report.due(save)).is_empty()
	save.survey_owner[1] = Survey.OURS
	assert_array(Report.due(save)).is_equal(["moon_acquired"])


func test_the_sun_report_comes_once_the_sun_is_ours() -> void:
	var save := _system_board()
	save.reports.append("moon_acquired")
	save.survey_owner[1] = Survey.OURS
	save.survey_owner[11] = Survey.OURS  # Jupiter is not the Sun.
	assert_array(Report.due(save)).is_empty()
	save.survey_owner[12] = Survey.OURS
	assert_array(Report.due(save)).is_equal(["sun_asset"])


func test_the_galaxy_opens_without_a_paper_of_its_own() -> void:
	var save := _system_board()
	save.survey_owner.fill(Survey.OURS)
	save.reports.append_array(["moon_acquired", "sun_asset"])
	save.survey_tier = 1
	assert_array(Report.due(save)).is_empty()


func test_a_galaxy_board_still_counts_the_moon_and_the_sun_as_ours() -> void:
	var save := SaveGame.new()
	save.reports.append("welcome")
	save.survey_tier = 1
	save.survey_owner = PackedByteArray([Survey.OURS, 0, 0])  # The next tier's bodies, not SYSTEM's.
	assert_array(Report.due(save)).is_equal(["moon_acquired", "sun_asset"])


## A GALAXY board whose papers are all signed.
func _galaxy_signed() -> SaveGame:
	var save := SaveGame.new()
	save.reports.append_array(["welcome", "moon_acquired", "sun_asset", "galaxy_open"])
	save.survey_tier = 1
	return save


func test_the_competing_claims_note_comes_with_the_first_works_council_before_any_walkout() -> void:
	var save := _galaxy_signed()
	assert_array(Report.due(save)).is_empty()
	save.survey_walk_at = 12.0  # WORKS COUNCIL FORMING: announced, nobody has walked yet.
	assert_array(Report.due(save)).is_equal(["first_opposition"])
	assert_str(Report.report("first_opposition").body).contains("Outnumber").contains("HAZARD PAY")


func test_the_competing_claims_note_says_where_hazard_pay_appears_and_how_odds_scale() -> void:
	var body: String = Report.report("first_opposition").body
	assert_str(body).contains("under HUMAN RESOURCES on the SURVEY sheet").not_contains("FILE THE INCIDENTS")  # A retired card.
	assert_str(body).contains("coin toss")
	assert_str(body).not_contains("Take them back")  # The held bodies were never ours.


func test_the_operating_instructions_teach_only_the_basics_and_point_to_the_help_tab() -> void:
	var body: String = Report.report("survey_open").body
	assert_str(body).contains("grey").contains("slider").contains("uses them up").contains("HELP tab")
	assert_int(body.split(". ").size()).is_less_equal(3)  # Two short sentences and the pointer to HELP: the rest comes one at a time.
	assert_str(body).not_contains("bottom of the lens").not_contains("Shift").not_contains("wheel")
	assert_str(body).not_contains("converted body builds")  # Only SELF-REPLICATION CLAUSE makes bodies hire.


func test_the_competing_claims_note_also_comes_for_a_save_already_past_the_first_walkout() -> void:
	var save := _galaxy_signed()
	save.walkouts = 1
	assert_array(Report.due(save)).is_equal(["first_opposition"])


func test_the_competing_claims_note_comes_only_once() -> void:
	var save := _galaxy_signed()
	save.walkouts = 3
	save.reports.append("first_opposition")
	assert_array(Report.due(save)).is_empty()


func test_no_chapter_start_brings_the_competing_claims_note_back() -> void:
	for path: String in ChapterSelect.STARTS.slice(1):  # The first is a new game, no file.
		var save := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
		assert_bool(Report.due(save).has("first_opposition")).override_failure_message(path).is_false()


func test_the_universe_and_head_office_reports_come_when_the_galaxy_files_itself() -> void:
	var save := _galaxy_signed()
	assert_array(Report.due(save)).is_empty()
	save.survey_tier = 2
	assert_array(Report.due(save)).is_equal(["universe_open"])  # No station yet: no Head Office paper.
	save.station_commissioned = true  # Commissioned with the turn, or once THE STALK lands after it.
	assert_array(Report.due(save)).is_equal(["universe_open", "head_office_operational"])
	assert_str(Report.report("head_office_operational").re).is_equal("THE HEAD OFFICE IS OPERATIONAL")
	assert_str(Report.report("head_office_operational").body).contains("The Head Office reports to no one.")


func test_the_one_percent_report_comes_once_a_percent_of_the_universe_is_cabbage() -> void:
	var save := _galaxy_signed()
	save.survey_tier = 2
	save.reports.append_array(["universe_open", "head_office_operational"])
	save.universe_owned = 0.5
	assert_array(Report.due(save)).is_empty()
	save.universe_owned = 1.0
	assert_array(Report.due(save)).is_equal(["one_percent"])
	assert_str(Report.report("one_percent").body).contains("One percent of everything is cabbage.")


func test_the_one_percent_report_is_never_posted_once_the_survey_is_done() -> void:
	var save := _galaxy_signed()
	save.survey_tier = 2
	save.reports.append_array(["universe_open", "head_office_operational"])
	save.universe_owned = 100.0
	save.survey_done = true
	assert_array(Report.due(save)).is_empty()


func test_a_stale_report_up_and_unsigned_leaves_but_a_signed_one_stays() -> void:
	var none: Array[String] = []
	assert_bool(Report.stale("one_percent", none, true, -1.0)).is_true()
	assert_bool(Report.stale("one_percent", none, false, -1.0)).is_false()  # Ink on it: let the player finish.
	assert_bool(Report.stale("one_percent", ["one_percent"] as Array[String], true, -1.0)).is_false()
	assert_bool(Report.stale("", none, true, -1.0)).is_false()


func test_a_queued_report_gone_stale_is_dropped_before_it_comes_up() -> void:
	var real := SaveManager.save
	var save := _galaxy_signed()
	save.survey_tier = 2
	save.reports.append_array(["universe_open", "head_office_operational", "welcome"])
	save.universe_owned = 1.0
	SaveManager.save = save
	var boss: Report = auto_free(load("res://entities/boss_report/boss_report.tscn").instantiate())
	add_child(boss)
	Report.hold = 5.0  # Queued, not up yet.
	boss._process(0.6)
	assert_array(boss._queue).is_equal(["one_percent"])
	save.survey_done = true
	boss._process(0.6)
	assert_array(boss._queue).is_empty()
	SaveManager.save = real
	Report.hold = 0.0
	Report.up = false


func test_over_the_survey_the_report_docks_in_the_bottom_right_corner_inside_the_screen() -> void:
	var view := Vector2(1920, 1080)
	assert_vector(Report.rest_at(view, false)).is_equal(view * 0.5)
	var rest := Report.rest_at(view, true)
	var rect := Rect2(rest - Report.SIZE * Report.DOCK_ZOOM * 0.5, Report.SIZE * Report.DOCK_ZOOM)
	assert_bool(Rect2(Vector2.ZERO, view).encloses(rect)).is_true()
	assert_float(rect.position.x).is_greater(view.x * 0.5)  # Clear of the board's middle.
	assert_float(rect.position.y).is_greater(view.y * 0.4)


func test_the_survey_instructions_show_centred_and_big_even_over_the_open_survey() -> void:
	assert_bool(Report.docks("survey_open")).is_false()
	var view := Vector2(1920, 1080)
	assert_vector(Report.rest_at(view, Report.docks("survey_open"))).is_equal(view * 0.5)
	assert_bool(Report.docks("progress_required")).is_true()  # A paper that is no milestone still docks in the corner.


func test_the_chapter_4_milestone_papers_show_centred_over_the_open_survey() -> void:
	for id: String in ["moon_acquired", "sun_asset", "first_opposition", "universe_open", "head_office_operational", "one_percent"]:
		assert_bool(Report.docks(id)).override_failure_message(id).is_false()


func test_the_pen_scratches_only_while_it_moves_on_the_paper() -> void:
	assert_bool(Report.scratches(true, 0.0)).is_true()
	assert_bool(Report.scratches(true, Report.PEN_STILL * 2.0)).is_false()  # Held still.
	assert_bool(Report.scratches(false, 0.0)).is_false()  # Lifted.


func test_signing_a_report_plays_the_pen_and_lifting_it_stops_the_sound() -> void:
	var boss: Report = auto_free(load("res://entities/boss_report/boss_report.tscn").instantiate())
	add_child(boss)
	var pen := boss.get_node("Pen") as AudioStreamPlayer
	boss._scratch(true)
	assert_bool(pen.playing).is_true()
	boss._scratch(false)
	assert_bool(pen.playing).is_false()
	Report.up = false  # Static: a report left "up" would excuse misses in later suites.


## The demo's end paper up (Demo.over, its memo shown), with no memo layer in the way.
func _demo_end_up() -> Report:
	var save := SaveGame.new()
	save.reports = PackedStringArray(["welcome"])
	save.stamped.append("family_farm")
	save.milestones.append("demo_complete")
	SaveManager.save = save
	ProjectSettings.set_setting("game/demo", true)
	var boss: Report = auto_free(load("res://entities/boss_report/boss_report.tscn").instantiate())
	add_child(boss)
	boss._process(0.6)
	return boss


func test_the_end_papers_buttons_light_up_and_click_like_every_other_button() -> void:
	var real := SaveManager.save
	var boss := _demo_end_up()
	await get_tree().process_frame
	for id in ["Wish", "More", "Done"]:
		var button := boss.get_node("Paper/Buttons/" + id) as Button
		assert_bool(button.is_visible_in_tree()).override_failure_message(id + " shows").is_true()
		assert_bool(UiFeel.hooked(button)).override_failure_message(id + " has the feel").is_true()
		button.mouse_entered.emit()
		UiFeel.finish(button)
		assert_that(button.self_modulate).override_failure_message(id + " lit").is_equal(UiFeel.HOVER_LIGHT)
		assert_object(button.get_theme_stylebox("hover")).override_failure_message(id + " hover style") \
				.is_not_same(button.get_theme_stylebox("normal"))
		button.mouse_exited.emit()
	SaveManager.save = real
	Report.up = false


func test_little_more_please_files_the_end_paper_and_the_demo_plays_on() -> void:
	var real := SaveManager.save
	var boss := _demo_end_up()
	var save := SaveManager.save
	assert_bool(Report.up).is_true()
	(boss.get_node("Paper/Buttons/More") as Button).pressed.emit()
	assert_bool(Events.Demo.over(save)).is_false()
	assert_array(Report.due(save)).not_contains(["demo_end"])
	for i in 4:
		boss._process(Report.FLY_TIME / 2.0)
	assert_bool(Report.up).override_failure_message("filed, the desk free again").is_false()
	boss._process(0.6)
	assert_bool(Report.up).override_failure_message("never comes straight back").is_false()
	SaveManager.save = real


func test_little_more_please_keeps_the_demo_going_even_after_chapter_1s_last_form() -> void:
	var save := SaveGame.new()
	save.stamped.append("family_farm")
	ProjectSettings.set_setting("game/demo", true)
	Events.Demo.extra = true
	assert_bool(Events.Demo.over(save)).is_false()
	for card: Dictionary in UpgradeDesk.CARDS:
		if not UpgradeDesk.needs_farm(card) and not save.stamped.has(card.id):
			save.stamped.append(card.id)  # Every form the demo deals.
	assert_bool(Events.Demo.over(save)).is_false()
	Events.Demo.extra = false
	assert_bool(Events.Demo.over(save)).is_true()
	assert_str(SaveGame.DESK_CARD).is_equal(UpgradeDesk.FARM_CARD)


func test_the_end_and_transfer_papers_button_labels_fit_their_buttons_in_every_language() -> void:
	var boss: Report = auto_free(load("res://entities/boss_report/boss_report.tscn").instantiate())
	add_child(boss)
	for locale in GameLocales.all():
		TranslationServer.set_locale(locale)
		for id in ["Buttons/Wish", "Buttons/More", "Buttons/Done", "Transfer/TransferFile", "Transfer/NewFile"]:
			var button := boss.get_node("Paper/" + id) as Button
			var font := button.get_theme_font("font")
			var size := button.get_theme_font_size("font_size")
			var text := TranslationServer.translate(button.text)
			var box := button.size - Vector2(8, 4)
			var used := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, box.x, size) \
					if button.autowrap_mode != TextServer.AUTOWRAP_OFF else font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
			assert_bool(used.x <= box.x and used.y <= box.y) \
					.override_failure_message("%s %s: %s needs %s in %s" % [locale, id, text, used, box]).is_true()


func test_a_full_game_started_beside_a_demo_save_asks_about_the_transfer_before_anything_else() -> void:
	var save := SaveGame.new()
	assert_array(Report.due(save)).not_contains(["transfer"])
	save.demo_transfer = true
	save.closing_paper = true
	assert_array(Report.due(save).slice(0, 3)).contains_exactly(["transfer", "closing", "welcome"])


## The full game's transfer paper up (SaveGame.demo_transfer on a new save).
func _transfer_up() -> Report:
	var save := SaveGame.new()
	save.demo_transfer = true
	SaveManager.save = save
	ProjectSettings.set_setting("game/demo", false)
	var boss: Report = auto_free(load("res://entities/boss_report/boss_report.tscn").instantiate())
	add_child(boss)
	boss._process(0.6)
	return boss


func test_the_transfer_paper_offers_transfer_file_and_open_new_file_and_no_signature() -> void:
	var real := SaveManager.save
	var boss := _transfer_up()
	assert_bool(Report.up).is_true()
	assert_bool((boss.get_node("Paper/Transfer/TransferFile") as Button).is_visible_in_tree()).is_true()
	assert_bool((boss.get_node("Paper/Transfer/NewFile") as Button).is_visible_in_tree()).is_true()
	assert_bool((boss.get_node("Paper/Buttons") as Control).visible).override_failure_message("no demo end buttons").is_false()
	SaveManager.save = real
	Report.up = false


func test_open_new_file_files_and_saves_the_answer_at_once_so_quitting_during_the_fly_off_never_asks_again() -> void:
	var real := SaveManager.save
	var boss := _transfer_up()
	var save := SaveManager.save
	save.last_played = 0
	(boss.get_node("Paper/Transfer/NewFile") as Button).pressed.emit()
	assert_array(Array(save.reports)).contains(["transfer"])
	assert_int(save.last_played).override_failure_message("written at once (write_save)").is_greater(0)
	for i in 4:
		boss._process(Report.FLY_TIME / 2.0)
	assert_int(Array(save.reports).count("transfer")).is_equal(1)
	assert_array(Report.due(save)).not_contains(["transfer"])
	assert_array(Report.due(save)).contains(["welcome"])  # The new game goes on.
	SaveManager.save = real
	Report.up = false


func test_a_signed_report_is_announced_filed_only_once_its_paper_has_flown_into_the_folder() -> void:
	var real := SaveManager.save
	SaveManager.save = SaveGame.new()  # The welcome is due.
	var boss: Report = auto_free(load("res://entities/boss_report/boss_report.tscn").instantiate())
	add_child(boss)
	var filed: Array[String] = []
	boss.filed.connect(func(id: String) -> void: filed.append(id))
	boss._process(0.6)
	boss._leaving = 0.0  # Signed and OK clicked: the paper starts its flight.
	boss._process(Report.FLY_TIME * 0.5)
	assert_array(filed).is_empty()
	boss._process(Report.FLY_TIME)
	assert_array(filed).is_equal(["welcome"])
	SaveManager.save = real
	Report.up = false
	Report.blocks_mouse = false
