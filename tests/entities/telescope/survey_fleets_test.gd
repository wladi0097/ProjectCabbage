extends GdUnitTestSuite


func test_a_fleet_halfway_flies_midway_between_its_bodies_up_on_its_arc() -> void:
	var specks: Array[SurveyFleets.Speck] = [SurveyFleets.Speck.new(Vector2(0, 0), Vector2(10, 0), 0.5, 1)]
	var at := SurveyFleets.transforms(specks)
	assert_int(at.size()).is_equal(1)
	assert_float(at[0].origin.x).is_equal_approx(5.0, 0.001)
	assert_float(at[0].origin.z).is_equal_approx(0.0, 0.001)
	assert_float(at[0].origin.y).is_greater(SurveyFleets.LIFT)


func test_a_fleet_draws_one_small_speck_per_speck_of_drones_never_a_bigger_one() -> void:
	var specks: Array[SurveyFleets.Speck] = [SurveyFleets.Speck.new(Vector2(0, 0), Vector2(10, 0), 0.5, 100)]
	var at := SurveyFleets.transforms(specks, Survey.SPECK[1])  # GALAXY: 1 speck = 5 drones.
	assert_int(at.size()).is_equal(20)
	for t in at:
		assert_float(t.basis.get_scale().x).is_equal_approx(1.0, 1e-6)
		assert_float(t.origin.distance_to(at[0].origin)).is_less(SurveyFleets.SPREAD * 5.0)  # One cluster.
	assert_int(SurveyFleets.specks(3, 5)).is_equal(1)  # A handful still shows.


func test_a_universe_sized_fleet_still_draws_the_most_specks_not_one() -> void:
	assert_int(SurveyFleets.specks(3.8e33, 25)).is_equal(SurveyFleets.MAX_SPECKS)


func test_each_faction_draws_at_most_two_hundred_specks() -> void:
	var specks: Array[SurveyFleets.Speck] = [
		SurveyFleets.Speck.new(Vector2(0, 0), Vector2(10, 0), 0.2, 1e6),
		SurveyFleets.Speck.new(Vector2(0, 0), Vector2(-10, 0), 0.2, 1e6),
	]
	assert_int(SurveyFleets.transforms(specks, 5).size()).is_equal(SurveyFleets.MAX_SPECKS)
