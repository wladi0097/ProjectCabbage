extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")

var _real_save: SaveGame
var _locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	_locale = TranslationServer.get_locale()


func after_test() -> void:
	SaveManager.save = _real_save
	TranslationServer.set_locale(_locale)


func _farm() -> SaveGame:
	var save := SaveGame.new()
	FarmScreen.ensure(save)
	return save


func test_a_new_farm_starts_with_four_open_empty_squares_and_ten_seeds() -> void:
	var save := _farm()
	assert_int(save.farm_plots).is_equal(4)
	assert_int(save.farm_seeds).is_equal(10)
	assert_int(save.farm_growth.size()).is_equal(4)
	assert_bool(Array(save.farm_growth).all(func(g: float) -> bool: return g == FarmScreen.EMPTY)).is_true()


func test_an_old_farm_with_more_squares_keeps_them() -> void:
	var save := SaveGame.new()
	save.farm_plots = 12
	save.farm_growth = PackedFloat32Array([5.0])
	FarmScreen.ensure(save)
	assert_int(save.farm_plots).is_equal(12)
	assert_int(save.farm_growth.size()).is_equal(12)
	assert_float(save.farm_growth[0]).is_equal(5.0)


func test_the_uncles_seeds_are_handed_out_only_once() -> void:
	var save := _farm()
	save.farm_seeds = 0
	FarmScreen.ensure(save)
	assert_int(save.farm_seeds).is_equal(0)


func test_planting_an_empty_square_uses_one_seed() -> void:
	var save := _farm()
	assert_bool(FarmScreen.plant(save, 0)).is_true()
	assert_int(save.farm_seeds).is_equal(9)
	assert_float(save.farm_growth[0]).is_equal(0.0)


func test_a_planted_square_cannot_be_planted_again() -> void:
	var save := _farm()
	FarmScreen.plant(save, 0)
	assert_bool(FarmScreen.plant(save, 0)).is_false()
	assert_int(save.farm_seeds).is_equal(9)


func test_without_seeds_nothing_can_be_planted() -> void:
	var save := _farm()
	save.farm_seeds = 0
	assert_bool(FarmScreen.plant(save, 1)).is_false()
	assert_float(save.farm_growth[1]).is_equal(FarmScreen.EMPTY)


func test_a_square_is_not_ripe_before_thirty_seconds_and_gives_nothing() -> void:
	var save := _farm()
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, 29.0)
	assert_int(FarmScreen.harvest(save, 0)).is_equal(0)
	assert_int(save.stock).is_equal(10)


func test_a_ripe_square_gives_three_cabbages_into_stock_and_is_empty_again() -> void:
	var save := _farm()
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, 30.0)
	assert_int(FarmScreen.harvest(save, 0)).is_equal(3)
	assert_int(save.stock).is_equal(13)
	assert_int(save.farm_harvests).is_equal(1)
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.EMPTY)


func test_an_empty_square_neither_grows_nor_harvests() -> void:
	var save := _farm()
	FarmScreen.tick(save, 100.0)
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.EMPTY)
	assert_int(FarmScreen.harvest(save, 0)).is_equal(0)
	assert_int(save.farm_harvests).is_equal(0)


func test_a_square_stops_growing_once_ripe() -> void:
	var save := _farm()
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, 500.0)
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.GROW_TIME)


func test_fertiliser_ripens_squares_in_twenty_seconds_and_the_greenhouse_in_fifteen() -> void:
	var save := _farm()
	save.farm_bought.append("fertiliser")
	assert_float(FarmScreen.grow_time(save)).is_equal(20.0)
	save.farm_bought.append("greenhouse")
	assert_float(FarmScreen.grow_time(save)).is_equal(15.0)


func test_irrigation_makes_every_harvest_give_four_cabbages() -> void:
	var save := _farm()
	save.farm_bought.append("irrigation")
	assert_int(FarmScreen.yield_of(save)).is_equal(4)


func test_the_seed_contract_halves_every_seed_pack() -> void:
	var save := _farm()
	assert_int(FarmScreen.seed_price(0, save)).is_equal(50)
	assert_int(FarmScreen.seed_price(1, save)).is_equal(220)
	save.farm_bought.append("seed_contract")
	assert_int(FarmScreen.seed_price(0, save)).is_equal(25)
	assert_int(FarmScreen.seed_price(1, save)).is_equal(110)


func test_clearing_a_plot_opens_one_more_empty_square_and_the_next_gets_dearer() -> void:
	var save := _farm()
	save.coins = 100000
	assert_int(FarmScreen.plot_price(save)).is_equal(FarmScreen.PLOT_PRICE)
	FarmScreen.plant(save, 0)
	assert_bool(FarmScreen.clear_plot(save)).is_true()
	assert_int(save.coins).is_equal(100000 - FarmScreen.PLOT_PRICE)
	assert_int(save.farm_plots).is_equal(5)
	assert_int(save.farm_growth.size()).is_equal(5)
	assert_float(save.farm_growth[4]).is_equal(FarmScreen.EMPTY)
	assert_float(save.farm_growth[0]).is_equal(0.0)
	assert_int(FarmScreen.plot_price(save)).is_greater(FarmScreen.PLOT_PRICE)


func test_plots_get_about_a_third_dearer_each() -> void:
	var save := _farm()
	save.farm_plots = 14
	assert_int(FarmScreen.plot_price(save)).is_equal(roundi(FarmScreen.PLOT_PRICE * pow(1.32, 10)))
	assert_int(FarmScreen.plot_price_of(14)).is_equal(FarmScreen.plot_price(save))


func test_the_first_square_costs_300_and_the_first_few_stay_under_a_thousand() -> void:
	assert_int(FarmScreen.plot_price_of(FarmScreen.START_PLOTS)).is_equal(300)
	for i in range(FarmScreen.START_PLOTS, FarmScreen.START_PLOTS + 4):
		assert_int(FarmScreen.plot_price_of(i)).is_less(1000)


func test_the_last_squares_cost_far_more_than_the_first() -> void:
	var last := FarmScreen.plot_price_of(FarmScreen.MAX_PLOTS - 1)
	assert_int(last).is_greater_equal(100 * FarmScreen.PLOT_PRICE)
	assert_int(FarmScreen.plot_price_of(FarmScreen.MAX_PLOTS - 2)).is_greater_equal(10000)


func test_the_last_six_farm_squares_cost_300k_500k_700k_1m_2_5m_and_5m() -> void:
	var prices := []
	for i in range(FarmScreen.MAX_PLOTS - 6, FarmScreen.MAX_PLOTS):
		prices.append(FarmScreen.plot_price_of(i))
	assert_array(prices).is_equal([300000, 500000, 700000, 1000000, 2500000, 5000000])


func test_every_square_before_the_last_six_follows_the_curve_and_fits_the_starting_purse() -> void:
	var purse := SaveGame.new().coin_limit
	for i in range(FarmScreen.START_PLOTS, FarmScreen.MAX_PLOTS - 6):
		assert_int(FarmScreen.plot_price_of(i)).is_equal(roundi(300 * pow(1.32, i - FarmScreen.START_PLOTS)))
		assert_int(FarmScreen.plot_price_of(i)).is_less_equal(purse)


func test_the_square_before_the_set_prices_does_not_promise_a_third_more_for_the_next() -> void:
	TranslationServer.set_locale("en")  # Put back in after_test.
	var save := _farm()
	save.farm_plots = FarmScreen.MAX_PLOTS - 7
	FarmScreen.ensure(save)
	assert_str(FarmScreen.hover_hint(save, "plot:%d" % save.farm_plots)).is_equal(
			"Clear this square for $%s to plant more." % Num.text(FarmScreen.plot_price(save)))


func test_no_plot_can_be_cleared_beyond_twenty_four_squares() -> void:
	var save := _farm()
	save.coins = 1000000
	save.farm_plots = FarmScreen.MAX_PLOTS
	assert_bool(FarmScreen.clear_plot(save)).is_false()
	assert_int(save.coins).is_equal(1000000)


func test_the_farm_feeds_the_desk_only_once_bought_and_while_it_has_seeds_or_crops() -> void:
	var save := _farm()
	assert_bool(FarmScreen.feeds(save)).is_false()
	save.stamped.append("family_farm")
	assert_bool(FarmScreen.feeds(save)).is_true()
	FarmScreen.plant(save, 0)
	save.farm_seeds = 0
	assert_bool(FarmScreen.feeds(save)).is_true()
	FarmScreen.tick(save, 30.0)
	FarmScreen.harvest(save, 0)
	assert_bool(FarmScreen.feeds(save)).is_false()


func test_a_ripe_square_waits_while_its_harvest_would_overfill_storage() -> void:
	var save := _farm()
	save.stock = save.storage_cap - 2  # A harvest of 3 would overfill it.
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	assert_int(FarmScreen.harvest(save, 0)).is_equal(0)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	assert_bool(FarmScreen.can_work(save, true, 0)).is_false()
	assert_int(FarmScreen.target_for(save, true, 1, [])).is_equal(-1)
	save.stock = save.storage_cap - 3
	assert_int(FarmScreen.harvest(save, 0)).is_equal(3)
	assert_int(save.stock).is_equal(save.storage_cap)


func test_every_hint_line_fits_the_screen_in_every_language_and_a_short_one_keeps_the_full_size() -> void:
	var font := FarmScreen.screen_font()
	var width := FarmScreen.SIZE.x - 72
	var screen: FarmScreen = auto_free(load("res://entities/farm_screen/farm_screen.tscn").instantiate())
	add_child(screen)
	for lang: String in GameLocales.all():
		TranslationServer.set_locale(lang)
		var tr_ := func(text: String) -> String: return TranslationServer.translate(text)
		var hints: Array[String] = [tr_.call(FarmScreen.OPENING) % [30, 3], tr_.call("Not enough money for seeds."), tr_.call("Not enough money."),
				tr_.call("Clear the squares in order."), tr_.call("No seeds. Buy a pack under the seed box."),
				tr_.call("%d seeds delivered.") % 99999, tr_.call("Standing order: %d seeds delivered.") % 99999, tr_.call("Harvested: +%d cabbages to stock.") % 99,
				tr_.call("Planted. Ripe in %d s.") % 30, tr_.call("Square cleared."), tr_.call("Seed back in the box."),
				tr_.call("Seed in hand. Let go over an empty square to plant it."), tr_.call("Drag a seed from the box onto an empty square."),
				tr_.call("Grab the cabbage and yank it off its square."),
				tr_.call("%d seeds in hand. Let go over an empty square: they fill it and its neighbours.") % 6, tr_.call("%d planted. Ripe in %d s.") % [6, 30],
				tr_.call("Storage full (%d cabbages). Sell some first.") % 99999, tr_.call("Rotten square cleared."),
				tr_.call("Golden harvest: +%d golden cabbages to stock.") % 99,
				tr_.call("Harvested by hand: +%d cabbages (GREEN THUMB ×%s).") % [99, "1.25"],
				tr_.call("A farm is waiting for its field: click a square under a green arrow."),
				tr_.call("Farm established: this square now harvests %d× the cabbages.") % 30]
		for hint in hints:
			var size := FarmScreen.msg_size(font, hint, width)
			assert_float(font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) 				.override_failure_message("%s at %d px" % [hint, size]).is_less_equal(width)
		assert_int(FarmScreen.msg_size(font, "Ripe.", width)).is_equal(22)


## A farm (square 0 a farm square with two of three seeds ripe, square 1 a ripe plain square), GREEN
## THUMB, one tractor: every small number on CH1 there to hover.
func _numbers_farm() -> SaveGame:
	var save := _seeded_farm(2, ["green_thumb"])
	save.farm_slots = 3
	FarmScreen.plant(save, 1, 1.0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	save.farm_tractors = 1
	return save


func test_hovering_each_small_number_on_the_fields_screen_explains_it_in_plain_words() -> void:
	TranslationServer.set_locale("en")
	var save := _numbers_farm()
	save.hand_yield = 3.0
	save.farm_hand_share = 0.25
	var top_right := func(i: int) -> Vector2: return FarmScreen.square(i).position + Vector2(FarmScreen.square(i).size.x - 20, 12)
	var top_left := func(i: int) -> Vector2: return FarmScreen.square(i).position + Vector2(20, 12)
	var hint := func(point: Vector2) -> String: return FarmScreen.hover_hint(save, FarmScreen.hover_at(save, point))
	assert_str(hint.call(top_right.call(0))).is_equal("Pull it by hand: 45 cabbages (farm ×10, GREEN THUMB ×1.5).")
	assert_str(hint.call(top_right.call(1))).is_equal("Pull it by hand: 9 cabbages (GREEN THUMB ×3).")
	assert_str(hint.call(top_left.call(0))).is_equal("2 ripe, 2 seeds planted, 3 beds. Each seed grows its own batch.")
	assert_str(hint.call(FarmScreen.bay_rect(0).get_center())).is_equal("Tractor bay 1: a tractor parks here between harvests.")
	assert_str(hint.call(FarmScreen.bay_rect(1).get_center())).is_equal("Tractor bay 2: empty, no tractor leased for it yet.")
	assert_str(hint.call(FarmScreen.square(save.farm_plots).get_center())).is_equal(
			"Clear this square for $%s to plant more. Each one after it costs about a third more." % Num.text(FarmScreen.plot_price(save)))
	assert_str(hint.call(FarmScreen.square(save.farm_plots + 1).get_center())).contains("Locked.")


func test_nothing_is_explained_away_from_the_numbers_or_over_a_square_that_is_not_ripe() -> void:
	var save := _numbers_farm()
	assert_str(FarmScreen.hover_at(save, FarmScreen.square(1).get_center())).is_equal("")  # The cabbage itself.
	assert_str(FarmScreen.hover_at(save, FarmScreen.square(1).position + Vector2(20, 12))).is_equal("")  # No count on a plain square.
	assert_str(FarmScreen.hover_hint(save, FarmScreen.hover_at(save, FarmScreen.square(2).position + Vector2(FarmScreen.square(2).size.x - 20, 12)))).is_equal("")
	assert_str(FarmScreen.hover_at(save, Vector2(5, 5))).is_equal("")


func test_every_hover_explanation_is_translated_and_fits_the_hint_line_in_every_language() -> void:
	for lang: String in GameLocales.all():
		TranslationServer.set_locale(lang)
		var save := _numbers_farm()
		save.farm_bought.append("irrigation")
		save.farm_square_mult = 30.0
		save.farm_hand_share = 0.25
		var font := FarmScreen.screen_font()
		var width := FarmScreen.SIZE.x - 72
		var keys := ["ripe:0", "ripe:1", "count:0", "bay:0", "bay:2", "plot:%d" % save.farm_plots, "plot:23"]
		FarmScreen.harvest(save, 0)
		keys.append("count:0")  # One ripe left: the same line.
		for key: String in keys:
			var text := FarmScreen.hover_hint(save, key)
			assert_str(text).override_failure_message(key).is_not_empty()
			if lang != "en":
				assert_bool(text.begins_with("Pull") or text.contains("Tractor") or text.contains("Clearing") or text.contains("Locked") or text.contains("beds")) \
						.override_failure_message("%s %s untranslated: %s" % [lang, key, text]).is_false()
			var size := FarmScreen.msg_size(font, text, width)
			assert_float(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x).override_failure_message(text).is_less_equal(width)
		var no_ripe := _seeded_farm(1)
		no_ripe.farm_seed_clocks[0] = PackedFloat32Array([1.0])
		assert_str(FarmScreen.hover_hint(no_ripe, "count:0")).is_not_empty()


func test_the_hint_line_shows_a_hovered_numbers_explanation_until_something_else_is_said() -> void:
	var save := _numbers_farm()
	var screen := _screen(save)
	var motion := InputEventMouseMotion.new()
	motion.position = FarmScreen.bay_rect(0).get_center()
	screen._gui_input(motion)
	assert_bool(screen._hovering).is_true()
	assert_str(screen._hover_key).is_equal("bay:0")
	screen._say("Square cleared.")
	assert_bool(screen._hovering).is_false()  # Said after the hover: the hint line says it.
	screen._gui_input(motion)
	assert_bool(screen._hovering).is_false()  # Still on the same number: it does not come back.
	motion.position = FarmScreen.bay_rect(1).get_center()
	screen._gui_input(motion)
	assert_bool(screen._hovering).is_true()
	screen.notification(Control.NOTIFICATION_MOUSE_EXIT)
	assert_bool(screen._hovering).is_false()


func test_the_farm_clock_only_runs_once_the_family_farm_is_stamped() -> void:
	var save := SaveGame.new()
	SaveManager.save = save
	var screen: FarmScreen = auto_free(load("res://entities/farm_screen/farm_screen.tscn").instantiate())
	add_child(screen)
	screen._process(2.0)
	assert_float(save.farm_seconds).is_equal(0.0)

	save.stamped.append("family_farm")
	screen._process(2.0)

	assert_float(save.farm_seconds).is_equal_approx(2.0, 0.0001)


func test_planting_without_seeds_blinks_the_seed_count_red_from_the_first_moment() -> void:
	assert_bool(FarmScreen.blink_on(FarmScreen.SEED_BLINK)).is_true()
	assert_bool(FarmScreen.blink_on(0.0)).is_false()


func test_the_first_harvest_records_when_it_happened() -> void:
	var save := _farm()
	save.farm_seconds = 42.0
	FarmScreen.plant(save, 0)
	FarmScreen.plant(save, 1)
	FarmScreen.tick(save, 30.0)
	FarmScreen.harvest(save, 0)
	assert_float(save.farm_first_harvest).is_equal(42.0)
	save.farm_seconds = 99.0
	FarmScreen.harvest(save, 1)
	assert_float(save.farm_first_harvest).is_equal(42.0)


func _screen(save: SaveGame) -> FarmScreen:
	SaveManager.save = save
	var screen: FarmScreen = auto_free(load("res://entities/farm_screen/farm_screen.tscn").instantiate())
	add_child(screen)
	return screen


const BOX := FarmScreen.SEED_BOX


func _at(i: int) -> Vector2:
	return FarmScreen.square(i).get_center()


func test_releasing_a_seed_over_an_empty_square_plants_it() -> void:
	var save := _farm()
	var screen := _screen(save)
	screen._press(BOX.get_center())
	assert_bool(screen._held).is_true()
	screen._release(_at(0))
	assert_float(save.farm_growth[0]).is_equal(0.0)
	assert_int(save.farm_seeds).is_equal(9)
	assert_bool(screen._held).is_false()


func test_pressing_an_empty_square_without_a_seed_plants_nothing() -> void:
	var save := _farm()
	var screen := _screen(save)
	screen._press(_at(0))
	screen._release(_at(0))
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.EMPTY)
	assert_int(save.farm_seeds).is_equal(10)
	assert_float(screen._shake).is_greater(0.0)


func test_a_seed_released_off_the_field_goes_back_to_the_box() -> void:
	var save := _farm()
	var screen := _screen(save)
	# The box itself, the glass's edge, a locked square.
	for off: Vector2 in [BOX.get_center(), Vector2(5, 5), _at(6)]:
		screen._press(BOX.get_center())
		screen._release(off)
		assert_bool(screen._held).is_false()
		assert_bool(screen._flying).is_true()
	assert_int(save.farm_seeds).is_equal(10)
	assert_array(Array(save.farm_growth)).not_contains([0.0])


func test_a_seed_released_over_a_planted_square_goes_back_to_the_box() -> void:
	var save := _farm()
	FarmScreen.plant(save, 0)
	var screen := _screen(save)
	screen._press(BOX.get_center())
	screen._release(_at(0))
	assert_int(save.farm_seeds).is_equal(9)
	assert_bool(screen._flying).is_true()


func test_without_seeds_no_seed_can_be_taken_from_the_box_and_it_blinks() -> void:
	var save := _farm()
	save.farm_seeds = 0
	var screen := _screen(save)
	screen._press(BOX.get_center())
	assert_bool(screen._held).is_false()
	assert_bool(FarmScreen.blink_on(screen._seed_blink)).is_true()


func test_without_the_seed_tray_a_hand_carries_one_seed() -> void:
	var save := _farm()
	assert_int(FarmScreen.carry(save)).is_equal(1)
	var screen := _screen(save)
	screen._press(BOX.get_center())
	screen._release(_at(0))
	assert_int(save.farm_seeds).is_equal(9)
	assert_int(Array(save.farm_growth).count(0.0)).is_equal(1)


func test_with_the_seed_tray_one_drop_plants_three_seeds_on_the_square_and_its_nearest_neighbours() -> void:
	var save := _farm()
	save.farm_bought.append(FarmScreen.SEED_TRAY)
	var screen := _screen(save)
	screen._press(BOX.get_center())
	screen._release(_at(0))
	assert_int(save.farm_seeds).is_equal(7)
	assert_int(save.hand_planted).is_equal(3)
	assert_float(save.farm_growth[0]).is_equal(0.0)  # The square it fell on, then the two next to it.
	assert_float(save.farm_growth[1]).is_equal(0.0)
	assert_float(save.farm_growth[3]).is_equal(FarmScreen.EMPTY)
	assert_bool(screen._flying).is_false()


func test_the_seed_tray_fills_a_farm_squares_beds_first_and_carries_as_many_as_it_has_beds() -> void:
	var save := _farm()
	save.farm_plots = 8
	FarmScreen.ensure(save)
	save.farms_owned.append("site_0")
	assert_bool(FarmScreen.place_farm(save, 2)).is_true()
	save.farm_slots = 4
	save.farm_bought.append(FarmScreen.SEED_TRAY)
	assert_int(FarmScreen.carry(save)).is_equal(4)
	assert_int(FarmScreen.plant_handful(save, 2, FarmScreen.carry(save))).is_equal(4)
	assert_int(FarmScreen.seeds_in(save, 2)).is_equal(4)
	assert_int(Array(save.farm_growth).count(0.0)).is_equal(1)  # Only the farm square, its neighbours untouched.


func test_a_handful_with_too_few_free_squares_plants_what_fits_and_the_rest_flies_back() -> void:
	var save := _farm()
	save.farm_bought.append(FarmScreen.SEED_TRAY)
	FarmScreen.plant(save, 1)
	FarmScreen.plant(save, 2)
	var screen := _screen(save)
	screen._press(BOX.get_center())
	screen._release(_at(0))
	assert_int(save.farm_seeds).is_equal(6)  # 10 - 2 before - squares 0 and 3.
	assert_bool(screen._flying).is_true()


func test_a_handful_dropped_on_a_planted_square_plants_nothing() -> void:
	var save := _farm()
	save.farm_bought.append(FarmScreen.SEED_TRAY)
	FarmScreen.plant(save, 0)
	assert_int(FarmScreen.plant_handful(save, 0, 3)).is_equal(0)
	assert_int(save.farm_seeds).is_equal(9)


func test_clicking_the_next_locked_square_clears_it_and_a_further_one_does_nothing() -> void:
	var save := _farm()
	save.coins = 1000
	var screen := _screen(save)
	screen._press(_at(6))
	assert_int(save.farm_plots).is_equal(4)
	screen._press(_at(4))
	assert_int(save.farm_plots).is_equal(5)
	assert_int(save.coins).is_equal(1000 - FarmScreen.PLOT_PRICE)


func _ripe() -> SaveGame:
	var save := _farm()
	save.stock = 0
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	return save


func test_a_ripe_cabbage_is_only_harvested_once_pulled_past_the_threshold() -> void:
	var save := _ripe()
	var screen := _screen(save)
	screen._press(_at(0))
	screen._drag(_at(0) + Vector2(FarmScreen.PULL_DISTANCE - 1.0, 0))
	assert_int(save.stock).is_equal(0)
	screen._drag(_at(0) + Vector2(0, -FarmScreen.PULL_DISTANCE))
	assert_int(save.stock).is_equal(3)
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.EMPTY)


func test_a_cabbage_let_go_before_the_threshold_springs_back_unharvested() -> void:
	var save := _ripe()
	var screen := _screen(save)
	screen._press(_at(0))
	screen._drag(_at(0) + Vector2(30, 30))
	screen._release(_at(0) + Vector2(30, 30))
	assert_int(save.stock).is_equal(0)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	assert_int(screen._snap).is_equal(0)


func test_a_cabbage_pulled_with_storage_full_springs_back_and_stays_ripe() -> void:
	var save := _ripe()
	save.storage_cap = 2
	save.stock = 0
	var screen := _screen(save)
	screen._press(_at(0))
	screen._drag(_at(0) + Vector2(FarmScreen.PULL_DISTANCE * 2.0, 0))
	assert_int(save.stock).is_equal(0)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	assert_int(screen._snap).is_equal(0)


func test_pulling_a_cabbage_out_by_hand_records_the_first_harvest() -> void:
	var save := _ripe()
	save.farm_seconds = 12.0
	var screen := _screen(save)
	screen._press(_at(0))
	screen._drag(_at(0) + Vector2(FarmScreen.PULL_DISTANCE, 0))
	assert_float(save.farm_first_harvest).is_equal(12.0)


## `player`'s randomizer holds `count` takes, all named `prefix`_1.. (not a borrowed desk sound).
func _assert_takes(player: AudioStreamPlayer, prefix: String, count: int) -> void:
	var takes := player.stream as AudioStreamRandomizer
	assert_object(takes).is_not_null()
	assert_int(takes.streams_count).is_equal(count)
	for k in count:
		assert_str(takes.get_stream(k).resource_path).contains(prefix)


func test_planting_a_cabbage_by_hand_plays_a_soil_pat_from_three_takes() -> void:
	var save := _farm()
	var screen := _screen(save)
	var plant: AudioStreamPlayer = screen.get_node("Plant")
	_assert_takes(plant, "farm_plant_", 3)
	screen._press(BOX.get_center())
	screen._release(_at(0))
	assert_bool(plant.playing).is_true()


func test_pulling_a_cabbage_out_by_hand_plays_a_root_tear_from_three_takes() -> void:
	var save := _ripe()
	var screen := _screen(save)
	var harvest: AudioStreamPlayer = screen.get_node("Harvest")
	_assert_takes(harvest, "farm_harvest_", 3)
	screen._press(_at(0))
	assert_bool(harvest.playing).is_false()
	screen._drag(_at(0) + Vector2(FarmScreen.PULL_DISTANCE, 0))
	assert_bool(harvest.playing).is_true()


func test_a_pulled_cabbage_leans_toward_the_mouse_but_never_further_than_its_strain() -> void:
	assert_vector(FarmScreen.strain(Vector2.ZERO)).is_equal(Vector2.ZERO)
	assert_float(FarmScreen.strain(Vector2(10, 0)).x).is_greater(0.0)
	assert_float(FarmScreen.strain(Vector2(0, -1000)).length()).is_equal_approx(FarmScreen.STRAIN, 0.001)


func test_a_sprout_shows_more_growth_the_longer_it_has_grown() -> void:
	var ripe := FarmScreen.GROW_TIME
	assert_int(FarmScreen.growth_stage(0.0, ripe)).is_equal(0)
	var last := -1
	for k in 10:
		var stage := FarmScreen.growth_stage(ripe * k / 10.0, ripe)
		assert_int(stage).is_greater_equal(last)
		last = stage
	assert_int(FarmScreen.growth_stage(ripe * 0.99, ripe)).is_equal(FarmScreen.STAGES.size() - 1)
	assert_int(FarmScreen.growth_stage(ripe * 0.5, ripe)).is_between(1, FarmScreen.STAGES.size() - 2)


func test_bare_soil_is_the_same_every_time_and_not_one_tile_for_every_square() -> void:
	assert_int(FarmScreen.soil_variant(3)).is_equal(FarmScreen.soil_variant(3))
	var used := {}
	for i in FarmScreen.MAX_PLOTS:
		assert_int(FarmScreen.soil_variant(i)).is_between(0, FarmScreen.SOILS.size() - 1)
		used[FarmScreen.soil_variant(i)] = true
	assert_int(used.size()).is_greater(1)


func test_every_growth_stage_and_the_ripe_cabbage_is_a_pixel_sprite_drawn_at_whole_pixels() -> void:
	for sprite: Texture2D in FarmScreen.STAGES + FarmScreen.SOILS + [FarmScreen.CABBAGE_SPRITE]:
		assert_int(sprite.get_width()).is_equal(FarmScreen.PIXEL)
	var side := FarmScreen.sprite_rect(FarmScreen.square(0)).size.x
	assert_float(fmod(side, FarmScreen.PIXEL)).is_equal(0.0)
	assert_bool(FarmScreen.square(0).encloses(FarmScreen.sprite_rect(FarmScreen.square(0)))).is_true()
	var screen := _screen(_farm())
	assert_int(screen.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_NEAREST)


func test_a_squares_sprite_takes_about_four_fifths_of_the_square() -> void:
	var fill := FarmScreen.sprite_rect(FarmScreen.square(0)).size.x / FarmScreen.square(0).size.x
	assert_float(fill).is_between(0.7, 0.8)


func test_a_fresh_farm_shows_no_status_row_until_the_readout_card_is_stamped() -> void:
	var save := _farm()
	save.stamped.append("family_farm")
	assert_bool(FarmScreen.status_shown(save)).is_false()
	save.stamped.append(FarmScreen.STATUS_CARD)
	assert_bool(FarmScreen.status_shown(save)).is_true()
	assert_array(UpgradeDesk.card_data(FarmScreen.STATUS_CARD).get("needs")).is_equal(["family_farm"])


func test_the_cursor_is_a_grab_hand_while_holding_a_seed() -> void:
	var save := _farm()
	assert_int(FarmScreen.cursor_for(save, Vector2(5, 5), true)).is_equal(FarmScreen.GRAB)
	assert_int(FarmScreen.cursor_for(save, _at(0), true)).is_equal(FarmScreen.GRAB)


func test_the_cursor_is_an_open_hand_over_the_seed_box_and_a_ripe_cabbage_only() -> void:
	var save := _ripe()
	assert_int(FarmScreen.cursor_for(save, BOX.get_center(), false)).is_equal(FarmScreen.OPEN_HAND)
	assert_int(FarmScreen.cursor_for(save, _at(0), false)).is_equal(FarmScreen.OPEN_HAND)
	assert_int(FarmScreen.cursor_for(save, _at(1), false)).is_equal(Input.CURSOR_ARROW)
	FarmScreen.plant(save, 1)
	assert_int(FarmScreen.cursor_for(save, _at(1), false)).is_equal(Input.CURSOR_ARROW)


func test_the_cursor_points_at_the_next_locked_square_and_is_the_arrow_elsewhere() -> void:
	var save := _farm()
	assert_int(FarmScreen.cursor_for(save, _at(4), false)).is_equal(FarmScreen.POINT)
	assert_int(FarmScreen.cursor_for(save, _at(5), false)).is_equal(Input.CURSOR_ARROW)
	assert_int(FarmScreen.cursor_for(save, Vector2(5, 5), false)).is_equal(Input.CURSOR_ARROW)


func test_the_seed_pack_buttons_show_a_pointer() -> void:
	var screen := _screen(_farm())
	for button: Button in screen._seed_buttons:
		assert_int(button.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)


func test_the_seed_packs_are_two_buttons_with_a_seed_icon_and_their_price() -> void:
	var save := _farm()
	save.farm_bought.append("seed_contract")
	var screen := _screen(save)
	screen._refresh(save)
	var ten: Button = screen.get_node("Packs/Seeds0")
	assert_str((ten.get_node("Row/Price") as Label).text).is_equal("10×  $25")
	assert_object((ten.get_node("Row/Bag") as TextureRect).texture).is_not_null()
	assert_str((screen.get_node("Packs/Seeds1/Row/Price") as Label).text).is_equal("50×  $110")


func test_every_square_lies_on_the_left_three_quarters_and_the_seed_box_in_the_yard() -> void:
	for i in FarmScreen.MAX_PLOTS:
		assert_bool(FarmScreen.FIELD.encloses(FarmScreen.square(i))).override_failure_message("square %d" % i).is_true()
	assert_float(FarmScreen.FIELD.end.x).is_less_equal(FarmScreen.SIZE.x * 0.75)
	assert_bool(FarmScreen.YARD.encloses(FarmScreen.SEED_BOX)).is_true()


func test_a_farm_hand_on_route_zero_heads_for_any_open_square() -> void:
	var save := _farm()
	FarmScreen.plant(save, 0)
	for k in 50:
		var i := FarmScreen.target_for(save, false, 0, [])
		assert_bool(i >= 0 and i < save.farm_plots).is_true()


func test_a_tractor_on_route_one_only_drives_to_ripe_squares() -> void:
	var save := _farm()
	FarmScreen.plant(save, 1)
	FarmScreen.tick(save, 30.0)
	FarmScreen.plant(save, 2)
	for k in 20:
		assert_int(FarmScreen.target_for(save, true, 1, [])).is_equal(1)
	assert_int(FarmScreen.target_for(save, true, 1, [1])).is_equal(-1)


func test_a_farm_hand_on_route_one_only_walks_to_empty_squares() -> void:
	var save := _farm()
	for i in 3:
		FarmScreen.plant(save, i)
	assert_int(FarmScreen.target_for(save, false, 1, [])).is_equal(3)
	assert_int(FarmScreen.target_for(save, false, 1, [3])).is_equal(-1)
	FarmScreen.plant(save, 3)
	assert_int(FarmScreen.target_for(save, false, 0, [])).is_equal(-1)


func test_workers_follow_the_counts_in_the_save() -> void:
	var save := _farm()
	save.farm_hands = 2
	save.farm_tractors = 1
	var workers: Array[FarmScreen.Worker] = []
	FarmScreen.sync_workers(workers, save)
	assert_int(workers.size()).is_equal(3)
	assert_int(workers.filter(func(w: FarmScreen.Worker) -> bool: return w.tractor).size()).is_equal(1)
	save.farm_hands = 1
	FarmScreen.sync_workers(workers, save)
	assert_int(workers.size()).is_equal(2)


func test_a_farm_hand_walks_out_and_plants_and_a_tractor_harvests() -> void:
	var save := _farm()
	save.farm_hands = 1
	save.farm_tractors = 1
	save.farm_hand_route = 1
	save.farm_tractor_route = 1
	var workers: Array[FarmScreen.Worker] = []
	FarmScreen.sync_workers(workers, save)
	for k in 200:  # 20 s
		FarmScreen.work(workers, save, 0.1)
	assert_int(_planted(save)).is_greater(0)
	FarmScreen.tick(save, 30.0)
	var stock := save.stock
	for k in 200:
		FarmScreen.work(workers, save, 0.1)
	assert_int(save.stock).is_greater(stock)


func test_a_faster_farm_hand_plants_sooner() -> void:
	var slow := _farm()
	var fast := _farm()
	for save: SaveGame in [slow, fast]:
		save.farm_hands = 1
		save.farm_hand_route = 1
		# One empty square, so both walk the same way (targets are picked at random).
		for i in range(1, save.farm_growth.size()):
			save.farm_growth[i] = 0.0
	fast.farm_hand_speed = 2.0
	assert_float(_seconds_to_plant(fast)).is_less(_seconds_to_plant(slow))


## Seconds until `save`'s farm hand plants square 0 (30 s at most).
func _seconds_to_plant(save: SaveGame) -> float:
	var workers: Array[FarmScreen.Worker] = []
	FarmScreen.sync_workers(workers, save)
	for k in 300:
		if save.farm_growth[0] >= 0.0:
			return k * 0.1
		FarmScreen.work(workers, save, 0.1)
	return 30.0


## How many open squares are planted.
func _planted(save: SaveGame) -> int:
	return Array(save.farm_growth).filter(func(g: float) -> bool: return g >= 0.0).size()


## One worker of `save`'s (a tractor or a farm hand) on route 1, standing in the yard.
func _crew(save: SaveGame, tractor: bool) -> Array[FarmScreen.Worker]:
	save.farm_hands = 0 if tractor else 1
	save.farm_tractors = 1 if tractor else 0
	save.farm_hand_route = 1
	save.farm_tractor_route = 1
	var workers: Array[FarmScreen.Worker] = []
	FarmScreen.sync_workers(workers, save)
	return workers


## Runs `workers` in 0.05 s steps until `done` is true (false after `seconds`).
func _run_until(workers: Array[FarmScreen.Worker], save: SaveGame, done: Callable, seconds := 30.0) -> bool:
	for k in int(seconds / 0.05):
		if done.call():
			return true
		FarmScreen.work(workers, save, 0.05)
	return done.call()


## A save whose first `n` squares are ripe, with an empty store.
func _ripe_squares(n: int) -> SaveGame:
	var save := _farm()
	save.stock = 0
	for i in n:
		FarmScreen.plant(save, i)
	FarmScreen.tick(save, 30.0)
	return save


func test_a_farm_hand_fetches_a_seed_from_the_crate_before_planting() -> void:
	var save := _farm()
	var workers := _crew(save, false)
	var hand := workers[0]
	assert_bool(_run_until(workers, save, func() -> bool: return hand.seeds > 0)).is_true()
	assert_float(hand.pos.distance_to(FarmScreen.crate_spot())).is_less(1.0)
	assert_int(save.farm_seeds).is_equal(FarmScreen.START_SEEDS - 1)
	assert_int(_planted(save)).is_equal(0)
	assert_bool(_run_until(workers, save, func() -> bool: return _planted(save) > 0)).is_true()
	assert_int(hand.seeds).is_equal(0)
	assert_int(_planted(save)).is_equal(1)
	assert_int(save.farm_seeds).is_equal(FarmScreen.START_SEEDS - 1)


func test_a_farm_hand_waits_in_the_yard_while_the_crate_is_empty() -> void:
	var save := _farm()
	save.farm_seeds = 0
	var workers := _crew(save, false)
	var hand := workers[0]
	_run_until(workers, save, func() -> bool: return false, 10.0)
	assert_object(hand.pos).is_equal(FarmScreen.home(false, 0))
	assert_int(_planted(save)).is_equal(0)
	save.farm_seeds = 5
	FarmScreen.work(workers, save, 0.05)
	assert_int(hand.target).is_equal(FarmScreen.CRATE)


func test_a_farm_hand_whose_square_got_planted_keeps_its_seed_for_another() -> void:
	var save := _farm()
	var workers := _crew(save, false)
	var hand := workers[0]
	hand.seeds = 1
	hand.target = 0
	hand.pos = FarmScreen.square(0).get_center()
	FarmScreen.plant(save, 0)
	FarmScreen.work(workers, save, 0.05)
	assert_int(hand.seeds).is_equal(1)
	assert_float(hand.busy).is_equal(0.0)
	assert_bool(_run_until(workers, save, func() -> bool: return _planted(save) == 2)).is_true()


func test_a_worker_goes_back_to_the_yard_after_each_job() -> void:
	var save := _ripe_squares(2)
	var workers := _crew(save, true)
	var tractor := workers[0]
	assert_bool(_run_until(workers, save, func() -> bool: return save.stock > 0)).is_true()
	var first := save.stock
	assert_bool(tractor.going_home).is_true()
	assert_bool(_run_until(workers, save, func() -> bool: return tractor.pos == FarmScreen.home(true, 0))).is_true()
	assert_int(save.stock).is_equal(first)
	assert_bool(_run_until(workers, save, func() -> bool: return save.stock > first)).is_true()
	# A farm hand too: back to the yard after planting its one seed.
	save = _farm()
	workers = _crew(save, false)
	assert_bool(_run_until(workers, save, func() -> bool: return _planted(save) > 0)).is_true()
	assert_bool(workers[0].going_home).is_true()


func test_a_longer_shift_lets_a_worker_do_more_jobs_before_returning() -> void:
	var save := _ripe_squares(2)
	save.farm_tractor_shift = 2
	var workers := _crew(save, true)
	var tractor := workers[0]
	var yard := FarmScreen.home(true, 0)
	assert_bool(_run_until(workers, save, func() -> bool: return save.stock > 0)).is_true()
	assert_bool(tractor.going_home).is_false()
	var home_between := false
	for k in 600:
		if save.stock >= 2 * FarmScreen.YIELD:
			break
		FarmScreen.work(workers, save, 0.05)
		home_between = home_between or tractor.pos == yard
	assert_int(save.stock).is_equal(2 * FarmScreen.YIELD)
	assert_bool(home_between).is_false()
	assert_bool(tractor.going_home).is_true()
	# A farm hand on a shift of 2 takes 2 seeds from the crate and plants both.
	save = _farm()
	save.farm_hand_shift = 2
	workers = _crew(save, false)
	assert_bool(_run_until(workers, save, func() -> bool: return workers[0].seeds > 0)).is_true()
	assert_int(workers[0].seeds).is_equal(2)
	assert_bool(_run_until(workers, save, func() -> bool: return _planted(save) == 2)).is_true()
	assert_bool(workers[0].going_home).is_true()


func test_a_tractor_waits_while_storage_is_full() -> void:
	var save := _ripe_squares(1)
	save.storage_cap = 0
	var workers := _crew(save, true)
	_run_until(workers, save, func() -> bool: return false, 10.0)
	assert_object(workers[0].pos).is_equal(FarmScreen.home(true, 0))
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	save.storage_cap = 100
	assert_bool(_run_until(workers, save, func() -> bool: return save.stock > 0)).is_true()


func test_a_farm_hand_sent_away_puts_its_seeds_back_in_the_crate() -> void:
	var save := _farm()
	var workers := _crew(save, false)
	workers[0].seeds = 2
	save.farm_hands = 0
	FarmScreen.sync_workers(workers, save)
	assert_int(save.farm_seeds).is_equal(FarmScreen.START_SEEDS + 2)


func test_each_tractor_waits_in_its_own_parking_bay_down_the_yards_left_side() -> void:
	for n in FarmScreen.SLOTS:
		var bay := FarmScreen.bay_rect(n)
		assert_bool(FarmScreen.YARD.encloses(bay)).is_true()
		assert_bool(bay.has_point(FarmScreen.home(true, n))).is_true()
		assert_float(bay.position.x).is_less(FarmScreen.YARD.get_center().x)
		assert_float(bay.end.y).is_less(FarmScreen.SEED_BOX.position.y - 12)  # Inside the yard's frame.
		var tractor := Vector2.ONE * FarmScreen.PIXEL * FarmScreen.TRACTOR_PIXEL
		assert_bool(bay.encloses(Rect2(bay.get_center() - tractor * 0.5, tractor))).is_true()
		for other in n:
			assert_bool(bay.intersects(FarmScreen.bay_rect(other))).override_failure_message("bay %d" % n).is_false()


func test_the_yard_has_room_for_eight_farm_hands_and_eight_tractors_and_all_sixteen_go_to_work() -> void:
	assert_int(FarmScreen.SLOTS).is_equal(8)
	var save := _farm()
	save.farm_hands = 8
	save.farm_tractors = 8
	var workers: Array[FarmScreen.Worker] = []
	FarmScreen.sync_workers(workers, save)
	assert_int(workers.size()).is_equal(16)
	var homes := {}
	for w in workers:
		homes[FarmScreen.home(w.tractor, w.slot)] = true
	assert_int(homes.size()).is_equal(16)  # Each in its own hut or bay.


func test_accelerated_ripening_shortens_every_squares_ripening_time() -> void:
	var save := _farm()
	save.farm_bought.append("greenhouse")
	save.farm_grow_mult = 0.75
	assert_float(FarmScreen.grow_time(save)).is_equal_approx(11.25, 0.0001)


func test_each_farm_hand_lives_in_its_own_tractor_sized_hut_in_the_yards_top_right() -> void:
	for n in FarmScreen.SLOTS:
		var hut := FarmScreen.hut_rect(n)
		assert_bool(FarmScreen.YARD.encloses(hut)).is_true()
		assert_bool(hut.has_point(FarmScreen.home(false, n))).is_true()
		assert_float(hut.size.x).is_equal(FarmScreen.PIXEL * FarmScreen.TRACTOR_PIXEL)
		for bay in FarmScreen.SLOTS:
			assert_float(hut.position.x).is_greater_equal(FarmScreen.bay_rect(bay).end.x)
		assert_float(hut.end.y).is_less(FarmScreen.SEED_BOX.position.y)
		for other in n:
			assert_bool(hut.intersects(FarmScreen.hut_rect(other))).is_false()


func test_the_auto_seed_switch_sits_in_the_yard_under_the_huts_clear_of_the_bays_and_seed_box() -> void:
	var switch: Button = _screen(_farm()).get_node("AutoSeed")
	var r := switch.get_rect()
	assert_bool(FarmScreen.YARD.encloses(r)).is_true()
	# Clear of the yard frame's bottom line (SEED_BOX.position.y - 12) by a margin, not sitting on it.
	assert_float(r.end.y).is_less_equal(FarmScreen.SEED_BOX.position.y - 12 - 24)
	for n in FarmScreen.SLOTS:
		assert_float(r.position.x).is_greater_equal(FarmScreen.bay_rect(n).end.x)
		assert_bool(r.grow(16).intersects(FarmScreen.hut_rect(n))).is_false()
	# Its lever sprite is drawn at whole pixels: the button is exactly its face's size.
	var on := switch.get_theme_stylebox("pressed") as StyleBoxTexture
	var off := switch.get_theme_stylebox("normal") as StyleBoxTexture
	assert_vector(r.size).is_equal(on.texture.get_size())
	assert_object(on.texture).is_not_equal(off.texture)


func test_a_farm_hand_is_indoors_only_while_it_waits_in_its_hut() -> void:
	var save := _farm()
	var workers := _crew(save, false)
	var hand := workers[0]
	assert_bool(FarmScreen.indoors(hand)).is_true()
	assert_bool(_run_until(workers, save, func() -> bool: return hand.seeds > 0)).is_true()
	assert_bool(FarmScreen.indoors(hand)).is_false()
	assert_bool(_run_until(workers, save, func() -> bool: return _planted(save) > 0 and FarmScreen.indoors(hand))).is_true()
	assert_bool(FarmScreen.indoors(FarmScreen.Worker.new(true, 0))).is_false()  # A tractor parks, it has no hut.


func test_the_standing_seed_order_buys_a_pack_once_the_crate_is_down_to_its_reserve() -> void:
	var save := _farm()
	save.coins = 1000
	save.farm_seeds = 6
	assert_int(FarmScreen.auto_seed(save)).is_equal(0)  # No card, no order.
	save.stamped.append(FarmScreen.AUTO_CARD)
	assert_int(FarmScreen.auto_seed(save)).is_equal(0)  # 6 seeds: above the reserve of 5.
	save.farm_seeds = 5
	assert_int(FarmScreen.auto_seed(save)).is_equal(10)
	assert_int(save.farm_seeds).is_equal(15)
	assert_int(save.coins).is_equal(1000 - FarmScreen.seed_price(0, save))
	assert_int(FarmScreen.auto_seed(save)).is_equal(0)


func test_the_standing_seed_order_waits_while_switched_off_or_the_money_is_short() -> void:
	var save := _farm()
	save.stamped.append(FarmScreen.AUTO_CARD)
	save.farm_seeds = 0
	save.coins = FarmScreen.seed_price(0, save) - 1
	assert_int(FarmScreen.auto_seed(save)).is_equal(0)
	assert_int(save.farm_seeds).is_equal(0)
	save.coins += 1
	save.farm_auto_seed = false
	assert_int(FarmScreen.auto_seed(save)).is_equal(0)
	save.farm_auto_seed = true
	assert_int(FarmScreen.auto_seed(save)).is_equal(10)
	assert_int(save.coins).is_equal(0)


func test_the_standing_seed_order_reorders_earlier_and_buys_the_big_pack_once_upgraded() -> void:
	var save := _farm()
	save.stamped.append(FarmScreen.AUTO_CARD)
	save.coins = 1000
	save.farm_seeds = 20
	save.farm_seed_reserve = 20
	save.farm_seed_pack = 1
	assert_int(FarmScreen.auto_seed(save)).is_equal(50)
	assert_int(save.coins).is_equal(1000 - FarmScreen.seed_price(1, save))


func test_the_auto_seed_switch_only_shows_with_the_card_and_flips_the_saved_order() -> void:
	var save := _farm()
	var screen := _screen(save)
	TranslationServer.set_locale("en")
	var switch: Button = screen.get_node("AutoSeed")
	screen._refresh(save)
	assert_bool(switch.visible).is_false()
	save.stamped.append(FarmScreen.AUTO_CARD)
	screen._refresh(save)
	assert_bool(switch.visible).is_true()
	assert_bool(switch.button_pressed).is_true()  # On from the stamp.
	assert_int(switch.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)
	switch.button_pressed = false
	assert_bool(save.farm_auto_seed).is_false()
	screen._refresh(save)
	assert_str(switch.text).is_equal("AUTO SEED: OFF")


func test_idle_workers_stand_in_the_top_of_the_yard_above_the_seed_box() -> void:
	for n in 3:
		for tractor: bool in [false, true]:
			var at := FarmScreen.home(tractor, n)
			var half := 8.0 * (FarmScreen.TRACTOR_PIXEL if tractor else FarmScreen.WORKER_PIXEL)
			assert_bool(FarmScreen.YARD.grow(-half).has_point(at)).is_true()
			assert_float(at.y + half).is_less(FarmScreen.SEED_BOX.position.y)


func test_the_farm_hand_is_a_glove_and_the_tractor_faces_the_way_it_drives_in_pixel_sprites() -> void:
	for tex: Texture2D in [FarmScreen.HAND_OPEN, FarmScreen.HAND_CARRY, FarmScreen.HAND_PRESS] + FarmScreen.TRACTOR_SPRITES:
		assert_object(tex.get_size()).is_equal(Vector2(FarmScreen.PIXEL, FarmScreen.PIXEL))
	assert_float(fmod(FarmScreen.WORKER_PIXEL, 1.0)).is_equal(0.0)
	assert_float(fmod(FarmScreen.TRACTOR_PIXEL, 1.0)).is_equal(0.0)
	var save := _ripe_squares(1)
	var workers := _crew(save, true)
	FarmScreen.work(workers, save, 0.1)
	assert_bool(workers[0].left).is_true()  # The field lies left of the yard.
	assert_int(FarmScreen.worker_frame(0.0)).is_not_equal(FarmScreen.worker_frame(FarmScreen.WALK_STEP))


func test_clicking_an_empty_square_without_a_seed_shakes_the_hint_then_settles() -> void:
	assert_float(absf(FarmScreen.shake_offset(FarmScreen.SHAKE_TIME * 0.9))).is_greater(0.0)
	assert_float(absf(FarmScreen.shake_offset(FarmScreen.SHAKE_TIME * 0.5))).is_less_equal(FarmScreen.SHAKE_PX)
	assert_float(FarmScreen.shake_offset(0.0)).is_equal(0.0)


func test_the_seed_pile_on_the_crate_shrinks_as_the_seeds_run_out() -> void:
	assert_int(FarmScreen.pile_stage(0)).is_equal(0)
	assert_int(FarmScreen.pile_stage(3)).is_equal(1)
	assert_int(FarmScreen.pile_stage(FarmScreen.PILE_SOME)).is_equal(2)
	assert_int(FarmScreen.pile_stage(FarmScreen.PILE_LOTS)).is_equal(3)


func test_the_seed_crate_and_its_pile_fit_in_the_seed_box() -> void:
	assert_bool(FarmScreen.SEED_BOX.encloses(FarmScreen.crate_rect())).is_true()
	assert_bool(FarmScreen.SEED_BOX.encloses(FarmScreen.pile_rect())).is_true()


func test_just_clicking_a_ripe_cabbage_says_to_yank_it_and_shakes_the_hint() -> void:
	var save := _ripe()
	var screen := _screen(save)
	screen._press(_at(0))
	screen._release(_at(0))
	assert_int(save.stock).is_equal(0)
	assert_str(screen._msg).is_equal(tr("Grab the cabbage and yank it off its square."))
	assert_float(screen._shake).is_greater(0.0)


func test_the_seed_pack_buttons_are_pixel_plates_like_the_crate() -> void:
	var screen := _screen(_farm())
	for button: Button in screen._seed_buttons:
		assert_object(button.get_theme_stylebox("normal")).is_instanceof(StyleBoxTexture)
		assert_object(button.get_theme_stylebox("pressed")).is_instanceof(StyleBoxTexture)
		assert_int((button.get_node("Row") as HBoxContainer).alignment).is_equal(BoxContainer.ALIGNMENT_CENTER)


func test_seeds_in_a_hands_glove_are_kept_in_the_save_and_go_back_to_the_crate_on_load() -> void:
	var save := _farm()
	save.farm_hands = 1
	save.farm_hand_route = 1
	var workers: Array[FarmScreen.Worker] = []
	FarmScreen.sync_workers(workers, save)
	var total := save.farm_seeds
	for k in 200:
		FarmScreen.work(workers, save, 0.1)
		if workers[0].seeds > 0:
			break
	assert_int(workers[0].seeds).is_greater(0)
	assert_int(save.farm_seeds + save.farm_seeds_carried).is_equal(total)
	# Quit now: the next load has no workers, the glove's seeds are back in the crate.
	FarmScreen.return_carried(save)
	assert_int(save.farm_seeds).is_equal(total)
	assert_int(save.farm_seeds_carried).is_equal(0)


# Golden squares, rot and GREEN THUMB.

func _ripe_square(cards: Array = []) -> SaveGame:
	var save := _farm()
	save.stamped = PackedStringArray(cards)
	save.storage_cap = 200
	save.stock = 0
	FarmScreen.plant(save, 0, 1.0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	return save


func test_a_planted_square_grows_golden_only_with_the_golden_card_and_at_its_chance() -> void:
	var save := _farm()
	FarmScreen.plant(save, 0, 0.0)
	assert_bool(FarmScreen.is_golden(save, 0)).is_false()
	save.stamped.append("golden_cabbage")
	FarmScreen.plant(save, 1, save.golden_chance - 0.001)
	FarmScreen.plant(save, 2, save.golden_chance + 0.001)
	assert_bool(FarmScreen.is_golden(save, 1)).is_true()
	assert_bool(FarmScreen.is_golden(save, 2)).is_false()


func test_golden_squares_start_at_one_in_forty() -> void:
	assert_float(SaveGame.new().golden_chance).is_equal_approx(1.0 / 40.0, 0.0001)


func test_a_harvested_golden_square_puts_golden_units_into_stock_and_is_plain_again() -> void:
	var save := _ripe_square(["golden_cabbage"])
	save.farm_golden.append(0)
	assert_int(FarmScreen.harvest(save, 0)).is_equal(3)
	assert_int(save.stock).is_equal(3)
	assert_int(save.golden_stock).is_equal(3)
	assert_bool(FarmScreen.is_golden(save, 0)).is_false()


func test_before_the_overripe_event_a_ripe_square_waits_forever() -> void:
	var save := _ripe_square()
	FarmScreen.tick(save, FarmScreen.ROT_AFTER * 10.0)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()


func test_after_the_overripe_event_a_ripe_square_rots_three_minutes_after_it_ripened() -> void:
	var save := _ripe_square(["golden_cabbage"])
	save.farm_golden.append(0)
	save.overripe = true
	FarmScreen.tick(save, 179.0)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	FarmScreen.tick(save, 1.0)
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.ROTTEN)
	assert_int(save.farm_rotted).is_equal(1)
	assert_bool(FarmScreen.is_golden(save, 0)).is_false()
	assert_float(FarmScreen.ROT_AFTER).is_equal(180.0)
	assert_float(SaveGame.new().rot_after).is_equal(FarmScreen.ROT_AFTER)


func test_a_longer_rot_delay_keeps_a_ripe_square_ripe_that_long() -> void:
	var save := _ripe_square()
	save.overripe = true
	save.rot_after = 720.0
	assert_int(FarmScreen.tick(save, 719.0)).is_equal(0)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	assert_int(FarmScreen.tick(save, 1.0)).is_equal(1)


func test_a_loaded_square_already_past_its_rot_time_starts_its_wait_again_instead_of_rotting_at_once() -> void:
	var save := _ripe_square()
	save.overripe = true
	save.farm_growth[1] = FarmScreen.GROW_TIME + 400.0  # Saved when squares waited 10 min.
	save.farm_growth[2] = FarmScreen.GROW_TIME + 100.0  # Still inside the new limit: keeps its count.
	FarmScreen.restart_overdue(save)
	assert_float(save.farm_growth[1]).is_equal(FarmScreen.GROW_TIME)
	assert_float(save.farm_growth[2]).is_equal(FarmScreen.GROW_TIME + 100.0)
	assert_int(FarmScreen.tick(save, 1.0)).is_equal(0)
	assert_int(FarmScreen.tick(save, 79.0)).is_equal(1)  # Square 2, on its old count.
	assert_int(FarmScreen.tick(save, 100.0)).is_equal(2)  # Squares 0 and 1, a full wait after loading.


func test_the_rot_tick_reports_how_many_squares_rotted_and_nothing_when_none_did() -> void:
	var save := _ripe_square()
	save.overripe = true
	assert_int(FarmScreen.tick(save, FarmScreen.ROT_AFTER - 1.0)).is_equal(0)
	assert_int(FarmScreen.tick(save, 1.0)).is_equal(1)
	assert_int(FarmScreen.tick(save, 1.0)).is_equal(0)


func test_a_rotten_square_gives_nothing_takes_no_seed_and_no_worker_until_clicked_clear() -> void:
	var save := _farm()
	save.farm_growth[0] = FarmScreen.ROTTEN
	assert_int(FarmScreen.harvest(save, 0)).is_equal(0)
	assert_bool(FarmScreen.plant(save, 0)).is_false()
	assert_bool(FarmScreen.can_work(save, false, 0)).is_false()
	assert_bool(FarmScreen.can_work(save, true, 0)).is_false()
	assert_int(FarmScreen.cursor_for(save, FarmScreen.square(0).get_center(), false)).is_equal(FarmScreen.POINT)
	SaveManager.save = save
	var screen: FarmScreen = auto_free(load("res://entities/farm_screen/farm_screen.tscn").instantiate())
	add_child(screen)
	screen._press(FarmScreen.square(0).get_center())
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.EMPTY)
	assert_bool(FarmScreen.clear_rot(save, 0)).is_false()


func test_green_thumb_doubles_a_hand_harvest_but_not_a_tractors() -> void:
	var save := _ripe_square(["green_thumb"])
	assert_int(FarmScreen.harvest(save, 0, true)).is_equal(6)
	save = _ripe_square(["green_thumb"])
	assert_int(FarmScreen.harvest(save, 0)).is_equal(3)
	save = _ripe_square()
	assert_int(FarmScreen.harvest(save, 0, true)).is_equal(3)


func test_a_ripe_squares_label_shows_what_a_hand_pull_gives_green_thumb_included() -> void:
	assert_str(FarmScreen.ripe_label(_ripe_square())).is_equal("x3")
	assert_str(FarmScreen.ripe_label(_ripe_square(["green_thumb"]))).is_equal("x6")


func test_a_doubled_hand_harvest_waits_while_it_would_overfill_storage() -> void:
	var save := _ripe_square(["green_thumb"])
	save.storage_cap = 5
	assert_int(FarmScreen.harvest(save, 0, true)).is_equal(0)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()


func test_one_in_one_out_replants_a_square_the_player_pulls_by_hand() -> void:
	var save := _ripe_square(["green_thumb"])
	save.hand_replant = 1
	var seeds := save.farm_seeds
	FarmScreen.harvest(save, 0, true)
	assert_float(save.farm_growth[0]).is_equal(0.0)
	assert_int(save.farm_seeds).is_equal(seeds - 1)
	save.farm_seeds = 0
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	FarmScreen.harvest(save, 0, true)
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.EMPTY)


func test_a_tractors_harvest_is_not_replanted_by_one_in_one_out_the_square_waits_for_a_farm_hand() -> void:
	var save := _ripe_squares(1)
	save.hand_replant = 1
	var seeds := save.farm_seeds
	var workers := _crew(save, true)
	assert_bool(_run_until(workers, save, func() -> bool: return save.farm_harvests > 0)).is_true()
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.EMPTY)
	assert_int(save.farm_seeds).is_equal(seeds)
	assert_int(save.hand_planted).is_equal(0)


func test_a_farm_hand_still_plants_the_squares_tractors_empty_when_one_in_one_out_is_owned() -> void:
	var save := _ripe_squares(1)
	save.hand_replant = 1
	save.farm_hands = 1
	save.farm_tractors = 1
	save.farm_hand_route = 1
	save.farm_tractor_route = 1
	var workers: Array[FarmScreen.Worker] = []
	FarmScreen.sync_workers(workers, save)
	assert_bool(_run_until(workers, save, func() -> bool: return save.farm_harvests > 0)).is_true()
	assert_bool(_run_until(workers, save, func() -> bool: return save.farm_hand_planted > 0, 60.0)).is_true()


func test_a_hand_pulled_square_replanted_at_once_counts_as_planted_by_hand() -> void:
	var save := _ripe_squares(1)
	save.hand_replant = 1
	FarmScreen.harvest(save, 0, true)
	assert_int(save.hand_planted).is_equal(1)
	assert_int(save.farm_hand_planted).is_equal(0)


func test_a_hand_harvest_shows_its_units_and_green_thumbs_multiplier_over_the_square() -> void:
	var save := _farm()
	assert_str(FarmScreen.pop_text(3, save)).is_equal("+3")
	save.stamped.append("green_thumb")
	assert_str(FarmScreen.pop_text(6, save)).is_equal("+6  ×2")
	var ripe := _ripe_square(["green_thumb"])
	SaveManager.save = ripe
	var screen: FarmScreen = auto_free(load("res://entities/farm_screen/farm_screen.tscn").instantiate())
	add_child(screen)
	screen._press(FarmScreen.square(0).get_center())
	screen._drag(FarmScreen.square(0).get_center() + Vector2(FarmScreen.PULL_DISTANCE, 0))
	assert_int(ripe.stock).is_equal(6)
	assert_str(screen._pop).is_equal("+6  ×2")
	assert_float(screen._pop_left).is_greater(0.0)


func test_units_harvested_by_hand_and_by_tractor_are_counted_apart() -> void:
	var save := _ripe_squares(3)
	var by_hand := FarmScreen.harvest(save, 0, true)
	var by_tractor := FarmScreen.harvest(save, 1) + FarmScreen.harvest(save, 2)
	assert_int(save.hand_harvested).is_equal(by_hand)
	assert_int(save.tractor_harvested).is_equal(by_tractor)
	assert_int(save.farm_harvests).is_equal(3)


func test_a_seed_the_player_plants_counts_as_planted_by_hand() -> void:
	var save := _farm()
	var screen := _screen(save)
	screen._press(BOX.get_center())
	screen._release(_at(0))
	assert_int(save.hand_planted).is_equal(1)


func test_squares_a_farm_hand_plants_count_as_the_farm_hands() -> void:
	var save := _farm()
	save.farm_hands = 1
	save.farm_hand_route = 1
	var workers: Array[FarmScreen.Worker] = []
	FarmScreen.sync_workers(workers, save)
	for k in 200:
		FarmScreen.work(workers, save, 0.1)
	assert_int(save.farm_hand_planted).is_equal(_planted(save))
	assert_int(save.hand_planted).is_equal(0)


func test_a_bought_farm_loaded_without_its_squares_has_every_square_before_the_first_draw() -> void:
	var save := SaveGame.new()
	save.stamped.append("family_farm")
	save.farm_plots = 8
	_screen(save)
	assert_int(save.farm_growth.size()).is_equal(8)


## A farm screen on a TV (its SubViewport) that is `watched` (rendering: the camera is off the desk)
## or off, showing `save`.
func _tv_screen(save: SaveGame, watched: bool) -> FarmScreen:
	var tv: SubViewport = auto_free(SubViewport.new())
	tv.render_target_update_mode = SubViewport.UPDATE_ALWAYS if watched else SubViewport.UPDATE_DISABLED
	add_child(tv)
	SaveManager.save = save
	var screen: FarmScreen = load("res://entities/farm_screen/farm_screen.tscn").instantiate()
	tv.add_child(screen)
	return screen


## A bought farm of one square with a farm hand and a tractor: with a single square nothing is left
## to chance (which square a worker picks), so two runs can be compared number for number.
func _one_square_farm() -> SaveGame:
	var save := SaveGame.new()
	save.stamped.append("family_farm")
	save.farm_plots = 1
	save.farm_seeds = 20
	save.farm_hands = 1
	save.farm_tractors = 1
	save.storage_cap = 1000
	return save


func test_the_farm_grows_the_same_with_the_tv_off() -> void:
	var runs := []
	for watched: bool in [false, true]:
		var save := _one_square_farm()
		var screen := _tv_screen(save, watched)
		for k in 5400:  # 3 minutes at 30 frames a second.
			screen._process(1.0 / 30.0)
		runs.append([save.farm_harvests, save.stock, save.farm_seeds, save.farm_hand_planted, save.tractor_harvested,
				Array(save.farm_growth), save.farm_seconds])
	assert_int(runs[0][0]).is_greater(2)
	assert_array(runs[0]).is_equal(runs[1])


func test_leaving_the_tv_forgets_what_was_hovered_so_no_stale_hint_shows_on_return() -> void:
	var save := _numbers_farm()
	save.stamped.append("family_farm")  # The farm clock runs.
	var screen := _tv_screen(save, true)
	var motion := InputEventMouseMotion.new()
	motion.position = FarmScreen.bay_rect(0).get_center()
	screen._gui_input(motion)
	assert_bool(screen._hovering).is_true()
	(screen.get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED  # Esc: off the TV.
	screen._process(0.0)
	assert_bool(screen._hovering).is_false()
	assert_str(screen._hover_key).is_empty()


func test_a_farm_nobody_is_looking_at_is_not_redrawn() -> void:
	var screen := _tv_screen(_one_square_farm(), false)
	var draws := [0]
	screen.draw.connect(func() -> void: draws[0] += 1)
	await get_tree().process_frame
	await get_tree().process_frame
	draws[0] = 0  # Its first picture is drawn; from here on the set is off.
	for k in 5:
		await get_tree().process_frame
	assert_int(draws[0]).is_equal(0)


func test_the_picture_is_redrawn_the_moment_the_tv_comes_on() -> void:
	var screen := _tv_screen(_one_square_farm(), false)
	var draws := [0]
	screen.draw.connect(func() -> void: draws[0] += 1)
	for k in 5:
		await get_tree().process_frame
	draws[0] = 0
	(screen.get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await get_tree().process_frame  # The very next frame draws the farm as it is now.
	assert_int(draws[0]).is_greater_equal(1)
	for k in 4:
		await get_tree().process_frame
	assert_int(draws[0]).is_greater_equal(4)  # And every frame after it, while the set is on.


## A farm with `farms` farms owned (none placed yet), squares 0 and 1 planted and ripe, storage roomy.
func _farm_owner(farms := 1, cards: Array = []) -> SaveGame:
	var save := _ripe_squares(2)
	save.stamped = PackedStringArray(cards)
	save.storage_cap = 1000
	for k in farms:
		save.farms_owned.append("site_%d" % k)
	return save


func test_a_bought_farm_turns_one_open_field_of_your_choice_into_a_farm() -> void:
	var save := _farm_owner()
	assert_bool(FarmScreen.place_farm(save, 3)).is_true()
	assert_array(Array(save.farm_squares)).is_equal([3])
	assert_bool(FarmScreen.is_farm(save, 3)).is_true()
	assert_bool(FarmScreen.is_farm(save, 0)).is_false()


func test_a_locked_square_cannot_become_a_farm() -> void:
	var save := _farm_owner()
	assert_bool(FarmScreen.can_become_farm(save, save.farm_plots)).is_false()
	assert_bool(FarmScreen.place_farm(save, save.farm_plots)).is_false()
	assert_bool(FarmScreen.place_farm(save, -1)).is_false()
	assert_bool(save.farm_squares.is_empty()).is_true()


func test_there_are_only_as_many_farm_squares_as_farms_owned() -> void:
	assert_bool(FarmScreen.place_farm(_farm(), 0)).is_false()
	var save := _farm_owner(1)
	assert_bool(FarmScreen.place_farm(save, 0)).is_true()
	assert_bool(FarmScreen.place_farm(save, 1)).is_false()
	assert_int(save.farm_squares.size()).is_equal(1)


func test_a_farm_square_is_fixed_once_placed() -> void:
	var save := _farm_owner(2)
	FarmScreen.place_farm(save, 0)
	assert_bool(FarmScreen.can_become_farm(save, 0)).is_false()
	assert_bool(FarmScreen.place_farm(save, 0)).is_false()
	assert_array(Array(save.farm_squares)).is_equal([0])


func test_a_farm_square_keeps_the_crop_that_was_growing_on_it() -> void:
	var save := _farm_owner(2, ["golden_cabbage"])
	FarmScreen.plant(save, 2, 0.0)
	FarmScreen.tick(save, 12.0)
	FarmScreen.place_farm(save, 2)
	FarmScreen.place_farm(save, 0)
	assert_float(save.farm_growth[2]).is_equal(12.0)
	assert_bool(FarmScreen.is_golden(save, 2)).is_true()
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()


func test_a_farm_square_harvests_ten_times_the_cabbages() -> void:
	var save := _farm_owner()
	FarmScreen.place_farm(save, 0)
	assert_int(FarmScreen.harvest(save, 0)).is_equal(30)
	assert_int(FarmScreen.harvest(save, 1)).is_equal(3)
	assert_int(save.stock).is_equal(33)
	assert_int(save.tractor_harvested).is_equal(33)


func test_on_a_hand_pulled_farm_square_green_thumb_counts_only_by_the_farm_share() -> void:
	var save := _farm_owner(1, ["green_thumb"])
	FarmScreen.place_farm(save, 0)
	assert_int(FarmScreen.harvest(save, 0, true)).is_equal(30)  # Share 0: the farm's ×10 alone.
	assert_int(save.hand_harvested).is_equal(30)
	assert_int(FarmScreen.harvest(save, 1, true)).is_equal(6)  # A plain square keeps the whole ×2.
	save.hand_yield = 3.0
	for share: Array in [[0.25, 45], [0.5, 60], [1.0, 90]]:
		save.farm_hand_share = share[0]
		assert_int(FarmScreen.harvest_yield(save, true, 0)).override_failure_message(str(share)).is_equal(share[1])


func test_a_new_or_old_save_starts_with_no_green_thumb_share_on_farm_squares() -> void:
	assert_float(SaveGame.new().farm_hand_share).is_equal(0.0)
	var save := _farm_owner(1, ["green_thumb"])
	FarmScreen.place_farm(save, 0)
	assert_float(FarmScreen.hand_factor(save, 0)).is_equal(1.0)
	assert_str(FarmScreen.pop_text(30, save, 0)).is_equal("+30  ×1")


func test_a_raised_farm_multiplier_counts_on_every_farm_square() -> void:
	var save := _farm_owner(2)
	FarmScreen.place_farm(save, 0)
	FarmScreen.place_farm(save, 1)
	save.farm_square_mult = 15.0
	assert_int(FarmScreen.harvest(save, 0)).is_equal(45)
	assert_int(FarmScreen.harvest(save, 1)).is_equal(45)


func test_a_golden_farm_square_puts_its_whole_harvest_into_golden_stock() -> void:
	var save := _farm_owner(1, ["golden_cabbage"])
	FarmScreen.plant(save, 2, 0.0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	FarmScreen.place_farm(save, 2)
	assert_int(FarmScreen.harvest(save, 2)).is_equal(30)
	assert_int(save.golden_stock).is_equal(30)


func test_a_farm_harvest_still_needs_room_for_all_of_it_in_storage() -> void:
	var save := _farm_owner()
	save.storage_cap = 20
	FarmScreen.place_farm(save, 0)
	assert_bool(FarmScreen.can_work(save, true, 0)).is_false()
	assert_int(FarmScreen.harvest(save, 0)).is_equal(0)
	assert_int(FarmScreen.harvest(save, 0, true)).is_equal(0)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	assert_bool(FarmScreen.can_work(save, true, 1)).is_true()
	assert_int(FarmScreen.harvest(save, 1)).is_equal(3)


func test_a_tractor_sent_out_harvests_a_farm_square_at_its_multiplier() -> void:
	var save := _farm_owner()
	_permits(save)
	save.farm_growth[1] = FarmScreen.EMPTY
	FarmScreen.place_farm(save, 0)
	save.farm_tractors = 1
	save.farm_tractor_route = 1
	var workers: Array[FarmScreen.Worker] = []
	FarmScreen.sync_workers(workers, save)
	for k in 400:
		FarmScreen.work(workers, save, 0.05)
	assert_int(save.stock).is_equal(30)


func test_a_ripe_farm_squares_label_shows_its_real_harvest() -> void:
	var save := _farm_owner(1, ["green_thumb"])
	FarmScreen.place_farm(save, 0)
	save.farm_hand_share = 1.0
	assert_str(FarmScreen.ripe_label(save, 0)).is_equal("x60")
	assert_str(FarmScreen.ripe_label(save, 1)).is_equal("x6")


func test_the_arrows_show_only_while_a_farm_waits_for_its_field() -> void:
	var save := _farm_owner(0)
	assert_bool(FarmScreen.choosing(save)).is_false()
	assert_bool(FarmScreen.can_become_farm(save, 0)).is_false()
	save.farms_owned.append("site_a")
	assert_bool(FarmScreen.choosing(save)).is_true()
	for i in FarmScreen.MAX_PLOTS:
		assert_bool(FarmScreen.can_become_farm(save, i)).override_failure_message(str(i)).is_equal(i < save.farm_plots)
	FarmScreen.place_farm(save, 2)
	assert_bool(FarmScreen.choosing(save)).is_false()
	assert_bool(FarmScreen.can_become_farm(save, 0)).is_false()


func test_several_farms_waiting_keep_the_arrows_up_until_each_has_its_field() -> void:
	var save := _farm_owner(2)
	FarmScreen.place_farm(save, 0)
	assert_bool(FarmScreen.choosing(save)).is_true()
	assert_bool(FarmScreen.can_become_farm(save, 0)).is_false()
	assert_bool(FarmScreen.can_become_farm(save, 1)).is_true()
	FarmScreen.place_farm(save, 1)
	assert_bool(FarmScreen.choosing(save)).is_false()


func test_while_choosing_a_click_on_an_arrowed_square_places_the_farm_and_does_nothing_else() -> void:
	var save := _farm_owner()
	var screen := _screen(save)
	assert_int(FarmScreen.cursor_for(save, _at(0), false)).is_equal(FarmScreen.POINT)
	screen._press(_at(0))
	assert_bool(FarmScreen.is_farm(save, 0)).is_true()
	assert_int(screen._pull).is_equal(-1)
	screen._drag(_at(0) + Vector2(FarmScreen.PULL_DISTANCE * 2, 0))
	screen._release(_at(0))
	assert_int(save.stock).is_equal(0)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	assert_int(screen._stamp).is_equal(0)
	assert_float(screen._stamp_left).is_greater(0.0)
	# Placed: the next press on it is an ordinary grab again.
	screen._press(_at(0))
	assert_int(screen._pull).is_equal(0)


func test_while_choosing_other_squares_work_as_usual() -> void:
	var save := _farm_owner()
	save.coins = 100000
	var screen := _screen(save)
	screen._press(_at(save.farm_plots))
	assert_int(save.farm_plots).is_equal(5)
	assert_bool(FarmScreen.is_farm(save, 4)).is_false()
	assert_bool(FarmScreen.can_become_farm(save, 4)).is_true()
	screen._press(BOX.get_center())
	screen._release(_at(3))
	assert_float(save.farm_growth[3]).is_equal(0.0)
	assert_bool(FarmScreen.choosing(save)).is_true()


func test_the_last_farm_placed_sends_the_other_arrows_off() -> void:
	var save := _farm_owner(2)
	var screen := _screen(save)
	screen._press(_at(0))
	assert_bool(screen._leaving.is_empty()).is_true()
	screen._press(_at(1))
	assert_array(screen._leaving).is_equal([2, 3])
	assert_float(screen._leave_left).is_greater(0.0)


func test_a_farm_square_draws_the_farm_sprite_of_its_state() -> void:
	var save := _farm_owner(5, ["golden_cabbage"])
	FarmScreen.plant(save, 2, 0.0)
	FarmScreen.tick(save, 4.0)
	save.farm_growth[1] = FarmScreen.ROTTEN
	for i in 4:
		FarmScreen.place_farm(save, i)
	assert_object(FarmScreen.soil_of(save, 3)).is_same(FarmScreen.FARM_SOILS[FarmScreen.soil_variant(3)])
	assert_object(FarmScreen.crop_of(save, 3)).is_null()
	assert_object(FarmScreen.crop_of(save, 0)).is_same(FarmScreen.FARM_CABBAGE)
	assert_object(FarmScreen.crop_of(save, 1)).is_same(FarmScreen.FARM_CABBAGE_ROTTEN)
	assert_object(FarmScreen.crop_of(save, 2)).is_same(FarmScreen.FARM_STAGES[FarmScreen.growth_stage(4.0, FarmScreen.GROW_TIME)])
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	assert_object(FarmScreen.crop_of(save, 2)).is_same(FarmScreen.FARM_CABBAGE_GOLD)


func test_a_plain_square_keeps_its_plain_sprites_next_to_farm_squares() -> void:
	var save := _farm_owner()
	FarmScreen.place_farm(save, 1)
	assert_object(FarmScreen.soil_of(save, 0)).is_same(FarmScreen.SOILS[FarmScreen.soil_variant(0)])
	assert_object(FarmScreen.crop_of(save, 0)).is_same(FarmScreen.CABBAGE_SPRITE)


func test_a_farm_placed_on_a_field_sounds_its_stamp() -> void:
	var real := SaveManager.save
	var screen := _screen(_farm())
	var place := screen.get_node("Place") as AudioStreamPlayer
	assert_object(place.stream).is_not_null()
	assert_bool(place.playing).is_false()
	screen._farm_placed(SaveManager.save, 0)
	assert_bool(place.playing).is_true()
	SaveManager.save = real


## Seed slots (a farm square holds save.farm_slots seeds, each its own batch) and batch harvests.
## A farm on square 0 with `seeds` seeds planted and ripe, squares 1 to 3 empty, a roomy store.
func _seeded_farm(seeds: int, cards: Array = []) -> SaveGame:
	var save := _farm_owner(1, cards)
	save.storage_cap = 100000
	save.farm_seeds = 50
	save.farm_growth[0] = FarmScreen.EMPTY
	save.farm_growth[1] = FarmScreen.EMPTY
	FarmScreen.place_farm(save, 0)
	for k in seeds:
		FarmScreen.plant(save, 0, 1.0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	return save


## Every batch of square `i` harvested (by a tractor's rule), one after the other: the cabbages in all.
func _harvest_all(save: SaveGame, i: int) -> int:
	var total := 0
	for k in 20:
		total += FarmScreen.harvest(save, i)
	return total


func test_a_farm_square_holds_two_seeds() -> void:
	var save := _seeded_farm(0)
	assert_int(save.farm_slots).is_equal(2)
	assert_bool(FarmScreen.plant(save, 0)).is_true()
	assert_bool(FarmScreen.plant(save, 0)).is_true()
	assert_bool(FarmScreen.plant(save, 0)).is_false()
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(2)
	assert_int(save.farm_seeds).is_equal(48)  # One seed from the crate per drop.


func test_a_plain_square_still_holds_one_seed() -> void:
	var save := _seeded_farm(0)
	assert_bool(FarmScreen.plant(save, 1)).is_true()
	assert_bool(FarmScreen.plant(save, 1)).is_false()
	assert_int(FarmScreen.seeds_in(save, 1)).is_equal(1)
	assert_int(FarmScreen.slots_of(save, 1)).is_equal(1)


func test_a_farm_with_one_seed_grows_half_a_full_farms_harvest() -> void:
	var half := _harvest_all(_seeded_farm(1), 0)
	var full := _harvest_all(_seeded_farm(2), 0)
	assert_int(half).is_equal(30)  # 3 cabbages x10, as a farm square gave before it had slots.
	assert_int(full).is_equal(half * 2)


func test_a_farm_with_a_free_slot_takes_a_seed_while_another_batch_is_ripe() -> void:
	var save := _seeded_farm(1)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	assert_bool(FarmScreen.can_sow(save, 0)).is_true()
	assert_bool(FarmScreen.plant(save, 0)).is_true()
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(2)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()  # The ripe batch is still there to take.
	assert_bool(FarmScreen.can_sow(save, 0)).is_false()  # Both slots hold a seed now.


func test_a_seed_planted_late_does_not_slow_the_seeds_already_growing() -> void:
	var save := _seeded_farm(0)
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, 10.0)
	FarmScreen.plant(save, 0)
	assert_array(Array(save.farm_seed_clocks[0])).is_equal([10.0, 0.0])
	assert_float(save.farm_growth[0]).is_equal(10.0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME - 10.0)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()  # The first seed, on time.
	assert_int(FarmScreen.ripe_in(save, 0)).is_equal(1)
	FarmScreen.tick(save, 10.0)
	assert_int(FarmScreen.ripe_in(save, 0)).is_equal(2)  # The second, its own grow time after it went in.


func test_a_ripe_batch_can_be_pulled_while_another_still_grows() -> void:
	var save := _seeded_farm(0)
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME - 5.0)
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, 5.0)
	assert_int(FarmScreen.harvest(save, 0, true)).is_equal(30)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(1)
	assert_float(save.farm_growth[0]).is_equal(5.0)  # The other seed, as far as it had got.
	assert_int(FarmScreen.harvest(save, 0, true)).is_equal(0)  # Not ripe yet.
	FarmScreen.tick(save, FarmScreen.GROW_TIME - 5.0)
	assert_int(FarmScreen.harvest(save, 0, true)).is_equal(30)
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.EMPTY)


func test_a_farm_square_grows_no_golden_seed_until_the_estate_seed_node_is_bought() -> void:
	var save := _seeded_farm(0, ["golden_cabbage"])
	FarmScreen.plant(save, 0, 0.0)
	FarmScreen.plant(save, 2, 0.0)
	assert_array(Array(save.farm_seed_golden[0])).is_equal([0])
	assert_bool(FarmScreen.is_golden(save, 2)).is_true()  # A plain square rolls as before.
	save.farm_bought.append(FarmScreen.FARM_GOLD)
	FarmScreen.plant(save, 0, 0.0)
	assert_array(Array(save.farm_seed_golden[0])).is_equal([0, 1])


func test_a_crop_already_golden_stays_golden_when_its_square_becomes_a_farm() -> void:
	var save := _farm_owner(1, ["golden_cabbage"])
	FarmScreen.plant(save, 2, 0.0)
	FarmScreen.place_farm(save, 2)
	assert_bool(FarmScreen.is_golden(save, 2)).is_true()
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	FarmScreen.harvest(save, 2)
	assert_int(save.golden_stock).is_equal(30)


func test_each_seed_rolls_for_gold_on_its_own() -> void:
	var save := _seeded_farm(0, ["golden_cabbage"])
	save.farm_bought.append(FarmScreen.FARM_GOLD)
	FarmScreen.plant(save, 0, 1.0)
	FarmScreen.plant(save, 0, 0.0)
	assert_array(Array(save.farm_seed_golden[0])).is_equal([0, 1])
	assert_bool(FarmScreen.is_golden(save, 0)).is_false()  # The square shows its oldest seed: plain.
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	assert_int(FarmScreen.harvest(save, 0)).is_equal(30)
	assert_int(save.golden_stock).is_equal(0)
	assert_bool(FarmScreen.is_golden(save, 0)).is_true()  # Now the golden batch is next.
	assert_object(FarmScreen.crop_of(save, 0)).is_same(FarmScreen.FARM_CABBAGE_GOLD)
	assert_int(FarmScreen.harvest(save, 0)).is_equal(30)
	assert_int(save.golden_stock).is_equal(30)  # Only the golden batch's cabbages.
	assert_bool(FarmScreen.is_golden(save, 0)).is_false()


func test_a_farm_square_shows_its_most_advanced_seed_and_the_bar_its_next_to_ripen() -> void:
	var save := _seeded_farm(0)
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, 12.0)
	FarmScreen.plant(save, 0)
	assert_object(FarmScreen.crop_of(save, 0)).is_same(FarmScreen.FARM_STAGES[FarmScreen.growth_stage(12.0, FarmScreen.GROW_TIME)])
	assert_float(FarmScreen.growing_in(save, 0)).is_equal(12.0)
	FarmScreen.tick(save, 18.0)
	assert_object(FarmScreen.crop_of(save, 0)).is_same(FarmScreen.FARM_CABBAGE)
	assert_float(FarmScreen.growing_in(save, 0)).is_equal(18.0)  # Under the ripe heads: the seed still growing.
	FarmScreen.tick(save, 12.0)
	assert_float(FarmScreen.growing_in(save, 0)).is_equal(-1.0)


func test_with_the_estate_rotation_policy_one_in_one_out_replants_the_batch_pulled_from_a_farm_and_the_rest_grow_on() -> void:
	var save := _seeded_farm(0)
	save.hand_replant = 1
	save.farm_bought.append(FarmScreen.FARM_REPLANT)
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, 20.0)
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, 10.0)
	assert_int(FarmScreen.harvest(save, 0, true)).is_equal(30)
	assert_array(Array(save.farm_seed_clocks[0])).is_equal([10.0, 0.0])
	assert_int(save.farm_seeds).is_equal(47)


func test_a_tractor_comes_for_a_farm_as_soon_as_one_batch_is_ripe_and_leaves_the_growing_one() -> void:
	var save := _seeded_farm(0)
	_permits(save)
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, 3.0)
	assert_bool(FarmScreen.can_work(save, true, 0)).is_true()
	assert_float(FarmScreen.stay(save, 0)).is_equal(FarmScreen.TRACTOR_WORK * FarmScreen.FARM_STAY)  # One ripe batch: the whole stay.
	var workers := _crew(save, true)
	assert_bool(_run_until(workers, save, func() -> bool: return save.stock == 30)).is_true()
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(1)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_false()
	assert_float(save.farm_growth[0]).is_equal(3.0)  # Still growing, never set back.
	assert_float(workers[0].busy).is_less_equal(0.0)  # It does not wait on the farm for it.


func test_a_farm_rots_by_its_oldest_batch_and_taking_that_batch_gives_the_rest_their_own_time() -> void:
	var save := _seeded_farm(0)
	save.overripe = true
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, 60.0)
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME + save.rot_after - 61.0)
	assert_int(FarmScreen.harvest(save, 0)).is_equal(30)  # The old batch, a second before it rots.
	assert_int(FarmScreen.tick(save, 30.0)).is_equal(0)  # The younger one has a minute more.
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(1)
	assert_int(FarmScreen.tick(save, 31.0)).is_equal(1)
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.ROTTEN)
	assert_int(save.farm_rotted).is_equal(1)


func test_a_hand_pull_takes_one_batch_of_a_farm_and_the_next_pull_the_next() -> void:
	var save := _seeded_farm(2, ["green_thumb"])
	save.farm_hand_share = 1.0  # GREEN THUMB's whole ×2 on the farm square.
	assert_int(FarmScreen.harvest(save, 0, true)).is_equal(60)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(1)
	assert_int(FarmScreen.harvest(save, 0, true)).is_equal(60)
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.EMPTY)
	assert_int(save.hand_harvested).is_equal(120)


func test_a_tractor_stays_three_times_as_long_on_a_farm_and_unloads_in_batches() -> void:
	var save := _seeded_farm(2)
	_permits(save)
	var workers := _crew(save, true)
	var tractor := workers[0]
	assert_bool(_run_until(workers, save, func() -> bool: return tractor.busy > 0.0)).is_true()
	assert_int(save.stock).is_equal(0)
	# The batches come in evenly over three times a plain square's work: 3 s and 6 s after it pulled up.
	var first := -1.0
	var second := -1.0
	for k in 200:
		FarmScreen.work(workers, save, 0.05)
		if first < 0.0 and save.stock == 30:
			first = (k + 1) * 0.05
		if second < 0.0 and save.stock == 60:
			second = (k + 1) * 0.05
	var whole := FarmScreen.TRACTOR_WORK * FarmScreen.FARM_STAY
	assert_float(whole).is_equal(FarmScreen.TRACTOR_WORK * 3.0)
	assert_float(first).is_equal_approx(whole / 2.0, 0.11)
	assert_float(second).is_equal_approx(whole, 0.11)
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.EMPTY)


func test_a_tractor_takes_as_long_on_a_farm_with_one_seed_as_on_a_full_one() -> void:
	assert_float(FarmScreen.stay(_seeded_farm(1), 0)).is_equal(FarmScreen.TRACTOR_WORK * FarmScreen.FARM_STAY)
	assert_float(FarmScreen.stay(_seeded_farm(2), 0) * 2.0).is_equal(FarmScreen.TRACTOR_WORK * FarmScreen.FARM_STAY)
	assert_float(FarmScreen.stay(_seeded_farm(2), 1)).is_equal(FarmScreen.TRACTOR_WORK)


func test_a_tractor_leaves_a_farm_when_its_next_batch_does_not_fit_and_the_rest_stays_ripe() -> void:
	var save := _seeded_farm(2)
	_permits(save)
	save.storage_cap = 45  # Room for one batch of 30, not two.
	var workers := _crew(save, true)
	_run_until(workers, save, func() -> bool: return false, 20.0)
	assert_int(save.stock).is_equal(30)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(1)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	assert_float(workers[0].busy).is_less_equal(0.0)  # It is not standing there waiting.


func test_a_farm_hand_plants_one_seed_per_trip_so_a_farm_takes_it_two() -> void:
	var save := _seeded_farm(0)
	_permits(save)
	for i in range(1, save.farm_plots):
		FarmScreen.plant(save, i)  # Only the farm is left to plant.
	var workers := _crew(save, false)
	save.farm_hand_speed = 3.0  # Back with the second seed before the first is ripe.
	var most := 0
	for k in 1200:
		FarmScreen.work(workers, save, 0.05)
		most = maxi(most, workers[0].seeds)
	assert_int(most).is_equal(1)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(2)
	assert_int(save.farm_hand_planted).is_equal(2)


func test_on_farm_rounds_a_farm_hand_plants_farm_squares_before_plain_ones() -> void:
	var save := _seeded_farm(0)
	_permits(save)
	for k in 30:
		assert_int(FarmScreen.target_for(save, false, 2, [])).is_equal(0)
	FarmScreen.plant(save, 0)
	assert_int(FarmScreen.target_for(save, false, 2, [])).is_equal(0)  # A slot is still free.
	FarmScreen.plant(save, 0)
	assert_int(FarmScreen.target_for(save, false, 2, [])).is_greater(0)  # Full: on to the plain squares.


func test_the_farm_square_shows_how_many_seeds_it_holds() -> void:
	var save := _seeded_farm(0)
	assert_str(FarmScreen.seed_label(save, 0)).is_equal("0/2")
	FarmScreen.plant(save, 0)
	assert_str(FarmScreen.seed_label(save, 0)).is_equal("1/2")
	FarmScreen.plant(save, 0)
	assert_str(FarmScreen.seed_label(save, 0)).is_equal("2/2")
	assert_str(FarmScreen.seed_label(save, 1)).is_equal("")  # A plain square shows no count.


func test_the_farm_squares_number_puts_its_ripe_batches_in_front() -> void:
	var save := _seeded_farm(0)
	save.farm_slots = 4
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	FarmScreen.plant(save, 0)
	FarmScreen.plant(save, 0)
	assert_str(FarmScreen.seed_label(save, 0)).is_equal("1/3/4")  # One ripe of three planted in four slots.
	FarmScreen.harvest(save, 0)
	assert_str(FarmScreen.seed_label(save, 0)).is_equal("2/4")  # None ripe: planted of slots.


func test_the_farm_squares_count_goes_down_as_its_batches_are_harvested() -> void:
	var save := _seeded_farm(2)
	assert_str(FarmScreen.seed_label(save, 0)).is_equal("2/2/2")
	FarmScreen.harvest(save, 0)
	assert_str(FarmScreen.seed_label(save, 0)).is_equal("1/1/2")
	FarmScreen.harvest(save, 0)
	assert_str(FarmScreen.seed_label(save, 0)).is_equal("0/2")


func test_seed_beds_let_a_farm_square_hold_more_seeds() -> void:
	var save := _seeded_farm(0)
	save.farm_slots = 4
	for k in 4:
		assert_bool(FarmScreen.plant(save, 0)).is_true()
	assert_bool(FarmScreen.plant(save, 0)).is_false()
	assert_str(FarmScreen.seed_label(save, 0)).is_equal("4/4")
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	assert_int(_harvest_all(save, 0)).is_equal(120)


func test_a_rotten_farm_loses_its_seeds() -> void:
	var save := _seeded_farm(2)
	save.overripe = true
	FarmScreen.tick(save, save.rot_after + 1.0)
	assert_float(save.farm_growth[0]).is_equal(FarmScreen.ROTTEN)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(0)
	FarmScreen.clear_rot(save, 0)
	assert_str(FarmScreen.seed_label(save, 0)).is_equal("0/2")


func test_an_old_saves_farm_square_starts_with_what_it_had_planted_and_two_slots() -> void:
	var save := _farm()
	save.farms_owned = PackedStringArray(["site_a", "site_b"])
	save.farm_squares = PackedInt32Array([0, 1])  # Placed before seeds were counted.
	save.farm_growth[0] = 12.0
	FarmScreen.ensure(save)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(1)
	assert_int(FarmScreen.seeds_in(save, 1)).is_equal(0)
	assert_int(FarmScreen.slots_of(save, 0)).is_equal(2)
	assert_float(save.farm_growth[0]).is_equal(12.0)
	assert_bool(FarmScreen.can_sow(save, 0)).is_true()  # Its second slot is free.
	assert_str(FarmScreen.seed_label(save, 1)).is_equal("0/2")


func test_an_old_saves_single_clock_becomes_one_clock_per_seed() -> void:
	var save := _farm()
	save.stamped.append("golden_cabbage")
	save.farms_owned = PackedStringArray(["site_a", "site_b", "site_c"])
	save.farm_squares = PackedInt32Array([0, 1, 2])
	save.farm_square_seeds = PackedInt32Array([3, 2, 0])  # Saved when a square had one clock for all its seeds.
	save.farm_slots = 4
	save.storage_cap = 1000
	save.farm_growth[0] = 12.0
	save.farm_growth[1] = FarmScreen.GROW_TIME
	save.farm_golden.append(1)
	FarmScreen.ensure(save)
	assert_array(Array(save.farm_seed_clocks[0])).is_equal([12.0, 12.0, 12.0])  # No growth lost.
	assert_array(Array(save.farm_seed_clocks[1])).is_equal([FarmScreen.GROW_TIME, FarmScreen.GROW_TIME])
	assert_array(Array(save.farm_seed_golden[1])).is_equal([1, 1])  # The golden square's seeds stay golden.
	assert_bool(save.farm_seed_clocks[2].is_empty()).is_true()
	assert_float(save.farm_growth[0]).is_equal(12.0)
	assert_int(_harvest_all(save, 1)).is_equal(60)
	assert_int(save.golden_stock).is_equal(60)
	FarmScreen.ensure(save)  # Only once.
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(3)
	assert_bool(FarmScreen.can_sow(save, 0)).is_true()  # From here on a new seed has its own clock.
	FarmScreen.plant(save, 0)
	assert_array(Array(save.farm_seed_clocks[0])).is_equal([12.0, 12.0, 12.0, 0.0])


func test_per_seed_clocks_survive_saving_and_loading() -> void:
	var save := _seeded_farm(0, ["golden_cabbage"])
	save.farm_bought.append(FarmScreen.FARM_GOLD)
	FarmScreen.plant(save, 0, 1.0)
	FarmScreen.tick(save, 7.0)
	FarmScreen.plant(save, 0, 0.0)
	var path := "user://clocks_test.tres"
	assert_int(ResourceSaver.save(save, path)).is_equal(OK)
	var back := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	DirAccess.remove_absolute(path)
	assert_array(Array(back.farm_seed_clocks[0])).is_equal([7.0, 0.0])
	assert_array(Array(back.farm_seed_golden[0])).is_equal([0, 1])


func test_a_field_made_a_farm_keeps_the_seed_growing_on_it_as_its_first() -> void:
	var save := _farm_owner(2)
	save.farm_growth[1] = FarmScreen.EMPTY
	FarmScreen.place_farm(save, 0)
	FarmScreen.place_farm(save, 1)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(1)
	assert_int(FarmScreen.seeds_in(save, 1)).is_equal(0)


func test_the_screen_draws_a_farm_with_its_seed_count_without_errors() -> void:
	var real := SaveManager.save
	var save := _seeded_farm(1)
	save.stamped.append("family_farm")
	var screen := _screen(save)
	screen.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_str(FarmScreen.seed_label(SaveManager.save, 0)).is_equal("1/1/2")
	SaveManager.save = real


func test_a_tractor_loading_a_batch_off_a_farm_square_is_heard_and_a_plain_harvest_is_not() -> void:
	var save := _seeded_farm(2)
	_permits(save)
	var workers := _crew(save, true)
	var heard := [false]
	var at_work := [false]
	_run_until(workers, save, func() -> bool:
		var loading := FarmScreen.farms_loading(workers, save)
		at_work[0] = at_work[0] or loading.has(0)
		FarmScreen.work(workers, save, 0.05)
		heard[0] = heard[0] or FarmScreen.batch_loaded(loading, save)
		return heard[0], 60.0)
	assert_bool(at_work[0]).is_true()
	assert_bool(heard[0]).is_true()
	# A plain square under a tractor is not a farm's batch.
	var plain := _ripe_squares(1)
	assert_dict(FarmScreen.farms_loading(_crew(plain, true), plain)).is_empty()
	assert_bool(FarmScreen.batch_loaded({}, plain)).is_false()


func test_a_seed_planted_onto_a_farm_square_that_already_holds_one_ticks() -> void:
	var save := _seeded_farm(0)
	assert_bool(FarmScreen.stacks(save, 0)).is_false()  # The farm's first seed: the usual thump.
	FarmScreen.plant(save, 0, 1.0)
	assert_bool(FarmScreen.stacks(save, 0)).is_true()
	assert_bool(FarmScreen.stacks(save, 1)).is_false()  # A plain square never stacks.
	FarmScreen.plant(save, 1, 1.0)
	assert_bool(FarmScreen.stacks(save, 1)).is_false()


## ESTATE PLANTING PERMIT / HARVEST LICENCE (CH2): the workers keep off farm squares until bought.
func _permits(save: SaveGame) -> void:
	save.farm_bought.append_array([FarmScreen.PLANT_PERMIT, FarmScreen.HARVEST_LICENCE])


func test_farm_hands_leave_farm_squares_to_the_player_until_the_estate_planting_permit_is_bought() -> void:
	var save := _seeded_farm(0)
	for i in [1, 2, 3]:
		FarmScreen.plant(save, i)
	assert_bool(FarmScreen.can_work(save, false, 0)).is_false()
	assert_int(FarmScreen.target_for(save, false, 2, [])).is_equal(-1)
	assert_bool(FarmScreen.plant(save, 0)).is_true()  # The player still can.
	save.farm_bought.append(FarmScreen.PLANT_PERMIT)
	assert_bool(FarmScreen.can_work(save, false, 0)).is_true()
	assert_int(FarmScreen.target_for(save, false, 1, [])).is_equal(0)


func test_a_farm_hand_with_seeds_and_only_farm_squares_free_goes_home_and_puts_them_back() -> void:
	var save := _seeded_farm(0)
	for i in [1, 2, 3]:
		FarmScreen.plant(save, i)
	var workers := _crew(save, false)
	var hand := workers[0]
	hand.seeds = 2
	save.farm_seeds -= 2
	save.farm_seeds_carried = 2
	assert_bool(_run_until(workers, save, func() -> bool: return hand.seeds == 0)).is_true()
	assert_bool(FarmScreen.indoors(hand)).is_true()
	assert_int(save.farm_seeds).is_equal(50 - 3)  # The three plain squares' seeds only.
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(0)
	FarmScreen.work(workers, save, 5.0)
	assert_int(hand.target).is_equal(-1)  # It waits in the hut, no trip to the crate.


func test_with_the_planting_permit_a_farm_hand_plants_the_farm_square() -> void:
	var save := _seeded_farm(0)
	for i in [1, 2, 3]:
		FarmScreen.plant(save, i)
	save.farm_bought.append(FarmScreen.PLANT_PERMIT)
	var workers := _crew(save, false)
	assert_bool(_run_until(workers, save, func() -> bool: return FarmScreen.seeds_in(save, 0) > 0)).is_true()


func test_tractors_leave_ripe_farm_squares_to_the_player_until_the_estate_harvest_licence_is_bought() -> void:
	var save := _seeded_farm(1)
	assert_bool(FarmScreen.is_ripe(save, 0)).is_true()
	assert_bool(FarmScreen.can_work(save, true, 0)).is_false()
	var workers := _crew(save, true)
	assert_bool(_run_until(workers, save, func() -> bool: return save.farm_harvests > 0, 10.0)).is_false()
	save.farm_bought.append(FarmScreen.HARVEST_LICENCE)
	assert_bool(FarmScreen.can_work(save, true, 0)).is_true()
	assert_bool(_run_until(workers, save, func() -> bool: return save.farm_harvests > 0)).is_true()


## COMPOST DETAIL (CH2): farm hands clear a rotten square and plant it again.
func test_with_compost_detail_a_farm_hand_clears_a_rotten_square_and_plants_it() -> void:
	var save := _farm()
	for i in [1, 2, 3]:
		FarmScreen.plant(save, i)
	save.farm_growth[0] = FarmScreen.ROTTEN
	save.farm_bought.append(FarmScreen.COMPOST)
	assert_bool(FarmScreen.can_work(save, false, 0)).is_true()
	assert_bool(FarmScreen.can_work(save, true, 0)).is_false()
	var workers := _crew(save, false)
	assert_bool(_run_until(workers, save, func() -> bool: return save.farm_growth[0] >= 0.0)).is_true()
	assert_int(save.farm_hand_planted).is_equal(1)


func _two_ripe_batches_with_one_in_one_out() -> SaveGame:
	var save := _seeded_farm(0)
	save.hand_replant = 1
	FarmScreen.plant(save, 0)
	FarmScreen.plant(save, 0)
	FarmScreen.tick(save, FarmScreen.GROW_TIME)
	return save


func test_with_one_in_one_out_a_hand_pull_that_leaves_a_farm_square_seeds_behind_replants_nothing() -> void:
	var save := _two_ripe_batches_with_one_in_one_out()
	var seeds := save.farm_seeds
	assert_int(FarmScreen.harvest(save, 0, true)).is_greater(0)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(1)
	assert_int(save.farm_seeds).is_equal(seeds)


func test_with_one_in_one_out_the_hand_pull_that_empties_a_farm_square_replants_one_seed() -> void:
	var save := _two_ripe_batches_with_one_in_one_out()
	var seeds := save.farm_seeds
	FarmScreen.harvest(save, 0, true)
	assert_int(FarmScreen.harvest(save, 0, true)).is_greater(0)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(1)
	assert_int(save.farm_seeds).is_equal(seeds - 1)
	assert_int(save.hand_planted).is_equal(1)


func test_without_one_in_one_out_the_hand_pull_that_empties_a_farm_square_replants_nothing() -> void:
	var save := _two_ripe_batches_with_one_in_one_out()
	save.hand_replant = 0
	FarmScreen.harvest(save, 0, true)
	FarmScreen.harvest(save, 0, true)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(0)


func test_with_the_estate_rotation_policy_every_hand_pull_from_a_farm_square_replants_one_seed() -> void:
	var save := _two_ripe_batches_with_one_in_one_out()
	save.farm_bought.append(FarmScreen.FARM_REPLANT)
	var seeds := save.farm_seeds
	FarmScreen.harvest(save, 0, true)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(2)
	FarmScreen.harvest(save, 0, true)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(2)
	assert_int(save.farm_seeds).is_equal(seeds - 2)


func test_with_an_empty_crate_the_last_hand_pull_from_a_farm_square_replants_nothing() -> void:
	var save := _two_ripe_batches_with_one_in_one_out()
	save.farm_bought.append(FarmScreen.FARM_REPLANT)
	save.farm_seeds = 0
	FarmScreen.harvest(save, 0, true)
	FarmScreen.harvest(save, 0, true)
	assert_int(FarmScreen.seeds_in(save, 0)).is_equal(0)
	assert_int(save.hand_planted).is_equal(0)


func test_the_farm_and_its_workers_stand_still_once_the_gun_is_bought() -> void:
	var save := SaveGame.new()
	save.stamped.append("family_farm")
	assert_bool(FarmScreen.runs(save)).is_true()
	save.stamped.append(FarmScreen.Events.GUN_CARD)
	assert_bool(FarmScreen.runs(save)).is_false()


func test_each_body_converted_raises_farm_yield_one_percent() -> void:
	var save := _farm()
	save.farm_squares = PackedInt32Array([0])
	save.farm_square_mult = 1000.0
	var base := FarmScreen.harvest_yield(save, false, 0)
	save.bodies_converted = 30
	assert_int(FarmScreen.harvest_yield(save, false, 0)).is_equal(base)  # Not before ORBITAL ALLOTMENTS.
	save.stamped.append(FarmScreen.ALLOT_CARD)
	assert_int(FarmScreen.harvest_yield(save, false, 0)).is_equal(roundi(base * 1.30))
	save.bodies_converted = 33
	assert_int(FarmScreen.harvest_yield(save, false, 0)).is_equal(roundi(base * 1.33))
	TranslationServer.set_locale("en")  # Put back in after_test.
	assert_str(FarmScreen.universe_yield_text(save)).is_equal("UNIVERSE YIELD +33%")
	save.survey_tree = {allot = 1}  # ALLOTMENT YIELD I: the rate ×1.6.
	assert_int(FarmScreen.harvest_yield(save, false, 0)).is_equal(roundi(base * (1.0 + 0.016 * 33)))


func test_orbital_allotments_is_felt_from_the_day_it_is_stamped() -> void:
	# Dealt at 9 planets: about ten bodies are ours when it is bought, +10% at once and +25% by early GALAXY.
	var save := _farm()
	save.stamped.append(FarmScreen.ALLOT_CARD)
	save.bodies_converted = 10
	assert_float(FarmScreen.allotment_bonus(save)).is_greater_equal(0.1)
	save.bodies_converted = 25
	assert_float(FarmScreen.allotment_bonus(save)).is_greater_equal(0.25)


func test_a_ripe_farm_squares_chapter_4_harvest_prints_short_like_every_count() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var save := _farm_owner(1, ["green_thumb"])
	FarmScreen.place_farm(save, 0)
	save.farm_square_mult = 900.0  # Far past the last ENRICHED SOIL.
	var label := FarmScreen.ripe_label(save, 0)
	assert_str(label).ends_with("K")
	assert_int(label.length()).is_less_equal(6)
	TranslationServer.set_locale(locale)


func test_picking_a_seed_out_of_the_box_rattles_dry_seeds() -> void:
	var screen := _screen(_farm())
	var pick: AudioStreamPlayer = screen.get_node("SeedPick")
	_assert_takes(pick, "farm_seed_pick_", 2)
	screen._press(BOX.get_center())
	assert_bool(pick.playing).is_true()


func test_a_seed_let_go_off_the_field_rattles_back_into_the_box() -> void:
	var screen := _screen(_farm())
	var back: AudioStreamPlayer = screen.get_node("SeedBack")
	screen._press(BOX.get_center())
	screen._release(Vector2(-100, -100))
	assert_bool(back.playing).is_false()  # Not before it lands.
	_step(FarmScreen.SEED_BACK + 0.01)
	assert_bool(back.playing).is_true()


func test_a_cabbage_let_go_before_it_comes_out_thumps_back_into_the_soil() -> void:
	var screen := _screen(_ripe())
	var thump: AudioStreamPlayer = screen.get_node("SoilThump")
	_assert_takes(thump, "farm_soil_thump_", 2)
	screen._press(_at(0))
	assert_bool(thump.playing).is_false()
	screen._release(_at(0))
	assert_bool(thump.playing).is_true()


func test_a_square_cleared_out_of_order_sounds_the_refusal() -> void:
	var save := _farm()
	var screen := _screen(save)
	var denied: AudioStreamPlayer = screen.get_node("Denied")
	screen._press(_at(save.farm_plots + 1))
	assert_bool(denied.playing).is_true()


func test_clicking_an_empty_square_without_a_seed_sounds_the_refusal() -> void:
	var screen := _screen(_farm())
	var denied: AudioStreamPlayer = screen.get_node("Denied")
	screen._press(_at(0))
	assert_bool(denied.playing).is_true()


func test_farm_purchases_ring_their_own_till_not_the_desk_coin() -> void:
	var screen := _screen(_farm())
	assert_str((screen.get_node("Buy") as AudioStreamPlayer).stream.resource_path).ends_with("farm_buy.wav")


# --- A field bought: its arrival and the refusals (cosmetic; the save changes at the click) ---

func test_clearing_a_plot_charges_exactly_its_price_and_the_next_square_is_clearable_at_once() -> void:
	var save := _farm()
	save.coins = 10000
	var screen := _screen(save)
	var price := FarmScreen.plot_price(save)
	screen._press(FarmScreen.square(4).get_center())
	assert_int(save.coins).is_equal(10000 - price)
	assert_int(save.farm_plots).is_equal(5)
	assert_float(screen._cleared_t).is_equal(0.0)  # Its arrival has only begun...
	var next := FarmScreen.plot_price(save)
	screen._press(FarmScreen.square(5).get_center())  # ...and the next square already takes the click.
	assert_int(save.farm_plots).is_equal(6)
	assert_int(save.coins).is_equal(10000 - price - next)


func test_a_cleared_field_prints_in_then_the_next_square_powers_on_with_one_relay_tick() -> void:
	var save := _farm()
	save.coins = 10000
	var screen := _screen(save)
	screen._press(FarmScreen.square(4).get_center())
	assert_int(screen._cleared).is_equal(4)
	assert_int(screen._cleared_next).is_equal(5)
	var tick := screen.get_node("PowerOn") as AudioStreamPlayer
	screen._step_reactions(FarmScreen.TRACE_AT + FarmScreen.TRACE_TIME - 0.01)
	assert_bool(tick.playing).is_false()  # The signal is still on its way.
	screen._step_reactions(0.02)
	assert_bool(tick.playing).is_true()
	tick.stop()
	screen._step_reactions(0.1)
	assert_bool(tick.playing).is_false()  # Once.
	screen._step_reactions(FarmScreen.arrival_time())
	assert_float(screen._cleared_t).is_equal(-1.0)


func test_the_last_square_cleared_sends_no_signal_on() -> void:
	var save := _farm()
	save.farm_plots = FarmScreen.MAX_PLOTS - 1
	FarmScreen.ensure(save)
	save.coins = 10000000
	var screen := _screen(save)
	screen._press(FarmScreen.square(FarmScreen.MAX_PLOTS - 1).get_center())
	assert_int(save.farm_plots).is_equal(FarmScreen.MAX_PLOTS)
	assert_int(screen._cleared_next).is_equal(-1)


func test_a_field_arrives_in_about_a_second() -> void:
	assert_float(FarmScreen.arrival_time()).is_between(0.8, 1.3)


func test_a_field_prints_in_whole_rows_from_nothing_to_all_of_it() -> void:
	var side := FarmScreen.square(0).size.y
	assert_float(FarmScreen.printed(0.0, side)).is_equal(0.0)
	assert_float(FarmScreen.printed(FarmScreen.PRINT_AT + FarmScreen.PRINT_TIME, side)).is_equal(1.0)
	var last := 0.0
	for k in 20:
		var done := FarmScreen.printed(FarmScreen.PRINT_AT + FarmScreen.PRINT_TIME * k / 20.0, side)
		assert_float(done).is_greater_equal(last)
		var rows := done * side / FarmScreen.PRINT_ROW
		assert_float(absf(rows - roundf(rows))).is_less(0.001)
		last = done


func test_the_signal_runs_from_the_cleared_square_to_the_next_one_along_the_gaps() -> void:
	for pair: Array in [[4, 5], [5, 6], [11, 12]]:
		var path := FarmScreen.trace_path(pair[0], pair[1])
		var from := FarmScreen.square(pair[0]).grow(1.0)
		var to := FarmScreen.square(pair[1]).grow(1.0)
		assert_bool(from.has_point(path[0])).is_true()
		assert_bool(to.has_point(path[path.size() - 1])).is_true()
		assert_bool(path[0].is_equal_approx(FarmScreen.path_part(path, 0.0)[0])).is_true()
		var whole := FarmScreen.path_part(path, 1.0)
		assert_bool(whole[whole.size() - 1].is_equal_approx(path[path.size() - 1])).is_true()


func test_the_next_square_powers_on_dark_first_then_flickers_and_stays_on() -> void:
	assert_bool(FarmScreen.flicker_lit(-0.1)).is_false()
	assert_bool(FarmScreen.flicker_lit(0.01)).is_false()
	assert_bool(FarmScreen.flicker_lit(DigitalReadout.FLICKER[0] + 0.01)).is_true()
	assert_bool(FarmScreen.flicker_lit(5.0)).is_true()


func test_a_count_rolls_up_from_the_old_figure_and_lands_on_the_new_never_past_it() -> void:
	var last := 300
	for k in 11:
		var shown := FarmScreen.rolled(300, 396, k / 10.0)
		assert_int(shown).is_between(last, 396)
		last = shown
	assert_int(FarmScreen.rolled(300, 396, 1.0)).is_equal(396)


func test_a_refused_plot_charges_nothing_and_shakes_a_few_pixels_for_a_fifth_of_a_second() -> void:
	var save := _farm()
	save.coins = 10
	var screen := _screen(save)
	screen._press(FarmScreen.square(4).get_center())
	assert_int(save.coins).is_equal(10)
	assert_int(save.farm_plots).is_equal(4)
	assert_int(screen._refused).is_equal(4)
	assert_float(FarmScreen.REFUSE_TIME).is_between(0.15, 0.25)
	for k in 21:
		assert_float(absf(FarmScreen.refuse_offset(FarmScreen.REFUSE_TIME * k / 20.0))).is_less_equal(FarmScreen.REFUSE_PX)
	assert_float(FarmScreen.refuse_offset(0.0)).is_equal(0.0)
	screen._step_reactions(FarmScreen.REFUSE_TIME)
	assert_float(screen._refuse_left).is_equal(0.0)


func test_a_square_out_of_order_shakes_too() -> void:
	var save := _farm()
	save.coins = 10000
	var screen := _screen(save)
	screen._press(FarmScreen.square(9).get_center())
	assert_int(screen._refused).is_equal(9)
	assert_int(save.coins).is_equal(10000)


func test_a_seed_pack_charges_exactly_its_price_and_the_count_rolls_up_to_the_true_count() -> void:
	var save := _farm()
	save.coins = 1000
	var screen := _screen(save)
	screen._buy_seeds(0)
	assert_int(save.coins).is_equal(1000 - FarmScreen.seed_price(0, save))
	assert_int(save.farm_seeds).is_equal(20)
	assert_int(screen.seeds_shown(save)).is_equal(10)  # Rolling from the old count...
	screen._step_reactions(FarmScreen.ROLL_TIME / 2.0)
	assert_int(screen.seeds_shown(save)).is_between(11, 20)
	screen._step_reactions(FarmScreen.ROLL_TIME)
	assert_int(screen.seeds_shown(save)).is_equal(20)  # ...to the true one.


func test_a_refused_seed_pack_charges_nothing_shakes_and_settles_back_in_place() -> void:
	var save := _farm()
	save.coins = 1
	var screen := _screen(save)
	screen._buy_seeds(1)
	assert_int(save.coins).is_equal(1)
	var tween: Tween = screen._pack_tweens[1]
	assert_object(tween).is_not_null()
	tween.custom_step(1.0)
	var row := screen.get_node("Packs/Seeds1/Row") as Control
	assert_float(row.position.x).is_equal(0.0)
	assert_bool((row.get_node("Price") as Label).get_theme_color("font_color").is_equal_approx(FarmScreen.PACK_INK)).is_true()


func test_buying_on_the_screen_tells_the_set_so_its_glass_can_flash() -> void:
	var save := _farm()
	save.coins = 10000
	var screen := _screen(save)
	var heard := [0]
	screen.purchased.connect(func() -> void: heard[0] += 1)
	screen._buy_seeds(0)
	screen._press(FarmScreen.square(4).get_center())
	assert_int(heard[0]).is_equal(2)
	save.coins = 0
	screen._buy_seeds(0)
	screen._press(FarmScreen.square(5).get_center())
	assert_int(heard[0]).is_equal(2)  # A refusal is no buy.


func test_the_seed_packs_and_the_auto_seed_switch_keep_their_own_sounds_without_the_shared_button_feel() -> void:
	var screen := _screen(_farm())
	for path: String in ["Packs/Seeds0", "Packs/Seeds1", "AutoSeed"]:
		assert_bool(screen.get_node(path).get_meta(&"feel_off", false)).override_failure_message(path).is_true()


func test_hovering_the_next_plot_eases_its_glow_in_and_ticks_once() -> void:
	var screen := _screen(_farm())
	var tick := screen.get_node("PlotHover") as AudioStreamPlayer
	assert_float(tick.volume_db).is_less_equal(-14.0)  # Hovers are almost silent.
	screen._hover_plot(true)
	assert_bool(tick.playing).is_true()
	tick.stop()
	screen._hover_plot(true)
	assert_bool(tick.playing).is_false()
	screen._glow_tween.custom_step(1.0)
	assert_float(screen._glow).is_equal(1.0)
	screen._hover_plot(false)
	screen._glow_tween.custom_step(1.0)
	assert_float(screen._glow).is_equal(0.0)


func test_the_money_on_the_tv_rolls_to_a_new_total_and_ends_exactly_on_it() -> void:
	var save := SaveGame.new()
	save.stamped.append("family_farm")
	save.coins = 5000
	var screen := _screen(save)
	assert_int(screen._money.value()).is_equal(5000)  # The first draw: no roll up from 0.
	screen._process(0.0)
	save.coins = 1234
	screen._process(0.0)
	assert_bool(screen._money.rolling()).is_true()  # Rolls, no jump.
	screen._money._roll.custom_step(1.0)
	assert_int(screen._money.value()).is_equal(1234)


func test_the_fields_channel_shows_the_findings_total_beside_the_money_and_follows_it() -> void:
	var save := SaveGame.new()
	save.stamped.append("family_farm")
	save.findings = 4200
	var screen := _screen(save)
	assert_int(screen._findings.value()).is_equal(4200)  # The first draw: no roll up from 0.
	assert_str(FarmScreen.findings_text(4200)).is_equal("¶" + Num.text(4200))
	screen._process(0.0)
	save.findings = 5000
	screen._process(0.0)
	assert_bool(screen._findings.rolling()).is_true()  # Rolls like the money, no jump.
	screen._findings._roll.custom_step(1.0)
	assert_int(screen._findings.value()).is_equal(5000)
	# Printed like the Findings counter and CH2's budget line: its Oswald Bold, its cream (not a saturated colour).
	var tree: FarmTree = auto_free(load("res://entities/farm_tree/farm_tree.tscn").instantiate())
	var face := screen.findings_font as FontVariation
	assert_str(face.base_font.resource_path).is_equal("res://assets/fonts/oswald_font.tres")
	assert_int(face.variation_opentype.get(TextServerManager.get_primary_interface().name_to_tag("wght"))).is_equal(700)
	assert_that(screen.findings_color).is_equal(tree.findings_color)
	assert_float(screen.findings_color.s).is_less(0.2)


func test_the_status_row_with_the_findings_total_fits_in_every_language() -> void:
	var save := _farm()
	save.stamped.append_array([FarmScreen.STATUS_CARD, FarmScreen.ALLOT_CARD])
	save.farm_seeds = 9999
	save.stock = 999_900
	save.storage_cap = 999_900
	save.bodies_converted = 999
	var face := FarmScreen.screen_font()
	var screen := _screen(save)
	var least := ceili(32 * FitLabel.READABLE)
	for lang: String in GameLocales.all():
		TranslationServer.set_locale(lang)
		var gap := FarmScreen.yield_gap(save, face, screen.findings_font, 999_900_000, 999_900)
		var said := FarmScreen.universe_yield_text(save)
		var px := Num.fit_size(face, said, gap.y - gap.x, 32)
		assert_int(px).override_failure_message("%s: %s at %d px" % [lang, said, px]).is_greater_equal(least)
		assert_float(face.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) \
				.override_failure_message("%s: %s" % [lang, said]).is_less_equal(gap.y - gap.x)


func test_ripening_flashes_faintly_and_briefly_and_the_cabbage_settles_to_full_size() -> void:
	assert_float(FarmScreen.ripe_flash(0.0)).is_less_equal(0.5)  # Faint: never the full phosphor.
	assert_float(FarmScreen.RIPE_FLASH_TIME).is_less_equal(0.25)  # Short.
	assert_float(FarmScreen.ripe_flash(FarmScreen.RIPE_FLASH_TIME)).is_equal(0.0)
	assert_float(FarmScreen.ripe_scale(0.0)).is_equal_approx(0.9, 0.0001)
	assert_float(FarmScreen.ripe_scale(FarmScreen.RIPE_SETTLE)).is_equal(1.0)
	assert_float(FarmScreen.ripe_scale(10.0)).is_equal(1.0)  # No overshoot, nothing left behind.


func test_rot_drains_the_crop_in_three_hard_steps_and_ends_fully_drained() -> void:
	var levels := {}
	for k in 41:
		levels[FarmScreen.rot_drain(FarmScreen.ROT_TIME * k / 40.0)] = true
	assert_array(levels.keys()).contains_exactly([0.0, 1.0 / 3.0, 2.0 / 3.0, 1.0])
	assert_float(FarmScreen.rot_drain(FarmScreen.ROT_TIME)).is_equal(1.0)


func test_a_square_seen_turning_ripe_or_rotten_plays_its_moment_once_and_then_rests() -> void:
	var save := _farm()
	save.overripe = true
	FarmScreen.plant(save, 0, 1.0)
	var screen := _screen(save)
	screen._turns(save, 0.0, true)  # What stands now: no moments.
	assert_bool(screen._ripening.is_empty() and screen._rotting.is_empty()).is_true()
	FarmScreen.tick(save, FarmScreen.grow_time(save))
	screen._turns(save, 0.0, true)
	assert_bool(screen._ripening.has(0)).is_true()
	screen._turns(save, 1.0, true)
	assert_bool(screen._ripening.has(0)).is_false()  # Done: drawn at full size, plain frame.
	save.farm_growth[0] = FarmScreen.ROTTEN
	screen._turns(save, 0.0, true)
	assert_bool(screen._rotting.has(0)).is_true()
	screen._turns(save, FarmScreen.ROT_TIME, true)
	assert_bool(screen._rotting.has(0)).is_false()  # Done: the rotten sprite stands.


func test_a_square_turning_ripe_while_the_screen_is_not_watched_plays_no_moment() -> void:
	var save := _farm()
	FarmScreen.plant(save, 0, 1.0)
	var screen := _screen(save)
	screen._turns(save, 0.0, false)
	FarmScreen.tick(save, FarmScreen.grow_time(save))
	screen._turns(save, 0.0, false)
	assert_bool(screen._ripening.is_empty()).is_true()


func _stink_screen(growth: Array) -> FarmScreen:
	var save := SaveGame.new()
	save.stamped.append("family_farm")
	save.farm_plots = growth.size()
	save.farm_growth = PackedFloat32Array(growth)
	SaveManager.save = save
	var screen: FarmScreen = auto_free(load("res://entities/farm_screen/farm_screen.tscn").instantiate())
	add_child(screen)
	screen._process(0.0)
	return screen


static func _lit_stinks(screen: FarmScreen) -> Array:
	return screen._stinks.filter(func(s: CPUParticles2D) -> bool: return s.visible and s.emitting)


func test_a_rotten_square_gives_off_stink_lines_and_a_growing_ripe_or_empty_one_does_not() -> void:
	var screen := _stink_screen([FarmScreen.EMPTY, 5.0, FarmScreen.ROTTEN, 30.0])
	var lit := _lit_stinks(screen)
	assert_int(lit.size()).is_equal(1)
	assert_bool(FarmScreen.square(2).has_point((lit[0] as CPUParticles2D).position + Vector2(0, FarmScreen.STINK_RISE))).is_true()
	assert_array(FarmScreen.stink_squares(SaveManager.save)).is_equal([2])


func test_cleared_rot_stops_its_stink_lines() -> void:
	var screen := _stink_screen([FarmScreen.ROTTEN, 30.0])
	FarmScreen.clear_rot(SaveManager.save, 0)
	screen._process(0.0)
	assert_array(_lit_stinks(screen)).is_empty()


func test_a_farm_full_of_rot_gives_off_stink_lines_from_no_more_than_max_stinks_squares() -> void:
	var growth := []
	growth.resize(FarmScreen.MAX_PLOTS)
	growth.fill(FarmScreen.ROTTEN)
	var screen := _stink_screen(growth)
	assert_int(_lit_stinks(screen).size()).is_equal(FarmScreen.MAX_STINKS)
	assert_int(screen._stinks.size()).is_equal(FarmScreen.MAX_STINKS)


## Steps every running tween `seconds` of game time at once: no frame drops in between.
func _step(seconds: float) -> void:
	for tween in get_tree().get_processed_tweens():
		tween.custom_step(seconds)
