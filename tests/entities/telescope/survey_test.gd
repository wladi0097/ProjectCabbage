extends GdUnitTestSuite

const SystemBoard := preload("res://tests/entities/telescope/system_board.gd")

# The SYSTEM orbits as the contract authors them (distance, orbit_speed, parent), with test phases.
const DISTANCE: Array[float] = [12.0, 2.2, 5.5, 16.0, 47.0, 3.2, 4.9, 8.5, 39.5, 43.5, 31.5, 22.5, 0.0]
const SPEED: Array[float] = [0.1, 0.5, 0.22, 0.075, 0.015, 0.35, 0.25, 0.15, 0.022, 0.018, 0.03, 0.04, 0.0]
const PHASE: Array[float] = [2.3, 0.8, 1.1, -1.08, 1.75, 3.5, 5.2, -2.4, 2.97, -0.35, -1.68, 0.4, 0.0]
const PARENT: Array[int] = [-1, 0, -1, -1, -1, 11, 10, -1, -1, -1, -1, -1, -1]


## A survey on a launched save with `cards` stamped, its board opened.
func survey(cards: Array[String] = [], launched := true) -> Survey:
	var save := SaveGame.new()
	save.rocket_launched = launched
	save.stamped = PackedStringArray(cards)
	var s := SystemBoard.on(Survey.new())
	s.load_from(save)
	s.set_orbits(PackedFloat64Array(DISTANCE), PackedFloat64Array(SPEED), PackedFloat64Array(PHASE),
			PackedInt32Array(PARENT))
	s.step(0.0)
	return s


## Steps `s` in small ticks until `done` holds (or `most` seconds pass); returns the seconds taken.
func run_until(s: Survey, done: Callable, most := 120.0, dt := 0.05) -> float:
	var t := 0.0
	while not done.call() and t < most:
		s.step(dt)
		t += dt
	return t


func test_the_first_drone_takes_the_moon_in_about_five_seconds() -> void:
	var s := survey(["survey_drone"])
	assert_float(s.drones[0]).is_equal(1.0)
	assert_bool(s.send(0, 1)).is_true()
	run_until(s, func() -> bool: return s.fleets.is_empty())
	var converting := run_until(s, func() -> bool: return s.owner[1] == Survey.OURS)
	assert_float(converting).is_equal_approx(5.0, 0.1)


func test_drones_are_not_used_up_by_converting() -> void:
	var s := survey(["survey_drone"])
	s.send(0, 1)
	run_until(s, func() -> bool: return s.owner[1] == Survey.OURS)
	assert_float(s.drones[1]).is_equal(1.0)


func test_each_capture_step_on_the_system_is_three_to_ten_times_the_last() -> void:
	# Index order is the intended capture order; a pair (Ganymede/Titan, Uranus/Neptune) counts as one step.
	for i in range(2, SystemBoard.R0.size()):
		var ratio := SystemBoard.R0[i] / SystemBoard.R0[i - 1]
		assert_bool(ratio <= 1.25 or (ratio >= 3.0 and ratio <= 10.0)) \
				.override_failure_message("step to %d is x%.2f" % [i, ratio]).is_true()


func test_the_system_board_weighs_exactly_its_tier() -> void:
	var total := 0.0
	for m in SystemBoard.MASS:
		total += m
	assert_float(total).is_equal_approx(SystemBoard.TOTAL, 1e-6)


func test_sending_takes_half_the_drones_by_default_and_never_less_than_one() -> void:
	var s := survey()
	s.drones[0] = 9.6
	assert_bool(s.send(0, 2)).is_true()
	assert_float(s.fleets[0].count).is_equal(4.0)
	assert_float(s.drones[0]).is_equal_approx(5.6, 1e-9)
	s.drones[0] = 1.7
	s.send(0, 2)
	assert_float(s.fleets[1].count).is_equal(1.0)
	s.drones[0] = 0.7
	assert_bool(s.send(0, 2)).is_false()


func test_sending_to_a_body_we_own_adds_to_its_garrison() -> void:
	var s := survey()
	s.owner[1] = Survey.OURS
	s.resist[1] = 0.0
	s.drones[0] = 10.0
	s.send(0, 1)
	run_until(s, func() -> bool: return s.fleets.is_empty())
	assert_float(s.drones[1]).is_equal(5.0)
	assert_int(s.owner[1]).is_equal(Survey.OURS)


func test_only_owned_bodies_send() -> void:
	var s := survey()
	s.drones[2] = 5.0
	assert_bool(s.send(2, 1)).is_false()


func test_the_outer_planets_and_the_sun_are_targets_only_with_their_cards() -> void:
	var s := survey()
	s.drones[0] = 10.0
	assert_bool(s.send(0, 4)).is_false()
	assert_bool(s.send(0, SystemBoard.SUN)).is_false()
	s.save.stamped = PackedStringArray(["extended_survey", "rezone_sun"])
	assert_bool(s.send(0, 4)).is_true()
	assert_bool(s.send(0, SystemBoard.SUN)).is_true()


func test_rezone_the_sun_doubles_conversion_on_the_sun() -> void:
	var s := survey(["rezone_sun"])
	s.drones[SystemBoard.SUN] = 4.0
	s.step(1.0)
	assert_float(SystemBoard.R0[SystemBoard.SUN] - s.resist[SystemBoard.SUN]).is_equal_approx(4.0 * 0.25 * 2.0, 1e-9)


func test_owned_bodies_build_drones_only_after_the_self_replication_clause() -> void:
	var s := survey()
	s.step(10.0)
	assert_float(s.drones[0]).is_equal(0.0)
	s.save.stamped = PackedStringArray(["replication_clause"])
	s.step(10.0)
	assert_float(s.drones[0]).is_equal_approx(0.004 * 100.0 * 10.0, 1e-9)


func test_orbit_positions_are_the_same_with_the_view_closed() -> void:
	var ticked := survey()
	var once := survey()
	for k in 600:
		ticked.step(1.0 / 60.0)
	once.step(10.0)
	for i in SystemBoard.R0.size():
		assert_float(ticked.angle(i)).is_equal_approx(once.angle(i), 1e-9)
		assert_vector(ticked.position(i)).is_equal_approx(once.position(i), Vector2.ONE * 1e-9)


func test_orbits_turn_at_a_quarter_of_the_authored_speed() -> void:
	var s := survey()
	s.step(10.0)
	assert_float(s.angle(2)).is_equal_approx(PHASE[2] + 0.22 * 0.25 * 10.0, 1e-9)


func test_a_fresh_board_starts_from_the_authored_phases() -> void:
	var s := survey()
	for i in PHASE.size():
		assert_float(s.angle(i)).is_equal_approx(PHASE[i], 1e-12)


func test_moons_orbit_their_planet_on_the_board() -> void:
	var earth: Planet = auto_free(Planet.new())
	earth.distance = 12.0
	earth.orbit_speed = 0.1
	earth.rotation.y = 0.7
	var body := Node3D.new()
	body.position.x = 12.0
	earth.add_child(body)
	var moon := Planet.new()
	moon.distance = 2.2
	moon.orbit_speed = 0.5
	moon.rotation.y = 1.1
	body.add_child(moon)
	var s := survey()
	s.load_orbits([earth, moon])
	assert_int(s.orbit_parent[1]).is_equal(0)
	s.step(7.0)
	# The scene's own transforms, with the angles the survey gives them.
	earth.rotation.y = s.angle(0)
	moon.rotation.y = s.angle(1)
	var at := earth.transform * body.transform * moon.transform * Vector3(2.2, 0.0, 0.0)
	assert_vector(s.position(1)).is_equal_approx(Vector2(at.x, at.z), Vector2.ONE * 1e-6)
	assert_float(s.position(1).distance_to(s.position(0))).is_equal_approx(2.2, 1e-6)


func test_the_survey_does_not_start_before_the_launch() -> void:
	var s := survey([], false)
	s.step(5.0)
	assert_bool(s.started()).is_false()
	assert_int(s.save.survey_owner.size()).is_equal(0)
	s.save.rocket_launched = true
	s.step(0.5)
	assert_bool(s.started()).is_true()
	assert_float(s.time).is_equal(0.5)
	assert_int(s.save.survey_owner[0]).is_equal(Survey.OURS)


func test_no_drone_walks_out_in_the_solar_system() -> void:
	var s := survey(["survey_drone", "replication_clause", "standing_orders", "extended_survey", "rezone_sun"])
	s.drones[0] = 500.0
	for k in 600:
		s.step(0.5)
	assert_int(s.owner.count(Survey.UNAFFILIATED)).is_equal(0)
	assert_float(s.fleet_total()).is_greater(500.0)


func test_standing_orders_send_an_idle_body_to_the_nearest_reachable_grey_body() -> void:
	var s := survey(["standing_orders"])
	s.drones[0] = 10.0
	s.step(Survey.AUTO_PERIOD)
	var nearest := -1
	for j in range(1, SystemBoard.R0.size()):
		if s.reachable(0, j) and (nearest < 0 or s.flight_time(0, j) < s.flight_time(0, nearest)):
			nearest = j
	assert_int(s.fleets.size()).is_equal(1)
	assert_int(s.fleets[0].target).is_equal(nearest)
	assert_float(s.fleets[0].count).is_equal(5.0)


func test_targeting_sends_to_the_reachable_grey_body_with_the_least_resistance() -> void:
	var s := survey(["standing_orders", "targeting"])
	s.drones[0] = 10.0
	s.resist[3] = 0.5
	s.resist[4] = 0.01  # Pluto: the weakest, but not a target before EXTENDED SURVEY.
	s.step(Survey.AUTO_PERIOD)
	assert_int(s.fleets[0].target).is_equal(3)


func test_standing_orders_leave_a_body_alone_for_fifteen_seconds_after_a_hand_order() -> void:
	var s := survey(["standing_orders"])
	s.drones[0] = 10.0
	s.send(0, 1)
	s.step(Survey.AUTO_PERIOD)
	assert_int(s.fleets.size()).is_equal(1)


func test_with_no_drones_and_no_building_a_free_drone_arrives() -> void:
	var s := survey(["survey_drone"])
	s.drones[0] = 0.0
	s.step(9.9)
	assert_float(s.drones[0]).is_equal(0.0)
	s.step(0.2)
	assert_float(s.drones[0]).is_equal(1.0)
	assert_int(s.save.replacements).is_equal(1)


func test_no_free_drone_while_bodies_build() -> void:
	var s := survey(["survey_drone", "replication_clause"])
	s.drones[0] = 0.0
	s.owner[0] = Survey.OURS
	s.step(11.0)
	assert_int(s.save.replacements).is_equal(0)


func test_fleets_in_flight_go_home_on_load() -> void:
	var s := survey()
	s.drones[0] = 10.0
	s.send(0, 7)
	s.write(s.save)
	var again := Survey.new()
	again.load_from(s.save)
	assert_bool(again.fleets.is_empty()).is_true()
	assert_float(again.drones[0]).is_equal(10.0)


func test_the_board_survives_a_reload() -> void:
	var s := survey(["survey_drone"])
	s.send(0, 1)
	run_until(s, func() -> bool: return s.owner[1] == Survey.OURS)
	var again := Survey.new()
	again.load_from(s.save)
	assert_int(again.owner[1]).is_equal(Survey.OURS)
	assert_float(again.time).is_equal(s.time)
	assert_float(again.drones[1]).is_equal(1.0)


func test_the_seal_needs_three_quarters_of_the_nodes_and_the_sun() -> void:
	var s := survey()
	for i in range(1, 10):
		s.owner[i] = Survey.OURS
	assert_bool(s.can_seal()).is_false()  # 10 of 13, the Sun still grey
	s.owner[9] = Survey.GREY
	s.owner[SystemBoard.SUN] = Survey.OURS
	assert_bool(s.can_seal()).is_true()  # 10 of 13 with the Sun
	s.owner[8] = Survey.GREY
	assert_bool(s.can_seal()).is_false()  # 9 of 13


func test_the_tape_keeps_the_high_water_mark_of_converted_mass() -> void:
	var s := survey()
	assert_float(s.save.universe_owned).is_equal_approx(1e-28, 1e-40)
	s.resist[1] = SystemBoard.R0[1] / 2.0
	s.step(0.0)
	assert_float(s.save.universe_owned).is_equal_approx(100.0 * (1.0 + 0.0123 / 2.0) / 1e30, 1e-40)
	s.resist[1] = SystemBoard.R0[1]
	s.step(0.0)
	assert_float(s.save.universe_owned).is_equal_approx(100.0 * (1.0 + 0.0123 / 2.0) / 1e30, 1e-40)


func test_tape_places_count_the_decimals_won_since_the_launch() -> void:
	assert_float(Survey.tape_places(1e-28)).is_equal_approx(0.0, 1e-9)
	assert_float(Survey.tape_places(1e-27)).is_equal_approx(1.0, 1e-9)
	assert_float(Survey.tape_places(100.0)).is_equal_approx(30.0, 1e-9)
	assert_float(Survey.tape_places(0.0)).is_equal(0.0)


func test_a_bought_fleet_step_speeds_building_in_the_sim() -> void:
	var plain := survey(["replication_clause"])
	var fleet := survey(["replication_clause"])
	fleet.save.survey_tree["fleet"] = 1
	var start := plain.drones[0]
	plain.step(1.0)
	fleet.step(1.0)
	assert_float((fleet.drones[0] - start) / (plain.drones[0] - start)).is_equal_approx(1.25, 1e-6)


func test_the_standing_orders_share_grows_a_quarter_per_delegated_step() -> void:
	var save := SaveGame.new()
	assert_float(Survey.auto_share(save)).is_equal(0.5)
	save.survey_tree["delegate"] = 2
	assert_float(Survey.auto_share(save)).is_equal_approx(0.78, 0.002)


func test_one_speck_stands_for_one_five_and_twenty_five_drones_by_tier() -> void:
	assert_array(Survey.SPECK).is_equal([1, 5, 25])


func test_the_boss_is_always_the_last_body_on_a_board() -> void:
	var s := survey(["rezone_sun"])
	assert_int(s.boss()).is_equal(s.size() - 1)
	assert_int(s.boss()).is_equal(SystemBoard.SUN)
	s.owner[s.boss() - 1] = Survey.GREY
	s.drones[s.boss() - 1] = 4.0
	s.step(1.0)
	assert_float(SystemBoard.R0[s.boss() - 1] - s.resist[s.boss() - 1]).is_equal_approx(4.0 * 0.25, 1e-9)


func test_a_refused_send_says_why() -> void:
	var s := survey()
	assert_bool(s.send(0, 1)).is_false()
	assert_str(s.refused).is_equal(Survey.NO_STAFF)
	s.drones[0] = 5.0
	assert_bool(s.send(0, 4)).is_false()
	assert_str(s.refused).is_equal(Survey.OUT_OF_SCOPE)
	assert_bool(s.send(0, 0)).is_false()
	assert_str(s.refused).is_empty()
	assert_bool(s.send(0, 1)).is_true()
	assert_str(s.refused).is_empty()


func test_no_body_is_reachable_from_itself() -> void:
	var s := survey()
	assert_bool(s.reachable(1, 1)).is_false()
	assert_bool(s.reachable(0, 1)).is_true()
	assert_bool(s.reachable(1, 4)).is_false()


func test_drone_one_rides_the_first_fleet_and_waits_where_it_lands() -> void:
	var s := survey(["survey_drone"])
	assert_int(s.drone_1).is_equal(0)
	s.send(0, 1)
	assert_bool(s.fleets[0].drone_1).is_true()
	assert_int(s.drone_1).is_equal(-1)
	run_until(s, func() -> bool: return s.fleets.is_empty())
	assert_int(s.drone_1).is_equal(1)
	s.drones[0] = 4.0
	s.send(0, 2)  # Earth's other staff leave without it.
	assert_bool(s.fleets[0].drone_1).is_false()


func test_a_new_board_opens_with_the_carried_fleet_at_home() -> void:
	var s := survey()
	s._start(0, 40.0)
	assert_float(s.drones[0]).is_equal(40.0)
	assert_int(s.owner.count(Survey.OURS)).is_equal(1)


func test_the_board_comes_from_the_planets() -> void:
	var a: Planet = auto_free(Planet.new())
	a.mass = 2.0
	a.r0 = 7.0
	a.title = "A"
	var b: Planet = auto_free(Planet.new())
	b.mass = 3.0
	b.r0 = 9.0
	b.lanes = [0]
	var s := Survey.new()
	s.load_board([a, b])
	assert_float(s.mass(1)).is_equal(3.0)
	assert_float(s.r0(0)).is_equal(7.0)
	assert_array(Array(s.board_lanes[1])).is_equal([0])
	assert_str(s.board_title[0]).is_equal("A")
	assert_int(s.size()).is_equal(2)


func test_the_system_files_itself_once_three_quarters_and_the_sun_are_ours() -> void:
	var s := survey()
	var filed: Array[int] = []
	s.tier_sealed.connect(func(tier: int) -> void: filed.append(tier))
	for i in range(1, 10):
		s.owner[i] = Survey.OURS
	s.step(0.1)
	assert_bool(s.sealed).is_false()  # 10 of 13, the Sun still grey.
	s.owner[SystemBoard.SUN] = Survey.OURS
	s.step(0.1)
	s.step(0.1)
	assert_bool(s.sealed).is_true()
	assert_array(filed).is_equal([0])  # Once, by itself.
