extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")

const SCENE := preload("res://entities/telescope/universe.tscn")
## What each tier's board weighs in all, in Earths (SYSTEM, GALAXY, UNIVERSE).
const TIER_MASS: Array[float] = [333450.0, 5e17, 1e30]


func after_test() -> void:
	Engine.time_scale = 1.0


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
		assert_bool(system.is_ancestor_of(planet) or universe.get_node("Tiers/Galaxy").is_ancestor_of(planet)
				or universe.get_node("Tiers/Universe").is_ancestor_of(planet)).is_true()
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


## Rivals are other-vegetable conglomerates: every GALAXY and UNIVERSE body but home names one, in
## both languages, and none of them is anything in the cabbage family.
const VEGETABLES := {
	en = ["RADISH", "PEA", "SPUD", "TOMATO", "CORN", "FENNEL", "GOURD", "TURNIP", "OKRA", "PARSNIP",
			"CELERIAC", "LEEK", "SHALLOT", "AUBERGINE", "BEET", "ASPARAGUS", "LENTIL", "CHICKPEA"],
	de = ["RETTICH", "ERBSE", "KNOLL", "TOMATE", "MAIS", "FENCHEL", "GURKE", "RÜBE", "OKRA", "PASTINAKE",
			"SELLERIE", "LAUCH", "SCHALOTTE", "AUBERGINE", "BETE", "SPARGEL", "LINSE", "KICHERERBSE"],
}
const CABBAGE_FAMILY := ["CABBAGE", "KOHL", "KALE", "SPROUT", "BROCCOLI", "CAULIFLOWER", "SAVOY", "BROKKOLI", "WIRSING"]


func test_every_rival_body_is_named_after_a_vegetable_that_is_not_cabbage() -> void:
	var universe := _universe()
	var locale := TranslationServer.get_locale()
	for lang: String in VEGETABLES:
		TranslationServer.set_locale(lang)
		for tier in [1, 2]:
			for body: Planet in universe.board(tier).slice(1):
				var shown := tr(body.title)
				assert_bool(VEGETABLES[lang].any(func(v: String) -> bool: return shown.contains(v))) \
						.override_failure_message("%s (%s) names no vegetable" % [shown, lang]).is_true()
				assert_bool(CABBAGE_FAMILY.any(func(c: String) -> bool: return shown.contains(c))) \
						.override_failure_message("%s (%s) is cabbage" % [shown, lang]).is_false()
	TranslationServer.set_locale(locale)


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

## A launched survey on `universe`'s SYSTEM board, its board opened, past the first open's lesson
## unless `taught` is false.
func _survey(universe: Universe, cards: Array[String] = [], taught := true) -> Survey:
	var save := SaveGame.new()
	save.coins = 1_000_000_000_000_000  # Hand sends cost from GALAXY on (Survey.send_price).
	save.findings = 1_000_000_000
	save.findings_limit = 2_000_000_000
	save.rocket_launched = true
	save.survey_taught = taught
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


func test_a_body_shows_the_sum_of_our_fleets_flying_to_it_and_hides_it_at_zero() -> void:
	var universe := _universe()
	var survey := _survey(universe, ["survey_drone"])
	survey.step(0.0)
	var target := universe.board(0)[11] as Planet
	universe.sync(survey)
	assert_str(target.coming_shown()).is_empty()
	for count in [10.0, 15.0]:  # A hand send and an overflow flight: both count.
		var f := Survey.Fleet.new()
		f.source = 0
		f.target = 11
		f.count = count
		f.hand = count == 10.0
		f.arrive = 1.0e6
		survey.fleets.append(f)
	universe.sync(survey)
	assert_str(target.coming_shown()).is_equal(Num.big(25.0))
	survey.fleets.clear()
	universe.sync(survey)
	assert_str(target.coming_shown()).is_empty()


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


func test_every_fleet_in_flight_is_drawn_at_once() -> void:
	var universe := _universe()
	var survey := _survey(universe, ["survey_drone"])
	survey.step(0.0)
	survey.drones[0] = 400.0
	assert_bool(survey.send(0, 11, 0.5)).is_true()  # 200 to Jupiter: a whole faction's worth.
	assert_bool(survey.send(0, 3, 0.5)).is_true()  # 100 to Mars.
	assert_bool(survey.send(0, 2)).is_true()  # 100 to Mercury.
	survey.step(1.0)
	universe.sync(survey)
	var drawn := universe.fleets.multimesh.visible_instance_count
	assert_int(drawn).is_less_equal(SurveyFleets.MAX_SPECKS)
	var shown: Array[SurveyFleets.Speck] = []
	for f in survey.fleets:
		shown.append(Universe.fleet_speck(survey, f))
	var shares := SurveyFleets.shares(shown, Survey.SPECK[0])
	for n in shares:
		assert_int(n).is_greater(0)
	var px := SurveyInput.pixel_size(universe.camera, universe.to_global(Universe.dollied(universe.camera.transform, 0.0).origin))
	var ships := SurveyFleets.transforms(shown, Survey.SPECK[0], px)  # What sync hands the MultiMesh.
	assert_int(drawn).is_equal(ships.size())
	for k in shown.size():  # A ship of each fleet near its own line.
		var line_from := Vector3(shown[k].from.x, 0, shown[k].from.y)
		var line_to := Vector3(shown[k].to.x, 0, shown[k].to.y)
		var near := false
		for ship in ships:
			var at := ship.origin
			var flat := Vector3(at.x, 0, at.z)
			var closest := Geometry3D.get_closest_point_to_segment(flat, line_from, line_to)
			near = near or flat.distance_to(closest) < 0.05
		assert_bool(near).override_failure_message("fleet %d not drawn" % k).is_true()


func test_a_body_being_converted_shows_its_progress_on_a_filling_ring() -> void:
	var universe := _universe()
	var survey := _survey(universe, ["survey_drone"])
	survey.step(0.0)
	survey.resist[3] = survey.r0(3) * 0.4  # Mars 60% converted.
	universe.sync(survey)
	var mars := universe.get_node("Tiers/System/Mars") as Planet
	var ring := mars.get_node("Body/Progress") as MeshInstance3D
	assert_bool(ring.visible).is_true()
	assert_float(ring.get_instance_shader_parameter(&"progress")).is_equal_approx(0.6, 1e-5)
	assert_float(ring.scale.x).is_greater(mars.radius())  # Round the body, outside it.
	assert_bool((universe.get_node("Tiers/System/Venus/Body/Progress") as Node3D).visible).is_false()  # Untouched.


func test_a_converted_body_wears_the_done_tick_and_green_name_and_its_ring_comes_off() -> void:
	var universe := _universe()
	var survey := _survey(universe, ["survey_drone"])
	survey.step(0.0)
	survey.resist[3] = survey.r0(3) * 0.4
	universe.sync(survey)
	var mars := universe.get_node("Tiers/System/Mars") as Planet
	assert_bool(mars.is_done()).is_false()
	survey._capture(3)
	universe.sync(survey)
	assert_bool(mars.is_done()).is_true()
	assert_bool((mars.get_node("Body/Progress") as Node3D).visible).is_false()
	assert_object((mars.get_node("Body/Name") as Label3D).modulate).is_equal(Planet.DONE_INK)
	assert_bool((universe.get_node("Tiers/System/Earth") as Planet).is_done()).is_false()  # Home was never converted.
	assert_bool((universe.get_node("Tiers/System/Venus") as Planet).is_done()).is_false()


func test_extended_survey_moves_the_home_view_back_on_load() -> void:
	var universe := _universe()
	universe.sync(_survey(universe, ["extended_survey"]))
	assert_bool(universe.camera.transform.is_equal_approx(Universe.EXTENDED_HOME)).is_true()


## User 2026-12-20: the moving "INTERN 1 / EMPLOYEE OF THE MONTH" tag read as clutter; the card leaves only
## Drone 1's brighter trail.
func test_employee_of_the_month_puts_no_name_tag_on_the_map() -> void:
	var universe := _universe()
	assert_object(universe.get_node_or_null("DroneTag")).is_null()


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


func test_the_extended_survey_names_every_body_it_can_without_overlap_and_draws_small_ones_bigger() -> void:
	var universe := _universe()
	var survey := _survey(universe)
	universe.sync(survey)
	var moon := universe.get_node("Tiers/System/Earth/Body/Moon") as Planet
	assert_bool((moon.get_node("Body/Name") as Label3D).visible).is_false()
	assert_float(moon.radius()).is_equal_approx(moon.size, 1e-6)
	survey.save.stamped.append("extended_survey")
	universe.sync(survey)
	var shown: Array[Rect2] = []
	for planet in universe.board(0):
		var tag := planet.get_node("Body/Name") as Label3D
		assert_bool(tag.fixed_size).is_true()
		assert_str(tag.text).is_equal(planet.title)
		assert_float(planet.radius()).is_greater_equal(Universe.EXTENDED_MIN_RADIUS)
		if tag.visible:  # Every name that fits shows; one that would sit on another (the Moon on Earth) waits for a zoom.
			var box := planet.name_rect(universe.camera)
			for other in shown:
				assert_bool(box.intersects(other)).override_failure_message(planet.title).is_false()
			shown.append(box)
	assert_int(shown.size() * 2).is_greater(universe.board(0).size())
	assert_bool((universe.board(0)[0].get_node("Body/Name") as Label3D).visible).is_true()  # Home always keeps its name.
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


func test_drone_ones_trail_follows_its_fleet_not_any_earth_fleet() -> void:
	var universe := _universe()
	var survey := _survey(universe, ["survey_drone"])
	survey.save.survey_tree["employee_month"] = 1
	var trail := universe.get_node("DroneTrail") as MeshInstance3D
	assert_bool(survey.send(0, 11)).is_true()  # Drone 1 flies to Jupiter.
	survey.step(survey.fleets[0].arrive * 0.5)
	universe.sync(survey)
	assert_bool(trail.visible).is_true()
	assert_float(trail.basis.x.dot(trail.basis.z)).is_equal_approx(0.0, 1e-4)  # A streak along its path, not skewed.
	survey.step(1000.0)
	universe.sync(survey)
	assert_bool(trail.visible).is_false()
	survey.drones[0] = 5.0
	survey.send(0, 2)  # Earth's other staff: Drone 1 stays at Jupiter, no trail.
	survey.step(0.5)
	universe.sync(survey)
	assert_bool(trail.visible).is_false()


## EMPLOYEE OF THE MONTH on `survey`, Drone 1 sent from where it waits to the first neighbour that takes
## it, `share` of the way there; its fleet.
func _drone_one_flying(universe: Universe, survey: Survey, share: float) -> Survey.Fleet:
	survey.save.survey_tree["employee_month"] = 1
	var home := survey.drone_1
	survey.drones[home] = 41000.0
	var sent := survey.tier == 0 and survey.send(home, 11)  # SYSTEM: out to Jupiter.
	for j in universe.board(survey.tier)[home].lanes:
		if not sent:
			sent = survey.send(home, j)
	assert_bool(sent).is_true()
	var flying := survey.fleets.filter(func(g: Survey.Fleet) -> bool: return g.drone_1)
	assert_int(flying.size()).is_equal(1)
	var f: Survey.Fleet = flying[0]
	survey.time = lerpf(f.sent, f.arrive, share)
	return f


func test_drone_ones_trail_is_the_same_thin_streak_on_screen_on_every_board_and_zoom_and_stays_on_its_hop() -> void:
	for tier in 3:
		for wheel in [0, -3]:
			var universe := _universe()
			var survey := _survey(universe, ["survey_drone"]) if tier == 0 else _galaxy_survey(universe) if tier == 1 else _universe_survey(universe, Survey.new())
			var f := _drone_one_flying(universe, survey, 0.6)
			universe.sync(survey)
			universe.zoom_by(wheel)
			universe._process(10.0)  # The camera settles.
			universe.sync(survey)
			var trail := universe.get_node("DroneTrail") as MeshInstance3D
			var at := "tier %d, wheel %d" % [tier, wheel]
			assert_bool(trail.visible).override_failure_message(at).is_true()
			var eye := universe.camera
			var t := trail.global_transform
			var wide := eye.unproject_position(t.origin - t.basis.x * 0.5).distance_to(eye.unproject_position(t.origin + t.basis.x * 0.5))
			assert_float(wide).override_failure_message(at).is_equal_approx(Universe.TRAIL_WIDTH_PX, 1.0)
			var head := trail.transform.origin - trail.transform.basis.z * 0.5
			var tail := trail.transform.origin + trail.transform.basis.z * 0.5
			var long := eye.unproject_position(universe.to_global(head)).distance_to(eye.unproject_position(universe.to_global(tail)))
			assert_float(long).override_failure_message(at).is_between(Universe.TRAIL_PX * 0.5, Universe.TRAIL_PX * 1.2)
			var speck := Universe.fleet_speck(survey, f)
			assert_vector(head).override_failure_message(at).is_equal_approx(SurveyFleets.spot(speck.from, speck.to, speck.t), Vector3.ONE * 1e-3)
			var flat := Vector2(tail.x, tail.z)  # The tail lies on the hop, never short of where it left.
			assert_float(speck.from.distance_to(flat) + flat.distance_to(speck.to)).override_failure_message(at).is_equal_approx(speck.from.distance_to(speck.to), 1e-3)


func test_drone_ones_trail_starts_no_further_back_than_the_body_it_left() -> void:
	var speck := SurveyFleets.Speck.new(Vector2.ZERO, Vector2(100, 0), 0.001, 1.0)
	var ends := Universe.trail_ends(speck, 1.0)
	if not ends.is_empty():
		assert_float(ends[1].x).is_greater_equal(0.0)
	speck.t = 0.5
	ends = Universe.trail_ends(speck, 0.1)
	assert_vector(ends[0]).is_equal(SurveyFleets.spot(speck.from, speck.to, 0.5))
	assert_float(ends[0].x - ends[1].x).is_equal_approx(Universe.TRAIL_PX * 0.1, 1e-3)
	var streak := Universe.trail_transform(ends[0], ends[1], 0.1, Vector3(0, 0.7071, 0.7071))
	assert_float(streak.basis.x.length()).is_equal_approx(Universe.TRAIL_WIDTH_PX * 0.1, 1e-4)


# ---------------------------------------------------------------- GALAXY (slice 2)

## GALAXY as the survey tests run it (tools/survey_sim.py GALAXY_NODES): titles, each target's rank in
## the intended capture order (-1: home), r0, mass and lanes. The boss CENTRAL FENNELING is the last index.
const GalaxyBoard := preload("res://tests/entities/telescope/galaxy_board.gd")


func test_the_scene_galaxy_is_the_board_the_survey_tests_run_on() -> void:
	var board := _universe().board(1)
	assert_int(board.size()).is_equal(GalaxyBoard.TITLE.size())
	for planet in board:
		var i := planet.index
		assert_str(planet.title).is_equal(GalaxyBoard.TITLE[i])
		assert_float(planet.r0 / GalaxyBoard.r0(i)).is_equal_approx(1.0, 1e-9)
		assert_float(planet.mass / GalaxyBoard.mass(i)).is_equal_approx(1.0, 1e-9)
		assert_array(planet.lanes).is_equal(GalaxyBoard.LANES[i])
		assert_bool(planet.orbit_speed == 0.0 and not planet.orbit_ring).is_true()  # Static: lanes, no orbits.
	assert_float(board[0].mass).is_equal(TIER_MASS[0])  # Home: the whole solar system, filed.


func test_galaxy_lanes_run_both_ways_with_two_to_six_neighbours_each() -> void:
	for planet in _universe().board(1):
		assert_int(planet.lanes.size()).is_between(2, 6)
		for j in planet.lanes:
			assert_bool(GalaxyBoard.LANES[j].has(planet.index)).is_true()


func test_galaxy_lanes_are_drawn_about_a_tenth_of_the_board_width_long() -> void:
	var board := _universe().board(1)
	var width := 0.0
	for planet in board:
		width = maxf(width, 2.0 * planet.distance)
	assert_float(Survey.BOARD_WIDTH[1]).is_equal_approx(width, 0.01)
	var total := 0.0
	var pairs := SurveyLanes.pairs(GalaxyBoard.LANES)
	for pair in pairs:
		total += SurveyLanes.spot(board[pair.x]).distance_to(SurveyLanes.spot(board[pair.y]))
	assert_float(total / pairs.size() / width).is_between(0.08, 0.12)  # 0.102 as rings, 0.114 strung along the spiral (2026-12-22).
	assert_float(Survey.HOP[1]).is_greater(total / pairs.size() / width)  # A hop costs more than it looks: red tape.


func test_the_galaxy_fits_the_home_view_with_its_rings() -> void:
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
			var off := (universe.camera.unproject_position(at + edge * Planet.PROGRESS_RING * planet.size) - half).abs() / half
			assert_bool(off.x < 0.96 and off.y < 0.96).override_failure_message("%s leaves the frame %s" % [planet.title, off]).is_true()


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
	save.coins = 1_000_000_000_000_000  # Hand sends cost from GALAXY on (Survey.send_price).
	save.findings = 1_000_000_000
	save.findings_limit = 2_000_000_000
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
	assert_bool(universe.camera.transform.is_equal_approx(universe.home_for(1, false))).is_true()


func test_galaxy_names_home_and_the_boss_always_the_rest_on_hover_or_once_zoomed_in_where_they_fit() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	universe.sync(survey)
	var named := func(i: int) -> bool: return (universe.board(1)[i].get_node("Body/Name") as Label3D).visible
	assert_bool(named.call(0) and named.call(GalaxyBoard.BOSS)).is_true()
	assert_bool(named.call(5)).is_false()  # 38 names would pile up.
	universe.hover(universe.board(1)[5])
	universe.sync(survey)
	assert_bool(named.call(5)).is_true()
	universe.zoom = Universe.GALAXY_NAMES_ZOOM
	universe.sync(survey)
	assert_bool(named.call(0) and named.call(GalaxyBoard.BOSS) and named.call(5)).is_true()  # The hovered one beats a neighbour.
	universe.hover(null)
	universe.board(1)[7].show_name(true)
	universe.declutter_names(universe.board(1), [])
	var shown := universe.board(1).filter(func(p: Planet) -> bool: return p.name_shown())
	assert_int(shown.size()).is_greater(1)  # Zoomed in: every name that fits.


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
	for planet in universe.board(0):  # The shrinking board drops its name tags.
		assert_bool((planet.get_node("Body/Name") as Label3D).visible).is_false()
	var galaxy := _galaxy_survey(universe)
	universe.sync(galaxy)
	assert_bool((universe.get_node("Tiers/System") as Node3D).visible).is_true()
	universe.end_turn()
	universe.sync(galaxy)
	assert_bool((universe.get_node("Tiers/Galaxy") as Node3D).visible).is_true()
	assert_bool(universe.camera.transform.is_equal_approx(universe.home_for(1, false))).is_true()


func test_a_galaxy_body_shows_overstaffed_with_the_headcount_at_work() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("en")  # The English text: the machine's own locale may be German.
	assert_str(Universe.status_tag(survey, 25)).is_empty()
	var cap := Survey.headcount(survey.save, survey.r0(25))
	survey.drones[25] = cap + 5.0
	var over := "OVERSTAFFED · %s AT WORK" % Num.big(floorf(cap))
	assert_str(Universe.status_tag(survey, 25)).is_equal(over)
	assert_str(Universe.status_tag(survey, 26)).is_empty()
	universe.sync(survey)
	assert_str(universe.board(1)[25].tag_text()).is_equal(over)
	assert_str(universe.board(1)[26].tag_text()).is_empty()
	TranslationServer.set_locale(was)


func test_a_grey_bodys_count_reads_interns_spent_over_interns_it_takes_like_its_ring() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	var i := -1
	for j in survey.size():
		if i < 0 and survey.owner[j] == Survey.GREY and survey.eligible(j) and not survey.is_holding(j):
			i = j
	survey.resist[i] = survey.r0(i) * 0.25  # Three quarters worn down.
	survey.drones[i] = 1.0
	universe.sync(survey)
	var planet := universe.board(1)[i]
	assert_str(planet.count_shown()).is_equal(Num.big(floorf(survey.spent(i))))
	assert_str(planet.needs_shown()).is_equal("/ " + Num.big(ceilf(survey.needs(i))))
	assert_float(survey.spent(i) / survey.needs(i)).is_equal_approx(survey.progress(i), 1e-6)
	assert_float(survey.progress(i)).is_equal_approx(0.75, 1e-6)
	assert_str(Universe.status_tag(survey, i)).is_empty()  # No UNDERSTAFFED any more.


func test_a_galaxy_fleet_flies_along_its_lanes_hop_by_hop() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	survey.owner[25] = Survey.OURS  # PEA-SEUS A: the way through to PEA-SEUS C.
	survey.drones[0] = 10.0
	assert_bool(survey.send(0, 27)).is_true()
	var f := survey.fleets[0]
	survey.time = lerpf(f.sent, f.arrive, 0.75)  # Halfway down the second hop.
	var speck := Universe.fleet_speck(survey, f)
	assert_vector(speck.from).is_equal_approx(survey.position(25), Vector2.ONE * 1e-4)
	assert_vector(speck.to).is_equal_approx(survey.position(27), Vector2.ONE * 1e-4)
	assert_float(speck.t).is_equal_approx(0.5, 1e-6)


func test_galaxy_nodes_show_their_state_on_the_shell() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	universe.sync(survey)
	var home := universe.board(1)[0]
	assert_bool((home.get_node("Body/Globe/State") as Node3D).visible).is_true()
	assert_bool((universe.board(1)[1].get_node("Body/Globe/State") as Node3D).visible).is_false()


func test_the_galaxy_shows_no_head_office_at_all() -> void:
	var universe := _universe()
	universe.sync(_galaxy_survey(universe))
	assert_object(universe.get_node_or_null("Tiers/Galaxy/HeadOffice")).is_null()
	assert_bool(universe.station.is_visible_in_tree()).is_false()


## The GALAXY home in a 1600 × 900 frame: the universe, its camera there, and the screen half size.
func _galaxy_frame() -> Array:
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = Vector2i(1600, 900)
	add_child(screen)
	var universe: Universe = SCENE.instantiate()
	screen.add_child(universe)
	universe.camera.transform = universe.home_for(1)
	return [universe, Vector2(screen.size) / 2.0]


func test_every_galaxy_node_sits_inside_ninety_five_percent_of_the_home_frame() -> void:
	var frame := _galaxy_frame()
	var universe: Universe = frame[0]
	var half: Vector2 = frame[1]
	for planet in universe.board(1):
		var at := universe.to_local(planet.centre())
		for edge: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var off := (universe.camera.unproject_position(at + edge * planet.size) - half).abs() / half
			assert_bool(off.x < 0.95 and off.y < 0.95).override_failure_message("%s leaves the frame %s" % [planet.title, off]).is_true()


func test_the_universe_has_a_home_of_its_own() -> void:
	var universe := _universe()
	assert_bool(universe.home_for(2).is_equal_approx(Universe.UNIVERSE_HOME)).is_true()
	assert_bool(universe.home_for(2).is_equal_approx(universe.home_for(1))).is_false()


func test_pickets_are_drawn_as_grey_sage_specks_on_the_body_they_picket() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	survey.owner[2] = Survey.UNAFFILIATED
	survey.drones[2] = 50.0
	universe.sync(survey)
	var pickets := universe.get_node("Pickets") as SurveyFleets
	assert_int(pickets.multimesh.visible_instance_count).is_equal(10)  # 50 pickets at 5 drones a speck.
	var clusters := Universe.picket_specks(survey)
	assert_int(clusters.size()).is_equal(1)
	assert_vector(clusters[0].from).is_equal_approx(survey.position(2), Vector2.ONE * 1e-3)
	assert_vector(clusters[0].to).is_equal_approx(survey.position(2), Vector2.ONE * 1e-3)
	assert_float(clusters[0].count).is_equal(50.0)
	assert_object(pickets.multimesh.mesh).is_not_same(universe.fleets.multimesh.mesh)  # Their own ink.


func test_the_body_where_a_works_council_forms_wears_the_warning_ring() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	survey.owner[1] = Survey.OURS
	survey.walk_from = 1
	survey.walk_at = survey.time + 5.0
	universe.sync(survey)
	assert_bool(universe.board(1)[1].is_warned()).is_true()
	assert_bool(universe.board(1)[2].is_warned()).is_false()
	survey.walk_at = -1.0
	universe.sync(survey)
	assert_bool(universe.board(1)[1].is_warned()).is_false()


func test_a_forming_works_council_shows_a_tapping_hand_until_it_is_calmed_or_walks_out() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	survey.owner[1] = Survey.OURS
	survey.walk_from = 1
	survey.walk_at = survey.time + 5.0
	universe.sync(survey)
	assert_bool(universe.board(1)[1].hint_shown()).is_true()
	assert_bool(universe.board(1)[2].hint_shown()).is_false()
	survey.walk_at = -1.0  # Calmed, or the strike started: either way the council is gone.
	survey.walk_from = -1
	universe.sync(survey)
	assert_bool(universe.board(1)[1].hint_shown()).is_false()


func test_while_the_turn_dollies_out_the_old_board_stands_still() -> void:
	var universe := _universe()
	var survey := _survey(universe, ["survey_drone"])
	universe.sync(survey)
	assert_bool(survey.send(0, 11)).is_true()
	universe.dolly_out()
	var mars := universe.get_node("Tiers/System/Mars") as Planet
	var angle := mars.rotation.y
	survey.step(30.0)
	universe.sync(survey)
	assert_float(mars.rotation.y).is_equal(angle)
	assert_int(universe.fleets.multimesh.visible_instance_count).is_equal(0)


# ---------------------------------------------------------------- UNIVERSE (slice 3)

## tools/survey_sim.py universe_board: the 8 holdings by index, smallest first, with their share of the
## universe (the largest absorbs the rounding); the other 28 clusters rank by depth from LOCAL GROUP.
const HOLDING_AT: Array[int] = [2, 4, 6, 10, 14, 18, 23, 28]
const HOLDING_SHARE: Array[float] = [0.002, 0.006, 0.015, 0.03, 0.06, 0.12, 0.27, 0.497]
const UniverseBoard := preload("res://tests/entities/telescope/universe_board.gd")


## A launched survey (`survey`) opened on `universe`'s UNIVERSE board.
func _universe_survey(universe: Universe, survey: Survey) -> Survey:
	var save := SaveGame.new()
	save.rocket_launched = true
	save.survey_tier = 2
	save.coins = 1_000_000_000_000_000
	survey.load_from(save)
	survey.load_board(universe.board(2))
	survey.step(0.0)
	return survey


func test_the_scene_universe_is_the_board_the_survey_tests_run_on() -> void:
	var board := _universe().board(2)
	assert_int(board.size()).is_equal(UniverseBoard.TITLE.size())
	for planet in board:
		var i := planet.index
		assert_str(planet.title).is_equal(UniverseBoard.TITLE[i])
		assert_float(planet.r0 / UniverseBoard.r0(i)).is_equal_approx(1.0, 1e-9)
		assert_float(planet.mass / UniverseBoard.mass(i)).override_failure_message(planet.title).is_equal_approx(1.0, 1e-6 if i == 28 else 1e-9)
		assert_array(planet.lanes).is_equal(UniverseBoard.LANES[i])
		assert_bool(UniverseBoard.HOLDING.has(i)).override_failure_message(planet.title).is_equal(planet.r0 > Survey.TOP_R0)


func test_the_scene_universe_is_the_board_the_survey_sim_authors() -> void:
	var board := _universe().board(2)
	assert_int(board.size()).is_equal(73)  # LOCAL GROUP, 28 filament clusters, 8 holdings, 36 cheap ones.
	assert_str(board[0].title).is_equal("LOCAL GROUP (HEAD OFFICE)")
	assert_float(board[0].r0).is_equal(100.0)
	assert_float(board[0].mass).is_equal(TIER_MASS[1])  # Home: the whole galaxy, filed.
	var ranks := {}
	for planet in board:
		if planet.index == 0 or HOLDING_AT.has(planet.index):
			continue
		var rank := floori(log(planet.r0 / 1e17) / log(20.0) + 1e-9)  # Its own r0 (x1.5 per earlier cluster of its rank) stays under the next rank.
		assert_int(rank).is_between(0, 27)
		assert_float(planet.r0 / UniverseBoard.r0(planet.index)).is_equal_approx(1.0, 1e-9)
		assert_float(planet.mass / pow(10.0, 18.0 + 8.0 * rank / 27.0)).is_equal_approx(1.0, 1e-9)
		if planet.index < 37:
			ranks[rank] = true
	assert_int(ranks.size()).is_equal(28)  # The 28 filament clusters: one at each rank.
	for h in HOLDING_AT.size():
		var holding := board[HOLDING_AT[h]]
		assert_float(holding.r0).override_failure_message(holding.title).is_equal(1e300)
		assert_float(holding.mass / (HOLDING_SHARE[h] * TIER_MASS[2])).is_equal_approx(1.0, 1e-3 if h == 7 else 1e-9)


func test_universe_filaments_run_both_ways_and_reach_every_holding_from_local_group() -> void:
	var board := _universe().board(2)
	for planet in board:
		for j in planet.lanes:
			assert_bool(board[j].lanes.has(planet.index)).override_failure_message(planet.title).is_true()
	for i in HOLDING_AT:
		assert_int(board[i].lanes.size()).is_equal(1)  # Each holding ends its filament.
	var seen := {0: true}
	var edge: Array[int] = [0]
	while not edge.is_empty():
		var next: Array[int] = []
		for i in edge:
			for j in board[i].lanes:
				if not seen.has(j):
					seen[j] = true
					next.append(j)
		edge = next
	assert_int(seen.size()).is_equal(board.size())


func test_the_doubled_universe_has_about_twice_the_old_37_nodes() -> void:
	var board := _universe().board(2)
	assert_int(board.size()).is_between(70, 76)
	for i in board.size():
		assert_int(board[i].index).is_equal(i)


func test_cheap_clusters_wait_within_two_hops_of_local_group() -> void:
	var board := _universe().board(2)
	var near := 0
	for planet in board:
		if planet.index == 0 or planet.r0 > 1e17 * pow(20.0, 3):
			continue  # Only the cheapest four ranks count.
		var hops := 1 if planet.lanes.has(0) else 2 if planet.lanes.any(func(j: int) -> bool: return board[j].lanes.has(0)) else 99
		near += int(hops <= 2)
	assert_int(near).is_greater_equal(16)  # The inner belt: something easy on every side of home.


func test_the_new_clusters_never_touch_a_holding_and_every_holding_keeps_its_one_filament() -> void:
	var board := _universe().board(2)
	for i in HOLDING_AT:
		assert_int(board[i].lanes.size()).is_equal(1)
	for planet in board.slice(37):
		assert_float(planet.r0).is_less(Survey.TOP_R0 * 1.000001)
		for j in planet.lanes:
			assert_bool(HOLDING_AT.has(j)).override_failure_message(planet.title).is_false()


func test_universe_filaments_average_about_a_tenth_of_the_board_width() -> void:
	var board := _universe().board(2)
	var width := 0.0
	var lanes: Array = []
	for planet in board:
		width = maxf(width, 2.0 * planet.distance)
		lanes.append(planet.lanes)
	assert_float(Survey.BOARD_WIDTH[2]).is_equal_approx(width, 0.01)
	var total := 0.0
	var pairs := SurveyLanes.pairs(lanes)
	for pair in pairs:
		total += SurveyLanes.spot(board[pair.x]).distance_to(SurveyLanes.spot(board[pair.y]))
	assert_float(total / pairs.size() / width).is_between(0.08, 0.105)  # The inner knots: short hops.


func test_every_universe_cluster_sits_inside_ninety_five_percent_of_the_home_frame() -> void:
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = Vector2i(1600, 900)
	add_child(screen)
	var universe: Universe = SCENE.instantiate()
	screen.add_child(universe)
	universe.camera.transform = universe.home_for(2)
	var half := Vector2(screen.size) / 2.0
	for planet in universe.board(2):
		var at := universe.to_local(planet.centre())
		for edge: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var off := (universe.camera.unproject_position(at + edge * planet.size) - half).abs() / half
			assert_bool(off.x < 0.95 and off.y < 0.95).override_failure_message("%s leaves the frame %s" % [planet.title, off]).is_true()


func test_the_head_office_sits_on_local_group_at_the_board_centre() -> void:
	var universe := _universe()
	var station := universe.get_node("Tiers/Universe/HeadOffice") as HeadOffice
	assert_object(universe.station).is_same(station)
	var home := universe.board(2)[0].centre()
	assert_float(Vector2(station.global_position.x, station.global_position.z).distance_to(Vector2(home.x, home.z))).is_less(0.01)
	assert_int(station.stage).is_equal(HeadOffice.STAGE_COMMISSIONED)  # It only ever shows built.


func test_on_the_universe_the_station_is_captioned_not_to_scale() -> void:
	var universe := _universe()
	var survey := _universe_survey(universe, Survey.new())
	survey.save.survey_tree["employee_month"] = 1
	universe.sync(survey)
	var caption := universe.get_node("Tiers/Universe/Caption") as Label3D
	assert_str(caption.text).is_equal("NOT TO SCALE (LEGAL)")
	assert_bool(caption.is_visible_in_tree()).is_true()


func test_the_universe_station_shows_only_once_commissioned_and_then_built() -> void:
	var universe := _universe()
	var survey := _universe_survey(universe, Survey.new())  # THE HEAD OFFICE not stamped: nothing commissions.
	survey.save.stamped.append_array(["station_heart", "station_leaves"])  # Retired sections an old save kept.
	universe.sync(survey)
	assert_bool(survey.save.station_commissioned).is_false()
	assert_bool(universe.station.visible).is_false()
	survey.save.stamped.append(Survey.CARD_STALK)
	survey.step(0.0)
	universe.sync(survey)
	assert_bool(universe.station.visible).is_true()
	assert_int(universe.station.stage).is_equal(HeadOffice.STAGE_COMMISSIONED)


func test_commissioning_flies_the_station_in_and_lands_it_on_its_place() -> void:
	var universe := _universe()
	var home := universe.station.position
	universe.commission()
	assert_float(universe.station.position.distance_to(home)).is_greater(10.0)
	assert_bool(universe.commissioning()).is_true()
	universe._opening.custom_step(Universe.FLY_SECONDS + HeadOffice.OPEN_SECONDS + 0.1)
	assert_bool(universe.station.position.is_equal_approx(home)).is_true()
	assert_float(universe.station.open_amount).is_equal_approx(1.0, 1e-6)

func test_the_head_office_is_drawn_at_half_its_first_size() -> void:
	var universe := _universe()
	# First drawn at 4.4 (UNIVERSE; 5.72 once the board was drawn 1.3x wider) and 1.3 (GALAXY's scaffold, after it moved back into the frame); the user asked for it 50% smaller.
	assert_vector(universe.station.global_basis.get_scale()).is_equal_approx(Vector3.ONE * 2.86, Vector3.ONE * 1e-3)


func test_the_head_office_barrel_stays_short_of_the_inner_ring() -> void:
	var universe := _universe()
	var station := universe.station
	var muzzle := station.get_node("Model/Station/Muzzle") as Node3D
	var reach := Vector2(muzzle.global_position.x, muzzle.global_position.z).distance_to(Vector2(station.global_position.x, station.global_position.z))
	var clear := INF
	for planet in universe.board(2).slice(1):
		clear = minf(clear, planet.distance - planet.size)
	assert_float(reach).is_less(clear)

func test_the_holdings_are_drawn_bigger_than_every_normal_cluster() -> void:
	var universe := _universe()
	universe.camera.transform = universe.home_for(2)
	var board := universe.board(2)
	var smallest_holding := INF
	var largest_cluster := 0.0
	for planet in board.slice(1):  # On screen: a body further from the camera is built a little bigger.
		if HOLDING_AT.has(planet.index):
			smallest_holding = minf(smallest_holding, _home_ring(universe, planet))
		else:
			largest_cluster = maxf(largest_cluster, _home_ring(universe, planet))
	assert_float(smallest_holding).is_greater(largest_cluster)


func test_every_universe_node_is_a_cluster_of_galaxies_with_more_of_them_the_bigger_it_is() -> void:
	var board := _universe().board(2)
	for planet in board:
		var galaxies := (planet.get_node("Body/Globe/Galaxies") as MultiMeshInstance3D).multimesh
		assert_int(galaxies.instance_count).is_equal(GalaxyCluster.count_for(planet.size))
		assert_int(galaxies.instance_count).is_greater_equal(GalaxyCluster.BASE)
	assert_int(GalaxyCluster.count_for(2.0)).is_greater(GalaxyCluster.count_for(1.0))  # A holding is denser.
	assert_int(GalaxyCluster.count_for(3.5)).is_greater(GalaxyCluster.count_for(2.0))  # HEAD OFFICE more so.


func test_a_clusters_galaxies_stand_at_different_heights_and_tilts_not_flat_on_the_board() -> void:
	var placed := GalaxyCluster.layout(7, 1.0)
	var low := INF
	var high := -INF
	var tilts := {}
	for g: Dictionary in placed:
		var disc: Transform3D = g.disc
		low = minf(low, disc.origin.y)
		high = maxf(high, disc.origin.y)
		var normal := disc.basis.y.normalized()
		assert_float(normal.dot(Vector3.UP)).is_less(0.98)  # Every disc is tilted off the board plane.
		assert_float(normal.dot(Vector3.UP)).is_greater(0.5)  # But never edge-on: it still reads from above.
		tilts[snappedf(normal.dot(Vector3.UP), 0.05)] = true
	assert_float(high - low).is_greater(0.3)
	assert_int(tilts.size()).is_greater(2)
	assert_float((placed[0].disc as Transform3D).basis.get_scale().x).is_greater((placed[1].disc as Transform3D).basis.get_scale().x)


func test_the_universe_names_only_home_and_the_holdings() -> void:
	var universe := _universe()
	universe.sync(_universe_survey(universe, Survey.new()))
	for planet in universe.board(2):
		var named := (planet.get_node("Body/Name") as Label3D).visible
		assert_bool(named).override_failure_message(planet.title).is_equal(planet.index == 0 or HOLDING_AT.has(planet.index))
	assert_bool(universe.camera.transform.is_equal_approx(universe.home_for(2))).is_true()


func test_the_head_office_turns_its_barrel_toward_the_cluster_it_aims_at() -> void:
	var universe := _universe()
	universe.sync(_universe_survey(universe, Survey.new()))
	var muzzle := universe.station.get_node("Model/Station/Muzzle") as Node3D
	for i: int in [2, 23, 28, 33]:
		var planet := universe.board(2)[i]
		var to := planet.centre() - universe.station.global_position
		universe.show_station(Universe.heading_to(to), 0.0, false, -1, false, 0.0)
		var aim := muzzle.global_position - universe.station.global_position
		assert_float(absf(Vector2(aim.x, aim.z).angle_to(Vector2(to.x, to.z)))).override_failure_message(planet.title).is_less(0.01)


func test_the_directive_beam_runs_from_the_lens_to_its_target_only_while_firing() -> void:
	var universe := _universe()
	universe.sync(_universe_survey(universe, Survey.new()))
	var target := universe.board(2)[10]
	var beam := universe.station.beam
	var heading := Universe.heading_to(target.centre() - universe.station.global_position)
	universe.show_station(heading, 0.0, true, 10, false, 0.0)
	assert_bool(beam.visible).is_true()
	var tip := (beam.get_parent() as Node3D).to_global(Vector3(0.0, 0.0, -beam.scale.y))
	assert_float(Vector2(tip.x, tip.z).distance_to(Vector2(target.centre().x, target.centre().z))).is_less(0.1)
	universe.show_station(heading, 0.0, false, 10, false, 0.0)
	assert_bool(beam.visible).is_false()


func test_the_servo_whines_only_while_the_head_office_turns() -> void:
	var universe := _universe()
	universe.sync(_universe_survey(universe, Survey.new()))
	var servo := universe.get_node("Tiers/Universe/Sounds/Servo") as AudioStreamPlayer
	universe.show_station(0.0, 0.0, false, -1, false, 0.0)
	universe._process(0.016)
	assert_bool(servo.playing).is_false()  # Standing still: silent.
	universe.show_station(0.1, 0.0, false, -1, false, 0.0)
	universe._process(0.016)
	assert_bool(servo.playing).is_true()
	universe.show_station(0.1, 0.0, false, -1, false, 0.0)
	universe._process(0.1)
	assert_bool(servo.playing).is_true()  # One frame with no step does not cut it.
	universe._process(Universe.LOOP_HOLD)
	assert_bool(servo.playing).is_false()  # Stopped turning: it stops.


func test_the_beam_buzzes_only_while_the_head_office_fires() -> void:
	var universe := _universe()
	universe.sync(_universe_survey(universe, Survey.new()))
	var buzz := universe.get_node("Tiers/Universe/Sounds/BeamBuzz") as AudioStreamPlayer
	universe.show_station(0.0, 0.5, false, -1, false, 0.0)
	universe._process(0.016)
	assert_bool(buzz.playing).is_false()  # Charging is not firing.
	universe.show_station(0.0, 0.0, true, 10, false, 0.0)
	universe._process(0.016)
	assert_bool(buzz.playing).is_true()
	universe.show_station(0.0, 0.0, false, 10, false, 0.0)
	universe._process(Universe.LOOP_HOLD)
	assert_bool(buzz.playing).is_false()


func test_the_head_office_hums_only_in_the_last_part_of_its_charge_rising_as_it_fills() -> void:
	var universe := _universe()
	universe.sync(_universe_survey(universe, Survey.new()))
	var hum := universe.get_node("Tiers/Universe/Sounds/Charge") as AudioStreamPlayer
	universe.show_station(0.0, 0.5, false, -1, false, 0.0)
	universe._process(0.016)
	assert_bool(hum.playing).is_false()  # Most of the charge is silent: it would drone on for a minute.
	universe.show_station(0.0, Universe.CHARGE_HUM_FROM + 0.02, false, -1, false, 0.0)
	universe._process(0.016)
	assert_bool(hum.playing).is_true()
	var low := hum.pitch_scale
	universe.show_station(0.0, 0.98, false, -1, false, 0.0)
	universe._process(0.016)
	assert_bool(hum.playing).is_true()
	assert_float(hum.pitch_scale).is_greater(low)
	universe.show_station(0.0, 0.0, true, 10, false, 0.0)
	universe._process(Universe.LOOP_HOLD)
	assert_bool(hum.playing).is_false()  # Firing: the beam's buzz takes over.


func test_a_raid_ticks_down_its_last_seconds_only() -> void:
	var survey := _galaxy_survey(_universe())
	survey.owner.fill(Survey.OURS)
	survey.drones.fill(10.0)
	survey.raid_next = survey.time + 2.0
	assert_int(Universe.raid_tick(survey)).is_equal(0)  # Nobody to raid from: no raid coming.
	survey.owner[2] = Survey.UNAFFILIATED
	survey.drones[2] = 40.0
	for left_tick: Array in [[8.0, 0], [3.5, 0], [3.0, 3], [2.4, 3], [1.2, 2], [0.3, 1]]:
		survey.raid_next = survey.time + float(left_tick[0])
		assert_int(Universe.raid_tick(survey)).override_failure_message(str(left_tick)).is_equal(left_tick[1])
	survey.tier = 0
	assert_int(Universe.raid_tick(survey)).is_equal(0)  # No raids on SYSTEM.


func test_the_servo_and_beam_sounds_loop_for_as_long_as_the_station_moves_or_fires() -> void:
	var universe := _universe()
	for path: String in ["Tiers/Universe/Sounds/Servo", "Tiers/Universe/Sounds/BeamBuzz", "Tiers/Universe/Sounds/Charge"]:
		var stream := (universe.get_node(path) as AudioStreamPlayer).stream as AudioStreamWAV
		assert_int(stream.loop_mode).override_failure_message(path).is_equal(AudioStreamWAV.LOOP_FORWARD)


func test_the_finale_beam_buzzes_while_it_fires_and_the_cut_to_the_desk_silences_it() -> void:
	var universe := _universe()
	var survey := _universe_survey(universe, Survey.new())
	survey.save.station_commissioned = true
	universe.sync(survey)
	var buzz := universe.get_node("Tiers/Universe/Sounds/BeamBuzz") as AudioStreamPlayer
	var servo := universe.get_node("Tiers/Universe/Sounds/Servo") as AudioStreamPlayer
	universe.start_finale(0.3)
	universe._sync_finale(0.1)
	universe._process(0.016)
	assert_bool(servo.playing).is_true()  # The finale's turn whines too.
	assert_bool(buzz.playing).is_false()
	universe.finale_firing = true
	universe._sync_finale(0.1)
	universe._process(0.016)
	assert_bool(buzz.playing).is_true()
	universe.end_finale()
	assert_bool(buzz.playing or servo.playing).is_false()


func test_the_head_office_charges_with_motes_and_peeling_leaves_and_rests_a_crack_open() -> void:
	var universe := _universe()
	universe.sync(_universe_survey(universe, Survey.new()))
	var station := universe.station
	universe.show_station(0.0, 0.5, false, -1, false, 10.0)
	assert_bool(station.charge.visible and station.charge.emitting).is_true()
	assert_float(station.open_amount).is_equal_approx(0.5, 1e-4)
	universe.show_station(0.0, 0.0, true, 5, false, 10.0)  # The shot: fully open, no motes.
	assert_bool(station.charge.emitting).is_false()
	assert_float(station.open_amount).is_equal_approx(1.0, 1e-4)
	universe.show_station(0.0, 0.0, false, -1, false, 10.0)
	assert_float(station.open_amount).is_equal(0.0)
	universe.show_station(0.0, 0.0, false, -1, true, 10.0)  # OPEN DOOR POLICY.
	assert_float(station.open_amount).is_equal_approx(HeadOffice.DOOR_AMOUNT, 1e-4)


func test_the_leaves_ease_to_rest_rather_than_snap() -> void:
	var universe := _universe()
	universe.sync(_universe_survey(universe, Survey.new()))
	universe.show_station(0.0, 0.0, true, 5, false, 10.0)
	universe.show_station(0.0, 0.0, false, -1, false, 0.25)
	assert_float(universe.station.open_amount).is_equal_approx(1.0 - Universe.LEAF_EASE * 0.25, 1e-4)


func test_the_queue_tags_number_the_clusters_queued_for_a_directive() -> void:
	var universe := _universe()
	universe.sync(_universe_survey(universe, Survey.new()))
	universe.show_queue([10, 2])
	var tags: Array[Label3D] = []
	for k in 3:
		tags.append(universe.get_node("Tiers/Universe/QueueTag%d" % (k + 1)) as Label3D)
	assert_bool(tags[0].visible and tags[1].visible).is_true()
	assert_bool(tags[2].visible).is_false()
	assert_str(tags[0].text).is_equal("1")
	assert_vector(tags[0].global_position).is_equal_approx(universe.board(2)[10].centre(), Vector3.ONE * 1e-3)
	assert_vector(tags[1].global_position).is_equal_approx(universe.board(2)[2].centre(), Vector3.ONE * 1e-3)
	universe.show_queue([])
	assert_bool(tags[0].visible).is_false()


func test_the_final_directive_turns_at_its_own_speed() -> void:
	# The finale's turn takes no save: one second is FINALE_TURN, the short way round.
	assert_float(Universe.finale_turn(0.0, PI * 0.9, 1.0)).is_equal_approx(Universe.FINALE_TURN, 1e-6)
	assert_float(Universe.finale_turn(0.0, -PI * 0.9, 1.0)).is_equal_approx(-Universe.FINALE_TURN, 1e-6)
	assert_float(Universe.finale_turn(0.0, 0.01, 1.0)).is_equal_approx(0.01, 1e-6)  # Never past its aim.


func test_the_final_directive_turns_slower_than_the_station_in_play() -> void:
	assert_float(rad_to_deg(Universe.FINALE_TURN)).is_equal_approx(7.0, 0.5)
	assert_float(Universe.FINALE_TURN).is_less(Survey.turn_rate(SaveGame.new()))


func test_the_final_directive_turns_the_head_office_to_face_the_camera_and_fires_at_it() -> void:
	var universe := _universe()
	var survey := _universe_survey(universe, Survey.new())
	survey.save.station_commissioned = true
	universe.sync(survey)
	universe.start_finale(0.3)
	assert_object(universe.focus).is_same(universe.board(2)[0])  # The camera eases in on LOCAL GROUP.
	for i in int(TelescopeView.FINALE_LONGEST / 0.1):  # Aimed well within the view's longest wait.
		universe._sync_finale(0.1)
	assert_bool(universe.finale_aimed()).is_true()
	var barrel := -universe.station.station.global_basis.z
	var to_camera := universe.to_global(universe.view_of(universe.focus).origin) - universe.station.station.global_position
	assert_float(barrel.angle_to(to_camera)).is_less(0.01)
	universe.finale_firing = true
	universe._sync_finale(0.1)
	assert_bool(universe.station.beam.visible).is_true()
	assert_float(universe.station.station.rotation.x).is_not_equal(0.0)  # Tipped up at the camera.
	universe.end_finale()
	assert_bool(universe.station.beam.visible).is_false()
	assert_object(universe.focus).is_null()
	assert_float(universe.finale_pitch).is_equal(0.0)  # The barrel lies level again.
	assert_float(universe.station.station.rotation.x).is_equal(0.0)


func test_the_universe_names_and_caption_hide_while_the_finale_fills_the_frame() -> void:
	var universe := _universe()
	var survey := _universe_survey(universe, Survey.new())
	survey.save.station_commissioned = true
	universe.sync(survey)
	var caption := universe.get_node("Tiers/Universe/Caption") as Label3D
	var home := universe.board(2)[0].get_node("Body/Name") as Label3D
	assert_bool(caption.visible and home.visible).is_true()
	universe.start_finale(0.3)
	assert_bool(caption.visible or home.visible).is_false()
	universe.end_finale()
	assert_bool(caption.visible and home.visible).is_true()


func test_the_universe_caption_stands_in_a_free_corner_away_from_the_head_office_with_a_near_black_outline() -> void:
	var universe := _universe()
	var caption := universe.get_node("Tiers/Universe/Caption") as Label3D
	var home := universe.board(2)[0].get_node("Body/Name") as Label3D
	for label: Label3D in [caption, home]:
		assert_float(label.outline_modulate.v).is_less(0.1)
	assert_int(caption.font_size).is_greater_equal(24)
	for planet in universe.board(2):  # Past every body, up and to the left.
		assert_float(caption.global_position.x).is_less(planet.centre().x)
		assert_float(caption.global_position.z).is_less(planet.centre().z)


## User 2026-12-20: names are flavour, small and alike on every stage (UNIVERSE's were 33 against 17-22,
## the counts 28): one size for names and one for counts on SYSTEM, GALAXY and UNIVERSE, the names in a
## slanted face and a greyer ink than the counts.
func test_body_names_and_counts_are_the_same_size_on_every_stage_and_names_read_as_flavour() -> void:
	var universe := _universe()
	var name_sizes := {}
	for tier in 3:
		for planet in universe.board(tier):
			name_sizes[(planet.get_node("Body/Name") as Label3D).font_size] = true
	assert_int(name_sizes.size()).is_equal(1)
	var tag := universe.board(2)[5].get_node("Body/Name") as Label3D
	var count := universe.board(2)[5].get_node("Body/Count") as Label3D
	assert_int(tag.font_size).is_less_equal(16)
	assert_int(count.font_size).is_equal((universe.board(0)[0].get_node("Body/Count") as Label3D).font_size)
	assert_float(tag.modulate.v).is_less(count.modulate.v)
	assert_float((tag.font as FontVariation).variation_transform.x.y).is_not_equal(0.0)  # Slanted.


## Every opaque pixel of faction `node`'s ship sprite.
func _ship_ink(node: String) -> Array[Color]:
	var fleet := _universe().get_node(node) as SurveyFleets
	var image := ((fleet.multimesh.mesh.surface_get_material(0) as StandardMaterial3D).albedo_texture as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	var out: Array[Color] = []
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y) * (fleet.multimesh.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color
			if c.a > 0.9:
				out.append(c)
	return out


func test_picket_ships_are_pale_rust_never_orange_and_never_our_green() -> void:
	for c in _ship_ink("Pickets"):
		assert_float(c.r - c.b).is_less(0.15)  # Rust-grey, never orange.
		assert_float(c.g).is_less_equal(c.r + 0.01)  # Never cabbage green.


func test_our_ships_are_cold_steel_with_a_green_core() -> void:
	var ink := _ship_ink("Fleets")
	assert_bool(ink.any(func(c: Color) -> bool: return c.g > c.r + 0.25 and c.g > c.b + 0.25)).is_true()  # The core.
	var steel := ink.filter(func(c: Color) -> bool: return absf(c.r - c.g) < 0.05 and absf(c.g - c.b) < 0.05)
	assert_float(float(steel.size())).is_greater(ink.size() * 0.5)  # Mostly grey steel.


func test_a_pan_stops_at_the_edge_of_the_board() -> void:
	var universe := _universe()
	var bounds := universe.pan_bounds(0)
	universe.pan_by(Vector3(500.0, 3.0, -500.0))
	assert_vector(universe.pan).is_equal(Vector3(bounds.end.x, 0.0, bounds.position.y))
	universe.pan_by(Vector3(-5.0, 0.0, 0.0))
	assert_vector(universe.pan).is_equal_approx(Vector3(bounds.end.x - 5.0, 0.0, bounds.position.y), Vector3.ONE * 1e-4)


func test_a_pan_can_bring_every_body_of_every_board_to_the_middle_at_any_zoom() -> void:
	var universe := _universe()
	for tier in 3:
		var survey := _survey(universe, ["survey_drone"]) if tier == 0 else (_galaxy_survey(universe) if tier == 1 else null)
		if survey != null:
			universe.sync(survey)
		universe.set_home(universe.home_for(tier, tier == 0))
		universe._home_key = Vector2i(tier, int(tier == 0))  # The board the pan clamps to.
		for zoom: float in [Universe.ZOOM_MIN, 1.0, Universe.ZOOM_MAX]:
			universe.zoom = zoom
			for planet in universe.board(tier):
				universe.pan = Vector3.ZERO
				var aim := Universe.dollied(universe.view_of(null), 0.0).origin
				var at := universe.to_local(planet.centre())
				universe.pan_by(Vector3(at.x - aim.x, 0.0, at.z - aim.z))
				var middle := Universe.dollied(universe.view_of(null), 0.0).origin
				assert_float(Vector2(middle.x, middle.z).distance_to(Vector2(at.x, at.z))) \
						.override_failure_message("%s on tier %d at zoom %s" % [planet.title, tier, zoom]).is_less(0.01)


func test_a_pan_moves_the_camera_with_it_and_backing_out_eases_to_the_unpanned_home() -> void:
	var universe := _universe()
	var home := universe.view_of(null)
	var start := universe.camera.position
	universe.pan_by(Vector3(4.0, 0.0, 2.0))
	assert_vector(universe.camera.position).is_equal_approx(start + Vector3(4.0, 0.0, 2.0), Vector3.ONE * 0.001)
	assert_vector(universe.view_of(null).origin).is_equal_approx(home.origin + Vector3(4.0, 0.0, 2.0), Vector3.ONE * 0.001)
	assert_bool(universe.back_out()).is_true()
	assert_vector(universe.pan).is_equal(Vector3.ZERO)
	assert_bool(universe.back_out()).is_false()  # Nothing left to back out of: Esc may leave.


func test_the_wheel_moves_the_home_view_closer_and_back_without_changing_its_pitch() -> void:
	var universe := _universe()
	var home := universe.view_of(null)
	universe.zoom_by(-3)
	var near := universe.view_of(null)
	assert_bool(near.basis.is_equal_approx(home.basis)).is_true()
	assert_float(near.origin.y).is_less(home.origin.y)
	universe.zoom_by(-100)
	assert_float(universe.zoom).is_equal(Universe.ZOOM_MIN)
	universe.zoom_by(100)
	assert_float(universe.zoom).is_equal(Universe.ZOOM_MAX)
	assert_bool(universe.back_out()).is_true()  # Esc / a double-click on empty space: back to the home view.
	assert_bool(universe.view_of(null).is_equal_approx(home)).is_true()


func test_the_first_open_starts_zoomed_in_on_earth_with_a_ghost_drag_to_the_moon() -> void:
	var universe := _universe()
	var survey := _survey(universe, [Survey.CARD_DRONE], false)
	survey.step(0.0)
	universe.sync(survey)
	var earth := universe.board(0)[0]
	assert_object(universe.lesson).is_same(earth)
	assert_float(universe.camera.global_position.distance_to(earth.centre())).is_equal_approx(Universe.LESSON_DISTANCE, 0.5)
	assert_bool((universe.get_node("Lesson/Tip") as Node3D).visible).is_true()


func test_the_view_stays_on_the_moon_while_the_first_interns_are_on_their_way() -> void:
	var universe := _universe()
	var survey := _survey(universe, [Survey.CARD_DRONE], false)
	survey.step(0.0)
	universe.sync(survey)
	var earth := universe.board(0)[0]
	assert_bool(survey.send(0, Survey.MOON)).is_true()
	var steps := 0
	while true:  # Flying, then landed and converting, up to the capture.
		survey.step(0.05)
		if survey.owner[Survey.MOON] != Survey.GREY:
			break
		steps += 1
		universe.sync(survey)
		universe._process(0.05)
		assert_object(universe.lesson).is_same(earth)
		assert_bool((universe.get_node("Lesson/Tip") as Node3D).visible).is_false()  # No ghost drag meanwhile.
	assert_int(steps).is_greater(10)
	assert_float(universe.camera.global_position.distance_to(earth.centre())).is_equal_approx(Universe.LESSON_DISTANCE, 0.5)


func test_a_send_that_does_not_take_the_moon_keeps_the_view_close_and_the_ghost_drag_returns() -> void:
	var universe := _universe()
	var survey := _survey(universe, [Survey.CARD_DRONE], false)
	survey.step(0.0)
	universe.sync(survey)
	assert_bool(survey.send(0, Survey.MOON)).is_true()
	survey.step(0.1)
	assert_bool(survey.redirect(survey.fleets[0], 0)).is_true()  # Turned back to Earth.
	survey.step(0.1)
	universe.sync(survey)
	assert_object(universe.lesson).is_same(universe.board(0)[0])
	assert_bool((universe.get_node("Lesson/Tip") as Node3D).visible).is_true()


func test_the_view_zooms_out_the_moment_the_moon_is_ours() -> void:
	var universe := _universe()
	var survey := _survey(universe, [Survey.CARD_DRONE], false)
	survey.step(0.0)
	universe.sync(survey)
	var close := universe.camera.transform
	assert_bool(survey.send(0, Survey.MOON)).is_true()
	var t := 0.0
	while survey.owner[Survey.MOON] != Survey.OURS and t < 600.0:
		survey.step(0.05)
		t += 0.05
	assert_int(survey.owner[Survey.MOON]).is_equal(Survey.OURS)
	universe.sync(survey)
	assert_object(universe.lesson).is_null()
	assert_bool((universe.get_node("Lesson/Tip") as Node3D).visible).is_false()
	assert_bool(universe.view_of(null).is_equal_approx(universe.home_for(0))).is_true()
	universe._process(0.1)  # Eased, not cut.
	assert_bool(universe.camera.transform.is_equal_approx(close)).is_false()
	assert_bool(universe.camera.transform.is_equal_approx(universe.home_for(0))).is_false()


func test_the_ghost_drag_grows_from_earth_to_the_moon_and_starts_again() -> void:
	assert_float(Universe.lesson_reach(0.0)).is_equal(0.0)
	assert_float(Universe.lesson_reach(Universe.LESSON_GROW)).is_equal(1.0)
	assert_float(Universe.lesson_reach(Universe.LESSON_GROW * 0.5)).is_between(0.0, 1.0)
	assert_float(Universe.LESSON_LOOP).is_greater(Universe.LESSON_GROW)


## Those flying in are not on the map (user 2026-12-20: "→25" read as nothing): the hover card lists them.
func test_each_body_on_the_board_shows_its_drones_on_site_never_those_flying_in() -> void:
	var universe := _universe()
	var survey := _survey(universe, ["survey_drone"])
	survey.drones[0] = 10.0
	survey.send(0, 3, 0.5)  # Half of Earth's drones to Mars.
	universe.sync(survey)
	var body := func(title: String) -> Planet: return universe.get_node("Tiers/System/%s" % title) as Planet
	assert_str(body.call("Earth").count_shown()).is_equal("5")
	assert_str(body.call("Mars").count_shown() + body.call("Mars").needs_shown()).is_empty()  # Nobody there yet.
	assert_str(body.call("Venus").count_shown()).is_empty()  # Grey, nobody on it.


# ---------------------------------------------------------------- fights on the board

## A GALAXY survey on `universe`: body 1 ours with `garrison` interns, body 2 held by rivals with
## `pickets`; its fights play on the board unless `shown` is false.
func _contested(universe: Universe, garrison: float, pickets: float, shown := true) -> Survey:
	var survey := _galaxy_survey(universe)
	survey.owner[1] = Survey.OURS
	survey.resist[1] = 0.0
	survey.drones[1] = garrison
	survey.owner[2] = Survey.UNAFFILIATED
	survey.drones[2] = pickets
	if shown:
		survey.fought.connect(universe.fight)
	return survey


func test_a_fight_plays_at_its_body_for_fight_time_and_ends_with_its_stamp_where_the_warning_was() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	survey.step(Survey.RAID_EVERY)  # The raid: 20 raiders on our 200.
	assert_int(universe.fights().size()).is_equal(1)
	var f := universe.fights()[0]
	assert_int(f.body).is_equal(1)
	assert_bool(f.won).is_true()
	var body := universe.board(1)[1]
	survey.time = f.at + Universe.FIGHT_TIME * 0.5
	universe.sync(survey)
	assert_str(body.stamp_text()).is_empty()  # Mid-fight: no stamp yet, the raid's rival count up (no ⚠: still ours).
	assert_str(body.threat_text()).is_equal(TranslationServer.translate("RAID %s") % Num.big(ceilf(Universe.rival_count(f, survey.time))))
	var ours := Universe.fight_ships(f.ours_in, f.ours_out, Survey.SPECK[1])
	assert_int(universe.fleets.multimesh.visible_instance_count).is_between(ours.y + 1, ours.x - 1)  # Some popped.
	assert_int(universe.pickets.multimesh.visible_instance_count).is_greater(4)  # The 20 still picketing, plus the raiders.
	assert_int((universe.get_node("Flashes") as MultiMeshInstance3D).multimesh.visible_instance_count).is_greater(0)
	survey.time = f.at + Universe.FIGHT_TIME * 0.999
	universe.sync(survey)
	assert_str(body.stamp_text()).is_empty()  # The stamp waits for the whole playback.
	survey.time = f.at + Universe.FIGHT_TIME + 0.2
	universe.sync(survey)
	assert_str(body.stamp_text()).is_empty()  # The result is on the body's fight card (TelescopeView.fight_result).
	assert_str(body.threat_text()).is_empty()
	assert_int(universe.fleets.multimesh.visible_instance_count).is_equal(0)  # The fleets are gone.
	survey.time = f.at + Universe.FIGHT_TIME + Universe.STAMP_TIME + 0.1
	universe.sync(survey)
	assert_str(body.stamp_text()).is_empty()
	assert_array(universe.fights()).is_empty()


func test_a_won_attack_is_stamped_pickets_cleared_a_beaten_raid_retained_and_a_lost_fight_lost() -> void:
	# A won attack leaves the body grey, still ours to convert: never "acquired" while its ring fills.
	var universe := _universe()
	var f := Survey.Fight.new()
	f.won = true
	assert_str(universe.stamp_text(f)).is_equal(TranslationServer.translate("PICKETS CLEARED"))
	f.raid = true
	assert_str(universe.stamp_text(f)).is_equal(TranslationServer.translate("RETAINED"))
	f.won = false
	assert_str(universe.stamp_text(f)).is_equal(TranslationServer.translate("LOST"))
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("de")
	var lost := universe.stamp_text(f)
	f.won = true
	f.raid = false
	var won := universe.stamp_text(f)
	TranslationServer.set_locale(was)
	assert_str(lost).is_equal("VERLOREN")
	assert_str(won).is_equal("STREIKPOSTEN GERÄUMT")


func test_each_side_loses_exactly_the_ships_its_fight_record_lost_by_the_end_of_the_playback() -> void:
	for ships: Vector2i in [Vector2i(24, 0), Vector2i(24, 17), Vector2i(1, 0), Vector2i(2, 0), Vector2i(9, 9), Vector2i(12, 3)]:
		for loser in [true, false]:
			assert_int(Universe.ships_down(ships, loser, 0.0)).is_equal(0)
			var was := 0
			for step in 21:
				var down := Universe.ships_down(ships, loser, step / 20.0)
				assert_int(down).is_greater_equal(was)  # Ships only ever fall out.
				was = down
			assert_int(Universe.ships_down(ships, loser, 1.0)).is_equal(ships.x - ships.y)
	assert_int(Universe.routed(Vector2i(24, 0), true)).is_greater(0)  # The loser's last ships flee.
	assert_int(Universe.routed(Vector2i(24, 10), false)).is_equal(0)  # The winner's never.


func test_the_ships_on_the_board_mid_fight_are_those_not_yet_lost() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	survey.step(Survey.RAID_EVERY)
	var f := universe.fights()[0]
	var ours := Universe.fight_ships(f.ours_in, f.ours_out, Survey.SPECK[1])
	for share in [0.1, 0.4, 0.7, 0.95]:
		survey.time = f.at + Universe.FIGHT_TIME * share
		universe.sync(survey)
		assert_int(universe.fleets.multimesh.visible_instance_count).is_equal(ours.x - Universe.ships_down(ours, not f.won, share))


func test_the_body_keeps_its_old_owner_tint_until_the_fight_has_played_out() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	survey._clash(2, 500.0, true, 1)  # Our 500 take the rivals' body: it goes grey at once in the sim.
	assert_int(survey.owner[2]).is_equal(Survey.GREY)
	var f := universe.fights()[0]
	var state := universe.board(1)[2].get_node("Body/Globe/State") as MeshInstance3D
	survey.time = f.at + Universe.FIGHT_TIME * 0.9
	universe.sync(survey)
	assert_int(state.get_instance_shader_parameter(&"owner")).is_equal(Survey.UNAFFILIATED)
	assert_bool(universe.board(1)[2].is_alerted()).is_true()
	survey.time = f.at + Universe.FIGHT_TIME + 0.05
	universe.sync(survey)
	assert_int(state.get_instance_shader_parameter(&"owner")).is_equal(Survey.GREY)


## The side that attacks starts farther out than the defenders, on the side of the body it came from.
func _attackers_close_in_from(universe: Universe, survey: Survey, f: Survey.Fight, attacker: int) -> void:
	var c := universe.clash_of(survey, f, 0.0)
	var toward := (survey.position(f.from) - survey.position(f.body)).normalized()
	var far := [0.0, 0.0]
	var mean := [Vector2.ZERO, Vector2.ZERO]
	for side in 2:
		for i in c.ships[side].x:
			var spot := Universe.ship_spot(c, side, i, f.at)
			far[side] = maxf(far[side], spot.length())
			mean[side] += spot / c.ships[side].x
	assert_float(far[attacker]).is_greater(far[1 - attacker])
	assert_float((mean[attacker] as Vector2).normalized().dot(toward)).is_greater(0.5)


func test_a_raid_is_the_same_clash_as_an_attack_with_the_arrows_reversed() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	survey.step(Survey.RAID_EVERY)  # The rivals at body 2 raid our body 1.
	var raid := universe.fights()[0]
	assert_bool(raid.raid).is_true()
	assert_int(raid.from).is_equal(2)
	_attackers_close_in_from(universe, survey, raid, 1)
	survey.owner[3] = Survey.UNAFFILIATED
	survey.drones[3] = 30.0
	survey._clash(3, 200.0, true, 1)  # Ours from body 1 attack body 3.
	var attack := universe.fights()[-1]
	assert_bool(attack.raid).is_false()
	_attackers_close_in_from(universe, survey, attack, 0)


func test_a_fight_shows_round_its_body_on_every_board_however_small_the_body() -> void:
	var universe := _universe()
	for survey: Survey in [_survey(universe), _galaxy_survey(universe), _universe_survey(universe, Survey.new())]:
		universe.end_turn()
		survey.owner[1] = Survey.OURS
		survey.owner[3] = Survey.UNAFFILIATED
		survey.drones[3] = 1.0e6 if survey.tier == 2 else 30.0
		survey.fought.connect(universe.fight)
		survey._clash(3, survey.drones[3] * 4.0, true, 1)
		var f := universe.fights()[-1]
		survey.time = f.at + Universe.FIGHT_TIME * 0.5
		universe.sync(survey)
		assert_int(universe.fleets.multimesh.visible_instance_count).override_failure_message("ours, tier %d" % survey.tier).is_greater(0)
		assert_int(universe.pickets.multimesh.visible_instance_count).override_failure_message("theirs, tier %d" % survey.tier).is_greater(0)
		var c := universe.clash_of(survey, f, 0.01)
		assert_float(c.unit).is_greater_equal(Universe.UNIT_PX * 0.01)  # Never a ring lost inside a speck.


func test_the_fights_bolts_and_pops_are_our_pale_green_or_a_muted_rust_never_orange() -> void:
	var theirs := Universe.FLASH_THEIRS
	assert_float(theirs.r - theirs.b).is_less(0.15)
	assert_float(theirs.g).is_less_equal(theirs.r)
	assert_float(theirs.s).is_less(0.4)
	var ours := Universe.FLASH_OURS
	assert_float(ours.g).is_greater(ours.r)
	assert_float(ours.g).is_greater(ours.b)
	assert_float(ours.s).is_less(0.4)  # Pale: the cabbage stays the only saturated green.


func test_the_count_tag_ticks_down_through_a_fight_to_the_sims_result() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	survey.step(Survey.RAID_EVERY)
	var f := universe.fights()[0]
	var left := survey.drones[1]
	assert_float(f.ours_out).is_equal(left)
	var label := universe.board(1)[1].get_node("Body/Count") as Label3D
	survey.time = f.at + Universe.FIGHT_TIME * 0.5
	universe.sync(survey)
	var mid := Universe.fight_count(f, survey.time)
	assert_float(mid).is_greater(left + 1.0)
	assert_float(mid).is_less(f.ours_in - 1.0)
	assert_str(label.text).is_equal(Num.big(floorf(mid)))
	assert_float(Universe.fight_count(f, f.at + Universe.FIGHT_TIME)).is_equal(left)
	survey.time = f.at + Universe.FIGHT_TIME + 0.1
	universe.sync(survey)
	assert_str(label.text).is_equal(Planet.count_text(true, left, survey.hire_cap(1)))


func test_a_body_held_by_rivals_wears_the_warning_sign_on_every_tier() -> void:
	var universe := _universe()
	for survey: Survey in [_survey(universe), _galaxy_survey(universe), _universe_survey(universe, Survey.new())]:
		survey.owner[3] = Survey.UNAFFILIATED
		survey.drones[3] = 100.0
		universe.end_turn()  # Each survey brings its own board.
		universe.sync(survey)
		var bodies := universe.board(survey.tier)
		assert_bool(bodies[3].is_alerted()).is_true()
		assert_bool(bodies[4].is_alerted()).is_false()
		assert_int(universe.pickets.multimesh.visible_instance_count).is_greater(0)  # Its rivals circle it.


func test_a_raids_target_shows_the_raid_and_the_raiders_arrows_a_moment_before_it_hits() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	var ours := universe.board(1)[1]
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	survey.step(Survey.RAID_EVERY - 10.0)  # 10 s to the raid: nothing yet.
	universe.sync(survey)
	assert_str(ours.threat_text()).is_empty()
	assert_bool(universe.raids_shown()).is_false()
	survey.step(4.0)  # 6 s to the raid.
	universe.sync(survey)
	assert_str(ours.threat_text()).is_empty()  # The raid's numbers are on its red card (TelescopeView.raid_rows).
	assert_bool(survey.raid_targets().has(1)).is_true()
	assert_bool(ours.is_alerted()).is_false()  # Still ours: no ⚠, that sign means rivals hold a body.
	assert_bool(universe.raids_shown()).is_true()  # Rust arrows from the raiders into it.
	TranslationServer.set_locale(was)
	assert_array(universe.fights()).is_empty()  # Not hit yet.
	survey.step(6.0)
	assert_int(universe.fights()[0].body).is_equal(1)  # The warned body is the one hit.


func test_a_raid_warning_says_how_many_raiders_come_and_in_how_many_seconds() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	survey.step(Survey.RAID_EVERY - 6.0)  # 6 s to the raid.
	assert_float(survey.raid_incoming(1)).is_equal(20.0)  # Half the 40 pickets.
	assert_float(survey.raid_incoming(2)).is_equal(0.0)
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	assert_str(Universe.threat_text(survey, 1, true)).is_equal("RAID 20 · 6 S · YOU HOLD 100%")  # 200 hold against 20.
	survey.drones[1] = 30.0
	assert_str(Universe.threat_text(survey, 1, true)).is_equal("RAID 20 · 6 S · YOU HOLD %d%%" % roundi(100.0 * Survey.odds(30.0, 35.0)))  # 30 against 20 at 1.75 each.
	TranslationServer.set_locale("de")
	assert_str(Universe.threat_text(survey, 1, true)).starts_with("ÜBERFALL 20 · 6 S · SIE HALTEN ")
	TranslationServer.set_locale(was)
	assert_str(Universe.threat_text(survey, 1, false)).is_empty()
	assert_float(Universe.RAID_WARN).is_greater_equal(6.0)  # Time to send staff in or pull them out.


## Idle, a contested body wears the picket sign and its swords' figure over it, no second bare number by
## its ring (user 2026-12-20); once a fleet of ours flies at it, its rival count and our odds stand there.
func test_a_contested_body_shows_its_rival_count_beside_the_warning_only_while_ours_fly_at_it() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 2100.0)
	universe.sync(survey)
	var held := universe.board(1)[2]
	assert_bool(held.is_alerted()).is_true()
	assert_str(held.threat_text()).is_empty()
	assert_bool(survey.send(1, 2)).is_true()
	universe.sync(survey)
	assert_str(held.threat_text()).starts_with(Num.big(2100.0) + " · ")
	var threat := held.get_node("Body/Threat") as Label3D
	var alert := held.get_node("Body/Alert") as Sprite3D  # The picket sign.
	assert_bool(threat.modulate.is_equal_approx(alert.modulate)).is_true()  # The same muted rust.
	held.pin_alert(universe.camera)
	assert_vector(alert.offset).is_equal(Vector2.ZERO)  # The sign on the body itself,
	assert_float(threat.offset.x).is_greater(held.ring_units(universe.camera, threat))  # the number just right of its ring,
	assert_float(threat.offset.y).is_equal(0.0)  # level with the body.


func test_on_the_galaxy_overview_a_warning_sits_nearer_its_own_body_than_any_neighbour() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	var bodies := universe.board(1)
	for i in range(1, bodies.size() - 1):  # Every body held by rivals at once: the worst crowd.
		survey.owner[i] = Survey.UNAFFILIATED
		survey.drones[i] = 8900.0
	universe._process(10.0)
	universe.sync(survey)
	var cam := universe.camera
	for planet in bodies:
		if not planet.is_alerted():
			continue
		planet.pin_alert(cam)
		var own := cam.unproject_position(planet.centre())
		for path in ["Body/Alert", "Body/Threat"]:
			var label: Variant = planet.get_node(path)
			var per: float = label.pixel_size * cam.get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))
			var edge: Vector2 = cam.unproject_position(label.global_position) + Vector2(label.offset.x, -label.offset.y) * per
			for other in bodies:
				if other != planet:
					assert_float(edge.distance_to(own)).override_failure_message("%s %s" % [planet.title, path]) \
							.is_less(edge.distance_to(cam.unproject_position(other.centre())))


func test_a_fight_fought_while_the_view_was_shut_is_over_when_it_opens() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	survey.step(Survey.RAID_EVERY)
	survey.step(10.0)  # The view stays shut: no sync.
	universe.sync(survey)
	assert_array(universe.fights()).is_empty()
	assert_str(universe.board(1)[1].stamp_text()).is_empty()
	assert_int(universe.fleets.multimesh.visible_instance_count).is_equal(0)
	assert_int((universe.get_node("Flashes") as MultiMeshInstance3D).multimesh.visible_instance_count).is_equal(0)


func test_playing_fights_on_the_board_never_changes_their_outcome() -> void:
	var universe := _universe()
	var watched := _contested(universe, 30.0, 400.0)
	var unwatched := _contested(universe, 30.0, 400.0, false)
	for k in 100:
		watched.step(0.5)
		unwatched.step(0.5)
		universe.sync(watched)
	assert_int(watched.save.battles_won + watched.save.battles_lost).is_greater(0)
	assert_array(Array(watched.owner)).is_equal(Array(unwatched.owner))
	assert_array(Array(watched.drones)).is_equal(Array(unwatched.drones))


func test_rival_ships_are_a_muted_rust_red() -> void:
	var ink := _ship_ink("Pickets")
	var sum := Color(0, 0, 0, 0)
	for c in ink:
		sum += c
	var mean := sum / ink.size()
	assert_float(mean.r).is_greater(mean.g + 0.05)  # Redder than the plain rust-grey.
	assert_float(mean.g).is_greater_equal(mean.b)
	assert_float(mean.s).is_less(0.4)  # Muted: never a bright red.


## A live drag's card shows only its cost (TelescopeView.send_rows): the ring keeps the rival count.
func test_a_drag_over_a_body_rivals_hold_leaves_the_rival_count_alone_at_its_ring() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	var held := universe.board(1)[2]
	universe.sync(survey)
	assert_str(held.threat_text()).is_empty()
	universe.attack = [2, 60.0]
	universe.sync(survey)
	assert_str(held.threat_text()).is_empty()


func test_a_send_past_a_32_bit_float_still_reads_on_the_letter_ladder_with_real_odds() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	assert_str(Universe.threat_text(survey, 2, false, 8e52)).is_equal("80AG VS 40 · YOU WIN 100%")  # Far past 3.4e38.
	TranslationServer.set_locale(was)


func test_the_body_a_tape_line_names_pulses_its_rim_and_shows_its_name_for_a_few_seconds() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	survey.time = 100.0
	var named := universe.board(1)[18]
	universe.sync(survey)
	assert_bool(named.name_shown()).is_false()  # The overview names only home and the boss.
	survey.flagged = 18
	survey.flagged_at = survey.time
	universe.sync(survey)
	assert_bool(named.name_shown()).is_true()
	assert_object(universe.pulsed()).is_same(named)
	assert_bool(named.is_highlighted()).is_true()
	survey.time += Universe.FLAG_TIME + 0.1
	universe.sync(survey)
	assert_object(universe.pulsed()).is_null()
	assert_bool(named.is_highlighted()).is_false()
	assert_bool(named.name_shown()).is_false()


func test_our_fleet_on_its_way_to_a_body_rivals_hold_shows_its_chance_to_win() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	survey.raid_next = 1.0e9
	survey.send(1, 2, Survey.HAND)
	universe.sync(survey)
	var sent := survey.fleets[0].count
	assert_str(universe.board(1)[2].threat_text()).is_equal(Universe.win_line("40", Survey.win_chance(survey.save, sent, 40.0)))


func test_galaxy_names_never_overlap_on_screen_even_zoomed_out_in_every_language() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	var was := TranslationServer.get_locale()
	for lang: String in GameLocales.all():
		TranslationServer.set_locale(lang)
		universe.zoom = Universe.GALAXY_NAMES_ZOOM  # Every name asks to be shown.
		universe._process(10.0)
		universe.sync(survey)
		var boxes: Array[Rect2] = []
		for planet in universe.board(1):
			if planet.name_shown():
				boxes.append(planet.name_rect(universe.camera))
		TranslationServer.set_locale(was)
		assert_int(boxes.size()).is_greater_equal(2)
		for a in boxes.size():
			for b in range(a + 1, boxes.size()):
				assert_bool(boxes[a].intersects(boxes[b])).override_failure_message("%s / %s" % [boxes[a], boxes[b]]).is_false()
		assert_bool(universe.board(1)[0].name_shown()).is_true()  # Home always keeps its name.


func _crowded_universe(universe: Universe) -> Survey:
	var survey := _universe_survey(universe, Survey.new())
	for i in [1, 3, 5, 7, 11, 15, 19, 24, 29, 30, 31, 32, 33, 34, 35, 36, 37, 40, 41, 44, 45, 48, 49, 52]:
		survey.owner[i] = Survey.OURS
		survey.resist[i] = 0.0
		survey.drones[i] = 1.0e18 * (i + 1)
	universe._process(10.0)  # The camera settles at the home view.
	return survey


func test_at_the_universe_home_owned_counts_never_overlap_each_other_the_names_or_the_head_office() -> void:
	var universe := _universe()
	var survey := _crowded_universe(universe)
	universe.sync(survey)
	var office := universe.station_rect()
	var boxes: Array[Rect2] = []
	for planet in universe.board(2):
		if survey.owner[planet.index] != Survey.OURS:
			continue
		assert_str(planet.count_shown()).override_failure_message(planet.title).is_not_empty()  # The layout has room for all.
		var box := planet.count_rect(universe.camera)
		if planet.index > 0:
			assert_bool(box.intersects(office)).override_failure_message(planet.title).is_false()
			for other in universe.board(2):
				if other.name_shown():
					assert_bool(box.intersects(other.name_rect(universe.camera))).override_failure_message(planet.title + " on " + other.title).is_false()
			assert_bool(box.intersects(Universe.label_rect(universe.camera, universe.get_node("Tiers/Universe/Caption") as Label3D))).is_false()
		boxes.append(box)
	for a in boxes.size():
		for b in range(a + 1, boxes.size()):
			assert_bool(boxes[a].intersects(boxes[b])).override_failure_message("%s / %s" % [boxes[a], boxes[b]]).is_false()


func test_every_owned_universe_count_shows_once_zoomed_in() -> void:
	var universe := _universe()
	var survey := _crowded_universe(universe)
	universe.zoom = 0.6
	universe.sync(survey)
	for planet in universe.board(2):
		if survey.owner[planet.index] == Survey.OURS:
			assert_str(planet.count_shown()).override_failure_message(planet.title).is_not_empty()


func test_the_commissioning_hum_fades_out_and_stops_once_the_leaves_are_open() -> void:
	var universe := _universe()
	var hum := universe.get_node("Tiers/Universe/Sounds/RevealHum") as AudioStreamPlayer
	var loud := hum.volume_db
	universe.commission()
	assert_bool(hum.playing).is_true()
	Engine.time_scale = 10.0  # after_test sets it back, also when the test aborts.
	await await_millis(10000)  # Game time (the timer runs at time_scale too): past the fly-in, the open and the fade.
	assert_bool(hum.playing).is_false()
	assert_float(hum.volume_db).is_equal(loud)


func test_the_head_offices_long_whine_and_buzz_sit_well_under_its_one_shots() -> void:
	var sounds := _universe().get_node("Tiers/Universe/Sounds")
	for loop: String in ["Servo", "BeamBuzz", "Charge"]:
		assert_float((sounds.get_node(loop) as AudioStreamPlayer).volume_db).is_less_equal(-12.0)


# ---------------------------------------------------------------- reading the board at a glance (2026-12-20)

## Whose a body is shows on its rim: ours solid green, nobody's (grey) a broken grey ring, rivals' solid rust.
func test_every_body_wears_its_owner_on_its_rim() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	survey.raid_next = 1.0e9
	universe.sync(survey)
	var ours := universe.board(1)[1]
	var rivals := universe.board(1)[2]
	var grey := universe.board(1)[survey.size() - 1]
	assert_bool(ours.rim_shown().is_equal_approx(Planet.OURS_RIM)).is_true()
	assert_bool(ours.rim_dashed()).is_false()
	assert_bool(rivals.rim_shown().is_equal_approx(Planet.RIVAL_RIM)).is_true()
	assert_bool(rivals.rim_dashed()).is_false()
	assert_bool(grey.rim_shown().is_equal_approx(Planet.GREY_RIM)).is_true()
	assert_bool(grey.rim_dashed()).is_true()


## Grey bodies next to ours say how many interns they take, by the intern icon; rivals how many a good
## attack takes, by the crossed swords: the sim's own figures (Survey.needs, Survey.to_win).
func test_the_numbers_on_bodies_are_the_sims_needs_and_attack_figures_with_their_icons() -> void:
	var universe := _universe()
	var survey := _contested(universe, 200.0, 40.0)
	survey.raid_next = 1.0e9
	universe.sync(survey)
	var rivals := universe.board(1)[2]
	assert_str(rivals.needs_shown()).is_equal(Planet.needs_text(survey.to_win(2), false))
	assert_str(String(rivals.mark_shown())).is_equal("fight")
	var shown := 0
	for planet in universe.board(1):
		var i := planet.index
		if survey.needs(i) >= 0.0 and survey.spent(i) < 1.0:
			assert_str(planet.needs_shown()).is_equal(Planet.needs_text(survey.needs(i), false))
			assert_str(String(planet.mark_shown())).is_equal("intern")
			shown += 1
	assert_int(shown).is_greater(0)


## User 2026-12-20: RESERVE on a body was not understood. A body at its reserve with a route taking the rest
## wears a tick on its ring with the OVERFLOW icon beside it; full with no route only its count row says so
## (the stopped icon and FULL: the tick beside them was a second, unexplained badge). Never the word RESERVE.
func test_an_overflowing_body_wears_the_full_tick_a_full_one_only_its_full_row() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	survey.save.stamped.append_array([Survey.CARD_REPLICATION, Survey.CARD_ORDERS])
	survey.save.tooltips_seen.append(Survey.OVERFLOW_SEEN)
	survey.raid_next = 1.0e9
	var home := universe.board(1)[0]
	survey.drones[0] = survey.hire_cap(0)
	universe.sync(survey)
	assert_bool(home.full_shown()).is_false()
	assert_bool(home.routed_shown()).is_false()
	assert_int(home.hire_shown()).is_equal(Planet.HIRE_FULL)
	var j: int = survey.board_lanes[0][0]
	survey.set_standing(0, j)
	survey.drones[0] = survey.reserve(0)
	universe.sync(survey)
	assert_bool(home.full_shown()).is_true()
	assert_bool(home.routed_shown()).is_true()
	assert_int(home.hire_shown()).is_equal(Planet.HIRE_ON)  # Routed, it hires on: the rest goes out.
	assert_str(home.count_shown()).not_contains("RESERVE")
	assert_str(home.count_shown()).not_contains(tr("RESERVE"))
	survey.drones[0] = 1.0
	survey.clear_standing(0)
	universe.sync(survey)
	assert_bool(home.full_shown()).is_false()
	assert_int(home.hire_shown()).is_equal(Planet.HIRE_ON)


## User 2026-12-21: OVERFLOW's freighters looked too big; the hand-sent fleets are the main thing.
func test_overflow_freighters_are_smaller_and_fainter_than_hand_sent_ships() -> void:
	var universe := _universe()
	var cargo := universe.cargo.multimesh.mesh as PlaneMesh
	var ship := universe.fleets.multimesh.mesh as PlaneMesh
	assert_float(cargo.size.y).is_less_equal(ship.size.y * 0.6)
	assert_float(cargo.size.x * cargo.size.y).is_less_equal(ship.size.x * ship.size.y * 0.6)
	assert_float((cargo.material as StandardMaterial3D).albedo_color.a).is_less(
			(ship.material as StandardMaterial3D).albedo_color.a * 0.7)


## OVERFLOW's fleets are freighters flying straight and low on their own MultiMesh; a drag's interns arc.
func test_overflow_fleets_fly_as_low_straight_freighters_apart_from_hand_sends() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	survey.raid_next = 1.0e9
	survey.drones[0] = 100.0
	var j: int = survey.board_lanes[0][0]
	survey._dispatch(0, j, 40.0, false)
	survey.time += 0.5
	universe.sync(survey)
	assert_int(universe.cargo.multimesh.visible_instance_count).is_greater(0)
	assert_int(universe.fleets.multimesh.visible_instance_count).is_equal(0)
	var speck := Universe.fleet_speck(survey, survey.fleets[0])
	assert_float(speck.arc).is_equal(0.0)
	assert_float(SurveyFleets.spot(speck.from, speck.to, 0.5, speck.arc, speck.lift).y).is_equal(SurveyFleets.CARGO_LIFT)
	survey._dispatch(0, j, 40.0, true)
	var hand := Universe.fleet_speck(survey, survey.fleets[1])
	assert_float(hand.arc).is_equal(SurveyFleets.ARC)


## A converted body shows a short "+1" stamp; a walkout pops the picket sign off the body it left.
func test_a_capture_stamps_plus_one_and_a_walkout_pops_its_picket_sign() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	survey.raid_next = 1.0e9
	universe.mark_captured(3, survey.time)
	universe.mark_walkout(4, survey.time)
	universe.sync(survey)
	assert_str(universe.board(1)[3].stamp_text()).is_equal(Universe.CAPTURE_STAMP)
	assert_bool(universe.board(1)[4].pop_shown()).is_true()
	survey.time += Universe.STAMP_TIME + 0.1
	universe.sync(survey)
	assert_str(universe.board(1)[3].stamp_text()).is_empty()
	assert_bool(universe.board(1)[4].pop_shown()).is_false()


## Hovering a cluster a directive can go to stands the next queue tag on it, faint: a click files it.
func test_hovering_an_eligible_cluster_previews_its_queue_tag() -> void:
	var universe := _universe()
	universe.show_queue([], 5)
	assert_int(universe.queue_preview()).is_equal(0)
	universe.show_queue([3], 5)
	assert_int(universe.queue_preview()).is_equal(1)
	universe.show_queue([3, 4, 6], 5)
	assert_int(universe.queue_preview()).is_equal(-1)



## No name or count runs under the header slip (TelescopeView hands its box to Universe.header).
func test_no_name_or_count_stands_under_the_header() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	survey.raid_next = 1.0e9
	universe.zoom = Universe.ZOOM_MIN  # Zoomed in: every GALAXY name shows, the top ones near the edge.
	universe.header = Rect2(Vector2.ZERO, Vector2(universe.get_viewport().get_visible_rect().size.x, 400.0))
	universe._process(10.0)
	universe.sync(survey)
	for planet in universe.board(1):
		if planet.name_shown():
			assert_bool(planet.name_rect(universe.camera).intersects(universe.header)).override_failure_message(planet.title).is_false()


func test_police_circle_a_body_on_strike_one_ship_an_officer_outside_its_progress_ring() -> void:
	var universe := _universe()
	var survey := _galaxy_survey(universe)
	survey.owner[2] = Survey.STRIKING
	survey.police_on[2] = 3.0
	universe.sync(survey)
	var police := universe.get_node("Police") as SurveyFleets
	assert_int(police.multimesh.visible_instance_count).is_equal(3)
	var specks := Universe.police_specks(survey, universe.board(1))
	assert_int(specks.size()).is_equal(1)
	assert_float(specks[0].ring).is_greater(Planet.PROGRESS_RING * universe.board(1)[2].radius())
	survey.owner[2] = Survey.OURS  # Strike over: no police left circling.
	assert_int(Universe.police_specks(survey).size()).is_equal(0)


## A body's ring on the home view, half its width (px).
func _home_ring(universe: Universe, planet: Planet) -> float:
	return planet.size * Planet.PROGRESS_RING / SurveyInput.pixel_size(universe.camera, planet.centre())


## Lane hops from home to every body, as they were before the boards were laid out anew (2026-12-22).
const HOPS := {
	1: [0, 2, 2, 3, 3, 3, 3, 4, 4, 4, 1, 2, 2, 3, 4, 4, 5, 2, 1, 3, 2, 2, 4, 3, 3, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 5, 5],
	2: [0, 1, 2, 1, 2, 1, 2, 1, 2, 3, 3, 1, 2, 3, 3, 1, 2, 3, 3, 1, 2, 3, 3, 4, 1, 2, 3, 3, 4, 1, 1, 1, 1, 1, 1, 1, 1,
			2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 5, 4, 3, 4, 4, 4, 4, 4, 3, 4, 3, 4, 4, 4, 3, 4, 3, 3, 4, 5],
}


func test_every_body_stays_as_many_hops_from_home_as_before_the_new_layout() -> void:
	var universe := _universe()
	for tier: int in HOPS:
		var board := universe.board(tier)
		var hops: Array = []
		hops.resize(board.size())
		hops.fill(-1)
		hops[0] = 0
		var queue := [0]
		while not queue.is_empty():
			var i: int = queue.pop_front()
			for j in board[i].lanes:
				if hops[j] < 0:
					hops[j] = hops[i] + 1
					queue.append(j)
		assert_array(hops).is_equal(HOPS[tier])


func test_no_two_lanes_cross_on_the_galaxy_or_the_universe() -> void:
	var universe := _universe()
	for tier: int in HOPS:
		var board := universe.board(tier)
		var lanes: Array = []
		var at := PackedVector2Array()
		for planet in board:
			lanes.append(planet.lanes)
			at.append(Vector2(planet.centre().x, planet.centre().z))
		var pairs := SurveyLanes.pairs(lanes)
		for a in pairs.size():
			for b in a:
				var p: Vector2i = pairs[a]
				var q: Vector2i = pairs[b]
				if p.x == q.x or p.x == q.y or p.y == q.x or p.y == q.y:
					continue
				assert_that(Geometry2D.segment_intersects_segment(at[p.x], at[p.y], at[q.x], at[q.y])).override_failure_message("%s crosses %s" % [p, q]).is_null()


## The board owned to the last body but a few, each count as long as it gets, at the home view of a `size` screen.
func _full_board(tier: int, size: Vector2i) -> Array:
	var screen: SubViewport = auto_free(SubViewport.new())
	screen.size = size
	add_child(screen)
	var universe: Universe = SCENE.instantiate()
	screen.add_child(universe)
	var survey := _galaxy_survey(universe) if tier == 1 else _universe_survey(universe, Survey.new())
	survey.save.stamped.append(Survey.CARD_REPLICATION)  # They hire: every row reads count / cap.
	for i in survey.size():
		var grey := i > 0 and i % 9 == 4
		survey.owner[i] = Survey.GREY if grey else Survey.OURS
		survey.resist[i] = survey.r0(i) if grey else 0.0
		survey.drones[i] = 0.0 if grey else survey.hire_cap(i) * (0.63 if i % 2 else 1.0)
	universe.sync(survey)
	universe._process(10.0)
	return [universe, survey]


func test_at_the_home_view_no_count_name_or_ring_overlaps_another_bodys_in_any_language() -> void:
	var was := TranslationServer.get_locale()
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1080)]:
		var middle := size.x / 2.0
		# The header, the send bar and the two buttons at the bottom right (telescope_view.tscn).
		var bars: Array[Rect2] = [Rect2(middle - 386.0, 0.0, 772.0, 146.0), Rect2(middle - 280.0, 1016.0, 560.0, 64.0), Rect2(size.x - 338.0, 1020.0, 338.0, 60.0)]
		for tier: int in HOPS:
			var made := _full_board(tier, size)
			var universe: Universe = made[0]
			var board := universe.board(tier)
			for lang: String in GameLocales.all():
				TranslationServer.set_locale(lang)
				universe.sync(made[1])
				for planet in board:
					planet._process(0.0)  # The rows and names stand clear of the rings.
				var bad: Array[String] = []
				var boxes: Array = []
				for planet in board:
					for box: Rect2 in [planet.count_rect(universe.camera), planet.name_rect(universe.camera)]:
						if box.size != Vector2.ZERO:
							boxes.append([planet.index, box])
					var ring := _home_ring(universe, planet)
					boxes.append([planet.index, Rect2(universe.camera.unproject_position(planet.centre()) - Vector2.ONE * ring, Vector2.ONE * ring * 2.0)])
				if tier == 2:  # The legal line, in its corner.
					boxes.append([-1, Universe.label_rect(universe.camera, universe.get_node("Tiers/Universe/Caption") as Label3D)])
				for a in boxes.size():
					for bar in bars:
						if (boxes[a][1] as Rect2).intersects(bar):
							bad.append("%d under a bar" % boxes[a][0])
					for b in a:
						if boxes[a][0] != boxes[b][0] and (boxes[a][1] as Rect2).intersects(boxes[b][1]):
							bad.append("%d on %d (%s %s)" % [boxes[a][0], boxes[b][0], boxes[a][1], boxes[b][1]])
				TranslationServer.set_locale(was)
				assert_array(bad).override_failure_message("tier %d %s %s: %s" % [tier, lang, size, bad]).is_empty()


func test_a_body_with_a_clearly_bigger_number_is_never_drawn_smaller() -> void:
	var universe := _universe()
	for tier: int in HOPS:
		universe.camera.transform = universe.home_for(tier)
		var survey := _galaxy_survey(universe) if tier == 1 else _universe_survey(universe, Survey.new())
		var order := range(1, survey.size())  # Home is the exception: its number is tiny, its place is not.
		order.sort_custom(func(a: int, b: int) -> bool: return survey.hire_r0(a) < survey.hire_r0(b))
		var board := universe.board(tier)
		for k in range(1, order.size()):
			if survey.hire_r0(order[k]) < survey.hire_r0(order[k - 1]) * 1.01:
				continue  # The same number: the smallest holding hires like the largest cluster, and is drawn a holding.
			var less := _home_ring(universe, board[order[k - 1]])
			assert_float(_home_ring(universe, board[order[k]])).override_failure_message("%s: %.1f px after %.1f" % [board[order[k]].title, _home_ring(universe, board[order[k]]), less]).is_greater(less - 0.5)
		assert_float(_home_ring(universe, board[order[-1]]) / _home_ring(universe, board[order[0]])).is_between(2.5, 3.2)


func test_no_two_lane_neighbours_look_alike_and_a_bodys_look_is_its_own_on_every_run() -> void:
	var universe := _universe()
	var again := _universe()
	for tier: int in HOPS:
		var board := universe.board(tier)
		var kinds := {}
		for planet in board:
			assert_int(planet.look).is_greater_equal(0)
			assert_int(planet.look).is_equal(again.board(tier)[planet.index].look)
			kinds[planet.look] = true
			for j in planet.lanes:
				assert_int(planet.look).override_failure_message("%s / %s" % [planet.title, board[j].title]).is_not_equal(board[j].look)
		assert_int(kinds.size()).is_greater_equal(8)
	for planet in universe.board(1):
		assert_bool(planet.look == universe.board(1)[GalaxyBoard.BOSS].look).is_equal(planet.index == GalaxyBoard.BOSS)  # The boss alone.
	assert_array(GalaxyCluster.layout(7, 1.0, GalaxyCluster.LONER)).is_equal(GalaxyCluster.layout(7, 1.0, GalaxyCluster.LONER))


func test_the_galaxies_of_a_cluster_never_melt_into_one_blot() -> void:
	for planet in _universe().board(2):
		var placed := GalaxyCluster.layout(planet.title.hash() + planet.index, planet.size, planet.look)
		for a in placed.size():
			for b in a:
				var p: Transform3D = placed[a].disc
				var q: Transform3D = placed[b].disc
				var apart := Vector2(p.origin.x, p.origin.z).distance_to(Vector2(q.origin.x, q.origin.z))
				assert_float(apart).override_failure_message("%s %d/%d" % [planet.title, a, b]).is_greater(0.6 * (p.basis.get_scale().x + q.basis.get_scale().x))


func test_nothing_stands_close_round_local_group_where_the_head_office_loads() -> void:
	var universe := _universe()
	universe.camera.transform = universe.home_for(2)
	var scale := 1080.0 / universe.get_viewport().get_visible_rect().size.y
	var home := universe.camera.unproject_position(universe.board(2)[0].centre())
	for planet in universe.board(2).slice(1):
		var off := universe.camera.unproject_position(planet.centre()).distance_to(home) - _home_ring(universe, planet)
		assert_float(off * scale).override_failure_message(planet.title).is_greater(150.0)
