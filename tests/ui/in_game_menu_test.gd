extends GdUnitTestSuite

const SCENE := preload("res://ui/in_game_menu.tscn")


# Pushed through the viewport like a real key press. gdUnit's scene_runner also
# calls the root's _unhandled_input directly, which skips "input handled".
func escape_from(open_page: StringName) -> Control:
	var menu: Control = auto_free(SCENE.instantiate())
	add_child(menu)
	menu.show()
	menu.call(open_page)
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	get_tree().root.push_input(event)
	return menu


func test_escape_on_the_settings_returns_to_the_menu_instead_of_closing_it() -> void:
	var menu := escape_from(&"_on_settings_clicked")
	assert_bool(menu.settings_ui.visible).is_false()
	assert_bool(menu.page.visible).is_true()
	assert_bool(menu.visible).is_true()


func test_escape_on_the_credits_returns_to_the_menu_instead_of_closing_it() -> void:
	var menu := escape_from(&"_on_credits_clicked")
	assert_bool(menu.credits_ui.visible).is_false()
	assert_bool(menu.page.visible).is_true()
	assert_bool(menu.visible).is_true()


func test_esc_opens_the_menu_with_a_binder_thump_and_closing_it_thumps_it_shut() -> void:
	var menu: Control = auto_free(SCENE.instantiate())
	add_child(menu)
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	menu._unhandled_input(event)
	assert_bool(menu.visible).is_true()
	assert_bool((menu.get_node("OpenSound") as AudioStreamPlayer).playing).is_true()
	assert_bool((menu.get_node("CloseSound") as AudioStreamPlayer).playing).is_false()
	menu._unhandled_input(event)
	assert_bool(menu.visible).is_false()
	assert_bool((menu.get_node("CloseSound") as AudioStreamPlayer).playing).is_true()


func test_closing_a_menu_that_is_already_shut_makes_no_sound() -> void:
	var menu: Control = auto_free(SCENE.instantiate())
	add_child(menu)
	menu.close()
	assert_bool((menu.get_node("CloseSound") as AudioStreamPlayer).playing).is_false()


## Pressed text sits lower than hovered text: the 2 px press-in of the main theme.
func presses_in(button: Button) -> bool:
	return button.get_theme_stylebox(&"pressed").content_margin_top > button.get_theme_stylebox(&"hover").content_margin_top


func test_menu_and_settings_buttons_keep_their_old_press_while_other_buttons_press_in() -> void:
	var menu: Control = auto_free(SCENE.instantiate())
	add_child(menu)
	var settings: Control = auto_free(preload("res://ui/sub/settings_ui.tscn").instantiate())
	add_child(settings)
	var game_button: Button = auto_free(Button.new())
	add_child(game_button)
	var old: Array[Node] = [menu.find_child("Continue", true, false), menu.find_child("BackButton", true, false)]
	for id: String in ["BackButton", "ResetProgress", "Language", "Vsync"]:
		old.append(settings.find_child(id, true, false))
	for button: Button in old:
		assert_bool(presses_in(button)).override_failure_message(str(button.get_path())).is_false()
	for type: StringName in [&"", &"NavButton", &"PrimaryButton", &"DangerButton"]:
		game_button.theme_type_variation = type
		assert_bool(presses_in(game_button)).override_failure_message(type).is_true()
