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


const PAPER_FONT := preload("res://assets/fonts/oswald_font.tres")


static func _contrast(a: Color, b: Color) -> float:
	var la := a.srgb_to_linear().get_luminance()
	var lb := b.srgb_to_linear().get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## Every sheet of paper of the menu (its pages and dialogs) and of the alpha's end card.
func _papers() -> Array[Node]:
	var out: Array[Node] = []
	for path: String in ["res://ui/in_game_menu.tscn", "res://ui/sub/alpha_end.tscn"]:
		var screen: Control = auto_free((load(path) as PackedScene).instantiate())
		add_child(screen)
		out.append_array(screen.find_children("*", "PanelContainer"))  # Not the popups' own, inside the dropdowns.
	return out


func test_every_menu_page_and_dialog_is_printed_on_the_boss_papers_colour() -> void:
	var papers := _papers()
	assert_int(papers.size()).is_greater_equal(8)  # Menu, settings, credits, chapters, three questions, alpha end.
	for paper: PanelContainer in papers:
		var middle := (paper.get_theme_stylebox(&"panel") as StyleBoxTexture).texture.get_image().get_pixel(128, 128)
		for i in 3:
			assert_float(middle[i]).override_failure_message(str(paper.get_path())).is_equal_approx(BossCard.PAPER[i], 0.02)


func test_all_menu_text_reads_at_4_5_to_1_or_better_on_its_paper_field_or_tab() -> void:
	for paper: PanelContainer in _papers():
		for text: Control in paper.find_children("*", "Control", true, false):
			var pairs := []  # [text colour, what it stands on]
			if text is Label:
				pairs = [[text.get_theme_color(&"font_color"), BossCard.PAPER]]
			elif text is TabBar:
				for state: String in ["unselected", "selected", "hovered"]:
					pairs.append([text.get_theme_color("font_%s_color" % state), (text.get_theme_stylebox("tab_" + state) as StyleBoxFlat).bg_color])
			elif text is Button:
				for state: String in ["normal", "hover"]:
					var box := text.get_theme_stylebox(state) as StyleBoxFlat
					var ground := box.bg_color if box != null and box.draw_center else BossCard.PAPER
					pairs.append([text.get_theme_color(&"font_color" if state == "normal" else &"font_hover_color"), ground])
			if text is OptionButton:
				var popup := (text as OptionButton).get_popup()
				pairs.append([popup.get_theme_color(&"font_color"), (popup.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color])
				pairs.append([popup.get_theme_color(&"font_hover_color"), (popup.get_theme_stylebox(&"hover") as StyleBoxFlat).bg_color])
			for pair: Array in pairs:
				assert_float(_contrast(pair[0], pair[1])).override_failure_message("%s: %s on %s" % [text.get_path(), pair[0], pair[1]]) \
						.is_greater_equal(4.5)


func test_menu_headings_use_the_boss_papers_font_and_only_the_questions_stay_bold() -> void:
	for paper: PanelContainer in _papers():
		for text: Control in paper.find_children("*", "Control", true, false):
			if text.theme_type_variation in [&"TitleLabel", &"NavButton", &"PrimaryButton", &"DangerButton"] or text is TabBar:
				assert_object(text.get_theme_font(&"font")).override_failure_message(str(text.get_path())).is_same(PAPER_FONT)
			elif text.theme_type_variation == &"StrongLabel":
				var weight: Dictionary = (text.get_theme_font(&"font") as FontVariation).variation_opentype
				assert_int(weight.values()[0]).override_failure_message(str(text.get_path())).is_equal(600)
