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
	assert_int(count).is_equal(64)  # 86 on the 48-node board (2026-12-20).
	var solid := SurveyLanes.ribbons(_spots(board), SurveyLanes.pairs(authored), SurveyLanes.WIDTH)
	var verts: PackedVector3Array = solid.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_int(verts.size()).is_equal(6 * count)
	var home := SurveyLanes.spot(board[0])
	assert_float(Vector2(verts[0].x, verts[0].z).distance_to(Vector2(home.x, home.z))).is_less(SurveyLanes.WIDTH)
	var drawn: PackedVector3Array = lanes.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_float(drawn[0].y).is_less(home.y)  # Under the discs.


func _spots(board: Array[Planet]) -> PackedVector3Array:
	var out := PackedVector3Array()
	for planet in board:
		out.append(SurveyLanes.spot(planet) + Vector3(0.0, SurveyLanes.DROP, 0.0))
	return out


func test_the_board_lanes_are_dotted_a_constant_few_pixels_big_at_any_zoom_on_the_galaxy_and_the_universe() -> void:
	var universe: Universe = auto_free(UNIVERSE.instantiate())
	add_child(universe)
	for path: String in ["Tiers/Galaxy/Lanes", "Tiers/Universe/Lanes"]:
		var lanes := universe.get_node(path) as SurveyLanes
		assert_bool(lanes.dotted).override_failure_message(path).is_true()
		var ink := lanes.material_override as ShaderMaterial
		assert_str(ink.shader.resource_path).is_equal("res://assets/shaders/survey_lane_dots.gdshader")
	# The dots and gaps are measured in screen pixels (the shader), never in scene units: a strip carries
	# the distance along the lane and its side, and no width of its own.
	var mesh := SurveyLanes.strips(PackedVector3Array([Vector3.ZERO, Vector3(3.0, 0, 0)]), [Vector2i(0, 1)])
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	assert_int(verts.size()).is_equal(6)
	for k in 6:
		assert_float(absf(verts[k].z)).is_less(1e-6)  # Zero width: the shader widens it on screen.
		assert_float(uvs[k].x).is_equal_approx(verts[k].x, 1e-5)  # UV.x: the distance along the lane.
		assert_float(absf(uvs[k].y)).is_equal(1.0)
		assert_vector(normals[k].abs()).is_equal_approx(Vector3(0, 0, 1), Vector3.ONE * 1e-3)  # The level side.
	assert_object(SurveyLanes.strips(PackedVector3Array([Vector3.ZERO]), [])).is_null()


## The OVERFLOW flow's place on an arrow is its distance from the source in shaft widths, set by the
## geometry alone: a rebuild with the same ends gives the same place, and a long and a short arrow
## flow at the same pace.
func test_an_arrow_measures_its_flow_in_shaft_widths_from_the_source() -> void:
	var mesh := SurveyLanes.arrows(PackedVector3Array([Vector3.ZERO, Vector3(10, 0, 0), Vector3.ZERO,
			Vector3(0, 0, 4)]), 0.5, 1.0, 1.0)
	var uvs: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for n in verts.size():
		var from := Vector3.ZERO
		var to := Vector3(10, 0, 0) if n < 9 else Vector3(0, 0, 4)
		var along := (verts[n] - from).dot((to - from).normalized())
		assert_float(uvs[n].y).is_equal_approx(along / 0.5, 0.001)
