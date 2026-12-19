extends GdUnitTestSuite

const SCENE := preload("res://entities/chute_panel/chute_panel.tscn")

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save
	SaveManager.save = SaveGame.new()


func after_test() -> void:
	SaveManager.save = _real_save


func _panel() -> ChutePanel:
	var panel: ChutePanel = auto_free(SCENE.instantiate())
	add_child(panel)
	return panel


func test_the_chute_cog_appears_only_once_its_card_is_stamped() -> void:
	var panel := _panel()
	var cog: CogSwitch = panel.get_node("Switch")
	panel._process(0.016)
	assert_bool(cog.visible).override_failure_message("before the card").is_false()
	SaveManager.save.stamped.append(ChutePanel.CARD)
	panel._process(0.016)
	assert_bool(cog.visible).override_failure_message("stamped").is_true()


func test_the_cogs_lamp_is_lit_exactly_while_the_chute_is_open() -> void:
	SaveManager.save.stamped.append(ChutePanel.CARD)
	var panel := _panel()
	var lamp: StandardMaterial3D = (panel.get_node("Switch/Lamp") as MeshInstance3D).material_override
	assert_float(lamp.emission_energy_multiplier).is_equal_approx(CogSwitch.lamp_glow(true), 0.001)
	SaveManager.save.chute_blocked = true  # The lever pulled.
	panel._process(0.016)
	assert_float(lamp.emission_energy_multiplier).is_equal_approx(CogSwitch.lamp_glow(false), 0.001)


func test_clicking_the_cog_opens_the_chute_sheet() -> void:
	SaveManager.save.stamped.append(ChutePanel.CARD)
	var panel := _panel()
	var sheet: ChuteSheet = panel.get_node("Sheet/Sheet")
	(panel.get_node("Switch") as CogSwitch).flicked.emit()
	assert_bool(sheet.visible).is_true()


func test_the_chute_cog_sits_on_the_chute_in_the_world_scene() -> void:
	var state := (load("res://worlds/MainStoryWorld.tscn") as PackedScene).get_state()
	var found := false
	for i in state.get_node_count():
		if str(state.get_node_path(i)) == "./CabbageFeeder/ChutePanel":
			found = state.get_node_instance(i) == SCENE
	assert_bool(found).is_true()
