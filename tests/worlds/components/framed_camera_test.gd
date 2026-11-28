extends GdUnitTestSuite

const FramedCamera := preload("res://worlds/components/framed_camera.gd")


func test_on_a_square_screen_the_horizontal_view_equals_the_vertical_one() -> void:
	assert_float(FramedCamera.horizontal_fov(60.0, 1.0)).is_equal_approx(60.0, 0.0001)


func test_a_16_9_view_with_60_degrees_vertical_spans_about_91_5_degrees_across() -> void:
	# 2 * atan(tan(30 deg) * 16 / 9)
	assert_float(FramedCamera.horizontal_fov(60.0, FramedCamera.SAFE_ASPECT)).is_equal_approx(91.49, 0.01)


func test_converting_back_from_the_horizontal_view_gives_the_authored_vertical_one() -> void:
	var across := FramedCamera.horizontal_fov(50.0, FramedCamera.SAFE_ASPECT)
	assert_float(FramedCamera.horizontal_fov(across, 1.0 / FramedCamera.SAFE_ASPECT)).is_equal_approx(50.0, 0.0001)


func test_a_16_9_screen_lays_out_on_the_authored_1920_by_1080() -> void:
	assert_that(FramedCamera.content_size(16.0 / 9.0)).is_equal(Vector2i(1920, 1080))


func test_real_21_9_monitors_get_no_black_bars() -> void:
	for screen: Vector2 in [Vector2(2560, 1080), Vector2(3440, 1440), Vector2(3840, 1600)]:
		assert_that(FramedCamera.content_size(screen.x / screen.y)).is_equal(Vector2i(1920, 1080))


func test_a_32_9_monitor_is_barred_to_the_widest_supported_shape() -> void:
	assert_that(FramedCamera.content_size(32.0 / 9.0)).is_equal(Vector2i(2592, 1080))
