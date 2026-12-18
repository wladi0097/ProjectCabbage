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
	Profile.file(PackedStringArray(["units_1000", "units_50000"]))
	var achievements: Node = auto_free(Achievements.new())
	var fake := FakeSteam.new()
	achievements.start(fake)
	assert_array(fake.achieved).is_equal(["UNITS_1000", "UNITS_50000"])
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


## The small memos and the user's cut (2026-12-18): memos in both builds, Steam achievements in neither.
const OFF_STEAM := ["units_10", "units_25", "units_250", "units_2500", "coins_10000", "catches_50", "harvest_1",
	"coins_1000", "quotas_1", "lever_split", "research_units_1", "target_hit", "findings_1", "hands_1", "refusals_1",
	"catches_1", "findings_1000", "units_10000", "hands_10", "minis_1000", "double_findings", "hand_harvest_500",
	"seeds_500", "golden_1", "rotted_1", "promotion", "tractors_3", "tv_1800", "grown_1", "made_redundant", "chapter_3",
	"end_misses", "end_marksman", "farms_1", "farms_12", "floor_price", "wars_won_1", "war_exemplary", "annexed_1",
	"war_lost_untouched", "please_hold", "launch_delay", "merge_1b", "condense_384", "survey_galaxy",
	"survey_one_percent", "survey_done", "bodies_50", "walkout_1", "raid_outnumbered", "route_cleared", "help_opened",
	"end_telescope", "end_files", "end_redundant"]
## Steam achievements in the demo only.
const DEMO_STEAM := ["units_100", "research_directive"]


func test_the_cut_memos_are_never_sent_to_steam_in_either_build() -> void:
	Profile.clear()
	Profile.file(PackedStringArray(OFF_STEAM + ["units_1000"]))
	var achievements: Node = auto_free(Achievements.new())
	var fake := FakeSteam.new()
	achievements.start(fake)
	assert_array(fake.achieved).is_equal(["UNITS_1000"])
	achievements.unlock("units_25")
	assert_array(fake.achieved).is_equal(["UNITS_1000"])
	assert_int(fake.stores).is_equal(1)
	for demo in [false, true]:
		ProjectSettings.set_setting("game/demo", demo)
		for id: String in OFF_STEAM:
			var memo := Memo.memo(id)
			assert_bool(Achievements.is_steam(memo)).override_failure_message(id).is_false()
			if not memo.is_empty():
				assert_bool(memo.get("steam", true)).override_failure_message(id).is_false()  # Still a memo, off Steam.
	ProjectSettings.set_setting("game/demo", false)
	for id: String in OFF_STEAM:
		assert_dict(Memo.memo(id)).override_failure_message(id + " is still a memo").is_not_empty()


func test_contribution_noted_and_the_first_research_directive_are_steam_achievements_in_the_demo_only() -> void:
	for id: String in DEMO_STEAM:
		assert_bool(Achievements.is_steam(Memo.memo(id))).override_failure_message(id).is_false()
	ProjectSettings.set_setting("game/demo", true)
	var demo := DEMO_STEAM.map(func(id: String) -> bool: return Achievements.is_steam(Memo.memo(id)))
	ProjectSettings.set_setting("game/demo", false)
	assert_array(demo).is_equal([true, true])


func test_welcome_to_desk_4_is_a_steam_achievement_in_both_builds_and_nothing_left_to_project_in_the_demo() -> void:
	assert_bool(Achievements.is_steam(Memo.memo("welcome_desk_4"))).is_true()
	assert_bool(Achievements.is_steam(Memo.memo("every_projector"))).is_false()  # No such memo in the full game.
	ProjectSettings.set_setting("game/demo", true)
	var welcome := Achievements.is_steam(Memo.memo("welcome_desk_4"))
	var projector := Achievements.is_steam(Memo.memo("every_projector"))
	ProjectSettings.set_setting("game/demo", false)
	assert_bool(welcome and projector).is_true()


## The full game's 51 are its Steamworks list (the unarchived rows). The demo's 54 hold the full game's
## minus FAMILY BUSINESS plus its own four (CONTRIBUTION NOTED, FIRST RESEARCH DIRECTIVE, PROBATION
## COMPLETE, NOTHING LEFT TO PROJECT); the demo app lists only the 18 of them a demo can earn.
func test_the_full_game_sends_51_achievements_and_the_demo_54() -> void:
	assert_int(_steam_count()).is_equal(51)
	ProjectSettings.set_setting("game/demo", true)
	var demo := _steam_count()
	ProjectSettings.set_setting("game/demo", false)
	assert_int(demo).is_equal(54)


func _steam_count() -> int:
	return Memo.memos().filter(func(m: Dictionary) -> bool: return Achievements.is_steam(m)).size()


func test_neither_the_full_game_nor_the_demo_sends_more_than_steams_100_achievements() -> void:
	assert_int(_steam_count()).is_less_equal(100)
	ProjectSettings.set_setting("game/demo", true)
	var demo := _steam_count()
	ProjectSettings.set_setting("game/demo", false)
	assert_int(demo).is_less_equal(100)
