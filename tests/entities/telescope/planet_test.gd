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

func test_an_owned_universe_cluster_drops_its_pale_puffs_and_shows_a_solid_cabbage_green() -> void:
	var cluster: Planet = auto_free(load("res://entities/telescope/universe_node.tscn").instantiate())
	add_child(cluster)
	var dots := cluster.get_node("Body/Globe/Dots") as Node3D
	cluster.show_state(2, 0.0)
	assert_bool(dots.visible).is_true()
	cluster.show_state(1, 0.0)
	assert_bool(dots.visible).is_false()
	var state := (cluster.get_node("Body/Globe/State") as MeshInstance3D).material_override as ShaderMaterial
	var green: Color = state.get_shader_parameter(&"ours")
	assert_float(green.g).is_greater(green.r + 0.2)  # Cabbage green, not mint.
	assert_float(green.v).is_less(0.7)
	assert_float(state.get_shader_parameter(&"ours_alpha")).is_greater(0.7)


func test_board_names_draw_over_lanes_with_a_dark_outline() -> void:
	var planet: Planet = auto_free(SCENE.instantiate())
	var label := planet.get_node("Body/Name") as Label3D
	assert_int(label.render_priority).is_greater(0)
	assert_int(label.outline_render_priority).is_greater(0)
	assert_float(label.outline_modulate.a).is_equal(1.0)
	assert_float(label.outline_modulate.v).is_less(0.1)


func test_the_count_label_shows_a_bodys_drones_and_ours_flying_in() -> void:
	assert_str(Planet.count_text(true, 12.7, 0.0)).is_equal("12")
	assert_str(Planet.count_text(true, 0.0, 0.0)).is_equal("0")  # Ours and empty: nothing to drag from.
	assert_str(Planet.count_text(true, 12.0, 5.0)).is_equal("12 +5")
	assert_str(Planet.count_text(false, 0.0, 5.0)).is_equal("+5")  # A grey target with drones on the way.
	assert_str(Planet.count_text(false, 3.0, 0.0)).is_equal("3")
	assert_str(Planet.count_text(false, 0.0, 0.0)).is_empty()


func test_the_count_label_hides_when_it_has_nothing_to_say() -> void:
	var planet := _planet()
	var count := planet.get_node("Body/Count") as Label3D
	assert_bool(count.visible).is_false()
	planet.show_count("12 +5")
	assert_bool(count.visible).is_true()
	assert_str(count.text).is_equal("12 +5")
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
