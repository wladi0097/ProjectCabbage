extends GdUnitTestSuite

const SCENE := preload("res://entities/components/desk_dust.tscn")


func _dust() -> DeskDust:
	var dust: DeskDust = auto_free(SCENE.instantiate())
	add_child(dust)
	return dust


func test_a_heavy_landing_puffs_desk_dust_where_it_lands_without_making_a_node() -> void:
	var dust := _dust()
	var nodes := dust.get_child_count()
	DeskDust.puff(dust, Vector3(0.4, 0.76, 0.2))
	var fired := dust.get_children().filter(func(c: Node) -> bool: return c is ParticleCue and c.bursts == 1)
	assert_int(fired.size()).is_equal(1)
	assert_vector((fired[0] as Node3D).global_position).is_equal_approx(Vector3(0.4, 0.76 + DeskDust.LIFT, 0.2), Vector3.ONE * 0.0001)
	assert_int(dust.get_child_count()).is_equal(nodes)


func test_landings_at_once_each_get_their_own_puff_from_the_pool() -> void:
	var dust := _dust()
	var first := dust.ring(Vector3.ZERO)
	var second := dust.ring(Vector3.RIGHT)
	assert_object(second).is_not_same(first)
	assert_float(first.global_position.x).is_equal(0.0)


func test_the_dust_hugs_the_desk_and_never_rises() -> void:
	var dust := _dust()
	var ring := dust.ring(Vector3.ZERO)
	assert_float(ring.flatness).is_equal(1.0)
	assert_float(ring.gravity.y).is_equal(0.0)


func test_the_mini_intake_breathes_dust_up_out_of_its_mouth_when_it_swallows() -> void:
	var dust := _dust()
	DeskDust.breath(dust, Vector3(1.99, 0.75, -0.07))
	var breath: ParticleCue = dust.get_node("Breath")
	assert_int(breath.bursts).is_equal(1)
	assert_float(breath.direction.y).is_greater(0.9)


func test_no_dust_in_the_world_is_no_error() -> void:
	var lone: Node3D = auto_free(Node3D.new())
	add_child(lone)
	assert_array(get_tree().get_nodes_in_group(&"desk_dust")).is_empty()
	DeskDust.puff(lone, Vector3.ZERO)
	DeskDust.breath(lone, Vector3.ZERO)
