extends GdUnitTestSuite

const SCENE := preload("res://entities/telescope/planet.tscn")


func test_a_body_keeps_its_distance_as_it_orbits() -> void:
	var planet: Planet = auto_free(SCENE.instantiate())
	planet.distance = 7.0
	planet.orbit_speed = 0.5
	add_child(planet)
	var start := planet.centre()
	planet._process(1.0)
	assert_vector(planet.centre()).is_not_equal(start)
	assert_float(Vector2(planet.centre().x, planet.centre().z).length()).is_equal_approx(7.0, 0.001)


func _planet() -> Planet:
	var planet: Planet = auto_free(SCENE.instantiate())
	planet.distance = 7.0
	planet.orbit_speed = 0.5
	planet.material = StandardMaterial3D.new()
	add_child(planet)
	return planet


func test_after_the_launch_a_planet_takes_its_angle_from_the_survey() -> void:
	var planet := _planet()
	planet.set_angle(1.0)
	planet._process(1.0)
	planet._process(1.0)
	assert_bool(planet.driven).is_true()
	assert_float(planet.rotation.y).is_equal_approx(1.0, 0.0001)
	assert_vector(planet.centre()).is_equal_approx(Vector3(cos(1.0), 0.0, -sin(1.0)) * 7.0, Vector3.ONE * 0.001)


func test_the_state_colour_never_replaces_the_planet_material() -> void:
	var planet := _planet()
	var mesh := planet.get_node("Body/Globe/Mesh") as MeshInstance3D
	var state := planet.get_node("Body/Globe/State") as MeshInstance3D
	assert_bool(state.visible).is_false()
	planet.show_state(1, 1.0)
	assert_object(mesh.material_override).is_same(planet.material)
	assert_object(mesh.material_overlay).is_null()
	assert_bool(state.visible).is_true()
	assert_int(state.get_instance_shader_parameter(&"owner")).is_equal(1)
	assert_float(state.get_instance_shader_parameter(&"progress")).is_equal(1.0)
	planet.show_state(2, 0.4)
	assert_object(mesh.material_override).is_same(planet.material)
	assert_int(state.get_instance_shader_parameter(&"owner")).is_equal(2)


func test_the_hover_rim_still_rings_a_body_that_shows_its_state() -> void:
	var planet := _planet()
	var state := planet.get_node("Body/Globe/State") as MeshInstance3D
	planet.show_state(1, 1.0)
	planet.highlight(true)
	assert_bool(planet.is_highlighted()).is_true()
	assert_object(state.material_overlay).is_same(planet.rim)
	planet.highlight(false)
	assert_object(state.material_overlay).is_null()

func test_an_owned_universe_cluster_turns_its_galaxies_cabbage_green_and_an_unowned_one_stays_grey() -> void:
	var cluster: Planet = auto_free(load("res://entities/telescope/universe_node.tscn").instantiate())
	add_child(cluster)
	var galaxies := cluster.get_node("Body/Globe/Galaxies") as GeometryInstance3D
	var bulges := cluster.get_node("Body/Globe/Bulges") as GeometryInstance3D
	cluster.show_state(0, 0.0)
	assert_int(galaxies.get_instance_shader_parameter(&"owner")).is_equal(0)
	cluster.show_state(1, 0.0)
	assert_int(galaxies.get_instance_shader_parameter(&"owner")).is_equal(1)
	assert_int(bulges.get_instance_shader_parameter(&"owner")).is_equal(1)
	var disc := ((galaxies as MultiMeshInstance3D).multimesh.mesh as PrimitiveMesh).material as ShaderMaterial
	var green: Color = disc.get_shader_parameter(&"ours")
	assert_float(green.g).is_greater(green.r + 0.2)  # Cabbage green, not mint.
	assert_float(green.v).is_less(0.8)

func test_board_names_draw_over_lanes_with_a_dark_outline() -> void:
	var planet: Planet = auto_free(SCENE.instantiate())
	var label := planet.get_node("Body/Name") as Label3D
	assert_int(label.render_priority).is_greater(0)
	assert_int(label.outline_render_priority).is_greater(0)
	assert_float(label.outline_modulate.a).is_equal(1.0)
	assert_float(label.outline_modulate.v).is_less(0.1)


func test_the_count_label_shows_a_bodys_drones_on_site() -> void:
	assert_str(Planet.count_text(true, 12.7)).is_equal("12")
	assert_str(Planet.count_text(true, 0.0)).is_equal("0")  # Ours and empty: nothing to drag from.
	assert_str(Planet.count_text(false, 3.0)).is_equal("3")
	assert_str(Planet.count_text(false, 0.0)).is_empty()


func test_an_owned_bodys_count_reads_against_its_cap() -> void:
	assert_str(Planet.count_text(true, 420.6, 1000.0)).is_equal("420 / %s" % Num.big(1000.0))
	assert_str(Planet.count_text(true, 3.0e6, 5.0e9)).is_equal("%s / %s" % [Num.big(3.0e6), Num.big(5.0e9)])
	assert_str(Planet.count_text(false, 3.0, 1000.0)).is_equal("3")  # Not ours: no cap.
	assert_str(Planet.count_text(true, 3.0, 0.0)).is_equal("3")  # Not hiring yet: no cap to show.


func test_a_body_holding_more_than_its_cap_shows_its_count_alone_never_over_the_cap() -> void:
	# Arrivals and carry-over may stand above the cap (only hiring stops there): "219 / 109" read broken.
	assert_str(Planet.count_text(true, 219.0, 109.0)).is_equal("219")
	assert_str(Planet.count_text(true, 109.4, 109.0)).is_equal("109 / 109")  # At the cap: still against it.


func test_the_incoming_row_shows_the_interns_flying_here_and_hides_at_zero() -> void:
	var planet := _planet()
	assert_str(planet.coming_shown()).is_empty()
	planet.show_coming(Num.big(25.0))
	assert_str(planet.coming_shown()).is_equal(Num.big(25.0))
	assert_bool((planet.get_node("Body/ComingArrow") as Label3D).visible).is_true()
	assert_bool((planet.get_node("Body/ComingIcon") as Sprite3D).visible).is_true()
	planet.show_coming("")
	assert_str(planet.coming_shown()).is_empty()
	assert_bool((planet.get_node("Body/ComingIcon") as Sprite3D).visible).is_false()


func test_the_incoming_row_stands_above_the_count_and_above_the_status_tag() -> void:
	var planet := _planet()
	planet.show_coming("7")
	var count := planet.get_node("Body/Count") as Label3D
	var at := planet.get_node("Body/ComingCount") as Label3D
	assert_float(at.offset.y).is_greater(count.offset.y)
	var without := at.offset.y
	planet.show_tag("OVERSTAFFED")
	assert_float(at.offset.y).is_greater(without)


func test_the_count_row_stands_clear_of_a_big_ring_and_keeps_the_scene_height_on_a_small_one() -> void:
	# A dash of a grey rim between the digits read as a stray mark ("'59.5B", user 2026-12-20).
	assert_float(Planet.row_height(30.0, 10.0, 19)).is_equal(30.0)
	var y := Planet.row_height(30.0, 40.0, 19)
	assert_float(y - 19 * 0.5).is_greater(40.0)  # The row's bottom edge above the ring's top.


func test_our_interns_count_wears_our_pale_green_and_the_rivals_count_rust() -> void:
	# The white number on a grey body read as its defence (review 2026-11-29): the count is always ours.
	var planet := _planet()
	for path in ["Body/Count"]:
		var ink := (planet.get_node(path) as Label3D).modulate
		assert_float(ink.g).override_failure_message(path).is_greater(ink.r + 0.1)
		assert_float(ink.g).override_failure_message(path).is_greater(ink.b + 0.1)
		assert_float(ink.s).override_failure_message(path).is_less(0.4)  # Pale: the cabbage stays the only saturated green.
	var rival := (planet.get_node("Body/Threat") as Label3D).modulate
	assert_float(rival.r).is_greater(rival.g + 0.1)


func test_every_board_figure_can_print_every_suffix_letter() -> void:
	var planet := _planet()
	for path in ["Body/Count", "Body/Needs", "Body/Threat", "Body/Tag", "Body/Stamp"]:
		var font := (planet.get_node(path) as Label3D).font
		for c in Num.PAIR_LETTERS + "IO0123456789.,-":
			var found := font.has_char(c.unicode_at(0)) or font.fallbacks.any(func(f: Font) -> bool: return f.has_char(c.unicode_at(0)))
			assert_bool(found).override_failure_message("%s lacks %s" % [path, c]).is_true()


func test_the_count_label_hides_when_it_has_nothing_to_say() -> void:
	var planet := _planet()
	var count := planet.get_node("Body/Count") as Label3D
	assert_bool(count.visible).is_false()
	planet.show_count("12")
	assert_bool(count.visible).is_true()
	assert_str(planet.count_shown()).is_equal("12")
	planet.show_count("")
	assert_bool(count.visible).is_false()


func test_the_count_label_sits_clear_of_the_name() -> void:
	for path: String in ["res://entities/telescope/planet.tscn", "res://entities/telescope/galaxy_node.tscn",
			"res://entities/telescope/universe_node.tscn"]:
		var planet: Planet = auto_free((load(path) as PackedScene).instantiate())
		var name_tag := planet.get_node("Body/Name") as Label3D
		var count := planet.get_node("Body/Count") as Label3D
		# The name hangs below the body, the count stands above it: never on the same side.
		assert_float(signf(count.offset.y)).override_failure_message(path).is_not_equal(signf(name_tag.offset.y))


func test_a_name_near_the_edge_of_the_frame_slides_back_onto_the_screen() -> void:
	var port: SubViewport = auto_free(SubViewport.new())
	port.size = Vector2i(640, 360)
	port.own_world_3d = true
	add_child(port)
	var camera := Camera3D.new()
	port.add_child(camera)
	camera.position = Vector3(0, 0, 10)
	camera.make_current()
	var planet: Planet = SCENE.instantiate()
	port.add_child(planet)
	planet.title = "AUBERGINE CAPITAL (PARENT COMPANY)"
	planet.get_node("Body/Name").set("text", planet.title)
	planet.show_name(true)
	planet.position = Vector3(-12.8, 0, 0)  # Near the left edge: the centred name would run off it.
	planet.keep_name_on_screen(camera)
	assert_float(planet.name_offset()).is_greater(0.0)
	planet.position = Vector3.ZERO  # In the middle: centred again.
	planet.keep_name_on_screen(camera)
	assert_float(planet.name_offset()).is_equal(0.0)


func test_a_running_count_ticks_on_at_most_twelve_times_a_second_but_appears_and_clears_at_once() -> void:
	var planet := _planet()
	planet.show_count("12")
	assert_str(planet.count_shown()).is_equal("12")
	planet.show_count("13")
	assert_str(planet.count_shown()).is_equal("13")  # A second call in the same frame (a fight's count) applies.
	await await_idle_frame()
	planet.show_count("14")
	assert_str(planet.count_shown()).is_equal("13")  # The next frame: held until the next tick.
	planet.show_count("")
	assert_str(planet.count_shown()).is_empty()  # Nothing to say: gone at once.
	await await_idle_frame()
	planet.show_count("15")
	assert_str(planet.count_shown()).is_equal("15")  # And back at once.
	await await_millis(100)
	planet.show_count("16")
	assert_str(planet.count_shown()).is_equal("16")


func test_a_fight_stamp_fades_out_as_a_whole() -> void:
	var planet := _planet()
	var stamp := planet.get_node("Body/Stamp") as Label3D
	planet.show_stamp("LOST", Color.RED, 0.25)
	assert_str(planet.stamp_text()).is_equal("LOST")
	assert_float(stamp.transparency).is_equal_approx(0.75, 0.001)
	assert_float(stamp.modulate.a).is_equal(1.0)
	planet.show_stamp("LOST", Color.RED, 0.0)
	assert_str(planet.stamp_text()).is_empty()


func test_the_needs_number_stands_alone_on_a_grey_body_and_after_our_count_once_interns_work_it() -> void:
	assert_str(Planet.needs_text(399.2, false)).is_equal("400")
	assert_str(Planet.needs_text(399.2, true)).is_equal("/ 400")
	assert_str(Planet.needs_text(-1.0, false)).is_empty()
	assert_str(Planet.needs_text(3.0e20, false)).is_equal(Num.big(3.0e20))


func test_the_needs_number_is_grey_no_bigger_than_the_count_and_right_of_it() -> void:
	var planet := _planet()
	var count := planet.get_node("Body/Count") as Label3D
	var needs := planet.get_node("Body/Needs") as Label3D
	assert_float(needs.modulate.s).is_less(0.1)
	assert_int(needs.font_size).is_less_equal(count.font_size)
	planet.show_count("", "400")
	assert_str(planet.needs_shown()).is_equal("400")
	assert_float(needs.offset.y).is_equal(count.offset.y)
	assert_float(needs.offset.x).is_equal_approx(0.0, 0.01)  # Alone: centred where the count stands.
	planet.show_count("12", "/ 400")
	assert_float(needs.offset.x).is_greater(count.offset.x)
