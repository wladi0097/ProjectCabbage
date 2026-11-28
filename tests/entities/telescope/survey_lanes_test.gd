extends GdUnitTestSuite

const UNIVERSE := preload("res://entities/telescope/universe.tscn")


func test_each_lane_is_drawn_once_whether_one_end_lists_it_or_both() -> void:
	var pairs := SurveyLanes.pairs([[1, 2], [0], [0, 1]])
	assert_array(pairs).contains_exactly_in_any_order([Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)])


func test_a_lane_is_a_thin_flat_ribbon_from_one_body_to_the_other() -> void:
	var points := PackedVector3Array([Vector3.ZERO, Vector3(10, 0, 0)])
	var ribbon := SurveyLanes.ribbons(points, [Vector2i(0, 1)], 0.2)
	var verts: PackedVector3Array = ribbon.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_int(verts.size()).is_equal(6)
	var box := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		box = box.expand(v)
	assert_vector(box.size).is_equal_approx(Vector3(10, 0, 0.2), Vector3.ONE * 1e-5)


func test_no_lanes_draw_no_mesh() -> void:
	assert_object(SurveyLanes.ribbons(PackedVector3Array([Vector3.ZERO]), [], 0.2)).is_null()


func test_the_galaxy_ink_draws_every_authored_lane_between_its_nodes() -> void:
	var universe: Universe = auto_free(UNIVERSE.instantiate())
	add_child(universe)
	var lanes := universe.get_node("Tiers/Galaxy/Lanes") as SurveyLanes
	var board := universe.board(1)
	var authored: Array = []
	for planet in board:
		authored.append(planet.lanes)
	var count := SurveyLanes.pairs(authored).size()
	assert_int(count).is_equal(86)
	var verts: PackedVector3Array = lanes.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_int(verts.size()).is_equal(6 * count)
	var home := SurveyLanes.spot(board[0])
	assert_float(Vector2(verts[0].x, verts[0].z).distance_to(Vector2(home.x, home.z))).is_less(SurveyLanes.WIDTH)
	assert_float(verts[0].y).is_less(home.y)  # Under the discs.
