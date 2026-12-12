extends GdUnitTestSuite

const SCENE := preload("res://entities/telescope/telescope.tscn")

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save


func after_test() -> void:
	SaveManager.save = _real_save


func _telescope(save: SaveGame) -> Telescope:
	SaveManager.save = save
	var telescope: Telescope = auto_free(SCENE.instantiate())
	add_child(telescope)
	return telescope


func _stamped() -> SaveGame:
	var save := SaveGame.new()
	save.stamped.append(Telescope.CARD)
	return save


func test_the_telescope_is_in_the_window_only_once_its_card_is_bought() -> void:
	var save := SaveGame.new()
	var telescope := _telescope(save)
	assert_bool(telescope.visible).is_false()
	assert_bool(Telescope.bought(save)).is_false()
	save.stamped.append(Telescope.CARD)
	telescope._process(0.0)
	assert_bool(telescope.visible).is_true()
	assert_bool(_telescope(_stamped()).visible).is_true()


func test_the_telescope_opens_its_view_only_once_bought() -> void:
	var save := SaveGame.new()
	var telescope := _telescope(save)
	telescope.look()
	assert_bool(telescope.is_looking()).is_false()
	save.stamped.append(Telescope.CARD)
	telescope.look()
	assert_bool(telescope.is_looking()).is_true()


func test_a_click_on_the_telescope_opens_its_view() -> void:
	var telescope := _telescope(_stamped())
	(telescope.get_node("Hit/Interactable") as Interactable).grabbed.emit()
	assert_bool(telescope.is_looking()).is_true()


func test_the_telescope_says_what_it_is_when_hovered() -> void:
	var hit := _telescope(_stamped()).get_node("Hit/Interactable") as Interactable
	assert_str(hit.tooltip).is_not_empty()
	assert_bool(hit.pressable).is_true()


func test_hovering_the_telescope_ticks_its_focus_ring_not_a_desk_card() -> void:
	var telescope := _telescope(_stamped())
	var tick := telescope.get_node("Hover") as AudioStreamPlayer3D
	assert_str(tick.stream.resource_path).ends_with("telescope_hover.wav")
	telescope._hovered(true)
	assert_bool(tick.playing).is_true()


func test_the_telescope_hovered_at_its_edge_stays_hovered_as_it_turns() -> void:
	var telescope := _telescope(_stamped())
	var body := telescope.get_node("Hit") as Node3D
	var resting := body.global_transform
	(telescope.get_node("Hit/Interactable") as Interactable).hovered.emit()
	telescope._hover.custom_step(1.0)
	assert_bool((telescope.get_node("Tube") as Node3D).rotation.is_equal_approx(telescope._tube_turn)).is_false()
	assert_bool(body.global_transform.is_equal_approx(resting)).is_true()  # Only the look turns.
