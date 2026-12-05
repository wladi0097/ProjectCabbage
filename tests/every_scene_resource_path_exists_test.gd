extends GdUnitTestSuite
## A moved or deleted file leaves its scenes pointing at nothing: the editor falls back on the uid,
## an export may not, and the node quietly loses its mesh, sound or script.

const SOUND := preload("res://tests/every_sound_follows_a_volume_slider_test.gd")
const LOCK := preload("res://tests/gdmaim_lock_test.gd")


func test_every_file_a_scene_or_resource_points_at_exists() -> void:
	var ext := RegEx.create_from_string(r'\[ext_resource [^\]]*path="([^"]+)"')
	var files: Array[String] = []
	for dir: String in LOCK.SOURCE_DIRS + ["res://assets"]:
		SOUND.collect_files(dir, ".tscn", files)
		SOUND.collect_files(dir, ".tres", files)
	assert_int(files.size()).is_greater(100)
	var missing: Array[String] = []
	for path in files:
		for m in ext.search_all(FileAccess.get_file_as_string(path)):
			if not ResourceLoader.exists(m.get_string(1)) and not FileAccess.file_exists(m.get_string(1)):
				missing.append("%s -> %s" % [path, m.get_string(1)])
	assert_array(missing).is_empty()
