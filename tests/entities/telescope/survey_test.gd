extends GdUnitTestSuite

const SystemBoard := preload("res://tests/entities/telescope/system_board.gd")

# The SYSTEM orbits as the contract authors them (distance, orbit_speed, parent), with test phases.
const DISTANCE: Array[float] = [12.0, 2.2, 5.5, 16.0, 47.0, 3.2, 4.9, 8.5, 39.5, 43.5, 31.5, 22.5, 0.0]
const SPEED: Array[float] = [0.1, 0.5, 0.22, 0.075, 0.015, 0.35, 0.25, 0.15, 0.022, 0.018, 0.03, 0.04, 0.0]
const PHASE: Array[float] = [2.3, 0.8, 1.1, -1.08, 1.75, 3.5, 5.2, -2.4, 2.97, -0.35, -1.68, 0.4, 0.0]
const PARENT: Array[int] = [-1, 0, -1, -1, -1, 11, 10, -1, -1, -1, -1, -1, -1]

var _locale: String
## The tape lines each save's surveys sent out (taped), by save.
var _taped := {}


## The tape speaks the player's language: the suite reads it in English.
func before_test() -> void:
	_taped.clear()
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	TranslationServer.set_locale(_locale)


## `s`, its tape lines kept under its save (tape_lines).
func watched(s: Survey) -> Survey:
	s.taped.connect(func(line: String) -> void: tape_lines(s).append(line))
	return s


## The tape lines the surveys on `s`'s save have sent out, oldest first.
func tape_lines(s: Survey) -> Array:
	if not _taped.has(s.save):
		_taped[s.save] = []
	return _taped[s.save]


## A survey on a launched save with `cards` stamped, its board opened; past the first open's lesson
## unless `taught` is false.
func survey(cards: Array[String] = [], launched := true, taught := true) -> Survey:
	var save := SaveGame.new()
	save.rocket_launched = launched
	save.survey_taught = taught
	save.stamped = PackedStringArray(cards)
	var s := watched(SystemBoard.on(Survey.new()))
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
	assert_float(converting).is_equal_approx(5.4, 0.15)  # The intern wears thinner as it works.


func test_converting_a_body_spends_the_interns_that_work_on_it() -> void:
	var s := survey(["survey_drone"])
	s.drones[3] = 10.0  # Mars, r0 15: 15 / INTERN_WORK interns go into it.
	run_until(s, func() -> bool: return s.owner[3] == Survey.OURS)
	assert_float(s.drones[3]).is_equal_approx(10.0 - s.r0(3) / Survey.intern_work(s.save), 0.01)


func test_a_fleet_too_small_leaves_its_progress_for_the_next_wave() -> void:
	var s := survey(["survey_drone"])
	var needs := s.r0(7) / Survey.intern_work(s.save)  # Venus.
	s.drones[7] = needs * 0.5
	run_until(s, func() -> bool: return s.drones[7] <= 0.0, 2000.0, 0.5)
	assert_int(s.owner[7]).is_equal(Survey.GREY)
	assert_float(s.progress(7)).is_equal_approx(0.5, 0.01)  # All spent, the wear stays.
	s.drones[7] = needs * 0.6
	run_until(s, func() -> bool: return s.owner[7] == Survey.OURS, 2000.0, 0.5)
	assert_int(s.owner[7]).is_equal(Survey.OURS)  # The second wave finishes it.


func test_a_captured_body_keeps_only_the_leftover_interns_as_staff() -> void:
	var s := survey(["survey_drone"])
	var needs := s.r0(3) / Survey.intern_work(s.save)
	s.drones[3] = needs + 5.0
	run_until(s, func() -> bool: return s.owner[3] == Survey.OURS)
	assert_float(s.drones[3]).is_equal_approx(5.0, 0.01)


func test_a_bodys_ring_and_its_count_always_tell_the_same_progress() -> void:
	var s := survey(["survey_drone"])
	s.drones[7] = 20.0
	for k in 5:
		s.step(1.0)
		assert_float(s.spent(7) / s.needs(7)).is_equal_approx(s.progress(7), 1e-6)
	assert_float(s.spent(7)).is_greater(0.0)


## User 2026-12-20: half the interns, half the price; the company's whole fleet costs SEND_PRICE.
func test_the_send_price_grows_in_step_with_the_interns_sent() -> void:
	var s := galaxy()
	var need := s.r0(1)
	own(s, [0], need)
	s.save.coins = 100_000_000
	assert_float(s.send_price(1, need).coins).is_equal_approx(Survey.SEND_PRICE[1], 1.0)  # $5M.
	var half: float = s.send_price(1, floorf(need / 2.0)).coins
	var whole: float = s.send_price(1, floorf(need / 2.0) * 2.0).coins
	assert_float(whole).is_equal_approx(half * 2.0, 2.0)
	var bill := s.send_price(1, s.send_count(0, 1.0))
	assert_bool(s.send(0, 1, 1.0)).is_true()
	assert_int(s.save.coins).is_equal(100_000_000 - int(bill.coins))


## User 2026-12-20: a million interns onto a small owned moon cost $250M, onto a big body $5M.
func test_the_same_send_costs_the_same_onto_a_small_or_a_big_body() -> void:
	var s := galaxy()
	own(s, [0], 1.0e6)
	assert_float(s.r0(3) / s.r0(1)).is_greater(1.0e7)
	assert_dict(s.send_price(1, 1.0e6)).is_equal(s.send_price(3, 1.0e6))
	own(s, [1], 1.0e6)  # An owned body takes a send at the same price.
	assert_dict(s.send_price(1, 5.0e5)).is_equal(s.send_price(3, 5.0e5))


func test_sending_a_hundred_interns_costs_next_to_nothing() -> void:
	var s := galaxy()
	own(s, [0], 100.0)  # Even out of a fleet of a hundred.
	assert_float(s.send_price(1, 100.0).coins).is_less(Survey.SEND_PRICE[1] * 0.01)
	own(s, [0], 1.0e9)
	assert_float(s.send_price(1, 100.0).coins).is_less_equal(1.0)


func test_overflow_moves_interns_for_free() -> void:
	var s := galaxy()
	own(s, [0], 30000.0)
	s.save.coins = 0
	assert_bool(s.send(0, 1, 1.0, false)).is_true()
	assert_int(s.save.coins).is_equal(0)


func test_the_solar_system_sends_stay_free() -> void:
	var s := survey(["survey_drone"])
	s.drones[0] = 5000.0
	s.save.coins = 0
	assert_dict(s.send_price(3, 5000.0)).is_equal({coins = 0.0, findings = 0.0})
	assert_bool(s.send(0, 3)).is_true()


func test_a_send_the_company_cannot_afford_is_refused() -> void:
	var s := galaxy()
	own(s, [0], 30000.0)
	s.save.coins = 10
	assert_bool(s.send(0, 1, 1.0)).is_false()
	assert_str(s.refused).is_equal(Survey.OVER_BUDGET % Survey.bill_text(s.send_price(1, 30000.0)))
	assert_int(s.fleets.size()).is_equal(0)
	assert_int(s.save.coins).is_equal(10)


func test_a_hand_send_into_a_war_zone_also_costs_findings() -> void:
	var s := galaxy()
	own(s, [0], 50000.0)
	s.save.coins = 100_000_000
	s.save.findings = 500_000
	s.save.findings_limit = 1_000_000
	assert_float(s.send_price(1, 30000.0).findings).is_equal(0.0)  # Grey: coins only.
	s.owner[1] = Survey.UNAFFILIATED
	s.drones[1] = 5.0
	assert_float(s.send_price(1, s.fleet_total()).findings).is_equal_approx(Survey.WAR_PRICE[1], 1.0)  # The whole fleet: ¶100K.
	var bill := s.send_price(1, s.send_count(0, 1.0))
	assert_str(Survey.bill_text(bill)).contains(" + ¶")
	assert_bool(s.send(0, 1, 1.0)).is_true()
	assert_int(s.save.findings).is_equal(500_000 - int(bill.findings))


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


func test_a_hand_send_takes_every_whole_drone_and_never_less_than_one() -> void:
	var s := survey()
	s.drones[0] = 9.6
	assert_bool(s.send(0, 2)).is_true()
	assert_float(s.fleets[0].count).is_equal(9.0)
	assert_float(s.drones[0]).is_equal_approx(0.6, 1e-9)
	s.drones[0] = 0.7
	assert_bool(s.send(0, 2)).is_false()


func test_a_half_send_takes_half_the_whole_drones_and_never_less_than_one() -> void:
	var s := survey()
	s.drones[0] = 9.6
	assert_bool(s.send(0, 2, 0.5)).is_true()
	assert_float(s.fleets[0].count).is_equal(4.0)
	assert_float(s.drones[0]).is_equal_approx(5.6, 1e-9)
	s.drones[0] = 1.7
	s.send(0, 2, 0.5)
	assert_float(s.fleets[1].count).is_equal(1.0)


func test_sending_to_a_body_we_own_adds_to_its_garrison() -> void:
	var s := survey()
	s.owner[1] = Survey.OURS
	s.resist[1] = 0.0
	s.drones[0] = 10.0
	s.send(0, 1, 0.5)
	run_until(s, func() -> bool: return s.fleets.is_empty())
	assert_float(s.drones[1]).is_equal(5.0)
	assert_int(s.owner[1]).is_equal(Survey.OURS)


func test_only_our_own_drones_send_never_a_picket_line() -> void:
	var s := survey()
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 5.0  # Their pickets, not ours.
	assert_bool(s.send(2, 1)).is_false()


func test_the_outer_planets_and_the_sun_are_targets_only_with_their_cards() -> void:
	var s := survey()
	s.drones[0] = 10.0
	assert_bool(s.send(0, 4)).is_false()
	assert_bool(s.send(0, SystemBoard.SUN)).is_false()
	s.save.stamped = PackedStringArray(["extended_survey", "rezone_sun"])
	assert_bool(s.send(0, 4, 0.5)).is_true()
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
	assert_float(s.drones[0]).is_equal_approx(Survey.BUILD * 100.0 * 10.0, 1e-9)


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
	assert_float(s.fleet_total()).is_greater_equal(500.0)  # Nobody lost (home holds its cap of hires).


func test_an_owned_body_stops_hiring_once_it_holds_its_cap_of_its_own_hiring() -> void:
	var s := galaxy(["replication_clause"])
	s.raid_next = 1.0e9
	own(s, [1])
	assert_float(s.hire_cap(1)).is_equal_approx(Survey.CAP_SECONDS * s.hire_rate(1), 1e-6)
	for k in int(Survey.CAP_SECONDS) + 10:
		s.step(1.0)
	assert_float(s.drones[1]).is_equal_approx(s.hire_cap(1), s.hire_cap(1) * 1e-9)
	assert_float(Survey.CAP_SECONDS).is_between(30.0, 120.0)


func test_arrivals_and_the_tier_turn_carry_over_may_stand_over_the_cap_but_hiring_adds_nothing() -> void:
	var s := galaxy(["replication_clause"])
	s.raid_next = 1.0e9
	own(s, [1], 1.0)
	s.drones[1] = s.hire_cap(1) * 3.0
	var was := s.drones[1]
	s.step(1.0)
	assert_float(s.drones[1]).is_equal(was)


## User 2026-12-20: a routed body keeps 80% of its cap at home and streams only what stands above it.
func test_overflow_keeps_eighty_percent_home_until_reserve_upgrades() -> void:
	var s := galaxy(["standing_orders"])
	s.raid_next = 1.0e9
	full(s, 1)
	var was := s.drones[1]
	assert_bool(s.set_standing(1, 2)).is_true()
	s.step(Survey.AUTO_PERIOD)
	assert_int(s.fleets.size()).is_equal(1)
	assert_int(s.fleets[0].target).is_equal(2)
	assert_float(s.reserve(1)).is_equal_approx(0.8 * s.hire_cap(1), 1e-6)
	assert_float(s.fleets[0].count).is_greater(was * 0.2 - 1.0)
	assert_float(s.fleets[0].count).is_less(was * 0.2 + s.hire_rate(1) * Survey.AUTO_PERIOD + 1.0)
	assert_float(s.drones[1]).is_less(s.reserve(1) + 1.0)


func test_a_routed_body_keeps_hiring_and_sends_its_new_hires_on_without_waiting_to_be_full() -> void:
	var s := galaxy(["standing_orders"])
	s.raid_next = 1.0e9
	full(s, 1)
	s.drones[1] = s.hire_cap(1) * 0.9  # Above the reserve, short of the cap.
	s.set_standing(1, 2)
	s.step(Survey.AUTO_PERIOD)
	assert_int(s.fleets.size()).is_equal(1)
	var sent := s.save.drones_built
	for k in 3:
		s.step(Survey.AUTO_PERIOD)
	assert_float(s.save.drones_built).is_greater(sent)  # Still hiring.
	assert_int(s.fleets.size()).is_greater_equal(2)


func test_a_full_body_without_an_overflow_route_stops_hiring_and_sends_nothing() -> void:
	var s := galaxy(["standing_orders"])
	s.raid_next = 1.0e9
	full(s, 1)
	for k in 5:
		s.step(Survey.AUTO_PERIOD)
	assert_int(s.fleets.size()).is_equal(0)
	assert_float(s.drones[1]).is_equal_approx(s.hire_cap(1), 1e-6)


func test_a_routed_body_at_its_reserve_sends_nothing() -> void:
	var s := galaxy(["standing_orders"])
	s.raid_next = 1.0e9
	full(s, 1)
	s.drones[1] = s.reserve(1) - s.hire_rate(1) * Survey.AUTO_PERIOD * 2.0
	s.set_standing(1, 2)
	s.step(Survey.AUTO_PERIOD)
	assert_int(s.fleets.size()).is_equal(0)


func test_five_reserve_steps_lower_it_to_ten_percent() -> void:
	var s := galaxy(["standing_orders"])
	full(s, 1)
	var shares: Array = []
	for level in 6:
		s.save.survey_tree["reserve"] = level
		shares.append(snappedf(s.reserve(1) / s.hire_cap(1), 0.001))
	assert_array(shares).is_equal([0.8, 0.6, 0.45, 0.3, 0.2, 0.1])
	var steps := SurveyTree.NODES.filter(func(n: Dictionary) -> bool: return n.id.begins_with("reserve_"))
	assert_int(steps.size()).is_equal(5)
	for k in range(1, steps.size()):  # Each about twice the last, Findings and cabbages only.
		assert_float(float(steps[k].price) / steps[k - 1].price).is_between(1.8, 2.2)
		assert_str(UpgradeTree.currency_of(steps[k])).is_equal("findings")
	s.raid_next = 1.0e9
	s.set_standing(1, 2)
	s.step(Survey.AUTO_PERIOD)
	assert_float(s.drones[1]).is_less(0.1 * s.hire_cap(1) + 1.0)  # All but the tenth went.


## An old save's two LEAN STAFFING steps (25 -> 10 -> 0%) count as two new ones each (migration 20).
func test_an_old_saves_reserve_steps_count_double_on_the_five_step_ladder() -> void:
	for pair: Array in [[0, 0], [1, 2], [2, 4]]:
		var save := SaveGame.new()
		if pair[0] > 0:
			save.survey_tree["reserve"] = pair[0]
		UpgradeDesk.migrate_reserve(save)
		assert_int(SurveyTree.level(save, "reserve")).is_equal(pair[1])


func test_a_standing_route_needs_a_body_of_ours_and_a_reachable_target() -> void:
	var s := galaxy(["standing_orders"])
	assert_bool(s.set_standing(0, 2)).is_false()  # PEA-SEUS B: PEA-SEUS A is still grey.
	assert_str(s.refused).is_equal(Survey.NO_STANDING)
	assert_bool(s.set_standing(3, 2)).is_false()  # Not ours.
	assert_bool(s.set_standing(0, 1)).is_true()
	assert_bool(s.set_standing(0, 0)).is_true()  # Onto itself: cleared.
	assert_int(s.standing[0]).is_equal(-1)
	var system := survey(["standing_orders"])
	assert_bool(system.set_standing(0, 1)).is_false()  # SYSTEM is hand play.


func test_a_right_click_clears_a_standing_route() -> void:
	var s := galaxy(["standing_orders"])
	s.set_standing(0, 1)
	assert_bool(s.clear_standing(0)).is_true()
	assert_int(s.standing[0]).is_equal(-1)
	assert_bool(s.clear_standing(0)).is_false()


func test_standing_routes_are_saved_and_loaded() -> void:
	var s := galaxy(["standing_orders"])
	s.set_standing(0, 4)
	s.step(0.1)
	var again := LaneBoard.on(Survey.new())
	again.load_from(s.save)
	assert_int(again.standing[0]).is_equal(4)


func test_a_route_to_a_body_we_own_reinforces_it() -> void:
	var s := galaxy(["standing_orders"])
	s.raid_next = 1.0e9
	full(s, 1)
	s.set_standing(1, 0)
	s.step(Survey.AUTO_PERIOD)
	run_until(s, func() -> bool: return s.fleets.is_empty(), 20.0)
	assert_float(s.drones[0]).is_greater_equal(floorf(s.hire_rate(1)) - 1.0)


func test_the_overflow_switch_off_stops_automatic_sends_and_a_full_body_stops_hiring() -> void:
	var s := galaxy(["standing_orders"])
	s.raid_next = 1.0e9
	full(s, 1)
	s.set_standing(1, 2)
	s.save.survey_autopilot = false
	s.step(Survey.AUTO_PERIOD)
	assert_int(s.fleets.size()).is_equal(0)
	assert_float(s.drones[1]).is_equal_approx(s.hire_cap(1), 1e-6)
	assert_bool(s.send(1, 2, 0.5)).is_true()  # Hand orders still go.
	s.save.survey_autopilot = true
	s.drones[1] = s.hire_cap(1)
	s.step(Survey.AUTO_PERIOD)
	assert_int(s.fleets.filter(func(f: Survey.Fleet) -> bool: return not f.hand).size()).is_greater(0)


func test_each_expedited_transit_step_cuts_the_travel_time_by_at_least_a_quarter() -> void:
	var save := SaveGame.new()
	for step in 4:
		save.survey_tree["transit"] = step
		var was := 1.0 / Survey.flight_speed(save)
		save.survey_tree["transit"] = step + 1
		assert_float(1.0 / Survey.flight_speed(save)).is_less_equal(was * 0.75)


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
	assert_float(again.drones[1]).is_equal(s.drones[1])  # What the conversion left of the intern.


func test_the_solar_system_seals_at_ten_of_its_thirteen_bodies_with_the_sun_among_them() -> void:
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


# ---------------------------------------------------------------- GALAXY

const GalaxyBoard := preload("res://tests/entities/telescope/galaxy_board.gd")
## The lane rules run on a small 16-node lane board (the GALAXY before 2026-11-28); the board's own
## rules (weight, ladder, topology) on the real 38-node one.
const LaneBoard := preload("res://tests/entities/telescope/lane_board.gd")


## A survey on a launched save with `cards` stamped, its GALAXY board opened (home ours, empty).
func galaxy(cards: Array[String] = [], taught := true) -> Survey:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.stamped = PackedStringArray(cards)
	if taught:  # OVERFLOW's lesson done (it locks the board while it runs).
		save.tooltips_seen.append(Survey.OVERFLOW_SEEN)
	save.coins = 1_000_000_000_000_000  # Hand sends cost from GALAXY on (Survey.send_price).
	save.findings = 1_000_000_000
	save.findings_limit = 2_000_000_000
	var s := watched(LaneBoard.on(Survey.new()))
	s.load_from(save)
	s._start(1)
	s.write(save)
	s.strike_owned = 0  # The 16-body lane board never reaches 20: strike from the start.
	return s


## Makes body i ours and full (its cap of interns), the replication clause stamped.
func full(s: Survey, i: int) -> void:
	if not s.save.stamped.has("replication_clause"):
		s.save.stamped.append("replication_clause")
	own(s, [i])
	s.drones[i] = s.hire_cap(i)


## Makes `bodies` ours with `garrison` drones each.
func own(s: Survey, bodies: Array, garrison := 0.0) -> void:
	for i: int in bodies:
		s.owner[i] = Survey.OURS
		s.resist[i] = 0.0
		s.drones[i] = garrison


func on_tape(s: Survey, text: String) -> bool:
	return tape_count(s, text) > 0


func tape_count(s: Survey, text: String) -> int:
	return tape_lines(s).filter(func(line: String) -> bool: return line.contains(text)).size()


## The GALAXY board's Planets, as the scene authors them.
func galaxy_planets() -> Array:
	var planets := []
	for i in GalaxyBoard.TITLE.size():
		var p: Planet = auto_free(Planet.new())
		p.index = i
		p.title = GalaxyBoard.TITLE[i]
		p.mass = GalaxyBoard.mass(i)
		p.r0 = GalaxyBoard.r0(i)
		p.lanes.assign(GalaxyBoard.LANES[i])
		planets.append(p)
	return planets


func test_the_galaxy_board_weighs_exactly_its_tier() -> void:
	var total := 0.0
	for i in GalaxyBoard.TITLE.size():
		total += GalaxyBoard.mass(i)
	assert_float(total / GalaxyBoard.TOTAL).is_equal_approx(1.0, 1e-12)


func test_each_capture_step_on_the_galaxy_is_two_to_five_times_the_last_from_1e5_to_central_filings_3e20() -> void:
	var ranks := Array(GalaxyBoard.RANK).filter(func(r: int) -> bool: return r >= 0)
	ranks.sort()
	for k in range(1, ranks.size()):  # Twice a rank, or twice that over a trimmed body's rank (2026-12-20).
		assert_int(ranks[k] - ranks[k - 1]).is_between(1, 2)
		var a := GalaxyBoard.RANK.find(ranks[k - 1])
		var b := GalaxyBoard.RANK.find(ranks[k])
		assert_float(GalaxyBoard.r0(b) / GalaxyBoard.r0(a)).is_between(2.0, 5.0)
	assert_int(ranks[-1]).is_equal(46)
	assert_float(GalaxyBoard.r0(GalaxyBoard.BOSS)).is_equal_approx(3.0e20, 1e9)
	assert_float(GalaxyBoard.r0(GalaxyBoard.RANK.find(0))).is_equal_approx(1.0e5, 1e-6)


func test_the_galaxy_has_38_nodes_and_home_four_lanes() -> void:
	assert_int(GalaxyBoard.TITLE.size()).is_equal(38)  # 48 until 2026-12-20: 20% fewer bodies, the same per body.
	assert_int(GalaxyBoard.LANES[0].size()).is_equal(4)


## Every node reachable from `from` without passing `blocked`.
func _reach(from: int, blocked: Array) -> Array:
	var seen := [from]
	var edge := [from]
	while not edge.is_empty():
		var next := []
		for i: int in edge:
			for j: int in GalaxyBoard.LANES[i]:
				if not seen.has(j) and not blocked.has(j):
					seen.append(j)
					next.append(j)
		edge = next
	return seen


func test_only_the_two_core_accounts_lead_to_central_filing_and_only_from_norma_and_scutum() -> void:
	assert_array(GalaxyBoard.LANES[GalaxyBoard.BOSS]).contains_exactly_in_any_order(GalaxyBoard.CORE)
	assert_bool(_reach(0, GalaxyBoard.CORE).has(GalaxyBoard.BOSS)).is_false()  # Two chokepoints.
	for c: int in GalaxyBoard.CORE:
		for j: int in GalaxyBoard.LANES[c]:
			var title: String = GalaxyBoard.TITLE[j]
			assert_bool(title.begins_with("TOMATO") or title.begins_with("SPUDUM") or title.begins_with("CORN")
					or title == "CENTRAL FENNELING").override_failure_message(title).is_true()


func test_the_galaxy_ends_only_once_all_thirty_eight_bodies_are_ours() -> void:
	var s := Survey.new()
	s.load_from(_galaxy_start())
	s.load_board(galaxy_planets())
	s.step(0.0)
	assert_int(s.seal_needs()).is_equal(38)
	own(s, range(1, 38))
	s.owner[1] = Survey.GREY
	assert_bool(s.can_seal()).is_false()  # 37 of 38, CENTRAL FENNELING among them.
	own(s, [1])
	assert_bool(s.can_seal()).is_true()


func test_the_universe_ends_only_once_all_seventy_three_clusters_are_ours() -> void:
	var s := universe([])
	assert_int(s.seal_needs()).is_equal(73)
	own(s, range(1, 73))
	s.owner[RING_0] = Survey.GREY  # A small one: every holding is signed off.
	assert_bool(s.can_seal()).is_false()
	own(s, [RING_0])
	assert_bool(s.can_seal()).is_true()


## A save past the launch whose survey opens GALAXY at its first step.
func _galaxy_start() -> SaveGame:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 1
	return save


func test_every_galaxy_lane_runs_both_ways() -> void:
	for i in GalaxyBoard.LANES.size():
		for j: int in GalaxyBoard.LANES[i]:
			assert_bool(GalaxyBoard.LANES[j].has(i)).override_failure_message("%d-%d" % [i, j]).is_true()


func test_a_drag_routes_only_through_bodies_we_own() -> void:
	var s := galaxy()
	own(s, [1])
	assert_array(Array(s.route(0, 2))).is_equal([0, 1, 2])
	assert_bool(s.route(0, 3).is_empty()).is_true()  # PEA-SEUS B is grey: no way through it.
	own(s, [4, 5])
	assert_array(Array(s.route(0, 6))).is_equal([0, 4, 5, 6])


func test_a_grey_target_with_no_owned_path_is_refused_with_no_standing() -> void:
	var s := galaxy()
	s.drones[0] = 10.0
	assert_bool(s.reachable(0, 2)).is_false()
	assert_bool(s.send(0, 2)).is_false()
	assert_str(s.refused).is_equal(Survey.NO_STANDING)
	assert_bool(s.send(0, 1)).is_true()
	assert_array(Array(s.fleets[0].path)).is_equal([0, 1])


func test_a_galaxy_flight_takes_its_hops_along_the_lanes() -> void:
	var s := galaxy()
	own(s, [1])
	assert_float(s.flight_time(0, 1)).is_equal_approx(Survey.HOP[1] / Survey.flight_speed(s.save, 1), 1e-9)
	assert_float(s.flight_time(0, 2)).is_equal_approx(2.0 * Survey.HOP[1] / Survey.flight_speed(s.save, 1), 1e-9)


func test_interns_fly_at_a_third_of_the_old_speed_before_any_upgrade() -> void:
	var save := SaveGame.new()
	assert_float(1.0 / Survey.flight_speed(save, 0)).is_equal_approx(3.0 / 0.07, 0.01)  # 42.9 s across SYSTEM, was 14.3.


func test_each_zoom_out_tier_halves_the_flight_speed() -> void:
	var save := SaveGame.new()
	assert_float(Survey.flight_speed(save, 1)).is_equal_approx(Survey.flight_speed(save, 0) / 2.0, 1e-12)
	assert_float(Survey.flight_speed(save, 2)).is_equal_approx(Survey.flight_speed(save, 1) / 2.0, 1e-12)
	assert_float(Survey.HOP[1] / Survey.flight_speed(save, 1)).is_equal_approx(18.0, 0.01)  # A GALAXY lane hop, was 3 s.
	assert_float(Survey.HOP[2] / Survey.flight_speed(save, 2)).is_equal_approx(36.0, 0.01)  # A UNIVERSE one.
	save.survey_tree["transit"] = 1
	assert_float(Survey.HOP[1] / Survey.flight_speed(save, 1)).is_equal_approx(12.0, 0.01)  # EXPEDITED TRANSIT I: a third shorter.


func test_crossing_the_galaxy_edge_to_edge_takes_over_twenty_seconds_at_base() -> void:
	var s := GalaxyBoard.on(Survey.new())
	s.load_from(SaveGame.new())
	s._start(1)
	for i in s.size():
		s.owner[i] = Survey.OURS
	var longest := 0.0
	for i in s.size():
		for j in s.size():
			if i != j:
				longest = maxf(longest, s.flight_time(i, j))
	assert_float(longest).is_greater(20.0)


func test_drift_grows_with_points_bought_not_points_allocated() -> void:
	var banks: Array[float] = []
	for spec: Dictionary in [{}, {speed = 2}, {replication = 1, conversion = 1}]:
		var s := galaxy()
		s.save.autonomy_bought = 2
		s.save.spec = spec
		s.drones[0] = 1000.0
		s.step(1.0)
		banks.append(s.save.drift_bank)
	assert_float(banks[0]).is_equal_approx(1000.0 * 1e-3 * pow(2.0, 1.2), 1e-6)
	assert_float(banks[1]).is_equal(banks[0])
	assert_float(banks[2]).is_equal(banks[0])
	var one := galaxy()
	one.save.autonomy_bought = 1
	one.drones[0] = 1000.0
	one.step(1.0)
	assert_float(one.save.drift_bank).is_equal(0.0)


## A galaxy past its scripted first walkout: home 900 drones, PEA-SEUS A (1) 300, SAGITTARADISH A (4,
## the top producer) empty, drift bank `bank`.
func walking(bank: float) -> Survey:
	var s := galaxy()
	s.save.autonomy_bought = 2
	s.save.walkouts = 1
	s.save.drift_bank = bank
	s.drones[0] = 900.0
	own(s, [1], 300.0)
	own(s, [4])
	return s


func test_a_walkout_takes_the_drift_bank_but_never_more_than_fifteen_percent_of_the_fleet() -> void:
	var s := walking(5000.0)
	run_until(s, func() -> bool: return s.save.walkouts == 2, 20.0)
	assert_float(s.drones[1]).is_equal_approx(0.15 * 1200.0, 1.0)  # The walkers stay on the body, on strike.
	var small := walking(70.0)
	run_until(small, func() -> bool: return small.save.walkouts == 2, 20.0)
	var walked := small.drones[1]
	assert_float(walked).is_greater(70.0)  # The bank keeps growing during the warning.
	assert_float(walked).is_less(0.15 * 1200.0)
	assert_float(small.save.drift_bank).is_equal(0.0)


func test_no_walkout_is_announced_with_two_wars_open() -> void:
	var s := walking(5000.0)
	for i: int in [2, 5]:
		s.owner[i] = Survey.UNAFFILIATED
		s.since[i] = 0.0
	s.step(11.0)
	assert_float(s.walk_at).is_equal(-1.0)
	assert_bool(on_tape(s, "WORKS COUNCIL")).is_false()
	s.owner[5] = Survey.GREY
	s.step(0.1)
	assert_float(s.walk_at).is_greater(0.0)


func test_no_strike_comes_before_we_own_seventeen_bodies_and_the_bank_waits_till_then() -> void:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.tooltips_seen.append(Survey.OVERFLOW_SEEN)
	save.autonomy_bought = 2
	save.walkouts = 1
	var s := watched(Survey.new())
	s.load_board(galaxy_planets())  # The real 38-body GALAXY.
	s.load_from(save)
	s._start(1)
	s.drones[0] = 900.0
	own(s, range(1, Survey.STRIKE_OWNED - 1), 300.0)  # 16 with home.
	s.save.drift_bank = 0.0
	s.step(30.0)
	assert_int(Survey.STRIKE_OWNED).is_equal(17)
	assert_int(s.owner.count(Survey.OURS)).is_equal(16)
	assert_float(s.walk_at).is_equal(-1.0)
	assert_float(s.save.drift_bank).is_equal(0.0)
	s.save.drift_bank = 5000.0
	s.step(1.0)
	assert_float(s.walk_at).is_equal(-1.0)  # A full bank, still no works council.
	own(s, [Survey.STRIKE_OWNED - 1], 300.0)  # The 17th.
	s.step(0.1)
	assert_float(s.walk_at).is_greater(0.0)


## Three grievances next to garrisons of ours: PEA-SEUS B (2), 5 and 7, each with staff to raid.
func three_wars() -> Survey:
	var s := galaxy()
	own(s, [1, 4, 6, 8, 3], 200.0)
	for i: int in [2, 5, 7]:
		s.owner[i] = Survey.UNAFFILIATED
		s.drones[i] = 40.0
		s.since[i] = 0.0
	return s


func test_raids_come_one_at_a_time_never_two_at_once() -> void:
	var s := three_wars()
	var at: Array[float] = []
	s.fought.connect(func(f: Survey.Fight) -> void: at.append(f.at))
	for k in 4000:
		s.step(0.05)
		for i: int in [2, 5, 7]:
			s.drones[i] = 40.0
		assert_int(s.raid_targets().size()).is_less_equal(1)
	assert_int(at.size()).is_greater(3)
	for k in range(1, at.size()):
		assert_float(at[k] - at[k - 1]).is_greater_equal(Survey.RAID_GAP)


func test_raids_come_less_often_than_one_per_grievance_every_twenty_seconds() -> void:
	var s := three_wars()
	var n := [0]
	s.fought.connect(func(_f: Survey.Fight) -> void: n[0] += 1)
	for k in 2400:  # 120 s
		s.step(0.05)
		for i: int in [2, 5, 7]:
			s.drones[i] = 40.0
	assert_int(n[0]).is_between(2, 3)  # It was 3 a grievance every 60 s: 18 here.


func test_an_old_save_with_three_wars_raids_only_from_the_first_two() -> void:
	var s := three_wars()
	s.write(s.save)
	var loaded := LaneBoard.on(Survey.new())
	loaded.load_from(s.save)
	var from := {}
	loaded.fought.connect(func(f: Survey.Fight) -> void: from[f.from] = true)
	for k in 6000:
		loaded.step(0.05)
		for i: int in [2, 5, 7]:
			loaded.drones[i] = 40.0
	assert_int(loaded.owner.count(Survey.UNAFFILIATED)).is_equal(3)
	assert_array(from.keys()).contains_exactly_in_any_order([2, 5])


func test_a_works_council_never_walks_out_within_twenty_seconds_of_a_raid() -> void:
	var s := walking(0.0)  # An empty bank: no council until the raid is fought.
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 40.0
	s.raid_next = s.time + 0.1
	s.step(0.2)
	assert_float(s.last_raid).is_equal_approx(s.time, 0.2)
	var raid := s.last_raid
	s.save.drift_bank = 5000.0
	run_until(s, func() -> bool: return s.walk_at >= 0.0, 60.0)
	assert_float(s.walk_at).is_greater(0.0)
	assert_float(s.walk_at - raid).is_greater_equal(Survey.RAID_GAP - 1e-6)
	assert_float(s.raid_next - s.walk_at).is_greater_equal(Survey.RAID_GAP - 1e-6)


func test_walkouts_come_at_least_forty_five_seconds_apart() -> void:
	var s := walking(5000.0)
	s.step(1.0)
	s.walk_at = -1.0
	s.last_walk = s.time - 40.0
	s.step(4.9)
	assert_float(s.walk_at).is_equal(-1.0)
	s.step(0.2)
	assert_float(s.walk_at).is_greater(0.0)


func test_a_walkout_puts_the_body_itself_on_strike_and_its_loyal_staff_fly_to_our_nearest_body() -> void:
	var s := walking(5000.0)
	run_until(s, func() -> bool: return s.save.walkouts == 2, 20.0)
	assert_int(s.owner[1]).is_equal(Survey.STRIKING)
	assert_int(s.owner.count(Survey.UNAFFILIATED)).is_equal(0)  # Not hostile yet.
	assert_float(s.since[1]).is_equal_approx(s.time, 0.06)
	var loyal := s.fleets.filter(func(f: Survey.Fleet) -> bool: return f.source == 1)
	assert_int(loyal.size()).is_equal(1)
	assert_int(loyal[0].target).is_equal(0)  # PEA-SEUS A's nearest body of ours: home.
	assert_float(loyal[0].count).is_equal(floorf(300.0 - 0.15 * 1200.0))


func test_a_body_on_strike_hires_nobody_and_its_walkers_are_not_our_fleet() -> void:
	var s := walking(5000.0)
	s.save.stamped.append("replication_clause")
	run_until(s, func() -> bool: return s.save.walkouts == 2, 20.0)
	var walkers := s.drones[1]
	s.step(1.0)
	assert_float(s.drones[1]).is_equal(walkers)
	assert_int(s.hiring_state(1)).is_equal(Planet.HIRE_NONE)
	var ours := 0.0
	for f in s.fleets:
		ours += f.count
	for i in s.owner.size():
		ours += s.drones[i] if i != 1 else 0.0
	assert_float(s.fleet_total()).is_equal_approx(ours, 1e-6)


func test_a_walkout_never_picks_home_or_the_top_producer() -> void:
	var s := walking(5000.0)
	s.drones[0] = 10000.0
	own(s, [4], 5000.0)
	own(s, [7], 9000.0)  # SPUDUM-CENTAURUS A: the largest r0, the top producer.
	s.step(0.1)
	assert_int(s.walk_from).is_equal(4)


func test_the_first_walkout_is_scripted_at_the_second_point() -> void:
	var s := galaxy()
	s.drones[0] = 1000.0
	own(s, [1], 500.0)
	own(s, [4], 50.0)
	s.save.autonomy_bought = 1
	s.step(1.0)
	assert_float(s.walk_at).is_equal(-1.0)
	s.save.autonomy_bought = 2
	s.step(0.1)
	assert_int(s.walk_from).is_equal(1)  # The smallest body we own with staff to walk.
	assert_bool(on_tape(s, "WORKS COUNCIL FORMING AT PEA-SEUS A")).is_true()
	s.step(Survey.WALK_WARN - 0.2)
	assert_int(s.save.walkouts).is_equal(0)  # The usual warning.
	s.step(0.3)
	assert_int(s.save.walkouts).is_equal(1)
	assert_float(s.drones[1]).is_equal_approx(0.15 * 1550.0, 1.0)  # The walkers, on strike there.
	assert_int(s.owner[1]).is_equal(Survey.STRIKING)


func test_raids_never_hit_home() -> void:
	var s := galaxy()
	s.drones[0] = 10.0
	s.owner[1] = Survey.UNAFFILIATED
	s.drones[1] = 100.0
	s.step(Survey.RAID_EVERY)
	assert_float(s.drones[0]).is_equal(10.0)
	assert_float(s.drones[1]).is_equal(100.0)
	own(s, [4], 5.0)
	s.step(Survey.RAID_EVERY)
	assert_float(s.drones[0]).is_equal(10.0)
	assert_int(s.save.battles_lost).is_equal(1)


## Raiders: PEA-SEUS B (2) UNAFFILIATED with 100 drones next to PEA-SEUS A (1, ours) with `garrison`.
func raided(garrison: float, cards: Array[String] = []) -> Survey:
	var s := galaxy(cards)
	own(s, [1], garrison)
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 100.0
	return s


func test_a_winning_raid_costs_drones_but_never_the_body() -> void:
	var s := raided(10.0)
	s.step(Survey.RAID_EVERY)
	assert_int(s.owner[1]).is_equal(Survey.OURS)
	assert_float(s.drones[1]).is_equal(0.0)
	assert_int(s.save.battles_lost).is_equal(1)


func test_winning_raiders_go_back_to_their_body() -> void:
	var s := raided(10.0)
	s.step(Survey.RAID_EVERY)
	assert_float(s.drones[2]).is_equal_approx(50.0 + Survey.kept(50.0, 50.0 * 1.75, 10.0), 1e-9)


func test_unaffiliated_drones_fight_at_one_point_seven_five_each_and_never_replicate() -> void:
	var s := galaxy(["replication_clause"])
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 10.0
	s.step(5.0)
	assert_float(s.drones[2]).is_equal(10.0)
	s._clash(2, 5.0, true)  # 5 against 17.5: lost.
	assert_int(s.owner[2]).is_equal(Survey.UNAFFILIATED)
	assert_float(s.drones[2]).is_equal_approx(10.0 * 17.5 / 22.5, 1e-9)
	s.drones[2] = 10.0
	s._clash(2, 70.0, true)  # 70 against 17.5: won, keeping 70 / 87.5 of the 70.
	assert_int(s.owner[2]).is_equal(Survey.GREY)
	assert_float(s.drones[2]).is_equal_approx(56.0, 1e-9)


func test_a_fleet_landing_on_a_grievance_fights_it() -> void:
	var s := galaxy()
	own(s, [1])
	s.drones[0] = 40.0
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 5.0
	s.send(0, 2, 0.5)
	while not s.fleets.is_empty():  # Lands on the tick it arrives (no conversion step after it yet).
		s.step(0.01)
	assert_int(s.owner[2]).is_equal(Survey.GREY)
	assert_float(s.drones[2]).is_equal_approx(Survey.kept(20.0, 20.0, 5.0 * 1.75), 0.05)  # Less what one tick of conversion spends.
	assert_int(s.save.battles_won).is_equal(1)


func test_only_assertiveness_points_make_interns_fight_harder_never_speed_or_conversion() -> void:
	var save := SaveGame.new()
	save.spec = {speed = 4, conversion = 2}
	assert_float(Survey.strength(save)).is_equal(1.0)
	save.stamped = PackedStringArray(["agile"])
	save.survey_tree["crossfunc"] = 1
	assert_float(Survey.strength(save)).is_equal(1.0)
	assert_int(Survey.spec_points(save, "combat")).is_equal(0)


func test_each_assertiveness_point_adds_a_tenth_then_more_after_agile_and_cross_functional() -> void:
	var save := SaveGame.new()
	save.spec = {combat = 4}
	assert_float(Survey.strength(save)).is_equal_approx(1.4, 1e-9)
	save.stamped = PackedStringArray(["agile"])
	assert_float(Survey.strength(save)).is_equal_approx(1.6, 1e-9)
	save.survey_tree["crossfunc"] = 1
	assert_float(Survey.strength(save)).is_equal_approx(2.0, 1e-9)
	save.survey_tree["hazard"] = 1
	assert_float(Survey.strength(save)).is_equal_approx(2.5, 1e-9)


func test_a_retaken_body_needs_only_a_quarter_of_its_resistance() -> void:
	var s := galaxy()
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 1.0
	s._clash(2, 10.0, true)
	assert_float(s.resist[2]).is_equal(0.25 * LaneBoard.r0(2))
	assert_float(s.since[2]).is_equal(-1.0)


func test_every_battle_is_a_numbered_incident_counting_up_from_four_thousand_one_hundred_and_seventeen() -> void:
	var s := galaxy()  # No card first: the very first battle is filed.
	for k in 2:
		s.owner[2] = Survey.UNAFFILIATED
		s.drones[2] = 0.0
		s._clash(2, 10.0, true)
	assert_bool(on_tape(s, "INCIDENT 4,117: ")).is_true()
	assert_bool(on_tape(s, "INCIDENT 4,118: ")).is_true()
	assert_int(s.save.incident_number).is_equal(4119)
	var line: String = tape_lines(s)[-1]
	assert_bool(Survey.INCIDENT_NAMES.any(func(n: String) -> bool: return line.contains(tr(n)))).is_true()


func test_an_incident_number_is_grouped_the_way_the_language_writes_thousands() -> void:
	assert_str(Survey.grouped(4117, "en")).is_equal("4,117")
	assert_str(Survey.grouped(4117, "de")).is_equal("4.117")
	assert_str(Survey.grouped(1234567, "de")).is_equal("1.234.567")
	assert_str(Survey.grouped(999, "de")).is_equal("999")
	assert_str(Survey.grouped(4117, "fr")).is_equal("4.117")  # A decimal-comma language never groups with a comma.
	assert_str(Survey.grouped(4117, "ja")).is_equal("4,117")


func test_an_even_split_of_replication_and_conversion_beats_putting_all_points_in_one() -> void:
	var even := SaveGame.new()
	even.stamped = PackedStringArray(["replication_clause"])
	even.spec = {replication = 4, conversion = 4}
	var lopsided := SaveGame.new()
	lopsided.stamped = even.stamped
	lopsided.spec = {replication = 8}
	var pace := func(save: SaveGame) -> float: return Survey.build_rate(save, 1.0) * Survey.conversion_rate(save)
	assert_float(pace.call(even)).is_greater(pace.call(lopsided))


func test_speed_points_make_drones_fly_faster() -> void:
	var save := SaveGame.new()
	save.spec = {speed = 2}
	assert_float(Survey.flight_speed(save)).is_equal_approx(Survey.SPEED * 1.5, 1e-12)


func test_overflow_never_starts_a_fight_only_the_players_drags_do() -> void:
	var s := galaxy(["standing_orders"])
	s.raid_next = 1.0e9
	full(s, 1)
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 1.0  # A sure win: still not the autopilot's to start.
	s.set_standing(1, 2)
	for k in 4:
		s.step(Survey.AUTO_PERIOD)
	assert_int(s.fleets.size()).is_equal(0)
	assert_int(s.save.battles_won + s.save.battles_lost).is_equal(0)


## tools/survey_sim.py: a walkout picketing a route's target met ~100 small OVERFLOW fleets in the air,
## each fighting alone and losing (lost battles 59 -> 119 after the GALAXY trim; 8 with this rule).
func test_an_overflow_fleet_picketed_while_it_flew_turns_back_without_a_fight() -> void:
	var s := galaxy(["standing_orders"])
	s.raid_next = 1.0e9
	own(s, [1])
	s.drones[1] = 10.0
	s._dispatch(1, 2, 10.0, false)
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 50.0
	for k in 400:
		if s.fleets.is_empty():
			break
		s.step(0.1)
	assert_int(s.fleets.size()).is_equal(0)
	assert_int(s.save.battles_won + s.save.battles_lost).is_equal(0)
	assert_float(s.drones[2]).is_equal(50.0)
	assert_float(s.drones[1]).is_greater_equal(10.0)


func test_a_route_to_a_body_rivals_hold_pauses_and_runs_again_once_it_is_won_back() -> void:
	var s := galaxy(["standing_orders"])
	s.raid_next = 1.0e9
	full(s, 1)
	s.set_standing(1, 2)
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 5.0
	assert_bool(s.route_paused(1)).is_true()
	s.step(Survey.AUTO_PERIOD)
	assert_int(s.fleets.size()).is_equal(0)
	assert_int(s.standing[1]).is_equal(2)  # The route stays drawn.
	s.owner[2] = Survey.GREY
	s.drones[2] = 0.0
	assert_bool(s.route_paused(1)).is_false()
	s.step(Survey.AUTO_PERIOD)
	assert_int(s.fleets.size()).is_equal(1)


func test_a_body_about_to_be_raided_keeps_its_garrison_from_overflow() -> void:
	var s := galaxy(["standing_orders"])
	full(s, 1)
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 40.0
	s.set_standing(1, 0)
	s.raid_next = s.time + Survey.AUTO_PERIOD + 1.0  # The raid on PEA-SEUS A is a second off.
	s.step(Survey.AUTO_PERIOD)
	assert_bool(s.raid_targets().has(1)).is_true()
	assert_int(s.fleets.filter(func(f: Survey.Fleet) -> bool: return f.source == 1).size()).is_equal(0)


func test_an_even_fight_is_a_coin_toss_and_a_bigger_force_wins_more_often() -> void:
	var save := SaveGame.new()
	assert_float(Survey.win_chance(save, 17.5, 10.0)).is_equal_approx(0.5, 1e-9)  # 17.5 against 10 at 1.75 each.
	assert_float(Survey.odds(1.5, 1.0)).is_equal_approx(0.8, 0.02)
	assert_float(Survey.odds(2.0, 1.0)).is_equal_approx(0.92, 0.01)
	assert_float(Survey.odds(3.0, 1.0)).is_greater(0.97)
	var was := 0.0
	for k in range(1, 60):
		var p := Survey.odds(k * 0.1, 1.0)
		assert_float(p).is_greater(was)  # Every extra intern helps.
		was = p
	assert_float(Survey.odds(100.0, 1.0)).is_greater(0.999999)  # Overwhelming force is as good as sure.
	assert_float(Survey.odds(0.0, 1.0)).is_equal(0.0)
	assert_float(Survey.odds(1.0, 0.0)).is_equal(1.0)


func test_hazard_pay_and_assertiveness_raise_the_odds_of_the_same_send() -> void:
	var save := SaveGame.new()
	var plain := Survey.win_chance(save, 17.5, 10.0)
	save.spec = {combat = 2}
	assert_float(Survey.win_chance(save, 17.5, 10.0)).is_greater(plain)


func test_the_same_save_rolls_the_same_fights_and_a_reload_never_rerolls_one() -> void:
	var outcomes := func(seed_value: int) -> Array:
		var s := galaxy()
		s.save.fight_seed = seed_value
		var out := []
		for k in 40:
			s.owner[2] = Survey.UNAFFILIATED
			s.drones[2] = 10.0
			s._clash(2, 17.5, true)  # A coin toss each time.
			out.append(s.owner[2] == Survey.GREY)
		return out
	var first: Array = outcomes.call(7)
	assert_array(outcomes.call(7)).is_equal(first)
	assert_bool(first.has(true) and first.has(false)).is_true()  # Luck: some even fights won, some lost.
	assert_array(outcomes.call(8)).is_not_equal(first)  # Another game, other luck.
	# Saved just before an even fight and loaded again: the same fight, the same roll, every time.
	for seed_value in 10:
		var s := galaxy()
		s.save.fight_seed = seed_value
		s.owner[2] = Survey.UNAFFILIATED
		s.drones[2] = 10.0
		s.write(s.save)
		var saved: SaveGame = s.save.duplicate(true)
		s._clash(2, 17.5, true)
		var again := galaxy()
		again.load_from(saved)
		again._clash(2, 17.5, true)
		assert_int(again.owner[2]).is_equal(s.owner[2])


func test_a_new_game_draws_its_own_fight_luck() -> void:
	var seeds := {}
	for k in 4:
		seeds[SaveManager._new_save().fight_seed] = true
	assert_int(seeds.size()).is_greater(1)


func test_the_winner_keeps_its_share_of_both_forces_and_the_loser_is_gone() -> void:
	var s := galaxy()
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 1.0  # 1.75 against 35: as good as sure.
	s._clash(2, 35.0, true)
	assert_int(s.owner[2]).is_equal(Survey.GREY)
	assert_float(s.drones[2]).is_equal_approx(35.0 * 35.0 / 36.75, 1e-9)
	assert_float(Survey.kept(10.0, 1.0, 1.0)).is_equal(5.0)  # An even fight costs the winner half.
	assert_float(Survey.kept(10.0, 3.0, 1.0)).is_equal(7.5)  # A 3x edge a quarter.


func test_the_slip_asks_for_the_fewest_interns_that_win_nine_times_in_ten() -> void:
	var s := galaxy()
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 40.0
	var need := s.to_win(2)
	assert_float(Survey.win_chance(s.save, need, 40.0)).is_greater_equal(Survey.SURE)
	assert_float(Survey.win_chance(s.save, need - 1.0, 40.0)).is_less(Survey.SURE)


func test_on_the_galaxy_only_the_headcount_converts_and_the_rest_idle_overstaffed() -> void:
	var s := galaxy()
	var cap := Survey.headcount(s.save, s.r0(1))
	assert_float(cap).is_equal_approx(s.r0(1) / (Survey.CONVERT * Survey.SIEGE), 1e-6)
	s.drones[1] = cap * 3.0
	assert_float(s.working(1)).is_equal_approx(cap, 1e-6)
	assert_bool(s.overstaffed(1)).is_true()
	s.drones[1] = cap
	assert_bool(s.overstaffed(1)).is_false()


func test_a_siege_at_full_headcount_takes_eight_seconds_at_base() -> void:
	var s := galaxy()
	s.drones[1] = Survey.headcount(s.save, s.r0(1)) * 10.0
	var took := run_until(s, func() -> bool: return s.owner[1] == Survey.OURS, 30.0, 0.05)
	assert_float(took).is_equal_approx(Survey.SIEGE, 0.1)


func test_hostile_onboarding_raises_the_headcount_with_the_conversion_rate() -> void:
	var save := SaveGame.new()
	var base := Survey.headcount(save, 1.0e6)
	save.survey_tree["onboard"] = 2
	assert_float(Survey.headcount(save, 1.0e6) * Survey.conversion_mult(save)).is_equal_approx(base, 1e-6)


func test_the_system_and_the_universe_have_no_headcount() -> void:
	var s := survey(["survey_drone"])
	s.drones[1] = 1.0e6
	assert_float(s.working(1)).is_equal(1.0e6)
	assert_bool(s.overstaffed(1)).is_false()


func test_a_tape_line_that_names_a_body_flags_that_body_for_the_board() -> void:
	var s := galaxy()
	assert_int(s.flagged).is_equal(-1)
	s.owner[4] = Survey.UNAFFILIATED
	s.drones[4] = 10.0
	s._clash(4, 100.0, true, 0)  # A battle at the body fought over.
	assert_int(s.flagged).is_equal(4)
	assert_float(s.flagged_at).is_equal(s.time)


func test_an_overflow_route_records_each_send() -> void:
	var s := galaxy(["standing_orders"])
	s.raid_next = 1.0e9
	full(s, 1)
	assert_bool(s.set_standing(1, 2)).is_true()
	assert_bool(s.standing_fired.has(1)).is_false()
	s.step(Survey.AUTO_PERIOD)
	assert_float(float(s.standing_fired[1])).is_equal(s.time)


func test_an_old_sixteen_node_galaxy_save_reopens_the_tier_on_the_new_board_with_its_fleet() -> void:
	var old := galaxy()
	own(old, [1, 2], 40.0)
	old.drones[0] = 100.0
	old.owner[3] = Survey.UNAFFILIATED
	old.drones[3] = 500.0  # Pickets are not ours: they do not come along.
	old.write(old.save)
	var s := Survey.new()
	s.load_from(old.save)
	s.load_board(galaxy_planets())
	assert_int(s.tier).is_equal(1)
	assert_int(s.owner.size()).is_equal(38)
	assert_int(s.owner.count(Survey.OURS)).is_equal(1)
	assert_float(s.drones[0]).is_equal(180.0)
	assert_int(s.standing.size()).is_equal(38)
	assert_int(old.save.survey_owner.size()).is_equal(38)  # Written back at once.


## A GALAXY save on the 48-node board (before 2026-12-20), its body arrays as the save holds them.
func _galaxy_48_save() -> SaveGame:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 1
	save.survey_time = 300.0
	save.survey_raid_next = 320.0
	for k in 48:
		save.survey_owner.append(Survey.GREY)
		save.survey_resist.append(1000.0 + k)
		save.survey_drones.append(0.0)
		save.survey_standing.append(-1)
		save.survey_since.append(-1.0)
		save.survey_signoffs.append(0)
	save.survey_owner[0] = Survey.OURS
	save.survey_drones[0] = 100.0
	return save


func test_an_old_48_node_galaxy_save_keeps_every_body_left_where_it_now_sits() -> void:
	var save := _galaxy_48_save()
	for old in [33, 34, 45]:  # PEA-SEUS A, B and CORN ACCOUNTS A: ours.
		save.survey_owner[old] = Survey.OURS
		save.survey_resist[old] = 0.0
		save.survey_drones[old] = 10.0 * old
	save.survey_standing[33] = 34
	save.survey_owner[41] = Survey.UNAFFILIATED  # PEA-SEUS I (now 32): a grievance since 250 s.
	save.survey_since[41] = 250.0
	save.survey_drones[41] = 7.0
	save.survey_resist[47] = 5.0  # CENTRAL FENNELING, worn down.
	var s := Survey.new()
	s.load_from(save)
	s.load_board(galaxy_planets())
	assert_int(s.owner.size()).is_equal(38)
	for pair: Array in [[33, 25], [34, 26], [45, 35]]:
		assert_int(s.owner[pair[1]]).is_equal(Survey.OURS)
		assert_float(s.drones[pair[1]]).is_equal(10.0 * pair[0])
	assert_int(s.standing[25]).is_equal(26)  # The route follows both ends.
	assert_int(s.owner[32]).is_equal(Survey.UNAFFILIATED)
	assert_float(s.since[32]).is_equal(250.0)
	assert_float(s.resist[37]).is_equal(5.0)
	assert_float(s.resist[1]).is_equal(1001.0)  # Grey bodies keep how far they are worn down.
	assert_float(s.time).is_equal(300.0)  # The board runs on, not reopened.
	assert_float(s.raid_next).is_equal(320.0)
	assert_int(save.survey_owner.size()).is_equal(38)  # Written back at once.


func test_interns_on_a_trimmed_galaxy_body_go_home_and_its_pickets_walk_off() -> void:
	var save := _galaxy_48_save()
	save.survey_owner[7] = Survey.OURS  # SAGITTARADISH G: trimmed.
	save.survey_drones[7] = 40.0
	save.survey_drones[9] = 5.0  # On grey SAGITTARADISH I (trimmed), building.
	save.survey_owner[44] = Survey.UNAFFILIATED  # PEA-SEUS L: trimmed, a picket.
	save.survey_drones[44] = 500.0
	save.survey_standing[0] = 7  # A route to a trimmed body is dropped.
	save.survey_walk_from = 44
	save.survey_walk_at = 310.0
	var s := Survey.new()
	s.load_from(save)
	s.load_board(galaxy_planets())
	assert_float(s.drones[0]).is_equal(145.0)
	assert_int(s.standing[0]).is_equal(-1)
	assert_int(s.walk_from).is_equal(-1)
	assert_float(s.walk_at).is_equal(-1.0)
	assert_int(s.owner.count(Survey.UNAFFILIATED)).is_equal(0)


func test_the_trim_map_drops_ten_filler_bodies_and_keeps_home_the_core_and_the_boss() -> void:
	var kept := Survey.GALAXY_48.filter(func(k: int) -> bool: return k >= 0)
	assert_int(Survey.GALAXY_48.size()).is_equal(48)
	assert_array(kept).is_equal(range(38))  # In order, nothing doubled.
	assert_int(Survey.GALAXY_48[0]).is_equal(0)
	assert_array(Survey.GALAXY_48.slice(45)).is_equal([35, 36, 37])  # CORN ACCOUNTS A, B, CENTRAL FENNELING.


func test_a_sealed_old_galaxy_save_stays_sealed_on_the_new_board() -> void:
	var old := galaxy()
	old.sealed = true
	old.write(old.save)
	var s := Survey.new()
	s.load_from(old.save)
	s.load_board(galaxy_planets())
	assert_bool(s.sealed).is_true()
	assert_float(old.save.universe_owned / (100.0 * GalaxyBoard.TOTAL / 1e30)).is_equal_approx(1.0, 1e-9)  # The galaxy, no more.


func test_the_share_of_the_universe_goes_on_from_the_merged_stage_at_every_turn() -> void:
	var universe_scene := auto_free(load("res://entities/telescope/universe.tscn").instantiate()) as Universe
	var save := SaveGame.new()
	save.rocket_launched = true
	var s := Survey.new()
	s.load_from(save)
	s.load_board(universe_scene.board(0))
	s.tier_sealed.connect(func(tier: int) -> void: s.advance(universe_scene.board(tier + 1)))
	s.step(0.0)
	for worth: float in [SystemBoard.TOTAL, GalaxyBoard.TOTAL]:
		own(s, range(1, s.size()), 10.0)
		s.step(0.0)  # Seals and turns.
		s.step(0.0)
		assert_int(s.owner.count(Survey.OURS)).is_equal(1)
		assert_float(save.universe_owned / (100.0 * worth / 1e30)).is_equal_approx(1.0, 1e-6)
	assert_int(s.tier).is_equal(2)
	assert_int(s.size()).is_equal(73)
	assert_float(save.universe_owned).is_less(1e-9)  # 1 of 73.


func test_a_healed_save_counts_its_share_again_from_what_it_owns() -> void:
	var s := universe([])
	s.write(s.save)
	s.save.universe_owned = 100.0  # Counted whole at the turn, until migration 23.
	s.save.migration = 22
	UpgradeDesk.migrate(s.save)
	var again := UniverseBoard.on(Survey.new())
	again.load_from(s.save)
	again.step(0.0)
	assert_float(s.save.universe_owned / (100.0 * GalaxyBoard.TOTAL / 1e30)).is_equal_approx(1.0, 1e-6)


func test_a_save_whose_board_fits_is_left_alone() -> void:
	var s := galaxy()
	own(s, [1], 5.0)
	s.write(s.save)
	var again := Survey.new()
	again.load_from(s.save)
	var planets := []
	for i in LaneBoard.TITLE.size():
		var p: Planet = auto_free(Planet.new())
		p.index = i
		p.r0 = LaneBoard.r0(i)
		p.mass = LaneBoard.mass(i)
		p.lanes.assign(LaneBoard.LANES[i])
		planets.append(p)
	again.load_board(planets)
	assert_int(again.owner[1]).is_equal(Survey.OURS)
	assert_float(again.drones[1]).is_equal(5.0)


func test_a_strike_at_the_last_body_holds_the_galaxy_and_ending_it_closes_the_stage() -> void:
	var s := galaxy()
	own(s, range(1, LaneBoard.TITLE.size()))
	s.owner[12] = Survey.STRIKING
	s.since[12] = 0.0
	s.resist[12] = Survey.RESTORE
	s.drones[12] = 5.0
	s.step(0.1)
	assert_bool(s.sealed).is_false()  # Every other body is ours, the boss too.
	s._restore(12)
	s.step(0.1)
	assert_bool(s.sealed).is_true()


func test_a_hostile_body_holds_the_galaxy_however_short_the_grievance() -> void:
	var s := galaxy()
	own(s, range(1, LaneBoard.TITLE.size()))
	s.owner[12] = Survey.UNAFFILIATED
	s.since[12] = s.time
	assert_bool(s.can_seal()).is_false()


func test_the_merger_sets_converted_to_the_tier_total() -> void:
	var s := galaxy()
	own(s, range(1, LaneBoard.TITLE.size()))
	s.step(0.1)
	assert_bool(s.sealed).is_true()
	assert_float(s.converted() / LaneBoard.TOTAL).is_equal_approx(1.0, 1e-12)
	assert_float(s.save.universe_owned / (100.0 * 5e17 / 1e30)).is_equal_approx(1.0, 1e-12)
	assert_bool(on_tape(s, "ABSORBED IN THE MERGER")).is_true()


func test_the_whole_fleet_carries_over_as_home_garrison_at_a_tier_turn() -> void:
	var s := survey(["survey_drone"])
	s.drones[0] = 150.0
	own(s, [1], 50.0)
	s.send(0, 2)  # 75 in flight.
	s.advance(galaxy_planets())
	assert_int(s.tier).is_equal(1)
	assert_int(s.size()).is_equal(38)
	assert_float(s.drones[0]).is_equal(200.0)
	assert_int(s.owner.count(Survey.OURS)).is_equal(1)
	assert_int(s.owner.count(Survey.GREY)).is_equal(37)
	assert_bool(s.fleets.is_empty()).is_true()
	assert_bool(s.sealed).is_false()


func test_a_sealed_tier_turns_to_the_next_board_through_its_signal() -> void:
	var s := survey()
	var planets := galaxy_planets()
	var seen: Array[int] = []
	s.tier_sealed.connect(func(tier: int) -> void:
		seen.append(tier)
		s.advance(planets))
	for i in range(1, 13):
		s.owner[i] = Survey.OURS
	s.step(0.1)
	assert_array(seen).is_equal([0])
	assert_int(s.tier).is_equal(1)
	assert_int(s.save.survey_tier).is_equal(1)
	assert_float(s.save.universe_owned).is_greater_equal(100.0 * SystemBoard.TOTAL / 1e30)


func test_a_sealed_board_files_only_once_across_a_reload() -> void:
	var s := galaxy()
	own(s, range(1, LaneBoard.TITLE.size()))
	s.step(0.1)
	var again := watched(LaneBoard.on(Survey.new()))
	again.load_from(s.save)
	assert_bool(again.sealed).is_true()
	var seen: Array[int] = []
	again.tier_sealed.connect(func(tier: int) -> void: seen.append(tier))
	again.step(0.1)
	again.step(0.1)
	assert_array(seen).is_equal([1])  # The turn is still owed, once.
	assert_int(tape_count(again, "ABSORBED IN THE MERGER")).is_equal(1)  # The merger is not filed twice.


func test_a_new_decimal_place_puts_no_line_on_the_tape() -> void:
	var s := galaxy()
	s.step(0.0)
	own(s, [1])  # PEA-SEUS A: 3.2 million Earths, a new place.
	var lines: Array[String] = []
	s.taped.connect(func(line: String) -> void: lines.append(line))
	s.step(0.0)
	assert_array(lines).is_empty()
	s._tape("INCIDENT")
	assert_array(lines).is_equal(["INCIDENT"])


func test_a_raid_on_an_empty_garrison_is_no_battle_and_prints_nothing() -> void:
	var s := raided(0.5)
	var lines := tape_lines(s).size()
	s.step(Survey.RAID_EVERY)
	assert_int(s.save.battles_lost + s.save.battles_won).is_equal(0)
	assert_int(tape_lines(s).size()).is_equal(lines)
	assert_float(s.drones[2]).is_equal(100.0)  # The raiders never left.


func test_no_works_council_forms_where_nobody_is_left_to_walk() -> void:
	var s := walking(5000.0)
	s.drones[1] = 0.5  # PEA-SEUS A: the only candidate (home and the top producer never walk).
	s.step(1.0)
	assert_float(s.walk_at).is_equal(-1.0)
	assert_bool(on_tape(s, "WORKS COUNCIL")).is_false()


func test_a_holding_won_back_keeps_its_resistance() -> void:
	var s := galaxy()
	s.board_r0[2] = 1e300  # A UNIVERSE holding: resistance only.
	s.owner[2] = Survey.UNAFFILIATED
	s.resist[2] = 7.0e299
	s.drones[2] = 1.0
	s._clash(2, 10.0, true)
	assert_int(s.owner[2]).is_equal(Survey.GREY)
	assert_float(s.resist[2]).is_equal(7.0e299)


# ---------------------------------------------------------------- UNIVERSE and THE HEAD OFFICE

const UniverseBoard := preload("res://tests/entities/telescope/universe_board.gd")
const BEETCO_262 := 1
const SMALLEST := 2  # VIRGOURD HOLDINGS, 1 shot, behind BEETCO_262.
const LARGEST := 28  # AUBERGINE CAPITAL (PARENT COMPANY), 3 shots, behind BEETCO 3526 (27).
const RING_0 := 29
const RING_6 := 35
const RING_7 := 36


## A survey on a launched save with `cards` stamped, its UNIVERSE board opened (home ours, empty).
func universe(cards: Array[String] = ["station_stalk"]) -> Survey:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.stamped = PackedStringArray(cards)
	save.coins = 1_000_000_000_000_000
	save.findings = 1_000_000_000
	save.findings_limit = 2_000_000_000
	var s := watched(UniverseBoard.on(Survey.new()))
	s.load_from(save)
	s._start(2)
	s.write(save)
	return s


## A UNIVERSE survey whose station is up and idle (its first directive skipped), holding `charge` s
## (a full base charge by default).
func station(cards: Array[String] = ["station_stalk"], charge := Survey.CHARGE) -> Survey:
	var s := universe(cards)
	s.save.station_commissioned = true
	s.station_charge = charge
	return s


func test_the_universe_board_weighs_exactly_its_tier() -> void:
	var total := 0.0
	for i in UniverseBoard.TITLE.size():
		total += UniverseBoard.mass(i)
	assert_float(total / UniverseBoard.TOTAL).is_equal_approx(1.0, 1e-12)


func test_universe_clusters_step_twenty_times_per_rank_and_no_two_share_a_resistance() -> void:
	var normal := 0
	var seen := {}
	for i in UniverseBoard.TITLE.size():
		if UniverseBoard.RANK[i] < 0:
			continue
		normal += 1
		var step := UniverseBoard.r0(i) / (1.0e17 * pow(20.0, UniverseBoard.RANK[i]))
		assert_float(step).override_failure_message(str(i)).is_greater_equal(1.0)
		assert_float(step).override_failure_message(str(i)).is_less(20.0)  # Never past the next rank.
		assert_bool(seen.has(UniverseBoard.r0(i))).override_failure_message(str(i)).is_false()
		seen[UniverseBoard.r0(i)] = true
	assert_int(normal).is_equal(64)  # 28 on the filaments, 36 cheap ones round them.
	assert_int(UniverseBoard.HOLDING.size()).is_equal(8)
	assert_float(UniverseBoard.r0(27)).is_equal_approx(Survey.TOP_R0, Survey.TOP_R0 * 1e-9)


func test_every_universe_filament_runs_both_ways() -> void:
	for i in UniverseBoard.LANES.size():
		for j: int in UniverseBoard.LANES[i]:
			assert_bool(UniverseBoard.LANES[j].has(i)).override_failure_message("%d-%d" % [i, j]).is_true()


func test_a_holding_takes_one_to_three_shots_by_its_size() -> void:
	var s := universe()
	var total := 0
	for h in UniverseBoard.HOLDING.size():
		assert_bool(s.is_holding(UniverseBoard.HOLDING[h])).is_true()
		assert_int(s.signoffs_needed(UniverseBoard.HOLDING[h])).is_equal(Survey.SHOTS[h])
		assert_int(s.signoffs_needed(UniverseBoard.HOLDING[h])).is_between(1, 3)
		total += s.signoffs_needed(UniverseBoard.HOLDING[h])
	assert_int(total).is_equal(15)
	assert_int(s.signoffs_needed(BEETCO_262)).is_equal(0)


func test_a_bigger_holding_charges_each_shot_longer() -> void:
	var s := universe()
	assert_float(s.shot_time(RING_0)).is_equal(Survey.charge_time(s.save))  # A normal cluster: one base charge.
	var last := 0.0
	for h in UniverseBoard.HOLDING.size():
		var t := s.shot_time(UniverseBoard.HOLDING[h])
		assert_float(t).is_equal_approx(Survey.charge_time(s.save) * Survey.SHOT_CHARGE[h], 1e-9)
		assert_float(t).is_greater(last)
		last = t


func test_the_holdings_take_about_as_long_in_all_as_the_old_ladder_and_its_countersignatures() -> void:
	# Old: 79 sign-offs at one base charge each, plus a 20 s countersignature wait after all but the last.
	var old := 79.0 + (79 - 8) * 20.0 / Survey.CHARGE
	var now := 0.0
	for h in Survey.SHOTS.size():
		now += Survey.SHOTS[h] * Survey.SHOT_CHARGE[h]
	assert_float(now / old).is_between(0.5, 1.2)


func test_drones_cannot_touch_a_grey_holding() -> void:
	var s := universe([])
	own(s, [BEETCO_262], 10.0)
	assert_bool(s.send(BEETCO_262, SMALLEST)).is_false()
	assert_str(s.refused).is_equal(Survey.HEAD_OFFICE_ONLY)  # A route reaches it: only the station may.
	s.drones[0] = 10.0
	assert_bool(s.send(0, LARGEST)).is_false()
	assert_str(s.refused).is_equal(Survey.NO_STANDING)  # No route at all.
	s.drones[SMALLEST] = 1.0e60  # Walkers beaten off it leave our drones standing there: they convert nothing.
	s.step(10.0)
	assert_int(s.owner[SMALLEST]).is_equal(Survey.GREY)
	assert_float(s.resist[SMALLEST]).is_equal(1.0e300)
	assert_float(s.progress(SMALLEST)).is_equal(0.0)


func test_a_directive_needs_an_ours_neighbour_on_a_filament() -> void:
	var s := station()
	assert_bool(s.queue_directive(SMALLEST)).is_false()
	assert_str(s.refused).is_equal(Survey.NOT_ELIGIBLE)
	own(s, [BEETCO_262])
	assert_bool(s.queue_directive(SMALLEST)).is_true()
	assert_str(s.refused).is_empty()
	assert_bool(s.queue_directive(BEETCO_262)).is_false()  # Ours already.


func test_a_directive_before_the_head_office_is_built_is_refused_with_a_reason() -> void:
	var s := universe([])  # THE STALK not stamped: nothing to issue directives with.
	s.step(0.05)
	assert_bool(s.queue_directive(RING_0)).is_false()
	assert_str(s.refused).is_equal(Survey.NOT_BUILT)
	assert_array(Array(s.station_queue)).is_empty()


func test_the_beam_wipes_the_pickets_on_its_line_nearer_than_its_target_without_a_battle() -> void:
	var s := station()
	own(s, [9])  # BEETCO 3558, the side cluster 12 degrees off: BEETCO 496 (8) is eligible through it.
	for i: int in [7, 10, RING_0]:  # On the line nearer, on the line beyond, off the line.
		s.owner[i] = Survey.UNAFFILIATED
		s.drones[i] = 50.0
	s.station_yaw = s.bearing(8)
	assert_bool(s.queue_directive(8)).is_true()
	s.step(0.05)
	assert_int(s.save.directives_issued).is_equal(1)
	assert_int(s.owner[8]).is_equal(Survey.OURS)
	assert_float(s.drones[7]).is_equal(0.0)
	assert_int(s.owner[7]).is_equal(Survey.UNAFFILIATED)  # The grievance stays open: only its pickets are gone.
	assert_float(s.drones[10]).is_equal(50.0)
	assert_float(s.drones[RING_0]).is_equal(50.0)
	assert_int(s.save.battles_won + s.save.battles_lost).is_equal(0)


func test_a_holding_needs_all_its_shots() -> void:
	var s := universe()
	own(s, [27])
	for _n in 2:
		s._direct(LARGEST)
	assert_int(s.owner[LARGEST]).is_equal(Survey.GREY)
	assert_float(s.progress(LARGEST)).is_equal_approx(2.0 / 3.0, 1e-9)
	s._direct(LARGEST)
	assert_int(s.owner[LARGEST]).is_equal(Survey.OURS)


func test_the_head_office_keeps_firing_at_a_holding_until_it_is_signed_off() -> void:
	var s := station()
	own(s, [27])
	s.station_yaw = s.bearing(LARGEST)
	assert_bool(s.queue_directive(LARGEST)).is_true()
	s.station_charge = s.shot_time(LARGEST)
	s.step(0.05)
	assert_int(s.signoffs[LARGEST]).is_equal(1)
	assert_int(s.station_target).is_equal(LARGEST)  # Still its target: no second click needed.
	var waited := run_until(s, func() -> bool: return s.owner[LARGEST] == Survey.OURS, 600.0)
	assert_float(waited).is_equal_approx(2.0 * (Survey.BEAM + s.shot_time(LARGEST)), 1.0)
	assert_int(s.station_target).is_equal(-1)


func test_the_smallest_signed_off_holding_hires_as_the_largest_normal_cluster() -> void:
	var s := universe(["replication_clause"])
	own(s, [27, SMALLEST])
	s.step(1.0)
	assert_float(s.drones[SMALLEST]).is_greater(0.0)
	assert_float(s.drones[SMALLEST]).is_equal_approx(s.drones[27], s.drones[27] * 1e-9)


func test_a_holding_counts_its_sign_offs_on_the_tape() -> void:
	var s := universe()
	own(s, [BEETCO_262])
	s._direct(SMALLEST)
	assert_float(s.progress(SMALLEST)).is_equal(1.0)
	assert_bool(on_tape(s, "VIRGOURD HOLDINGS SIGNED OFF IN FULL")).is_true()
	var two := UniverseBoard.HOLDING[3]
	s._direct(two)
	assert_bool(on_tape(s, "SIGN-OFF 1/2 AT %s." % s.title_of(two))).is_true()


func test_a_shot_fires_only_when_both_aim_and_charge_are_ready() -> void:
	var s := station(["station_stalk"], 0.0)  # Aimed, not charged.
	s.station_yaw = s.bearing(RING_0)
	s.queue_directive(RING_0)
	var waited := run_until(s, func() -> bool: return s.save.directives_issued > 0, 60.0)
	assert_float(waited).is_equal_approx(Survey.CHARGE, 0.1)
	var t := station()  # Charged, not aimed: 135 degrees to turn at 12 a second.
	t.station_yaw = wrapf(t.bearing(RING_0) + deg_to_rad(135.0), -PI, PI)
	t.queue_directive(RING_0)
	waited = run_until(t, func() -> bool: return t.save.directives_issued > 0, 60.0)
	assert_float(waited).is_equal_approx(135.0 / Survey.TURN, 0.1)
	assert_int(t.owner[RING_0]).is_equal(Survey.OURS)  # A normal cluster converts in one directive.


func test_the_head_office_charges_while_it_turns() -> void:
	var s := station(["station_stalk"], 0.0)
	s.station_yaw = wrapf(s.bearing(RING_0) - deg_to_rad(90.0), -PI, PI)  # 7.5 s to turn, 22 s to charge.
	s.queue_directive(RING_0)
	var waited := run_until(s, func() -> bool: return s.save.directives_issued > 0, 60.0)
	assert_float(waited).is_equal_approx(Survey.CHARGE, 0.1)


func test_the_head_office_turns_at_a_fixed_twelve_degrees_a_second() -> void:
	var save := SaveGame.new()
	save.survey_tree["pivot"] = 5  # STRATEGIC PIVOT is retired: an old save's level turns nothing.
	assert_float(rad_to_deg(Survey.turn_rate(save))).is_equal_approx(12.0, 1e-9)


func test_each_notice_step_charges_the_head_office_a_fifth_sooner() -> void:
	var save := SaveGame.new()
	assert_float(Survey.charge_time(save)).is_equal(22.0)
	save.survey_tree["notice"] = 3
	assert_float(Survey.charge_time(save)).is_equal_approx(11.264, 1e-6)


func test_the_queue_holds_three_directives() -> void:
	var s := station()
	for i in [RING_0, 30, 31]:
		assert_bool(s.queue_directive(i)).is_true()
	assert_bool(s.queue_directive(32)).is_false()
	assert_str(s.refused).is_equal(Survey.QUEUE_FULL)
	s.unqueue(30)
	assert_array(Array(s.station_queue)).is_equal([RING_0, 31])


func test_an_idle_station_waits_for_orders_holding_one_base_charge() -> void:
	var s := station(["station_stalk", "standing_directive"], 0.0)  # An old save's retired card does nothing.
	own(s, [BEETCO_262, 3])
	run_until(s, func() -> bool: return false, 40.0)
	assert_int(s.station_target).is_equal(-1)
	assert_int(s.save.directives_issued).is_equal(0)
	assert_float(s.station_charge).is_equal(Survey.charge_time(s.save))


func test_the_head_office_is_not_commissioned_before_the_universe_turn() -> void:
	var g := galaxy(["station_stalk"])
	g.step(1.0)
	assert_bool(g.save.station_commissioned).is_false()
	assert_bool(g.station_on()).is_false()
	var s := universe()
	assert_bool(s.station_on()).is_false()
	s.step(0.05)
	assert_bool(s.station_on()).is_true()
	assert_bool(on_tape(s, "THE HEAD OFFICE IS OPERATIONAL")).is_true()


func test_the_first_directive_fires_by_itself_at_the_biggest_eligible_grey_cluster() -> void:
	var s := universe()
	var fired: Array[int] = []
	s.directive_fired.connect(func(i: int) -> void: fired.append(i))
	s.step(0.05)
	assert_int(s.station_target).is_equal(RING_7)  # The heaviest cluster next to LOCAL GROUP.
	run_until(s, func() -> bool: return not fired.is_empty(), 120.0)
	assert_array(fired).is_equal([RING_7])
	assert_int(s.owner[RING_7]).is_equal(Survey.OURS)
	assert_bool(on_tape(s, "DIRECTIVE 0001 ISSUED TO LENTIL 533 GROUP")).is_true()


func test_the_station_survives_a_reload() -> void:
	var s := station()
	own(s, [BEETCO_262])
	s._direct(SMALLEST)
	s.station_yaw = 1.25
	s.station_charge = 0.4
	s.queue_directive(RING_0)
	s.queue_directive(30)
	s.step(0.0)
	var again := UniverseBoard.on(Survey.new())
	again.load_from(s.save)
	assert_float(again.station_yaw).is_equal(s.station_yaw)
	assert_float(again.station_charge).is_equal(s.station_charge)
	assert_int(again.station_target).is_equal(s.station_target)
	assert_array(Array(again.station_queue)).is_equal(Array(s.station_queue))
	assert_int(again.signoffs[SMALLEST]).is_equal(1)
	assert_bool(again.station_on()).is_true()


func test_an_old_37_node_universe_save_keeps_its_owners_and_the_new_clusters_open_grey() -> void:
	var s := universe([])
	own(s, [1, 3, 29])
	s.drones[29] = 500.0
	s.signoffs[SMALLEST] = 1
	s.standing[29] = 1
	s.write(s.save)
	for key: String in ["survey_owner", "survey_resist", "survey_drones", "survey_since",
			"survey_signoffs", "survey_signoff_at", "survey_standing"]:
		var cut: Variant = s.save.get(key)
		cut.resize(37)  # The board as it was saved before the doubled UNIVERSE.
		s.save.set(key, cut)
	var again := UniverseBoard.on(Survey.new())
	again.load_from(s.save)
	again.fit_board()
	assert_int(again.tier).is_equal(2)
	assert_int(again.owner.size()).is_equal(UniverseBoard.TITLE.size())
	for i in [0, 1, 3, 29]:
		assert_int(again.owner[i]).is_equal(Survey.OURS)
	assert_float(again.drones[29]).is_equal(500.0)
	assert_int(again.signoffs[SMALLEST]).is_equal(1)
	assert_int(again.standing[29]).is_equal(1)
	for i in range(37, again.size()):
		assert_int(again.owner[i]).is_equal(Survey.GREY)
		assert_float(again.resist[i]).is_equal(UniverseBoard.r0(i))
		assert_float(again.drones[i]).is_equal(0.0)
		assert_int(again.standing[i]).is_equal(-1)
	assert_int(again.save.survey_owner.size()).is_equal(again.size())  # Written back at the new size.


func test_one_percent_goes_on_the_tape_once() -> void:
	var s := universe([])
	own(s, [2, 4])  # 0.8% of the universe.
	s.step(0.05)
	assert_bool(s.save.one_percent).is_false()
	s.signoffs[6] = 2  # Half of HERCULEEKS' 1.5%.
	s.step(0.05)
	s.step(0.05)
	assert_bool(s.save.one_percent).is_true()
	assert_int(tape_count(s, "ONE PERCENT")).is_equal(1)


func test_the_universe_files_itself_once_every_holding_is_signed_off() -> void:
	var s := universe([])
	for i in range(1, UniverseBoard.TITLE.size()):
		if i != LARGEST:
			own(s, [i])
	s.step(0.05)
	assert_bool(s.sealed).is_false()
	own(s, [LARGEST])
	s.station_queue = PackedInt32Array([RING_0])
	s.station_target = 30
	s.step(0.05)
	assert_bool(s.sealed).is_true()
	assert_bool(s.save.survey_done).is_true()
	assert_array(Array(s.station_queue)).is_empty()  # Nothing left to direct: the tags come off.
	assert_int(s.station_target).is_equal(-1)
	assert_float(s.save.universe_owned).is_equal_approx(100.0, 1e-9)
	assert_bool(on_tape(s, "THE SURVEY IS COMPLETE")).is_true()


func test_a_fleet_in_flight_can_be_turned_toward_another_body_from_where_it_is() -> void:
	var s := survey()
	s.drones[0] = 10.0
	s.send(0, 11, 0.5)  # Jupiter: far too strong for five drones.
	s.step(2.0)
	var f := s.fleets[0]
	var at := s.fleet_at(f)
	assert_bool(s.redirect(f, 3)).is_true()  # Mars instead.
	assert_int(f.target).is_equal(3)
	assert_vector(f.start_at).is_equal(at)
	assert_float(f.arrive - s.time).is_equal_approx(at.distance_to(s.position(3)) / Survey.BOARD_WIDTH[0] / Survey.flight_speed(s.save), 0.001)
	run_until(s, func() -> bool: return s.fleets.is_empty())
	assert_float(s.drones[3]).is_equal_approx(5.0, 0.05)  # Mars's conversion starts spending them at once.
	assert_float(s.drones[11]).is_equal(0.0)


func test_a_fleet_in_flight_can_be_called_back_home() -> void:
	var s := survey()
	s.drones[0] = 10.0
	s.send(0, 11)
	s.step(2.0)
	assert_bool(s.redirect(s.fleets[0], 0)).is_true()
	run_until(s, func() -> bool: return s.fleets.is_empty())
	assert_float(s.drones[0]).is_greater_equal(10.0)


func test_a_fleet_cannot_be_turned_toward_a_body_whose_card_is_not_stamped() -> void:
	var s := survey()
	s.drones[0] = 10.0
	s.send(0, 11)
	assert_bool(s.redirect(s.fleets[0], 4)).is_false()  # Pluto needs EXTENDED SURVEY.
	assert_str(s.refused).is_equal(Survey.OUT_OF_SCOPE)
	assert_int(s.fleets[0].target).is_equal(11)


func test_drones_stuck_converting_a_grey_body_can_all_be_sent_off_it() -> void:
	var s := survey()
	s.drones[7] = 3.0  # Venus: 500 to convert, three drones chipping at it.
	assert_bool(s.recallable(7)).is_true()
	assert_bool(s.send(7, 0)).is_true()
	assert_float(s.drones[7]).is_equal(0.0)
	assert_float(s.fleets[0].count).is_equal(3.0)
	assert_int(s.owner[7]).is_equal(Survey.GREY)


func test_a_grey_body_with_no_drones_of_ours_on_it_sends_nothing() -> void:
	var s := survey()
	assert_bool(s.recallable(7)).is_false()
	assert_bool(s.send(7, 0)).is_false()


func test_the_first_open_teaches_until_the_moon_is_ours() -> void:
	var s := survey(["survey_drone"], true, false)
	s.drones[0] = 5.0
	assert_bool(s.teaching()).is_true()
	assert_bool(s.moon_underway()).is_false()
	assert_bool(s.send(0, Survey.MOON)).is_true()
	assert_bool(s.teaching()).is_true()  # Sent, still on its way: the lesson waits for the capture.
	assert_bool(s.moon_underway()).is_true()
	run_until(s, func() -> bool: return s.owner[Survey.MOON] != Survey.GREY or s.drones[Survey.MOON] >= 1.0)
	assert_bool(s.teaching()).is_true()  # Landed, converting: still waiting.
	assert_bool(s.moon_underway()).is_true()
	run_until(s, func() -> bool: return s.owner[Survey.MOON] == Survey.OURS, 600.0)
	assert_int(s.owner[Survey.MOON]).is_equal(Survey.OURS)
	assert_bool(s.teaching()).is_false()
	assert_bool(s.save.survey_taught).is_true()


func test_interns_turned_away_from_the_moon_leave_it_waiting_for_the_lesson_again() -> void:
	var s := survey(["survey_drone"], true, false)
	s.drones[0] = 5.0
	assert_bool(s.send(0, Survey.MOON)).is_true()
	assert_bool(s.redirect(s.fleets[0], 0)).is_true()  # Called back to Earth mid-flight: the Moon stays grey.
	assert_bool(s.moon_underway()).is_false()
	assert_bool(s.teaching()).is_true()
	assert_bool(s.save.survey_taught).is_false()


func test_the_lesson_never_shows_again_once_taught() -> void:
	var s := survey(["survey_drone"], true, false)
	s.send(0, Survey.MOON)
	run_until(s, func() -> bool: return s.owner[Survey.MOON] == Survey.OURS, 600.0)
	var again := SystemBoard.on(Survey.new())
	again.load_from(s.save)
	again.step(0.0)
	assert_bool(again.teaching()).is_false()


func test_the_lesson_never_shows_once_a_body_is_converted_or_past_the_system() -> void:
	var s := survey(["survey_drone"], true, false)
	s.save.bodies_converted = 1  # An older save, mid-SYSTEM.
	assert_bool(s.teaching()).is_false()
	for path in ["res://ressources/save/chapter_starts/4b_the_galaxy.tres", "res://ressources/save/chapter_starts/4c_the_universe.tres"]:
		var start: SaveGame = (load(path) as SaveGame).duplicate(true)
		var later := SystemBoard.on(Survey.new())
		later.load_from(start)
		assert_bool(later.teaching()).is_false()


func test_until_the_moon_is_ours_interns_can_only_be_sent_from_earth_to_the_moon() -> void:
	var s := survey(["survey_drone"], true, false)
	s.drones[0] = 5.0
	assert_bool(s.send(0, 7)).is_false()  # Venus: open to a send any other time.
	assert_str(s.refused).is_equal(Survey.MOON_FIRST)
	assert_bool(s.reachable(0, 7)).is_false()
	assert_bool(s.send(0, Survey.MOON, 0.5)).is_true()
	assert_bool(s.redirect(s.fleets[0], 7)).is_false()  # Nor turned elsewhere on the way.
	assert_str(s.refused).is_equal(Survey.MOON_FIRST)
	assert_int(s.fleets[0].target).is_equal(Survey.MOON)
	run_until(s, func() -> bool: return s.fleets.is_empty())
	assert_bool(s.send(Survey.MOON, 0)).is_true()  # Called home off the Moon: allowed, the lesson waits.
	assert_bool(s.teaching()).is_true()


func test_everything_opens_the_moment_the_moon_is_ours() -> void:
	var s := survey(["survey_drone"], true, false)
	s.drones[0] = 5.0
	s.send(0, Survey.MOON)
	run_until(s, func() -> bool: return s.owner[Survey.MOON] == Survey.OURS, 600.0)
	assert_bool(s.teaching()).is_false()
	s.drones[0] = 5.0
	assert_bool(s.send(0, 7)).is_true()


func test_a_save_already_past_the_lesson_is_never_held_to_the_moon() -> void:
	var s := survey(["survey_drone"])  # survey_taught already true: an older save.
	s.drones[0] = 5.0
	assert_bool(s.send(0, 7)).is_true()
	assert_bool(s.redirect(s.fleets[0], 11)).is_true()


func test_the_chapter_start_the_system_opens_on_the_moon_lesson() -> void:
	var start: SaveGame = (load("res://ressources/save/chapter_starts/4a_the_system.tres") as SaveGame).duplicate(true)
	var s := SystemBoard.on(Survey.new())
	s.load_from(start)
	s.step(0.0)
	s.drones[0] = 5.0
	assert_bool(s.teaching()).is_true()
	assert_bool(s.send(0, 7)).is_false()
	assert_bool(s.send(0, Survey.MOON)).is_true()

func test_a_body_counts_our_drones_flying_in_to_it() -> void:
	var s := survey(["survey_drone", "replication_clause"])
	s.drones[0] = 10.0
	s.send(0, 3, 0.5)
	s.drones[0] = 9.0
	s.send(0, 3, 0.5)
	var arriving := s.arriving()
	assert_float(arriving[3]).is_equal(5.0 + 4.0)
	assert_float(arriving[0]).is_equal(0.0)


func test_a_raid_is_sent_to_the_view_with_the_sims_result_and_hits_the_warned_body() -> void:
	var s := raided(100.0)
	var got: Array[Survey.Fight] = []
	s.fought.connect(func(f: Survey.Fight) -> void: got.append(f))
	assert_array(Array(s.raid_targets())).is_equal([1])
	s.step(Survey.RAID_EVERY)
	assert_int(got.size()).is_equal(1)
	assert_int(got[0].body).is_equal(1)
	assert_bool(got[0].won).is_true()
	assert_float(got[0].theirs_in).is_equal(50.0)
	assert_float(got[0].theirs_out).is_equal(0.0)
	assert_float(got[0].ours_out).is_equal(s.drones[1])
	var power := got[0].ours_in * Survey.strength(s.save)
	assert_float(got[0].ours_out).is_equal_approx(Survey.kept(got[0].ours_in, power, 50.0 * Survey.THEIRS), 1e-6)


func test_a_lost_clash_is_sent_to_the_view_with_the_pickets_left() -> void:
	var s := galaxy()
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 10.0
	var got: Array[Survey.Fight] = []
	s.fought.connect(func(f: Survey.Fight) -> void: got.append(f))
	s._clash(2, 17.0, true)
	assert_bool(got[0].won).is_false()
	assert_float(got[0].ours_in).is_equal(17.0)
	assert_float(got[0].ours_out).is_equal(0.0)
	assert_float(got[0].theirs_in).is_equal(10.0)
	assert_float(got[0].theirs_out).is_equal(s.drones[2])


func test_a_new_board_ranks_its_holdings_afresh() -> void:
	var s := universe()
	assert_int(s.holding_rank(SMALLEST)).is_equal(0)
	var mass := s.board_mass.duplicate()
	var r0 := s.board_r0.duplicate()
	r0[BEETCO_262] = r0[SMALLEST]  # BEETCO 262 turns a holding too, lighter than every other one.
	mass[BEETCO_262] = 0.0
	s.set_board(mass, r0, s.board_lanes, s.board_title)
	assert_int(s.holding_rank(BEETCO_262)).is_equal(0)
	assert_int(s.holding_rank(SMALLEST)).is_equal(1)


func test_only_a_battle_won_at_long_odds_counts_as_an_underdog_win() -> void:
	var s := galaxy()
	for k in 200:  # 8 against 10 pickets (17.5): about 6 % a fight, so some are won.
		s.owner[2] = Survey.UNAFFILIATED
		s.drones[2] = 10.0
		s._clash(2, 8.0, true)
	assert_int(s.save.battles_won).is_greater(0)
	assert_int(s.save.underdog_wins).is_equal(s.save.battles_won)
	var won := s.save.battles_won
	s.owner[2] = Survey.UNAFFILIATED
	s.drones[2] = 10.0
	s._clash(2, 70.0, true)  # A safe win is no underdog's.
	assert_int(s.save.battles_won).is_equal(won + 1)
	assert_int(s.save.underdog_wins).is_equal(won)


func test_a_raid_held_by_a_garrison_the_raiders_outnumber_is_counted() -> void:
	var s := raided(45.0)
	var held := 0
	for k in 200:  # 50 raiders against 45: the garrison sometimes holds.
		s.drones[1] = 45.0
		s.drones[2] = 100.0
		var won := s.save.battles_won
		s.raid_next = s.time
		s._raid()
		held += s.save.battles_won - won
	assert_int(held).is_greater(0)
	assert_int(s.save.outnumbered_holds).is_equal(held)
	s.drones[1] = 200.0
	s.drones[2] = 100.0
	s.raid_next = s.time
	s._raid()  # 200 against 50 raiders: held, but not outnumbered.
	assert_int(s.save.outnumbered_holds).is_equal(held)


func test_taking_a_standing_route_off_by_hand_is_counted_and_a_body_without_one_is_not() -> void:
	var s := galaxy(["standing_orders"])
	assert_bool(s.clear_standing(0)).is_false()
	assert_int(s.save.routes_cleared).is_equal(0)
	s.set_standing(0, 1)
	s.clear_standing(0)
	assert_int(s.save.routes_cleared).is_equal(1)


func test_the_odds_stay_a_real_chance_for_fleets_hundreds_of_powers_of_ten_apart() -> void:
	assert_float(Survey.odds(1e300, 1.0)).is_equal(1.0)
	assert_float(Survey.odds(1.0, 1e300)).is_equal(0.0)
	assert_float(Survey.odds(3e52, 3e52)).is_equal_approx(0.5, 1e-9)


func test_no_raid_and_no_walkout_happens_on_the_universe() -> void:
	var s := universe(["station_stalk", "replication_clause"])
	own(s, [1, 3, 29], 1.0e40)
	for k in 400:
		s.step(1.0)
	assert_int(s.owner.count(Survey.UNAFFILIATED)).is_equal(0)
	assert_bool(s.raid_soon()).is_false()


func test_an_old_universe_save_sends_its_pickets_home_on_load() -> void:
	var s := universe([])
	s.owner[7] = Survey.UNAFFILIATED
	s.drones[7] = 500.0
	s.since[7] = 3.0
	s.write(s.save)
	var again := Survey.new()
	again.load_from(s.save)
	var planets := []
	for i in UniverseBoard.TITLE.size():
		var p: Planet = auto_free(Planet.new())
		p.index = i
		p.title = UniverseBoard.TITLE[i]
		p.r0 = UniverseBoard.r0(i)
		p.mass = UniverseBoard.mass(i)
		p.lanes.assign(UniverseBoard.LANES[i])
		planets.append(p)
	again.load_board(planets)
	assert_int(again.owner[7]).is_equal(Survey.GREY)
	assert_float(again.drones[7]).is_equal(0.0)
	assert_float(again.resist[7]).is_equal_approx(Survey.RETAKE * again.r0(7), again.r0(7) * 1e-9)


func test_a_signed_off_holding_hires_by_its_rung_of_the_ladder_never_by_its_paperwork() -> void:
	var s := universe([])
	assert_float(s.hire_r0(SMALLEST)).is_equal_approx(Survey.TOP_R0, Survey.TOP_R0 * 1e-9)
	assert_float(s.hire_r0(LARGEST) / s.hire_r0(SMALLEST)).is_equal_approx(12.0, 1e-9)
	assert_float(s.hire_r0(BEETCO_262)).is_equal(s.r0(BEETCO_262))


func test_a_grey_galaxy_body_one_lane_from_ours_needs_the_interns_it_takes_and_one_further_out_shows_nothing() -> void:
	var s := galaxy(["replication_clause"])
	assert_float(s.needs(1)).is_equal_approx(s.r0(1) / Survey.intern_work(s.save), 1e-6)  # A lane from home.
	assert_float(s.needs(2)).is_equal(-1.0)  # Two lanes out.
	own(s, [1])
	assert_float(s.needs(1)).is_equal(-1.0)  # Ours now: no grey number.
	assert_float(s.needs(2)).is_equal_approx(s.r0(2) / Survey.intern_work(s.save), 1e-6)  # The next one in line.


func test_the_solar_system_shows_a_needs_number_only_on_a_body_being_worked() -> void:
	var s := survey(["survey_drone", "replication_clause"])
	for i in s.owner.size():
		assert_float(s.needs(i)).is_equal(-1.0)
	s.drones[3] = 1.0
	assert_float(s.needs(3)).is_equal_approx(s.r0(3) / Survey.intern_work(s.save), 1e-6)


func test_a_universe_cluster_needs_the_interns_it_takes_and_a_holding_shows_its_shots_instead() -> void:
	var s := universe()
	var normal := -1
	var holding := -1
	for i in s.owner.size():
		if s.eligible(i) and normal < 0 and not s.is_holding(i):
			normal = i
		if s.is_holding(i):
			holding = i
	assert_int(normal).is_greater(0)
	assert_float(s.needs(normal)).is_equal_approx(s.r0(normal) / Survey.intern_work(s.save), 1e-6 * s.needs(normal))
	assert_float(s.needs(holding)).is_equal(-1.0)


func test_overflows_lesson_starts_on_galaxy_once_overflow_is_stamped_and_ends_for_good_with_the_first_route() -> void:
	assert_bool(galaxy([], false).overflow_teaching()).is_false()
	var s := galaxy(["standing_orders"], false)
	assert_bool(s.overflow_teaching()).is_true()
	assert_bool(s.set_standing(0, s.overflow_target())).is_true()
	assert_bool(s.overflow_teaching()).is_false()
	assert_bool(s.save.tooltips_seen.has(Survey.OVERFLOW_SEEN)).is_true()
	s.clear_standing(0)
	assert_bool(s.overflow_teaching()).is_false()  # For good.


func test_overflows_lesson_routes_home_onto_its_nearest_reachable_neighbour() -> void:
	var s := galaxy(["standing_orders"], false)
	var t := s.overflow_target()
	assert_array([1, 4]).contains([t])  # Home's lane neighbours on the lane board.
	var other := 4 if t == 1 else 1
	assert_float(s.position(0).distance_to(s.position(t))).is_less_equal(s.position(0).distance_to(s.position(other)))


func test_overflows_lesson_refuses_every_order_but_homes_route_onto_its_target() -> void:
	var s := galaxy(["standing_orders"], false)
	s.drones[0] = 10.0
	var t := s.overflow_target()
	assert_bool(s.send(0, t)).is_false()
	assert_str(s.refused).is_equal(Survey.OVERFLOW_FIRST)
	assert_bool(s.set_standing(0, 4 if t == 1 else 1)).is_false()
	assert_str(s.refused).is_equal(Survey.OVERFLOW_FIRST)
	own(s, [t])
	assert_bool(s.set_standing(t, 0)).is_false()  # Another body's route: refused too.
	assert_str(s.refused).is_equal(Survey.OVERFLOW_FIRST)
	assert_bool(s.set_standing(0, t)).is_true()
	assert_bool(s.send(0, t)).is_true()  # The board is free again.


func test_raids_and_walkouts_wait_while_overflows_lesson_runs() -> void:
	var s := galaxy(["standing_orders"], false)
	var raid := s.raid_next
	s.walk_at = s.time + 5.0
	var walk := s.walk_at
	s.step(10.0)
	assert_float(s.raid_next).is_equal_approx(raid + 10.0, 1e-6)
	assert_float(s.walk_at).is_equal_approx(walk + 10.0, 1e-6)


func test_a_save_already_routing_is_spared_overflows_lesson() -> void:
	var s := galaxy(["standing_orders"], false)
	s.standing[0] = s.overflow_target()
	assert_bool(s.overflow_teaching()).is_false()
	assert_bool(s.save.tooltips_seen.has(Survey.OVERFLOW_SEEN)).is_true()


# ---------------------------------------------------------------- noted (the view's sounds)

## The names `s` notes (Survey.noted), oldest first, each with its amount.
func notes(s: Survey) -> Array:
	var got := []
	s.noted.connect(func(what: StringName, amount: float) -> void: got.append([what, amount]))
	return got


func noted_names(got: Array) -> Array:
	return got.map(func(n: Array) -> StringName: return n[0])


func test_a_fleet_landing_on_its_own_or_a_grey_body_is_noted_with_its_size() -> void:
	var s := survey(["survey_drone"])
	var got := notes(s)
	for target: int in [0, 3]:
		var f := Survey.Fleet.new()
		f.source = 0
		f.target = target
		f.count = 7.0
		f.arrive = s.time
		f.path = PackedInt32Array([0, target])
		s.fleets.append(f)
	s.step(0.01)
	assert_array(got).contains([[Survey.NOTE_LANDED, 7.0]])
	assert_int(noted_names(got).count(Survey.NOTE_LANDED)).is_equal(2)


func test_only_the_first_body_converted_on_a_tier_is_noted_as_its_first_capture() -> void:
	var s := survey(["survey_drone"])
	var got := notes(s)
	s.drones[3] = s.r0(3) / Survey.intern_work(s.save) + 1.0
	run_until(s, func() -> bool: return s.owner[3] == Survey.OURS)
	assert_int(noted_names(got).count(Survey.NOTE_FIRST_CAPTURE)).is_equal(1)
	s.drones[7] = s.r0(7) / Survey.intern_work(s.save) + 1.0
	run_until(s, func() -> bool: return s.owner[7] == Survey.OURS)
	assert_int(noted_names(got).count(Survey.NOTE_FIRST_CAPTURE)).is_equal(1)


func test_a_works_council_and_its_walkout_are_each_noted() -> void:
	var s := walking(5000.0)
	var got := notes(s)
	run_until(s, func() -> bool: return s.save.walkouts == 2, 20.0)
	assert_array(noted_names(got)).contains([Survey.NOTE_WORKS_COUNCIL, Survey.NOTE_WALKOUT])


func test_one_percent_of_the_universe_is_noted_once() -> void:
	var s := universe([])
	var got := notes(s)
	own(s, [2, 4])
	s.signoffs[6] = 2
	for k in 3:
		s.step(0.05)
	assert_int(noted_names(got).count(Survey.NOTE_ONE_PERCENT)).is_equal(1)


func test_the_board_is_converting_only_while_interns_wear_a_grey_body_down() -> void:
	var s := survey(["survey_drone"])
	assert_bool(s.converting()).is_false()
	s.drones[7] = 20.0
	assert_bool(s.converting()).is_true()


## The hiring the board shows (Planet.HIRE_*): ours hires up to its cap and stops there (FULL) unless an
## OVERFLOW route takes the rest; nothing that is not ours hires.
func test_a_body_hires_until_its_cap_and_is_full_there_unless_a_route_takes_the_rest() -> void:
	var s := galaxy(["standing_orders"])
	s.raid_next = 1.0e9
	assert_int(s.hiring_state(0)).is_equal(Planet.HIRE_ON if s.hire_rate(0) > 0.0 else Planet.HIRE_NONE)
	s.save.stamped.append(Survey.CARD_REPLICATION)
	s.drones[0] = 0.0
	assert_int(s.hiring_state(0)).is_equal(Planet.HIRE_ON)
	assert_bool(s.at_cap(0)).is_false()
	s.drones[0] = s.hire_cap(0)
	assert_int(s.hiring_state(0)).is_equal(Planet.HIRE_FULL)
	assert_bool(s.at_cap(0)).is_true()
	own(s, [1])
	s.set_standing(0, 1)
	assert_int(s.hiring_state(0)).is_equal(Planet.HIRE_ON)
	assert_bool(s.at_cap(0)).is_true()  # Holding at least its reserve.
	assert_int(s.hiring_state(2)).is_equal(Planet.HIRE_NONE)



# ---------------------------------------------------------------- the three strike stages (user 2026-12-21)

## A works council forming on PEA-SEUS A (1, 300 interns) next to home (900), the bank full.
func council() -> Survey:
	var s := walking(5000.0)
	s.step(0.05)
	assert_int(s.walk_from).is_equal(1)
	return s


## Clicks body i `per_second` times a second for `seconds`.
func clicking(s: Survey, i: int, per_second: float, seconds: float) -> void:
	var dt := 1.0 / per_second
	var t := 0.0
	while t < seconds:
		s.calm(i)
		s.step(dt)
		t += dt


func test_a_works_councils_unrest_meter_starts_a_quarter_full_and_fills_by_the_walkout() -> void:
	var s := council()
	assert_float(s.unrest()).is_equal_approx(Survey.UNREST_START, 0.01)
	s.step(Survey.WALK_WARN / 2.0)
	assert_float(s.unrest()).is_equal_approx(Survey.UNREST_START + (1.0 - Survey.UNREST_START) / 2.0, 0.01)
	run_until(s, func() -> bool: return s.save.walkouts == 2, 20.0)
	assert_float(s.unrest()).is_equal(0.0)
	assert_int(s.owner[1]).is_equal(Survey.STRIKING)


func test_one_click_a_second_never_calms_a_council_but_five_a_second_save_a_half_full_one_in_a_few_seconds() -> void:
	var idle := council()
	clicking(idle, 1, 1.0, 90.0)  # It only slows the meter down.
	assert_int(idle.owner[1]).is_equal(Survey.STRIKING)
	var quick := council()
	quick.step(Survey.WALK_WARN / 2.0)  # Over half full.
	assert_float(quick.unrest()).is_greater(0.5)
	clicking(quick, 1, 5.0, 5.0)
	assert_float(quick.walk_at).is_equal(-1.0)
	assert_int(quick.owner[1]).is_equal(Survey.OURS)
	assert_int(quick.save.walkouts).is_equal(1)  # Nobody walked.


func test_a_calmed_council_disbands_pays_the_bank_and_the_next_waits_the_usual_gap() -> void:
	var s := council()
	var noted := []
	s.noted.connect(func(what: StringName, _n: float) -> void: noted.append(what))
	var bank := s.save.drift_bank
	clicking(s, 1, 10.0, 3.0)
	assert_float(s.walk_at).is_equal(-1.0)
	assert_array(noted).contains([Survey.NOTE_CALMED])
	assert_float(s.save.drift_bank).is_less(bank - 0.15 * 1200.0 + 50.0)
	s.save.drift_bank = 5000.0
	s.step(Survey.WALK_GAP - 5.0)
	assert_float(s.walk_at).is_equal(-1.0)
	s.step(6.0)
	assert_float(s.walk_at).is_greater(0.0)


func test_a_click_calms_only_the_body_where_the_council_forms() -> void:
	var s := council()
	var at := s.walk_at
	assert_bool(s.calm(0)).is_false()
	assert_float(s.walk_at).is_equal(at)
	assert_bool(s.calm(1)).is_true()
	assert_float(s.walk_at).is_greater(at)


## PEA-SEUS A (1) on strike, police free at home (0) one lane away; nothing else on the board.
func striking() -> Survey:
	var s := council()
	run_until(s, func() -> bool: return s.owner[1] == Survey.STRIKING, 20.0)
	return s


func test_police_fly_out_from_our_nearest_body_one_ship_a_unit() -> void:
	var s := striking()
	s.step(0.05)
	assert_int(s.police.size()).is_equal(Survey.POLICE[0])
	assert_int(s.police[0].source).is_equal(0)
	assert_int(s.police[0].target).is_equal(1)
	assert_float(s.police[0].count).is_equal(1.0)
	assert_float(s.police[0].arrive - s.police[0].sent).is_equal_approx(Survey.POLICE_HOP, 0.01)


func test_the_police_end_a_strike_and_the_walkers_go_back_to_work() -> void:
	var s := striking()
	var walkers := s.drones[1]
	var noted := []
	s.noted.connect(func(what: StringName, _n: float) -> void: noted.append(what))
	var took := run_until(s, func() -> bool: return s.owner[1] != Survey.STRIKING, 120.0)
	assert_int(s.owner[1]).is_equal(Survey.OURS)
	assert_float(took).is_equal_approx(Survey.POLICE_HOP + Survey.RESTORE, 0.5)  # One unit: the flight, then RESTORE s.
	assert_float(s.drones[1]).is_equal_approx(walkers, 1.0)
	assert_array(noted).contains([Survey.NOTE_RESTORED])
	assert_int(s.police.size()).is_equal(1)  # Home again.
	assert_int(s.police[0].target).is_equal(0)


func test_a_strike_left_too_long_turns_hostile_and_raids() -> void:
	var s := striking()
	s.save.survey_tree = {}
	s.drones[1] = 100.0
	s.resist[1] = 1.0e9  # Nobody can end it in time.
	run_until(s, func() -> bool: return s.owner[1] != Survey.STRIKING, 120.0)
	assert_int(s.owner[1]).is_equal(Survey.UNAFFILIATED)
	assert_float(s.time - s.since[1]).is_less(0.1)
	assert_float(s.police_on[1]).is_equal(0.0)  # The police go home.
	own(s, [4], 50.0)
	assert_int(s.raider()).is_equal(1)


func test_more_police_faster_patrols_and_mediation_each_shorten_a_strike() -> void:
	var times := []
	for tree: Dictionary in [{}, {police = 1}, {patrol = 1}, {mediation = 1}]:
		var s := striking()
		s.save.survey_tree = tree
		s.police.clear()  # Sent again with the step bought.
		times.append(run_until(s, func() -> bool: return s.owner[1] != Survey.STRIKING, 120.0))
	assert_float(times[1]).override_failure_message(str(times)).is_less(times[0] * 0.75)  # Two units on it.
	assert_float(times[2]).override_failure_message(str(times)).is_less(times[0] - Survey.POLICE_HOP * 0.25)  # The flight.
	assert_float(times[3]).override_failure_message(str(times)).is_less(times[0] * 0.8)  # The work.
	assert_int(Survey.police_units(SaveGame.new())).is_equal(1)


func test_interns_sent_by_hand_can_fight_a_strike_and_win_the_body_back() -> void:
	var s := striking()
	s.drones[1] = 5.0
	s.drones[0] = 500.0
	assert_bool(s.send(0, 1, 1.0)).is_true()
	run_until(s, func() -> bool: return s.owner[1] != Survey.STRIKING, 30.0)
	assert_int(s.owner[1]).is_equal(Survey.OURS)
	assert_int(s.save.battles_won).is_equal(1)


func test_strikes_count_toward_the_two_grievances() -> void:
	var s := walking(5000.0)
	s.owner[2] = Survey.STRIKING
	s.since[2] = 0.0
	s.resist[2] = 1.0e9
	s.owner[5] = Survey.UNAFFILIATED
	s.since[5] = 0.0
	s.step(1.0)
	assert_float(s.walk_at).is_equal(-1.0)


func test_strikes_open_once_we_own_enough_bodies_and_stay_open() -> void:
	var s := galaxy()
	s.strike_owned = 3
	s.step(0.1)
	assert_bool(s.save.strikes_open).is_false()
	own(s, [1, 4])
	s.step(0.1)
	assert_bool(s.save.strikes_open).is_true()
	s.owner[4] = Survey.GREY
	s.step(0.1)
	assert_bool(s.save.strikes_open).is_true()


func test_an_old_universe_save_puts_strikers_back_to_work() -> void:
	var s := galaxy()
	s.tier = 2
	s.owner[1] = Survey.STRIKING
	s.drones[1] = 40.0
	s._end_strikes()
	assert_int(s.owner[1]).is_equal(Survey.OURS)
	assert_float(s.drones[1]).is_equal(40.0)


# ---------------------------------------------------------------- hop markup (user 2026-12-21)

func test_each_lane_hop_past_the_first_makes_a_hand_send_a_fifth_dearer() -> void:
	var s := galaxy()
	own(s, [1, 2], 10.0)
	s.drones[0] = 1000.0
	var one := s.send_price(10, 100.0, 1)  # PEA-SEUS A to TOMATO ACCOUNTS A: one lane.
	var three := s.send_price(3, 100.0, 0)  # Home, PEA-SEUS A, PEA-SEUS B, PEA-SEUS C: three lanes.
	assert_int(s.route(0, 3).size() - 1).is_equal(3)
	assert_float(one.coins).is_equal(s.send_price(10, 100.0).coins)
	assert_float(three.coins).is_equal_approx(ceilf(one.coins * 1.44), 1.0)
	assert_float(s.hop_markup(0, 3)).is_equal_approx(1.44, 1e-6)


func test_the_affordable_share_counts_the_hop_markup() -> void:
	var s := galaxy()
	own(s, [1, 2], 10.0)
	s.drones[0] = 100000.0
	s.save.coins = int(s.send_price(1, s.send_count(0, 1.0), 0).coins)  # Enough for all of it one hop away.
	assert_float(s.affordable_share(0, 1, 1.0)).is_equal(1.0)
	assert_float(s.affordable_share(0, 3, 1.0)).is_less(1.0)  # Three hops: ×1.44.
	assert_float(s.affordable_share(0, 3, 1.0)).is_greater(0.6)


func test_the_solar_system_and_overflow_stay_free_of_the_hop_markup() -> void:
	var s := galaxy()
	own(s, [1, 2], 10.0)
	s.tier = 0
	assert_float(s.hop_markup(0, 3)).is_equal(1.0)
