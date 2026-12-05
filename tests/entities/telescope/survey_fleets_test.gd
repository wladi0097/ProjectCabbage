extends GdUnitTestSuite


func _fleet(along: float, drones: float, to := Vector2(10, 0)) -> SurveyFleets.Speck:
	return SurveyFleets.Speck.new(Vector2(0, 0), to, along, drones)


func test_a_fleet_halfway_flies_midway_between_its_bodies_up_on_its_arc() -> void:
	var specks: Array[SurveyFleets.Speck] = [_fleet(0.5, 1)]
	var at := SurveyFleets.transforms(specks)
	assert_int(at.size()).is_equal(1)
	assert_float(at[0].origin.x).is_equal_approx(5.0, 0.001)
	assert_float(at[0].origin.z).is_equal_approx(0.0, 0.001)
	assert_float(at[0].origin.y).is_greater(SurveyFleets.LIFT)


func test_a_fleet_draws_one_ship_per_speck_of_drones_all_the_same_size() -> void:
	var specks: Array[SurveyFleets.Speck] = [_fleet(0.5, 100, Vector2(100, 0))]  # Room for every one.
	var at := SurveyFleets.transforms(specks, Survey.SPECK[1])  # GALAXY: 1 speck = 5 drones.
	assert_int(at.size()).is_equal(20)
	for t in at:
		assert_float(t.basis.get_scale().z).is_equal_approx(SurveyFleets.SHIP_PX * SurveyFleets.PX, 1e-5)
	assert_int(SurveyFleets.specks(3, 5)).is_equal(1)  # A handful still shows.


func test_each_ship_points_along_its_heading_nose_first() -> void:
	var specks: Array[SurveyFleets.Speck] = [_fleet(0.3, 6)]
	for t in SurveyFleets.transforms(specks):
		var nose := -t.basis.z.normalized()  # The mesh's nose is -Z.
		assert_float(nose.x).is_greater(0.5)  # Toward the target at +x.
		var ahead := SurveyFleets.heading(Vector2.ZERO, Vector2(10, 0), 0.3).normalized()
		assert_float(nose.dot(ahead)).is_greater(0.9)


func test_a_fleet_flies_as_a_stream_strung_out_along_its_route_not_a_clump() -> void:
	var specks: Array[SurveyFleets.Speck] = [_fleet(0.5, 12, Vector2(40, 0))]
	var at := SurveyFleets.transforms(specks)
	var xs: Array[float] = []
	for t in at:
		xs.append(t.origin.x)
	xs.sort()
	assert_float(xs[-1] - xs[0]).is_greater(11 * SurveyFleets.GAP_PX * SurveyFleets.PX * 0.9)  # Spaced out.
	for k in range(1, xs.size()):
		assert_float(xs[k]).is_greater(xs[k - 1])  # One after another, none on top of another.


func test_a_stream_leaves_its_source_one_ship_after_another_and_lands_whole() -> void:
	var leaving: Array[SurveyFleets.Speck] = [_fleet(0.0, 12, Vector2(40, 0))]
	assert_int(SurveyFleets.transforms(leaving).size()).is_equal(1)  # Only the lead is off.
	var mid: Array[SurveyFleets.Speck] = [_fleet(0.5, 12, Vector2(40, 0))]
	assert_int(SurveyFleets.transforms(mid).size()).is_equal(12)
	var landing: Array[SurveyFleets.Speck] = [_fleet(1.0, 12, Vector2(40, 0))]
	var last := SurveyFleets.transforms(landing)
	assert_int(last.size()).is_equal(1)  # The last one comes in as the sim lands the fleet.
	assert_float(last[0].origin.x).is_equal_approx(40.0, 0.01)


func test_ships_keep_their_size_on_screen_at_any_zoom() -> void:
	var specks: Array[SurveyFleets.Speck] = [_fleet(0.5, 1)]
	var near := SurveyFleets.transforms(specks, 1, 0.01)[0].basis.get_scale().z
	var far := SurveyFleets.transforms(specks, 1, 0.04)[0].basis.get_scale().z
	assert_float(far / near).is_equal_approx(4.0, 1e-4)


func test_a_universe_sized_fleet_still_draws_the_most_ships_not_one() -> void:
	assert_int(SurveyFleets.specks(3.8e33, 25)).is_equal(SurveyFleets.MAX_SPECKS)


func test_each_faction_draws_at_most_two_hundred_ships() -> void:
	var specks: Array[SurveyFleets.Speck] = [_fleet(0.5, 1e6, Vector2(1000, 0)), _fleet(0.5, 1e6, Vector2(-1000, 0))]
	assert_int(SurveyFleets.transforms(specks, 5).size()).is_equal(SurveyFleets.MAX_SPECKS)


func test_every_fleet_in_flight_shows_even_behind_a_huge_one() -> void:
	var specks: Array[SurveyFleets.Speck] = [_fleet(0.5, 5000), _fleet(0.5, 3, Vector2(-10, 0)), _fleet(0.5, 1, Vector2(0, 10))]
	var shares := SurveyFleets.shares(specks, 1)
	assert_int(shares[0] + shares[1] + shares[2]).is_less_equal(SurveyFleets.MAX_SPECKS)
	for n in shares:
		assert_int(n).is_greater_equal(1)
	var at := SurveyFleets.transforms(specks)
	assert_bool(at.any(func(t: Transform3D) -> bool: return t.origin.x < -1.0)).is_true()  # The westbound one.
	assert_bool(at.any(func(t: Transform3D) -> bool: return t.origin.z > 1.0)).is_true()  # The southbound one.


func test_pickets_circle_the_body_they_picket() -> void:
	var picket := SurveyFleets.Speck.new(Vector2(3, 4), Vector2(3, 4), 0.5, 8)
	picket.ring = 2.0
	var specks: Array[SurveyFleets.Speck] = [picket]
	var at := SurveyFleets.transforms(specks)
	assert_int(at.size()).is_equal(8)
	for t in at:
		assert_float(Vector2(t.origin.x, t.origin.z).distance_to(Vector2(3, 4))).is_equal_approx(2.0, 1e-4)


func test_a_big_fleet_on_a_short_hop_flies_as_few_ships_spaced_apart_never_a_solid_band() -> void:
	var specks: Array[SurveyFleets.Speck] = [_fleet(0.5, 1e6, Vector2(3, 0))]  # A 100 px hop at PX.
	var at := SurveyFleets.transforms(specks, 5)
	assert_int(at.size()).is_between(2, floori(SurveyFleets.STREAM * 3.0 / (SurveyFleets.GAP_PX * SurveyFleets.PX)) + 1)
	var xs: Array[float] = []
	for t in at:
		xs.append(t.origin.x)
	xs.sort()
	for k in range(1, xs.size()):
		assert_float(xs[k] - xs[k - 1]).is_greater_equal(SurveyFleets.GAP_PX * SurveyFleets.PX * 0.99)