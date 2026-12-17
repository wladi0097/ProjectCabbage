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


## Plays the camera's own frames for `seconds` at 60 fps; the largest shake offset seen.
func _run(camera: FramedCamera, seconds: float, rest := Vector2.ZERO) -> float:
	var most := 0.0
	for i in roundi(seconds * 60.0):
		camera._process(1.0 / 60.0)
		most = maxf(most, (Vector2(camera.h_offset, camera.v_offset) - rest).length())
	return most


func test_a_stamp_shake_moves_the_view_a_few_millimetres_and_ends_exactly_where_it_was() -> void:
	var kept := SaveManager.settings
	SaveManager.settings = SettingsResource.new()
	var camera: FramedCamera = auto_free(FramedCamera.new())
	camera.h_offset = 0.01  # Some other motion's offset: the shake adds to it.
	var start := camera.h_offset  # As the camera stores it (single precision).
	camera.shake()
	var most := _run(camera, FramedCamera.SHAKE_TIME + 0.1, Vector2(0.01, 0.0))
	assert_float(most).is_greater(0.001)
	assert_float(most).is_less_equal(FramedCamera.SHAKE_AMOUNT * 1.5)
	assert_float(camera.h_offset).is_equal(start)
	assert_float(camera.v_offset).is_equal(0.0)
	SaveManager.settings = kept


func test_an_offset_set_by_something_else_during_a_shake_is_kept_once_it_ends() -> void:
	var kept := SaveManager.settings
	SaveManager.settings = SettingsResource.new()
	var camera: FramedCamera = auto_free(FramedCamera.new())
	camera.shake()
	_run(camera, 0.05)
	camera.h_offset = 0.3
	var set_to := camera.h_offset
	_run(camera, FramedCamera.SHAKE_TIME)
	assert_float(camera.h_offset).is_equal(set_to)
	assert_float(camera.v_offset).is_equal(0.0)
	SaveManager.settings = kept


func test_with_camera_shake_turned_off_a_stamp_never_moves_the_view() -> void:
	var kept := SaveManager.settings
	SaveManager.settings = SettingsResource.new()
	SaveManager.settings.allow_camera_shake = false
	var camera: FramedCamera = auto_free(FramedCamera.new())
	camera.shake()
	assert_float(_run(camera, FramedCamera.SHAKE_TIME)).is_equal(0.0)
	SaveManager.settings = kept

func test_a_plain_shake_swings_exactly_as_it_always_did() -> void:
	for i in 16:
		var t := FramedCamera.SHAKE_TIME * i / 16.0
		var fade := pow(1.0 - t / 0.15, 2.0)
		var was := Vector2(sin(TAU * 28.0 * t), sin(TAU * 28.0 * 0.7 * t + 1.0)) * 0.004 * fade
		assert_vector(FramedCamera.shake_at(t)).is_equal_approx(was, Vector2.ONE * 0.000001)
		assert_vector(FramedCamera.shake_at(t, 1.0)).is_equal(FramedCamera.shake_at(t))
	assert_float(FramedCamera.shake_time()).is_equal(FramedCamera.SHAKE_TIME)


## The largest offset a shake of `strength` reaches, sampled finely.
func _peak(strength: float) -> float:
	var most := 0.0
	for i in 600:
		most = maxf(most, FramedCamera.shake_at(FramedCamera.shake_time(strength) * i / 600.0, strength).length())
	return most


func test_a_stronger_shake_swings_further_and_longer_and_still_ends_exactly_at_zero() -> void:
	assert_float(_peak(2.0)).is_greater(_peak(1.0) * 1.6)
	assert_float(_peak(2.0)).is_less_equal(FramedCamera.SHAKE_AMOUNT * 2.0 * 1.5)
	assert_float(FramedCamera.shake_time(2.0)).is_greater(FramedCamera.SHAKE_TIME)
	assert_vector(FramedCamera.shake_at(FramedCamera.shake_time(2.0), 2.0)).is_equal(Vector2.ZERO)
	assert_vector(FramedCamera.shake_at(FramedCamera.shake_time(2.0) + 0.1, 2.0)).is_equal(Vector2.ZERO)


func test_a_strong_shake_on_the_camera_ends_exactly_where_the_view_was() -> void:
	var kept := SaveManager.settings
	SaveManager.settings = SettingsResource.new()
	var camera: FramedCamera = auto_free(FramedCamera.new())
	camera.shake(1.8)
	var most := _run(camera, FramedCamera.shake_time(1.8) + 0.1)
	assert_float(most).is_greater(FramedCamera.SHAKE_AMOUNT)
	assert_float(camera.h_offset).is_equal(0.0)
	assert_float(camera.v_offset).is_equal(0.0)
	SaveManager.settings = kept
