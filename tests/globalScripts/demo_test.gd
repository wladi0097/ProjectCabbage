extends GdUnitTestSuite

const Demo := preload("res://globalScripts/demo.gd")
const Events := preload("res://globalScripts/game_events.gd")

var _demo_was: bool


func before_test() -> void:
	_demo_was = ProjectSettings.get_setting("game/demo", false)


func after_test() -> void:
	ProjectSettings.set_setting("game/demo", _demo_was)


func test_the_game_demo_setting_turns_the_demo_on_in_the_editor() -> void:
	ProjectSettings.set_setting("game/demo", true)
	assert_bool(Demo.active()).is_true()
	ProjectSettings.set_setting("game/demo", false)
	assert_bool(Demo.active()).is_false()


func test_the_demo_is_over_once_the_family_farm_is_bought_and_never_in_the_full_game() -> void:
	var save := SaveGame.new()
	ProjectSettings.set_setting("game/demo", true)
	assert_bool(Demo.over(save)).is_false()
	save.stamped.append("family_farm")
	assert_bool(Demo.over(save)).is_true()
	ProjectSettings.set_setting("game/demo", false)
	assert_bool(Demo.over(save)).is_false()


func test_the_demo_has_no_pacing_numbers_of_its_own() -> void:
	var own: Array = (load("res://globalScripts/demo.gd") as Script).get_script_constant_map().keys()
	assert_array(own).is_equal(["FULL_ONLY"])


## Each preset's exclude_filter patterns, by whether the preset is the demo's.
func _excludes() -> Dictionary:
	var presets := ConfigFile.new()
	assert_int(presets.load("res://export_presets.cfg")).is_equal(OK)
	var out := {}
	for section: String in presets.get_sections():
		if not presets.has_section_key(section, "exclude_filter"):
			continue
		var excluded: Array[String] = []
		for pattern in (presets.get_value(section, "exclude_filter") as String).split(","):
			excluded.append(pattern.strip_edges())
		out[section] = {demo = (presets.get_value(section, "custom_features", "") as String).split(",").has("demo"),
				excluded = excluded}
	return out


## Whether the export leaves `path` out for `patterns`, matched as the export does: the file name,
## or the whole path against res:// + the pattern.
static func _left_out(path: String, patterns: Array[String]) -> bool:
	for pattern in patterns:
		if path.get_file().matchn(pattern) or path.matchn("res://" + pattern):
			return true
	return false


static func _project_files(dir: String, out: Array[String]) -> Array[String]:
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with(".") and sub != "addons":
			_project_files(dir.path_join(sub), out)
	for file in DirAccess.get_files_at(dir):
		out.append(dir.path_join(file))
	return out


## The res:// paths `path` loads with it: a scene's or resource's dependencies, a script's preloads.
static func _references(path: String) -> Array[String]:
	var out: Array[String] = []
	if path.get_extension() == "gd":
		var preloads := RegEx.create_from_string('preload\\("(res://[^"]+)"\\)')
		for found in preloads.search_all(FileAccess.get_file_as_string(path)):
			out.append(found.get_string(1))
		return out
	for dependency in ResourceLoader.get_dependencies(path):
		var target := ""
		for part in dependency.split("::"):
			if part.begins_with("res://"):
				target = part
			elif part.begins_with("uid://") and target.is_empty() and ResourceUID.has_id(ResourceUID.text_to_id(part)):
				target = ResourceUID.get_id_path(ResourceUID.text_to_id(part))
		if not target.is_empty():
			out.append(target)
	return out


func test_the_demo_export_leaves_out_every_full_game_file_and_the_full_export_keeps_them() -> void:
	var demos := 0
	var presets := _excludes()
	for section: String in presets:
		var is_demo: bool = presets[section].demo
		demos += 1 if is_demo else 0
		for pattern in Demo.FULL_ONLY:
			var excluded: Array = presets[section].excluded
			assert_bool(excluded.has(pattern)).override_failure_message(section + " " + pattern).is_equal(is_demo)
	assert_int(demos).is_greater(0)


func test_the_demo_leaves_out_the_rocket_the_other_countries_and_the_chapter_starts() -> void:
	for path: String in ["res://entities/rocket/rocket_site.tscn", "res://assets/textures/rocket_skin/rocket_skin_albedo.png",
			"res://entities/map_table/countries/veldmark.tscn", "res://assets/sprites/maps/countries/endmark.svg",
			"res://entities/war/maps/K-6.tscn",
			"res://ressources/save/chapter_starts/5_the_office.tres"]:
		assert_bool(FileAccess.file_exists(path) or ResourceLoader.exists(path)).override_failure_message(path).is_true()
		assert_bool(_left_out(path, Demo.FULL_ONLY)).override_failure_message(path).is_true()
	for path: String in ["res://entities/map_table/countries/kohlmark.tscn", "res://worlds/MainStoryWorld.tscn",
			"res://entities/rocket/rocket_site.gd", "res://entities/war/maps/test_map.tscn",
			"res://entities/war/soldiers/courier.tscn"]:
		assert_bool(_left_out(path, Demo.FULL_ONLY)).override_failure_message(path).is_false()


func test_nothing_the_demo_ships_loads_a_file_the_demo_leaves_out() -> void:
	var demo_excluded: Array[String] = []
	var presets := _excludes()
	for section: String in presets:
		if presets[section].demo:
			demo_excluded.assign(presets[section].excluded)
	assert_array(demo_excluded).is_not_empty()
	var broken: Array[String] = []
	for path in _project_files("res://", []):
		if _left_out(path, demo_excluded) or not path.get_extension() in ["tscn", "tres", "res", "scn", "blend", "glb", "gd"]:
			continue
		for target in _references(path):
			if _left_out(target, demo_excluded):
				broken.append(path + " -> " + target)
	assert_array(broken).is_empty()
