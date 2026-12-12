extends GdUnitTestSuite


func test_only_objects_that_carry_an_interactable_can_be_hovered() -> void:
	assert_object(Interactable.of(null)).is_null()
	var plain: StaticBody3D = auto_free(StaticBody3D.new())
	add_child(plain)
	assert_object(Interactable.of(plain)).is_null()


func test_an_enabled_visible_object_is_found_by_the_hand() -> void:
	var body := _grabbable()
	assert_object(Interactable.of(body)).is_not_null()


func test_a_disabled_object_does_not_catch_the_hand() -> void:
	var body := _grabbable()
	Interactable.of(body).enabled = false
	assert_object(Interactable.of(body)).is_null()


func test_an_object_hidden_off_the_desk_does_not_catch_the_hand() -> void:
	var holder: Node3D = auto_free(Node3D.new())
	add_child(holder)
	var body := _grabbable(holder)
	holder.visible = false
	assert_object(Interactable.of(body)).is_null()


func test_a_hover_box_shows_its_text_and_collides_with_nothing() -> void:
	var display: Node3D = auto_free(Node3D.new())
	add_child(display)
	var hover := Interactable.hover_box(display, AABB(Vector3(0.1, 0.0, 0.0), Vector3(0.2, 0.1, 0.4)), "Units sold")
	var body := hover.get_parent() as StaticBody3D
	var shape := body.get_child(0) as CollisionShape3D

	assert_object(Interactable.of(body)).is_same(hover)
	assert_str(hover.tooltip).is_equal("Units sold")
	assert_int(body.collision_layer).is_equal(Interactable.HOVER_LAYER)
	assert_int(body.collision_mask).is_equal(0)
	assert_vector((shape.shape as BoxShape3D).size).is_equal(Vector3(0.2, 0.1, 0.4))
	assert_vector(shape.position).is_equal_approx(Vector3(0.2, 0.05, 0.2), Vector3.ONE * 0.0001)


func test_a_button_lifts_with_a_quiet_tick_when_hovered_and_settles_back_to_rest_after() -> void:
	var button := _button()
	var key: Node3D = button.feel_node
	button.hovered.emit()
	var tick := button.get_node("HoverTick") as SoundCue
	assert_bool(tick.playing).is_true()
	assert_float(tick.volume_db).is_less_equal(-14.0)
	await await_millis(int(Interactable.HOVER_IN * 1000.0) + 250)
	assert_vector(key.position).is_equal_approx(button.feel_offset, Vector3.ONE * 0.0001)
	button.unhovered.emit()
	await await_millis(int(Interactable.HOVER_OUT * 1000.0) + 250)
	assert_vector(key.position).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.0001)


func test_a_button_presses_in_while_held_and_springs_back_up_to_hover_on_release() -> void:
	var button := _button()
	var key: Node3D = button.feel_node
	button.hovered.emit()
	button.grabbed.emit()
	await await_millis(int(Interactable.PRESS_DOWN * 1000.0) + 250)
	assert_vector(key.position).is_equal_approx(button.press_offset, Vector3.ONE * 0.0001)
	button.released.emit()
	await await_millis(int(Interactable.PRESS_UP * 1000.0) + 250)
	assert_vector(key.position).is_equal_approx(button.feel_offset, Vector3.ONE * 0.0001)


func test_a_handle_stays_lifted_while_held_even_when_the_hand_slides_off_it() -> void:
	var handle := _button()
	handle.pressable = false
	handle.reach = true
	handle.hovered.emit()
	handle.grabbed.emit()
	handle.unhovered.emit()
	assert_vector(handle.feel_target()).is_equal(Vector2(1.0, 0.0))
	handle.released.emit()
	assert_vector(handle.feel_target()).is_equal(Vector2.ZERO)


func test_the_release_springs_back_with_a_small_mechanical_overshoot_not_a_bounce() -> void:
	var peak := 0.0
	for i in 101:
		peak = maxf(peak, Interactable.back_out(i / 100.0))
	assert_float(peak).is_greater(1.0)
	assert_float(peak).is_less_equal(1.03)
	assert_float(Interactable.back_out(0.0)).is_equal_approx(0.0, 0.0001)
	assert_float(Interactable.back_out(1.0)).is_equal_approx(1.0, 0.0001)


func test_a_tooltip_only_hover_box_stays_still_and_silent() -> void:
	var display: Node3D = auto_free(Node3D.new())
	add_child(display)
	var hover := Interactable.hover_box(display, AABB(Vector3.ZERO, Vector3.ONE * 0.1), "Units sold")
	assert_bool(hover.has_feel()).is_false()
	hover.hovered.emit()
	assert_object(hover.get_node_or_null("HoverTick")).is_null()


func test_a_flying_cabbage_never_gets_the_button_feel() -> void:
	var cabbage := _button()
	cabbage.pressable = false
	cabbage.catchable = true
	assert_bool(cabbage.has_feel()).is_false()


func test_an_owner_with_its_own_hover_reaction_does_not_get_the_default_on_top() -> void:
	var button := _button()
	var owner_reacts: Node = auto_free(Node.new())
	button.hovered.connect(owner_reacts.get_instance_id)
	assert_bool(button.has_feel()).is_false()
	button.hovered.emit()
	await await_millis(int(Interactable.HOVER_IN * 1000.0) + 250)
	assert_vector(button.feel_node.position).is_equal(Vector3.ZERO)
	assert_object(button.get_node_or_null("HoverTick")).is_null()


func test_an_owner_can_switch_the_default_feel_off() -> void:
	var button := _button()
	button.own_hover = true
	assert_bool(button.has_feel()).is_false()


func test_every_desk_button_and_handle_reacts_to_hover_with_its_own_reaction_or_the_default() -> void:
	var real := SaveManager.save
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["chute_control", "radio", "golden_lamp", "research_light", "auto_procurement",
			"mini_tube", "tube_lever"])
	save.buy_unlocked = true
	save.slate_unlocked = true
	SaveManager.save = save
	for path: String in ["res://entities/chute_lever/chute_lever.tscn", "res://entities/radio/radio.tscn",
			"res://entities/supply_console/supply_console.tscn", "res://entities/price_slate/price_slate.tscn",
			"res://entities/mini_drop/mini_drop.tscn", "res://entities/golden_lamp/golden_lamp.tscn",
			"res://entities/golden_lamp/research_light.tscn", "res://entities/components/light_switch.tscn",
			"res://entities/components/cog_switch.tscn", "res://entities/hand_schedule/hand_schedule.tscn"]:
		var scene: Node = auto_free(load(path).instantiate())
		scene.set_process(false)
		add_child(scene)
		for hit: Interactable in scene.find_children("*", "Node", true, false).filter(func(n: Node) -> bool: return n is Interactable):
			if not (hit.pressable or hit.reach or hit.feel_hover):
				continue
			var own := hit.hovered.get_connections().size() > 1
			var where := "%s: %s" % [path.get_file(), scene.get_path_to(hit)]
			assert_bool(own or hit.has_feel()).override_failure_message(where + " does not react to hover").is_true()
			if not own:
				assert_object(hit.feel_node).override_failure_message(where + " has no part that moves").is_not_null()
	SaveManager.save = real


func test_no_default_hover_feel_moves_the_box_the_hand_picks() -> void:
	# A lifted pick box slides out from under the mouse at its edge, drops back under it, and the
	# hover flickers on and off for good. The feel moves only a look part beside the box.
	var scenes := _scenes_with_feel("res://entities")
	var checked := 0
	for path: String in scenes:
		var scene: Node = auto_free(load(path).instantiate())
		for hit: Interactable in scene.find_children("*", "Node", true, false).filter(func(n: Node) -> bool: return n is Interactable):
			if hit.feel_node == null:
				continue
			var body := hit.get_parent()
			var moves_box := hit.feel_node == body or hit.feel_node.is_ancestor_of(body)
			assert_bool(moves_box).override_failure_message("%s: %s lifts its own pick box" % [path.get_file(), scene.get_path_to(hit)]).is_false()
			checked += 1
	assert_int(checked).is_greater_equal(5)  # light switch, both lamps, mini drop, supply console.


func _scenes_with_feel(dir: String) -> Array:
	var found := []
	for sub: String in DirAccess.get_directories_at(dir):
		found.append_array(_scenes_with_feel(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".tscn") and FileAccess.get_file_as_string(dir.path_join(file)).contains("feel_node"):
			found.append(dir.path_join(file))
	return found


## A pressable body whose key (its feel_node) lifts 3 mm hovered and sinks 2 mm pressed.
func _button() -> Interactable:
	var body: StaticBody3D = auto_free(StaticBody3D.new())
	var key := Node3D.new()
	body.add_child(key)
	var button := Interactable.new()
	button.pressable = true
	button.feel_node = key
	button.feel_offset = Vector3(0, 0.003, 0)
	button.press_offset = Vector3(0, -0.002, 0)
	body.add_child(button)
	add_child(body)
	return button


func _grabbable(parent: Node = self) -> StaticBody3D:
	var body: StaticBody3D = auto_free(StaticBody3D.new())
	body.add_child(Interactable.new())
	parent.add_child(body)
	return body
