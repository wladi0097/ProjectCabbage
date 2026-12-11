extends GdUnitTestSuite

const Achievements := preload("res://globalScripts/steam_achievements.gd")
const Memo := preload("res://entities/milestone/milestone_memo.gd")


func test_a_memos_steam_api_name_is_its_id_upper_cased() -> void:
	assert_str(Achievements.api_name("units_25")).is_equal("UNITS_25")


func test_every_memo_has_its_own_valid_steam_api_name() -> void:
	var valid := RegEx.create_from_string("^[A-Z0-9_]+$")
	var names := {}
	for memo: Dictionary in Memo.MEMOS:
		var api := Achievements.api_name(memo.id)
		assert_object(valid.search(api)).override_failure_message(api).is_not_null()
		assert_bool(names.has(api)).override_failure_message(api).is_false()
		names[api] = true


## Stands in for GodotSteam's singleton: records what reached it.
class FakeSteam:
	extends RefCounted
	var achieved: Array[String] = []
	var stores := 0

	func setAchievement(achievement_name: String) -> bool:
		achieved.append(achievement_name)
		return true

	func storeStats() -> bool:
		stores += 1
		return true


func after_test() -> void:
	Profile.clear()
	ProjectSettings.set_setting("game/demo", false)


func test_the_full_game_starts_steam_as_its_own_app_and_the_demo_leaves_it_to_steam() -> void:
	assert_int(Achievements.app_id(false)).is_equal(5613070)
	assert_int(Achievements.app_id(true)).is_equal(0)


func test_only_an_exported_build_reaches_steam() -> void:
	assert_bool(Achievements.reaches_steam(false, false, true)).is_true()


func test_the_editor_never_reaches_steam_even_with_steam_running() -> void:
	assert_bool(Achievements.reaches_steam(false, true, true)).is_false()
	assert_bool(Achievements.reaches_steam(true, false, true)).is_false()
	assert_bool(Achievements.reaches_steam(false, false, false)).is_false()


func test_the_game_runs_without_steam() -> void:
	# Tests run headless, so the autoload never starts Steam, whether or not the extension is loaded.
	assert_object(SteamAchievements.steam).is_null()
	SteamAchievements.unlock("units_25")
	SteamAchievements.sync(PackedStringArray(["units_25", "units_100"]))
	var fresh: Node = auto_free(Achievements.new())
	fresh.unlock("units_25")
	assert_object(fresh.steam).is_null()


func test_filed_memos_sync_to_steam_on_startup() -> void:
	Profile.clear()
	Profile.file(PackedStringArray(["units_1000", "units_100"]))
	var achievements: Node = auto_free(Achievements.new())
	var fake := FakeSteam.new()
	achievements.start(fake)
	assert_array(fake.achieved).is_equal(["UNITS_1000", "UNITS_100"])
	assert_int(fake.stores).is_equal(1)


func test_an_unlock_stores_the_stats() -> void:
	Profile.clear()
	var achievements: Node = auto_free(Achievements.new())
	var fake := FakeSteam.new()
	achievements.start(fake)
	achievements.unlock("units_1000")
	assert_array(fake.achieved).is_equal(["UNITS_1000"])
	assert_int(fake.stores).is_equal(1)


func test_steam_only_gets_the_achievements_this_build_has() -> void:
	Profile.clear()
	Profile.file(PackedStringArray(["units_1000", "demo_complete", "chapter_2"]))
	var achievements: Node = auto_free(Achievements.new())
	var fake := FakeSteam.new()
	achievements.start(fake)
	assert_array(fake.achieved).is_equal(["UNITS_1000", "CHAPTER_2"])
	ProjectSettings.set_setting("game/demo", true)
	fake.achieved.clear()
	achievements.sync(Profile.filed())
	ProjectSettings.set_setting("game/demo", false)
	assert_array(fake.achieved).is_equal(["UNITS_1000", "DEMO_COMPLETE"])


const OFF_STEAM := ["units_10", "units_25", "units_250", "units_2500", "coins_10000", "catches_50", "harvest_1"]


func test_the_seven_small_memos_are_never_sent_to_steam() -> void:
	Profile.clear()
	Profile.file(PackedStringArray(OFF_STEAM + ["units_100"]))
	var achievements: Node = auto_free(Achievements.new())
	var fake := FakeSteam.new()
	achievements.start(fake)
	assert_array(fake.achieved).is_equal(["UNITS_100"])
	achievements.unlock("units_25")
	assert_array(fake.achieved).is_equal(["UNITS_100"])
	assert_int(fake.stores).is_equal(1)
	for id: String in OFF_STEAM:
		assert_bool(Achievements.is_steam(Memo.memo(id))).override_failure_message(id).is_false()


func _steam_count() -> int:
	return Memo.memos().filter(func(m: Dictionary) -> bool: return Achievements.is_steam(m)).size()


func test_neither_the_full_game_nor_the_demo_sends_more_than_steams_100_achievements() -> void:
	assert_int(_steam_count()).is_less_equal(100)
	ProjectSettings.set_setting("game/demo", true)
	var demo := _steam_count()
	ProjectSettings.set_setting("game/demo", false)
	assert_int(demo).is_less_equal(100)
