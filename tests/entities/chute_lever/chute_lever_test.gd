extends GdUnitTestSuite

const SCENE := preload("res://entities/chute_lever/chute_lever.tscn")

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save


func after_test() -> void:
	SaveManager.save = _real_save


func _lever(save: SaveGame) -> ChuteLever:
	SaveManager.save = save
	var lever: ChuteLever = auto_free(SCENE.instantiate())
	add_child(lever)
	return lever


func test_the_chute_lever_only_appears_once_its_card_is_stamped() -> void:
	var save := SaveGame.new()
	assert_bool(ChuteLever.bought(save)).is_false()
	assert_bool(_lever(save).visible).is_false()
	save.stamped.append("chute_control")
	assert_bool(ChuteLever.bought(save)).is_true()


func test_a_hidden_lever_cannot_be_grabbed() -> void:
	var lever := _lever(SaveGame.new())
	for shape in _pick_shapes(lever):
		assert_bool(shape.disabled).is_true()


## The hand grabs an Interactable at its body's centre: that is the black rubber grip at the arm's
## end (chute_lever_geo.py: y 0.222, z -0.02..0.094), not the hub on the axle.
func test_the_hand_grabs_the_lever_by_its_rubber_grip_not_by_the_hub() -> void:
	var handle := _lever(SaveGame.new()).get_node("Arm/Handle") as Node3D
	assert_vector(handle.position).is_equal_approx(Vector3(0, 0.222, 0.037), Vector3.ONE * 0.01)


func _pick_shapes(lever: ChuteLever) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	out.assign(lever.get_node("Arm/Handle").find_children("*", "CollisionShape3D", false, false))
	return out


## Whether arm point `at` (the Arm's frame) lies in one of the handle's pick shapes (cylinders).
func _picks(lever: ChuteLever, at: Vector3) -> bool:
	var arm := lever.get_node("Arm") as Node3D
	for shape in _pick_shapes(lever):
		var local := (arm.global_transform.affine_inverse() * shape.global_transform).affine_inverse() * at
		var c := shape.shape as CylinderShape3D
		if Vector2(local.x, local.z).length() <= c.radius and absf(local.y) <= c.height / 2.0:
			return true
	return false


func test_the_levers_pick_area_is_its_grip_and_rod_a_centimetre_round_them_not_a_box_round_the_arm() -> void:
	var lever := _lever(SaveGame.new())
	var arm := lever.get_node("Arm") as Node3D
	var mesh := lever.get_node("Arm/Lever") as MeshInstance3D
	var drawn := arm.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
	for shape in _pick_shapes(lever):
		var box := arm.global_transform.affine_inverse() * shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
		assert_bool(drawn.grow(0.013).encloses(box)).override_failure_message("%s reaches past the arm: %s" % [shape.name, box]).is_true()
	# The rubber grip (chute_lever_geo.py: y 0.18..0.26, z -0.02..0.094) and the rod down to the hub are on it...
	for at: Vector3 in [Vector3(0, 0.222, 0.037), Vector3(0.03, 0.222, -0.015), Vector3(0, 0.222, 0.09), Vector3(0, 0.1, 0)]:
		assert_bool(_picks(lever, at)).override_failure_message("not picked at %s" % at).is_true()
	# ...2 cm off the grip's round side, the corners a box round it held, and the hub are not.
	for at: Vector3 in [Vector3(0.06, 0.222, 0.037), Vector3(0, 0.29, 0.037), Vector3(0.04, 0.27, 0.037), Vector3(0, -0.06, 0)]:
		assert_bool(_picks(lever, at)).override_failure_message("picked at %s" % at).is_false()


func test_pulling_the_lever_shuts_the_chute_and_pulling_again_opens_it() -> void:
	var save := SaveGame.new()
	save.stamped.append("chute_control")
	var lever := _lever(save)
	lever.pull()
	assert_bool(save.chute_blocked).is_true()
	lever.pull()
	assert_bool(save.chute_blocked).is_false()


func test_the_lever_is_down_and_the_flap_across_the_chute_while_blocked() -> void:
	assert_float(ChuteLever.lever_angle(true)).is_greater(ChuteLever.lever_angle(false))
	assert_float(ChuteLever.flap_angle(true)).is_equal(ChuteLever.FLAP_SHUT)
	assert_float(ChuteLever.flap_angle(false)).is_equal(ChuteLever.FLAP_OPEN)


func test_a_loaded_save_shows_the_lever_and_flap_where_they_were_left() -> void:
	var save := SaveGame.new()
	save.stamped.append("chute_control")
	save.chute_blocked = true
	var lever := _lever(save)
	assert_bool(lever.visible).is_true()
	assert_float((lever.get_node("Arm") as Node3D).rotation.z).is_equal_approx(ChuteLever.PULLED_ANGLE, 0.0001)
	assert_float((lever.get_node("Flap") as Node3D).rotation.z).is_equal_approx(ChuteLever.FLAP_SHUT, 0.0001)


## Open, the flap swings out to the screen's right (up the chute, away from the mat), lying about level.
func test_the_open_flap_swings_up_the_chute_to_the_right() -> void:
	assert_float(ChuteLever.FLAP_OPEN).is_greater(0.0)
	var flap_end := Vector3.DOWN.rotated(Vector3.BACK, ChuteLever.FLAP_OPEN)
	assert_float(flap_end.x).is_greater(0.9)



func test_pulling_down_plays_the_slam_and_pulling_up_cuts_it_for_the_ratchet() -> void:
	var save := SaveGame.new()
	save.stamped.append("chute_control")
	var lever := _lever(save)
	var shut := lever.get_node("Flap/Shut") as AudioStreamPlayer3D
	var lift := lever.get_node("Flap/Lift") as AudioStreamPlayer3D
	assert_object(shut.stream).is_not_null()
	assert_object(lift.stream).is_not_null()
	lever.pull()
	assert_bool(shut.playing).is_true()
	assert_bool(lift.playing).is_false()
	lever.pull()
	assert_bool(shut.playing).is_false()
	assert_bool(lift.playing).is_true()


func test_the_lever_thuds_onto_the_chute_when_its_card_is_stamped() -> void:
	var save := SaveGame.new()
	var lever := _lever(save)
	var land := lever.get_node("Land") as AudioStreamPlayer3D
	assert_object(land.stream).is_not_null()
	assert_bool(land.playing).is_false()
	save.stamped.append("chute_control")
	lever._process(0.0)
	assert_bool(land.playing).is_true()


func test_hovered_the_lever_takes_up_its_slack_toward_the_way_it_will_swing() -> void:
	assert_float(ChuteLever.hover_nudge(false)).is_greater(0.0)  # Open: the next pull swings it down.
	assert_float(ChuteLever.hover_nudge(true)).is_less(0.0)  # Shut: the next pull lifts it.
	assert_float(signf(ChuteLever.hover_nudge(false))).is_equal(
			signf(ChuteLever.lever_angle(true) - ChuteLever.lever_angle(false)))


func test_hovering_the_lever_ticks_and_nudges_it_and_it_settles_back_when_the_hand_leaves() -> void:
	var save := SaveGame.new()
	save.stamped.append(ChuteLever.CARD)
	var lever := _lever(save)
	var handle := lever.get_node("Arm/Handle/Interactable") as Interactable
	var arm := lever.get_node("Arm/Lever") as Node3D
	handle.hovered.emit()
	assert_bool((lever.get_node("HoverTick") as SoundCue).playing).is_true()
	await await_millis(int(Interactable.HOVER_IN * 1000.0) + 250)
	assert_float(arm.rotation.z).is_equal_approx(ChuteLever.hover_nudge(false), 0.001)
	handle.unhovered.emit()
	await await_millis(int(Interactable.HOVER_OUT * 1000.0) + 250)
	assert_float(arm.rotation.z).is_equal_approx(0.0, 0.001)


func test_the_lever_swings_to_follow_the_chute_panels_open_switch() -> void:
	var save := SaveGame.new()
	save.stamped.append("chute_control")
	var lever := _lever(save)
	save.chute_blocked = true  # Shut on the chute panel, not by the lever.
	lever._process(0.016)
	await get_tree().create_timer(ChuteLever.SWING_TIME + 0.5).timeout
	assert_float((lever.get_node("Arm") as Node3D).rotation.z).is_equal_approx(ChuteLever.lever_angle(true), 0.01)
	assert_float((lever.get_node("Flap") as Node3D).rotation.z).is_equal_approx(ChuteLever.flap_angle(true), 0.01)
