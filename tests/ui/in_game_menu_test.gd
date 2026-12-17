extends GdUnitTestSuite

const SCENE := preload("res://ui/in_game_menu.tscn")
const Menu := preload("res://ui/in_game_menu.gd")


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


func _open_menu() -> Control:
	var menu: Control = auto_free(SCENE.instantiate())
	add_child(menu)
	menu.show()
	return menu


func _click(menu: Control, at: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = at
	click.global_position = at
	menu._gui_input(click)


func test_a_click_on_the_grey_beside_the_menu_closes_it_with_its_thump() -> void:
	var menu := _open_menu()
	await get_tree().process_frame
	_click(menu, Vector2(4, 4))
	assert_bool(menu.visible).is_false()
	assert_bool((menu.get_node("CloseSound") as AudioStreamPlayer).playing).is_true()


func test_a_click_on_the_menu_card_leaves_it_open() -> void:
	var menu := _open_menu()
	await get_tree().process_frame
	_click(menu, (menu.get_node("Page/Card") as Control).get_global_rect().get_center())
	assert_bool(menu.visible).is_true()


func test_a_click_beside_the_settings_goes_back_to_the_menu_page_like_esc() -> void:
	var menu := _open_menu()
	menu.call(&"_on_settings_clicked")
	await get_tree().process_frame
	_click(menu, (menu.get_node("SettingsUi/Page") as Control).get_global_rect().get_center())
	assert_bool(menu.settings_ui.visible).is_true()
	_click(menu, Vector2(4, 4))
	assert_bool(menu.settings_ui.visible).is_false()
	assert_bool(menu.page.visible).is_true()
	assert_bool(menu.visible).is_true()


func test_the_quit_dialog_says_how_long_ago_the_game_was_saved_in_whole_units() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	assert_str(Menu.saved_ago(1000, 1004)).is_equal("Last saved 4 seconds ago.")
	assert_str(Menu.saved_ago(1000, 1001)).is_equal("Last saved 1 second ago.")
	assert_str(Menu.saved_ago(1000, 1060)).is_equal("Last saved 1 minute ago.")
	assert_str(Menu.saved_ago(1000, 1000 + 7200)).is_equal("Last saved 2 hours ago.")
	assert_str(Menu.saved_ago(1000, 1000 + 3599)).is_equal("Last saved 59 minutes ago.")
	assert_str(Menu.saved_ago(0, 1004)).is_equal("Your game hasn't been saved yet.")
	TranslationServer.set_locale(locale)


func test_the_quit_dialog_works_out_the_time_once_when_it_opens() -> void:
	var was := SaveManager.saved_at
	SaveManager.saved_at = int(Time.get_unix_time_from_system()) - 600  # Ten minutes: a second ticking by changes nothing.
	var menu: Control = auto_free(SCENE.instantiate())
	add_child(menu)
	menu.show()
	menu.call(&"_on_quit_clicked")
	var note: Label = menu.get_node("QuitConfirm/Panel/Stack/Note")
	var shown := note.text
	assert_bool(menu.quit_confirm.visible).is_true()
	assert_bool(note.visible).is_true()
	assert_str(shown).is_equal(Menu.saved_ago(SaveManager.saved_at, int(Time.get_unix_time_from_system())))
	SaveManager.saved_at -= 3600
	await await_millis(50)
	assert_str(note.text).is_equal(shown)
	SaveManager.saved_at = was
