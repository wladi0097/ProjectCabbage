extends GdUnitTestSuite


func _slip(scene := "res://entities/map_table/war_debut_slip.tscn") -> WarSlip:
	var slip: WarSlip = auto_free(load(scene).instantiate())
	add_child(slip)
	return slip


## Laid and slid in: the slip lies at rest, its paper about to wiggle.
func _laid(slip: WarSlip) -> Node3D:
	slip.lay(Vector3.ZERO)
	slip._moving.custom_step(1.0)
	return slip.get_node("Paper")


func test_the_new_structure_slip_wiggles_like_a_tray_form_as_soon_as_it_lies_and_again_every_beat() -> void:
	var slip := _slip()
	slip.debut("cannon")
	var paper := _laid(slip)
	assert_bool(slip.wiggling).is_true()
	slip._wiggle.custom_step(UpgradeCard.NUDGE_OUT)  # The tray form's nudge: up first...
	assert_float(paper.position.y).is_equal_approx(UpgradeCard.NUDGE_LIFT, 0.001)
	slip._wiggle.custom_step(UpgradeCard.NUDGE_STEP)  # ...then the rock.
	assert_float(paper.rotation.z).is_equal_approx(UpgradeCard.NUDGE_ROCK, 0.001)
	slip._wiggle.custom_step(WarSlip.NUDGE_EVERY - UpgradeCard.NUDGE_OUT - UpgradeCard.NUDGE_STEP)
	assert_float(paper.position.y).is_equal_approx(0.0, 0.001)  # Back at rest, one beat on...
	slip._wiggle.custom_step(UpgradeCard.NUDGE_OUT)
	assert_float(paper.position.y).is_equal_approx(UpgradeCard.NUDGE_LIFT, 0.001)  # ...and up again.


func test_a_calmed_new_structure_slip_lies_still_for_good() -> void:
	var slip := _slip()
	slip.debut("cannon")
	var paper := _laid(slip)
	slip._wiggle.custom_step(UpgradeCard.NUDGE_OUT + UpgradeCard.NUDGE_STEP)
	slip.calm()
	assert_bool(slip.wiggling).is_false()
	assert_bool(slip._wiggle.is_valid()).is_false()
	assert_vector(paper.position).is_equal(Vector3.ZERO)
	assert_float(paper.rotation.z).is_equal(0.0)


func test_a_new_structure_slip_read_while_it_slides_in_never_starts_wiggling() -> void:
	var slip := _slip()
	slip.debut("cannon")
	slip.lay(Vector3.ZERO)
	slip._moving.custom_step(WarSlip.SLIDE_TIME / 2.0)
	slip.calm()  # Hovered on the way in.
	slip._moving.custom_step(1.0)
	assert_bool(slip.wiggling).is_false()
	assert_object(slip._wiggle).is_null()


func test_filing_the_new_structure_slip_stops_its_wiggle() -> void:
	var slip := _slip()
	slip.debut("cannon")
	_laid(slip)
	assert_bool(slip.file()).is_true()
	assert_bool(slip.wiggling).is_false()


func test_the_final_acquisition_slip_never_wiggles() -> void:
	var slip := _slip("res://entities/map_table/war_slip.tscn")
	slip.final("Endmark Isle", "")
	_laid(slip)
	assert_bool(slip.wiggling).is_false()
	assert_object(slip._wiggle).is_null()


func test_the_debut_slip_text_is_centred() -> void:
	var slip := _slip()
	slip.debut("cannon")
	var page := (slip.get_node("Page") as SubViewport).size.x
	for part: String in ["FormLine", "Title"]:
		var label := slip.get_node("Page/Form/" + part) as Label
		assert_int(label.horizontal_alignment).override_failure_message(part).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
		assert_float(label.position.x + label.size.x / 2.0).override_failure_message(part).is_equal_approx(page / 2.0, 1.0)
