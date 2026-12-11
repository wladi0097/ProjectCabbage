extends GdUnitTestSuite

const SETTINGS := preload("res://ui/sub/settings_ui.tscn")
const BUTTON_WITH_SOUND := preload("res://ui/elements/button_with_sound.tscn")
const THEME := preload("res://ressources/theme/main_theme.tres")


func _stop_sounds() -> void:
	for player: AudioStreamPlayer in UiFeel.find_children("*", "AudioStreamPlayer", false, false):
		player.stop()


## How many of `sig`'s connections lead to UiFeel.
func _feel_links(sig: Signal) -> int:
	return sig.get_connections().filter(func(c: Dictionary) -> bool: return (c.callable as Callable).get_object() == UiFeel).size()


func test_a_button_added_to_the_game_gets_a_hover_and_a_press_reaction() -> void:
	var button: Button = auto_free(Button.new())
	add_child(button)
	await get_tree().process_frame
	assert_bool(UiFeel.hooked(button)).is_true()
	_stop_sounds()
	button.mouse_entered.emit()
	assert_bool(UiFeel.get_node("Hover").playing).override_failure_message("hover tick").is_true()
	button.button_down.emit()
	assert_bool(UiFeel.get_node("Press").playing).override_failure_message("press key").is_true()
	UiFeel.finish(button)
	assert_that(button.self_modulate).override_failure_message("lit while hovered").is_equal(UiFeel.HOVER_LIGHT)


func test_a_button_moved_elsewhere_still_reacts_only_once() -> void:
	var button: Button = auto_free(Button.new())
	add_child(button)
	await get_tree().process_frame
	var box: VBoxContainer = auto_free(VBoxContainer.new())
	add_child(box)
	button.reparent(box)
	await get_tree().process_frame
	assert_int(_feel_links(button.mouse_entered)).is_equal(1)
	assert_int(_feel_links(button.button_down)).is_equal(1)


func test_a_button_opted_out_with_feel_off_gets_no_reaction() -> void:
	var button: Button = auto_free(Button.new())
	button.set_meta(&"feel_off", true)
	add_child(button)
	await get_tree().process_frame
	assert_bool(UiFeel.hooked(button)).is_false()
	assert_int(_feel_links(button.button_down)).is_equal(0)


func test_a_quiet_button_lights_up_but_leaves_its_press_sound_to_its_own_scene() -> void:
	var button: Button = auto_free(Button.new())
	button.set_meta(&"feel_quiet", true)
	add_child(button)
	await get_tree().process_frame
	_stop_sounds()
	button.button_down.emit()
	assert_bool(UiFeel.get_node("Press").playing).is_false()
	assert_bool(UiFeel.hooked(button)).is_true()


func test_a_disabled_button_does_not_light_up_or_tick_on_hover() -> void:
	var button: Button = auto_free(Button.new())
	button.disabled = true
	add_child(button)
	await get_tree().process_frame
	_stop_sounds()
	button.mouse_entered.emit()
	UiFeel.finish(button)
	assert_bool(UiFeel.get_node("Hover").playing).is_false()
	assert_that(button.self_modulate).is_equal(Color.WHITE)


func test_a_button_tinted_by_the_game_keeps_its_tint_on_hover() -> void:
	var button: Button = auto_free(Button.new())
	button.self_modulate = Color(1, 0.5, 0.5)
	add_child(button)
	await get_tree().process_frame
	button.mouse_entered.emit()
	UiFeel.finish(button)
	assert_that(button.self_modulate).is_equal(Color(1, 0.5, 0.5))


func test_a_free_button_dips_while_held_and_comes_back_to_full_size() -> void:
	var button: Button = auto_free(Button.new())
	add_child(button)
	await get_tree().process_frame
	button.button_down.emit()
	UiFeel.finish(button)
	assert_vector(button.scale).is_equal(UiFeel.PRESS_SCALE)
	button.button_up.emit()
	UiFeel.finish(button)
	assert_vector(button.scale).is_equal(Vector2.ONE)


func test_a_held_menu_button_presses_its_text_down_without_changing_its_size() -> void:
	for type: String in ["Button", "NavButton", "PrimaryButton", "DangerButton"]:
		var normal := THEME.get_stylebox(&"normal", type)
		var pressed := THEME.get_stylebox(&"pressed", type)
		assert_float(pressed.content_margin_top).override_failure_message(type).is_greater(normal.content_margin_top)
		assert_float(pressed.content_margin_top + pressed.content_margin_bottom).override_failure_message(type) \
				.is_equal(normal.content_margin_top + normal.content_margin_bottom)


func test_setting_a_toggle_or_a_slider_from_code_makes_no_sound() -> void:
	var box: CheckBox = auto_free(CheckBox.new())
	var slider: HSlider = auto_free(HSlider.new())
	add_child(box)
	add_child(slider)
	await get_tree().process_frame
	_stop_sounds()
	box.button_pressed = true
	slider.value = 50.0
	for player: AudioStreamPlayer in UiFeel.find_children("*", "AudioStreamPlayer", false, false):
		assert_bool(player.playing).override_failure_message(player.name).is_false()


func test_a_dragged_slider_ticks_and_one_left_alone_does_not() -> void:
	var slider: HSlider = auto_free(HSlider.new())
	add_child(slider)
	await get_tree().process_frame
	_stop_sounds()
	slider.drag_started.emit()
	slider.value = 30.0
	assert_bool(UiFeel.get_node("Slider").playing).is_true()
	slider.drag_ended.emit(true)
	UiFeel.get_node("Slider").stop()
	await get_tree().create_timer(UiFeel.SLIDER_GAP + 0.02).timeout
	slider.value = 60.0
	assert_bool(UiFeel.get_node("Slider").playing).is_false()


func test_the_settings_and_menu_buttons_are_left_to_their_own_sound_code() -> void:
	var settings: Control = auto_free(SETTINGS.instantiate())
	add_child(settings)
	await get_tree().process_frame
	var buttons := settings.find_children("*", "BaseButton", true, false)
	assert_int(buttons.size()).is_greater(0)
	for button: BaseButton in buttons:
		assert_bool(UiFeel.hooked(button)).override_failure_message(str(settings.get_path_to(button))).is_false()


func test_a_menu_button_with_its_own_sound_is_never_ticked_twice() -> void:
	var button: Button = auto_free(BUTTON_WITH_SOUND.instantiate())
	add_child(button)
	await get_tree().process_frame
	assert_bool(UiFeel.hooked(button)).is_false()


func test_a_menu_button_can_be_clicked_again_right_away() -> void:
	var button: Button = auto_free(BUTTON_WITH_SOUND.instantiate())
	add_child(button)
	var clicks := [0]
	button.connect(&"clicked", func() -> void: clicks[0] += 1)
	button.button_down.emit()
	assert_bool(button.disabled).is_false()
	button.button_down.emit()
	assert_int(clicks[0]).is_equal(2)


func test_a_refusal_buzzes_blinks_and_leaves_the_control_exactly_as_it_was() -> void:
	var button: Button = auto_free(Button.new())
	button.position = Vector2(40, 30)
	button.modulate = Color(0.9, 0.9, 0.9)
	add_child(button)
	_stop_sounds()
	UiFeel.refuse(button)
	UiFeel.refuse(button)  # Twice in a row: the second never takes the first's shaken spot as home.
	assert_bool(UiFeel.get_node("Denied").playing).is_true()
	UiFeel.finish(button)
	assert_vector(button.position).is_equal(Vector2(40, 30))
	assert_that(button.modulate).is_equal(Color(0.9, 0.9, 0.9))


func test_a_panel_slides_in_to_where_it_rests_and_hides_only_once_it_has_slid_out() -> void:
	var panel: Control = auto_free(Control.new())
	add_child(panel)
	UiFeel.panel_in(panel)
	assert_float(panel.modulate.a).is_equal(0.0)
	UiFeel.finish(panel)
	assert_vector(panel.position).is_equal(Vector2.ZERO)
	assert_float(panel.modulate.a).is_equal(1.0)
	assert_bool(UiFeel.panel_out(panel, panel.hide)).is_true()
	assert_bool(UiFeel.panel_out(panel, panel.hide)).override_failure_message("a second close").is_false()
	assert_bool(panel.visible).is_true()
	UiFeel.finish(panel)
	assert_bool(panel.visible).is_false()
	assert_vector(panel.position).is_equal(Vector2.ZERO)
	assert_float(panel.modulate.a).is_equal(1.0)


func test_a_button_sized_by_the_game_keeps_its_size_when_pressed() -> void:
	var button: Button = auto_free(Button.new())
	button.scale = Vector2(2, 2)
	add_child(button)
	await get_tree().process_frame
	button.button_down.emit()
	button.button_up.emit()
	UiFeel.finish(button)
	assert_vector(button.scale).is_equal(Vector2(2, 2))
