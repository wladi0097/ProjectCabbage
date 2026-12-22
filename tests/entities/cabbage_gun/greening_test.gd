extends GdUnitTestSuite

const SCENE := preload("res://entities/cabbage_gun/greening.tscn")


func spawn() -> Greening:
	var greening := SCENE.instantiate() as Greening
	add_child(auto_free(greening))
	return greening


func shown(greening: Greening) -> float:
	var screen := greening.get_node("Screen") as ColorRect
	return (screen.material as ShaderMaterial).get_shader_parameter(&"amount") if screen.visible else 0.0


func test_no_greening_leaves_the_screen_untouched() -> void:
	var greening := spawn()
	greening.set_amount(0.0)
	assert_bool((greening.get_node("Screen") as ColorRect).visible).is_false()


func test_greening_can_be_turned_back_to_zero() -> void:
	var greening := spawn()
	greening.set_amount(0.7)
	assert_float(shown(greening)).is_equal_approx(0.7, 0.001)
	greening.set_amount(0.0)
	assert_float(shown(greening)).is_equal(0.0)


func test_greening_never_goes_past_full() -> void:
	var greening := spawn()
	greening.set_amount(3.0)
	assert_float(greening.amount).is_equal(1.0)


func test_the_greening_seeps_out_from_the_mat_and_reaches_the_edges_last() -> void:
	assert_float(Greening.local_amount(0.3, 0.0)).is_equal_approx(0.3, 0.0001)  # At the mat: green already.
	assert_float(Greening.local_amount(0.3, 0.9)).is_equal(0.0)  # A far corner: not yet.
	assert_float(Greening.local_amount(1.0, 1.0)).is_equal_approx(1.0, 0.0001)  # At 1 it is everywhere, as before.


func test_nothing_on_screen_gets_warmer_on_its_way_to_green() -> void:
	# The desk's wood in shade and under the lamp, the wall tiles, a brass lamp, oxblood, plain grey.
	for colour: Color in [Color8(79, 59, 40), Color8(150, 110, 70), Color8(140, 130, 100), Color8(255, 150, 40), Color8(110, 40, 35), Color8(120, 120, 120)]:
		for d: float in [0.0, 0.5, 1.0]:  # At the mat, half way out, in the far corner.
			var warm := colour.r - colour.g
			for step in range(1, 21):
				var now := Greening.flip(colour, step / 20.0, d)
				assert_float(now.r - now.g).override_failure_message("%s warms at step %d, %.1f out" % [colour, step, d]).is_less_equal(warm + 0.0001)
				warm = now.r - now.g
			assert_float(warm).is_less(0.0)  # Green in the end.


func test_cabbage_green_only_gains_saturation() -> void:
	var leaf := Color8(110, 150, 60)
	var last := leaf.s
	for step in range(1, 11):
		var now := Greening.flip(leaf, step / 10.0)
		assert_float(now.s).is_greater_equal(last)
		last = now.s


func test_the_shader_runs_on_the_same_numbers_as_the_rule() -> void:
	var code: String = ((spawn().get_node("Screen") as ColorRect).material as ShaderMaterial).shader.code
	for line: String in ["saturation = 1.2;", "vec3(0.45, 0.8, 0.28);", "tint = 0.45;", "c = mix(c, min(c, vec3(c.g)), min(2.0 * amount, 1.0));"]:
		assert_str(code).contains(line)
