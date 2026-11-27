extends GdUnitTestSuite


func test_a_fleet_halfway_flies_midway_between_its_bodies_nose_first_and_a_bigger_fleet_looks_bigger() -> void:
	var specks: Array[SurveyFleets.Speck] = [
		SurveyFleets.Speck.new(Vector2(0, 0), Vector2(10, 0), 0.5, 1),
		SurveyFleets.Speck.new(Vector2(0, 0), Vector2(10, 0), 0.5, 1000),
	]
	var at := SurveyFleets.transforms(specks)
	assert_int(at.size()).is_equal(2)
	assert_float(at[0].origin.x).is_equal_approx(5.0, 0.001)
	assert_float(at[0].origin.z).is_equal_approx(0.0, 0.001)
	assert_float(at[0].origin.y).is_greater(SurveyFleets.LIFT)  # Up on its arc.
	assert_vector(-at[0].basis.z.normalized()).is_equal_approx(Vector3.RIGHT, Vector3.ONE * 0.001)
	assert_float(at[1].basis.get_scale().x).is_greater(at[0].basis.get_scale().x * 1.25)
