extends GdUnitTestSuite

const SCENE := preload("res://entities/telescope/universe.tscn")
## What each tier's board weighs in all, in Earths (SYSTEM, GALAXY, UNIVERSE).
const TIER_MASS: Array[float] = [333450.0, 5e17, 1e30]


func _universe() -> Universe:
	var universe: Universe = auto_free(SCENE.instantiate())
	add_child(universe)
	return universe


func test_hovering_a_body_rings_it_and_names_it() -> void:
	var universe := _universe()
	var mars := universe.get_node("Tiers/System/Mars") as Planet
	universe.hover(mars)
	assert_bool(mars.is_highlighted()).is_true()
	assert_str(universe.hovered.title).is_equal("MARS")
	universe.hover(null)
	assert_bool(mars.is_highlighted()).is_false()


func test_every_body_has_a_name_to_show() -> void:
	var universe := _universe()
	for body: Node in universe.find_children("*", "Planet", true, false):
		assert_str((body as Planet).title).is_not_empty()
	assert_object(universe.get_node("Tiers/System/Earth/Body/Moon")).is_instanceof(Planet)


func test_selecting_a_body_eases_the_camera_toward_it_and_backing_out_eases_home() -> void:
	var universe := _universe()
	var home := universe.camera.transform
	var saturn := universe.get_node("Tiers/System/Saturn") as Planet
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
	var moon := universe.get_node("Tiers/System/Earth/Body/Moon") as Planet
	universe.select(moon)
	universe.select(moon)
	universe.select(null)
	assert_array(picked).is_equal([moon, null])


## The farthest a body (or one of its moons) reaches from its orbit line, in scene units.
func _reach(planet: Planet) -> float:
	var reach := planet.size
	for moon in planet.get_node("Body").get_children():
		if moon is Planet:
			reach = maxf(reach, (moon as Planet).distance + (moon as Planet).size)
	return reach


func _top_level(universe: Universe) -> Array[Planet]:
	var out: Array[Planet] = []
	for node in universe.get_node("Tiers/System").get_children():
		if node is Planet:
			out.append(node as Planet)
	return out


## Titles of the top-level bodies out to `farthest` whose whole band (16 points round its outer edge)
## does not sit inside 95% of a 16:9 screen seen from `view`.
func _off_frame(view: Transform3D, farthest: float) -> Array[String]:
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = Vector2i(1600, 900)
	add_child(screen)
	var universe: Universe = SCENE.instantiate()
	screen.add_child(universe)
	universe.camera.transform = view
	var half := Vector2(screen.size) / 2.0
	var out: Array[String] = []
	for planet in _top_level(universe):
		if planet.distance <= 0.0 or planet.distance > farthest:
			continue
		var radius := planet.distance + _reach(planet)
		for k in 16:
			var at := Vector3(cos(TAU * k / 16.0), 0.0, sin(TAU * k / 16.0)) * radius
			var off := (universe.camera.unproject_position(at) - half).abs() / half
			if universe.camera.is_position_behind(at) or off.x > 0.95 or off.y > 0.95:
				out.append(planet.title)
				break
	return out


func test_the_home_view_frames_every_orbit_out_to_titan() -> void:
	var home := (SCENE.instantiate() as Universe)
	var view := (home.get_node("Camera") as Camera3D).transform
	home.free()
	assert_array(_off_frame(view, 31.5)).is_empty()


func test_extended_survey_frames_every_orbit_out_to_pluto() -> void:
	assert_array(_off_frame(Universe.EXTENDED_HOME, 47.0)).is_empty()


func test_extended_survey_pulls_the_camera_back_without_changing_its_pitch() -> void:
	var universe := _universe()
	var home := universe.camera.transform
	universe.set_home(Universe.EXTENDED_HOME)
	for i in 200:
		universe._process(0.05)
	assert_vector(universe.camera.basis.z).is_equal_approx(home.basis.z, Vector3.ONE * 0.001)
	assert_vector(universe.camera.basis.x).is_equal_approx(home.basis.x, Vector3.ONE * 0.001)
	assert_vector(universe.camera.position).is_equal_approx(Universe.EXTENDED_HOME.origin, Vector3.ONE * 0.01)
	assert_float(universe.camera.position.length()).is_greater(home.origin.length())


func test_no_two_orbit_bands_overlap() -> void:
	var bands: Array[Vector2] = []
	for planet in _top_level(_universe()):
		bands.append(Vector2(planet.distance - _reach(planet), planet.distance + _reach(planet)))
	bands.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	for i in range(1, bands.size()):
		assert_float(bands[i].x).override_failure_message("band %s overlaps %s" % [bands[i], bands[i - 1]]) \
				.is_greater(bands[i - 1].y)


func test_the_solar_system_lies_under_tiers_system() -> void:
	var universe := _universe()
	var system := universe.get_node("Tiers/System")
	assert_object(system.get_node("Sun")).is_instanceof(Planet)
	assert_object(system.get_node("SunLight")).is_instanceof(OmniLight3D)
	assert_object(universe.get_node("Camera").get_parent()).is_same(universe)
	for planet: Node in universe.find_children("*", "Planet", true, false):
		assert_bool(system.is_ancestor_of(planet) or universe.get_node("Tiers/Galaxy").is_ancestor_of(planet)).is_true()
	assert_int(system.find_children("*", "Planet", true, false).size()).is_equal(13)
	for tier in ["Tiers/Galaxy", "Tiers/Universe"]:
		assert_bool((universe.get_node(tier) as Node3D).visible).is_false()


func test_every_board_body_has_a_unique_index_counting_from_zero() -> void:
	var universe := _universe()
	for tier in 3:
		var board := universe.board(tier)
		for i in board.size():
			assert_int(board[i].index).override_failure_message("%s on tier %d" % [board[i].title, tier]).is_equal(i)
	assert_int(universe.board(0).size()).is_equal(13)
	assert_str(universe.board(0)[0].title).is_equal("EARTH")


func test_each_board_weighs_exactly_its_tier() -> void:
	var universe := _universe()
	for tier in 3:
		var board := universe.board(tier)
		if board.is_empty():
			continue  # Authored in later slices.
		var total := 0.0
		for planet in board:
			total += planet.mass
		assert_float(total / TIER_MASS[tier]).is_equal_approx(1.0, 1e-9)

## A launched survey on `universe`'s SYSTEM board, its board opened.
func _survey(universe: Universe, cards: Array[String] = []) -> Survey:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.stamped = PackedStringArray(cards)
	var survey := Survey.new()
	survey.load_from(save)
	survey.load_board(universe.board(0))
	survey.step(0.0)
	return survey


func test_the_planets_follow_the_survey_angles_and_states() -> void:
	var universe := _universe()
	var survey := _survey(universe, ["survey_drone"])
	survey.step(40.0)
	survey.resist[3] = survey.r0(3) / 2.0  # Mars half converted.
	universe.sync(survey)
	for planet in universe.board(0):
		assert_bool(planet.driven).is_true()
		assert_float(wrapf(planet.rotation.y, -PI, PI)).is_equal_approx(wrapf(survey.angle(planet.index), -PI, PI), 1e-4)
	var earth := universe.get_node("Tiers/System/Earth") as Planet
	var mars := universe.get_node("Tiers/System/Mars") as Planet
	var venus := universe.get_node("Tiers/System/Venus") as Planet
	assert_bool((earth.get_node("Body/Globe/State") as Node3D).visible).is_true()
	assert_bool((mars.get_node("Body/Globe/State") as Node3D).visible).is_true()
	assert_bool((venus.get_node("Body/Globe/State") as Node3D).visible).is_false()


func test_the_fleets_in_flight_are_drawn_between_the_bodies() -> void:
	var universe := _universe()
	var survey := _survey(universe, ["survey_drone"])
	survey.step(0.0)
	assert_bool(survey.send(0, 11)).is_true()
	universe.sync(survey)
	assert_int(universe.fleets.multimesh.visible_instance_count).is_equal(1)
	survey.step(1000.0)
	universe.sync(survey)
	assert_int(universe.fleets.multimesh.visible_instance_count).is_equal(0)


func test_extended_survey_moves_the_home_view_back_on_load() -> void:
	var universe := _universe()
	universe.sync(_survey(universe, ["extended_survey"]))
	assert_bool(universe.camera.transform.is_equal_approx(Universe.EXTENDED_HOME)).is_true()


func test_employee_of_the_month_puts_a_name_tag_on_drone_one() -> void:
	var universe := _universe()
	var survey := _survey(universe)
	universe.sync(survey)
	var tag := universe.get_node("DroneTag") as Label3D
	assert_bool(tag.visible).is_false()
	survey.save.survey_tree["employee_month"] = 1
	universe.sync(survey)
	assert_bool(tag.visible).is_true()


func test_the_scene_board_is_the_system_the_survey_tests_run_on() -> void:
	const SystemBoard := preload("res://tests/entities/telescope/system_board.gd")
	var board := _universe().board(0)
	for planet in board:
		assert_float(planet.mass).is_equal(SystemBoard.MASS[planet.index])
		assert_float(planet.r0).is_equal(SystemBoard.R0[planet.index])
		assert_str(planet.title).is_equal(SystemBoard.TITLE[planet.index])
	assert_int(board.size()).is_equal(SystemBoard.R0.size())


func test_the_home_moves_only_when_the_tier_or_the_extended_survey_changes() -> void:
	var universe := _universe()
	var survey := _survey(universe)
	universe.sync(survey)
	assert_bool(universe.view_of(null).is_equal_approx(universe.home_for(0, false))).is_true()
	var elsewhere := Transform3D(Basis.IDENTITY, Vector3(1, 2, 3))
	universe.set_home(elsewhere)
	universe.sync(survey)
	assert_bool(universe.view_of(null).is_equal_approx(elsewhere)).is_true()  # Not reset every frame.
	survey.save.stamped.append("extended_survey")
	universe.sync(survey)
	assert_bool(universe.view_of(null).is_equal_approx(Universe.EXTENDED_HOME)).is_true()
	assert_bool(universe.home_for(0, true).is_equal_approx(Universe.EXTENDED_HOME)).is_true()


func test_the_extended_survey_names_every_body_and_draws_small_ones_bigger() -> void:
	var universe := _universe()
	var survey := _survey(universe)
	universe.sync(survey)
	var moon := universe.get_node("Tiers/System/Earth/Body/Moon") as Planet
	assert_bool((moon.get_node("Body/Name") as Label3D).visible).is_false()
	assert_float(moon.radius()).is_equal_approx(moon.size, 1e-6)
	survey.save.stamped.append("extended_survey")
	universe.sync(survey)
	for planet in universe.board(0):
		var tag := planet.get_node("Body/Name") as Label3D
		assert_bool(tag.visible and tag.fixed_size).is_true()
		assert_str(tag.text).is_equal(planet.title)
		assert_float(planet.radius()).is_greater_equal(Universe.EXTENDED_MIN_RADIUS)
	assert_float(moon.size).is_equal(0.28)  # The authored size stays.


func test_every_orbit_ring_is_the_same_thin_width_at_any_distance() -> void:
	for planet in _top_level(_universe()):
		if planet.distance <= 0.0:
			continue
		var ring := planet.get_node("Ring") as MeshInstance3D
		var torus := ring.mesh as TorusMesh
		assert_float(torus.inner_radius).is_equal_approx(planet.distance - Planet.RING_WIDTH, 1e-5)
		assert_float(torus.outer_radius).is_equal_approx(planet.distance + Planet.RING_WIDTH, 1e-5)
		assert_vector(ring.scale).is_equal(Vector3.ONE)


func test_drone_ones_tag_and_trail_follow_its_fleet_not_any_earth_fleet() -> void:
	var universe := _universe()
	var survey := _survey(universe, ["survey_drone"])
	survey.save.survey_tree["employee_month"] = 1
	var tag := universe.get_node("DroneTag") as Label3D
	var trail := universe.get_node("DroneTrail") as MeshInstance3D
	assert_bool(survey.send(0, 11)).is_true()  # Drone 1 flies to Jupiter.
	survey.step(survey.fleets[0].arrive * 0.5)
	universe.sync(survey)
	assert_bool(tag.fixed_size).is_true()
	assert_bool(trail.visible).is_true()
	assert_float(trail.basis.x.length()).is_equal_approx(1.0, 1e-4)  # A streak along its path, not skewed.
	var flying := tag.position
	survey.step(1000.0)
	universe.sync(survey)
	assert_bool(trail.visible).is_false()
	assert_vector(tag.position).is_not_equal(flying)
	survey.drones[0] = 5.0
	survey.send(0, 2)  # Earth's other staff: Drone 1 stays at Jupiter.
	survey.step(0.5)
	universe.sync(survey)
	var jupiter := universe.get_node("Tiers/System/Jupiter") as Planet
	assert_vector(tag.position).is_equal_approx(universe.to_local(jupiter.centre()), Vector3.ONE * 0.01)
	assert_bool(trail.visible).is_false()


# ---------------------------------------------------------------- GALAXY (slice 2)

## GALAXY as authored (tools/survey_sim.py GALAXY_NODES): by index the titles, each target's rank in the
## intended capture order (-1: home) and its lanes. The boss CENTRAL FILING is the last index.
const GALAXY_TITLE: Array[String] = ["ORION SPUR (BRANCH OFFICE)", "PERSEUS A", "PERSEUS B", "PERSEUS C",
		"SAGITTARIUS A", "SAGITTARIUS B", "SAGITTARIUS C", "SCUTUM-CENTAURUS A", "SCUTUM-CENTAURUS B",
		"SCUTUM-CENTAURUS C", "NORMA ACCOUNTS A", "NORMA ACCOUNTS B", "NORMA ACCOUNTS C", "CORE ACCOUNTS A",
		"CORE ACCOUNTS B", "CENTRAL FILING"]
const GALAXY_RANK: Array[int] = [-1, 0, 4, 8, 1, 5, 9, 2, 6, 10, 3, 7, 11, 12, 13, 14]
const GALAXY_LANES := [[1, 4], [0, 2, 10], [1, 3, 11], [2, 12, 13], [0, 5, 7], [4, 6, 8], [5, 9, 14], [4, 8],
		[7, 5, 9], [8, 6, 15], [1, 11], [10, 2, 12], [11, 3, 15], [3, 14, 15], [6, 13, 15], [9, 12, 13, 14]]


func test_the_galaxy_has_sixteen_nodes_from_the_branch_office_to_central_filing() -> void:
	var board := _universe().board(1)
	assert_int(board.size()).is_equal(16)
	for planet in board:
		assert_str(planet.title).is_equal(GALAXY_TITLE[planet.index])
		assert_bool(planet.orbit_speed == 0.0 and not planet.orbit_ring).is_true()  # Static: lanes, no orbits.


func test_each_galaxy_node_resists_ten_times_the_last_in_capture_order_and_weighs_by_rank() -> void:
	var board := _universe().board(1)
	assert_float(board[0].r0).is_equal(100.0)
	assert_float(board[0].mass).is_equal(TIER_MASS[0])  # Home: the whole solar system, filed.
	for planet in board:
		var rank := GALAXY_RANK[planet.index]
		if rank < 0:
			continue
		assert_float(planet.r0 / (3e6 * pow(10.0, rank))).is_equal_approx(1.0, 1e-9)
		if planet.index != 15:  # CENTRAL FILING takes the rest of 5e17.
			assert_float(planet.mass / pow(10.0, 6.5 + 0.6 * rank)).is_equal_approx(1.0, 1e-9)


func test_galaxy_lanes_run_both_ways_with_two_to_four_neighbours_each() -> void:
	for planet in _universe().board(1):
		assert_array(planet.lanes).is_equal(GALAXY_LANES[planet.index])
		assert_int(planet.lanes.size()).is_between(2, 4)
		for j in planet.lanes:
			assert_bool(GALAXY_LANES[j].has(planet.index)).is_true()


func test_galaxy_lanes_average_about_twelve_hundredths_of_the_board_width() -> void:
	var board := _universe().board(1)
	var width := 0.0
	for planet in board:
		width = maxf(width, 2.0 * planet.distance)
	var widths: Array[float] = Survey.BOARD_WIDTH  # GALAXY's entry comes with survey.gd's slice 2.
	if widths.size() > 1:
		assert_float(widths[1]).is_equal_approx(width, 0.01)
	var total := 0.0
	var pairs := SurveyLanes.pairs(GALAXY_LANES)
	for pair in pairs:
		total += SurveyLanes.spot(board[pair.x]).distance_to(SurveyLanes.spot(board[pair.y]))
	assert_float(total / pairs.size() / width).is_between(0.11, 0.13)


func test_the_galaxy_fits_the_home_view_with_its_name_tags() -> void:
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = Vector2i(1600, 900)
	add_child(screen)
	var universe: Universe = SCENE.instantiate()
	screen.add_child(universe)
	universe.camera.transform = universe.home_for(1, true)
	var half := Vector2(screen.size) / 2.0
	for planet in universe.board(1):
		var at := universe.to_local(universe.get_node("Tiers/Galaxy").to_global(SurveyLanes.spot(planet)))
		for edge: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var off := (universe.camera.unproject_position(at + edge * 1.6 * planet.size) - half).abs() / half
			assert_bool(off.x < 0.92 and off.y < 0.88).override_failure_message("%s leaves the frame %s" % [planet.title, off]).is_true()


func test_the_tier_turn_backs_the_camera_off_twenty_times_without_changing_its_pitch() -> void:
	var home := _universe().home_for(0, false)
	var far := Universe.dollied(home)
	assert_bool(far.basis.is_equal_approx(home.basis)).is_true()
	var aim := Vector3(0.0, 0.0, home.origin.z - home.origin.y)  # The 45° view meets the board here.
	assert_float(far.origin.distance_to(aim) / home.origin.distance_to(aim)).is_equal_approx(20.0, 1e-3)
	assert_float(_universe().camera.far).is_greater(far.origin.distance_to(aim) + 50.0)  # The old board stays drawn.


## A launched survey on the GALAXY board, opened.
func _galaxy_survey(universe: Universe) -> Survey:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 1
	var survey := Survey.new()
	survey.load_from(save)
	survey.load_board(universe.board(1))
	survey.step(0.0)
	return survey


func test_only_the_current_tier_is_shown_and_can_be_picked() -> void:
	var universe := _universe()
	var system := universe.get_node("Tiers/System") as Node3D
	var galaxy := universe.get_node("Tiers/Galaxy") as Node3D
	assert_bool(galaxy.can_process()).is_false()  # Out of physics from the start: no hidden pick.
	universe.sync(_galaxy_survey(universe))
	assert_bool(galaxy.visible and galaxy.can_process()).is_true()
	assert_bool(system.visible or system.can_process()).is_false()
	for planet in universe.board(1):
		assert_bool((planet.get_node("Body/Name") as Label3D).visible).is_true()
	assert_bool(universe.camera.transform.is_equal_approx(universe.home_for(1, false))).is_true()


func test_the_stars_thicken_and_dim_as_the_view_backs_out_a_tier() -> void:
	var universe := _universe()
	var sky := universe.camera.environment.sky.sky_material as ShaderMaterial
	universe.sync(_survey(universe))
	assert_float(sky.get_shader_parameter(&"density")).is_equal(Universe.STAR_DENSITY[0])
	universe.sync(_galaxy_survey(universe))
	assert_float(sky.get_shader_parameter(&"density")).is_greater(Universe.STAR_DENSITY[0])
	assert_float(sky.get_shader_parameter(&"brightness")).is_less(Universe.STAR_BRIGHTNESS[0])


func test_during_a_tier_turn_the_old_board_stays_shown_until_the_turn_ends() -> void:
	var universe := _universe()
	var survey := _survey(universe)
	universe.sync(survey)
	universe.dolly_out()
	assert_bool(universe.view_of(null).is_equal_approx(Universe.dollied(universe.home_for(0, false)))).is_true()
	var galaxy := _galaxy_survey(universe)
	universe.sync(galaxy)
	assert_bool((universe.get_node("Tiers/System") as Node3D).visible).is_true()
	universe.end_turn()
	universe.sync(galaxy)
	assert_bool((universe.get_node("Tiers/Galaxy") as Node3D).visible).is_true()
	assert_bool(universe.camera.transform.is_equal_approx(universe.home_for(1, false))).is_true()


func test_galaxy_nodes_show_their_state_on_the_shell() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	universe.sync(survey)
	var home := universe.board(1)[0]
	assert_bool((home.get_node("Body/Globe/State") as Node3D).visible).is_true()
	assert_bool((universe.board(1)[1].get_node("Body/Globe/State") as Node3D).visible).is_false()
