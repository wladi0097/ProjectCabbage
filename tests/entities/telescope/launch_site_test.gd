extends GdUnitTestSuite

const SCENE := preload("res://entities/telescope/launch_site.tscn")


func test_the_grass_leaves_the_pad_bare() -> void:
	var pad := Vector3(1.0, 0.0, -2.0)
	for spot in LaunchSite.tuft_spots(500, pad, 3):
		assert_float(Vector2(spot.x - pad.x, spot.z - pad.z).length()).is_greater_equal(LaunchSite.PAD_CLEAR)


func test_the_rocket_flying_off_is_announced_by_the_launch_site() -> void:
	var site: LaunchSite = auto_free(SCENE.instantiate())
	var rocket := Node.new()
	rocket.add_user_signal("launched")
	site.get_node("RocketSite").add_child(rocket)
	add_child(site)
	var heard := [false]
	site.launched.connect(func() -> void: heard[0] = true)
	rocket.emit_signal("launched")
	assert_bool(heard[0]).is_true()


func test_the_grass_thins_out_right_under_the_eyepiece() -> void:
	var near := 0
	var far := 0
	for spot in LaunchSite.tuft_spots(4000, Vector3.ZERO, 7):
		if spot.z > 12.0:
			near += 1
		elif spot.z > 4.5 and spot.z <= 12.0:
			far += 1
	# the near strip is about as deep as the one behind it, but holds clearly fewer clumps
	assert_float(float(near)).is_less(far * 0.85)


func test_the_gulls_keep_wheeling_off_the_cliff() -> void:
	var site: LaunchSite = auto_free(SCENE.instantiate())
	add_child(site)
	var wheel: Node3D = site.get_node("Gulls").get_child(0)
	var start := wheel.rotation.y
	site._process(1.0)
	assert_float(absf(wheel.rotation.y - start)).is_greater(0.01)


func test_the_sign_lettering_fits_inside_its_border_in_english_and_german() -> void:
	var site: LaunchSite = auto_free(SCENE.instantiate())
	var label: Label3D = site.get_node("Sign/SignText")
	var was := TranslationServer.get_locale()
	for locale in ["en", "de"]:
		TranslationServer.set_locale(locale)
		var size := LaunchSite.sign_text_size(label)
		if locale == "de":
			assert_str(label.tr(label.text)).contains("BEFUGTE")
		assert_float(size.x).override_failure_message("%s width %.2f" % [locale, size.x]).is_less_equal(LaunchSite.SIGN_TEXT.x)
		assert_float(size.y).override_failure_message("%s height %.2f" % [locale, size.y]).is_less_equal(LaunchSite.SIGN_TEXT.y)
	TranslationServer.set_locale(was)


func test_the_windsock_swings_round_the_pole_and_droops_when_the_wind_drops() -> void:
	var yaws := []
	var droops := []
	for k in 400:
		var pose := LaunchSite.sock_pose(k * 0.25)
		yaws.append(pose.y)
		droops.append(pose.z)
	assert_float(yaws.max() - yaws.min()).is_greater(0.6)
	assert_float(droops.max() - droops.min()).is_greater(0.3)
	assert_float(droops.min()).is_less(-0.3)


func test_no_prop_stands_in_the_rockets_footprint() -> void:
	var site: LaunchSite = auto_free(SCENE.instantiate())
	var pad: Vector3 = site.get_node("RocketSite").position
	var footprint := Rect2(pad.x - 4.4, pad.z - 2.7, 10.4, 6.5)
	for path in ["Blockhouse", "Conduits", "FloodTower", "Sign", "Fence", "Windsock/Pole"]:
		var mesh: MeshInstance3D = site.get_node(path)
		var box: AABB = _placed(mesh) * mesh.get_aabb()
		assert_bool(footprint.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))) \
				.override_failure_message(path).is_false()


func _placed(node: Node3D) -> Transform3D:
	var t := node.transform
	var parent := node.get_parent() as Node3D
	while parent and not parent is LaunchSite:
		t = parent.transform * t
		parent = parent.get_parent() as Node3D
	return t
