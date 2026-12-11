extends GdUnitTestSuite


func test_a_switch_is_a_button_that_shows_what_it_switches() -> void:
	var switch := _switch("Desk lamp")
	var hover := Interactable.of(switch)
	assert_object(hover).is_not_null()
	assert_bool(hover.pressable).is_true()
	assert_str(hover.tooltip).is_equal("Desk lamp")


func test_pressing_a_switch_flicks_it() -> void:
	var switch := _switch("Desk lamp")
	var flicks: Array[int] = [0]
	switch.flicked.connect(func() -> void: flicks[0] += 1)
	Interactable.of(switch).grabbed.emit()
	assert_int(flicks[0]).is_equal(1)


func test_flicking_the_switch_by_hand_snaps_it_with_a_bakelite_click() -> void:
	var switch := _switch("Desk lamp")
	var click := switch.get_node("Click") as SoundCue
	assert_bool(click.playing).is_false()
	Interactable.of(switch).grabbed.emit()
	assert_bool(click.playing).is_true()


func test_a_hovered_switch_lifts_its_toggle_a_hair_and_settles_back_after() -> void:
	var switch := _switch("Desk lamp")
	var pivot := switch.get_node("Pivot") as Node3D
	var rest := pivot.position
	var hover := Interactable.of(switch)
	assert_bool(hover.has_feel()).is_true()
	hover.hovered.emit()
	await await_millis(int(Interactable.HOVER_IN * 1000.0) + 250)
	assert_float(pivot.position.z).is_greater(rest.z)
	hover.unhovered.emit()
	await await_millis(int(Interactable.HOVER_OUT * 1000.0) + 250)
	assert_vector(pivot.position).is_equal_approx(rest, Vector3.ONE * 0.0001)


func test_a_disabled_switch_does_not_catch_the_hand() -> void:
	var switch := _switch("Desk lamp")
	switch.set_enabled(false)
	assert_object(Interactable.of(switch)).is_null()
	switch.set_enabled(true)
	assert_object(Interactable.of(switch)).is_not_null()


func test_a_switch_that_is_on_lights_its_own_lamp_only() -> void:
	var on := _switch("Desk lamp")
	var off := _switch("Radio")
	on.show_on(true, false)
	off.show_on(false, false)
	assert_float(_glow(on)).is_greater(0.0)
	assert_float(_glow(off)).is_equal(0.0)


func _glow(switch: LightSwitch) -> float:
	return ((switch.get_node("Lamp") as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier


func _switch(text: String) -> LightSwitch:
	var switch: LightSwitch = auto_free(load("res://entities/components/light_switch.tscn").instantiate())
	switch.tooltip = text
	add_child(switch)
	return switch
