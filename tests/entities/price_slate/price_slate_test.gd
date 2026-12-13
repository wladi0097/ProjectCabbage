extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")
const Slate := preload("res://entities/price_slate/price_slate.gd")
const PRICE_SLATE := preload("res://entities/price_slate/price_slate.tscn")

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save


func after_test() -> void:
	SaveManager.save = _real_save


func test_at_or_below_the_full_sale_price_every_cabbage_sells() -> void:
	var ref := Slate.ref_price(1.0, 1.0)
	assert_float(ref).is_equal(3.0)
	assert_float(Slate.demand(1, ref)).is_equal(1.0)
	assert_float(Slate.demand(2, ref)).is_equal(1.0)
	assert_float(Slate.demand(3, ref)).is_equal(1.0)


func test_above_the_full_sale_price_sales_fall_with_the_square_of_the_overprice() -> void:
	var ref := Slate.ref_price(1.0, 1.0)
	assert_float(Slate.demand(4, ref)).is_equal_approx(0.5625, 0.0001)
	assert_float(Slate.demand(6, ref)).is_equal_approx(0.25, 0.0001)
	assert_float(Slate.demand(30, ref)).is_equal_approx(0.01, 0.0001)


func test_overpricing_earns_less_per_flicked_cabbage_than_the_full_sale_price() -> void:
	var ref := Slate.ref_price(1.0, 1.0)
	for price in [4, 6, 12]:
		assert_float(price * Slate.demand(price, ref)).is_less(3.0 * Slate.demand(3, ref))


func test_marketing_raises_the_full_sale_price_in_proportion() -> void:
	assert_float(Slate.ref_price(2.0, 1.0)).is_equal(6.0)
	assert_float(Slate.demand(6, Slate.ref_price(2.0, 1.0))).is_equal(1.0)


func test_a_sour_street_mood_lowers_the_full_sale_price() -> void:
	assert_float(Slate.ref_price(1.0, 0.75)).is_equal_approx(2.25, 0.0001)
	assert_float(Slate.demand(3, Slate.ref_price(1.0, 0.75))).is_equal_approx(0.5625, 0.0001)
	assert_float(Slate.demand(3, Slate.ref_price(1.0, 1.25))).is_equal(1.0)


func test_a_new_save_sells_every_cabbage_at_its_starting_price() -> void:
	assert_float(Slate.acceptance(SaveGame.new())).is_equal(1.0)


func test_acceptance_reads_price_marketing_and_mood_from_the_save() -> void:
	var save := SaveGame.new()
	save.sale_price = 6
	save.marketing = 1.5
	save.demand_mood = 0.8
	assert_float(Slate.acceptance(save)).is_equal_approx(pow(3.6 / 6.0, 2.0), 0.0001)


func test_the_slate_price_ceiling_is_twelve_times_marketing_rounded() -> void:
	assert_int(Slate.max_price(1.0)).is_equal(12)
	assert_int(Slate.max_price(1.25)).is_equal(15)
	assert_int(Slate.max_price(2.25)).is_equal(27)


func test_the_full_sale_price_never_reaches_the_slate_ceiling_even_in_the_best_mood() -> void:
	for marketing in [0.5, 1.0, 1.25, 3.0, 50.0]:
		assert_float(Slate.ref_price(marketing, Slate.MOOD_RANGE.y)).is_less(Slate.max_price(marketing))


func test_the_lowest_price_on_the_slate_is_one_dollar() -> void:
	assert_int(Slate.MIN_PRICE).is_equal(1)


func test_the_street_mood_drifts_by_its_step_but_never_leaves_its_range() -> void:
	assert_float(Slate.next_mood(1.0, 0.1)).is_equal_approx(1.1, 0.0001)
	assert_float(Slate.next_mood(1.0, -0.1)).is_equal_approx(0.9, 0.0001)
	assert_float(Slate.next_mood(1.2, 0.1)).is_equal(Slate.MOOD_RANGE.y)
	assert_float(Slate.next_mood(0.8, -0.1)).is_equal(Slate.MOOD_RANGE.x)


func test_a_refusal_wiggle_starts_and_ends_at_rest_and_shakes_in_between() -> void:
	assert_float(Slate.wiggle_at(0.0)).is_equal(0.0)
	assert_float(Slate.wiggle_at(Slate.WIGGLE_TIME)).is_equal(0.0)
	assert_float(Slate.wiggle_at(Slate.WIGGLE_TIME + 1.0)).is_equal(0.0)
	assert_float(absf(Slate.wiggle_at(0.04))).is_greater(0.05)


func test_the_gauge_needle_points_up_at_even_odds_left_for_never_and_right_for_always() -> void:
	assert_float(Slate.needle_angle(0.5)).is_equal_approx(0.0, 0.0001)
	assert_float(Slate.needle_angle(0.0)).is_equal_approx(deg_to_rad(120.0), 0.0001)
	assert_float(Slate.needle_angle(1.0)).is_equal_approx(deg_to_rad(-120.0), 0.0001)


func test_the_street_only_jumps_heavily_after_the_volatility_notice() -> void:
	var calm := 0.0
	var wild := 0.0
	for i in 400:
		calm = maxf(calm, absf(Slate.roll_mood(false)))
		wild = maxf(wild, absf(Slate.roll_mood(true)))
	assert_float(calm).is_less_equal(Slate.MOOD_STEP)
	assert_float(wild).is_greater(Slate.MOOD_STEP * 2.0)
	assert_float(wild).is_less_equal(Slate.WILD_STEP)
	assert_float(Slate.next_mood(1.2, 0.3)).is_equal(Slate.MOOD_RANGE.y)
	assert_float(Slate.next_mood(1.2, 0.3, true)).is_equal_approx(1.4, 0.0001)
	assert_float(Slate.next_mood(0.7, -0.3, true)).is_equal(Slate.WILD_RANGE.x)


func test_the_volatile_street_averages_the_same_full_sale_price_and_never_stops_buying() -> void:
	assert_float((Slate.WILD_RANGE.x + Slate.WILD_RANGE.y) / 2.0).is_equal_approx(1.0, 0.0001)
	# At its worst a price at the normal full-sale price still sells over a third.
	assert_float(Slate.demand(3, Slate.ref_price(1.0, Slate.WILD_RANGE.x))).is_greater(0.35)


func test_the_street_turns_volatile_two_minutes_after_the_promotion_report_is_signed() -> void:
	var save := _slate_save()
	var slate := _slate()
	slate._process(100.0)
	assert_bool(save.street_volatile).is_false()  # Promoted, but the report not signed yet.

	save.reports.append("promotion")
	slate._process(Slate.Events.VOLATILE_AFTER - 1.0)
	assert_bool(save.street_volatile).is_false()
	slate._process(1.0)
	assert_bool(save.street_volatile).is_true()


func test_the_forecast_shows_the_direction_the_street_will_really_take() -> void:
	var save := SaveGame.new()
	for case: Array in [[1.0, 0.2, false, 1], [1.0, -0.05, false, -1], [1.25, 0.05, false, 0], [1.25, 0.05, true, 1]]:
		save.demand_mood = case[0]
		save.mood_next = case[1]
		save.street_volatile = case[2]
		var was := save.demand_mood
		var way := Slate.forecast(save)
		assert_int(way).is_equal(case[3])
		assert_bool(Slate.tick_mood(save, Slate.MOOD_PERIOD, 0.0)).is_true()
		assert_int(signi(roundi((save.demand_mood - was) * 1000.0))).is_equal(way)


func test_the_mood_moves_once_a_minute_and_takes_the_step_rolled_ahead() -> void:
	var save := SaveGame.new()
	save.mood_next = -0.1
	assert_bool(Slate.tick_mood(save, 59.0, 0.05)).is_false()
	assert_int(Slate.forecast_seconds(save)).is_equal(1)
	assert_bool(Slate.tick_mood(save, 1.0, 0.05)).is_true()
	assert_float(save.demand_mood).is_equal_approx(0.9, 0.0001)
	assert_float(save.mood_next).is_equal(0.05)
	assert_int(Slate.forecast_seconds(save)).is_equal(60)


func test_the_forecast_clock_survives_a_reload() -> void:
	var save := SaveGame.new()
	save.mood_clock = 42.0
	save.mood_next = -0.2
	save.street_volatile = true
	var path := OS.get_user_data_dir().path_join("slate_forecast_test.tres")
	ResourceSaver.save(save, path)
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	DirAccess.remove_absolute(path)

	assert_int(Slate.forecast_seconds(loaded)).is_equal(18)
	assert_int(Slate.forecast(loaded)).is_equal(-1)
	assert_bool(Slate.tick_mood(loaded, 18.0, 0.0)).is_true()
	assert_float(loaded.demand_mood).is_equal_approx(0.8, 0.0001)


func test_the_slate_shows_no_forecast_before_either_node_is_bought() -> void:
	_slate_save()
	var slate := _slate()
	slate._process(0.1)
	assert_bool(slate.get_node("Forecast").visible).is_false()


func test_the_slate_shows_the_arrow_only_with_reads_the_room_and_the_countdown_only_with_the_timetable() -> void:
	for case: Array in [[[Slate.FORECAST], true, false], [[Slate.FORECAST_TIME], false, true],
			[[Slate.FORECAST, Slate.FORECAST_TIME], true, true]]:
		var save := _slate_save()
		save.tree_bought = PackedStringArray(case[0])
		save.mood_next = 0.1
		save.mood_clock = 18.0
		var slate := _slate()
		slate._process(0.0)
		var arrow: Label3D = slate.get_node("Forecast/Arrow")
		var time: Label3D = slate.get_node("Forecast/Time")
		assert_bool(slate.get_node("Forecast").visible).is_true()
		assert_bool(arrow.visible).override_failure_message(str(case[0])).is_equal(case[1])
		assert_bool(time.visible).override_failure_message(str(case[0])).is_equal(case[2])
		if case[2]:
			assert_str(time.text).is_equal("0:42")


func test_a_lone_forecast_half_sits_centred_under_the_price_and_the_pair_sits_side_by_side() -> void:
	var save := _slate_save()
	var slate := _slate()
	var arrow: Label3D = slate.get_node("Forecast/Arrow")
	var time: Label3D = slate.get_node("Forecast/Time")
	for half: String in [Slate.FORECAST, Slate.FORECAST_TIME]:
		save.tree_bought = PackedStringArray([half])
		slate._process(0.0)
		assert_float((arrow if half == Slate.FORECAST else time).position.x).override_failure_message(half).is_zero()
	save.tree_bought = PackedStringArray([Slate.FORECAST, Slate.FORECAST_TIME])
	slate._process(0.0)
	assert_float(arrow.position.x).is_less(time.position.x)


func _slate_save() -> SaveGame:
	SaveManager.save = SaveGame.new()
	SaveManager.save.slate_unlocked = true
	return SaveManager.save


func _slate() -> PriceSlate:
	var slate := PRICE_SLATE.instantiate() as PriceSlate
	add_child(auto_free(slate))
	slate.set_process(false)
	return slate


func test_holding_the_slates_arrow_keeps_stepping_the_price_and_each_step_tells_the_consultant_to_wait() -> void:
	var save := _slate_save()
	save.sale_price = 3
	var slate := _slate()
	var told := [0]
	slate.player_rewrote.connect(func() -> void: told[0] += 1)
	var up: Interactable = slate.get_node("Up/Interactable")
	up.grabbed.emit()
	assert_int(save.sale_price).is_equal(4)
	slate._process(Slate.HOLD_DELAY + 0.01)  # Still held: the first repeat...
	assert_int(save.sale_price).is_equal(5)
	slate._process(Slate.HOLD_REPEAT + 0.01)  # ...then one every HOLD_REPEAT.
	assert_int(save.sale_price).is_equal(6)
	assert_int(told[0]).is_equal(3)
	up.released.emit()
	slate._process(1.0)
	assert_int(save.sale_price).is_equal(6)
	assert_int(told[0]).is_equal(3)


func test_rewriting_the_price_puffs_chalk_dust_once() -> void:
	_slate_save().sale_price = 3
	var slate := _slate()
	var chalk: ParticleCue = slate.get_node("Chalk")
	assert_int(chalk.bursts).is_equal(0)  # The first chalking on load stays clean.
	(slate.get_node("Up/Interactable") as Interactable).grabbed.emit()
	assert_int(chalk.bursts).is_equal(1)
	assert_bool(chalk.emitting).is_true()


func test_the_chalk_dust_puffs_from_under_the_digits_so_the_price_stays_readable() -> void:
	_slate_save().sale_price = 3
	var slate := _slate()
	var chalk: ParticleCue = slate.get_node("Chalk")
	var price: Label3D = slate.get_node("Price")
	(slate.get_node("Up/Interactable") as Interactable).grabbed.emit()
	var up := price.global_basis.y.normalized()
	var below := (chalk.global_position - price.global_position).dot(up)
	var digits := price.font_size * price.pixel_size * 0.5  # Half the digits' height.
	assert_float(below + chalk.emission_box_extents.y).is_less(-digits * 0.5)
	assert_float(chalk.direction.y).is_less(0.0)  # Drifting on down, away from the number.


func test_no_chalk_dust_when_the_price_stays_the_same() -> void:
	var save := _slate_save()
	save.sale_price = Slate.MIN_PRICE
	var slate := _slate()
	var chalk: ParticleCue = slate.get_node("Chalk")
	(slate.get_node("Down/Interactable") as Interactable).grabbed.emit()  # Already at the floor.
	slate._process(0.0)
	slate.notification(Node.NOTIFICATION_TRANSLATION_CHANGED)
	assert_int(chalk.bursts).is_equal(0)
	assert_bool(chalk.emitting).is_false()


func test_hovering_the_slate_explains_the_price_and_its_arrows() -> void:
	_slate_save()
	var slate := _slate()
	assert_str(Interactable.of(slate.get_node("Board")).tooltip).is_equal(Slate.BOARD_TIP)



func test_mandatory_consumption_stops_refusals_at_the_full_sale_price_whatever_the_mood() -> void:
	var save := SaveGame.new()
	save.marketing = 2.0
	save.sale_price = roundi(Slate.ref_price(save.marketing, 1.0))  # The full sale price in a neutral mood.
	save.demand_mood = Slate.WILD_RANGE.x  # The street at its sourest.
	assert_float(Slate.acceptance(save)).is_less(0.5)
	save.tree_bought.append(Slate.MANDATORY)
	assert_float(Slate.acceptance(save)).is_equal(1.0)
	save.sale_price += 2  # Above it, the street still refuses some.
	assert_float(Slate.acceptance(save)).is_less(1.0)


func test_mandatory_consumption_keeps_what_a_good_mood_adds() -> void:
	var save := SaveGame.new()
	save.demand_mood = 1.3
	save.tree_bought.append(Slate.MANDATORY)
	assert_float(Slate.street_mood(save)).is_equal(1.3)


## Every marketing multiplier in the game together (desk cards, projector slogans, milestones) comes
## to about x2110 (the chalked price then tops out near $25.3K): this is a little over it.
const MOST_MARKETING := 2200.0


func test_the_dearest_price_the_slate_ever_takes_fits_between_its_arrows_in_every_language() -> void:
	var locale := TranslationServer.get_locale()
	for lang in GameLocales.all():
		TranslationServer.set_locale(lang)
		for price in [10500, 25300, Slate.max_price(MOST_MARKETING)]:
			_slate_save().sale_price = price
			var label: Label3D = _slate().get_node("Price")
			var wide := label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
			assert_float(wide).override_failure_message("%s at %d" % [label.text, label.font_size]).is_less_equal(Slate.PRICE_ROOM)
			assert_int(label.font_size).is_greater_equal(60)  # Still read from across the desk.
	TranslationServer.set_locale(locale)


func test_an_everyday_price_keeps_its_full_size_chalk() -> void:
	for price in [2, 26, 999]:
		_slate_save().sale_price = price
		assert_int((_slate().get_node("Price") as Label3D).font_size).is_equal(Slate.PRICE_SIZE)


func test_the_price_room_lies_between_the_two_arrows() -> void:
	_slate_save()
	var slate := _slate()
	var label: Label3D = slate.get_node("Price")
	var inner := (slate.get_node("Up") as Node3D).position.x - 0.03  # The ">" chalk's half width.
	assert_float(Slate.PRICE_ROOM * label.pixel_size * 0.5).is_less(inner)


func test_a_price_changed_off_the_slate_like_the_no_taxes_card_is_chalked_anew() -> void:
	var save := _slate_save()
	save.marketing = 2000.0
	save.sale_price = 10000
	var slate := _slate()
	var label: Label3D = slate.get_node("Price")
	UpgradeDesk.apply("no_taxes", save)
	assert_int(save.sale_price).is_equal(11900)
	slate._process(0.0)
	assert_str(label.text).is_equal("$" + Num.text(11900))
	assert_float(label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x).is_less_equal(Slate.PRICE_ROOM)


func test_pressing_an_arrow_at_the_floor_taps_a_blunt_no_and_a_price_that_moves_does_not() -> void:
	var save := _slate_save()
	save.sale_price = Slate.MIN_PRICE
	var slate := _slate()
	var blocked := slate.get_node("Blocked") as SoundCue
	(slate.get_node("Up/Interactable") as Interactable).grabbed.emit()
	assert_bool(blocked.playing).override_failure_message("price moved up").is_false()
	(slate.get_node("Down/Interactable") as Interactable).released.emit()
	save.sale_price = Slate.MIN_PRICE
	(slate.get_node("Down/Interactable") as Interactable).grabbed.emit()
	assert_int(save.sale_price).is_equal(Slate.MIN_PRICE)
	assert_bool(blocked.playing).override_failure_message("at the floor").is_true()


func test_hovering_an_arrow_ticks_its_chalk_faintly() -> void:
	_slate_save()
	var slate := _slate()
	var hover := slate.get_node("ArrowHover") as SoundCue
	(slate.get_node("Up/Interactable") as Interactable).hovered.emit()
	assert_bool(hover.playing).is_true()
	assert_float(hover.volume_db).is_less((slate.get_node("Tap") as SoundCue).volume_db)


func test_a_hovered_arrow_brightens_its_chalk_and_goes_dull_again_when_the_hand_leaves() -> void:
	_slate_save()
	var slate := _slate()
	var label := slate.get_node("Up/Label") as Label3D
	var hit := slate.get_node("Up/Interactable") as Interactable
	hit.hovered.emit()
	await await_millis(int(Interactable.HOVER_IN * 1000.0) + 250)
	assert_that(label.modulate).is_equal(Slate.CHALK_LIT)
	hit.unhovered.emit()
	await await_millis(int(Interactable.HOVER_OUT * 1000.0) + 250)
	assert_that(label.modulate).is_equal(Slate.CHALK)
	assert_float(label.scale.x).is_equal_approx(1.0, 0.0001)


func test_pressing_an_arrow_sinks_its_chalk_into_the_slate_with_a_counter_tick_and_it_springs_back() -> void:
	_slate_save()
	var slate := _slate()
	var label := slate.get_node("Up/Label") as Label3D
	var rest := label.position
	var hit := slate.get_node("Up/Interactable") as Interactable
	hit.hovered.emit()
	hit.grabbed.emit()
	assert_bool((slate.get_node("Press") as SoundCue).playing).is_true()
	await await_millis(int(Interactable.PRESS_DOWN * 1000.0) + 250)
	assert_float(rest.z - label.position.z).is_equal_approx(Slate.PRESS_DEPTH, 0.0001)
	assert_float(label.scale.x).is_less(Slate.HOVER_SCALE)
	hit.released.emit()
	await await_millis(int(Interactable.PRESS_UP * 1000.0) + 250)
	assert_vector(label.position).is_equal_approx(rest, Vector3.ONE * 0.0001)
	assert_float(label.scale.x).is_equal_approx(Slate.HOVER_SCALE, 0.0001)


func _hand_clicks(thing: Interactable) -> bool:
	Hand.held = null
	Hand.hovered = thing
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Hand._unhandled_input(click)
	var holds := Hand.held == thing
	Hand._release()
	Hand.hovered = null
	return holds


func test_the_slate_board_and_its_gauge_cannot_be_grabbed_but_its_arrows_still_press() -> void:
	var save := _slate_save()
	save.sale_price = 3
	var slate := _slate()
	var gauge_boxes := slate.get_node("Gauge").get_children().filter(func(n: Node) -> bool: return n.has_meta(&"interactable"))
	assert_int(gauge_boxes.size()).is_equal(1)
	assert_bool(_hand_clicks(slate.get_node("Board/Interactable"))).is_false()
	assert_bool(_hand_clicks(gauge_boxes[0].get_meta(&"interactable"))).is_false()
	assert_str((gauge_boxes[0].get_meta(&"interactable") as Interactable).tooltip).is_not_empty()
	assert_bool(_hand_clicks(slate.get_node("Up/Interactable"))).is_true()
	assert_int(save.sale_price).is_equal(4)
	assert_bool(_hand_clicks(slate.get_node("Down/Interactable"))).is_true()
	assert_int(save.sale_price).is_equal(3)
