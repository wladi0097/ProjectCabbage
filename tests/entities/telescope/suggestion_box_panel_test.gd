extends GdUnitTestSuite

const PANEL := preload("res://entities/telescope/suggestion_box_panel.tscn")

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save


func after_test() -> void:
	SaveManager.save = _real_save


func test_the_suggestion_box_panel_shows_only_once_the_box_is_bought() -> void:
	var save := SaveGame.new()
	SaveManager.save = save
	var panel: SuggestionBoxPanel = auto_free(PANEL.instantiate())
	add_child(panel)
	panel._process(0.0)
	assert_bool(panel.visible).is_false()
	save.survey_tree["suggestion_box"] = 1
	panel._process(0.0)
	assert_bool(panel.visible).is_true()


func test_the_panel_lists_the_latest_suggestions_newest_first() -> void:
	var save := SaveGame.new()
	save.survey_tree["suggestion_box"] = 1
	save.suggestions_filed = 7
	SaveManager.save = save
	TranslationServer.set_locale("en")
	var panel: SuggestionBoxPanel = auto_free(PANEL.instantiate())
	add_child(panel)
	panel._process(0.0)
	var rows := panel.get_node("Rows/List").get_children()
	assert_str((rows[0] as Label).text).starts_with("NO. 0007").contains(Survey.SUGGESTIONS[6])
	assert_str((rows[4] as Label).text).starts_with("NO. 0003").contains(Survey.SUGGESTIONS[2])
	assert_bool(panel.get_node("Rows/Empty").visible).is_false()


func test_the_list_wraps_round_the_eight_suggestions_and_stays_empty_before_the_first() -> void:
	var save := SaveGame.new()
	save.suggestions_filed = 9
	assert_str(SuggestionBoxPanel.latest(save, 2)[0]).is_equal(Survey.SUGGESTIONS[0])
	save.suggestions_filed = 0
	assert_array(SuggestionBoxPanel.latest(save, 5)).is_empty()
