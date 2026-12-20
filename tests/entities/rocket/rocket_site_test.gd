extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")
const SCENE := preload("res://entities/rocket/rocket_site.tscn")


func _save(stamped: Array, assembled: Array = []) -> SaveGame:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(stamped)
	save.rocket_assembled = PackedStringArray(assembled)
	return save


func _site(save: SaveGame) -> RocketSite:
	var site: RocketSite = auto_free(SCENE.instantiate())
	site.save = save
	add_child(site)
	return site


func test_a_stamped_part_not_yet_assembled_lies_loose_on_the_grass() -> void:
	var save := _save(["rocket_engine", "rocket_fins", "rocket_nose"], ["rocket_engine"])
	assert_array(Array(RocketSite.loose_parts(save))).contains_exactly(["rocket_fins", "rocket_nose"])
	var site := _site(save)
	assert_bool((site.get_node("Parts/Fins") as Node3D).visible).is_true()
	assert_bool((site.get_node("Parts/TankLower") as Node3D).visible).is_false()


func test_a_part_whose_card_is_not_stamped_is_not_on_the_site() -> void:
	assert_array(Array(RocketSite.loose_parts(_save([])))).is_empty()
	var site := _site(_save([]))
	for node: String in RocketSite.NODES:
		assert_bool((site.get_node("Parts/" + node) as Node3D).visible).is_false()


func test_only_the_next_part_from_the_bottom_snaps_on() -> void:
	var save := _save(RocketSite.PARTS)
	assert_str(RocketSite.next_part(save)).is_equal("rocket_engine")
	assert_bool(RocketSite.try_assemble(save, "rocket_fins")).is_false()
	assert_bool(RocketSite.try_assemble(save, "rocket_engine")).is_true()
	assert_bool(RocketSite.try_assemble(save, "rocket_engine")).is_false()
	assert_str(RocketSite.next_part(save)).is_equal("rocket_fins")


func test_a_part_whose_card_is_not_stamped_cannot_be_snapped_on() -> void:
	assert_bool(RocketSite.try_assemble(_save([]), "rocket_engine")).is_false()


func test_each_snap_records_its_part_in_stacking_order() -> void:
	var save := _save(RocketSite.PARTS)
	for id: String in RocketSite.PARTS:
		RocketSite.try_assemble(save, id)
	assert_array(Array(save.rocket_assembled)).contains_exactly(RocketSite.PARTS)


func test_a_part_dropped_on_the_pad_snaps_on_and_one_dropped_on_the_grass_goes_back() -> void:
	var save := _save(["rocket_engine", "rocket_fins"])
	var site := _site(save)
	var fins := site.get_node("Parts/Fins") as Node3D
	fins.position = Vector3(0.3, 0.8, 0.2)
	site.drop(1)
	assert_array(Array(save.rocket_assembled)).is_empty()
	var engine := site.get_node("Parts/Engine") as Node3D
	engine.position = Vector3(6, 0.8, 6)
	site.drop(0)
	assert_array(Array(save.rocket_assembled)).is_empty()
	engine.position = Vector3(0.3, 0.8, 0.2)
	site.drop(0)
	assert_array(Array(save.rocket_assembled)).contains_exactly(["rocket_engine"])
	assert_object(engine.get_parent()).is_same(site.get_node("Stack"))


func test_the_stack_rebuilds_from_the_save_in_order() -> void:
	var site := _site(_save(RocketSite.PARTS, ["rocket_engine", "rocket_fins", "rocket_tank_lower"]))
	var stack := site.get_node("Stack")
	var fins := stack.get_node("Fins") as Node3D
	var tank := stack.get_node("TankLower") as Node3D
	assert_object(stack.get_node("Engine")).is_not_null()
	assert_float(fins.position.y).is_equal_approx(RocketSite.HEIGHTS[0], 0.001)
	assert_float(tank.position.y).is_equal_approx(RocketSite.HEIGHTS[0] + RocketSite.HEIGHTS[1], 0.001)
	assert_bool(site.has_node("Parts/TankUpper")).is_true()


func test_loose_parts_lie_apart_and_off_the_pad() -> void:
	for i in RocketSite.SPOTS.size():
		var a: Vector3 = RocketSite.SPOTS[i]
		assert_float(Vector2(a.x, a.z).length()).is_greater(RocketSite.PAD_RADIUS + RocketSite.REACH[i])
		assert_bool(RocketSite.over_pad(a)).is_false()
		for j in range(i + 1, RocketSite.SPOTS.size()):
			var b: Vector3 = RocketSite.SPOTS[j]
			assert_float(a.distance_to(b)).is_greater(RocketSite.REACH[i] + RocketSite.REACH[j])


## Every part card and the launch's paperwork stamped.
func _authorised() -> Array:
	return RocketSite.PARTS + [UpgradeDesk.LAUNCH_CARD]


func test_nothing_square_stands_on_the_round_pads_rim_the_gantry_footing_sits_beside_it() -> void:
	# Playtest: the gantry's square footing cut into the hazard-striped rim. Between the launch table
	# and just past the rim, nothing of the pad mesh may rise above the deck (the service arms pass high over).
	var mesh: Mesh = load("res://assets/meshes/Rocket/rocket_pad.res")
	var rim := 2.25  # The pad's radius in the model (PAD_R in tools/rocket/rocket_geo.py).
	var crossing := 0
	for k in mesh.get_surface_count():
		for v: Vector3 in mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
			var r := Vector2(v.x, v.z).length()
			if r > 1.5 and r < rim + 0.03 and v.y > 0.305 and v.y < 1.0:
				crossing += 1
	assert_int(crossing).is_zero()


func test_the_launch_button_is_there_only_with_all_six_parts_on() -> void:
	var five := RocketSite.PARTS.slice(0, 5)
	assert_bool(RocketSite.can_launch(_save(_authorised(), five))).is_false()
	assert_bool((_site(_save(_authorised(), five)).get_node("Console") as Node3D).visible).is_false()
	assert_bool(RocketSite.can_launch(_save(_authorised(), RocketSite.PARTS))).is_true()
	assert_bool((_site(_save(_authorised(), RocketSite.PARTS)).get_node("Console") as Node3D).visible).is_true()


func test_the_launch_button_stays_down_until_launch_authorisation_is_stamped() -> void:
	var save := _save(RocketSite.PARTS, RocketSite.PARTS)
	assert_bool(RocketSite.can_launch(save)).is_false()
	var site := _site(save)
	var console := site.get_node("Console") as Node3D
	assert_bool(console.visible).is_false()
	save.stamped.append(UpgradeDesk.LAUNCH_CARD)  # Stamped at the desk: the post comes up at the next look.
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(console.visible).is_true()


func test_pressing_the_button_before_all_six_are_on_does_nothing() -> void:
	var site := _site(_save(_authorised(), RocketSite.PARTS.slice(0, 5)))
	var count := [0]
	site.launched.connect(func() -> void: count[0] += 1)
	site.press()
	await await_millis(300)
	assert_int(count[0]).is_equal(0)


func test_pressing_the_launch_button_emits_launched_once() -> void:
	var site := _site(_save(_authorised(), RocketSite.PARTS))
	site.countdown_step = 0.01
	site.flight_time = 0.05
	var count := [0]
	site.launched.connect(func() -> void: count[0] += 1)
	site.press()
	site.press()
	await await_millis(600)
	site.press()
	await await_millis(300)
	assert_int(count[0]).is_equal(1)
	assert_bool((site.get_node("Stack") as Node3D).visible).is_false()


func test_a_part_dropped_over_the_top_of_the_stack_snaps_on() -> void:
	var save := _save(["rocket_engine", "rocket_fins"], ["rocket_engine"])
	var site := _site(save)
	var fins := site.get_node("Parts/Fins") as Node3D
	fins.position = Vector3(0.4, RocketSite.stack_height(1) + 0.6, 0.1)
	site.drop(1)
	assert_array(Array(save.rocket_assembled)).contains_exactly(["rocket_engine", "rocket_fins"])
	assert_object(fins.get_parent()).is_same(site.get_node("Stack"))


func test_a_part_dropped_at_the_base_of_the_stack_goes_back() -> void:
	var stacked := ["rocket_engine", "rocket_fins", "rocket_tank_lower"]
	var save := _save(RocketSite.PARTS, stacked)
	var site := _site(save)
	(site.get_node("Parts/TankUpper") as Node3D).position = Vector3(0.3, RocketSite.PAD_TOP, 0.2)
	site.drop(3)
	assert_array(Array(save.rocket_assembled)).contains_exactly(stacked)
	assert_bool(RocketSite.over_stack(Vector3(0, RocketSite.stack_height(3) + 0.3, 0), 3)).is_true()
	assert_bool(RocketSite.over_stack(Vector3(4, RocketSite.stack_height(3), 0), 3)).is_false()


func test_a_part_dragged_never_moves_toward_the_camera() -> void:
	var normal := RocketSite.drag_normal(Vector3(0.3, -0.6, -1.0))
	assert_float(normal.y).is_equal(0.0)
	var from := Vector3(3, 12, 25)
	for aim: Vector3 in [Vector3(0, 2, 0), Vector3(4, 5, 0), Vector3(-3, 0.5, 1), Vector3(0, 6, 0)]:
		var at: Vector3 = RocketSite.drag_target(from, aim - from, normal, Vector3(0.2, -0.4, 0.7), 2)
		assert_float(at.dot(normal)).is_equal_approx(0.0, 0.001)


func test_a_dragged_part_stays_above_the_ground_and_near_the_pad() -> void:
	var normal := Vector3.BACK
	var from := Vector3(0, 10, 20)
	var low: Vector3 = RocketSite.drag_target(from, Vector3(0, -10, -5), normal, Vector3.ZERO, 0)
	assert_float(low.y).is_greater_equal(0.0)
	var wide: Vector3 = RocketSite.drag_target(from, Vector3(100, 0, -20), normal, Vector3.ZERO, 0)
	assert_float(absf(wide.x)).is_less_equal(RocketSite.DRAG_WIDE)
	var high: Vector3 = RocketSite.drag_target(from, Vector3(0, 100, -20), normal, Vector3.ZERO, 0)
	assert_float(high.y).is_less_equal(RocketSite.stack_height(0) + RocketSite.DRAG_HIGH + 0.001)


func test_over_nothing_the_rocket_site_has_no_tooltip_to_lend() -> void:
	var site: RocketSite = auto_free(load("res://entities/rocket/rocket_site.tscn").instantiate())
	add_child(site)
	assert_str(site.hovered_tip()).is_equal("")


func test_a_held_part_is_carried_by_the_desks_glove_scaled_up_to_the_site() -> void:
	var site := _site(_save(["rocket_engine"]))
	var hand := site.get_node("HandRig/Hand") as HandModel
	assert_str(hand.scene_file_path).is_equal("res://entities/hand/hand_model.tscn")
	assert_bool(hand.visible).is_false()
	site._grab(0)
	assert_bool(hand.visible).is_true()
	assert_int(hand.pose).is_equal(HandModel.Pose.REACH)  # Fingers out and hooked over the part, not a fist.
	assert_float(hand.size).is_between(3.5, 4.5)  # Half the old 8: big enough to read, never hiding the part.
	assert_float(hand.sleeve).is_less(0.5)  # The cuff stays small: the glove reads, not a black sleeve.
	site.drop(0)
	assert_bool(hand.visible).is_false()


func test_a_refused_part_is_explained_on_a_paper_slip_in_the_games_own_type() -> void:
	var site := _site(_save(["rocket_engine", "rocket_fins"]))
	var notice := site.get_node("Notice") as Control
	assert_object(notice.theme).is_same(load("res://ressources/theme/main_theme.tres"))
	var fins := site.get_node("Parts/Fins") as Node3D
	fins.position = Vector3(0.3, 0.8, 0.2)
	site.drop(1)
	assert_bool(notice.visible).is_true()
	assert_str((site.get_node("Notice/Text") as Label).text).is_equal(site.tr("Out of sequence. Parts are fitted from the bottom up."))


## The rocket as the player sees it: on the launch site inside the telescope view (closed), for `save`.
func _watched_site(save: SaveGame) -> RocketSite:
	SaveManager.save = save
	var layer: CanvasLayer = auto_free(load("res://entities/telescope/telescope_view.tscn").instantiate())
	add_child(layer)
	return layer.get_node("View/Lens/World/LaunchSite/RocketSite/Rocket") as RocketSite


func test_the_sites_glove_hides_the_os_cursor_only_while_the_telescope_shows_it() -> void:
	var kept := SaveManager.save
	var site := _watched_site(_save(["rocket_engine"]))
	var view := site.get_viewport().get_parent().get_parent() as TelescopeView
	view.open()
	site._grab(0)
	assert_bool(Hand.stand_in).is_true()  # The glove holding the part is the cursor.
	view.hide()
	assert_bool(Hand.stand_in).is_false()  # Its lens is off screen: the OS cursor rule is the desk's again.
	view.show()
	site.drop(0)
	assert_bool(Hand.stand_in).is_false()
	SaveManager.save = kept


func test_without_the_mouse_on_the_lens_the_empty_glove_is_hidden() -> void:
	var site := _site(_save(["rocket_engine"]))
	assert_bool(site.has_mouse()).is_false()  # Not even in a telescope.
	site._process(0.016)
	assert_bool((site.get_node("HandRig/Hand") as HandModel).visible).is_false()


func test_an_authorised_rocket_counts_its_seconds_on_the_pad_only_while_the_telescope_watches_it() -> void:
	var kept := SaveManager.save
	var waiting := _watched_site(_save(RocketSite.PARTS, []))
	(waiting.get_viewport().get_parent().get_parent() as TelescopeView).open()
	waiting._process(2.0)
	assert_float(waiting.save.pad_seconds).is_equal(0.0)  # Not assembled nor authorised.
	var save := _save(_authorised(), RocketSite.PARTS)
	var site := _watched_site(save)
	var view := site.get_viewport().get_parent().get_parent() as TelescopeView
	site._process(2.0)
	assert_float(save.pad_seconds).is_equal(0.0)  # The telescope is shut: nobody is waiting.
	view.open()
	site._process(2.0)
	assert_float(save.pad_seconds).is_equal_approx(2.0, 0.001)
	save.rocket_launched = true
	site._process(2.0)
	assert_float(save.pad_seconds).is_equal_approx(2.0, 0.001)
	SaveManager.save = kept


func test_the_rocket_waits_on_no_clock_under_a_boss_report_or_the_menu() -> void:
	var kept := SaveManager.save
	var menu: Control = auto_free(Control.new())
	menu.name = "InGameMenu"
	menu.visible = false
	add_child(menu)
	var save := _save(_authorised(), RocketSite.PARTS)
	var site := _watched_site(save)
	(site.get_viewport().get_parent().get_parent() as TelescopeView).open()
	BossReport.up = true
	site._process(2.0)
	BossReport.up = false
	assert_float(save.pad_seconds).is_equal(0.0)
	menu.visible = true
	site._process(2.0)
	assert_float(save.pad_seconds).is_equal(0.0)
	menu.visible = false
	site._process(2.0)
	assert_float(save.pad_seconds).is_equal_approx(2.0, 0.001)
	SaveManager.save = kept


func test_the_countdown_starts_at_3_with_the_voice_and_its_lift_off_lands_4_and_a_half_seconds_later() -> void:
	var site := _site(_save(_authorised(), RocketSite.PARTS))
	assert_int(RocketSite.COUNT_FROM).is_equal(3)
	assert_float(site.lift_off_time()).is_equal(4.5)  # The recording's contract: "start" at 4.5 s, a count every 1.5 s.
	var voice := site.get_node("Voice") as AudioStreamPlayer
	assert_object(voice.stream).is_not_null()
	assert_str(String(voice.bus)).is_equal("SfxSpace")
	site.press()
	assert_bool(voice.playing).is_true()
	assert_str((site.get_node("Notice/Text") as Label).text).contains("T-MINUS 3")


## The nearest the arm's box comes to the rocket's axis (sideways, m).
func _arm_gap(arm: MeshInstance3D) -> float:
	var box := arm.mesh.get_aabb()
	var gap := INF
	for k in 8:
		var p := arm.transform * box.get_endpoint(k)
		gap = minf(gap, Vector2(p.x, p.z).length())
	return gap


func test_the_launch_arms_swing_clear_when_the_countdown_says_three() -> void:
	var site := _site(_save(_authorised(), RocketSite.PARTS))
	var arms: Array[MeshInstance3D] = [site.get_node("Arms/ArmLow"), site.get_node("Arms/ArmHigh")]
	var swing := (site.get_node("Arms/Swing") as AnimationPlayer).get_animation(&"swing")
	# On the voice's "three" (before "two"), and swung clear well before the engine lights.
	assert_float(RocketSite.ARMS_AT).is_between(0.5, site.countdown_step)
	assert_float(RocketSite.ARMS_AT + swing.length).is_less((RocketSite.COUNT_FROM - RocketSite.IGNITION_AT) * site.countdown_step)
	for arm in arms:  # At rest they reach in to the stack.
		assert_float(_arm_gap(arm)).is_less(1.0)
	site.press()
	await await_millis(int(RocketSite.ARMS_AT * 1000) - 200)
	for arm in arms:
		assert_float(arm.rotation.y).is_equal(0.0)
	await await_millis(int(swing.length * 1000) + 400)
	for arm in arms:  # Swung aside, clear of the fins' reach.
		assert_float(absf(arm.rotation.y)).is_greater(deg_to_rad(80))
		assert_float(_arm_gap(arm)).is_greater(1.5)


func test_after_the_launch_the_arms_stand_swung_clear_of_the_empty_pad() -> void:
	var save := _save(_authorised(), RocketSite.PARTS)
	save.rocket_launched = true
	var site := _site(save)
	assert_float(_arm_gap(site.get_node("Arms/ArmLow") as MeshInstance3D)).is_greater(1.5)


func test_the_rocket_holds_on_the_pad_through_the_count_and_climbs_on_zero() -> void:
	var site := _site(_save(_authorised(), RocketSite.PARTS))
	site.countdown_step = 0.2  # Lift-off at 0.6 s.
	site.flight_time = 2.0
	var stack := site.get_node("Stack") as Node3D
	site.press()
	await await_millis(300)
	assert_float(stack.position.y).is_equal_approx(RocketSite.PAD_TOP, 0.001)
	await await_millis(1200)
	assert_float(stack.position.y).is_greater(RocketSite.PAD_TOP + 0.05)


func test_the_slip_shows_only_the_count_and_says_lift_off_on_zero() -> void:
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	assert_str(RocketSite.countdown_line(3)).is_equal("T-MINUS 3")
	assert_str(RocketSite.countdown_line(2)).is_equal("T-MINUS 2")
	assert_str(RocketSite.countdown_line(1)).is_equal("T-MINUS 1")
	assert_str(RocketSite.countdown_line(0)).is_equal(RocketSite.LIFT_OFF_LINE)
	TranslationServer.set_locale(was)


## A current camera for the site to grab at the press, as the telescope's launch site has.
func _camera() -> Camera3D:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	return camera


func test_the_camera_shakes_hard_at_lift_off_and_comes_back_to_rest_where_it_stood() -> void:
	var camera := _camera()
	var rest := camera.position
	var site := _site(_save(_authorised(), RocketSite.PARTS))
	site.countdown_step = 0.1  # Lift-off at 0.3 s.
	site.flight_time = 1.0
	var flown := [false]
	site.launched.connect(func() -> void: flown[0] = true)
	site.press()
	await await_millis(400)
	var most := 0.0
	for i in 10:
		await await_idle_frame()
		most = maxf(most, absf(camera.h_offset) + absf(camera.v_offset))
	assert_float(most).is_greater(RocketSite.LIFT_OFF_KICK * 0.3)
	await await_millis(1500)
	assert_bool(flown[0]).is_true()
	assert_float(camera.h_offset).is_equal(0.0)
	assert_float(camera.v_offset).is_equal(0.0)
	assert_vector(camera.position).is_equal(rest)


func test_with_camera_shake_off_in_the_settings_the_launch_never_moves_the_camera() -> void:
	var was := SaveManager.settings.allow_camera_shake
	SaveManager.settings.allow_camera_shake = false
	var camera := _camera()
	var site := _site(_save(_authorised(), RocketSite.PARTS))
	site.countdown_step = 0.1
	site.flight_time = 1.0
	site.press()
	var most := 0.0
	for i in 40:  # Through the count, lift-off at 0.3 s and the jolt after it.
		await await_millis(20)
		most = maxf(most, absf(camera.h_offset) + absf(camera.v_offset))
	SaveManager.settings.allow_camera_shake = was
	assert_float(most).is_equal(0.0)


func test_a_part_dragged_out_past_the_flat_round_the_pad_rides_on_the_rolling_turf_not_under_it() -> void:
	var from := Vector3(9, 5, 20)
	var low: Vector3 = RocketSite.drag_target(from, Vector3(9, -5, 0) - from, Vector3.BACK, Vector3.ZERO, 0)
	assert_float(LaunchSite.ground_height(low.x, low.z)).is_greater(0.1)  # A swell, not the flat pad.
	assert_float(low.y).is_equal_approx(LaunchSite.ground_height(low.x, low.z), 0.001)


## The rocket in an open telescope view (its camera and physics live), its colliders settled.
func _seen_site(save: SaveGame) -> RocketSite:
	var site := _watched_site(save)
	var lens := site.get_viewport().get_parent() as SubViewportContainer
	lens.stretch = false  # The lens at the game's 1920x1080, whatever the test window is.
	(site.get_viewport() as SubViewport).size = Vector2i(1920, 1080)
	(lens.get_parent() as TelescopeView).open()
	await get_tree().physics_frame
	await get_tree().physics_frame
	return site


## Where the glove's anchor for its pose is (global): its fingertip pointing, its palm open.
func _tip(site: RocketSite) -> Vector3:
	var hand := site.get_node("HandRig/Hand") as HandModel
	return hand.global_transform * (HandModel.ANCHORS[hand.pose] as Vector3)


## Aims the empty glove at pixel `px` frame by frame until it has settled there (pose blended in, no lean).
func _aim(site: RocketSite, px: Vector2) -> void:
	for k in 100:  # 1.7 s of frames: past the pose blend (HandModel.SETTLE_TIME), the lean gone.
		site.aim_glove(px, 1.0 / 60.0)


## The desk camera's turn in the main world (the desk hand's own frame is the world's).
func _desk_camera_basis() -> Basis:
	var state := (load("res://worlds/MainStoryWorld.tscn") as PackedScene).get_state()
	for n in state.get_node_count():
		if state.get_node_name(n) == &"Camera3D" and state.get_node_path(n, true) == ^".":
			for p in state.get_node_property_count(n):
				if state.get_node_property_name(n, p) == &"transform":
					return (state.get_node_property_value(n, p) as Transform3D).basis
	return Basis()


func test_the_sites_glove_faces_its_camera_the_way_the_desk_hand_faces_the_desk_camera() -> void:
	var kept := SaveManager.save
	var site := _watched_site(_save(["rocket_engine"]))
	var camera := site.get_viewport().get_camera_3d()
	var seen := camera.global_basis.orthonormalized().inverse() * (site.get_node("HandRig") as Node3D).global_basis
	var desk := _desk_camera_basis().orthonormalized().inverse()
	for axis in 3:
		assert_vector(seen[axis]).is_equal_approx(desk[axis], Vector3.ONE * 0.01)
	SaveManager.save = kept


func test_pointed_at_the_turf_near_the_camera_the_glove_comes_nearer_on_the_ray_and_never_sinks_into_it() -> void:
	var kept := SaveManager.save
	var site := await _seen_site(_save(["rocket_engine"]))
	var camera := site.get_viewport().get_camera_3d()
	var size := Vector2(site.get_viewport().size)
	var depth := camera.global_position.distance_to(site.global_position) - RocketSite.HOVER_FRONT
	for x: float in [0.02, 0.5, 0.98]:
		var px := size * Vector2(x, 0.99)
		_aim(site, px)
		assert_float(site.turf_sink(site.glove_bottom())).is_less_equal(0.01)  # On the turf (FLOOR_CLEAR over it), not in it.
		assert_float(camera.global_position.distance_to(_tip(site))).is_less(depth - 1.0)  # Pulled in toward the camera...
		assert_vector(camera.unproject_position(_tip(site))).is_equal_approx(px, Vector2.ONE)  # ...along the ray: still on the cursor.
	SaveManager.save = kept


func test_everywhere_on_the_lens_the_empty_glove_keeps_its_tip_on_the_cursor_out_of_the_turf_and_in_front_of_what_it_points_at() -> void:
	var kept := SaveManager.save
	var site := await _seen_site(_save(RocketSite.PARTS))
	var camera := site.get_viewport().get_camera_3d()
	var size := Vector2(site.get_viewport().size)
	for gx in 9:
		for gy in 7:
			var px := (size * Vector2(gx / 8.0, gy / 6.0)).clamp(Vector2.ONE, size - Vector2.ONE)
			_aim(site, px)
			var tip := _tip(site)
			var spot := "at %s" % px
			assert_vector(camera.unproject_position(tip)).override_failure_message(spot).is_equal_approx(px, Vector2.ONE)
			assert_float(site.turf_sink(site.glove_bottom())).override_failure_message(spot).is_less_equal(0.01)
			var solid := site.solid_distance(camera.project_ray_origin(px), camera.project_ray_normal(px))
			assert_float(camera.global_position.distance_to(tip)).override_failure_message(spot).is_less(solid)
	SaveManager.save = kept


func test_over_a_part_it_can_take_the_glove_opens_and_over_the_to_desk_sign_it_points() -> void:
	var kept := SaveManager.save
	var site := await _seen_site(_save(["rocket_engine"]))
	var camera := site.get_viewport().get_camera_3d()
	var hand := site.get_node("HandRig/Hand") as HandModel
	_aim(site, camera.unproject_position((site.get_node("Parts/Engine") as Node3D).to_global(Vector3(0, 0.5, 0))))
	assert_int(hand.pose).is_equal(HandModel.Pose.OPEN)
	_aim(site, camera.unproject_position((site.get_node("DeskSign") as Node3D).to_global(Vector3(0.1, 0.6, 0))))
	assert_int(hand.pose).is_equal(HandModel.Pose.POINT)
	SaveManager.save = kept


func test_over_the_launch_post_the_fingertip_snaps_onto_the_red_button_and_stays_down_through_the_press() -> void:
	var kept := SaveManager.save
	var site := await _seen_site(_save(RocketSite.PARTS + [UpgradeDesk.LAUNCH_CARD], RocketSite.PARTS))
	site.countdown_step = 5.0  # No launch inside the test.
	var camera := site.get_viewport().get_camera_3d()
	var button := site.get_node("Console/CapRest/Cap/Press") as Node3D
	var hand := site.get_node("HandRig/Hand") as HandModel
	_aim(site, camera.unproject_position((site.get_node("Console") as Node3D).to_global(Vector3(-0.3, 0.5, 0.4))))
	assert_int(hand.pose).is_equal(HandModel.Pose.POINT)
	assert_float(_tip(site).distance_to(button.global_position)).is_less(0.15)  # On the button, tapping just over it.
	site.press()
	_aim(site, Vector2(5, 5))  # Even with the mouse gone and the post no longer live.
	assert_float(_tip(site).distance_to(button.global_position)).is_less(0.05)  # Down on it with the cap.
	SaveManager.save = kept


func test_the_to_desk_sign_is_under_the_mouse_where_it_stands_and_its_lettering_fits_in_every_language() -> void:
	var kept := SaveManager.save
	var site := await _seen_site(_save(["rocket_engine"]))
	var camera := site.get_viewport().get_camera_3d()
	var desk_sign := site.get_node("DeskSign") as Node3D
	assert_object(site._pick(camera.unproject_position(desk_sign.to_global(Vector3(0.1, 0.6, 0))))).is_same(desk_sign)
	assert_str((desk_sign.get_node("Interactable") as Interactable).tooltip).is_equal("TO DESK")
	var label := desk_sign.get_node("Plate/Text") as FitLabel3D
	var was := TranslationServer.get_locale()
	for locale in GameLocales.all():
		TranslationServer.set_locale(locale)
		var text := LaunchSite.sign_text_size(label)
		assert_float(text.x).override_failure_message("%s width %.2f" % [locale, text.x]).is_less_equal(label.box + 0.005)
		assert_float(text.y).override_failure_message("%s height %.2f" % [locale, text.y]).is_less_equal(LaunchSite.SIGN_TEXT.y)
	TranslationServer.set_locale(was)
	SaveManager.save = kept


func test_the_to_desk_sign_slides_its_arrow_toward_the_desk_while_the_mouse_is_on_it_and_stays_planted() -> void:
	var kept := SaveManager.save
	var site := await _seen_site(_save(["rocket_engine"]))
	var camera := site.get_viewport().get_camera_3d()
	var plate := site.get_node("DeskSign/Plate") as Node3D
	var arrow := site.get_node("DeskSign/Plate/Arrow") as Node3D
	var hover := site.get_node("DeskSign/Hover") as AnimationPlayer  # The motion lives in the scene.
	var rest := plate.position
	var arrow_rest := arrow.position
	_aim(site, camera.unproject_position((site.get_node("DeskSign") as Node3D).to_global(Vector3(0.1, 0.6, 0))))
	hover.advance(1.0)
	assert_vector(plate.position).is_equal_approx(rest, Vector3.ONE * 0.001)  # The posts never leave the turf.
	assert_float(arrow.position.x).is_less(arrow_rest.x)  # The arrow points left, toward the desk.
	_aim(site, Vector2(5, 5))  # The mouse leaves it: the arrow settles back.
	hover.advance(1.0)
	assert_vector(arrow.position).is_equal_approx(arrow_rest, Vector3.ONE * 0.001)
	SaveManager.save = kept


func test_the_mouse_coming_onto_the_to_desk_sign_ticks_once_like_the_desk_buttons() -> void:
	var kept := SaveManager.save
	var site := await _seen_site(_save(["rocket_engine"]))
	var camera := site.get_viewport().get_camera_3d()
	var tick := site.get_node("SignTick") as AudioStreamPlayer
	assert_str(String(tick.bus)).is_equal("SfxSpace")
	var ticks := [0]
	tick.finished.connect(func() -> void: ticks[0] += 1)  # A tick is short: count the ones that ran out, not the ones still playing.
	var on_sign := camera.unproject_position((site.get_node("DeskSign") as Node3D).to_global(Vector3(0.1, 0.6, 0)))
	_aim(site, on_sign)
	_aim(site, on_sign)  # Resting on it: no second tick.
	await get_tree().create_timer(1.0).timeout
	assert_int(ticks[0]).is_equal(1)
	SaveManager.save = kept


func test_clicking_the_to_desk_sign_clacks_like_the_desk_button_and_asks_for_the_desk() -> void:
	var kept := SaveManager.save
	var site := await _seen_site(_save(["rocket_engine"]))
	var camera := site.get_viewport().get_camera_3d()
	var asked := [0]
	site.to_desk.connect(func() -> void: asked[0] += 1)
	var clacks := [0]
	(site.get_node("Press") as AudioStreamPlayer).finished.connect(func() -> void: clacks[0] += 1)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = camera.unproject_position((site.get_node("DeskSign") as Node3D).to_global(Vector3(0.1, 0.6, 0)))
	site._unhandled_input(click)
	assert_int(asked[0]).is_equal(1)
	await get_tree().create_timer(1.5).timeout
	assert_int(clacks[0]).is_equal(1)
	SaveManager.save = kept
