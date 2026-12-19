extends GdUnitTestSuite

const SHEET := preload("res://entities/chute_panel/chute_sheet.tscn")
const Feeder := preload("res://worlds/components/cabbage_feeder.gd")

var _real_save: SaveGame
var _real_locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	_real_locale = TranslationServer.get_locale()
	SaveManager.save = SaveGame.new()


func after_test() -> void:
	SaveManager.save = _real_save
	TranslationServer.set_locale(_real_locale)


## The sheet on its own, closed.
func _sheet() -> ChuteSheet:
	var layer: CanvasLayer = auto_free(SHEET.instantiate())
	add_child(layer)
	var sheet: ChuteSheet = layer.get_node("Sheet")
	sheet.set_process(false)
	return sheet


func _text(sheet: ChuteSheet, label: String) -> String:
	return (sheet.get_node("%" + label) as Label).text


func test_the_sheet_shows_only_the_stock_its_golden_share_and_the_expected_research_and_rotten_among_it() -> void:
	var save := SaveManager.save
	save.stock = 1200
	save.golden_stock = 7
	save.stamped.append("research_cabbage")
	save.rotten_unlocked = true
	var sheet := _sheet()
	sheet.open()
	var expected := Feeder.expected_kinds(save)
	assert_int(expected.research).override_failure_message("follows the chute's chances").is_greater(0)
	for case: Array in [["Stock", Num.grouped(1200)], ["GoldenStock", "7"],
			["ExpectedResearch", "≈ " + Num.grouped(expected.research)], ["ExpectedRotten", "≈ " + Num.grouped(expected.rotten)]]:
		assert_str(_text(sheet, case[0])).override_failure_message(case[0]).is_equal(case[1])
	var shown := sheet.find_children("*", "Label", true, false) \
			.filter(func(label: Label) -> bool: return label.unique_name_in_owner and label.get_parent().name.ends_with("Row") and label.name != "Top")
	assert_array(shown.map(func(label: Label) -> String: return label.name)) \
			.override_failure_message("no other figures").contains_exactly(["RateValue", "Stock", "GoldenStock", "ExpectedResearch", "ExpectedRotten"])


func test_the_counts_roll_to_a_new_total_while_the_sheet_is_open() -> void:
	SaveManager.save.stock = 100
	var sheet := _sheet()
	sheet.open()
	SaveManager.save.stock = 5000
	sheet._show(SaveManager.save)
	assert_str(_text(sheet, "Stock")).override_failure_message("mid-roll").is_not_equal(Num.grouped(5000))
	await get_tree().create_timer(RollingNumber.MAX_TIME + 0.1).timeout
	sheet._show(SaveManager.save)
	assert_str(_text(sheet, "Stock")).is_equal(Num.grouped(5000))


func test_the_open_box_and_the_chute_lever_share_one_open_or_shut_state() -> void:
	var sheet := _sheet()
	var box: CheckBox = sheet.get_node("%Open")
	sheet.open()
	assert_bool(box.button_pressed).override_failure_message("open by default").is_true()
	box.toggled.emit(false)
	assert_bool(SaveManager.save.chute_blocked).override_failure_message("unticked shuts it").is_true()
	SaveManager.save.chute_blocked = false  # The lever lifted.
	sheet.open()
	assert_bool(box.button_pressed).override_failure_message("the lever's state").is_true()


func test_the_sliders_top_is_the_conveyors_speed_and_a_conveyor_bought_jumps_it_to_the_new_top() -> void:
	var save := SaveManager.save
	save.dispense_interval = 0.5  # 120 a minute.
	var sheet := _sheet()
	var slider: HSlider = sheet.get_node("%Rate")
	sheet.open()
	assert_float(slider.max_value).is_equal_approx(120.0, 0.001)
	assert_float(slider.min_value).is_equal(Feeder.MIN_RATE)
	slider.value = 30.0
	assert_float(save.chute_rate).is_equal(30.0)
	assert_str(_text(sheet, "RateValue")).is_equal(tr("%s a minute") % "30")

	Projector.apply("conveyor_3", save)  # 0.4 s: 150 a minute.
	sheet._show(save)
	assert_float(slider.max_value).is_equal_approx(150.0, 0.001)
	assert_float(slider.value).override_failure_message("jumped to the new top").is_equal_approx(150.0, 0.001)


func test_the_sheet_closes_on_x_esc_or_a_click_outside() -> void:
	var sheet := _sheet()
	sheet.open()
	(sheet.get_node("%Close") as Button).pressed.emit()
	UiFeel.finish(sheet)
	assert_bool(sheet.visible).override_failure_message("X").is_false()
	sheet.open()
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	sheet._input(esc)
	UiFeel.finish(sheet)
	assert_bool(sheet.visible).override_failure_message("Esc").is_false()
	sheet.open()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	sheet.get_node("Shade").gui_input.emit(click)
	UiFeel.finish(sheet)
	assert_bool(sheet.visible).override_failure_message("a click outside").is_false()


func test_the_sheet_clicks_and_slides_like_the_pricing_mandate() -> void:
	var sheet := _sheet()
	var click: AudioStreamPlayer = sheet.get_parent().get_node("Click")
	assert_str(click.stream.resource_path).is_equal("res://assets/audio/ui/keyboard_keystroke.wav")
	for button: Button in sheet.find_children("*", "Button", true, false):
		assert_bool(button.button_down.is_connected(click.play)).override_failure_message(button.name + " is silent").is_true()
		assert_bool(button.get_meta(&"feel_quiet", false)).override_failure_message(button.name + " clicks twice").is_true()
	var out: AudioStreamPlayer = sheet.get_parent().get_node("SheetOut")
	assert_str(out.stream.resource_path).is_equal("res://assets/audio/effects/schedule_sheet_out.wav")
	sheet.open()
	assert_bool(out.playing).is_true()


func test_the_sheet_fits_on_a_1080p_screen_in_every_language() -> void:
	var save := SaveManager.save
	save.stock = 999999
	save.golden_stock = 99999
	save.stamped.append("research_cabbage")
	save.research_chance = 0.9
	save.dispense_interval = 0.22445
	var sheet := _sheet()
	var paper: Control = sheet.get_node("Paper")
	var csv := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	var langs := Array(csv.get_csv_line()).slice(1)
	for lang: String in langs:
		TranslationServer.set_locale(lang)
		sheet.close()
		UiFeel.finish(sheet)
		sheet.open()
		UiFeel.finish(sheet)
		await get_tree().process_frame
		var size := paper.get_combined_minimum_size()
		assert_float(size.x).override_failure_message("%s too wide: %s" % [lang, size.x]).is_less_equal(720.0)
		assert_float(size.y).override_failure_message("%s too tall: %s" % [lang, size.y]).is_less_equal(1000.0)
