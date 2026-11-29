extends GdUnitTestSuite

const SCENE := preload("res://entities/telescope/head_office/head_office.tscn")


func _station() -> HeadOffice:
	var office: HeadOffice = auto_free(SCENE.instantiate())
	add_child(office)
	return office


func _layers(office: HeadOffice) -> Array[bool]:
	return [office.scaffold.visible, office.heart.visible, office.leaves.visible, office.stalk.visible]


## A point on a leaf's blade, carried by its bone's pose.
func _blade_point(office: HeadOffice, i: int) -> Vector3:
	var bone := office.skeleton.find_bone("Leaf%d" % (i + 1))
	var pivot := office.skeleton.get_bone_rest(bone).origin
	var rest_point := Vector3(pivot.x, pivot.y, 0.0).normalized() * 1.1
	var pose := office.skeleton.get_bone_pose(bone)
	return pivot + pose.basis * (rest_point - pivot)


func test_each_build_stage_shows_only_its_layers() -> void:
	var office := _station()
	var expected := {
		HeadOffice.STAGE_SCAFFOLD: [true, false, false, false],
		HeadOffice.STAGE_HEART: [true, true, false, false],
		HeadOffice.STAGE_LEAVES: [true, true, true, false],
		HeadOffice.STAGE_COMPLETE: [true, true, true, true],
		HeadOffice.STAGE_COMMISSIONED: [false, true, true, true],
	}
	for n: int in expected:
		office.show_stage(n)
		assert_array(_layers(office)).is_equal(expected[n])


func test_the_leaves_open_fully_at_one_and_peel_outward() -> void:
	var office := _station()
	office.set_open(0.0)
	var closed: Array[float] = []
	for i in 5:
		closed.append(_blade_point(office, i).length())
	office.set_open(1.0)
	for i in 5:
		var bone := office.skeleton.find_bone("Leaf%d" % (i + 1))
		assert_float(office.skeleton.get_bone_pose_rotation(bone).get_angle()).is_equal_approx(HeadOffice.OPEN_ANGLE, 0.001)
		assert_float(_blade_point(office, i).length()).is_greater(closed[i] + 0.1)


func test_the_open_door_policy_rests_the_leaves_a_crack_open() -> void:
	var office := _station()
	office.set_open(HeadOffice.DOOR_AMOUNT)
	for i in 5:
		var bone := office.skeleton.find_bone("Leaf%d" % (i + 1))
		var degrees := rad_to_deg(office.skeleton.get_bone_pose_rotation(bone).get_angle())
		assert_float(degrees).is_between(5.0, 9.0)


func test_the_leaves_never_open_past_fully_open() -> void:
	assert_float(HeadOffice.leaf_angle(1.5)).is_equal_approx(HeadOffice.OPEN_ANGLE, 0.0001)
	assert_float(HeadOffice.leaf_angle(-1.0)).is_equal(0.0)


func test_yaw_turns_only_the_station() -> void:
	var office := _station()
	var scaffold_before := office.scaffold.global_transform
	office.set_yaw(1.0)
	assert_float(office.station.rotation.y).is_equal_approx(1.0, 0.0001)
	assert_vector(office.rotation).is_equal(Vector3.ZERO)
	assert_bool(office.scaffold.global_transform.is_equal_approx(scaffold_before)).is_true()
	# the barrel points along -Z at yaw 0, so a yaw of 1 rad swings the muzzle round +Y
	var muzzle := office.to_local((office.get_node("Model/Station/Muzzle") as Node3D).global_position)
	assert_vector(muzzle.normalized()).is_equal_approx(Vector3(-sin(1.0), 0, -cos(1.0)), Vector3.ONE * 0.001)


func test_the_beam_and_the_charge_start_hidden() -> void:
	var office := _station()
	assert_bool(office.beam.visible).is_false()
	assert_bool(office.charge.visible).is_false()
	assert_bool(office.charge.emitting).is_false()


func test_the_beam_stretches_from_the_lens_to_its_target() -> void:
	var office := _station()
	office.scale = Vector3.ONE * 2.5
	office.set_yaw(0.7)
	var muzzle := office.get_node("Model/Station/Muzzle") as Node3D
	var target := muzzle.global_position - muzzle.global_basis.z.normalized() * 30.0
	office.beam_to(target)
	assert_float(office.beam.scale.y).is_equal_approx(12.0, 1e-3)  # 30 units at a scale of 2.5.
	assert_float(office.beam.position.z).is_equal_approx(-6.0, 1e-3)
	assert_vector(muzzle.to_global(Vector3(0.0, 0.0, -office.beam.scale.y))).is_equal_approx(target, Vector3.ONE * 1e-3)


func test_it_stays_out_of_the_light_bake() -> void:
	var office := _station()
	for geo: GeometryInstance3D in office.find_children("*", "GeometryInstance3D", true, false):
		assert_int(geo.gi_mode).override_failure_message(geo.name).is_equal(GeometryInstance3D.GI_MODE_DISABLED)
	for light: Light3D in office.find_children("*", "Light3D", true, false):
		assert_int(light.light_bake_mode).is_equal(Light3D.BAKE_DISABLED)


func test_charging_dims_the_station_lights_by_forty_percent_and_only_its_own() -> void:
	var office := _station()
	var rest := HeadOffice.LIGHTS.emission_energy_multiplier
	var stalk := office.stalk as MeshInstance3D
	var lit := range(stalk.mesh.get_surface_count()).any(func(s: int) -> bool: return stalk.get_active_material(s) == office.lights)
	assert_bool(lit).is_true()
	office.set_charging(true)
	assert_float(office.lights.emission_energy_multiplier).is_equal_approx(rest * 0.6, 1e-4)
	assert_float(HeadOffice.LIGHTS.emission_energy_multiplier).is_equal(rest)  # The shared atlas is untouched.
	office.set_charging(false)
	assert_float(office.lights.emission_energy_multiplier).is_equal(rest)


## UVs of `mesh`'s surfaces drawn with the lights atlas, in Godot's UV space (v down).
func _lit_uvs(office: HeadOffice, mesh: MeshInstance3D) -> PackedVector2Array:
	var out := PackedVector2Array()
	for s in mesh.mesh.get_surface_count():
		if mesh.get_active_material(s) == office.lights:
			out.append_array(mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_TEX_UV])
	return out


## The atlas strip that once held the hazard band with the "HO-1" plate (u 0.5..1, top eighth); it now holds
## the emitter's ticker tape.
func _on_old_plate(uv: Vector2) -> bool:
	return uv.x > 0.5 and uv.y < 0.125


func test_the_station_wears_no_lettering() -> void:
	var office := _station()
	var leaves := office.find_children("Leaves", "MeshInstance3D", true, false)[0] as MeshInstance3D
	assert_bool(Array(_lit_uvs(office, leaves)).any(_on_old_plate)).is_false()  # No band, no HO-1 plate on a leaf.
	# The strip is the ticker's tape now: punched dashes, no characters (the stalk is the only user).
	assert_bool(Array(_lit_uvs(office, office.stalk as MeshInstance3D)).any(_on_old_plate)).is_true()


func test_the_beam_starts_at_the_muzzle_on_the_lens_face() -> void:
	var office := _station()
	var muzzle := office.get_node("Model/Station/Muzzle") as Node3D
	var stalk := office.stalk as MeshInstance3D
	var lens_tip := (stalk.transform * stalk.get_aabb()).position.z  # The barrel's farthest point along -Z.
	assert_float(muzzle.position.z).is_equal_approx(lens_tip, 0.01)
	var target := muzzle.global_position + Vector3.FORWARD * 5.0
	office.beam_to(target)
	var start := muzzle.to_global(office.beam.position + Vector3(0.0, 0.0, office.beam.scale.y / 2.0))
	assert_vector(start).is_equal_approx(muzzle.global_position, Vector3.ONE * 1e-3)
