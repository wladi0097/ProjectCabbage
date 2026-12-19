extends GdUnitTestSuite

const SCENE := preload("res://entities/chute_panel/chute_panel.tscn")

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save
	SaveManager.save = SaveGame.new()


func after_test() -> void:
	SaveManager.save = _real_save


func _panel() -> ChutePanel:
	var panel: ChutePanel = auto_free(SCENE.instantiate())
	add_child(panel)
	return panel


func test_the_chute_cog_appears_only_once_its_card_is_stamped() -> void:
	var panel := _panel()
	var cog: CogSwitch = panel.get_node("Switch")
	panel._process(0.016)
	assert_bool(cog.visible).override_failure_message("before the card").is_false()
	SaveManager.save.stamped.append(ChutePanel.CARD)
	panel._process(0.016)
	assert_bool(cog.visible).override_failure_message("stamped").is_true()


func test_the_cogs_lamp_is_lit_exactly_while_the_chute_is_open() -> void:
	SaveManager.save.stamped.append(ChutePanel.CARD)
	var panel := _panel()
	var lamp: StandardMaterial3D = (panel.get_node("Switch/Lamp") as MeshInstance3D).material_override
	assert_float(lamp.emission_energy_multiplier).is_equal_approx(CogSwitch.lamp_glow(true), 0.001)
	SaveManager.save.chute_blocked = true  # The lever pulled.
	panel._process(0.016)
	assert_float(lamp.emission_energy_multiplier).is_equal_approx(CogSwitch.lamp_glow(false), 0.001)


func test_clicking_the_cog_opens_the_chute_sheet() -> void:
	SaveManager.save.stamped.append(ChutePanel.CARD)
	var panel := _panel()
	var sheet: ChuteSheet = panel.get_node("Sheet/Sheet")
	(panel.get_node("Switch") as CogSwitch).flicked.emit()
	assert_bool(sheet.visible).is_true()


func test_the_chute_cog_sits_on_the_chute_in_the_world_scene() -> void:
	var state := (load("res://worlds/MainStoryWorld.tscn") as PackedScene).get_state()
	var found := false
	for i in state.get_node_count():
		if str(state.get_node_path(i)) == "./CabbageFeeder/ChutePanel":
			found = state.get_node_instance(i) == SCENE
	assert_bool(found).is_true()


## `node`'s transform in `top`'s space (the world is not in the tree: no global transforms).
func _in(node: Node3D, top: Node) -> Transform3D:
	var t := node.transform
	var up := node.get_parent()
	while up != top:
		if up is Node3D:
			t = (up as Node3D).transform * t
		up = up.get_parent()
	return t


func test_the_chute_cog_is_mounted_just_left_of_the_counter_digits_facing_the_desk_camera_on_screen() -> void:
	var world: Node = load("res://worlds/MainStoryWorld.tscn").instantiate()
	var model: Node3D = world.get_node("CabbageFeeder/Model")
	var face := _in(world.get_node("CabbageFeeder/ChutePanel/Switch/Pivot/Cog"), world)
	var camera: Camera3D = world.get_node("Camera3D")
	# The counter's own frame (the readout over the drums: x along the drums, z out of the front).
	var counter := _in(world.get_node("CabbageFeeder/Model/Readout"), world)
	var to_counter := counter.affine_inverse()
	var low := Vector3.INF
	var high := -Vector3.INF
	var drums := (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	for v: Vector3 in drums.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:  # Surface 0: the six drums.
		var p := to_counter * (_in(model, world) * v)
		low = low.min(p)
		high = high.max(p)
	var cog := to_counter * face.origin
	# Beside the digits: left of the first drum by at most a drum's width or two, level with them, on the front.
	assert_float(cog.x).override_failure_message("cog x %.3f, drums %.3f..%.3f" % [cog.x, low.x, high.x]) \
		.is_between(low.x - 0.1, low.x)
	assert_float(cog.y).is_between(low.y - 0.03, high.y + 0.03)
	assert_float(cog.z).is_greater(high.z - 0.02)
	# Faces the desk camera (the cog's front, +Z, toward it).
	var to_camera := (camera.transform.origin - face.origin).normalized()
	assert_float(rad_to_deg(face.basis.z.normalized().angle_to(to_camera))).is_less(15.0)
	# On screen at 1920x1080, clear of the edges.
	var view := Projection.create_perspective(camera.fov, 1920.0 / 1080.0, camera.near, camera.far)
	var eye := camera.transform.affine_inverse() * face.origin
	var clip := view * Vector4(eye.x, eye.y, eye.z, 1.0)
	var ndc := Vector2(clip.x, clip.y) / clip.w
	assert_float(absf(ndc.x)).override_failure_message("ndc %s" % ndc).is_less(0.9)
	assert_float(absf(ndc.y)).override_failure_message("ndc %s" % ndc).is_less(0.9)
	world.free()


## Where `p` (world space) lands on a 1920x1080 screen from the desk camera.
func _on_screen(camera: Camera3D, p: Vector3) -> Vector2:
	var view := Projection.create_perspective(camera.fov, 1920.0 / 1080.0, camera.near, camera.far)
	var eye := camera.transform.affine_inverse() * p
	var clip := view * Vector4(eye.x, eye.y, eye.z, 1.0)
	return Vector2(clip.x, -clip.y) / clip.w * Vector2(960.0, 540.0) + Vector2(960.0, 540.0)


func test_the_chute_cog_hangs_below_the_nameplate_and_leaves_its_lettering_readable() -> void:
	var world: Node = load("res://worlds/MainStoryWorld.tscn").instantiate()
	var camera: Camera3D = world.get_node("Camera3D")
	var plate: Label3D = world.get_node("CabbageFeeder/PlateLine")
	var at := _in(plate, world)
	var half := Vector2(0.082, plate.font_size * plate.pixel_size) / 2.0  # The lettering's box (FitLabel3D.box).
	var text_low := -INF
	for c: Vector2 in [half, -half, Vector2(half.x, -half.y), Vector2(-half.x, half.y)]:
		text_low = maxf(text_low, _on_screen(camera, at * Vector3(c.x, c.y, 0.0)).y)
	var cog: MeshInstance3D = world.get_node("CabbageFeeder/ChutePanel/Switch/Pivot/Cog")
	var face := _in(cog, world)
	var box := cog.mesh.get_aabb()
	var cog_top := INF
	for k in 8:
		cog_top = minf(cog_top, _on_screen(camera, face * box.get_endpoint(k)).y)
	# Screen y grows downward: the cog's top edge sits below the lettering's bottom edge.
	assert_float(cog_top).override_failure_message("cog top %.1f px, lettering bottom %.1f px" % [cog_top, text_low]) \
		.is_greater(text_low)
	world.free()


func test_the_chute_cogs_click_box_hugs_the_cog_alone() -> void:
	var panel: ChutePanel = auto_free(SCENE.instantiate())
	var cog: MeshInstance3D = panel.get_node("Switch/Pivot/Cog")
	var shape: CollisionShape3D = panel.get_node("Switch/Shape")
	var box := (shape.shape as BoxShape3D).size
	var reach := (cog.get_parent() as Node3D).transform * cog.mesh.get_aabb()  # The cog in the switch's space.
	var hit := AABB(shape.position - box / 2.0, box)
	assert_bool(hit.grow(0.001).encloses(reach)).override_failure_message("%s vs %s" % [hit, reach]).is_true()
	assert_float(hit.get_volume()).is_less(reach.get_volume() * 1.6)
	assert_bool((panel.get_node("Switch/Mount") as Node3D).visible).override_failure_message(
		"the counter's plate holds it: no desk plate").is_false()
