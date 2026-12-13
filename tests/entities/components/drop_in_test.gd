extends GdUnitTestSuite


func test_a_dropped_object_starts_straight_above_its_spot_and_lands_on_it_even_on_a_tilted_parent() -> void:
	var parent: Node3D = auto_free(Node3D.new())
	add_child(parent)
	parent.rotation = Vector3(-PI / 2.0, 0.3, 0.0)
	parent.scale = Vector3.ONE * 2.6
	var thing := Node3D.new()
	parent.add_child(thing)
	var rest := Vector3(0.1, 0.0, 0.02)
	thing.position = rest
	var spot := thing.global_position
	var landed: Array[int] = [0]
	var tween := DropIn.fall(thing, rest, func() -> void: landed[0] += 1)
	assert_vector(thing.global_position - spot).is_equal_approx(Vector3.UP * DropIn.HEIGHT, Vector3.ONE * 0.001)
	tween.custom_step(DropIn.TIME + 0.01)
	assert_vector(thing.position).is_equal_approx(rest, Vector3.ONE * 0.0001)
	assert_int(landed[0]).is_equal(1)
