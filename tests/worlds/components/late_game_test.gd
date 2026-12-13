extends GdUnitTestSuite

const WORLD := "res://worlds/MainStoryWorld.tscn"
const FullWorld := preload("res://tests/worlds/full_world.gd")
const WarSheet := preload("res://entities/map_table/war_sheet.gd")
## Every node the later chapters bring, by its path in the world.
const LATE: Array[String] = ["FarmTv", "MapTable", "FieldLine", "FieldExchange", "Telescope", "FinalDirective",
		"LateShaderWarmup", "Camera3D/CabbageGun", "Greening", "BossCard", "EndCard", "Ending"]

var _demo_was: bool


func before_test() -> void:
	_demo_was = ProjectSettings.get_setting("game/demo", false)


func after_test() -> void:
	ProjectSettings.set_setting("game/demo", _demo_was)


func _world() -> Node3D:
	return auto_free((load(WORLD) as PackedScene).instantiate())


func test_the_world_scene_holds_none_of_the_later_chapters() -> void:
	var world := _world()
	for path in LATE:
		assert_bool(world.has_node(path)).override_failure_message(path).is_false()
	assert_bool(FileAccess.get_file_as_string(WORLD).contains("res://entities/")).is_true()
	for folder in ["farm_tv", "map_table", "telescope", "ending", "cabbage_gun", "field_line"]:
		assert_bool(FileAccess.get_file_as_string(WORLD).contains("res://entities/%s/" % folder)).override_failure_message(folder).is_false()


func test_the_demo_world_places_none_of_the_later_chapters() -> void:
	ProjectSettings.set_setting("game/demo", true)
	var world := _world()
	assert_bool((world.get_node("LateGame") as LateGame).place()).is_false()
	for path in LATE:
		assert_bool(world.has_node(path)).override_failure_message(path).is_false()


func test_a_late_file_that_is_not_there_is_none_and_the_demo_asks_for_none() -> void:
	assert_object(LateGame.rules("res://full/not_shipped.tscn")).is_null()
	assert_object(LateGame.rules(LateGame.SCENE)).is_not_null()
	ProjectSettings.set_setting("game/demo", true)
	assert_object(LateGame.rules(LateGame.SCENE)).is_null()
	assert_object(LateGame.rules(LateGame.SURVEY_GATE)).is_null()


func test_the_full_world_places_the_later_chapters_where_the_world_scene_once_held_them() -> void:
	var world: Node3D = auto_free(FullWorld.instance())
	for path in LATE:
		assert_bool(world.has_node(path)).override_failure_message(path).is_true()
	var order: Array[String] = []
	for node in world.get_children():
		order.append(str(node.name))
	var at := order.find("LateGame")
	assert_array(order.slice(at - 1, at + 8)).is_equal(["ChuteLever", "LateGame", "FarmTv", "MapTable", "FieldLine",
			"FieldExchange", "Telescope", "FinalDirective", "LateShaderWarmup"])
	assert_array(order.slice(order.size() - 4)).is_equal(["Greening", "BossCard", "EndCard", "Ending"])
	assert_that((world.get_node("Telescope") as Node3D).transform.origin).is_equal(Vector3(0.45, 1.07, -0.905))
	assert_that((world.get_node("FieldLine") as Node3D).transform.origin).is_equal(Vector3(1.4, 0.772, 1))
	assert_that((world.get_node("FinalDirective") as Node3D).transform.origin).is_equal(Vector3(1.1, 0.5, -1.65))
	for node in world.find_children("*", "", true, false):
		if world.is_ancestor_of(node) and node.owner != null:
			assert_bool(node.owner == world or world.is_ancestor_of(node.owner)).override_failure_message(str(world.get_path_to(node))).is_true()
	assert_object(world.get_node("FarmTv").owner).is_same(world)
	assert_object(world.get_node("Telescope/Convertible").owner).is_same(world)


func test_the_full_world_wires_the_later_chapters_to_each_other_and_to_the_desk() -> void:
	var world: Node3D = auto_free(FullWorld.instance())
	var telescope := world.get_node("Telescope")
	var ending := world.get_node("Ending") as Ending
	assert_object(ending.gun).is_same(world.get_node("Camera3D/CabbageGun"))
	assert_object(ending.cards).is_same(world.get_node("BossCard"))
	assert_object(ending.end_card).is_same(world.get_node("EndCard"))
	assert_object(ending.greening).is_same(world.get_node("Greening"))
	assert_object(ending.farm_tv).is_same(world.get_node("FarmTv"))
	assert_object(ending.map_table).is_same(world.get_node("MapTable"))
	assert_object(ending.telescope).is_same(telescope)
	assert_object(ending.radio).is_same(world.get_node("Radio"))
	assert_object(ending.ambience).is_same(world.get_node("Ambience"))
	assert_object(ending.files_folder).is_same(world.get_node("MilestoneMemo/Folder"))
	var tv := world.get_node("FarmTv") as FarmTv
	assert_object(tv.map).is_same(world.get_node("MapTable"))
	assert_object(tv.telescope).is_same(telescope)
	var map := world.get_node("MapTable") as MapTable
	assert_object(map.farm_tv).is_same(tv)
	assert_object(map.telescope).is_same(telescope)
	var exchange := world.get_node("FieldExchange")
	assert_object(exchange.get(&"line")).is_same(world.get_node("FieldLine"))
	assert_object(exchange.get(&"map")).is_same(map)
	var directive := world.get_node("FinalDirective") as FinalDirective
	assert_object(directive.telescope).is_same(telescope)
	assert_object(directive.environment).is_same(world.get_node("WorldEnvironment"))
	assert_object(world.get_node("MilestoneMemo").get(&"telescope")).is_same(telescope)
	assert_object((world.get_node("BossReport") as BossReport).telescope).is_same(telescope)


func test_placing_twice_places_once() -> void:
	var world: Node3D = auto_free(FullWorld.instance())
	var count := world.get_child_count()
	assert_bool((world.get_node("LateGame") as LateGame).place()).is_true()
	assert_int(world.get_child_count()).is_equal(count)


func test_a_late_node_that_frees_itself_on_entering_the_world_leaves_the_rest_placed_and_owned() -> void:
	# The launch site swaps its rocket placeholder for the rocket in its _ready, as the world places it.
	var kept := SaveManager.save
	SaveManager.save = (load("res://ressources/save/chapter_starts/2_the_farm.tres") as SaveGame).duplicate(true)
	ProjectSettings.set_setting("game/demo", false)
	var world: Node3D = auto_free((load(WORLD) as PackedScene).instantiate())
	add_child(world)  # Placed on the world's ready, in the tree.
	var site := world.get_node("Telescope").find_children("RocketSite", "", true, false)
	assert_int(site.size()).is_equal(1)
	assert_object(site[0].get_node_or_null("Rocket") as InstancePlaceholder).is_null()
	for path in LATE:
		assert_object(world.get_node(path).owner).override_failure_message(path).is_same(world)
	# The nodes inside the scenes it instances stay their own scene's (their %names keep working).
	var scope := world.get_node("Telescope")
	var inner := scope.find_children("*", "", false, true).filter(func(n: Node) -> bool: return n.owner != world)
	assert_array(inner).is_not_empty()
	for node: Node in inner:
		assert_object(node.owner).override_failure_message(str(scope.get_path_to(node))).is_same(scope)
	world.queue_free()
	await get_tree().process_frame
	SaveManager.save = kept


func test_the_camera_away_and_the_war_flags_are_the_late_scripts_own() -> void:
	FarmTv.away = true
	assert_bool(LateGame.away).is_true()
	LateGame.away = false
	assert_bool(FarmTv.away).is_false()
	WarSheet.at_war = true
	assert_bool(LateGame.at_war).is_true()
	WarSheet.at_war = false
	assert_bool(LateGame.at_war).is_false()


func test_without_the_later_chapters_chapter_1_sees_no_survey_count_no_farm_and_no_war_research() -> void:
	ProjectSettings.set_setting("game/demo", true)
	var save := SaveGame.new()
	var card := {id = "x", planets = 5}
	assert_str(LateGame.gate_unit(card)).is_equal("")
	assert_bool(LateGame.gate_met(card, save)).is_true()
	assert_str(LateGame.gate_text(card, save)).is_equal("")
	assert_dict(LateGame.gate_line(card, save)).is_empty()
	assert_object(LateGame.gate_box(true)).is_null()
	save.stamped.append(SaveGame.DESK_CARD)
	save.farm_seeds = 3
	assert_bool(LateGame.farm_feeds(save)).is_false()
	assert_int(Manager.harvests(save, 60.0)).is_equal(0)
	UpgradeDesk.migrate(save)  # A chapter-1 save loads without the war's or the farm's rules.
	assert_bool(UpgradeDesk.share_reached(UpgradeDesk.card_data("tube_lever"), save)).is_true()


func test_with_the_later_chapters_the_desk_asks_their_rules() -> void:
	var save := SaveGame.new()
	var card := {id = "x", planets = 5}
	assert_str(LateGame.gate_unit(card)).is_equal("planets")
	assert_bool(LateGame.gate_met(card, save)).is_false()
	assert_str(LateGame.gate_text(card, save)).is_equal(SurveyGate.text(card, save))
	assert_dict(LateGame.gate_line(card, save)).is_equal(SurveyGate.line(card, save))
	assert_object(LateGame.gate_box(true)).is_same(SurveyGate.BOX_ON)
	save.stamped.append(SaveGame.DESK_CARD)
	save.farm_seeds = 3
	assert_bool(LateGame.farm_feeds(save)).is_equal(FarmScreen.feeds(save))


func test_the_late_scripts_name_their_card_ids_and_units_from_the_desk() -> void:
	assert_str(Telescope.CARD).is_equal(UpgradeDesk.TELESCOPE_CARD)
	assert_str(Survey.CARD_DRONE).is_equal(UpgradeDesk.DRONE_CARD)
	assert_array(FarmRegister.GATES).is_equal(UpgradeDesk.FARM_GATES)
	assert_str(FarmRegister.WAR_CARD).is_equal(UpgradeDesk.WAR_CARD)
	assert_str(FarmRegister.BRIBE).is_equal(UpgradeDesk.BRIBE_CARD)
	assert_str(FarmRegister.RECOVER).is_equal(UpgradeDesk.RECOVER_CARD)
	assert_str(FarmScreen.PLANT_PERMIT).is_equal(UpgradeDesk.PLANT_PERMIT)
	assert_array(WarRules.UNITS).is_equal(UpgradeDesk.ARMY_UNITS)
	for id in [UpgradeDesk.DRONE_CARD, UpgradeDesk.WAR_CARD, UpgradeDesk.BRIBE_CARD, UpgradeDesk.RECOVER_CARD]:
		assert_bool(UpgradeDesk.card_data(id).is_empty()).override_failure_message(id).is_false()
