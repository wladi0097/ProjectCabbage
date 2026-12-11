extends GdUnitTestSuite


func _owner() -> Node:
	var node: Node = auto_free(Node.new())
	add_child(node)
	return node


func test_money_rolls_to_a_new_total_instead_of_jumping() -> void:
	var money := RollingNumber.new(100)
	money.to(1100, _owner())
	assert_int(money.value()).is_equal(100)
	money._roll.custom_step(0.1)
	assert_int(money.value()).is_greater(100).is_less(1100)


func test_a_roll_always_ends_on_the_exact_total() -> void:
	var money := RollingNumber.new(7)
	money.to(123456789, _owner())
	money._roll.custom_step(5.0)
	assert_bool(money.rolling()).is_false()
	assert_int(money.value()).is_equal(123456789)


func test_a_roll_starts_fast_and_eases_into_the_total() -> void:
	var money := RollingNumber.new(0)
	money.to(1000, _owner())
	var time := RollingNumber.roll_time(1000)
	money._roll.custom_step(time / 4.0)
	assert_int(money.value()).is_greater(500)


func test_bigger_jumps_roll_longer_within_a_quarter_to_six_tenths_of_a_second() -> void:
	assert_float(RollingNumber.roll_time(1)).is_between(0.25, 0.3)
	assert_float(RollingNumber.roll_time(-5000)).is_greater(RollingNumber.roll_time(50))
	assert_float(RollingNumber.roll_time(1e12)).is_equal_approx(0.6, 0.0001)


func test_a_new_total_mid_roll_rolls_on_from_where_the_figure_is() -> void:
	var host := _owner()
	var money := RollingNumber.new(0)
	money.to(1000, host)
	money._roll.custom_step(0.1)
	var midway := money.value()
	money.to(5000, host)
	assert_int(money.value()).is_equal(midway)
	money._roll.custom_step(5.0)
	assert_int(money.value()).is_equal(5000)


func test_out_of_sight_the_figure_jumps_straight_to_the_total() -> void:
	var host := _owner()
	var money := RollingNumber.new(0)
	money.to(1000, host)
	money._roll.custom_step(0.05)
	money.to(1000, host, false)
	assert_bool(money.rolling()).is_false()
	assert_int(money.value()).is_equal(1000)


func test_a_screen_figure_snaps_on_first_show_and_out_of_sight_and_rolls_only_while_watched() -> void:
	var money := RollingNumber.new()
	var host := _owner()
	money.follow(500, host, true)  # First show: no roll up from 0.
	assert_int(money.value()).is_equal(500)
	money.follow(900, host, false)  # Out of sight: at once.
	assert_int(money.value()).is_equal(900)
	money.follow(900, host, true)
	money.follow(100, host, true)  # Watched: rolls.
	assert_bool(money.rolling()).is_true()
	money._roll.custom_step(1.0)
	assert_int(money.value()).is_equal(100)
