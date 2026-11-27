extends GdUnitTestSuite

const SCENE := preload("res://entities/telescope/universe.tscn")


func _universe() -> Universe:
	var universe: Universe = auto_free(SCENE.instantiate())
	add_child(universe)
	return universe


func test_hovering_a_body_rings_it_and_names_it() -> void:
	var universe := _universe()
	var mars := universe.get_node("Mars") as Planet
	universe.hover(mars)
	assert_bool(mars.is_highlighted()).is_true()
	assert_str(universe.hovered.title).is_equal("MARS")
	universe.hover(null)
	assert_bool(mars.is_highlighted()).is_false()


func test_every_body_has_a_name_to_show() -> void:
	var universe := _universe()
	for body: Node in universe.find_children("*", "Planet", true, false):
		assert_str((body as Planet).title).is_not_empty()
	assert_object(universe.get_node("Earth/Body/Moon")).is_instanceof(Planet)


func test_selecting_a_body_eases_the_camera_toward_it_and_backing_out_eases_home() -> void:
	var universe := _universe()
	var home := universe.camera.transform
	var saturn := universe.get_node("Saturn") as Planet
	universe.select(saturn)
	assert_object(universe.focus).is_same(saturn)
	var close := universe.view_of(saturn).origin.distance_to(universe.to_local(saturn.centre()))
	assert_float(close).is_equal_approx(saturn.size * Universe.FOCUS_DISTANCE, 0.01)
	universe._process(0.5)
	assert_float(universe.camera.position.distance_to(universe.to_local(saturn.centre()))).is_less(
			home.origin.distance_to(universe.to_local(saturn.centre())))
	assert_bool(universe.back_out()).is_true()
	assert_object(universe.focus).is_null()
	assert_bool(universe.back_out()).is_false()
	assert_bool(universe.view_of(null).is_equal_approx(home)).is_true()


func test_selecting_a_body_only_announces_it() -> void:
	var universe := _universe()
	var picked: Array[Planet] = []
	universe.focused.connect(func(p: Planet) -> void: picked.append(p))
	var moon := universe.get_node("Earth/Body/Moon") as Planet
	universe.select(moon)
	universe.select(moon)
	universe.select(null)
	assert_array(picked).is_equal([moon, null])
