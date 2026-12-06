extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")
const SCENE := preload("res://entities/telescope/launch_site.tscn")

var _demo_was: bool


func before_test() -> void:
	_demo_was = ProjectSettings.get_setting("game/demo", false)
	ProjectSettings.set_setting("game/demo", false)


func after_test() -> void:
	ProjectSettings.set_setting("game/demo", _demo_was)


func test_the_full_game_stands_the_rocket_stage_on_the_pad() -> void:
	var site: LaunchSite = auto_free(SCENE.instantiate())
	add_child(site)
	assert_object(site.get_node("RocketSite/Rocket")).is_instanceof(RocketSite)


func test_the_demo_never_loads_the_rocket_stage() -> void:
	ProjectSettings.set_setting("game/demo", true)
	var site: LaunchSite = auto_free(SCENE.instantiate())
	add_child(site)
	assert_object(site.get_node("RocketSite/Rocket")).is_instanceof(InstancePlaceholder)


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


func test_the_turf_rolls_in_low_swells_but_lies_flat_under_the_pad_and_the_props() -> void:
	var lo := 1.0
	var hi := -1.0
	for x in range(-28, 29):
		for z in range(-6, 19):
			var h := LaunchSite.ground_height(x, z)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	assert_float(hi - lo).is_greater(0.3)
	assert_float(maxf(-lo, hi)).is_less_equal(LaunchSite.SWELL)
	for flat in LaunchSite.FLATS:
		assert_float(LaunchSite.ground_height(flat.x, flat.y)).is_equal(0.0)
	assert_float(LaunchSite.ground_height(3.0, LaunchSite.TURF_FLAT_Z - 3.0)).is_equal(0.0)


func test_the_grass_and_the_rocks_sit_on_the_rolling_turf() -> void:
	var site: LaunchSite = auto_free(SCENE.instantiate())
	add_child(site)
	var mm: MultiMesh = (site.get_node("Grass") as MultiMeshInstance3D).multimesh
	for i in range(0, mm.instance_count, 97):
		var at := mm.get_instance_transform(i).origin
		assert_float(at.y).is_equal_approx(LaunchSite.ground_height(at.x, at.z), 0.001)
	for child in site.get_children():
		if RegEx.create_from_string("^(Rock|Pebble)\\d+$").search(child.name):
			var at: Vector3 = (child as Node3D).position
			var sunk := LaunchSite.ground_height(at.x, at.z) - at.y
			assert_float(sunk).override_failure_message(child.name).is_between(0.02, 0.1)


func test_the_windsock_never_swings_into_its_mast() -> void:
	var site: LaunchSite = auto_free(SCENE.instantiate())
	var mesh: Mesh = (site.get_node("Windsock/Sock/Fabric") as MeshInstance3D).mesh
	var points := PackedVector3Array()
	for k in mesh.get_surface_count():
		for v: Vector3 in mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
			if v.x > 0.15:  # past the swivel collar and the root of the arm
				points.append(v)
	assert_int(points.size()).is_greater(100)
	var closest := INF
	for step in 600:
		var turn := Basis.from_euler(LaunchSite.sock_pose(step * 0.37))
		for v in points:
			var p := turn * v
			if p.y < 0.22:  # beside the mast or its top ring
				closest = minf(closest, Vector2(p.x, p.z).length())
	assert_float(closest).is_greater(0.09)


func test_the_sign_lettering_fits_inside_its_border_in_every_language() -> void:
	var site: LaunchSite = auto_free(SCENE.instantiate())
	var label: FitLabel3D = site.get_node("Sign/SignText")
	var was := TranslationServer.get_locale()
	for locale in GameLocales.all():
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
