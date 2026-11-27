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
