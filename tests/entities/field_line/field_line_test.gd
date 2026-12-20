extends GdUnitTestSuite

const SCENE := preload("res://entities/field_line/field_line.tscn")
const HANDSET := "Model/Armature/Skeleton3D/ReceiverMount/Handset"
## Long enough for the handset to be fully up.
const LIFTED := FieldLine.SWING_LAG + FieldLine.SWING_TIME + 0.2


func _machine() -> FieldLine:
	var machine: FieldLine = auto_free(SCENE.instantiate())
	add_child(machine)
	return machine


func _handset_at(machine: FieldLine) -> Vector3:
	return machine.to_local((machine.get_node(HANDSET) as Node3D).global_position)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func test_a_lamp_is_lit_for_every_farm_owned_and_no_more() -> void:
	assert_int(FieldLine.lamps_lit(0)).is_equal(0)
	assert_int(FieldLine.lamps_lit(5)).is_equal(5)
	assert_int(FieldLine.lamps_lit(24)).is_equal(24)
	var machine := _machine()
	machine.show_farms(5, 24, false)
	assert_int(machine.lit()).is_equal(5)
	assert_float((machine.get_node("Model/Lamps") as MeshInstance3D).get_instance_shader_parameter(&"lit")).is_equal(5.0)


func test_the_district_has_a_lamp_for_each_of_its_24_farms_and_never_lights_more() -> void:
	assert_int(FieldLine.LAMPS).is_equal(24)
	assert_int(FieldLine.lamps_lit(30)).is_equal(24)
	assert_int(FieldLine.lamps_lit(-1)).is_equal(0)


func test_the_window_shows_the_farms_owned_and_the_total() -> void:
	assert_str(FieldLine.count_text(7, 24)).is_equal("7/24")
	var machine := _machine()
	machine.show_farms(7, 24)
	assert_str((machine.get_node("Count") as Label3D).text).is_equal("7/24")


func test_new_farms_light_their_lamps_one_after_the_other_like_relays() -> void:
	var machine := _machine()
	machine.show_farms(2, 24, false)
	machine.show_farms(5, 24)
	assert_int(machine.lit()).is_equal(2)
	# Mid-way some are lit but not all: a busy machine may lag a frame, so no exact count here.
	await _wait(FieldLine.RELAY_STEP * 1.5)
	assert_int(machine.lit()).is_between(2, 4)
	await _wait(FieldLine.RELAY_STEP * 4)
	assert_int(machine.lit()).is_equal(5)


func test_each_new_lamp_warms_up_like_a_filament_in_relay_order_and_ends_fully_lit() -> void:
	var machine := _machine()
	var lamps := machine.get_node("Model/Lamps") as MeshInstance3D
	machine.show_farms(2, 24, false)
	machine.show_farms(4, 24)
	var seen: Array[float] = []
	var until := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		seen.append(lamps.get_instance_shader_parameter(&"lit"))
	assert_float(seen.back()).is_equal(4.0)
	assert_bool(seen.any(func(v: float) -> bool: return v > 2.0 and v < 4.0 and not is_equal_approx(v, roundf(v)))).is_true()  # Part-way: warming, not switched.
	for i in range(1, seen.size()):
		assert_float(seen[i]).is_greater_equal(seen[i - 1])  # Lamp 3 warms before lamp 4, never backwards.


func test_a_loaded_save_lights_its_lamps_fully_at_once() -> void:
	var machine := _machine()
	machine.show_farms(6, 24, false)
	assert_float((machine.get_node("Model/Lamps") as MeshInstance3D).get_instance_shader_parameter(&"lit")).is_equal(6.0)


func test_farms_lost_put_their_lamps_out_at_once() -> void:
	var machine := _machine()
	machine.show_farms(9, 24, false)
	machine.show_farms(4, 24)
	assert_int(machine.lit()).is_equal(4)


func test_lifting_the_handset_opens_the_line_once_until_it_is_hung_up() -> void:
	var machine := _machine()
	var opened := [0]
	machine.line_opened.connect(func() -> void: opened[0] += 1)
	machine.lift()
	machine.lift()
	await _wait(LIFTED)
	machine.lift()
	assert_int(opened[0]).is_equal(1)
	assert_bool(machine.is_open()).is_true()
	machine.hang_up()
	machine.lift()
	await _wait(LIFTED)
	assert_int(opened[0]).is_equal(2)


func test_the_line_opens_when_the_handset_is_up_not_at_the_click() -> void:
	var machine := _machine()
	var opened := [0]
	machine.line_opened.connect(func() -> void: opened[0] += 1)
	machine.lift()
	assert_int(opened[0]).is_equal(0)


func test_the_phone_is_one_grab_zone_and_a_click_anywhere_on_it_lifts_the_handset() -> void:
	var machine := _machine()
	var grips := machine.find_children("*", "Node", true, false).filter(func(n: Node) -> bool: return n is Interactable)
	assert_int(grips.size()).is_equal(1)
	assert_int(machine.find_children("*", "CollisionShape3D", true, false).size()).is_equal(1)
	var box := machine.get_node("Body/Interactable") as Interactable
	assert_object(Interactable.of(machine.get_node("Body"))).is_same(box)
	box.grabbed.emit()
	assert_bool(machine.is_open()).is_true()


## The phone's pick area (Body/Shape) on the machine's frame: the box round its hull's points.
func _pick_box(machine: FieldLine) -> AABB:
	var points := ((machine.get_node("Body/Shape") as CollisionShape3D).shape as ConvexPolygonShape3D).points
	var at := (machine.get_node("Body") as Node3D).position
	var box := AABB(points[0] + at, Vector3.ZERO)
	for p in points:
		box = box.expand(p + at)
	return box


## The phone as drawn (box, lamps, handset in its cradle) on the machine's frame.
func _drawn(machine: FieldLine) -> AABB:
	var model := machine.find_child("field_line", true, false) as MeshInstance3D
	return machine.global_transform.affine_inverse() * model.global_transform * model.get_aabb()


func test_the_phones_one_hitbox_takes_in_the_handset_in_its_cradle() -> void:
	var machine := _machine()
	var hitbox := _pick_box(machine)
	var handset := _handset_at(machine)
	assert_bool(hitbox.has_point(handset)).is_true()
	assert_float(hitbox.end.y).is_greater(handset.y + 0.02)  # Its top too, not just its middle.
	assert_float(hitbox.size.x).is_greater_equal(0.32)  # The handset with its cups: 0.25 m.


func test_the_phones_pick_area_is_the_phone_and_a_few_millimetres_round_it() -> void:
	var machine := _machine()
	var drawn := _drawn(machine)
	var hitbox := _pick_box(machine)
	# Never past the phone's sides by more than 12 mm, nor over its top by more than the handset's
	# stir (FieldLine.LIFT * HOVER, 2 cm) and 12 mm.
	assert_bool(drawn.grow(0.012).has_point(hitbox.position)).is_true()
	assert_float(hitbox.end.x).is_less_equal(drawn.end.x + 0.012)
	assert_float(hitbox.end.z).is_less_equal(drawn.end.z + 0.012)
	assert_float(hitbox.end.y).is_less_equal(drawn.end.y + FieldLine.LIFT.y * FieldLine.HOVER + 0.012)
	# It follows the front slope down to the lamps, not a box at the deck's height all the way forward.
	var points := ((machine.get_node("Body/Shape") as CollisionShape3D).shape as ConvexPolygonShape3D).points
	var body_y := (machine.get_node("Body") as Node3D).position.y
	for p in points:
		if p.z > drawn.end.z - 0.03:
			assert_float(p.y + body_y).override_failure_message("front edge at %s" % p).is_less(0.1)


func test_the_farm_sign_sits_in_the_count_window_left_of_the_numbers() -> void:
	var machine := _machine()
	var farm_sign := machine.get_node("FarmSign") as Sprite3D
	var count := machine.get_node("Count") as Label3D
	assert_float(farm_sign.position.x).is_less(count.position.x)
	assert_bool(farm_sign.transform.basis.is_equal_approx(count.transform.basis)).is_true()  # On the same glass.
	assert_object(farm_sign.modulate).is_equal(count.modulate)  # Lit like the numbers.


func test_the_handset_sits_behind_the_lamp_field_as_the_player_sees_it() -> void:
	# The camera looks from +z: smaller z is further up the screen, nearer the middle of the desk.
	var machine := _machine()
	var lamps := machine.get_node("Model/Lamps") as MeshInstance3D
	var field := lamps.global_transform * lamps.get_aabb()
	var handset := _handset_at(machine)
	assert_float(handset.z).is_less(machine.to_local(field.position).z)
	assert_float(handset.y).is_greater(machine.to_local(field.end).y)  # On the raised deck: the slope never hides it.
	var window := (machine.get_node("Count") as Node3D).position
	assert_float(window.z).is_greater(handset.z)
	assert_float(machine.to_local(field.get_center()).z).is_greater(0.0)  # The lamps on the near half,
	assert_float(handset.z).is_less(0.0)  # the handset on the far one.


func test_the_lifted_handset_does_not_hang_over_the_lamps() -> void:
	assert_float(FieldLine.handset_offset(1.0, 0.0).origin.z).is_less_equal(0.0)


func test_the_lifted_handset_rises_out_of_its_cradle_and_swings() -> void:
	var lifted := FieldLine.handset_offset(1.0, 1.0)
	assert_float(lifted.origin.y).is_greater(0.04)
	assert_float(absf(lifted.basis.get_euler().y)).is_greater(0.25)
	assert_bool(FieldLine.handset_offset(0.0, 0.0).is_equal_approx(Transform3D.IDENTITY)).is_true()
	var machine := _machine()
	var cradle := _handset_at(machine)
	machine.lift()
	await _wait(LIFTED)
	assert_vector(_handset_at(machine) - cradle).is_equal_approx(FieldLine.LIFT, Vector3.ONE * 0.005)


func test_hanging_up_puts_the_handset_back_in_its_cradle() -> void:
	var machine := _machine()
	var cradle := _handset_at(machine)
	machine.lift()
	await _wait(LIFTED)
	machine.hang_up()
	assert_bool(machine.is_open()).is_false()
	await _wait(0.8)
	assert_vector(_handset_at(machine)).is_equal_approx(cradle, Vector3.ONE * 0.001)


func test_a_hovering_hand_stirs_the_handset_but_does_not_open_the_line() -> void:
	var machine := _machine()
	var cradle := _handset_at(machine)
	(machine.get_node("Body/Interactable") as Interactable).hovered.emit()
	await _wait(0.3)
	assert_float(_handset_at(machine).y - cradle.y).is_between(0.005, 0.03)
	assert_bool(machine.is_open()).is_false()


func test_every_sound_moment_of_the_machine_has_its_sound() -> void:
	var machine := _machine()
	for cue: String in ["Lift", "LineOpen", "HangUp", "Relay", "Land", "Stir"]:
		assert_object((machine.get_node(cue) as SoundCue).stream).override_failure_message(cue).is_not_null()


func test_the_handset_sounds_as_it_leaves_the_cradle_and_the_line_clicks_open_once_it_is_up() -> void:
	var machine := _machine()
	var open := machine.get_node("LineOpen") as SoundCue
	machine.lift()
	assert_bool((machine.get_node("Lift") as SoundCue).playing).is_true()
	assert_bool(open.playing).is_false()
	await _wait(LIFTED)
	assert_bool(open.playing).is_true()


func test_the_handset_clacks_when_it_lands_in_the_cradle_not_when_it_starts_down() -> void:
	var machine := _machine()
	var clack := machine.get_node("HangUp") as SoundCue
	machine.lift()
	await _wait(LIFTED)
	machine.hang_up()
	assert_bool(clack.playing).is_false()
	await _wait(0.3)
	assert_bool(clack.playing).is_true()


func test_a_lamp_that_lights_ticks_its_relay_and_a_loaded_save_lights_them_silently() -> void:
	var machine := _machine()
	var relay := machine.get_node("Relay") as SoundCue
	machine.show_farms(3, 24, false)
	assert_bool(relay.playing).is_false()
	machine.show_farms(4, 24)
	machine._relay.custom_step(0.01)
	assert_bool(relay.playing).is_true()


func test_the_machine_thuds_when_it_lands_on_the_desk_not_when_it_starts_to_fall() -> void:
	var machine := _machine()
	var land := machine.get_node("Land") as SoundCue
	machine.drop_in()
	assert_bool(land.playing).is_false()
	await _wait(FieldLine.DROP_TIME + 0.1)
	assert_bool(land.playing).is_true()


func test_a_ringing_handset_rattles_in_two_short_bursts_then_rests_like_a_phone() -> void:
	var mid := 2.25 / FieldLine.RING_RATTLE  # A quarter rattle past the second: twisted furthest.
	assert_float(mid).is_less(FieldLine.RING_BURST)
	assert_float(absf(FieldLine.ring_offset(mid).y)).is_greater(0.3)  # The first burst...
	assert_float(absf(FieldLine.ring_offset(mid + FieldLine.RING_BURST + FieldLine.RING_GAP).y)).is_greater(0.3)  # ...the second...
	assert_that(FieldLine.ring_offset(FieldLine.RING_BURST + FieldLine.RING_GAP * 0.5)).is_equal(Vector2.ZERO)  # ...the gap between...
	assert_that(FieldLine.ring_offset(FieldLine.RING_PERIOD - 0.3)).is_equal(Vector2.ZERO)  # ...and the pause.
	assert_float(FieldLine.ring_offset(mid + FieldLine.RING_PERIOD).y).is_equal_approx(FieldLine.ring_offset(mid).y, 0.0001)
	for i in 100:
		assert_float(FieldLine.ring_offset(i * 0.0241).x).is_between(0.0, FieldLine.RING_RISE)  # Never into the cradle.


func test_a_ringing_handset_moves_in_its_cradle_and_a_quiet_one_does_not() -> void:
	var machine := _machine()
	var skeleton: Skeleton3D = machine.get_node("Model/Armature/Skeleton3D")
	var bone := skeleton.find_bone("Receiver")
	var cradle := skeleton.get_bone_pose(bone)
	var mid := 2.25 / FieldLine.RING_RATTLE
	machine._process(mid)
	assert_bool(skeleton.get_bone_pose(bone).is_equal_approx(cradle)).is_true()  # Not ringing.
	machine.ringing = true
	machine._process(mid)
	assert_bool(skeleton.get_bone_pose(bone).is_equal_approx(cradle)).is_false()
	machine._process(FieldLine.RING_PERIOD - 0.3 - mid)  # Into the pause: back in the cradle.
	assert_bool(skeleton.get_bone_pose(bone).is_equal_approx(cradle)).is_true()


func test_lifting_the_handset_stops_the_ringing() -> void:
	var machine := _machine()
	machine.ringing = true
	machine.lift()
	assert_bool(machine.ringing).is_false()


func test_the_handset_rattles_in_its_cradle_when_the_hand_comes_onto_the_phone_and_not_when_it_leaves() -> void:
	var machine := _machine()
	var stir := machine.get_node("Stir") as SoundCue
	var box := machine.get_node("Body/Interactable") as Interactable
	box.unhovered.emit()
	assert_bool(stir.playing).is_false()
	box.hovered.emit()
	assert_bool(stir.playing).is_true()


func test_after_the_rebel_card_the_phone_screen_says_whether_rebels_are_on_the_map() -> void:
	var machine := _machine()
	var status := machine.get_node("RebelScreen/Status") as Label3D
	machine.show_rebels(true, true)
	assert_str(status.text).is_equal(FieldLine.REBELS_TEXT)
	assert_bool(machine.rebels_shown()).is_true()
	machine.show_rebels(true, false)
	assert_str(status.text).is_equal(FieldLine.NO_REBELS_TEXT)
	assert_bool((machine.get_node("RebelScreen") as Node3D).visible).is_true()


func test_the_rebel_screen_replaces_the_farm_lamps_and_still_shows_the_farm_count() -> void:
	var machine := _machine()
	machine.show_farms(18, 24, false)
	machine.show_rebels(true, false)
	assert_bool((machine.get_node("Model/Lamps") as Node3D).visible).is_false()
	assert_bool((machine.get_node("Count") as Node3D).visible).is_false()
	assert_str((machine.get_node("RebelScreen/Count") as Label3D).text).is_equal("18/24")


func test_nothing_on_the_phone_blinks_for_rebels() -> void:
	var machine := _machine()
	machine.show_rebels(true, true)
	var status := machine.get_node("RebelScreen/Status") as Label3D
	for i in 40:
		machine._process(0.05)
		assert_bool(status.visible).is_true()
		assert_str(status.text).is_equal(FieldLine.REBELS_TEXT)
	assert_bool(machine.has_node("RebelLamp")).is_false()
	assert_int(machine.find_children("*", "Light3D", true, false).size()).is_equal(0)


func test_before_the_rebel_card_the_phone_looks_as_before() -> void:
	var machine := _machine()
	assert_bool((machine.get_node("RebelScreen") as Node3D).visible).is_false()
	machine.show_rebels(false, true)
	assert_bool((machine.get_node("RebelScreen") as Node3D).visible).is_false()
	assert_bool((machine.get_node("Model/Lamps") as Node3D).visible).is_true()
	assert_bool((machine.get_node("Count") as Node3D).visible).is_true()
	assert_bool(machine.rebels_shown()).is_false()
