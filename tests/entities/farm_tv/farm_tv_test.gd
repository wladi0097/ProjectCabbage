extends GdUnitTestSuite

var desk := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-61.0)), Vector3(0.25, 3.2, 1.6))
var screen := Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(-3.75, 1.08, 0.1))
var tv := FarmTv.tv_view(screen)


func test_the_remote_arrives_with_the_family_farm_card() -> void:
	var save := SaveGame.new()
	assert_bool(FarmTv.bought(save)).is_false()
	save.stamped.append("family_farm")
	assert_bool(FarmTv.bought(save)).is_true()


func test_in_the_demo_the_remote_never_comes_even_with_the_farm_stamped_or_loaded() -> void:
	var save := SaveGame.new()
	save.stamped.append("family_farm")
	var real := SaveManager.save
	SaveManager.save = save
	ProjectSettings.set_setting("game/demo", true)
	var bought := FarmTv.bought(save)
	var camera := Camera3D.new()
	add_child(auto_free(camera))
	camera.make_current()
	var tv_set: FarmTv = auto_free(load("res://entities/farm_tv/farm_tv.tscn").instantiate())
	add_child(tv_set)
	tv_set._process(0.1)
	var remote := (tv_set.get_node("Remote") as Node3D).visible
	ProjectSettings.set_setting("game/demo", false)
	SaveManager.save = real
	assert_bool(bought).is_false()
	assert_bool(remote).override_failure_message("a loaded demo save past the farm shows no remote").is_false()


func test_the_tv_view_looks_at_the_glass_nearly_from_the_front_left_of_the_desk() -> void:
	assert_float(-tv.basis.z.y).is_between(-0.25, -0.1)
	assert_float(tv.origin.x).is_less(desk.origin.x)


func test_the_set_fills_most_of_the_views_width_without_the_glass_overfilling_its_height() -> void:
	var half_tan := tan(deg_to_rad(FarmTv.DESK_FOV) / 2.0)
	for aspect: float in [16.0 / 9.0, 21.0 / 9.0]:
		var view := FarmTv.tv_view(screen, aspect)
		var depth := (view.origin - screen.origin).dot(view.basis.z)
		var width := FarmTv.CASE_HALF_W / (depth * half_tan * aspect)
		var height := FarmTv.SCREEN_HALF.y / (depth * half_tan)
		assert_float(width).is_less_equal(FarmTv.WIDTH_FILL + 0.001)
		assert_float(height).is_less_equal(FarmTv.FILL + 0.001)
		assert_float(maxf(width / FarmTv.WIDTH_FILL, height / FarmTv.FILL)).is_equal_approx(1.0, 0.001)
		assert_float(width).override_failure_message("aspect %.2f" % aspect).is_greater(0.65)


func test_the_glass_is_at_least_80_percent_of_the_sets_width() -> void:
	assert_float(FarmTv.SCREEN_HALF.x / FarmTv.CASE_HALF_W).is_greater_equal(0.8)


func test_the_pan_runs_from_the_desk_to_the_tv_and_clamps_beyond() -> void:
	assert_bool(FarmTv.view_at(desk, tv, 0.0).is_equal_approx(desk)).is_true()
	assert_bool(FarmTv.view_at(desk, tv, 1.0).is_equal_approx(tv)).is_true()
	assert_bool(FarmTv.view_at(desk, tv, 2.0).is_equal_approx(tv)).is_true()
	assert_bool(FarmTv.view_at(desk, tv, -1.0).is_equal_approx(desk)).is_true()


func test_the_pan_eases_in_and_is_halfway_at_its_middle() -> void:
	var span := tv.origin.x - desk.origin.x
	assert_float(FarmTv.view_at(desk, tv, 0.5).origin.x).is_equal_approx(desk.origin.x + span / 2.0, 0.0001)
	assert_float(absf(FarmTv.view_at(desk, tv, 0.1).origin.x - desk.origin.x)).is_less(0.1 * absf(span))


func test_a_click_on_the_glass_maps_to_its_uv_from_the_top_left() -> void:
	var centre := FarmTv.glass_uv(screen, tv.origin, screen.origin - tv.origin)
	assert_bool(centre.is_equal_approx(Vector2(0.5, 0.5))).is_true()
	var top_left := screen * Vector3(-FarmTv.SCREEN_HALF.x, FarmTv.SCREEN_HALF.y, 0.0)
	assert_bool(FarmTv.glass_uv(screen, tv.origin, top_left - tv.origin).is_equal_approx(Vector2.ZERO)).is_true()


func test_the_tv_view_is_centred_right_of_the_glass_so_the_back_button_shows() -> void:
	assert_float(FarmTv.glass_uv(screen, tv.origin, -tv.basis.z).x).is_greater(0.5)


func test_only_uvs_between_zero_and_one_are_on_the_glass() -> void:
	assert_bool(FarmTv.on_glass(Vector2(0.5, 0.5))).is_true()
	assert_bool(FarmTv.on_glass(Vector2(1.1, 0.5))).is_false()
	assert_bool(FarmTv.on_glass(Vector2(0.5, -0.01))).is_false()


func test_a_ray_along_the_glass_misses_it() -> void:
	assert_vector(FarmTv.glass_uv(screen, tv.origin, tv.basis.x)).is_equal(Vector2(-1, -1))


func test_the_to_desk_key_is_hit_at_its_centre_and_not_from_the_glass_or_the_views_centre() -> void:
	var back := Transform3D(screen.basis, screen * (FarmTv.KEY_CENTRES[FarmTv.KEY_DESK] - FarmTv.SCREEN_CENTRE))
	assert_bool(FarmTv.on_glass(FarmTv.rect_uv(back, FarmTv.KEY_HALF, tv.origin, back.origin - tv.origin))).is_true()
	assert_bool(FarmTv.on_glass(FarmTv.rect_uv(back, FarmTv.KEY_HALF, tv.origin, screen.origin - tv.origin))).is_false()
	assert_bool(FarmTv.on_glass(FarmTv.rect_uv(back, FarmTv.KEY_HALF, tv.origin, -tv.basis.z))).is_false()


func test_the_crt_warp_keeps_the_centre_and_mid_edges_and_pushes_corners_out() -> void:
	assert_bool(FarmTv.screen_pixel(Vector2(0.5, 0.5)).is_equal_approx(FarmTv.SCREEN_PIXELS / 2.0)).is_true()
	assert_bool(FarmTv.screen_pixel(Vector2(1.0, 0.5)).is_equal_approx(Vector2(FarmTv.SCREEN_PIXELS.x, FarmTv.SCREEN_PIXELS.y / 2.0))).is_true()
	assert_float(FarmTv.screen_pixel(Vector2(1.0, 1.0)).x).is_greater(FarmTv.SCREEN_PIXELS.x)


func test_the_view_keys_sit_on_the_narrow_panel_right_of_the_glass() -> void:
	for centre: Vector3 in FarmTv.KEY_CENTRES:
		assert_float(centre.x - FarmTv.KEY_HALF.x).is_greater(FarmTv.SCREEN_CENTRE.x + FarmTv.SCREEN_HALF.x)
	assert_float(FarmTv.KEY_HALF.x).is_less(0.03)


func test_the_tv_lets_the_mouse_through_to_an_open_menu_or_a_boss_report() -> void:
	assert_bool(FarmTv.takes_input(true, false, false)).is_true()
	assert_bool(FarmTv.takes_input(true, false, true)).is_false()
	assert_bool(FarmTv.takes_input(true, true, false)).is_false()
	assert_bool(FarmTv.takes_input(false, false, false)).is_false()


func test_the_back_to_the_desk_hint_hides_while_a_boss_report_is_up() -> void:
	assert_bool(FarmTv.hint_shown(true, false)).is_true()
	assert_bool(FarmTv.hint_shown(true, true)).is_false()
	assert_bool(FarmTv.hint_shown(false, false)).is_false()


func test_the_tv_shows_the_fields_on_channel_one_unless_the_save_says_channel_two() -> void:
	var save := SaveGame.new()
	assert_int(FarmTv.shown_channel(save)).is_equal(1)
	save.farm_channel = 2
	assert_int(FarmTv.shown_channel(save)).is_equal(2)
	save.farm_channel = 7
	assert_int(FarmTv.shown_channel(save)).is_equal(1)


func test_a_ray_at_a_channel_keys_face_hits_it_and_one_at_the_glass_or_the_other_key_misses() -> void:
	for i in 2:
		var key := Transform3D(screen.basis, screen * (FarmTv.CHANNEL_CENTRES[i] - FarmTv.SCREEN_CENTRE))
		var other := screen * (FarmTv.CHANNEL_CENTRES[1 - i] - FarmTv.SCREEN_CENTRE)
		assert_bool(FarmTv.on_glass(FarmTv.rect_uv(key, FarmTv.CHANNEL_HALF, tv.origin, key.origin - tv.origin))).is_true()
		assert_bool(FarmTv.on_glass(FarmTv.rect_uv(key, FarmTv.CHANNEL_HALF, tv.origin, screen.origin - tv.origin))).is_false()
		assert_bool(FarmTv.on_glass(FarmTv.rect_uv(key, FarmTv.CHANNEL_HALF, tv.origin, other - tv.origin))).is_false()


func test_the_channel_keys_sit_at_the_top_of_the_right_panel_above_the_view_keys_inside_the_glass_height() -> void:
	var back_top := FarmTv.KEY_CENTRES[0].y + FarmTv.KEY_HALF.y
	var last_bottom := FarmTv.SCREEN_CENTRE.y + FarmTv.SCREEN_HALF.y  # The TV view frames the glass's height.
	for centre: Vector3 in FarmTv.CHANNEL_CENTRES:
		assert_float(centre.x - FarmTv.CHANNEL_HALF.x).is_greater(FarmTv.SCREEN_CENTRE.x + FarmTv.SCREEN_HALF.x)
		assert_float(centre.y + FarmTv.CHANNEL_HALF.y).is_less_equal(last_bottom)
		last_bottom = centre.y - FarmTv.CHANNEL_HALF.y
	assert_float(last_bottom).is_greater(back_top)


func test_the_channel_keys_are_built_like_the_view_keys_on_the_same_column() -> void:
	for centre: Vector3 in FarmTv.CHANNEL_CENTRES:
		assert_float(centre.x).is_equal_approx(FarmTv.KEY_CENTRES[0].x, 0.0001)
	assert_float(FarmTv.CHANNEL_HALF.x).is_equal_approx(FarmTv.KEY_HALF.x, 0.002)


func test_the_power_lamp_is_lit_only_while_the_camera_is_at_the_tv() -> void:
	# The set's power runs 0 on the desk to 1 at the TV (it fades with the pan, never blinks).
	assert_float(FarmTv.lamp_glow(0.0)).is_equal(0.0)
	assert_float(FarmTv.lamp_glow(1.0)).is_greater(1.0)
	assert_float(FarmTv.lamp_glow(0.5)).is_between(FarmTv.lamp_glow(0.0), FarmTv.lamp_glow(1.0))
	assert_float(FarmTv.lamp_glow(-1.0)).is_equal(0.0)


func test_the_channel_showing_lights_its_key_only_while_the_set_is_on_and_a_hovered_key_always_lights() -> void:
	assert_float(FarmTv.key_glow(1, 0.0)).is_equal(0.0)
	assert_float(FarmTv.key_glow(1, 1.0)).is_greater(0.0)
	assert_float(FarmTv.key_glow(0, 1.0)).is_equal(0.0)
	assert_float(FarmTv.key_glow(2, 1.0)).is_greater(FarmTv.key_glow(1, 1.0))


func test_the_channel_showing_glows_clearly_and_hovered_clearly_brighter() -> void:
	assert_float(FarmTv.key_glow(1, 1.0)).is_greater_equal(1.0)
	assert_float(FarmTv.key_glow(2, 1.0)).is_greater_equal(FarmTv.key_glow(1, 1.0) * 2.0)


func test_the_channel_keys_glow_a_pale_phosphor_green() -> void:
	var set_scene: FarmTv = auto_free(load("res://entities/farm_tv/farm_tv.tscn").instantiate())
	for key in ["Corner/Tv/Channel1", "Corner/Tv/Channel2"]:
		var glow: Color = (set_scene.get_node(key).material_override as StandardMaterial3D).emission
		assert_float(glow.g).is_greater(glow.r + 0.15)
		assert_float(glow.s).is_less(0.5)  # Desaturated: the cabbage stays the one saturated green.


func test_the_cursor_points_on_back_and_the_keys_follows_the_screen_on_the_glass_and_is_the_arrow_elsewhere() -> void:
	assert_int(FarmTv.tv_cursor(true, false, Input.CURSOR_ARROW)).is_equal(Input.CURSOR_POINTING_HAND)
	assert_int(FarmTv.tv_cursor(false, true, Input.CURSOR_DRAG)).is_equal(Input.CURSOR_DRAG)
	assert_int(FarmTv.tv_cursor(false, false, Input.CURSOR_DRAG)).is_equal(Input.CURSOR_ARROW)


func test_every_screen_cursor_has_a_glove_image() -> void:
	for shape: Input.CursorShape in [FarmScreen.POINT, FarmScreen.OPEN_HAND, FarmScreen.GRAB]:
		assert_bool(FarmTv.CURSORS.has(shape)).is_true()
		assert_object(FarmTv.CURSORS[shape][0]).is_not_null()


## Like the desk's 3D hand: the bottom of each glove is a black sleeve, a light cuff line above it,
## and the hotspot stays on the glove itself.
func test_every_glove_cursor_wears_a_black_sleeve_under_a_light_cuff() -> void:
	for shape: Input.CursorShape in FarmTv.CURSORS:
		var image: Image = (FarmTv.CURSORS[shape][0] as Texture2D).get_image()
		var bottom := image.get_height() - 1
		while bottom > 0 and image.get_pixel(16, bottom).a == 0.0:
			bottom -= 1
		assert_float(image.get_pixel(16, bottom).get_luminance()).override_failure_message("no black sleeve").is_less(0.15)
		var y := bottom
		while y > 0 and image.get_pixel(16, y).get_luminance() < 0.15:
			y -= 1
		assert_int(bottom - y).override_failure_message("sleeve too thin").is_greater_equal(4)
		assert_float(image.get_pixel(16, y).get_luminance()).override_failure_message("no light cuff").is_greater(0.8)
		var hot: Vector2 = FarmTv.CURSORS[shape][1]
		assert_float(hot.y).is_less(y)
		assert_int(maxi(image.get_width(), image.get_height())).is_less_equal(256)


func test_on_the_tv_table_the_glove_cursor_is_not_used_over_the_farm_tree() -> void:
	var tree: UpgradeTree = auto_free(preload("res://entities/components/upgrade_tree/upgrade_tree.tscn").instantiate())
	assert_bool(FarmTv.gloves_wanted(true, tree)).is_false()
	assert_bool(FarmTv.gloves_wanted(true, null)).is_true()
	assert_bool(FarmTv.gloves_wanted(false, null)).is_false()


## Every cursor the TV view can show (tv_cursor: the arrow beside the set, the pointer on its keys, the
## screen's own shapes on the glass) is one of the TV's pixel gloves, never the system's (off the trees).
func test_the_tv_table_uses_the_tvs_own_cursor_icons() -> void:
	var shapes: Array[Input.CursorShape] = [FarmTv.tv_cursor(true, false, Input.CURSOR_ARROW),
			FarmTv.tv_cursor(false, false, Input.CURSOR_ARROW), FarmScreen.POINT, FarmScreen.OPEN_HAND, FarmScreen.GRAB]
	for shape in shapes:
		assert_bool(FarmTv.CURSORS.has(shape)).override_failure_message("shape %d has no glove" % shape).is_true()
		assert_str((FarmTv.CURSORS[shape][0] as Texture2D).resource_path).starts_with("res://assets/sprites/cursors/")


func test_the_pull_tab_only_returns_once_the_camera_is_back_at_the_desk() -> void:
	assert_bool(FarmTv.away_at(true, 0.0)).is_true()  # Leaving for the TV: gone at once.
	assert_bool(FarmTv.away_at(true, 1.0)).is_true()
	assert_bool(FarmTv.away_at(false, 0.4)).is_true()  # Panning back: still gone.
	assert_bool(FarmTv.away_at(false, 0.0)).is_false()  # Home.


func test_the_power_lamp_is_dark_with_the_set_off_and_lit_once_it_is_on() -> void:
	var set_scene: FarmTv = auto_free(load("res://entities/farm_tv/farm_tv.tscn").instantiate())
	var led: StandardMaterial3D = set_scene.get_node("Corner/Tv/Led").material_override
	assert_float(led.emission_energy_multiplier).is_equal(0.0)
	assert_bool(led.emission_enabled).is_true()


func test_the_view_keys_sit_at_the_foot_of_the_panel_inside_the_glass_height() -> void:
	assert_float(FarmTv.KEY_CENTRES[-1].y - FarmTv.KEY_HALF.y).is_greater_equal(FarmTv.SCREEN_CENTRE.y - FarmTv.SCREEN_HALF.y)
	assert_float(FarmTv.KEY_CENTRES[0].y).is_less(FarmTv.SCREEN_CENTRE.y)


func test_only_the_back_button_takes_the_camera_back_to_the_desk() -> void:
	assert_bool(FarmTv.leaves_tv(true)).is_true()
	assert_bool(FarmTv.leaves_tv(false)).is_false()


func test_switching_channels_takes_only_a_short_burst_of_static() -> void:
	assert_float(FarmTv.STATIC_TIME).is_less_equal(0.15)


func test_a_scene_reload_starts_with_the_camera_at_the_desk_not_the_tv() -> void:
	FarmTv.away = true  # Static: it outlives reload_current_scene (a reset or a debug start).
	var camera := Camera3D.new()
	add_child(auto_free(camera))
	camera.make_current()
	add_child(auto_free(load("res://entities/farm_tv/farm_tv.tscn").instantiate()))
	assert_bool(FarmTv.away).is_false()


func test_the_tvs_keys_led_and_glass_keep_their_materials_when_the_editor_saves_the_scene_again() -> void:
	var scene := preload("res://entities/farm_tv/farm_tv.tscn").instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	var resaved := PackedScene.new()
	assert_int(resaved.pack(scene)).is_equal(OK)  # What the editor writes on a save.
	scene.free()
	var farm_tv: Node = auto_free(resaved.instantiate())
	for part in ["BackArrow", "Led", "Screen", "Channel1", "Channel2"]:
		assert_object((farm_tv.get_node("Corner/Tv/" + part) as GeometryInstance3D).material_override) \
				.override_failure_message("%s lost its material" % part).is_not_null()


func test_the_screen_is_only_rendered_while_the_camera_is_off_the_desk() -> void:
	var camera := Camera3D.new()
	add_child(auto_free(camera))
	camera.make_current()
	var farm_tv: FarmTv = auto_free(load("res://entities/farm_tv/farm_tv.tscn").instantiate())
	add_child(farm_tv)
	farm_tv._process(0.0)
	assert_int(farm_tv.screen_viewport().render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)
	farm_tv._set_view(0.05)  # The pan to the TV has only just begun.
	farm_tv._process(0.0)
	assert_int(farm_tv.screen_viewport().render_target_update_mode).is_equal(SubViewport.UPDATE_ALWAYS)
	farm_tv._set_view(0.0)  # Back at the desk.
	farm_tv._process(0.0)
	assert_int(farm_tv.screen_viewport().render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)



func _tv_at_desk() -> FarmTv:
	var camera := Camera3D.new()
	add_child(auto_free(camera))
	camera.make_current()
	var farm_tv: FarmTv = auto_free(load("res://entities/farm_tv/farm_tv.tscn").instantiate())
	add_child(farm_tv)
	return farm_tv


func test_at_the_desk_a_pointing_hand_is_the_systems_hand_not_the_pixel_glove() -> void:
	FarmTv.gloves = true  # Static: a stale glove from before a reload must not survive it.
	var farm_tv := _tv_at_desk()
	farm_tv._process(0.0)
	assert_bool(FarmTv.gloves).is_false()


func test_in_the_farm_tv_view_the_pixel_glove_is_the_cursor() -> void:
	var farm_tv := _tv_at_desk()
	farm_tv._pan(true)
	farm_tv._process(0.0)
	assert_bool(FarmTv.gloves).is_true()
	farm_tv.queue_free()
	await await_idle_frame()
	assert_bool(FarmTv.gloves).is_false()  # Leaving the scene (reload, quit) gives the system's back.


func test_leaving_the_tv_view_gives_the_normal_cursors_back() -> void:
	var farm_tv := _tv_at_desk()
	farm_tv._pan(true)
	farm_tv._process(0.0)
	farm_tv._pan(false)
	farm_tv._process(0.0)
	assert_bool(FarmTv.gloves).is_false()


func test_a_menu_open_over_the_tv_shows_the_normal_cursors() -> void:
	var farm_tv := _tv_at_desk()
	farm_tv._pan(true)
	var menu: Control = auto_free(Control.new())
	menu.add_to_group(&"blocks_hand")
	add_child(menu)
	farm_tv._process(0.0)
	assert_bool(FarmTv.gloves).is_false()
	menu.hide()
	farm_tv._process(0.0)
	assert_bool(FarmTv.gloves).is_true()
	farm_tv._pan(false)
	farm_tv._process(0.0)

## A farm TV and the map table wired to each other (as in MainStoryWorld), in a chapter 3 save,
## with the desk camera; the save before is put back by the caller (after_shortcut).
var _saved: SaveGame


func _tv_and_map(shortcut: bool) -> Array:
	_saved = SaveManager.save
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["family_farm", "consolidation"])
	if shortcut:
		save.stamped.append(MapTable.SHORTCUT_CARD)
	SaveManager.save = save
	FarmTv.away = false
	var camera := Camera3D.new()
	camera.transform = desk
	add_child(auto_free(camera))
	camera.make_current()
	var set_scene: FarmTv = auto_free(load("res://entities/farm_tv/farm_tv.tscn").instantiate())
	add_child(set_scene)
	var map: MapTable = auto_free(load("res://entities/map_table/map_table.tscn").instantiate())
	add_child(map)
	set_scene.map = map
	map.farm_tv = set_scene
	set_scene._process(0.0)
	return [set_scene, map, camera]


func after_test() -> void:
	if _saved != null:
		SaveManager.save = _saved
		_saved = null
	FarmTv.away = false


func _hits(frame: Transform3D, half: Vector2) -> bool:
	return FarmTv.on_glass(FarmTv.rect_uv(frame, half, frame.origin + frame.basis.z, -frame.basis.z))


func test_to_map_stands_blank_in_its_place_until_the_farm_shortcut_card_is_stamped() -> void:
	var plain: FarmTv = _tv_and_map(false)[0]
	assert_bool(plain.map_shown()).is_false()
	assert_bool(plain.get_node("Corner/Tv/Split/Plate").is_visible_in_tree()).is_true()  # The blank key stands.
	assert_bool(plain.get_node("Corner/Tv/Split/MapStencil").is_visible_in_tree()).is_false()
	assert_bool(plain.get_node("Corner/Tv/Split/MapArrow").is_visible_in_tree()).is_false()
	assert_str(plain.key_view(FarmTv.KEY_MAP)).is_equal("")
	SaveManager.save.stamped.append(MapTable.SHORTCUT_CARD)
	plain._process(0.0)
	assert_bool(plain.map_shown()).is_true()
	assert_bool(plain.get_node("Corner/Tv/Split/MapStencil").is_visible_in_tree()).is_true()
	assert_bool(plain.get_node("Corner/Tv/Split/MapArrow").is_visible_in_tree()).is_true()
	assert_str((plain.get_node("Corner/Tv/Stencil") as Label3D).text).is_equal("TO DESK")
	assert_str((plain.get_node("Corner/Tv/Split/MapStencil") as Label3D).text).is_equal("TO MAP")


func test_each_view_key_is_hit_on_its_own_face_and_not_on_a_neighbours() -> void:
	var tv_set: FarmTv = _tv_and_map(true)[0]
	for key in FarmTv.KEY_CENTRES.size():
		var face := tv_set.key_frame(key)
		assert_bool(_hits(face, FarmTv.KEY_HALF)).is_true()
		for other in FarmTv.KEY_CENTRES.size():
			if other != key:
				var at := tv_set.key_frame(other)
				assert_bool(FarmTv.on_glass(FarmTv.rect_uv(face, FarmTv.KEY_HALF, at.origin + at.basis.z, -at.basis.z))).is_false()


func test_a_blank_key_is_not_pressable() -> void:
	var tv_set: FarmTv = _tv_and_map(false)[0]
	var face := tv_set.key_frame(FarmTv.KEY_MAP)
	assert_bool(tv_set._on_key(FarmTv.KEY_MAP, face.origin + face.basis.z, -face.basis.z)).is_false()
	assert_bool(tv_set._on_key(FarmTv.KEY_DESK, face.origin + face.basis.z, -face.basis.z)).is_false()
	var desk_face := tv_set.key_frame(FarmTv.KEY_DESK)
	assert_bool(tv_set._on_key(FarmTv.KEY_DESK, desk_face.origin + desk_face.basis.z, -desk_face.basis.z)).is_true()


## The view keys' parts top to bottom: [rim, plate, arrow, stencil].
func _key_parts(tv_set: Node) -> Array:
	return [
		[tv_set.get_node("Corner/Tv/Desk/Rim"), tv_set.get_node("Corner/Tv/Desk/Plate"), tv_set.get_node("Corner/Tv/BackArrow"), tv_set.get_node("Corner/Tv/Stencil")],
		[tv_set.get_node("Corner/Tv/Split/Rim"), tv_set.get_node("Corner/Tv/Split/Plate"), tv_set.get_node("Corner/Tv/Split/MapArrow"), tv_set.get_node("Corner/Tv/Split/MapStencil")],
		[tv_set.get_node("Corner/Tv/Space/Rim"), tv_set.get_node("Corner/Tv/Space/Plate"), tv_set.get_node("Corner/Tv/Space/Arrow"), tv_set.get_node("Corner/Tv/Space/Stencil")],
	]


func test_the_three_view_keys_share_one_size_and_style_each_stencil_over_its_arrow_on_its_plate() -> void:
	var tv_set: FarmTv = auto_free(load("res://entities/farm_tv/farm_tv.tscn").instantiate())
	var parts := _key_parts(tv_set)
	var first: Array = parts[0]
	var rim_size := ((first[0] as MeshInstance3D).mesh as BoxMesh).size
	var plate_size := ((first[1] as MeshInstance3D).mesh as BoxMesh).size
	assert_vector(Vector2(rim_size.x, rim_size.y)).is_equal_approx(Vector2(plate_size.x, plate_size.y) + Vector2(0.008, 0.008), Vector2(0.0001, 0.0001))
	assert_vector(FarmTv.KEY_HALF).is_equal_approx(Vector2(rim_size.x, rim_size.y) / 2.0, Vector2(0.0011, 0.0011))  # The click target is the key.
	var arrow_size := (first[2] as MeshInstance3D).get_aabb().size
	for i in parts.size():
		var key: Array = parts[i]
		var centre := FarmTv.KEY_CENTRES[i]
		for part: MeshInstance3D in [key[0], key[1]]:
			assert_vector(Vector2(part.position.x, part.position.y)).is_equal_approx(Vector2(centre.x, centre.y), Vector2(0.0001, 0.0001))
		assert_object((key[0] as MeshInstance3D).mesh).is_same((first[0] as MeshInstance3D).mesh)
		assert_object((key[1] as MeshInstance3D).mesh).is_same((first[1] as MeshInstance3D).mesh)
		var arrow: MeshInstance3D = key[2]
		var box := arrow.get_aabb()
		box.position += arrow.position
		assert_vector(box.size).is_equal_approx(arrow_size, Vector3.ONE * 0.0001)  # The same arrow...
		assert_float(box.get_center().y - centre.y).is_equal_approx(-0.0065, 0.0005)  # ...in the same place on each key,
		var stencil: Label3D = key[3]
		assert_float(box.end.y).is_less(stencil.position.y - 0.003)  # under its stencil...
		assert_float(stencil.position.y - centre.y).is_equal_approx(0.012, 0.0005)
		assert_float(stencil.position.y).is_less(centre.y + FarmTv.KEY_HALF.y - 0.005)  # ...both on the key.
		assert_float(box.position.y).is_greater(centre.y - FarmTv.KEY_HALF.y)
		assert_int(stencil.font_size).is_equal((first[3] as Label3D).font_size)
		assert_float(stencil.pixel_size).is_equal((first[3] as Label3D).pixel_size)


func test_the_view_keys_form_one_evenly_spaced_framed_block_under_ch_2() -> void:
	var step := FarmTv.KEY_CENTRES[0].y - FarmTv.KEY_CENTRES[1].y
	assert_float(step).is_greater(FarmTv.KEY_HALF.y * 2.0)  # They never touch...
	for i in FarmTv.KEY_CENTRES.size() - 1:
		assert_float(FarmTv.KEY_CENTRES[i].y - FarmTv.KEY_CENTRES[i + 1].y).is_equal_approx(step, 0.0001)  # ...and are evenly spaced
		assert_float(FarmTv.KEY_CENTRES[i + 1].x).is_equal(FarmTv.KEY_CENTRES[0].x)  # on one column.
	assert_float(FarmTv.KEY_CENTRES[0].y + FarmTv.KEY_HALF.y).is_less(FarmTv.CHANNEL_CENTRES[1].y - FarmTv.CHANNEL_HALF.y)
	# One frame round the block: its surround and well take in every key, centred on the column.
	var tv_set: FarmTv = auto_free(load("res://entities/farm_tv/farm_tv.tscn").instantiate())
	var middle := (FarmTv.KEY_CENTRES[0] + FarmTv.KEY_CENTRES[-1]) / 2.0
	var block := Vector2(FarmTv.KEY_HALF.x, FarmTv.KEY_CENTRES[0].y - middle.y + FarmTv.KEY_HALF.y)
	var surround: MeshInstance3D = tv_set.get_node("Corner/Tv/Frame/Surround")
	var well: MeshInstance3D = tv_set.get_node("Corner/Tv/Frame/Well")
	var surround_half := Vector2((surround.mesh as BoxMesh).size.x, (surround.mesh as BoxMesh).size.y) / 2.0
	var well_half := Vector2((well.mesh as BoxMesh).size.x, (well.mesh as BoxMesh).size.y) / 2.0
	for part: MeshInstance3D in [surround, well]:
		assert_vector(Vector2(part.position.x, part.position.y)).is_equal_approx(Vector2(middle.x, middle.y), Vector2(0.0001, 0.0001))
	assert_bool(well_half.x > block.x and well_half.y > block.y).is_true()
	assert_bool(surround_half.x > well_half.x and surround_half.y > well_half.y).is_true()
	assert_float(middle.y + surround_half.y).is_less(FarmTv.CHANNEL_CENTRES[1].y - FarmTv.CHANNEL_HALF.y)


## The farm TV, the map and the camera with the camera at the TV.
func _at_tv(shortcut: bool) -> Array:
	var both := _tv_and_map(shortcut)
	var tv_set: FarmTv = both[0]
	tv_set._pan(true)
	tv_set._tween.custom_step(10.0)
	return both


func _esc() -> InputEventAction:
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	return esc


func test_the_shortcut_to_the_map_dips_to_dark_instead_of_flying_across_the_room() -> void:
	var both := _at_tv(true)
	var tv_set: FarmTv = both[0]
	var map: MapTable = both[1]
	var camera: Camera3D = both[2]
	var dark: ColorRect = tv_set.get_node("Dip/Dark")
	var at_tv := camera.transform
	assert_float(dark.color.a).is_equal(0.0)
	tv_set.to_map()
	tv_set._dip_tween.custom_step(FarmTv.DIP_OUT * 0.5)
	# Going dark, and the camera has not moved at all.
	assert_float(dark.color.a).is_between(0.2, 0.8)
	assert_bool(camera.transform.is_equal_approx(at_tv)).is_true()
	tv_set._dip_tween.custom_step(FarmTv.DIP_OUT * 0.5 + 0.001)
	# Dark: the camera has cut to the last small stretch of the desk's own glide to the map.
	assert_float(dark.color.a).is_greater(0.95)
	var map_view: Transform3D = map.get_node("View").global_transform
	assert_bool(camera.transform.is_equal_approx(FarmTv.view_at(desk, map_view, FarmTv.SETTLE_FROM))).is_true()
	assert_float(camera.transform.origin.distance_to(map_view.origin)).is_less(0.25)


func test_the_shortcut_ends_at_the_map_view_with_the_set_off_and_home_from_there_as_ever() -> void:
	var both := _at_tv(true)
	var tv_set: FarmTv = both[0]
	var map: MapTable = both[1]
	var camera: Camera3D = both[2]
	tv_set.to_map()
	tv_set._dip_tween.custom_step(10.0)
	map._pan_tween.custom_step(10.0)
	assert_bool(camera.transform.is_equal_approx(map.get_node("View").global_transform)).is_true()
	assert_float((tv_set.get_node("Dip/Dark") as ColorRect).color.a).is_equal(0.0)
	assert_bool(tv_set.dipping()).is_false()
	assert_float(tv_set._power).is_equal(0.0)
	assert_float(tv_set._view).is_equal(0.0)
	assert_bool(map.is_away()).is_true()
	assert_bool(FarmTv.away).is_true()
	map.back_to_desk()
	map._pan_tween.custom_step(10.0)
	assert_bool(camera.transform.is_equal_approx(desk)).is_true()
	assert_bool(FarmTv.away).is_false()


func test_esc_during_the_shortcut_does_not_jump_the_camera() -> void:
	var both := _at_tv(true)
	var tv_set: FarmTv = both[0]
	var map: MapTable = both[1]
	var camera: Camera3D = both[2]
	var at_tv := camera.transform
	tv_set.to_map()
	tv_set._dip_tween.custom_step(FarmTv.DIP_OUT * 0.5)
	tv_set._input(_esc())  # In the dark: eaten.
	assert_bool(camera.transform.is_equal_approx(at_tv)).is_true()
	tv_set._dip_tween.custom_step(10.0)
	# Esc as the camera settles at the map: home from where it is, on the desk's glide, no jump.
	var settling := camera.transform
	map.back_to_desk()
	map._pan_tween.custom_step(0.02)
	assert_float(camera.transform.origin.distance_to(settling.origin)).is_less(0.1)
	map._pan_tween.custom_step(10.0)
	assert_bool(camera.transform.is_equal_approx(desk)).is_true()
	assert_bool(FarmTv.away).is_false()


func test_to_map_does_nothing_before_the_card() -> void:
	var both := _at_tv(false)
	var tv_set: FarmTv = both[0]
	tv_set.to_map()
	assert_bool(tv_set.dipping()).is_false()
	assert_bool((both[1] as MapTable).is_away()).is_false()
	assert_bool(FarmTv.away).is_true()  # Still at the TV.


## A farm TV with a telescope wired to it (as in MainStoryWorld), the camera at the set; its card stamped if `stamped`.
func _tv_and_telescope(stamped: bool) -> FarmTv:
	_saved = SaveManager.save
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["family_farm"])
	if stamped:
		save.stamped.append(Telescope.CARD)
	SaveManager.save = save
	FarmTv.away = false
	var camera := Camera3D.new()
	camera.transform = desk
	add_child(auto_free(camera))
	camera.make_current()
	var scope: Telescope = auto_free(load("res://entities/telescope/telescope.tscn").instantiate())
	add_child(scope)
	var set_scene: FarmTv = auto_free(load("res://entities/farm_tv/farm_tv.tscn").instantiate())
	set_scene.telescope = scope
	add_child(set_scene)
	set_scene._process(0.0)
	return set_scene


func test_to_space_comes_onto_its_blank_key_with_the_telescope_without_buying_anything() -> void:
	var set_scene := _tv_and_telescope(false)
	assert_bool(set_scene.get_node("Corner/Tv/Space/Plate").is_visible_in_tree()).is_true()  # The blank key stands.
	assert_bool(set_scene.get_node("Corner/Tv/Space/Stencil").is_visible_in_tree()).is_false()
	assert_bool(set_scene.get_node("Corner/Tv/Space/Arrow").is_visible_in_tree()).is_false()
	var coins := SaveManager.save.coins
	SaveManager.save.stamped.append(Telescope.CARD)  # The telescope's card, nothing else.
	set_scene._process(0.0)
	assert_bool(set_scene.get_node("Corner/Tv/Space/Stencil").is_visible_in_tree()).is_true()
	assert_bool(set_scene.get_node("Corner/Tv/Space/Arrow").is_visible_in_tree()).is_true()
	assert_bool(set_scene.get_node("Corner/Tv/Led").visible).is_true()  # The power lamp stays, under the panel.
	assert_str((set_scene.get_node("Corner/Tv/Stencil") as Label3D).text).is_equal("TO DESK")
	assert_str((set_scene.get_node("Corner/Tv/Space/Stencil") as Label3D).text).is_equal("TO SPACE")
	assert_int(SaveManager.save.coins).is_equal(coins)


func test_pressing_to_space_on_the_set_opens_the_telescopes_view_with_the_camera_home_at_the_desk() -> void:
	var set_scene := _tv_and_telescope(true)
	set_scene._pan(true)
	set_scene._tween.custom_step(10.0)
	var key := set_scene.view_frame(FarmTv.VIEW_SPACE)
	var camera := get_viewport().get_camera_3d()
	var at := camera.unproject_position(key.origin)
	var click := InputEventMouseButton.new()
	click.position = at
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	set_scene._input(click)
	assert_bool(set_scene.dipping()).is_true()
	set_scene._dip_tween.custom_step(10.0)
	assert_bool(set_scene.telescope.is_looking()).is_true()
	assert_bool(FarmTv.away).is_false()


func test_hovering_the_remote_ticks_once_and_not_again_while_the_hand_stays_on_it() -> void:
	var farm_tv := _tv_at_desk()
	var hit := farm_tv.get_node("Remote/Interactable") as Interactable
	var tick := farm_tv.get_node("DeskHover") as AudioStreamPlayer3D  # On the desk: the desk bus twin.
	(farm_tv.get_node("Remote") as Node3D).visible = true
	Hand._set_hovered(hit)
	assert_bool(tick.playing).is_true()
	tick.stop()
	Hand._set_hovered(hit)  # The hand checks every frame; still on it.
	assert_bool(tick.playing).is_false()
	Hand._set_hovered(null)
	assert_bool(tick.playing).is_false()  # Leaving is silent.


func test_clicking_the_remote_clicks_its_button() -> void:
	var farm_tv := _tv_at_desk()
	var click := farm_tv.get_node("DeskClick") as AudioStreamPlayer3D  # On the desk: the desk bus twin.
	(farm_tv.get_node("Remote/Interactable") as Interactable).grabbed.emit()
	assert_bool(click.playing).is_true()


func test_switching_the_channel_hisses_with_crt_static() -> void:
	_saved = SaveManager.save
	SaveManager.save = SaveGame.new()
	var farm_tv := _tv_at_desk()
	var hiss := farm_tv.get_node("ChannelStatic") as AudioStreamPlayer3D
	assert_str(hiss.stream.resource_path).ends_with("tv_channel_static.wav")
	farm_tv._switch(2)
	assert_bool(hiss.playing).is_true()


func test_the_keys_on_the_set_tick_like_the_remote_when_the_hand_comes_onto_them() -> void:
	_saved = SaveManager.save
	SaveManager.save = SaveGame.new()
	var farm_tv := _tv_at_desk()
	var tick := farm_tv.get_node("RemoteHover") as AudioStreamPlayer3D
	for hover: Callable in [farm_tv._hover_back.bind(true), farm_tv._hover_map.bind(true), farm_tv._hover_space.bind(true), farm_tv._hover_channel.bind(2)]:
		tick.stop()
		(tick as SoundCue)._last_msec = -100000  # Past the cue's min_interval.
		hover.call()
		assert_bool(tick.playing).is_true()
	tick.stop()
	farm_tv._hover_map(false)  # Leaving is silent.
	assert_bool(tick.playing).is_false()


func test_a_buy_on_either_channel_flashes_the_glass_and_it_settles_back() -> void:
	_saved = SaveManager.save
	SaveManager.save = SaveGame.new()
	var farm_tv := _tv_at_desk()
	var glass: ShaderMaterial = farm_tv._glass
	for channel: CanvasItem in farm_tv._channels:
		if channel is FarmScreen:
			(channel as FarmScreen).purchased.emit()
		else:
			(channel as FarmTree).purchased.emit()
		farm_tv._refresh_tween.custom_step(FarmTv.REFRESH_IN)
		assert_float(glass.get_shader_parameter(&"brightness")).is_greater(1.0)
		assert_float(glass.get_shader_parameter(&"brightness")).is_less_equal(1.0 + FarmTv.REFRESH_GAIN + 0.001)
		farm_tv._refresh_tween.custom_step(1.0)
		assert_float(glass.get_shader_parameter(&"brightness")).is_equal_approx(1.0, 0.001)


func test_a_channel_switch_rolls_the_picture_and_it_settles_still() -> void:
	_saved = SaveManager.save
	SaveManager.save = SaveGame.new()
	var farm_tv := _tv_at_desk()
	var glass: ShaderMaterial = farm_tv._glass
	farm_tv._switch(2)
	assert_float(glass.get_shader_parameter(&"roll")).is_greater(0.0)
	assert_float(FarmTv.ROLL_TIME).is_less_equal(0.3)
	farm_tv._roll_tween.custom_step(1.0)
	assert_float(glass.get_shader_parameter(&"roll")).is_equal(0.0)


func test_a_pressed_key_goes_into_the_panel_and_comes_back_up_to_its_hover_lift() -> void:
	_saved = SaveManager.save
	SaveManager.save = SaveGame.new()
	var farm_tv := _tv_at_desk()
	var key: MeshInstance3D = farm_tv._buttons[0]
	farm_tv._hover_channel(1)
	farm_tv._key_tweens[key].custom_step(1.0)
	assert_float(farm_tv._key_poses[key]).is_equal_approx(1.0, 0.00001)
	farm_tv._press_key(key)
	farm_tv._key_tweens[key].custom_step(FarmTv.KEY_DOWN)
	assert_float(farm_tv._key_poses[key]).is_equal_approx(-1.0, 0.00001)
	farm_tv._key_tweens[key].custom_step(1.0)
	assert_float(farm_tv._key_poses[key]).is_equal_approx(1.0, 0.00001)
	farm_tv._hover_channel(0)
	farm_tv._key_tweens[key].custom_step(1.0)
	assert_float(farm_tv._key_poses[key]).is_equal_approx(0.0, 0.00001)


func test_hovering_a_key_eases_it_up_instead_of_jumping() -> void:
	_saved = SaveManager.save
	SaveManager.save = SaveGame.new()
	var farm_tv := _tv_at_desk()
	var arrow: MeshInstance3D = farm_tv._arrow_mesh
	farm_tv._hover_back(true)
	assert_float(farm_tv._key_poses.get(arrow, 0.0)).is_less(1.0)
	farm_tv._key_tweens[arrow].custom_step(FarmTv.KEY_IN)
	assert_float(farm_tv._key_poses[arrow]).is_equal_approx(1.0, 0.00001)


## Seen straight on, a key's depth does not show: its whole face (plate, arrow or pilot window, stencil)
## grows hovered and shrinks into its rim pressed, round the key's centre.
func test_each_side_button_reacts_to_hover_and_press() -> void:
	_saved = SaveManager.save
	SaveManager.save = SaveGame.new()
	var farm_tv := _tv_at_desk()
	assert_int(farm_tv._faces.size()).is_equal(5)  # CH 1, CH 2 and the three view keys.
	for lead: Node3D in farm_tv._faces:
		var face: Array = farm_tv._faces[lead]
		assert_int(face.size()).is_equal(4)  # Its centre, then its lead, plate and stencil.
		var centre := Vector2(face[0].x, face[0].y)
		var rest: Array[float] = []
		for part: Array in face.slice(1):
			var at := (part[0] as Node3D).position
			rest.append(Vector2(at.x, at.y).distance_to(centre))
		farm_tv._lift_key(lead, true)
		farm_tv._key_tweens[lead].custom_step(1.0)
		for n in rest.size():
			var part: Node3D = face[n + 1][0]
			assert_float(part.scale.x).is_equal_approx(1.0 + FarmTv.KEY_GROW, 0.0001)
			assert_float(Vector2(part.position.x, part.position.y).distance_to(centre)).is_equal_approx(rest[n] * (1.0 + FarmTv.KEY_GROW), 0.00001)
		farm_tv._press_key(lead)
		farm_tv._key_tweens[lead].custom_step(FarmTv.KEY_DOWN)
		for n in rest.size():
			assert_float((face[n + 1][0] as Node3D).scale.x).is_equal_approx(1.0 - FarmTv.KEY_SINK, 0.0001)
		farm_tv._lift_key(lead, false)
		farm_tv._key_tweens[lead].custom_step(1.0)
		for n in rest.size():
			assert_float((face[n + 1][0] as Node3D).scale.x).is_equal_approx(1.0, 0.0001)
	assert_float(FarmTv.KEY_GROW).is_greater_equal(0.05)  # Big enough to read from the TV view.
	assert_float(FarmTv.KEY_SINK).is_greater_equal(0.1)
