extends GdUnitTestSuite

const SCENE := preload("res://entities/telescope/telescope_view.tscn")

var _real_save: SaveGame
var _locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	SaveManager.save = _real_save
	TranslationServer.set_locale(_locale)


func _view(launched := false) -> TelescopeView:
	var save := SaveGame.new()
	save.rocket_launched = launched
	SaveManager.save = save
	var layer: CanvasLayer = auto_free(SCENE.instantiate())
	add_child(layer)
	return layer.get_node("View") as TelescopeView


func _esc() -> InputEventAction:
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	return esc


func _universe(view: TelescopeView) -> Universe:
	return view.get_node("%World/Universe") as Universe


func test_the_telescope_view_starts_closed() -> void:
	assert_bool(_view().visible).is_false()


func test_before_the_launch_the_telescope_looks_at_the_launch_site() -> void:
	var view := _view()
	view.open()
	assert_bool(view.showing_universe()).is_false()
	assert_bool((view.get_node("%World/LaunchSite") as Node3D).visible).is_true()
	assert_bool((view.get_node("%Owned") as Control).visible).is_false()


func test_after_the_launch_the_telescope_opens_on_the_universe() -> void:
	var view := _view(true)
	view.open()
	assert_bool(view.showing_universe()).is_true()
	assert_bool((view.get_node("%World/LaunchSite") as Node3D).visible).is_false()
	assert_bool((view.get_node("%Owned") as Control).visible).is_true()


func test_the_rocket_flying_off_books_the_launch_and_refocuses_the_telescope_on_the_universe() -> void:
	var view := _view()
	view.open()
	(view.get_node("%World/LaunchSite") as LaunchSite).launched.emit()
	assert_bool(SaveManager.save.rocket_launched).is_true()
	assert_bool(view.showing_universe()).is_false()  # Not yet: behind the shut iris.
	await await_millis(int((TelescopeView.CLOSE_TIME + 0.1) * 1000))
	assert_bool(view.showing_universe()).is_true()


func test_the_slip_at_the_top_shows_how_much_of_the_universe_the_company_owns() -> void:
	var view := _view(true)
	assert_str(view.owned_text(0.0)).is_equal("UNIVERSE OWNED 0.000000000%")
	SaveManager.save.universe_owned = 12.5
	view.open()
	view._process(0.0)
	assert_str((view.get_node("%OwnedLabel") as Label).text).is_equal("UNIVERSE OWNED 12.500000000%")
	assert_float((view.get_node("%OwnedBar") as ProgressBar).value).is_equal_approx(12.5, 0.0001)


func test_esc_leaves_the_telescope_view_before_the_pause_menu_can_take_it() -> void:
	var view := _view()
	view.open()
	view._input(_esc())
	await await_millis(int(TelescopeView.FADE_TIME * 1000) + 100)
	assert_bool(view.visible).is_false()


func test_esc_first_backs_out_of_a_focused_body_then_leaves() -> void:
	var view := _view(true)
	view.open()
	var universe := _universe(view)
	universe.select(universe.get_node("Tiers/System/Mars") as Planet)
	view._input(_esc())
	assert_object(universe.focus).is_null()
	assert_bool(view.visible).is_true()
	view._input(_esc())
	await await_millis(int(TelescopeView.FADE_TIME * 1000) + 100)
	assert_bool(view.visible).is_false()


func test_the_to_desk_button_leaves_the_telescope_view() -> void:
	var view := _view()
	view.open()
	(view.get_node("%Back") as Button).pressed.emit()
	await await_millis(int(TelescopeView.FADE_TIME * 1000) + 100)
	assert_bool(view.visible).is_false()


func test_the_view_hides_the_desk_hand_while_open() -> void:
	assert_bool(_view().is_in_group(&"blocks_hand")).is_true()


func test_a_click_on_the_screen_reaches_the_telescopes_own_world() -> void:
	var view := _view(true)
	view.open()
	var world := view.get_node("%World") as SubViewport
	assert_bool(world.physics_object_picking).is_true()
	assert_bool(world.own_world_3d).is_true()
	await await_idle_frame()
	await await_idle_frame()
	var universe := _universe(view)
	var jupiter := universe.get_node("Tiers/System/Jupiter") as Planet
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = universe.camera.unproject_position(jupiter.centre())
	click.global_position = click.position
	get_tree().root.push_input(click, true)
	assert_object(universe.focus).is_same(jupiter)
