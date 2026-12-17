extends GdUnitTestSuite

const CELL := preload("res://entities/hand_schedule/schedule_cell.tscn")


func _cell() -> ScheduleCell:
	var cell: ScheduleCell = auto_free(CELL.instantiate())
	add_child(cell)
	return cell


func test_striking_a_kind_slams_the_stamp_down_from_big_and_faint_to_its_size_in_full_ink() -> void:
	var cell := _cell()
	var stamp: Label = cell.get_node("Stamp")
	cell.show_state(true, false)
	cell.show_state(true, true)
	assert_bool(stamp.visible).is_true()
	assert_vector(stamp.scale).is_equal_approx(Vector2.ONE * ScheduleCell.LAND_SCALE, Vector2.ONE * 0.01)
	assert_float(stamp.modulate.a).is_equal_approx(ScheduleCell.LAND_INK, 0.01)
	assert_float(absf(rad_to_deg(stamp.rotation))).is_less_equal(ScheduleCell.LAND_TILT)
	_step(ScheduleCell.FADE_TIME)
	assert_vector(stamp.scale).is_equal_approx(Vector2.ONE, Vector2.ONE * 0.001)
	assert_float(stamp.modulate.a).is_equal_approx(1.0, 0.001)
	assert_float((cell.get_node("Picture") as CanvasItem).modulate.a).is_equal_approx(ScheduleCell.STRUCK, 0.001)


func test_clearing_a_kind_fades_the_stamp_away() -> void:
	var cell := _cell()
	var stamp: Label = cell.get_node("Stamp")
	cell.show_state(true, true)
	cell.show_state(true, false)
	assert_bool(stamp.visible).is_true()
	_step(ScheduleCell.FADE_TIME + 0.01)
	assert_bool(stamp.visible).is_false()


func test_a_kind_already_struck_when_the_paper_opens_shows_its_stamp_still() -> void:
	var cell := _cell()
	var stamp: Label = cell.get_node("Stamp")
	cell.show_state(true, true)
	assert_bool(stamp.visible).is_true()
	assert_vector(stamp.scale).is_equal(Vector2.ONE)
	assert_float(stamp.modulate.a).is_equal(1.0)


func test_the_paper_redrawn_every_frame_does_not_restart_the_stamp() -> void:
	var cell := _cell()
	var stamp: Label = cell.get_node("Stamp")
	cell.show_state(true, false)
	cell.show_state(true, true)
	await await_millis(40)
	var mid := stamp.scale
	cell.show_state(true, true)
	assert_vector(stamp.scale).is_equal(mid)


## Steps every running tween `seconds` of game time at once: no frame drops in between.
func _step(seconds: float) -> void:
	for tween in get_tree().get_processed_tweens():
		tween.custom_step(seconds)
