extends GdUnitTestSuite


func test_a_hovered_key_sinks_a_little_under_the_fingertip_and_a_pressed_one_bottoms_out() -> void:
	assert_float(BoneKey.sink(false, false)).is_equal(0.0)
	assert_float(BoneKey.sink(true, false)).is_greater(0.0)
	assert_float(BoneKey.sink(true, false)).is_less_equal(0.2)
	assert_float(BoneKey.sink(true, true)).is_equal(1.0)
	assert_float(BoneKey.sink(false, true)).is_equal(1.0)
