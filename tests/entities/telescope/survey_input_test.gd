extends GdUnitTestSuite

const SCENE := preload("res://entities/telescope/universe.tscn")

var _universe: Universe
var _input: SurveyInput


## The SYSTEM board with a launched survey drawn on it (Earth ours, `drones` on it), past the
## first open's lesson unless `taught` is false.
func _board(drones := 5.0, taught := true) -> void:
	_universe = auto_free(SCENE.instantiate())
	add_child(_universe)
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_taught = taught
	var survey := Survey.new()
	survey.load_from(save)
	survey.load_board(_universe.board(0))
	survey.step(0.0)
	survey.drones[0] = drones
	_universe.sync(survey)
	_input = _universe.get_node("SurveyInput")
	_input.survey = survey
	await await_idle_frame()
	await get_tree().physics_frame
	await get_tree().physics_frame


func _at(path: String) -> Vector2:
	return _universe.camera.unproject_position((_universe.get_node(path) as Planet).centre())


func _button(at: Vector2, pressed: bool, double := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.double_click = double
	event.position = at
	_input._unhandled_input(event)


func _move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	_input._unhandled_input(event)


func _drag(from: Vector2, to: Vector2) -> void:
	_button(from, true)
	_move(from.lerp(to, 0.5))
	_move(to)
	_button(to, false)


func test_a_click_selects_a_body_without_moving_the_camera() -> void:
	await _board()
	var home := _universe.camera.transform
	var mars := _universe.get_node("Tiers/System/Mars") as Planet
	_button(_at("Tiers/System/Mars"), true)
	_button(_at("Tiers/System/Mars"), false)
	assert_object(_input.selected).is_same(mars)
	assert_object(_universe.focus).is_null()
	_universe._process(0.5)
	assert_bool(_universe.camera.transform.is_equal_approx(home)).is_true()


func test_the_selection_ring_comes_off_once_the_survey_is_complete() -> void:
	await _board()
	var ring := _input.get_node("Selection") as MeshInstance3D
	_input.selected = _universe.get_node("Tiers/System/Mars") as Planet
	_input._process(0.0)
	assert_bool(ring.visible).is_true()
	_input.survey.save.survey_done = true
	_input._process(0.0)
	assert_bool(ring.visible).is_false()


func test_the_hover_and_its_slip_clear_once_the_mouse_is_off_the_board() -> void:
	await _board()
	_move(_at("Tiers/System/Mars"))
	assert_object(_universe.hovered).is_same(_universe.get_node("Tiers/System/Mars"))
	_input.refresh(false)  # The mouse went onto a control over the board (or off the view).
	assert_object(_universe.hovered).is_null()


func test_a_double_click_focuses_a_body() -> void:
	await _board()
	var jupiter := _universe.get_node("Tiers/System/Jupiter") as Planet
	_button(_at("Tiers/System/Jupiter"), true)
	_button(_at("Tiers/System/Jupiter"), false)
	_button(_at("Tiers/System/Jupiter"), true, true)
	assert_object(_universe.focus).is_same(jupiter)


func test_a_press_that_moves_under_eight_pixels_is_a_click() -> void:
	await _board()
	var earth := _at("Tiers/System/Earth")
	_button(earth, true)
	_move(earth + Vector2(5, 0))
	assert_object(_input.dragging).is_null()
	_button(earth + Vector2(5, 0), false)
	assert_object(_input.selected).is_same(_universe.get_node("Tiers/System/Earth"))
	assert_int(_input.survey.fleets.size()).is_equal(0)


func test_a_drag_from_an_owned_body_releases_drones_onto_the_target() -> void:
	await _board(5.0)
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Jupiter"))
	var survey := _input.survey
	assert_int(survey.fleets.size()).is_equal(1)
	assert_int(survey.fleets[0].source).is_equal(0)
	assert_int(survey.fleets[0].target).is_equal(11)
	assert_float(survey.fleets[0].count).is_equal(5.0)  # A drag sends them all.
	assert_object(_input.dragging).is_null()


func test_a_shift_drag_sends_half_the_drones() -> void:
	await _board(5.0)
	var from := _at("Tiers/System/Earth")
	var to := _at("Tiers/System/Jupiter")
	_button(from, true)
	_move(from.lerp(to, 0.5))
	_move(to)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = to
	release.shift_pressed = true
	_input._unhandled_input(release)
	assert_int(_input.survey.fleets.size()).is_equal(1)
	assert_float(_input.survey.fleets[0].count).is_equal(2.0)
	assert_float(_input.survey.drones[0]).is_equal(3.0)


func test_a_drag_from_a_body_we_do_not_own_sends_nothing() -> void:
	await _board(5.0)
	_drag(_at("Tiers/System/Mars"), _at("Tiers/System/Jupiter"))
	assert_int(_input.survey.fleets.size()).is_equal(0)


func test_a_release_on_empty_space_cancels_the_drag() -> void:
	await _board(5.0)
	var empty := Vector2(4, 4)
	assert_object(_input.snap(empty)).is_null()
	_drag(_at("Tiers/System/Earth"), empty)
	assert_int(_input.survey.fleets.size()).is_equal(0)
	assert_object(_input.dragging).is_null()


func test_a_release_within_forty_pixels_snaps_to_the_nearest_body() -> void:
	await _board(5.0)
	var moon := _at("Tiers/System/Earth/Body/Moon")
	var out := (moon - _at("Tiers/System/Earth")).normalized()
	var near := moon
	while _universe.pick(near) != null and near.distance_to(moon) < SurveyInput.SNAP:  # Off the Moon's rim.
		near += out
	near += out * 4.0
	assert_float(near.distance_to(moon)).is_less(SurveyInput.SNAP)
	_drag(_at("Tiers/System/Earth"), near)
	assert_int(_input.survey.fleets.size()).is_equal(1)
	assert_int(_input.survey.fleets[0].target).is_equal(1)


func test_a_refused_drag_leaves_its_reason_for_a_moment() -> void:
	await _board(5.0)
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Sun"))  # Before REZONE THE SUN.
	assert_int(_input.survey.fleets.size()).is_equal(0)
	assert_str(_input.refusal).is_equal(Survey.OUT_OF_SCOPE)
	assert_float(_input.refusal_left).is_equal(SurveyInput.REFUSAL_TIME)
	_input._process(SurveyInput.REFUSAL_TIME + 0.1)
	assert_float(_input.refusal_left).is_equal(0.0)


func test_a_drag_with_no_drone_on_site_says_so() -> void:
	await _board(0.0)
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Earth/Body/Moon"))
	assert_str(_input.refusal).is_equal(Survey.NO_STAFF)


## The drag line's thickness and its arrowhead's length, in screen pixels at the line's point.
func _drag_px() -> Vector2:
	_input._process(0.0)
	var line := _universe.get_node("SurveyInput/DragLine") as MeshInstance3D
	var tip := _universe.get_node("SurveyInput/DragTip") as MeshInstance3D
	var px := SurveyInput.pixel_size(_universe.camera, tip.global_position)
	assert_float(line.global_basis.x.length()).is_equal_approx(line.global_basis.y.length(), 1e-5)  # Round, whichever way.
	return Vector2(line.global_basis.x.length(), tip.global_basis.y.length()) / px


func test_the_drag_line_and_its_arrowhead_keep_their_size_on_screen_at_any_zoom() -> void:
	await _board(5.0)
	_input.dragging = _universe.get_node("Tiers/System/Earth") as Planet
	_input._cursor = _at("Tiers/System/Jupiter")
	var home := _drag_px()
	var near_width := (_universe.get_node("SurveyInput/DragLine") as Node3D).global_basis.x.length()
	_universe.zoom_by(5)  # Out.
	_universe.camera.transform = _universe.view_of(null)
	_input._cursor = _at("Tiers/System/Jupiter")
	var out := _drag_px()
	assert_float(home.x).is_equal_approx(SurveyInput.LINE_PX, 0.3)
	assert_float(out.x).is_equal_approx(SurveyInput.LINE_PX, 0.3)
	assert_float(out.y).is_equal_approx(home.y, 0.5)
	assert_float((_universe.get_node("SurveyInput/DragLine") as Node3D).global_basis.x.length()).is_greater(near_width)


func test_the_drag_line_ends_in_an_arrowhead_pointing_at_the_target_rim() -> void:
	await _board(5.0)
	var earth := _universe.get_node("Tiers/System/Earth") as Planet
	var jupiter := _universe.get_node("Tiers/System/Jupiter") as Planet
	_input.dragging = earth
	_input._cursor = _at("Tiers/System/Jupiter")
	_input._process(0.0)
	var tip := _universe.get_node("SurveyInput/DragTip") as MeshInstance3D
	assert_bool(tip.visible).is_true()
	var point := tip.global_transform * Vector3(0.0, 0.5, 0.0)  # The prism's apex.
	assert_float(point.distance_to(jupiter.centre())).is_equal_approx(jupiter.radius() * 1.1, 0.05)
	var pointing := (tip.global_basis.y).normalized()
	assert_float(pointing.dot((jupiter.centre() - earth.centre()).normalized())).is_greater(0.99)
	_input.cancel()
	_input._process(0.0)
	assert_bool(tip.visible).is_false()


## The GALAXY board drawn with a launched survey on it (ORION SPUR ours, with drones).
func _galaxy(taught := true) -> void:
	_universe = auto_free(SCENE.instantiate())
	add_child(_universe)
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 1
	save.stamped.append(Survey.CARD_ORDERS)
	if taught:  # OVERFLOW's lesson done (it locks the board while it runs).
		save.tooltips_seen.append(Survey.OVERFLOW_SEEN)
	var survey := Survey.new()
	survey.load_from(save)
	survey.load_board(_universe.board(1))
	survey.step(0.0)
	survey.drones[0] = 10.0
	_universe.sync(survey)
	_input = _universe.get_node("SurveyInput")
	_input.survey = survey
	await await_idle_frame()
	await get_tree().physics_frame
	await get_tree().physics_frame


func _drag_over(from: int, to: int) -> void:
	_input.dragging = _universe.board(1)[from]
	_input._cursor = _universe.camera.unproject_position(_universe.board(1)[to].centre())
	_input._process(0.0)


func test_a_drag_on_the_galaxy_shows_its_route_along_our_lanes() -> void:
	await _galaxy()
	var route := _universe.get_node("SurveyInput/Route") as MeshInstance3D
	_input.survey.owner[33] = Survey.OURS  # PEA-SEUS A.
	_drag_over(0, 35)  # ORION SPUR → PEA-SEUS A → PEA-SEUS C.
	assert_bool(route.visible).is_true()
	assert_bool((_universe.get_node("SurveyInput/DragLine") as Node3D).visible).is_false()
	var verts: PackedVector3Array = route.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_int(verts.size()).is_equal(12)  # Two hops.


func test_a_galaxy_target_with_no_route_of_ours_says_no_standing() -> void:
	await _galaxy()
	_drag_over(0, 35)  # PEA-SEUS C: two lanes out, PEA-SEUS A still grey.
	assert_bool((_universe.get_node("SurveyInput/Route") as Node3D).visible).is_false()
	assert_str(_input.refusal).starts_with("NO STANDING")
	assert_float(_input.refusal_left).is_greater(0.0)
	_input.refusal_left = 0.0
	_drag_over(0, 33)  # A neighbour: one hop, no refusal.
	assert_bool((_universe.get_node("SurveyInput/Route") as Node3D).visible).is_true()
	assert_float(_input.refusal_left).is_equal(0.0)


func _galaxy_at(i: int) -> Vector2:
	return _universe.camera.unproject_position(_universe.board(1)[i].centre())


func test_a_drag_from_the_standing_order_tab_draws_the_route_and_dragging_it_back_onto_the_body_clears_it() -> void:
	await _galaxy()
	var home := _universe.board(1)[0]
	_button(_galaxy_at(0), true)
	_button(_galaxy_at(0), false)
	_input._process(0.0)
	var tab := _input.get_node("StandingTab") as Label3D
	assert_bool(tab.visible).is_true()
	_drag(_input.tab_spot(home, SurveyInput.ROUTE_TAB, _input.tabs_flipped(home)), _galaxy_at(33))
	assert_int(_input.survey.standing[0]).is_equal(33)
	assert_int(_input.survey.fleets.size()).is_equal(0)  # A route, not a send.
	_input._process(0.0)
	assert_bool((_universe.get_node("SurveyInput/Standing") as Node3D).visible).is_true()  # A dim arrow.
	_button(_galaxy_at(0), true)
	_button(_galaxy_at(0), false)
	_drag(_input.tab_spot(home, SurveyInput.ROUTE_TAB, _input.tabs_flipped(home)), _galaxy_at(0))
	assert_int(_input.survey.standing[0]).is_equal(-1)
	_input._process(0.0)
	assert_bool((_universe.get_node("SurveyInput/Standing") as Node3D).visible).is_false()


func test_the_standing_order_tab_waits_for_the_standing_orders_card_and_a_right_drag_draws_nothing() -> void:
	await _galaxy()
	_input.survey.save.stamped = PackedStringArray()
	_button(_galaxy_at(0), true)
	_button(_galaxy_at(0), false)
	_input._process(0.0)
	assert_bool((_input.get_node("Share100") as Label3D).visible).is_true()
	assert_bool((_input.get_node("StandingTab") as Label3D).visible).is_false()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	press.position = _galaxy_at(0)
	_input._unhandled_input(press)
	_move(_galaxy_at(33))
	press = press.duplicate()
	press.pressed = false
	press.position = _galaxy_at(33)
	_input._unhandled_input(press)
	assert_int(_input.survey.standing[0]).is_equal(-1)


func test_the_first_overflow_route_drawn_ends_the_overflow_tutorial_and_pulses_that_route() -> void:
	await _galaxy(false)
	_input.routing = _universe.board(1)[0]
	_input.standing_release(_galaxy_at(_input.survey.overflow_target()))
	assert_bool(_input.survey.save.tooltips_seen.has(Survey.OVERFLOW_SEEN)).is_true()
	assert_int(_input.routed).is_equal(0)
	_input._process(SurveyInput.ROUTED_BLINK * 0.25)  # Inside the lit half of a beat.
	assert_bool(_input.pulse_shown()).is_true()
	_input._process(SurveyInput.ROUTED_TIME)
	assert_bool(_input.pulse_shown()).is_false()


func test_a_route_waiting_on_rivals_shows_greyed() -> void:
	await _galaxy()
	_input.survey.set_standing(0, 33)
	_input.survey.owner[33] = Survey.UNAFFILIATED
	_input.survey.drones[33] = 5.0
	_input._process(0.0)
	assert_bool((_universe.get_node("SurveyInput/StandingPaused") as Node3D).visible).is_true()
	assert_bool((_universe.get_node("SurveyInput/Standing") as Node3D).visible).is_false()


func test_dragging_the_standing_order_tab_onto_empty_space_clears_the_standing_route() -> void:
	await _galaxy()
	_input.survey.set_standing(0, 33)
	_input.routing = _universe.board(1)[0]
	_input.standing_release(Vector2(-5000, -5000))
	assert_int(_input.survey.standing[0]).is_equal(-1)


func test_a_standing_route_to_a_body_out_of_reach_is_refused_on_the_slip() -> void:
	await _galaxy()
	_input.routing = _universe.board(1)[0]
	_input.standing_release(_universe.camera.unproject_position(_universe.board(1)[35].centre()))
	assert_int(_input.survey.standing[0]).is_equal(-1)
	assert_str(_input.refusal).is_equal(Survey.NO_STANDING)


# ---------------------------------------------------------------- UNIVERSE (slice 3)

## The UNIVERSE board drawn with `survey` launched on it (LOCAL GROUP ours, with drones), the HEAD
## OFFICE commissioned (it takes its first target, the heaviest eligible cluster, by itself).
func _cosmos(survey: Survey) -> void:
	_universe = auto_free(SCENE.instantiate())
	add_child(_universe)
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 2
	save.stamped.append(Survey.CARD_STALK)
	survey.load_from(save)
	survey.load_board(_universe.board(2))
	survey.step(0.0)
	survey.drones[0] = 10.0
	_universe.sync(survey)
	_input = _universe.get_node("SurveyInput")
	_input.survey = survey
	await await_idle_frame()
	await get_tree().physics_frame
	await get_tree().physics_frame


func _cluster(i: int) -> Vector2:
	return _universe.camera.unproject_position(_universe.board(2)[i].centre())


func _click(at: Vector2) -> void:
	_button(at, true)
	_button(at, false)


func test_a_click_on_a_universe_cluster_issues_a_directive_to_it() -> void:
	var survey := Survey.new()
	await _cosmos(survey)
	_click(_cluster(1))
	_click(_cluster(3))
	assert_array(Array(survey.station_queue)).is_equal([1, 3])
	assert_object(_input.selected).is_same(_universe.board(2)[3])


func test_a_click_on_a_cluster_no_filament_of_ours_reaches_says_not_eligible_on_the_slip() -> void:
	var survey := Survey.new()
	await _cosmos(survey)
	_click(_cluster(23))  # SHALLOT & SHAPLEY: four hops out.
	assert_array(Array(survey.station_queue)).is_empty()
	assert_str(_input.refusal).is_equal(Survey.NOT_ELIGIBLE)
	assert_float(_input.refusal_left).is_equal(SurveyInput.REFUSAL_TIME)


func test_a_click_on_a_cluster_we_own_only_selects_it() -> void:
	var survey := Survey.new()
	await _cosmos(survey)
	survey.owner[1] = Survey.OURS
	_click(_cluster(1))
	assert_array(Array(survey.station_queue)).is_empty()
	assert_object(_input.selected).is_same(_universe.board(2)[1])


func test_a_right_click_on_a_queued_cluster_takes_its_tag_off() -> void:
	var survey := Survey.new()
	await _cosmos(survey)
	survey.queue_directive(1)
	survey.queue_directive(3)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	right.position = _cluster(3)
	_input._unhandled_input(right)
	assert_array(Array(survey.station_queue)).is_equal([1])


func test_a_drag_on_the_universe_still_sends_drones_along_the_filaments() -> void:
	var survey := Survey.new()
	await _cosmos(survey)
	_drag(_cluster(0), _cluster(1))
	assert_int(survey.fleets.size()).is_equal(1)
	assert_int(survey.fleets[0].target).is_equal(1)


func test_a_click_during_a_beam_queues_a_directive_and_never_cuts_the_beam() -> void:
	var survey := Survey.new()
	await _cosmos(survey)
	survey._beam = Survey.BEAM
	_button(_cluster(1), true)
	_move(_cluster(1) + Vector2(SurveyInput.CLICK - 1.0, 0.0))  # A hand that shakes a little.
	_button(_cluster(1), false)
	assert_array(Array(survey.station_queue)).is_equal([1])
	assert_bool(survey.station_firing).is_true()


func test_a_click_on_our_body_or_its_handles_is_never_a_directive() -> void:
	var survey := Survey.new()
	await _cosmos(survey)
	survey.station_target = -1
	_button(_cluster(0), true)
	_button(_cluster(0), false)
	_input._process(0.0)
	assert_object(_input.tabs_on).is_not_null()
	var handle: Vector2 = _input.tab_spot(_input.tabs_on, 0, _input.tabs_flipped(_input.tabs_on))
	_button(handle, true)
	_button(handle, false)
	assert_array(Array(survey.station_queue)).is_empty()
	assert_int(survey.station_target).is_equal(-1)


func test_a_double_click_on_empty_space_eases_back_out_of_the_focused_body() -> void:
	await _board()
	_button(_at("Tiers/System/Jupiter"), true, true)
	assert_object(_universe.focus).is_not_null()
	_input.double_click(null)
	assert_object(_universe.focus).is_null()


func test_a_double_click_on_the_focused_body_again_eases_back_out() -> void:
	await _board()
	var jupiter := _universe.get_node("Tiers/System/Jupiter") as Planet
	_input.double_click(jupiter)
	assert_object(_universe.focus).is_same(jupiter)
	_input.double_click(jupiter)
	assert_object(_universe.focus).is_null()


func test_a_drag_on_empty_space_pans_the_view_and_sends_nothing() -> void:
	await _board(5.0)
	var empty := Vector2(300, 600)
	assert_object(_universe.pick(empty)).is_null()
	_drag(empty, empty + Vector2(-120, 0))
	assert_float(_universe.pan.x).is_greater(0.0)  # The board follows the mouse left: the view goes right.
	assert_bool(_input.panning).is_false()
	assert_int(_input.survey.fleets.size()).is_equal(0)
	_input.double_click(null)  # And a double-click on empty space brings it home again.
	assert_vector(_universe.pan).is_equal(Vector3.ZERO)


func test_a_drag_from_a_drone_in_flight_turns_it_toward_the_body_it_is_released_on() -> void:
	await _board(5.0)
	var survey := _input.survey
	survey.send(0, 11)
	survey.step(1.0)
	var fleet := survey.fleets[0]
	var drone := _universe.camera.unproject_position(_input.fleet_spot(fleet))
	assert_object(_input.fleet_near(drone)).is_same(fleet)
	_drag(drone, _at("Tiers/System/Earth"))  # Called back home.
	assert_int(fleet.target).is_equal(0)
	assert_object(_input.redirecting).is_null()


func test_a_drag_from_a_grey_body_our_drones_are_stuck_on_sends_them_off_it() -> void:
	await _board(0.0)
	_input.survey.drones[7] = 2.0  # Venus.
	_drag(_at("Tiers/System/Venus"), _at("Tiers/System/Earth"))
	assert_int(_input.survey.fleets.size()).is_equal(1)
	assert_int(_input.survey.fleets[0].source).is_equal(7)
	assert_float(_input.survey.drones[7]).is_equal(0.0)


func _wheel(at: Vector2, up: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	event.pressed = true
	event.position = at
	_input._unhandled_input(event)


func test_the_wheel_zooms_the_universe_in_and_out_within_its_limits() -> void:
	var survey := Survey.new()
	await _cosmos(survey)
	var aim := Vector3.ZERO
	var home := _universe.view_of(null).origin.distance_to(aim)
	_wheel(Vector2(400, 300), true)
	assert_float(_universe.view_of(null).origin.distance_to(aim)).is_less(home)
	for k in 40:
		_wheel(Vector2(400, 300), true)
	assert_float(_universe.zoom).is_equal(Universe.ZOOM_MIN)
	for k in 80:
		_wheel(Vector2(400, 300), false)
	assert_float(_universe.zoom).is_equal(Universe.ZOOM_MAX)
	assert_float(_universe.view_of(null).origin.distance_to(aim)).is_greater(home)
	# The wheel takes nothing else: no directive.
	assert_array(Array(survey.station_queue)).is_empty()


func test_pressing_a_body_of_ours_puts_out_share_tabs_and_a_drag_from_one_sends_its_share() -> void:
	await _board(100.0)
	var tabs: Array[Label3D] = [_input.get_node("Share100"), _input.get_node("Share50"), _input.get_node("Share25")]
	assert_bool(tabs[0].visible).is_false()
	_button(_at("Tiers/System/Earth"), true)
	_button(_at("Tiers/System/Earth"), false)
	_input._process(0.0)
	for tab in tabs:
		assert_bool(tab.visible).is_true()
	var earth := _universe.get_node("Tiers/System/Earth") as Planet
	assert_int(_input.tab_at(_input.tab_spot(earth, 2, _input.tabs_flipped(earth)))).is_equal(2)
	_drag(_input.tab_spot(earth, 2, _input.tabs_flipped(earth)), _at("Tiers/System/Mars"))
	assert_int(_input.survey.fleets.size()).is_equal(1)
	assert_float(_input.survey.fleets[0].count).is_equal(25.0)
	_input._process(0.0)
	assert_bool(tabs[0].visible).is_false()  # The tabs go once the drag is sent.


func test_the_handles_stay_out_while_dragging_from_the_body_and_a_drop_on_one_picks_that_share() -> void:
	await _board(100.0)
	var earth := _universe.get_node("Tiers/System/Earth") as Planet
	_button(_at("Tiers/System/Earth"), true)
	_button(_at("Tiers/System/Earth"), false)
	_input._process(0.0)
	var quarter := _input.tab_spot(earth, 2, _input.tabs_flipped(earth))
	_button(_at("Tiers/System/Earth"), true)
	_move(quarter)
	_input._process(0.0)
	assert_object(_input.dragging).is_same(earth)
	assert_bool((_input.get_node("Share25") as Label3D).visible).is_true()  # Still out mid-drag.
	assert_int(_input.drag_picks(quarter)).is_equal(2)
	_button(quarter, false)
	assert_int(_input.survey.fleets.size()).is_equal(0)  # A pick, not a send.
	assert_float(_input.picked_share).is_equal(0.25)
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Mars"))
	assert_int(_input.survey.fleets.size()).is_equal(1)
	assert_float(_input.survey.fleets[0].count).is_equal(25.0)  # The next drag from the body sends the picked share.


func test_a_plain_drag_from_the_body_still_sends_every_drone() -> void:
	await _board(100.0)
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Mars"))
	assert_float(_input.survey.fleets[0].count).is_equal(100.0)


func test_each_share_handle_has_a_grab_icon_on_an_arc_round_the_ring_with_its_label_outside() -> void:
	await _galaxy()
	var home := _universe.board(1)[0]
	_input.survey.set_standing(0, 33)  # A route out: the cancel handle is out too.
	_button(_galaxy_at(0), true)
	_button(_galaxy_at(0), false)
	_input._process(0.0)
	var centre := _galaxy_at(0)
	var flipped := _input.tabs_flipped(home)
	var radius := _input.tab_spot(home, 0, flipped).distance_to(centre)
	var ring := home.radius() * SurveyInput.RING / SurveyInput.pixel_size(_universe.camera, home.centre())
	assert_float(radius).is_greater(ring)  # Outside the selection ring.
	for k in 5:
		var dot := _input.get_node(["Dot100", "Dot50", "Dot25", "DotRoute", "DotCancel"][k]) as Sprite3D
		assert_bool(dot.visible).is_true()
		assert_object(dot.texture).is_not_null()  # An icon: a pie for the share, looping arrows for the route.
		var spot := _input.tab_spot(home, k, flipped)
		assert_float(spot.distance_to(centre)).is_equal_approx(radius, 0.5)  # One arc, evenly spaced.
		var name_box := home.name_rect(_universe.camera)
		var start := _input.label_spot(home, k, flipped)
		var box := Rect2(start - Vector2(_input.tab_width(k) if flipped else 0.0, 8.0), Vector2(_input.tab_width(k), 16.0))
		assert_bool(box.intersects(name_box)).override_failure_message("handle %d on the name: %s %s view %s" % [k, box, name_box, _universe.camera.get_viewport().get_visible_rect().size]).is_false()
		assert_float(spot.distance_to(centre - Vector2(0, 30))).is_greater(20.0)  # Clear of the count above.
		var label := _input.label_spot(home, k, flipped)
		assert_float(absf(label.x - centre.x)).is_greater(absf(spot.x - centre.x))  # The label beyond its dot.
		assert_int(_input.tab_at(spot)).is_equal(k)  # The dot takes the press.
	for k in 4:
		var a := _input.tab_spot(home, k, flipped) - centre
		var b := _input.tab_spot(home, k + 1, flipped) - centre
		assert_float(absf(a.angle_to(b))).is_equal_approx(deg_to_rad(SurveyInput.TAB_ANGLES[1] - SurveyInput.TAB_ANGLES[0]), 0.01)


func test_the_handles_arc_flips_to_the_left_near_the_right_edge_and_stays_on_screen() -> void:
	await _galaxy()
	var width := _universe.camera.get_viewport().get_visible_rect().size.x
	var right := _universe.board(1)[0]
	_universe.pan_by(Vector3(-1000, 0, 0))  # The board as far left as it goes: home towards the right edge.
	_universe._process(10.0)
	var flipped := _input.tabs_flipped(right)
	for k in 4:
		var end := _input.label_spot(right, k, flipped).x + (-_input.tab_width(k) if flipped else _input.tab_width(k))
		if not flipped:
			assert_float(end).is_less_equal(width - SurveyInput.TAB_EDGE)
	if flipped:
		assert_float(_input.tab_spot(right, 0, true).x).is_less(_universe.camera.unproject_position(right.centre()).x)


func test_a_universe_cluster_of_ours_gets_the_share_handles_too() -> void:
	_universe = auto_free(SCENE.instantiate())
	add_child(_universe)
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 2
	var survey := Survey.new()
	survey.load_from(save)
	survey.load_board(_universe.board(2))
	survey.step(0.0)
	survey.drones[0] = 1.0e20
	_universe.sync(survey)
	_input = _universe.get_node("SurveyInput")
	_input.survey = survey
	await await_idle_frame()
	await get_tree().physics_frame
	var home := _universe.camera.unproject_position(_universe.board(2)[0].centre())
	_input.tabs_on = _universe.board(2)[0]
	_input._process(0.0)
	assert_bool((_input.get_node("Dot25") as Sprite3D).visible).is_true()
	assert_int(_input.tab_at(_input.tab_spot(_universe.board(2)[0], 2, _input.tabs_flipped(_universe.board(2)[0])))).is_equal(2)
	assert_vector(home).is_not_equal(Vector2.ZERO)


func test_each_handle_icon_reads_as_its_share_and_lights_up_under_the_cursor() -> void:
	await _galaxy()
	var icons := ["Dot100", "Dot50", "Dot25", "DotRoute", "DotCancel"].map(func(n: String) -> Sprite3D: return _input.get_node(n) as Sprite3D)
	var paths := icons.map(func(i: Sprite3D) -> String: return i.texture.resource_path.get_file())
	assert_array(paths).is_equal(["share_full_icon.svg", "share_half_icon.svg", "share_quarter_icon.svg", "standing_order_icon.svg", "cancel_standing_order_icon.svg"])
	var home := _universe.board(1)[0]
	_input.tabs_on = home
	_input._cursor = _input.tab_spot(home, 1, _input.tabs_flipped(home))
	_input._process(0.0)
	assert_float(icons[1].modulate.a).is_equal(1.0)
	assert_float(icons[0].modulate.a).is_less(1.0)
	var size: float = icons[0].texture.get_width() * icons[0].pixel_size * _universe.camera.get_viewport().get_visible_rect().size.y \
			/ (2.0 * tan(deg_to_rad(_universe.camera.fov) * 0.5))
	assert_float(size / _universe.camera.get_viewport().get_visible_rect().size.y * 1080.0).is_between(26.0, 34.0)  # About 30 px at 1080p.


func test_the_employee_of_the_month_tag_steps_aside_while_the_handles_are_out() -> void:
	await _galaxy()
	var tag := _universe.get_node("DroneTag") as Label3D
	tag.visible = true
	_input.tabs_on = _universe.board(1)[0]
	_input._process(0.0)
	assert_bool(tag.visible).is_false()


func _hover_board() -> Planet:
	await _board(1000.0)
	var earth := _universe.get_node("Tiers/System/Earth") as Planet
	_input.tabs_on = earth
	_input._process(0.0)
	return earth


func test_hovering_a_handle_icon_grows_it_inks_it_and_says_what_a_drag_sends() -> void:
	var earth: Planet = await _hover_board()
	var flipped := _input.tabs_flipped(earth)
	var icon := _input.get_node("Dot50") as Sprite3D
	var label := _input.get_node("Share50") as Label3D
	var rest := icon.pixel_size
	assert_bool(label.modulate.is_equal_approx(SurveyInput.REST_INK)).is_true()
	_move(_input.tab_spot(earth, 1, flipped))  # A plain move, no button held.
	_input._process(SurveyInput.HOVER_TIME * 0.5)
	assert_float(icon.pixel_size).is_between(rest * 1.01, rest * SurveyInput.HOVER_GROW - 0.000001)  # Easing.
	_input._process(SurveyInput.HOVER_TIME)
	assert_float(icon.pixel_size).is_equal_approx(rest * SurveyInput.HOVER_GROW, 1e-9)
	assert_bool(label.modulate.is_equal_approx(Color.WHITE)).is_true()
	assert_bool(icon.modulate.is_equal_approx(Color.WHITE)).is_true()
	assert_str(label.text).is_equal("50% · 500")
	assert_int(_input.hovered_tab).is_equal(1)


func test_hovering_a_handle_label_lights_it_too_and_leaving_restores_it() -> void:
	var earth: Planet = await _hover_board()
	var flipped := _input.tabs_flipped(earth)
	var label := _input.get_node("Share25") as Label3D
	var along := _input.tab_width(2) * 0.8
	_move(_input.label_spot(earth, 2, flipped) + Vector2(-along if flipped else along, 0.0))  # On the text, past the icon.
	_input._process(1.0)
	assert_int(_input.hovered_tab).is_equal(2)
	assert_str(label.text).is_equal("25% · 250")
	_move(_input.label_spot(earth, 2, flipped) + Vector2(0.0, 200.0))  # Away.
	_input._process(1.0)
	assert_int(_input.hovered_tab).is_equal(-1)
	assert_str(label.text).is_equal("25%")
	assert_bool(label.modulate.is_equal_approx(SurveyInput.REST_INK)).is_true()
	assert_float(_input.tab_grow(2)).is_equal(1.0)


func test_the_standing_order_handle_says_its_share_and_period_on_hover() -> void:
	await _galaxy()
	var home := _universe.board(1)[0]
	_input.tabs_on = home
	_move(_input.tab_spot(home, SurveyInput.ROUTE_TAB, _input.tabs_flipped(home)))
	_input._process(1.0)
	assert_str((_input.get_node("StandingTab") as Label3D).text).is_equal(
			TranslationServer.translate(SurveyInput.ROUTE_HOVER))


func test_the_cancel_standing_order_handle_shows_only_while_the_body_has_a_route_out() -> void:
	await _galaxy()
	var home := _universe.board(1)[0]
	_input.tabs_on = home
	_input._process(0.0)
	var cancel := _input.get_node("CancelTab") as Label3D
	assert_bool(cancel.visible).is_false()
	assert_int(_input.tab_at(_input.tab_spot(home, SurveyInput.CANCEL_TAB, _input.tabs_flipped(home)))).is_equal(-1)
	_input.survey.set_standing(0, 33)
	_input._process(0.0)
	assert_bool(cancel.visible).is_true()
	assert_bool((_input.get_node("DotCancel") as Sprite3D).visible).is_true()
	assert_str(cancel.text).is_equal("CANCEL OVERFLOW")


func test_cancelling_from_the_ring_clears_the_body_standing_order() -> void:
	await _galaxy()
	var home := _universe.board(1)[0]
	_input.survey.set_standing(0, 33)
	_input.survey.owner[33] = Survey.OURS
	_input.survey.set_standing(33, 0)  # Another body's route stays.
	_button(_galaxy_at(0), true)
	_button(_galaxy_at(0), false)
	_input._process(0.0)
	var spot := _input.tab_spot(home, SurveyInput.CANCEL_TAB, _input.tabs_flipped(home))
	_move(spot)
	_input._process(1.0)
	assert_int(_input.hovered_tab).is_equal(SurveyInput.CANCEL_TAB)  # Lights up like the others.
	_button(spot, true)
	_button(spot, false)
	assert_int(_input.survey.standing[0]).is_equal(-1)
	assert_int(_input.survey.standing[33]).is_equal(0)
	assert_int(_input.survey.fleets.size()).is_equal(0)  # A click on it never sends.
	_input._process(0.0)
	assert_bool((_input.get_node("CancelTab") as Label3D).visible).is_false()  # Nothing left to cancel.
	assert_bool((_input.get_node("StandingTab") as Label3D).visible).is_true()


func test_a_drag_from_the_cancel_handle_sends_nothing_and_still_cancels() -> void:
	await _galaxy()
	var home := _universe.board(1)[0]
	_input.survey.set_standing(0, 33)
	_input.tabs_on = home
	_input._process(0.0)
	_drag(_input.tab_spot(home, SurveyInput.CANCEL_TAB, _input.tabs_flipped(home)), _galaxy_at(33))
	assert_int(_input.survey.fleets.size()).is_equal(0)
	assert_object(_input.dragging).is_null()
	assert_int(_input.survey.standing[0]).is_equal(-1)


func test_handle_labels_sit_on_a_dark_plate_drawn_over_the_board_labels() -> void:
	await _galaxy()
	var planet_label := _universe.board(1)[0].labels()[1]  # A count tag.
	for n in ["Share100", "Share50", "Share25", "StandingTab", "CancelTab"]:
		var tab := _input.get_node(n) as Label3D
		assert_int(tab.outline_size).is_greater_equal(16)  # A plate, not a thin rim.
		assert_float(tab.outline_modulate.v).is_less(0.1)
		assert_float(tab.outline_modulate.a).is_greater(0.9)
		assert_int(tab.outline_render_priority).is_greater(planet_label.render_priority)
		assert_bool(tab.no_depth_test).is_true()
	var stamp := _universe.board(1)[0].labels()[7]  # The highest board label.
	for n in ["Dot100", "Dot50", "Dot25", "DotRoute", "DotCancel"]:
		assert_int((_input.get_node(n) as Sprite3D).render_priority).is_greater(stamp.render_priority)


func test_board_labels_under_the_handles_fade_out_and_come_back_when_the_handles_go() -> void:
	await _galaxy()
	var home := _universe.board(1)[0]
	_input.tabs_on = home
	_input._process(0.0)
	# A neighbour's count tag moved right under the 50% label.
	var other := _universe.board(1)[33]
	var count := other.labels()[1]
	other.show_count("2.6K")
	var at := _input.label_spot(home, 1, _input.tabs_flipped(home))
	var depth := -(_universe.camera.global_transform.affine_inverse() * home.centre()).z
	count.global_position = _universe.camera.project_position(at + Vector2(10.0, 0.0), depth)
	count.offset = Vector2.ZERO
	_input._process(0.0)
	assert_float(count.transparency).is_equal_approx(SurveyInput.DUCKED, 0.001)
	assert_bool(_input.ducked_labels().has(count)).is_true()
	var far := _universe.board(1)[40].labels()[1]  # A count across the board stays.
	assert_bool(_input.ducked_labels().has(far)).is_false()
	_input.tabs_on = null
	_input._process(0.0)
	assert_float(count.transparency).is_equal(0.0)
	assert_array(_input.ducked_labels()).is_empty()


func test_a_standing_route_lights_up_for_a_moment_each_time_it_sends() -> void:
	var s := Survey.new()
	s.time = 10.0
	assert_bool(SurveyInput.pulsing(s, 0)).is_false()  # Never sent.
	s.standing_fired[0] = 9.8
	assert_bool(SurveyInput.pulsing(s, 0)).is_true()
	s.time = 9.8 + SurveyInput.PULSE + 0.01
	assert_bool(SurveyInput.pulsing(s, 0)).is_false()


func test_a_drag_that_sends_interns_reports_the_grab_and_the_send_for_their_sounds() -> void:
	await _board(5.0)
	var heard: Array[StringName] = []
	_input.gestured.connect(func(what: StringName) -> void: heard.append(what))
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Jupiter"))
	assert_array(heard).is_equal([&"Grab", &"Send"])


func test_during_the_first_lesson_the_view_cannot_be_zoomed_panned_or_refocused_by_hand() -> void:
	await _board(5.0, false)
	assert_bool(_input.survey.teaching()).is_true()
	_wheel(Vector2(960.0, 540.0), false)
	assert_float(_universe.zoom).is_equal(1.0)
	assert_str(_input.refusal).is_equal(Survey.MOON_FIRST)  # Said on the slip, under the lesson hint.
	var empty := Vector2(40.0, 40.0)
	_drag(empty, empty + Vector2(300.0, 200.0))
	assert_bool(_input.panning).is_false()
	assert_vector(_universe.pan).is_equal(Vector3.ZERO)
	_button(_at("Tiers/System/Earth/Body/Moon"), true, true)
	assert_object(_universe.focus).is_null()


func test_during_the_first_lesson_a_drag_from_earth_lands_only_on_the_moon() -> void:
	await _board(5.0, false)
	_universe.camera.transform = _universe._home  # The whole system in frame, as if pulled back.
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Mars"))
	assert_int(_input.survey.fleets.size()).is_equal(0)
	assert_str(_input.refusal).is_equal(Survey.MOON_FIRST)
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Earth/Body/Moon"))
	assert_int(_input.survey.fleets.size()).is_equal(1)
	assert_int(_input.survey.fleets[0].target).is_equal(Survey.MOON)


func test_the_wheel_works_again_the_moment_the_moon_is_ours() -> void:
	await _board(5.0, false)
	_input.survey.owner[Survey.MOON] = Survey.OURS
	_input.survey._capture(Survey.MOON)
	_wheel(Vector2(960.0, 540.0), false)
	assert_float(_universe.zoom).is_greater(1.0)


func test_during_overflows_lesson_only_home_answers_a_click_and_the_view_holds_still() -> void:
	await _galaxy(false)
	var t := _input.survey.overflow_target()
	_input.survey.owner[t] = Survey.OURS
	_input.survey.drones[t] = 10.0
	_button(_galaxy_at(t), true)
	_button(_galaxy_at(t), false)
	assert_object(_input.tabs_on).is_null()  # Another body: refused.
	assert_str(_input.refusal).is_equal(Survey.OVERFLOW_FIRST)
	assert_bool(_input.lesson_holds()).is_true()  # No pan, zoom or focus.
	_button(_galaxy_at(0), true)
	_button(_galaxy_at(0), false)
	assert_object(_input.tabs_on).is_equal(_universe.board(1)[0])  # Home brings out its handles.


func test_during_overflows_lesson_a_route_onto_any_body_but_the_target_is_refused() -> void:
	await _galaxy(false)
	var t := _input.survey.overflow_target()
	var other := -1
	for j: int in _input.survey.board_lanes[0]:
		if j != t:
			other = j
	_input.routing = _universe.board(1)[0]
	_input.standing_release(_galaxy_at(other))
	assert_int(_input.survey.standing[0]).is_equal(-1)
	assert_str(_input.refusal).is_equal(Survey.OVERFLOW_FIRST)
	assert_bool(_input.survey.overflow_teaching()).is_true()
