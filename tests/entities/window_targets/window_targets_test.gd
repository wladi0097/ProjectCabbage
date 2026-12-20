extends GdUnitTestSuite

const Targets := preload("res://entities/window_targets/window_targets.gd")


func test_the_next_target_comes_after_0_6_to_1_4_of_its_mean_wait() -> void:
	assert_float(Targets.next_wait(60.0, 0.0)).is_equal_approx(36.0, 0.0001)
	assert_float(Targets.next_wait(60.0, 1.0)).is_equal_approx(84.0, 0.0001)


func test_a_roll_lights_one_of_the_three_crates_evenly() -> void:
	assert_float(Targets.pick_centre(0.0)).is_equal(Targets.CRATE_X[0])
	assert_float(Targets.pick_centre(0.33)).is_equal(Targets.CRATE_X[0])
	assert_float(Targets.pick_centre(0.5)).is_equal(Targets.CRATE_X[1])
	assert_float(Targets.pick_centre(0.99)).is_equal(Targets.CRATE_X[2])


func test_a_roll_of_exactly_one_still_lights_the_last_crate() -> void:
	assert_float(Targets.pick_centre(1.0)).is_equal(Targets.CRATE_X[2])


func test_every_crate_lies_in_the_sell_span_right_of_the_qa_bay() -> void:
	assert_float(Targets.CRATE_X[0] - Targets.WIDTH / 2.0).is_greater_equal(SaleWindow.SPLIT_X)
	assert_float(Targets.CRATE_X[2] + Targets.WIDTH / 2.0).is_less_equal(SaleWindow.GAP_X.y + 0.1)


func test_a_sale_within_half_a_width_of_the_lit_crate_lands_in_it() -> void:
	assert_bool(Targets.hits(0.5, 0.6, 0.3)).is_true()
	assert_bool(Targets.hits(1.0, 0.75, 0.5)).is_true()


func test_a_sale_further_than_half_a_width_misses_the_lit_crate() -> void:
	assert_bool(Targets.hits(0.3, 0.6, 0.3)).is_false()
	assert_bool(Targets.hits(0.2, 0.6, 0.3)).is_false()


func test_a_bigger_target_size_catches_sales_a_standard_one_misses() -> void:
	var x := Targets.CRATE_X[1] + Targets.WIDTH * 0.75

	assert_bool(Targets.hits(x, Targets.CRATE_X[1], Targets.WIDTH)).is_false()
	assert_bool(Targets.hits(x, Targets.CRATE_X[1], Targets.WIDTH * 2.0)).is_true()


func test_a_cabbage_half_over_the_lit_crate_lands_in_it_at_the_base_size() -> void:
	var edge := Targets.CRATE_X[1] + Targets.WIDTH / 2.0 + 0.08  # Its centre just past the crate, its body over it.

	assert_bool(Targets.hits(edge, Targets.CRATE_X[1], Targets.span_width(1.0))).is_true()


func test_the_base_catch_span_is_wider_than_the_visible_crate_by_a_cabbage_each_side() -> void:
	assert_float(Targets.span_width(1.0)).is_greater_equal(Targets.WIDTH + 2.0 * 0.11)


func test_the_broader_floodlight_still_widens_the_catch_span_by_a_quarter_or_more() -> void:
	assert_float(Targets.span_width(1.5) / Targets.span_width(1.0)).is_greater_equal(1.25)


func test_no_target_lights_on_the_window_once_the_gun_is_bought() -> void:
	var save := SaveGame.new()
	save.stamped.append(Targets.CARD)
	assert_bool(Targets.shines(save)).is_true()
	save.stamped.append(Targets.Events.GUN_CARD)
	assert_bool(Targets.shines(save)).is_false()


func test_a_synergy_needs_a_golden_age_and_the_catch_combo_at_its_cap() -> void:
	assert_bool(WindowTargets.synergy({lamp = 5.0, combo = 1.5}, 1.5)).is_true()
	assert_bool(WindowTargets.synergy({lamp = 5.0, combo = 1.4}, 1.5)).is_false()
	assert_bool(WindowTargets.synergy({combo = 1.5}, 1.5)).is_false()


func test_a_hands_throw_does_not_hit_a_target_before_delegated_aim() -> void:
	var hand := Cabbage.new()
	hand.lobbed = true
	assert_bool(Targets.counts(hand.by_player(), SaveGame.new())).is_false()
	hand.free()


func test_a_players_throw_hits_a_target_without_delegated_aim() -> void:
	var own := Cabbage.new()
	assert_bool(Targets.counts(own.by_player(), SaveGame.new())).is_true()
	own.free()


func test_a_hands_throw_hits_a_target_once_delegated_aim_is_bought() -> void:
	var save := SaveGame.new()
	save.tree_bought.append(Targets.HANDS_NODE)
	assert_bool(Targets.counts(false, save)).is_true()


func test_delegated_aim_comes_right_after_the_last_target_node() -> void:
	assert_str(Projector.node_data(Targets.HANDS_NODE).parent).is_equal("target_shower")


## The targets with `save`, hooked to a bare window (no world). Waits a frame so its own hook is done.
func _targets(save: SaveGame) -> WindowTargets:
	SaveManager.save = save
	var targets: WindowTargets = auto_free(preload("res://entities/window_targets/window_targets.tscn").instantiate())
	add_child(targets)
	await await_idle_frame()
	targets._window = auto_free(SaleWindow.new())
	return targets


func test_the_first_street_target_lights_at_once_when_its_card_is_stamped() -> void:
	var real := SaveManager.save
	var save := SaveGame.new()
	var targets: WindowTargets = await _targets(save)
	targets._process(0.016)
	save.stamped.append(Targets.CARD)
	targets._process(0.016)
	SaveManager.save = real
	assert_bool(targets.lit).is_true()


func test_a_save_loaded_with_targets_already_on_waits_for_its_first_one() -> void:
	var real := SaveManager.save
	var save := SaveGame.new()
	save.stamped.append(Targets.CARD)
	var targets: WindowTargets = await _targets(save)
	targets._process(0.016)
	SaveManager.save = real
	assert_bool(targets.lit).is_false()


func test_the_lamp_strikes_with_an_uneven_flicker_before_it_burns_steady() -> void:
	assert_float(Targets.strike_at(0.0)).is_less(1.0)
	var levels := []
	var t := 0.0
	while t < Targets.strike_time():
		levels.append(Targets.strike_at(t))
		t += 0.01
	assert_float(levels.min()).is_less(0.2)  # It dies back mid-strike...
	assert_float(Targets.strike_at(Targets.strike_time() + 0.01)).is_equal(1.0)  # ...and ends lit.
	assert_float(Targets.strike_time()).is_equal_approx(0.35, 0.001)


func test_a_hit_uses_the_lamp_up_while_a_miss_only_fades_it() -> void:
	var real := SaveManager.save
	var save := SaveGame.new()
	save.stamped.append(Targets.CARD)
	var hit: WindowTargets = await _targets(save)
	var missed: WindowTargets = await _targets(save)
	for targets in [hit, missed]:
		targets._light_up(save)
	hit._go_out(save, true)
	missed._go_out(save)
	_step(Targets.SURGE_TIME * 0.8)
	SaveManager.save = real
	assert_float(hit._light.light_energy).is_greater(Targets.GLOW_ENERGY)  # The surge.
	assert_float(missed._light.light_energy).is_less(Targets.GLOW_ENERGY)
	_step(Targets.SURGE_TIME + Targets.DIE_TIME + 0.01)
	assert_bool(hit._glow.visible).is_false()
	assert_bool(missed._glow.visible).is_false()
	assert_float(hit._light.light_color.r - hit._light.light_color.b).is_greater(0.3)  # Died warm.


func test_the_lit_lamp_sways_a_little_on_its_cable_and_more_after_a_sale() -> void:
	var quarter := Targets.SWAY_PERIOD / 4.0
	assert_float(Targets.sway_at(quarter, 0.0)).is_equal_approx(Targets.SWAY, 0.0001)
	assert_float(Targets.sway_at(quarter, 1.0)).is_equal_approx(Targets.SWAY * 2.0, 0.0001)
	assert_float(rad_to_deg(Targets.SWAY)).is_less(1.51)


## Steps every running tween `seconds` of game time at once: no frame drops in between.
func _step(seconds: float) -> void:
	for tween in get_tree().get_processed_tweens():
		tween.custom_step(seconds)


func test_a_cabbage_that_never_touched_the_table_pays_double_in_a_light() -> void:
	var save := SaveGame.new()
	save.target_shower = 20
	save.tree_bought.append(Targets.DIRECT_NODE)

	assert_int(Targets.shower(false, true, save)).is_equal(40)
	assert_int(Targets.shower(true, true, save)).is_equal(20)


func test_before_untouched_goods_a_cabbage_straight_off_the_chute_pays_the_normal_light_bonus() -> void:
	var save := SaveGame.new()
	save.target_shower = 20

	assert_int(Targets.shower(false, true, save)).is_equal(20)


func test_only_the_players_own_untouched_throw_pays_double_not_the_tubes_minis() -> void:
	var save := SaveGame.new()
	save.target_shower = 20
	save.tree_bought.append(Targets.DIRECT_NODE)

	assert_int(Targets.shower(false, false, save)).is_equal(20)
