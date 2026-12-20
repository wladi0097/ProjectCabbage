extends GdUnitTestSuite

const Bin := preload("res://entities/rotten_bin/rotten_bin.gd")
const Report := preload("res://entities/boss_report/boss_report.gd")
const BIN_SCENE := preload("res://entities/rotten_bin/rotten_bin.tscn")
const BEFORE_COMBO: Array[String] = ["price_slate", "radio", "desk_space", "junior_associate", "acceptance_meter",
		"mini_cabbages", "quality_assurance", "street_posters", "projector", "research_inspection",
		"pricing_consultant", "research_cabbage", "mini_tube"]

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save


func after_test() -> void:
	SaveManager.save = _real_save


func _dealt_up_to_combo() -> SaveGame:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(BEFORE_COMBO)
	save.tray_unlocked = true
	return save


func test_a_cabbage_over_the_mouth_and_low_enough_falls_in() -> void:
	assert_bool(Bin.in_mouth(Vector3(0.95, 0.76, 1.2), Vector3(1.0, 0.9, 1.1), 0.25)).is_true()


func test_a_cabbage_beside_the_bin_does_not_fall_in() -> void:
	assert_bool(Bin.in_mouth(Vector3(0.95, 0.76, 1.2), Vector3(0.5, 0.9, 1.1), 0.25)).is_false()


func test_a_unit_lying_beside_the_mouth_drops_in_however_far_below_the_rim() -> void:
	assert_bool(Bin.in_mouth(Vector3(0.0, 0.76, 0.0), Vector3(0.1, 0.0, 0.0), 0.2)).is_true()


func test_a_unit_exactly_at_the_reach_is_not_in_the_mouth() -> void:
	assert_bool(Bin.in_mouth(Vector3.ZERO, Vector3(0.2, 0.9, 0.0), 0.2)).is_false()


func test_a_unit_carried_at_the_top_height_is_not_in_the_bin_yet() -> void:
	assert_bool(Bin.in_mouth(Vector3.ZERO, Vector3(0.0, Bin.TOP_Y + 0.001, 0.0), 0.2)).is_false()


func test_binning_pays_no_rebate_until_one_is_bought() -> void:
	assert_int(Bin.bin_coins_for(PackedStringArray())).is_equal(0)
	assert_int(SaveGame.new().bin_coins).is_equal(0)


func test_an_old_save_with_rebate_tiers_bought_gets_their_flat_dollars() -> void:
	var save := SaveGame.new()
	save.tree_bought = PackedStringArray(["bin_mouth", "bin_rebate", "bin_rebate_2"])
	UpgradeDesk.migrate(save)
	assert_int(save.bin_coins).is_equal(3)


## A save with the rebate tiers up to `last` bought (projector ids) and the chalked `price`.
func _rebated(last: String, price: int) -> SaveGame:
	var save := SaveGame.new()
	save.sale_price = price
	for id in ["bin_rebate", "bin_rebate_2", "bin_rebate_3", "bin_rebate_4", "bin_rebate_5"]:
		Projector.apply(id, save)
		if id == last:
			break
	return save


func test_the_earlier_rebate_tiers_pay_flat_dollars_whatever_the_price() -> void:
	assert_int(Bin.rebate(_rebated("bin_rebate_4", 40))).is_equal(8)
	assert_int(Bin.rebate(_rebated("bin_rebate_4", 4000))).is_equal(8)
	assert_int(Bin.rebate(_rebated("bin_rebate_2", 4000), {lamp = 2.0})).is_equal(3)


func test_with_spoilage_premium_a_rotten_cabbage_pays_15_percent_of_the_price() -> void:
	assert_int(Bin.rebate(_rebated("bin_rebate_5", 200))).is_equal(30)
	assert_int(Bin.rebate(_rebated("bin_rebate_5", 200), {lamp = 2.0})).is_equal(60)  # What a fresh one sells for now.


func test_with_spoilage_premium_a_rotten_cabbage_never_pays_less_than_8_dollars() -> void:
	assert_int(Bin.rebate(_rebated("bin_rebate_5", 20))).is_equal(8)


func test_an_old_save_with_the_flat_spoilage_premium_gets_the_price_share_over_8_dollars() -> void:
	var save := SaveGame.new()
	save.tree_bought = PackedStringArray(["bin_mouth", "bin_rebate", "bin_rebate_2", "bin_rebate_3", "bin_rebate_4", "bin_rebate_5"])
	save.bin_coins = 12
	UpgradeDesk.migrate(save)
	UpgradeDesk.migrate(save)
	assert_int(save.bin_coins).is_equal(8)
	assert_float(save.bin_share).is_equal_approx(0.15, 0.0001)


func test_a_binned_rotten_unit_pops_its_rebate_out_as_coins_whatever_the_price() -> void:
	var pile: CoinPile = auto_free(CoinPile.new())
	pile.multimesh = MultiMesh.new()
	add_child(pile)
	pile.set_process(false)  # No camera here for the hand's sweep (Godot turns _process on at ready).
	pile.pop_out(Vector3(0.9, 0.9, 1.0), Vector3(0.8, 0.76, 0.75), 5)
	assert_int(pile.pending_value()).is_equal(5)


func test_a_fresh_save_gets_no_rotten_units() -> void:
	assert_bool(Bin.rotten_due(SaveGame.new())).is_false()


func test_no_rotten_units_before_the_catch_combo_is_stamped() -> void:
	assert_bool(Bin.rotten_due(_dealt_up_to_combo())).is_false()


func test_stamping_the_catch_combo_starts_rot_and_its_boss_note() -> void:
	var save := _dealt_up_to_combo()
	save.stamped.append("catch_combo")

	assert_bool(Bin.rotten_due(save)).is_true()
	assert_array(Report.due(save)).contains(["rotten_units"])


func test_the_bin_arrives_free_with_the_first_rotten_units() -> void:
	var save := _dealt_up_to_combo()
	save.stamped.append("catch_combo")
	var coins := save.coins
	var findings := save.findings
	SaveManager.save = save
	var bin: Node3D = auto_free(BIN_SCENE.instantiate())
	add_child(bin)
	assert_bool(bin.visible).is_false()

	bin._process(0.0)

	assert_bool(save.rotten_unlocked).is_true()
	assert_bool(bin.visible).is_true()
	assert_int(save.coins).is_equal(coins)
	assert_int(save.findings).is_equal(findings)


func test_a_save_with_rotten_units_already_on_loads_with_the_bin_on_the_desk() -> void:
	var save := _dealt_up_to_combo()
	save.rotten_unlocked = true
	SaveManager.save = save
	var bin: Node3D = auto_free(BIN_SCENE.instantiate())
	add_child(bin)

	assert_bool(bin.visible).is_true()


func _bin_with_cabbage(setup: Callable) -> Array:
	var save := SaveGame.new()
	save.rotten_unlocked = true
	save.stock = 5
	SaveManager.save = save
	var bin: RottenBin = auto_free(BIN_SCENE.instantiate())
	add_child(bin)
	var cabbage := preload("res://entities/cabbage/cabbage.tscn").instantiate() as Cabbage
	cabbage.rotten = true
	add_child(auto_free(cabbage))
	cabbage.global_position = bin.global_position + Vector3(0.03, 0.1, 0.0)
	setup.call(cabbage)
	bin._physics_process(1.0)
	return [cabbage, save]


func test_a_unit_rolled_or_bumped_into_the_mouth_is_popped_back_out_not_binned() -> void:
	var got := _bin_with_cabbage(func(_c: Cabbage) -> void: pass)
	var cabbage: Cabbage = got[0]

	assert_bool(cabbage.sold).is_false()
	assert_int((got[1] as SaveGame).stock).is_equal(5)
	assert_float(cabbage.linear_velocity.y).is_greater(0.0)


func test_a_unit_the_player_lets_go_of_over_the_mouth_is_binned() -> void:
	var got := _bin_with_cabbage(func(c: Cabbage) -> void: c.get_node("Interactable").released.emit())

	assert_bool((got[0] as Cabbage).sold).is_true()
	assert_int((got[1] as SaveGame).stock).is_equal(4)


func test_a_unit_let_go_away_from_the_bin_that_rolls_in_is_popped_back_out() -> void:
	var got := _bin_with_cabbage(func(c: Cabbage) -> void:
		var at := c.global_position
		c.global_position = at + Vector3(0.6, 0.0, -0.3)
		c.get_node("Interactable").released.emit()
		c.global_position = at)

	assert_bool((got[0] as Cabbage).sold).is_false()
	assert_int((got[1] as SaveGame).stock).is_equal(5)


func test_a_short_toss_just_past_the_mouth_still_counts_as_aimed_at_the_bin() -> void:
	assert_bool(Bin.let_go_over(Vector3.ZERO, Vector3(0.25, 1.0, 0.0), 0.2)).is_true()
	assert_bool(Bin.let_go_over(Vector3.ZERO, Vector3(0.5, 0.9, 0.0), 0.2)).is_false()


func test_a_hired_hands_lob_is_binned_but_its_mark_runs_out() -> void:
	var lobbed := _bin_with_cabbage(func(c: Cabbage) -> void: c.aim_for_bin(0.5))
	var stale := _bin_with_cabbage(func(c: Cabbage) -> void: c.aim_for_bin(-0.1))

	assert_bool((lobbed[0] as Cabbage).sold).is_true()
	assert_bool((stale[0] as Cabbage).sold).is_false()


func test_a_rejected_unit_never_pops_toward_the_screen_bottom() -> void:
	assert_float(Bin.reject_velocity(Vector3.ZERO, Vector3(0.0, 0.0, 0.05)).z).is_less_equal(0.0)
	assert_float(Bin.reject_velocity(Vector3.ZERO, Vector3.ZERO).z).is_less(0.0)
	assert_float(Bin.reject_velocity(Vector3.ZERO, Vector3(0.05, 0.0, 0.0)).x).is_greater(0.0)


func test_the_fine_notice_says_when_a_rotten_cabbage_burst_on_the_sales_desk() -> void:
	# The untranslated lines (the notice draws them through tr).
	assert_str(FineNotice.notice_line(true)).is_equal("A rotten cabbage burst on the sales desk.")
	assert_str(FineNotice.notice_line(false)).is_equal("A rotten cabbage was offered to the public.")


## A bin with the world's desk dust, and a unit of `kind` ("rotten", "fresh", "mini", "golden") let go
## at `from` (relative to the bin) moving at `velocity`, its bin mark set as the hand's let-go sets it
## (Cabbage.bin_grace); then one look over the mouth. [cabbage, bin, dust].
func _flicked(kind: String, from: Vector3, velocity: Vector3) -> Array:
	var save := SaveGame.new()
	save.rotten_unlocked = true
	save.stock = 5
	SaveManager.save = save
	var dust: DeskDust = auto_free(preload("res://entities/components/desk_dust.tscn").instantiate())
	add_child(dust)
	var bin: RottenBin = auto_free(BIN_SCENE.instantiate())
	add_child(bin)
	var cabbage := preload("res://entities/cabbage/cabbage.tscn").instantiate() as Cabbage
	cabbage.rotten = kind == "rotten"
	cabbage.mini = kind == "mini"
	cabbage.golden = kind == "golden"
	add_child(auto_free(cabbage))
	cabbage.global_position = bin.global_position + from
	cabbage.linear_velocity = velocity
	var grace := Cabbage.bin_grace(cabbage.rotten, bin.global_position, cabbage.global_position, velocity, bin.mouth_reach())
	if grace > 0.0:
		cabbage.aim_for_bin(grace)
	bin._physics_process(1.0)
	return [cabbage, bin, dust]


func test_a_rotten_cabbage_flicked_down_the_mat_at_the_bin_lands_in_it() -> void:
	var got := _flicked("rotten", Vector3(0.0, 0.12, -0.45), Vector3(0.0, 0.0, 3.5))
	assert_bool((got[0] as Cabbage).sold).is_true()


func test_a_flick_from_across_the_mat_counts_for_a_rotten_cabbage_only() -> void:
	var bin := Vector3(0.95, 0.76, 1.04)
	var at := Vector3(0.6, 0.9, 0.0)
	var at_bin := (bin - at) * Vector3(1, 0, 1) * 3.0
	assert_float(Cabbage.bin_grace(true, bin, at, at_bin, 0.24)).is_greater(Cabbage.BIN_GRACE)
	for kind: String in ["fresh", "mini", "golden"]:
		assert_float(Cabbage.bin_grace(false, bin, at, at_bin, 0.24)).override_failure_message(kind).is_less(0.0)


func test_a_fresh_mini_or_golden_cabbage_flicked_at_the_bin_is_not_binned() -> void:
	for kind: String in ["fresh", "mini", "golden"]:
		var got := _flicked(kind, Vector3(0.0, 0.12, -0.45), Vector3(0.0, 0.0, 3.5))
		assert_bool((got[0] as Cabbage).sold).override_failure_message(kind).is_false()


func test_a_rotten_cabbage_flicked_past_the_bin_or_away_from_it_is_not_aimed_at_it() -> void:
	var bin := Vector3.ZERO
	assert_float(Bin.flick_eta(bin, Vector3(0, 0, -1), Vector3(0, 0, -3), 0.24)).is_less(0.0)  # away
	assert_float(Bin.flick_eta(bin, Vector3(0, 0, -1), Vector3(3, 0, 1), 0.24)).is_less(0.0)  # wide
	assert_float(Bin.flick_eta(bin, Vector3(0, 0, -1), Vector3(0, 0, 0.5), 0.24)).is_less(0.0)  # a nudge, no flick
	assert_float(Bin.flick_eta(bin, Vector3(0, 0, -1), Vector3(0, 0, 2), 0.24)).is_equal_approx(0.5, 0.0001)


## A unit of `kind` let go over the mouth, once it has dropped in: [exhale, dust puffs fired].
func _binned(kind: String) -> Array:
	var got := _flicked(kind, Vector3(0.03, 0.1, 0.0), Vector3.ZERO)
	await get_tree().create_timer(Bin.FALL_TIME).timeout
	var puffs := (got[2] as Node).get_children().filter(func(c: Node) -> bool: return c is ParticleCue and c.bursts > 0)
	return [(got[1] as Node).get_node("Exhale"), puffs.size()]


func test_binning_a_rotten_cabbage_puffs_desk_dust_and_exhales_spores_from_the_mouth() -> void:
	var got: Array = await _binned("rotten")
	assert_int((got[0] as ParticleCue).bursts).is_equal(1)
	assert_that((got[0] as ParticleCue).color).is_equal(Bin.EXHALE_ROTTEN)
	assert_int(got[1]).is_equal(1)


func test_binning_a_fresh_cabbage_puffs_too_with_a_paler_dry_breath() -> void:
	var got: Array = await _binned("fresh")
	assert_int((got[0] as ParticleCue).bursts).is_equal(1)
	assert_that((got[0] as ParticleCue).color).is_equal(Bin.EXHALE_FRESH)
	assert_int(got[1]).is_equal(1)


func test_the_bins_dust_ring_hugs_its_rim_and_its_breath_stays_at_the_mouth() -> void:
	var got := _flicked("rotten", Vector3(0.03, 0.1, 0.0), Vector3.ZERO)
	await get_tree().create_timer(Bin.FALL_TIME).timeout
	var ring: ParticleCue = (got[2] as Node).get_children().filter(func(c: Node) -> bool: return c is ParticleCue and c.bursts > 0)[0]
	var mouth := Bin.MOUTH * Bin.MODEL_SCALE
	assert_float(ring.scale.x * ring.emission_ring_radius).is_less_equal(mouth * 1.3)
	assert_float(ring.scale.x * ring.emission_ring_radius).is_greater_equal(mouth)  # Round the rim, not inside it.
	var exhale: ParticleCue = (got[1] as Node).get_node("Exhale")
	assert_float(exhale.initial_velocity_max * exhale.lifetime).is_less_equal(0.1)


func test_a_flicked_rotten_cabbage_gets_the_bin_puff_too() -> void:
	var got := _flicked("rotten", Vector3(0.0, 0.12, -0.45), Vector3(0.0, 0.0, 3.5))
	await get_tree().create_timer(Bin.FALL_TIME).timeout
	assert_int(((got[1] as Node).get_node("Exhale") as ParticleCue).bursts).is_equal(1)


func test_rotten_cabbages_seep_spores_in_their_last_ten_seconds_twice_as_often_in_the_quiver() -> void:
	assert_int(Bin.spore_weight(Bin.SPORE_FROM + 1.0)).is_equal(0)
	assert_int(Bin.spore_weight(Bin.SPORE_FROM - 1.0)).is_equal(1)
	assert_int(Bin.spore_weight(Cabbage.QUIVER_FROM - 0.5)).is_equal(2)


func test_the_fine_notice_strikes_a_red_deducted_box_a_moment_after_it_lands() -> void:
	assert_float(FineNotice.deduct_at(FineNotice.IN_TIME)).is_equal(0.0)
	assert_float(FineNotice.deduct_at(FineNotice.IN_TIME + FineNotice.DEDUCT_AFTER + FineNotice.DEDUCT_TIME / 2.0)).is_equal_approx(0.5, 0.001)
	assert_float(FineNotice.deduct_at(FineNotice.HOLD)).is_equal(1.0)


## `_rebated` up to SPOILAGE PREMIUM, then the nuclear bin ladder up to `last` (bought, in tree_bought).
func _nuclear_rebated(last: String, price: int, condense: int) -> SaveGame:
	var save := _rebated("bin_rebate_5", price)
	save.condense = condense
	for i in range(1, 6):
		var id := "bin_nuclear_%d" % i
		Projector.apply(id, save)
		save.tree_bought.append(id)
		if id == last:
			break
	return save


func test_the_nuclear_bin_ladder_pays_35_50_80_100_then_150_percent_of_a_condensed_cabbages_sale() -> void:
	var paid: Array[int] = []
	for i in range(1, 6):
		paid.append(Bin.rebate(_nuclear_rebated("bin_nuclear_%d" % i, 200, 96)))
	assert_array(paid).is_equal([6720, 9600, 15360, 19200, 28800])  # 200 × 96 × 35, 50, 80, 100, 150%.


func test_the_condense_counts_in_the_rebate_only_once_the_first_nuclear_bin_step_is_bought() -> void:
	var save := _rebated("bin_rebate_5", 200)
	save.condense = 96
	assert_int(Bin.rebate(save)).is_equal(30)  # SPOILAGE PREMIUM alone: 15% of one cabbage.


func test_every_nuclear_bin_step_is_paid_in_cabbages_too_and_only_the_first_waits_for_nuclear_research() -> void:
	for i in range(1, 6):
		var node := Projector.node_data("bin_nuclear_%d" % i)
		assert_int(node.get("also", {}).get("stock", 0)).is_greater(0)
		assert_bool(node.get("needs", []).has("nuclear_research")).is_equal(i == 1)
