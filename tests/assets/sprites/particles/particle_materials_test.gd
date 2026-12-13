extends GdUnitTestSuite

const MATERIALS := ["dust_puff", "debris_fleck", "ring", "glint", "ink_splat"]


func test_every_shared_particle_material_loads_as_a_textured_unshaded_particle_billboard() -> void:
	for kind: String in MATERIALS:
		var material := load("res://assets/sprites/particles/%s.tres" % kind) as StandardMaterial3D
		assert_object(material).override_failure_message(kind).is_not_null()
		assert_object(material.albedo_texture).override_failure_message(kind).is_not_null()
		assert_int(material.billboard_mode).override_failure_message(kind).is_equal(BaseMaterial3D.BILLBOARD_PARTICLES)
		assert_int(material.shading_mode).override_failure_message(kind).is_equal(BaseMaterial3D.SHADING_MODE_UNSHADED)
		assert_bool(material.vertex_color_use_as_albedo).override_failure_message(kind).is_true()


func test_the_glint_adds_light_while_the_rest_blend_by_alpha() -> void:
	for kind: String in MATERIALS:
		var material := load("res://assets/sprites/particles/%s.tres" % kind) as StandardMaterial3D
		var blend := BaseMaterial3D.BLEND_MODE_ADD if kind == "glint" else BaseMaterial3D.BLEND_MODE_MIX
		assert_int(material.blend_mode).override_failure_message(kind).is_equal(blend)
		assert_int(material.transparency).override_failure_message(kind).is_equal(BaseMaterial3D.TRANSPARENCY_ALPHA)
