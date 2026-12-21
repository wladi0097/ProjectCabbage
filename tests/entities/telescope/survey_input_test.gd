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


func _button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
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


func test_the_hover_and_its_slip_clear_once_the_mouse_is_off_the_board() -> void:
	await _board()
	_move(_at("Tiers/System/Mars"))
	assert_object(_universe.hovered).is_same(_universe.get_node("Tiers/System/Mars"))
	_input.refresh(false)  # The mouse went onto a control over the board (or off the view).
	assert_object(_universe.hovered).is_null()


func test_a_press_that_moves_under_eight_pixels_is_a_click() -> void:
	await _board()
	var earth := _at("Tiers/System/Earth")
	_button(earth, true)
	_move(earth + Vector2(5, 0))
	assert_object(_input.dragging).is_null()
	_button(earth + Vector2(5, 0), false)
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
	save.coins = 1_000_000_000_000  # Hand sends cost from GALAXY on (Survey.send_price).
	save.findings = 1_000_000
	save.findings_limit = 2_000_000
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
	_input.survey.owner[25] = Survey.OURS  # PEA-SEUS A.
	_drag_over(0, 27)  # ORION SPUR → PEA-SEUS A → PEA-SEUS C.
	assert_bool(route.visible).is_true()
	assert_bool((_universe.get_node("SurveyInput/DragLine") as Node3D).visible).is_false()
	var verts: PackedVector3Array = route.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_int(verts.size()).is_equal(12)  # Two hops.


func test_a_galaxy_target_with_no_route_of_ours_says_no_standing() -> void:
	await _galaxy()
	_drag_over(0, 27)  # PEA-SEUS C: two lanes out, PEA-SEUS A still grey.
	assert_bool((_universe.get_node("SurveyInput/Route") as Node3D).visible).is_false()
	assert_str(_input.refusal).starts_with("NO STANDING")
	assert_float(_input.refusal_left).is_greater(0.0)
	_input.refusal_left = 0.0
	_drag_over(0, 25)  # A neighbour: one hop, no refusal.
	assert_bool((_universe.get_node("SurveyInput/Route") as Node3D).visible).is_true()
	assert_float(_input.refusal_left).is_equal(0.0)


func _galaxy_at(i: int) -> Vector2:
	return _universe.camera.unproject_position(_universe.board(1)[i].centre())


func test_with_overflow_on_a_drag_draws_a_route_instead_of_sending() -> void:
	await _galaxy()
	_input.overflow_on = true
	_button(_galaxy_at(0), true)
	_move(_galaxy_at(0).lerp(_galaxy_at(25), 0.5))
	_move(_galaxy_at(25))
	_input._process(0.0)
	assert_bool((_input.get_node("OverflowLine") as Node3D).visible).is_true()  # In the routes' ink ...
	assert_bool((_input.get_node("DragLine") as Node3D).visible).is_false()
	assert_str(_input.cursor_text()).is_equal(tr("OVERFLOW"))  # ... and named at the cursor.
	_button(_galaxy_at(25), false)
	assert_int(_input.survey.standing[0]).is_equal(25)
	assert_int(_input.survey.fleets.size()).is_equal(0)  # A route, not a send.
	_input._process(0.0)
	assert_bool((_universe.get_node("SurveyInput/Standing") as Node3D).visible).is_true()  # A dim arrow.
	_drag(_galaxy_at(0), _galaxy_at(0) + Vector2(4.0, 30.0))  # Back onto the body itself: the route comes off.
	assert_int(_input.survey.standing[0]).is_equal(-1)
	_input.overflow_on = false
	_drag(_galaxy_at(0), _galaxy_at(25))
	assert_int(_input.survey.fleets.size()).is_equal(1)  # Off again: a drag sends.


func test_overflow_routes_cost_nothing() -> void:
	await _galaxy()
	_input.survey.save.coins = 0
	_input.overflow_on = true
	_drag(_galaxy_at(0), _galaxy_at(25))
	assert_int(_input.survey.standing[0]).is_equal(25)
	assert_int(_input.survey.save.coins).is_equal(0)


func test_without_the_overflow_card_a_drag_with_the_toggle_on_still_sends() -> void:
	await _galaxy()
	_input.survey.save.stamped = PackedStringArray()
	_input.survey.save.coins = 1_000_000_000
	_input.overflow_on = true
	_drag(_galaxy_at(0), _galaxy_at(25))
	assert_int(_input.survey.standing[0]).is_equal(-1)
	assert_int(_input.survey.fleets.size()).is_equal(1)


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
	_input.survey.set_standing(0, 25)
	_input.survey.owner[25] = Survey.UNAFFILIATED
	_input.survey.drones[25] = 5.0
	_input._process(0.0)
	assert_bool((_universe.get_node("SurveyInput/StandingPaused") as Node3D).visible).is_true()
	assert_bool((_universe.get_node("SurveyInput/Standing") as Node3D).visible).is_false()


func test_a_route_drag_onto_empty_space_clears_the_standing_route() -> void:
	await _galaxy()
	_input.survey.set_standing(0, 25)
	_input.routing = _universe.board(1)[0]
	_input.standing_release(Vector2(-5000, -5000))
	assert_int(_input.survey.standing[0]).is_equal(-1)


## User 2026-12-20: a click on a drawn OVERFLOW arrow takes the route off, toggle on or off; it lights
## up while hovered, and a click on a body still selects the body.
func test_clicking_an_overflow_route_removes_it() -> void:
	await _galaxy()
	_input.survey.set_standing(0, 25)
	var on_line := _galaxy_at(0).lerp(_galaxy_at(25), 0.5)
	assert_object(_universe.pick(on_line)).is_null()  # Clear of every body.
	_move(on_line)
	assert_int(_input.hover_route).is_equal(0)
	_input._process(0.0)
	assert_bool(_input.pulse_shown()).is_true()  # Lit in our ink while hovered.
	_move(on_line + Vector2(0, 200))
	assert_int(_input.hover_route).is_equal(-1)
	_button(_galaxy_at(25), true)  # A click on a body on the route's end: the route stays.
	_button(_galaxy_at(25), false)
	assert_int(_input.survey.standing[0]).is_equal(25)
	_input.overflow_on = true
	_button(on_line, true)
	_button(on_line, false)
	assert_int(_input.survey.standing[0]).is_equal(-1)
	_input.survey.set_standing(0, 25)
	_input.overflow_on = false  # The toggle off: the same.
	_button(on_line, true)
	_button(on_line, false)
	assert_int(_input.survey.standing[0]).is_equal(-1)


func test_a_standing_route_to_a_body_out_of_reach_is_refused_on_the_slip() -> void:
	await _galaxy()
	_input.routing = _universe.board(1)[0]
	_input.standing_release(_universe.camera.unproject_position(_universe.board(1)[27].centre()))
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
	save.coins = 1_000_000_000_000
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


func test_a_click_on_a_cluster_no_filament_of_ours_reaches_says_not_eligible_on_the_slip() -> void:
	var survey := Survey.new()
	await _cosmos(survey)
	_click(_cluster(23))  # SHALLOT & SHAPLEY: four hops out.
	assert_array(Array(survey.station_queue)).is_empty()
	assert_str(_input.refusal).is_equal(Survey.NOT_ELIGIBLE)
	assert_float(_input.refusal_left).is_equal(SurveyInput.REFUSAL_TIME)


func test_a_click_on_a_cluster_we_own_queues_nothing() -> void:
	var survey := Survey.new()
	await _cosmos(survey)
	survey.owner[1] = Survey.OURS
	_click(_cluster(1))
	assert_array(Array(survey.station_queue)).is_empty()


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


func test_a_click_on_our_body_is_never_a_directive() -> void:
	var survey := Survey.new()
	await _cosmos(survey)
	survey.station_target = -1
	_click(_cluster(0))
	assert_array(Array(survey.station_queue)).is_empty()
	assert_int(survey.station_target).is_equal(-1)


func test_a_drag_on_empty_space_pans_the_view_and_sends_nothing() -> void:
	await _board(5.0)
	var empty := Vector2(300, 600)
	assert_object(_universe.pick(empty)).is_null()
	_drag(empty, empty + Vector2(-120, 0))
	assert_float(_universe.pan.x).is_greater(0.0)  # The board follows the mouse left: the view goes right.
	assert_bool(_input.panning).is_false()
	assert_int(_input.survey.fleets.size()).is_equal(0)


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


func test_a_drag_sends_the_share_the_slider_sets() -> void:
	await _board(100.0)
	_input.survey.save.survey_send_share = 0.25
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Mars"))
	assert_float(_input.survey.fleets[0].count).is_equal(25.0)
	_input.survey.save.survey_send_share = 0.05
	_input.survey.drones[0] = 3.0
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Mars"))
	assert_float(_input.survey.fleets[1].count).is_equal(1.0)  # Never less than one intern.


func test_a_plain_drag_from_the_body_still_sends_every_drone() -> void:
	await _board(100.0)
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Mars"))
	assert_float(_input.survey.fleets[0].count).is_equal(100.0)


## User 2026-12-21: the OVERFLOW flow stuttered (a band restarted on every send). It is now one endless
## stream, a pure function of place and clock.
func test_overflow_routes_stream_dashes_from_source_to_target_in_an_endless_loop_without_a_jump() -> void:
	var period := 1.0 / SurveyInput.FLOW_HZ
	var speed := SurveyInput.FLOW_SPACING * SurveyInput.FLOW_HZ  # Shaft widths a second.
	for along: float in [0.0, 3.3, 41.7]:
		for t: float in [0.0, 1.234, 999.9]:
			var ink := SurveyInput.flow_ink(along, t)
			assert_float(SurveyInput.flow_ink(along, t + period)).is_equal_approx(ink, 0.0001)  # Loops in time.
			assert_float(SurveyInput.flow_ink(along + SurveyInput.FLOW_SPACING, t)).is_equal_approx(ink, 0.0001)
			assert_float(SurveyInput.flow_ink(along + speed * 0.3, t + 0.3)).is_equal_approx(ink, 0.0001)  # Moves to the target.
	var step := 1.0 / 240.0
	var biggest := 0.0
	for k in 1000:  # Over 4 loops, every frame close to the last: no restart, no hitch at the wrap.
		biggest = maxf(biggest, absf(SurveyInput.flow_ink(5.0, (k + 1) * step) - SurveyInput.flow_ink(5.0, k * step)))
	assert_float(biggest).is_less(0.08)
	assert_float(fmod(SurveyInput.FLOW_HZ * 3600.0, 1.0)).is_equal(0.0)  # The shader's hourly TIME rollover is seamless.


func test_the_drawn_overflow_flow_matches_the_rule() -> void:
	await _galaxy()
	var ink := (_universe.get_node("SurveyInput/Standing") as GeometryInstance3D).material_override as ShaderMaterial
	assert_float(ink.get_shader_parameter("spacing")).is_equal(SurveyInput.FLOW_SPACING)
	assert_float(ink.get_shader_parameter("hz")).is_equal(SurveyInput.FLOW_HZ)


func test_the_overflow_lessons_route_breathes_in_and_out_instead_of_switching() -> void:
	await _galaxy(false)
	_input.routing = _universe.board(1)[0]
	_input.standing_release(_galaxy_at(_input.survey.overflow_target()))
	_input.routed_left = SurveyInput.ROUTED_TIME
	assert_float(_input.route_light(0).x).is_equal_approx(0.0, 0.001)  # Starts from the dim ink.
	_input.routed_left = SurveyInput.ROUTED_TIME - SurveyInput.ROUTED_BLINK * 0.5
	assert_float(_input.route_light(0).x).is_equal_approx(1.0, 0.001)  # Peaks mid-beat.
	_input.routed_left = SurveyInput.ROUTED_TIME - SurveyInput.ROUTED_BLINK * 0.1
	assert_float(_input.route_light(0).x).is_between(0.05, 0.5)  # Eases between.


func test_a_drag_that_sends_interns_reports_the_grab_and_the_send_for_their_sounds() -> void:
	await _board(5.0)
	var heard: Array[StringName] = []
	_input.gestured.connect(func(what: StringName) -> void: heard.append(what))
	_drag(_at("Tiers/System/Earth"), _at("Tiers/System/Jupiter"))
	assert_array(heard).is_equal([&"Grab", &"Send"])


func test_during_the_first_lesson_the_view_cannot_be_zoomed_or_panned_by_hand() -> void:
	await _board(5.0, false)
	assert_bool(_input.survey.teaching()).is_true()
	_wheel(Vector2(960.0, 540.0), false)
	assert_float(_universe.zoom).is_equal(1.0)
	assert_str(_input.refusal).is_equal(Survey.MOON_FIRST)  # Said on the slip, under the lesson hint.
	var empty := Vector2(40.0, 40.0)
	_drag(empty, empty + Vector2(300.0, 200.0))
	assert_bool(_input.panning).is_false()
	assert_vector(_universe.pan).is_equal(Vector3.ZERO)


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


func test_during_overflows_lesson_only_home_answers_a_press_and_the_view_holds_still() -> void:
	await _galaxy(false)
	var t := _input.survey.overflow_target()
	_input.survey.owner[t] = Survey.OURS
	_input.survey.drones[t] = 10.0
	_click(_galaxy_at(t))  # Another body: refused.
	assert_str(_input.refusal).is_equal(Survey.OVERFLOW_FIRST)
	assert_bool(_input.lesson_holds()).is_true()  # No pan or zoom.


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


func test_a_click_on_a_body_with_a_works_council_calms_it_and_sends_nothing() -> void:
	await _board()
	var survey := _input.survey
	var mars := (_universe.get_node("Tiers/System/Mars") as Planet).index
	survey.tier = 1  # Councils form on the GALAXY board only; the SYSTEM board stands in for its click.
	survey.owner[mars] = Survey.OURS
	survey.walk_from = mars
	survey.walk_at = survey.time + Survey.WALK_WARN * 0.5
	var was := survey.unrest()
	var heard: Array[StringName] = []
	_input.gestured.connect(func(what: StringName) -> void: heard.append(what))
	assert_bool(_input.calm(_universe.get_node("Tiers/System/Mars") as Planet)).is_true()
	assert_float(survey.unrest()).is_less(was)
	assert_array(heard).contains([&"Calm"])
	assert_bool(_input.calm(_universe.get_node("Tiers/System/Earth") as Planet)).is_false()  # No council there.


func test_each_click_that_calms_a_council_bursts_a_ripple_off_the_body() -> void:
	await _board()
	var survey := _input.survey
	var mars := _universe.get_node("Tiers/System/Mars") as Planet
	var earth := _universe.get_node("Tiers/System/Earth") as Planet
	survey.tier = 1
	survey.owner[mars.index] = Survey.OURS
	survey.walk_from = mars.index
	survey.walk_at = survey.time + Survey.WALK_WARN * 0.5
	_input.calm(mars)
	assert_bool(mars.burst_shown()).is_true()
	_input.calm(earth)  # No council there: nothing to burst.
	assert_bool(earth.burst_shown()).is_false()
