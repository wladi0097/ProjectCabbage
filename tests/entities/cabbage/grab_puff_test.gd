extends GdUnitTestSuite

const SCENE := preload("res://entities/cabbage/grab_puff.tscn")


func test_the_grab_puff_reuses_its_few_slots_instead_of_making_one_per_cabbage() -> void:
	var puff: GrabPuff = auto_free(SCENE.instantiate())
	add_child(puff)
	var slots := puff.get_children()
	var nodes := puff.find_children("*", "", true, false).size()
	for i in 50:
		puff.fire(Vector3(i * 0.1, 0.0, 0.0), i % 2 == 0)
	assert_array(puff.get_children()).is_equal(slots)
	assert_int(puff.find_children("*", "", true, false).size()).is_equal(nodes)
	assert_int(slots.size()).is_less_equal(4)


func test_the_grab_puff_is_small_short_and_uses_the_shared_particle_sprites() -> void:
	var puff: GrabPuff = auto_free(SCENE.instantiate())
	var looks := {}
	for particles: CPUParticles3D in puff.find_children("*", "CPUParticles3D", true, false):
		assert_int(particles.amount).is_between(4, 16)
		assert_float(particles.lifetime).is_less_equal(0.5)
		assert_bool(particles.one_shot).is_true()
		var look := particles.mesh.surface_get_material(0)
		assert_str(look.resource_path).starts_with("res://assets/sprites/particles/")
		looks[look] = true
	assert_int(looks.size()).is_equal(2)  # Leaf flecks and a dust puff.


func test_the_puff_stays_close_to_the_cabbage_even_on_a_catch() -> void:
	var puff: GrabPuff = auto_free(SCENE.instantiate())
	for particles: CPUParticles3D in puff.find_children("*", "CPUParticles3D", true, false):
		# Even undamped, a caught fleck would fly no further than this in its life.
		var reach := particles.initial_velocity_max * GrabPuff.CATCH_KICK * particles.lifetime
		assert_float(reach).override_failure_message(String(particles.get_path())).is_less_equal(0.36)
		assert_float(particles.spread).is_less_equal(60.0)
	assert_float(GrabPuff.CATCH_KICK).is_between(1.1, 1.4)
