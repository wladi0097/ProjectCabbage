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


func test_the_grab_puff_is_small_short_and_shares_one_look() -> void:
	var puff: GrabPuff = auto_free(SCENE.instantiate())
	var look := preload("res://entities/cabbage/grab_puff_material.tres")
	for particles: CPUParticles3D in puff.find_children("*", "CPUParticles3D", true, false):
		assert_int(particles.amount).is_between(4, 16)
		assert_float(particles.lifetime).is_less_equal(0.5)
		assert_bool(particles.one_shot).is_true()
		assert_object(particles.mesh.surface_get_material(0)).is_same(look)
