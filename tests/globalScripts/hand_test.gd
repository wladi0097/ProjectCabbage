extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")

const HandScript := preload("res://globalScripts/hand.gd")


func test_the_desk_hand_keeps_its_own_size() -> void:
	assert_float(Hand._model.size).is_equal(1.0)


func test_a_node_inside_a_hidden_lens_is_not_on_screen_though_shown_in_its_own_world() -> void:
	var lens: SubViewportContainer = auto_free(SubViewportContainer.new())
	var world := SubViewport.new()
	var glove := Node3D.new()
	lens.add_child(world)
	world.add_child(glove)
	add_child(lens)
	assert_bool(HandScript.on_screen(glove)).is_true()
	lens.hide()
	assert_bool(glove.is_visible_in_tree()).is_true()
	assert_bool(HandScript.on_screen(glove)).is_false()


func test_a_shown_stand_in_glove_keeps_the_os_cursor_hidden_and_a_hidden_one_does_not() -> void:
	var glove: Node3D = auto_free(Node3D.new())
	add_child(glove)
	assert_bool(Hand.stand_in).is_false()
	glove.add_to_group(HandScript.STAND_IN)
	assert_bool(Hand.stand_in).is_true()
	glove.hide()
	assert_bool(Hand.stand_in).is_false()


## A farm tree with the mouse on it: the window hears a motion and the tree hears it too.
func _tree_under_mouse() -> UpgradeTree:
	SaveManager.save = SaveGame.new()
	var tree: UpgradeTree = auto_free(preload("res://entities/components/upgrade_tree/upgrade_tree.tscn").instantiate())
	tree.rules = FarmTree
	add_child(tree)
	tree.size = Vector2(1200, 700)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(600, 350)
	get_window().window_input.emit(motion)
	tree.notification(Control.NOTIFICATION_MOUSE_ENTER)
	tree._gui_input(motion)
	return tree


func test_over_an_upgrade_tree_the_desk_hand_hides_and_the_system_cursor_shows() -> void:
	var real := SaveManager.save
	var tree := _tree_under_mouse()
	assert_object(Hand.tree_under_mouse()).is_same(tree)
	assert_bool(HandScript.shows_hand(true, Hand.tree_under_mouse())).is_false()
	Hand._process(0.0)
	assert_int(Input.mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)
	SaveManager.save = real


func test_leaving_the_tree_brings_the_hand_back() -> void:
	var real := SaveManager.save
	var tree := _tree_under_mouse()
	tree.notification(Control.NOTIFICATION_MOUSE_EXIT)
	assert_object(Hand.tree_under_mouse()).is_null()
	assert_bool(HandScript.shows_hand(true, Hand.tree_under_mouse())).is_true()
	SaveManager.save = real


func test_a_tree_its_host_stopped_passing_the_mouse_to_no_longer_hides_the_hand() -> void:
	var real := SaveManager.save
	_tree_under_mouse()
	await get_tree().process_frame
	get_window().window_input.emit(InputEventMouseMotion.new())  # The camera left: the tree never hears it.
	assert_object(Hand.tree_under_mouse()).is_null()
	SaveManager.save = real


## A farm tree on a page (a SubViewport, as on the TV or the depot sheet) its host passed a motion on.
func _tree_on_page() -> UpgradeTree:
	SaveManager.save = SaveGame.new()
	var host: Node3D = auto_free(Node3D.new())
	var page := SubViewport.new()
	page.size = Vector2i(1200, 700)
	page.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var tree: UpgradeTree = preload("res://entities/components/upgrade_tree/upgrade_tree.tscn").instantiate()
	tree.rules = FarmTree
	page.add_child(tree)
	host.add_child(page)
	add_child(host)
	tree.size = Vector2(1200, 700)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(600, 350)
	get_window().window_input.emit(motion)
	page.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	page.push_input(motion, true)
	return tree


func test_a_host_letting_go_of_the_mouse_brings_the_hand_back_without_a_mouse_move() -> void:
	var real := SaveManager.save
	var tree := _tree_on_page()
	assert_object(Hand.tree_under_mouse()).is_same(tree)
	UpgradeTree.mouse_left(tree.get_viewport() as SubViewport)  # Esc: the camera leaves the TV.
	assert_object(Hand.tree_under_mouse()).is_null()
	SaveManager.save = real


func test_a_tree_page_put_away_no_longer_hides_the_hand_without_a_mouse_move() -> void:
	var real := SaveManager.save
	var tree := _tree_on_page()
	(tree.get_viewport().get_parent() as Node3D).hide()  # The depot sheet rolled up, the TV dark.
	assert_object(Hand.tree_under_mouse()).is_null()
	SaveManager.save = real


func test_a_tooltip_is_shown_at_once_the_first_time_its_text_is_hovered() -> void:
	assert_float(HandScript.tooltip_delay(false)).is_equal(0.0)


func test_a_tooltip_already_seen_waits_for_the_tooltip_delay() -> void:
	assert_float(HandScript.tooltip_delay(true)).is_equal(HandScript.TOOLTIP_DELAY)


func test_the_fingertip_taps_up_and_down_over_a_hovered_button() -> void:
	assert_float(HandScript.tap_lift(0.0, false)).is_greater(HandScript.tap_lift(PI / HandScript.TAP_SPEED, false))


func test_a_tapping_fingertip_stays_between_its_low_and_high_lift() -> void:
	for i in 50:
		assert_float(HandScript.tap_lift(i * 0.037, false)).is_between(HandScript.TAP_LIFT.x - 0.0001, HandScript.TAP_LIFT.y + 0.0001)


func test_a_held_button_is_pressed_in_below_its_surface() -> void:
	assert_float(HandScript.tap_lift(0.0, true)).is_less(0.0)
	assert_float(HandScript.tap_lift(3.0, true)).is_equal(HandScript.PRESS_LIFT)


func test_a_mouse_inside_the_lead_limit_stays_where_it_is() -> void:
	var mouse := Vector3(1.05, 0.9, 0)

	assert_vector(HandScript.rein(Vector3(1, 0.9, 0), mouse, 0.1)).is_equal(mouse)


func test_a_mouse_run_ahead_of_a_held_object_is_pulled_back_to_the_limit() -> void:
	assert_vector(HandScript.rein(Vector3(1, 0.9, 0), Vector3(0, 0.9, 0), 0.1)) \
			.is_equal_approx(Vector3(0.9, 0.9, 0), Vector3.ONE * 0.0001)


func test_the_lead_limit_is_measured_flat_and_keeps_the_mouse_height() -> void:
	var reined := HandScript.rein(Vector3(0, 0.2, 0), Vector3(0.3, 1.0, 0.4), 0.25)

	assert_float(reined.y).is_equal(1.0)
	assert_float(Vector2(reined.x, reined.z).length()).is_equal_approx(0.25, 0.0001)
	assert_vector(HandScript.rein(Vector3(0, 0.2, 0), Vector3(0.05, 3.0, 0), 0.1)).is_equal(Vector3(0.05, 3.0, 0))


func test_letting_go_of_the_stamp_leaves_the_cursor_on_the_stamp() -> void:
	# A held button (pressable) reins the mouse in to the pressed spot every frame: dragged far off
	# the stamp meanwhile, it is back within PRESS_SLACK of it when the button is let go.
	var pressed := Vector3(0.4, 0.82, -0.2)
	var dragged := Vector3(-0.6, 0.82, 0.5)

	var kept := HandScript.rein(pressed, dragged, HandScript.PRESS_SLACK)

	assert_float(kept.distance_to(pressed)).is_less_equal(HandScript.PRESS_SLACK + 0.0001)
	assert_float(HandScript.PRESS_SLACK).is_less(0.03)  # Well inside a stamp's face.


func test_a_locked_hand_lets_go_and_grabs_nothing_on_a_click() -> void:
	var box: StaticBody3D = auto_free(StaticBody3D.new())
	var thing := Interactable.new()
	box.add_child(thing)
	add_child(box)
	var grabs := [0]
	thing.grabbed.connect(func() -> void: grabs[0] += 1)
	Hand.locked = true
	Hand.hovered = thing
	Hand._physics_process(0.0)
	assert_object(Hand.hovered).is_null()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Hand._unhandled_input(click)
	assert_int(grabs[0]).is_equal(0)
	assert_object(Hand.held).is_null()
	Hand.locked = false


func test_no_tooltip_shows_while_a_boss_report_is_up() -> void:
	BossReport.up = true
	BossReport.blocks_mouse = true
	Hand.show_tip("THE MOON")
	Hand._process(0.0)
	BossReport.up = false
	BossReport.blocks_mouse = false
	assert_str(Hand._tip).is_empty()
	Hand.show_tip("THE MOON")
	Hand._process(0.0)
	assert_str(Hand._tip).is_equal("THE MOON")
	Hand.show_tip("")
	Hand._process(0.0)


func test_a_docked_boss_report_leaves_the_board_hover_slips_up() -> void:
	BossReport.up = true
	BossReport.blocks_mouse = false  # Docked over the survey.
	Hand.show_tip("THE MOON")
	Hand._process(0.0)
	BossReport.up = false
	assert_str(Hand._tip).is_equal("THE MOON")
	Hand.show_tip("")
	Hand._process(0.0)


func test_a_holding_line_fits_one_line_of_the_tooltip_slip_in_every_language() -> void:
	var locale := TranslationServer.get_locale()
	for lang: String in GameLocales.all():
		TranslationServer.set_locale(lang)
		var font := Hand._tip_label.get_theme_font(&"font")
		for key: String in ["HOLDING · HEAD OFFICE ONLY", "AWAITING SIGN-OFF %d/%d"]:
			var line := tr(key).replace("%d", "88")
			var wide := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			assert_float(wide).override_failure_message("%s: %d px" % [line, wide]).is_less_equal(HandScript.TOOLTIP_WIDTH)
		TranslationServer.set_locale(locale)


func test_a_view_that_blocks_the_hand_lends_it_tooltip_text_only_while_it_keeps_lending() -> void:
	Hand.show_tip("THE MOON")
	assert_bool(Hand.lent_tip_live()).is_true()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(Hand.lent_tip_live()).is_false()  # Stopped lending: the hand's own tooltip again.


func test_the_tooltip_slip_draws_the_raised_digits_of_a_power_of_ten() -> void:
	var face: Font = HandScript.TIP_FONT
	for digit in "⁰¹²³⁴⁵⁶⁷⁸⁹":
		var drawn := face.has_char(digit.unicode_at(0)) or face.fallbacks.any(func(f: Font) -> bool: return f.has_char(digit.unicode_at(0)))
		assert_bool(drawn).override_failure_message(digit).is_true()


func test_a_tooltip_fades_in_rising_a_few_pixels_into_place() -> void:
	var text := "ui feel probe tip"
	Hand._show_tooltip(text, 0.0)
	assert_float(Hand._tip_slip.modulate.a).is_equal(0.0)
	assert_float(Hand._tip_rise).is_equal(HandScript.TOOLTIP_RISE)
	Hand._tip_fade.custom_step(1.0)
	assert_float(Hand._tip_slip.modulate.a).is_equal(1.0)
	assert_float(Hand._tip_rise).is_equal(0.0)
	Hand._show_tooltip("", 0.0)
	SaveManager.save.tooltips_seen.erase(text)


func test_a_hovered_body_keeps_its_popup_steady_while_the_mouse_rests_on_it() -> void:
	var first := "ui feel probe tip\nDRONES ON SITE 41"
	var ticked := "ui feel probe tip\nDRONES ON SITE 42"
	Hand._show_tooltip(first, 0.0)
	Hand._tip_fade.custom_step(1.0)
	Hand._show_tooltip(ticked, 0.0)  # The count ticks under a still mouse.
	assert_bool(Hand._tip_slip.visible).is_true()
	assert_float(Hand._tip_slip.modulate.a).is_equal(1.0)  # Not faded in again.
	assert_str(Hand._tip_label.text).is_equal(ticked)
	assert_bool(SaveManager.save.tooltips_seen.has(ticked)).is_false()  # A tick is no new tooltip seen.
	Hand._show_tooltip("", 0.0)
	assert_bool(Hand._tip_slip.visible).is_false()  # Leaving hides it.
	SaveManager.save.tooltips_seen.erase(first)


## Clicks the hand on `thing` (hovered) and says whether it took hold of it; lets go after.
func _clicked_holds(thing: Interactable) -> bool:
	Hand.locked = false
	Hand.held = null
	Hand.hovered = thing
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Hand._unhandled_input(click)
	var holds := Hand.held == thing
	Hand._release()
	Hand.hovered = null
	return holds


func test_a_display_that_only_explains_itself_cannot_be_grabbed() -> void:
	var display: Node3D = auto_free(Node3D.new())
	add_child(display)
	var box := Interactable.hover_box(display, AABB(Vector3.ZERO, Vector3.ONE), "Coins: the money you have.")
	assert_bool(box.grabbable()).is_false()
	assert_bool(_clicked_holds(box)).is_false()


func test_a_button_whose_owner_listens_is_still_pressed_by_a_click() -> void:
	var body: StaticBody3D = auto_free(StaticBody3D.new())
	var button := Interactable.new()
	button.pressable = true
	body.add_child(button)
	add_child(body)
	var presses := [0]
	button.grabbed.connect(func() -> void: presses[0] += 1)
	assert_bool(_clicked_holds(button)).is_true()
	assert_int(presses[0]).is_equal(1)


func test_the_money_counter_cannot_be_grabbed() -> void:
	var machine: Node3D = auto_free(preload("res://entities/tally_machine/tally_machine.tscn").instantiate())
	add_child(machine)
	var boxes := machine.get_children().filter(func(n: Node) -> bool: return n is StaticBody3D and n.has_meta(&"interactable"))
	assert_int(boxes.size()).is_equal(1)
	assert_bool(_clicked_holds(Interactable.of(boxes[0]))).is_false()


## The pose the desk hand takes with `thing` hovered (nothing held).
func _pose_over(thing: Interactable) -> HandModel.Pose:
	Hand.held = null
	Hand.hovered = thing
	var pose := Hand.pose_now()
	Hand.hovered = null
	return pose


func test_hovering_an_info_only_display_keeps_the_hand_pointing() -> void:
	var display: Node3D = auto_free(Node3D.new())
	add_child(display)
	var box := Interactable.hover_box(display, AABB(Vector3.ZERO, Vector3.ONE), "Coins: the money you have.")
	assert_bool(box.info_only()).is_true()
	assert_int(_pose_over(box)).is_equal(HandModel.Pose.POINT)


func test_hovering_something_grabbable_still_opens_the_hand() -> void:
	var cabbage: Node3D = auto_free(preload("res://entities/cabbage/cabbage.tscn").instantiate())
	add_child(cabbage)
	var touch := Interactable.of(cabbage)
	assert_bool(touch.info_only()).is_false()
	assert_int(_pose_over(touch)).is_equal(HandModel.Pose.OPEN)


func test_the_coin_counter_the_gauge_and_the_chalkboard_price_are_info_only() -> void:
	var machine: Node3D = auto_free(preload("res://entities/tally_machine/tally_machine.tscn").instantiate())
	add_child(machine)
	var counter := machine.get_children().filter(func(n: Node) -> bool: return n is StaticBody3D and n.has_meta(&"interactable"))
	var slate: Node3D = auto_free(preload("res://entities/price_slate/price_slate.tscn").instantiate())
	add_child(slate)
	var gauge := slate.get_node("Gauge").get_children().filter(func(n: Node) -> bool: return n is StaticBody3D and n.has_meta(&"interactable"))
	for display: Interactable in [counter[0].get_meta(&"interactable"), gauge[0].get_meta(&"interactable"),
			slate.get_node("Board/Interactable")]:
		assert_bool(display.info_only()).override_failure_message(str(display.get_parent().get_path())).is_true()
	# The slate's arrows are still pressed.
	assert_bool((slate.get_node("Up/Interactable") as Interactable).info_only()).is_false()


## The desk camera (MainStoryWorld's) and a fixed handle placed where the world places it: the chute
## lever's grip and the field line phone (full/late_game.tscn).
const DESK_CAMERA := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-61.14)), Vector3(0.25, 3.2, 1.6))


func _desk_camera() -> Camera3D:
	var camera: Camera3D = auto_free(Camera3D.new())
	camera.transform = DESK_CAMERA
	camera.fov = 40.0
	add_child(camera)
	camera.make_current()
	return camera


func _handles() -> Array[Node3D]:
	var save := SaveGame.new()
	save.stamped.append(ChuteLever.CARD)
	var real := SaveManager.save
	SaveManager.save = save
	var lever: Node3D = auto_free(preload("res://entities/chute_lever/chute_lever.tscn").instantiate())
	lever.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-10.46)), Vector3(1.599, 0.964, 0.446))
	add_child(lever)
	var phone: Node3D = auto_free(preload("res://entities/field_line/field_line.tscn").instantiate())
	phone.position = Vector3(1.4, 0.772, 1.0)
	add_child(phone)
	SaveManager.save = real
	return [lever.get_node("Arm/Handle") as Node3D, phone.get_node("Body") as Node3D]


## Where the mouse's ray at screen point `at` meets the horizontal plane at `height`.
func _on_ray(camera: Camera3D, at: Vector2, height: float) -> Vector3:
	return Plane(Vector3.UP, height).intersects_ray(camera.project_ray_origin(at), camera.project_ray_normal(at))


func test_hovering_the_phone_or_the_chute_lever_the_hand_stays_under_the_mouse() -> void:
	var camera := _desk_camera()
	for handle in _handles():
		var height := handle.global_position.y + 0.05
		var centre := camera.unproject_position(handle.global_position)
		# From the desk 120 px left of it in to its centre, a frame at a time: before, the empty hand
		# (on the mouse's ray at HOVER_HEIGHT), from 60 px in, on the handle.
		var from := centre - Vector2(120, 0)
		var last := from
		for i in 13:
			var at := from.lerp(centre, minf(i / 10.0, 1.0))
			var on := at.distance_to(centre) <= 60.0
			var hand := Hand.handle_spot(handle, _on_ray(camera, at, height), false) if on \
					else _on_ray(camera, at, HandScript.HOVER_HEIGHT)
			var tip := camera.unproject_position(hand)
			assert_float(tip.distance_to(at)).override_failure_message("%s: %.1f px off the mouse" % [handle.owner.name, tip.distance_to(at)]).is_less(1.0)
			# No single-frame jump larger than the mouse moved (and 1 px of rounding): no snap onto it.
			assert_float(tip.distance_to(last)).is_less_equal(12.0 + 1.0)
			last = tip


func test_a_held_lever_carries_the_hand_where_it_took_hold_as_it_swings() -> void:
	var camera := _desk_camera()
	var handle := _handles()[0]
	var at := camera.unproject_position(handle.global_position) + Vector2(6, -4)
	var took := Hand.handle_spot(handle, _on_ray(camera, at, handle.global_position.y), false)
	var on_grip := handle.to_local(took)
	var arm := handle.get_parent() as Node3D
	arm.rotation.z = ChuteLever.lever_angle(true)  # Pulled down.
	var held := Hand.handle_spot(handle, Vector3.ZERO, true)  # The mouse is ignored while held.
	assert_vector(handle.to_local(held)).is_equal_approx(on_grip, Vector3.ONE * 0.0001)  # Same spot on the grip,
	assert_float(held.distance_to(took)).is_greater(0.05)  # carried down with it.


func test_a_held_ledger_or_spike_keeps_the_hand_on_its_grip_and_only_a_reach_handle_rides_a_spot_on_it() -> void:
	var body: Node3D = auto_free(StaticBody3D.new())
	var ledger: Interactable = auto_free(Interactable.new())
	body.add_child(ledger)
	assert_bool(HandScript.on_fixed_handle(ledger, false)).is_false()  # Not a reach handle: no stale spot.
	ledger.reach = true
	assert_bool(HandScript.on_fixed_handle(ledger, false)).is_true()  # The phone, a lever.
	assert_bool(HandScript.on_fixed_handle(ledger, true)).is_false()  # A carried handle rides its carry offset.
