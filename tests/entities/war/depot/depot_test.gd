extends GdUnitTestSuite

const SCENE := preload("res://entities/war/depot/depot.tscn")

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save
	SaveManager.save = SaveGame.new()


func after_test() -> void:
	SaveManager.save = _real_save


func test_the_depot_stays_away_until_hostile_acquisitions_are_authorised() -> void:
	var save := SaveGame.new()
	assert_bool(Depot.unlocked(save)).is_false()
	assert_bool(Depot.drops(save)).is_false()
	save.stamped.append(Depot.WAR_CARD)
	assert_bool(Depot.unlocked(save)).is_true()
	assert_bool(Depot.drops(save)).is_true()
	assert_bool(Depot.standing(save)).is_false()  # Not before it has dropped in.


func test_the_depot_drops_in_only_once() -> void:
	SaveManager.save.stamped.append(Depot.WAR_CARD)
	var depot: Depot = auto_free(SCENE.instantiate())
	add_child(depot)
	depot.drop()
	assert_bool(SaveManager.save.depot_dropped).is_true()
	assert_bool(Depot.drops(SaveManager.save)).is_false()
	assert_bool(Depot.standing(SaveManager.save)).is_true()
	depot._drop_tween.custom_step(10.0)
	assert_bool(depot.visible).is_true()
	assert_bool((depot.get_node("Dust") as CPUParticles3D).emitting).is_true()
	assert_bool((depot.get_node("Drop") as SoundCue).playing).is_true()
	assert_vector(depot.position).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.0001)  # On its place.


func test_only_hired_unit_types_the_depot_deals_in_are_on_offer() -> void:
	var save := SaveGame.new()
	assert_array(Depot.units(save)).is_empty()
	save.stamped.append(Depot.WAR_CARD)
	assert_array(Depot.units(save)).is_equal(["field_associate"])
	save.stamped.append("unit_pult")  # Hired types join in depot order, whatever order they came in.
	save.stamped.append("unit_charge")
	assert_array(Depot.units(save)).is_equal(["field_associate", "restructuring_charge", "pult_crew"])


func test_a_ray_at_the_depot_finds_it_and_one_beside_it_does_not() -> void:
	SaveManager.save.stamped.append(Depot.WAR_CARD)
	var depot: Depot = auto_free(SCENE.instantiate())
	add_child(depot)
	depot.show()
	assert_bool(depot.hit(Vector3(0, 2, 0), Vector3.DOWN)).is_true()
	assert_bool(depot.hit(Vector3(0.5, 2, 0), Vector3.DOWN)).is_false()
	depot.hide()
	assert_bool(depot.hit(Vector3(0, 2, 0), Vector3.DOWN)).is_false()


func test_hovering_lifts_the_depot_and_raises_its_shutter() -> void:
	var depot: Depot = auto_free(SCENE.instantiate())
	add_child(depot)
	depot.show()
	var shutter := (depot.get_node("Shutter") as Node3D).position.y
	depot.hover(true)
	depot._hover_tween.custom_step(10.0)
	assert_float(depot.position.y).is_equal_approx(Depot.HOVER_LIFT, 0.0001)
	assert_float((depot.get_node("Shutter") as Node3D).position.y).is_equal_approx(shutter + Depot.SHUTTER_UP, 0.0001)
	assert_bool((depot.get_node("Rattle") as SoundCue).playing).is_true()  # It rattles up aloud.
	depot.hover(false)
	depot._hover_tween.custom_step(10.0)
	assert_float(depot.position.y).is_equal_approx(0.0, 0.0001)
	assert_float((depot.get_node("Shutter") as Node3D).position.y).is_equal_approx(shutter, 0.0001)


func test_the_depot_hovered_at_its_edge_stays_hovered_as_it_lifts() -> void:
	var depot: Depot = auto_free(SCENE.instantiate())
	add_child(depot)
	depot.show()
	var slant := Vector3(0, -1, 0.6).normalized()  # The map camera looks down at a slant.
	var rays := func() -> Array:
		var on := []
		for i in 41:
			on.append(depot.hit(Vector3(0, 2, -1.0 + i * 0.05), slant))
		return on
	var resting: Array = rays.call()
	assert_bool(resting.has(true) and resting.has(false)).is_true()  # The rays cross its edge.
	depot.hover(true)
	depot._hover_tween.custom_step(10.0)
	assert_array(rays.call()).is_equal(resting)


func test_the_depot_carries_its_name_stencilled_on_the_roof_in_english_and_german() -> void:
	var depot: Depot = auto_free(SCENE.instantiate())
	add_child(depot)
	var stencil := depot.get_node("Stencil") as Label3D
	assert_vector(stencil.global_basis.z).is_equal_approx(depot.global_basis.y, Vector3.ONE * 0.001)  # Facing up.
	assert_float(stencil.position.y).is_greater(depot._box.end.y)  # On the roof, not inside it.
	var locale := TranslationServer.get_locale()
	for pair: Array in [["en", "PERSONNEL"], ["de", "PERSONAL"]]:
		TranslationServer.set_locale(pair[0])
		assert_str(stencil.tr(stencil.text)).starts_with(pair[1])
	TranslationServer.set_locale(locale)


func _training_depot() -> Depot:
	var depot: Depot = auto_free(SCENE.instantiate())
	add_child(depot)
	depot.show()
	return depot


func _queue(unit: String, seconds: float) -> void:
	SaveManager.save.army_training.append({unit = unit, left = seconds, total = seconds})


func _lamp(depot: Depot) -> float:
	return depot._glass.emission_energy_multiplier


func test_the_hut_lamp_burns_while_staff_train_and_goes_out_when_the_queue_is_empty() -> void:
	var depot := _training_depot()
	assert_float(_lamp(depot)).is_equal(0.0)  # Idle: dark.
	_queue("field_associate", 10.0)
	depot.watch()
	depot._lamp_tween.custom_step(10.0)
	assert_float(_lamp(depot)).is_equal_approx(Depot.LAMP_ON, 0.0001)
	WarRules.tick_training(SaveManager.save, 11.0)
	depot.watch()
	depot._lamp_tween.custom_step(10.0)
	assert_float(_lamp(depot)).is_equal(0.0)


func test_the_lamp_glass_is_the_huts_own_so_one_depot_lighting_lights_no_other() -> void:
	var one := _training_depot()
	var other := _training_depot()
	assert_object(one._glass).is_not_same(other._glass)


func test_the_shutter_clanks_once_for_every_trainee_that_finishes_and_never_for_a_dismissal() -> void:
	assert_int(Depot.trainees_finished(3, 0, 1, 2)).is_equal(2)  # Two reported.
	assert_int(Depot.trainees_finished(3, 0, 2, 0)).is_equal(0)  # A trainee dismissed.
	assert_int(Depot.trainees_finished(1, 4, 1, 3)).is_equal(0)  # A ready figure dismissed.
	assert_int(Depot.trainees_finished(0, 0, 1, 0)).is_equal(0)  # One hired.
	var depot := _training_depot()
	_queue("field_associate", 5.0)
	_queue("field_associate", 5.0)
	_queue("courier", 5.0)
	depot.watch()
	WarRules.dismiss(SaveManager.save, "courier")
	depot.watch()
	WarRules.tick_training(SaveManager.save, 11.0)  # Both associates report at once.
	depot.watch()
	await get_tree().create_timer(Depot.CLANK_GAP + Depot.HOVER_TIME * 2.5).timeout
	assert_int(depot.clanks).is_equal(2)  # One each, none for the hire or the dismissal.
	var shutter := depot.get_node("Shutter") as Node3D
	assert_vector(shutter.position).is_equal_approx(depot._shutter_rest, Vector3.ONE * 0.0001)  # Back down after.


func test_the_roof_gauge_fills_with_the_queue_toward_its_last_figure_and_hides_when_idle() -> void:
	var depot := _training_depot()
	assert_float(depot.gauge()).is_equal(-1.0)  # Idle: hidden.
	_queue("field_associate", 10.0)
	_queue("senior_asset", 30.0)
	depot.watch()
	assert_float(depot.gauge()).is_less(0.01)
	WarRules.tick_training(SaveManager.save, 20.0)  # Half of the 40 s to the senior asset, the one ready last.
	depot.watch()
	depot._gauge_tween.custom_step(10.0)
	assert_float(depot.gauge()).is_equal_approx(0.5, 0.001)
	_queue("field_associate", 40.0)  # More queued: further to go, the gauge drops back.
	depot.watch()
	depot._gauge_tween.custom_step(10.0)
	assert_float(depot.gauge()).is_equal_approx(0.25, 0.001)
	WarRules.tick_training(SaveManager.save, 100.0)
	depot.watch()
	assert_float(depot.gauge()).is_equal(-1.0)
	assert_float(Depot.gauge_fill(5.0, 0.0)).is_equal(0.0)
