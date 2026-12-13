extends GdUnitTestSuite
## The lighting rules of the one fixed scene: the room and the desk are marked Static for a lightmap bake
## (none was ever made, so the scene has no LightmapGI; add one to bake), everything that moves, is skinned, is spawned or shows up
## later stays out of the bake, and every light stays real-time so moving things cast real shadows.

const WORLD := "res://worlds/MainStoryWorld.tscn"
## Scenes are instantiated but never added to the tree: no _ready runs, only the saved properties count.
const SCENE_DIRS: Array[String] = ["res://entities", "res://worlds", "res://full"]
const BAKED: Array[String] = [
	"Room/room_wall", "Room/facade", "Room/street", "Room/window", "Room/blinds", "Room/crates",
	"Table/Table", "Table/cabbage_mat", "MiniDrop/TubeDesk/table_tube", "MiniDrop/TubeDesk/cabbage_mat_tube",
]
const WORLD_LIGHTS: Array[String] = ["DeskLamp", "WindowLight", "StreetLight"]


static func has_lightmap_uv(mesh: Mesh) -> bool:
	if mesh is PrimitiveMesh:
		return (mesh as PrimitiveMesh).add_uv2
	if not mesh is ArrayMesh or mesh.get_surface_count() == 0:
		return false
	for surface in mesh.get_surface_count():
		if ((mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV2) == 0:
			return false
	return true


static func scenes_in(dir: String) -> Array[String]:
	var found: Array[String] = []
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with("/"):
			found.append_array(scenes_in(dir.path_join(file.trim_suffix("/"))))
		elif file.ends_with(".tscn"):
			found.append(dir.path_join(file))
	return found


func _world() -> Node:
	return auto_free((load(WORLD) as PackedScene).instantiate())


func test_the_golden_lamps_multiplier_tag_floats_clear_of_the_card_on_the_spike() -> void:
	# The tag is drawn over everything (no depth test): over the spiked card it hid its form line.
	var world := _world()
	var lamp := world.get_node("GoldenLamp") as Node3D
	var desk := world.get_node("UpgradeDesk") as Node3D
	var tag := lamp.transform * (lamp.get_node("Tag") as Node3D).position
	var spike := desk.transform * (desk.get_node("Spike") as Node3D).position
	# The card (0.36 x 0.2 m) turns on the spike: nothing inside its half diagonal is clear of it.
	assert_float(Vector2(tag.x - spike.x, tag.z - spike.z).length()).is_greater(Vector2(0.18, 0.1).length() + 0.05)


func test_the_mats_steel_corner_caps_sit_on_top_of_the_leather() -> void:
	# The mat is 1 cm of leather; the caps are plates on it (table_mat_caps.py), never flush with it.
	var world := _world()
	for path in ["Table/cabbage_mat", "MiniDrop/TubeDesk/cabbage_mat_tube"]:
		var mesh := (world.get_node(path) as MeshInstance3D).mesh
		assert_float(mesh.get_aabb().end.y).override_failure_message(path + " caps are flush").is_greater(0.012)


func test_the_room_and_the_desk_are_marked_static_for_the_lightmap() -> void:
	var world := _world()
	for path in BAKED:
		var mesh := world.get_node(path) as MeshInstance3D
		assert_int(mesh.gi_mode).override_failure_message(path + " is not Static").is_equal(GeometryInstance3D.GI_MODE_STATIC)


func test_every_mesh_baked_into_a_lightmap_has_a_lightmap_uv() -> void:
	var scenes: Array[String] = []
	for dir in SCENE_DIRS:
		scenes.append_array(scenes_in(dir))
	assert_array(scenes).contains([WORLD, "res://entities/cabbage/cabbage.tscn"])
	for path in scenes:
		var scene: Node = auto_free((load(path) as PackedScene).instantiate())
		for node in scene.find_children("*", "MeshInstance3D", true, false) + [scene]:
			var mesh := node as MeshInstance3D
			if mesh == null or mesh.gi_mode != GeometryInstance3D.GI_MODE_STATIC:
				continue
			assert_bool(has_lightmap_uv(mesh.mesh)).override_failure_message(
					"%s: %s is gi_mode Static without a lightmap UV2 (moving things: gi_mode Disabled)" % [path, scene.get_path_to(mesh)]).is_true()


func test_everything_that_moves_or_is_spawned_stays_out_of_the_bake() -> void:
	var world := _world()
	for path: String in ["Coins", "Associate", "TallyMachine", "CabbageFeeder/Model", "QaBay", "GoldenLamp", "ChuteLever"]:
		var node := world.get_node(path)
		for mesh: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false) + ([node] if node is GeometryInstance3D else []):
			if mesh is MeshInstance3D or mesh is MultiMeshInstance3D:
				assert_int(mesh.gi_mode).override_failure_message(str(world.get_path_to(mesh)) + " is baked").is_equal(GeometryInstance3D.GI_MODE_DISABLED)
	for path: String in ["res://entities/cabbage/cabbage.tscn", "res://entities/hand/hand_model.tscn"]:
		var scene: Node = auto_free((load(path) as PackedScene).instantiate())
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			assert_int(mesh.gi_mode).override_failure_message(path + " is baked").is_equal(GeometryInstance3D.GI_MODE_DISABLED)


func test_the_desk_lamp_stays_real_time_so_moving_things_cast_shadows() -> void:
	var world := _world()
	var lamp := world.get_node("DeskLamp") as Light3D
	assert_int(lamp.light_bake_mode).is_equal(Light3D.BAKE_DYNAMIC)
	assert_bool(lamp.shadow_enabled).is_true()


func test_only_the_three_room_lights_feed_the_bake() -> void:
	var world := _world()
	for light: Light3D in world.find_children("*", "Light3D", true, false):
		var path := str(world.get_path_to(light))
		var expected := Light3D.BAKE_DYNAMIC if WORLD_LIGHTS.has(path) else Light3D.BAKE_DISABLED
		assert_int(light.light_bake_mode).override_failure_message(path + " has the wrong bake mode").is_equal(expected)


func test_a_cabbage_cannot_reach_the_telephone_corner() -> void:
	var world: Node = auto_free(preload("res://tests/worlds/full_world.gd").instance())  # The field line is full-game.
	var area := world.get_node("PlayArea") as StaticBody3D
	var corner := world.get_node("PlayArea/PhoneCorner") as CollisionShape3D
	var cabbage := (load("res://entities/cabbage/cabbage.tscn") as PackedScene).instantiate() as RigidBody3D
	auto_free(cabbage)
	# Cabbages collide with it; the hand's pick ray skips the PlayArea layer, so the phone stays clickable.
	assert_int(area.collision_layer & cabbage.collision_mask).is_not_zero()
	assert_int(area.collision_layer & Hand.PLAY_AREA_LAYER).is_not_zero()
	var size := (corner.shape as BoxShape3D).size
	var box := AABB(corner.position - size / 2.0, size)
	for path: String in ["FieldLine", "SupplyConsole"]:
		var at := (world.get_node(path) as Node3D).position + Vector3.UP * 0.05
		assert_bool(box.has_point(at)).override_failure_message(path + " is not covered").is_true()
	# It reaches the desk top, the ceiling and past the bottom screen bar, so nothing rests on or beside it.
	assert_float(box.position.y).is_less_equal(0.76)
	assert_float(box.end.y).is_greater_equal(2.2)
	assert_float(box.end.z).is_greater(1.22)
	# The mat in front of it, the chute lever and the ramp stay free.
	for path: String in ["ChuteLever", "CabbageFeeder"]:
		var at := (world.get_node(path) as Node3D).position
		assert_bool(box.has_point(Vector3(at.x, 0.9, at.z))).override_failure_message(path + " is blocked").is_false()
	assert_bool(box.has_point(Vector3(1.0, 0.9, 0.6))).is_false()


func test_the_ledger_book_and_files_folder_stay_on_the_desk_after_the_universe_opens() -> void:
	var kept := SaveManager.save
	SaveManager.save = (load("res://ressources/save/chapter_starts/4c_the_universe.tres") as SaveGame).duplicate(true)
	assert_bool(SaveManager.save.rocket_launched and SaveManager.save.survey_tier >= 2).is_true()  # Past the UNIVERSE turn.
	Profile.clear()
	Profile.file(PackedStringArray(["units_10"]))
	var ledger: CanvasLayer = auto_free(load("res://entities/ledger/ledger.tscn").instantiate())
	add_child(ledger)
	var memo: CanvasLayer = auto_free(load("res://entities/milestone/milestone_memo.tscn").instantiate())
	add_child(memo)
	await await_millis(1200)
	assert_bool((ledger.get_node("Binder") as Node3D).visible).is_true()
	assert_bool((ledger.get_node("Binder/Hit/Interactable") as Interactable).enabled).is_true()
	assert_bool((memo.get_node("Folder") as Node3D).visible).is_true()
	assert_bool((memo.get_node("Folder/Hit/Interactable") as Interactable).enabled).is_true()
	# And the world puts nothing in their place.
	var world := _world()
	assert_object(world.get_node_or_null("ArchiveDrawer")).is_null()
	assert_object(world.get_node_or_null("Ledger/Binder")).is_not_null()
	assert_object(world.get_node_or_null("MilestoneMemo/Folder")).is_not_null()
	Profile.clear()
	SaveManager.save = kept


func test_every_coin_dropping_into_the_tally_cues_its_glint() -> void:
	var world := _world()
	var glint := world.get_node("TallyMachine/Intake/Glint") as ParticleCue
	assert_bool(world.get_node("Coins").is_connected("deposited", glint.cue)).is_true()


func test_coins_dropping_into_the_tally_stay_soft_and_a_stream_of_them_never_stacks_up() -> void:
	var deposit := _world().get_node("Coins/Deposit") as SoundCue
	assert_float(deposit.volume_db).is_less_equal(-12.0)
	assert_float(deposit.min_interval).is_greater_equal(0.05)
	assert_int(deposit.max_instances).is_less_equal(2)
	assert_int(deposit.max_polyphony).is_less_equal(2)
