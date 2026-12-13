extends GdUnitTestSuite

const SaveManagerScript := preload("res://globalScripts/save_manager.gd")

var _player_save: SaveGame


func before_test() -> void:
	_player_save = SaveManager.save
	SaveManager.save = SaveGame.new()


func after_test() -> void:
	SaveManager.save = _player_save


func test_a_test_run_never_writes_the_players_save() -> void:
	assert_bool(SaveManagerScript.writes_allowed()).is_false()


func test_saves_live_in_appdata_projectcabbage_not_under_godot() -> void:
	assert_str(OS.get_user_data_dir().replace("\\", "/")) \
			.is_equal(OS.get_data_dir().replace("\\", "/").path_join("ProjectCabbage"))


func test_a_save_from_the_old_godot_folder_is_copied_over_once_and_never_over_a_newer_one() -> void:
	var old := OS.get_user_data_dir().path_join("adopt_test_old")
	var new := OS.get_user_data_dir().path_join("adopt_test_new")
	DirAccess.make_dir_recursive_absolute(old)
	DirAccess.make_dir_recursive_absolute(new)
	FileAccess.open(old.path_join("savegame.tres"), FileAccess.WRITE).store_string("old save")
	FileAccess.open(old.path_join("settings.tres"), FileAccess.WRITE).store_string("old settings")
	FileAccess.open(new.path_join("settings.tres"), FileAccess.WRITE).store_string("new settings")

	SaveManagerScript.adopt_old_files(old, new)

	assert_str(FileAccess.get_file_as_string(new.path_join("savegame.tres"))).is_equal("old save")
	assert_str(FileAccess.get_file_as_string(new.path_join("settings.tres"))).is_equal("new settings")
	for dir in [old, new]:
		for file in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(file))
		DirAccess.remove_absolute(dir)


func test_the_demo_never_uses_the_full_games_save_or_logs() -> void:
	var full := SaveManagerScript.build_files(false)
	var demo := SaveManagerScript.build_files(true)
	assert_array(Array(full)).contains_exactly(["savegame.tres", "playtest_log.csv", "playtest_log_prev.csv"])
	assert_array(Array(demo)).contains_exactly(["savegame_demo.tres", "playtest_log_demo.csv", "playtest_log_demo_prev.csv"])
	for file in demo:
		assert_array(Array(full)).not_contains([file])


func test_the_running_build_saves_and_reports_its_own_files() -> void:
	var files := SaveManagerScript.build_files(SaveManagerScript.Demo.active())
	assert_array(Array(SaveManager.report_files)).is_equal(Array(files))
	assert_str(SaveManager.save_path).is_equal("user://" + files[0])
	assert_str(SaveManager.log_path).is_equal("user://" + files[1])
	assert_str(SaveManager.log_prev_path).is_equal("user://" + files[2])


func test_transfer_file_carries_on_with_the_demos_save_rotates_the_full_log_and_never_changes_the_demo_files() -> void:
	var dir := _adopt_dir()
	_save_at(dir.path_join("savegame_demo.tres"), 3)
	_write(dir.path_join("playtest_log_demo.csv"), "demo log")
	var flagged := _save_at(dir.path_join("savegame.tres"), 0)
	flagged.demo_transfer = true
	_write(dir.path_join("playtest_log.csv"), "new full log")
	var demo_before := FileAccess.get_file_as_bytes(dir.path_join("savegame_demo.tres"))

	assert_bool(SaveManagerScript.adopt_demo_files(dir)).is_true()

	var loaded := SaveManagerScript.load_file(dir.path_join("savegame.tres"))
	assert_int(loaded.sold).is_equal(3)
	assert_array(BossReport.due(loaded)).not_contains(["transfer"])
	assert_str(FileAccess.get_file_as_string(dir.path_join("playtest_log.csv"))).is_equal("demo log")
	assert_str(FileAccess.get_file_as_string(dir.path_join("playtest_log_prev.csv"))).is_equal("new full log")
	assert_array(Array(FileAccess.get_file_as_bytes(dir.path_join("savegame_demo.tres")))).is_equal(Array(demo_before))
	assert_str(FileAccess.get_file_as_string(dir.path_join("playtest_log_demo.csv"))).is_equal("demo log")
	_remove_dir(dir)


func test_a_new_full_game_asks_about_the_transfer_only_when_a_demo_save_is_there_and_the_demo_never_asks() -> void:
	var dir := _adopt_dir()
	assert_bool(SaveManagerScript.demo_transfer_offered(dir, false)).is_false()
	FileAccess.open(dir.path_join("savegame.tres"), FileAccess.WRITE).store_string("full save")
	FileAccess.open(dir.path_join("playtest_log_demo.csv"), FileAccess.WRITE).store_string("demo log")
	assert_bool(SaveManagerScript.demo_transfer_offered(dir, false)).override_failure_message("a log is no save").is_false()
	FileAccess.open(dir.path_join("savegame_demo_farm.tres"), FileAccess.WRITE).store_string("farm stamped")
	assert_bool(SaveManagerScript.demo_transfer_offered(dir, false)).is_true()
	DirAccess.remove_absolute(dir.path_join("savegame_demo_farm.tres"))
	FileAccess.open(dir.path_join("savegame_demo.tres"), FileAccess.WRITE).store_string("demo save")
	assert_bool(SaveManagerScript.demo_transfer_offered(dir, false)).is_true()
	assert_bool(SaveManagerScript.demo_transfer_offered(dir, true)).is_false()
	_remove_dir(dir)


func test_an_older_full_save_beside_a_demo_save_is_never_asked_about_the_transfer() -> void:
	var dir := _adopt_dir()
	_save_at(dir.path_join("savegame_demo.tres"), 3)
	_save_at(dir.path_join("savegame.tres"), 50)
	assert_str(FileAccess.get_file_as_string(dir.path_join("savegame.tres"))).not_contains("demo_transfer")
	var older := SaveManagerScript.load_file(dir.path_join("savegame.tres"))
	assert_bool(SaveManagerScript.transfer_asked(older, dir, false)).is_false()
	assert_bool(SaveManagerScript.transfer_asked(null, dir, false)).override_failure_message("only a new save is flagged").is_true()
	_remove_dir(dir)


func test_a_flagged_save_whose_demo_save_has_vanished_starts_a_plain_new_game_and_never_asks_again() -> void:
	var dir := _adopt_dir()
	var flagged := _save_at(dir.path_join("savegame.tres"), 0)
	flagged.demo_transfer = true
	_write(dir.path_join("playtest_log.csv"), "new full log")
	assert_bool(SaveManagerScript.transfer_asked(flagged, dir, false)).override_failure_message("a cloud save on a PC without the demo").is_false()
	assert_bool(SaveManagerScript.adopt_demo_files(dir)).override_failure_message("TRANSFER FILE with the demo gone").is_false()
	_write(dir.path_join("savegame_demo.tres"), "not a save")
	assert_bool(SaveManagerScript.transfer_asked(null, dir, false)).is_true()
	assert_bool(SaveManagerScript.adopt_demo_files(dir)).override_failure_message("a demo save that does not load").is_false()
	assert_array(Array(DirAccess.get_files_at(dir))).contains_exactly_in_any_order(["savegame.tres", "playtest_log.csv", "savegame_demo.tres"])
	assert_str(FileAccess.get_file_as_string(dir.path_join("savegame_demo.tres"))).is_equal("not a save")
	assert_int(SaveManagerScript.load_file(dir.path_join("savegame.tres")).sold).is_equal(0)
	_remove_dir(dir)


func test_without_a_demo_save_the_full_game_adopts_nothing() -> void:
	var dir := _adopt_dir()
	FileAccess.open(dir.path_join("playtest_log_demo.csv"), FileAccess.WRITE).store_string("demo log")
	assert_bool(SaveManagerScript.adopt_demo_files(dir)).is_false()
	assert_array(Array(DirAccess.get_files_at(dir))).contains_exactly(["playtest_log_demo.csv"])
	_remove_dir(dir)


func test_the_farm_snapshot_is_written_once_at_the_farm_stamp_and_later_play_never_reaches_it() -> void:
	var dir := _adopt_dir()
	var save := SaveManager.save
	save.stamped.append("family_farm")
	save.coins = 120
	FileAccess.open(dir.path_join("playtest_log_demo.csv"), FileAccess.WRITE).store_string("log to the farm")
	assert_int(SaveManager.snapshot_farm(dir)).is_equal(OK)
	# LITTLE MORE, PLEASE: more play, written to the demo save only.
	save.stamped.append("projector_node")
	save.coins = 900
	assert_int(SaveManagerScript.write_resource(save, dir.path_join("savegame_demo.tres"))).is_equal(OK)
	FileAccess.open(dir.path_join("playtest_log_demo.csv"), FileAccess.WRITE).store_string("log with more")
	assert_int(SaveManager.snapshot_farm(dir)).is_equal(ERR_ALREADY_EXISTS)

	var farm := ResourceLoader.load(dir.path_join("savegame_demo_farm.tres"), "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	assert_array(Array(farm.stamped)).contains_exactly(["family_farm"])
	assert_int(farm.coins).is_equal(120)
	var demo := ResourceLoader.load(dir.path_join("savegame_demo.tres"), "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	assert_int(demo.coins).is_equal(900)
	assert_str(FileAccess.get_file_as_string(dir.path_join("playtest_log_demo_farm.csv"))).is_equal("log to the farm")
	_remove_dir(dir)


func test_the_full_game_takes_over_the_farm_snapshot_never_the_play_after_it() -> void:
	var dir := _adopt_dir()
	_save_at(dir.path_join("savegame_demo.tres"), 900)
	_write(dir.path_join("playtest_log_demo.csv"), "demo log played on")
	_save_at(dir.path_join("savegame_demo_farm.tres"), 120)
	_write(dir.path_join("playtest_log_demo_farm.csv"), "log to the farm")

	assert_bool(SaveManagerScript.adopt_demo_files(dir)).is_true()

	assert_int(SaveManagerScript.load_file(dir.path_join("savegame.tres")).sold).is_equal(120)
	assert_str(FileAccess.get_file_as_string(dir.path_join("playtest_log.csv"))).is_equal("log to the farm")
	assert_str(FileAccess.get_file_as_string(dir.path_join("playtest_log_demo.csv"))).is_equal("demo log played on")
	_remove_dir(dir)


func test_a_new_demo_game_clears_the_old_runs_farm_snapshot() -> void:
	var dir := _adopt_dir()
	for file in SaveManagerScript.DEMO_FARM_FILES:
		FileAccess.open(dir.path_join(file), FileAccess.WRITE).store_string("old run")
	FileAccess.open(dir.path_join("savegame_demo.tres"), FileAccess.WRITE).store_string("demo save")
	SaveManagerScript.clear_farm_snapshot(dir)
	assert_array(Array(DirAccess.get_files_at(dir))).contains_exactly(["savegame_demo.tres"])
	_remove_dir(dir)


func test_stamping_the_farm_in_the_demo_brings_the_end_paper_back_after_little_more() -> void:
	ProjectSettings.set_setting("game/demo", true)
	SaveManagerScript.Demo.extra = true
	SaveManager.save.stamped.append("family_farm")
	SaveManager.log_event("card", "family_farm", 1600, "coins")
	var over := SaveManagerScript.Demo.over(SaveManager.save)
	ProjectSettings.set_setting("game/demo", false)
	assert_bool(SaveManagerScript.Demo.extra).is_false()
	assert_bool(over).is_true()


func _adopt_dir() -> String:
	var dir := OS.get_user_data_dir().path_join("adopt_demo_test")
	if DirAccess.dir_exists_absolute(dir):
		_remove_dir(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


## A save with `sold` cabbages (to tell saves apart) written to `path`, returned.
func _save_at(path: String, sold: int) -> SaveGame:
	var save := SaveGame.new()
	save.sold = sold
	assert_int(SaveManagerScript.write_resource(save, path)).is_equal(OK)
	return save


func _write(path: String, text: String) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_string(text)


func _remove_dir(dir: String) -> void:
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


func test_play_time_counts_whole_seconds_on_top_of_the_saved_time() -> void:
	assert_int(SaveManagerScript.played_seconds(100, 5000, 5000)).is_equal(100)
	assert_int(SaveManagerScript.played_seconds(100, 5000, 7999)).is_equal(102)
	assert_int(SaveManagerScript.played_seconds(100, 5000, 8000)).is_equal(103)


func test_time_away_is_zero_for_a_save_never_played_or_a_clock_set_back() -> void:
	assert_int(SaveManagerScript.away_seconds(0, 1_700_000_000)).is_equal(0)
	assert_int(SaveManagerScript.away_seconds(1_700_000_100, 1_700_000_000)).is_equal(0)
	assert_int(SaveManagerScript.away_seconds(1_700_000_000, 1_700_003_600)).is_equal(3600)


func test_the_master_bus_mutes_when_muted_or_unfocused_with_mute_on_focus_exit() -> void:
	assert_bool(SaveManagerScript.master_bus_muted(true, false, false)).is_false()
	assert_bool(SaveManagerScript.master_bus_muted(true, true, false)).is_false()
	assert_bool(SaveManagerScript.master_bus_muted(false, false, false)).is_false()
	assert_bool(SaveManagerScript.master_bus_muted(false, true, false)).is_true()
	assert_bool(SaveManagerScript.master_bus_muted(true, false, true)).is_true()


func test_a_new_save_carries_this_builds_version_and_needs_no_migration() -> void:
	var fresh: SaveGame = SaveManager._new_save()
	var now := int(Time.get_unix_time_from_system())
	assert_str(fresh.version).is_equal(str(ProjectSettings.get_setting("application/config/version")))
	assert_int(fresh.migration).is_equal(SaveGame.MIGRATION)
	assert_int(fresh.created).is_between(now - 5, now)


func test_a_logged_purchase_lands_in_the_save_at_the_current_play_time() -> void:
	SaveManager.save.play_seconds = 500
	SaveManager.save.coins = 30
	SaveManager.log_event("card", "radio", 6, "coins")
	var entry: Dictionary = SaveManager.save.playtest_log.back()
	assert_int(SaveManager.save.playtest_log.size()).is_equal(1)
	assert_str(entry.kind).is_equal("card")
	assert_str(entry.id).is_equal("radio")
	assert_int(entry.coins).is_equal(30)
	assert_int(entry.t).is_greater_equal(500)


func test_an_autosave_takes_in_the_coins_and_findings_still_on_the_desk_and_leaves_the_save_as_it_was() -> void:
	var save := SaveManager.save
	var asked := []
	var coins := SaveManager.pending_coins
	var findings := SaveManager.pending_findings
	SaveManager.pending_coins = func() -> int:
		asked.append("coins")
		return 15
	SaveManager.pending_findings = func() -> int:
		asked.append("findings")
		return 7
	save.coins = 30
	save.findings = save.findings_limit - 3  # Only 3 of the 7 fit: the file never holds more than the limit.
	SaveManager.autosave()
	SaveManager.pending_coins = coins
	SaveManager.pending_findings = findings
	assert_array(asked).is_equal(["coins", "findings"])
	assert_int(save.coins).is_equal(30)
	assert_int(save.findings).is_equal(save.findings_limit - 3)


const TEMP_DIR := "user://save_manager_test"


func _temp(file: String) -> String:
	DirAccess.make_dir_recursive_absolute(TEMP_DIR)
	return TEMP_DIR.path_join(file)


func _clear_temp() -> void:
	for file in DirAccess.get_files_at(TEMP_DIR):
		DirAccess.remove_absolute(TEMP_DIR.path_join(file))
	DirAccess.remove_absolute(TEMP_DIR)


func test_a_written_save_loads_back_with_its_progress_and_overwrites_the_old_one() -> void:
	var path := _temp("round_trip.tres")
	var save := SaveGame.new()
	save.coins = 1
	assert_int(SaveManagerScript.write_resource(save, path)).is_equal(OK)
	save.coins = 1234
	save.play_seconds = 567
	save.stamped = PackedStringArray(["acceptance_meter"])
	assert_int(SaveManagerScript.write_resource(save, path)).is_equal(OK)
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	var left := DirAccess.get_files_at(TEMP_DIR)
	_clear_temp()
	assert_object(loaded).is_not_null()
	assert_int(loaded.coins).is_equal(1234)
	assert_int(loaded.play_seconds).is_equal(567)
	assert_array(Array(loaded.stamped)).is_equal(["acceptance_meter"])
	assert_array(Array(left)).is_equal(["round_trip.tres"])  # No temp file left behind.


## The shipped 2026-12-12 builds saved to a broken path and nothing said so.
func test_a_save_that_cannot_be_written_reports_its_error_and_keeps_nothing_half_written() -> void:
	assert_int(SaveManagerScript.write_resource(SaveGame.new(), "user://")).is_not_equal(OK)
	assert_int(SaveManagerScript.write_resource(SaveGame.new(), "user://no_such_folder_9f3/save.tres")).is_not_equal(OK)
	assert_bool(DirAccess.dir_exists_absolute("user://no_such_folder_9f3")).is_false()


func test_every_full_minute_of_play_logs_one_minute_row() -> void:
	SaveManager._minute_timer = 0.0
	for k in 5:
		SaveManager._process(25.0)
	var minutes := SaveManager.save.playtest_log.filter(func(e: Dictionary) -> bool: return e.kind == "minute")
	assert_int(minutes.size()).is_equal(2)


## A save from before the log moved out, as that build wrote it: the log inside the save.
func _old_save_text() -> String:
	return '[gd_resource type="Resource" script_class="SaveGame" format=3]\n\n' \
			+ '[ext_resource type="Script" path="res://ressources/save/save_game.gd" id="1"]\n\n' \
			+ '[resource]\nscript = ExtResource("1")\ncoins = 30\nstamped = PackedStringArray("acceptance_meter")\n' \
			+ 'playtest_log = Array[Dictionary]([{"t": 10, "kind": "session", "id": "0", "coins": 0, "marketing": 1.0}, ' \
			+ '{"t": 20, "kind": "card", "id": "acceptance_meter", "price": 40, "currency": "coins", "coins": 5, "marketing": 1.2}])\n'


func test_an_old_saves_in_save_log_moves_to_the_log_file_once_and_the_ledger_still_reads_it() -> void:
	var save_path := _temp("old_save.tres")
	var log_path := _temp("log.csv")
	FileAccess.open(save_path, FileAccess.WRITE).store_string(_old_save_text())
	var old := ResourceLoader.load(save_path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	assert_int(old.playtest_log.size()).is_equal(2)

	assert_bool(SaveManagerScript.adopt_log(old, log_path, true)).is_true()
	# Still in memory for this session: the migration and the ledger read it.
	assert_bool(UpgradeDesk.meter_logged(old.playtest_log)).is_true()
	assert_int(SaveGame.parse_log(FileAccess.get_file_as_string(log_path)).size()).is_equal(2)

	ResourceSaver.save(old, save_path)
	var again := ResourceLoader.load(save_path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame
	assert_bool(SaveManagerScript.adopt_log(again, log_path, true)).is_false()
	assert_int(again.playtest_log.size()).is_equal(2)
	# That build logged no coins_earned: the income chart has no line to draw (insufficient data).
	assert_array(Array(Ledger.rate_points(again.playtest_log, ["coins_earned"], 30, again.coins_earned, 60))).is_empty()
	assert_int(Ledger.requisitions(again).size()).is_equal(1)
	_clear_temp()


func test_writing_the_save_leaves_the_log_file_as_it_was() -> void:
	var log_path := _temp("log.csv")
	var save := SaveGame.new()
	SaveGame.append_log(log_path, save.log_entry(5, "session", "0"))
	var written := FileAccess.get_file_as_string(log_path)
	save.playtest_log.append(save.log_entry(6, "minute"))
	ResourceSaver.save(save, _temp("save.tres"))
	assert_str(FileAccess.get_file_as_string(log_path)).is_equal(written)
	_clear_temp()


func test_a_new_game_moves_the_log_to_prev_and_the_next_entry_starts_a_fresh_one() -> void:
	var log_path := _temp("log.csv")
	var prev := _temp("log_prev.csv")
	var save := SaveGame.new()
	SaveGame.append_log(log_path, save.log_entry(5, "session", "0"))
	FileAccess.open(prev, FileAccess.WRITE).store_string("older\n")
	SaveManagerScript.rotate_log(log_path, prev)
	assert_bool(FileAccess.file_exists(log_path)).is_false()
	assert_int(SaveGame.parse_log(FileAccess.get_file_as_string(prev)).size()).is_equal(1)
	SaveGame.append_log(log_path, save.log_entry(1, "minute"))
	assert_int(SaveGame.parse_log(FileAccess.get_file_as_string(log_path)).size()).is_equal(1)
	_clear_temp()
