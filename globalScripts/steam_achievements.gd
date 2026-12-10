extends Node
## Steam achievements: every memo (entities/milestone/, MEMOS) is one, its API name the memo id
## upper-cased (units_25 -> UNITS_25). Starts Steam itself (GodotSteam 4.22, addons/godotsteam) and
## does nothing when Steam is not there (editor without Steam, tests, DRM-free copies), so gameplay
## never needs to know. Steam is only reached through Engine.get_singleton, never the `Steam` class,
## so this script still compiles if the extension is missing.

## Project Cabbage's Steam app id (the full game). Passed to steamInitEx, so editor and dist/ runs
## reach Steam too while the Steam client is running. The demo has its own app id: it passes 0 and
## takes the id from Steam's launch instead (app_id()).
const APP_ID := 5613070
const Demo := preload("res://globalScripts/demo.gd")
const Memo := preload("res://entities/milestone/milestone_memo.gd")

## The running Steam (GodotSteam singleton, or a test's fake); null while Steam is not running.
var steam: Object


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or not Engine.has_singleton("Steam"):
		return
	var api := Engine.get_singleton("Steam")
	# embed_callbacks = true: GodotSteam runs Steam's callbacks every frame itself.
	var result: Dictionary = api.steamInitEx(app_id(Demo.active()), true)
	if result.get("status") != 0:  # Steam.STEAM_API_INIT_RESULT_OK
		print("Steam not running: %s" % result.get("verbal"))
		return
	start(api)


## The app id Steam starts with: the full game's, or 0 in the demo (Steam's launch names the demo's).
static func app_id(demo: bool) -> int:
	return 0 if demo else APP_ID


## Uses `api` from now on and sends every memo already filed (offline, or before this start). Steam
## fetches the player's stats by itself at init; when they arrive, the filed memos go again.
func start(api: Object) -> void:
	steam = api
	if steam.has_signal("user_stats_received"):
		steam.connect("user_stats_received", _on_stats_received)
	sync(Profile.filed())


## Unlocks achievement `id` on Steam and uploads it.
func unlock(id: String) -> void:
	sync(PackedStringArray([id]))


## Marks every id in `ids` achieved on Steam (on load: memos filed offline or before Steam), one upload.
## Only this build's memos (Memo.memos()): the profile may hold the other app's (demo_complete, chapter_2).
## Never one marked `steam = false` (is_steam).
func sync(ids: PackedStringArray) -> void:
	if steam == null:
		return
	ids = PackedStringArray(Array(ids).filter(func(id: String) -> bool: return is_steam(Memo.memo(id))))
	if ids.is_empty():
		return
	for id in ids:
		steam.setAchievement(api_name(id))
	steam.storeStats()


## Whether `memo` (a memos() entry, or {} for none in this build) is a Steam achievement.
static func is_steam(memo: Dictionary) -> bool:
	return not memo.is_empty() and memo.get("steam", true)


## The Steam API name of memo `id`.
static func api_name(id: String) -> String:
	return id.to_upper()


func _on_stats_received(_game: int, _result: int, _user: int) -> void:
	sync(Profile.filed())
