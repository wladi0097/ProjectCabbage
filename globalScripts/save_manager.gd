extends Node

const SETTINGS_PATH := "user://settings.tres"
## The save, the playtest log and the log before it (build_files). The demo has its own, so a full
## game save never breaks the demo and the demo's autosave never cuts a full save down to what it
## knows. Settings, Profile and Signatures stay shared.
const FULL_FILES: Array[String] = ["savegame.tres", "playtest_log.csv", "playtest_log_prev.csv"]
const DEMO_FILES: Array[String] = ["savegame_demo.tres", "playtest_log_demo.csv", "playtest_log_demo_prev.csv"]
## The demo's save and log as they were when the family farm card was stamped (snapshot_farm): what
## the full game takes over, so play past the demo's end (LITTLE MORE, PLEASE) stays in the demo.
const DEMO_FARM_FILES: Array[String] = ["savegame_demo_farm.tres", "playtest_log_demo_farm.csv"]
## Seconds between autosaves.
const SAVE_EVERY := 30.0
## Play seconds between the log's "minute" rows.
const LOG_MINUTE := 60.0
const Demo := preload("res://globalScripts/demo.gd")
const Signatures := preload("res://globalScripts/signatures.gd")

## The game is about to quit: last chance to put anything into the save before it is written.
signal closing

var settings: SettingsResource
var save: SaveGame
var seconds_away := 0
## When the save last reached the disk (Unix time, s): a write that succeeded, or the file loaded at
## start. 0: never (a fresh game before its first write, or a run that may not write).
var saved_at := 0
## Returns the coins not banked yet (CoinPile.pending_value): the autosave writes them into the file
## without adding them to save.coins, so a crash loses nothing and nothing is counted twice.
var pending_coins := Callable()
## The same for the Findings not filed yet (QaBay.unfiled: benches, slips, those held back).
var pending_findings := Callable()

## The running build's files (build_files): the save, the playtest log and the previous log.
var report_files := build_files(Demo.active())
var save_path := "user://".path_join(report_files[0])
## The playtest log (SaveGame.LOG_COLUMNS): appended one line per entry, never rewritten. A new game
## (reset, debug start) moves it to log_prev_path and starts a fresh one.
var log_path := "user://".path_join(report_files[1])
var log_prev_path := "user://".path_join(report_files[2])

var _played_since_msec := 0
var _save_timer := 0.0
## log_path kept open for appending (opened on the first entry, closed before a new game moves it).
var _log_file: FileAccess
var _minute_timer := 0.0


func _init() -> void:
	if writes_allowed():
		adopt_old_files(OS.get_data_dir().path_join("Godot/app_userdata/ProjectCabbage"), OS.get_user_data_dir())
	load_settings()
	load_save()


func _ready() -> void:
	# The display setters need the window, which isn't up while _init loads the settings.
	apply_viewport_settings.call_deferred()
	log_event("session", str(seconds_away))


func _process(delta: float) -> void:
	_minute_timer += delta
	if _minute_timer >= LOG_MINUTE:
		_minute_timer -= LOG_MINUTE
		log_event("minute")
	if not writes_allowed():
		return
	_save_timer += delta
	if _save_timer >= SAVE_EVERY:
		_save_timer = 0.0
		autosave()


## Writes the save with the coins not banked and the Findings not filed yet in it (pending_coins,
## pending_findings: what fits under the limits), save.coins and save.findings left as they are.
func autosave() -> void:
	_with_pending(write_save)


## Calls `write` with the coins and Findings still on the desk in the save, then takes them out again.
func _with_pending(write: Callable) -> Variant:
	var unbanked := save.earn(&"coins", pending_coins.call() if pending_coins.is_valid() else 0)
	var unfiled := save.earn(&"findings", pending_findings.call() if pending_findings.is_valid() else 0)
	var out: Variant = write.call()
	save.coins -= unbanked
	save.findings -= unfiled
	return out


## The demo's family farm card was just stamped: the save and log as they stand go to DEMO_FARM_FILES
## in `dir`, once (a new game clears them, clear_farm_snapshot). The demo save is written too. The
## error, ERR_ALREADY_EXISTS if a snapshot is there already.
func snapshot_farm(dir: String) -> Error:
	var path := dir.path_join(DEMO_FARM_FILES[0])
	if FileAccess.file_exists(path):
		return ERR_ALREADY_EXISTS
	autosave()  # Also brings play_seconds up to now.
	var error: Error = _with_pending(write_resource.bind(save, path))
	if error == OK and FileAccess.file_exists(dir.path_join(DEMO_FILES[1])):
		DirAccess.copy_absolute(dir.path_join(DEMO_FILES[1]), dir.path_join(DEMO_FARM_FILES[1]))
	return error


## A new demo game: the old run's farm snapshot in `dir` goes.
static func clear_farm_snapshot(dir: String) -> void:
	for file in DEMO_FARM_FILES:
		DirAccess.remove_absolute(dir.path_join(file))


## Adds a playtest log line (see SaveGame.LOG_COLUMNS): a "card" or "node" purchase, a "session" start
## (id = seconds away), a "minute"... Kept in memory (the ledger reads it) and appended to log_path.
func log_event(kind: String, id := "", price := 0, currency := "") -> void:
	var entry := save.log_entry(played_now(), kind, id, price, currency)
	save.playtest_log.append(entry)
	var farm := kind == "card" and id == SaveGame.DESK_CARD and Demo.active()
	if farm:
		Demo.extra = false  # A farm stamped anew (a new game) ends the paper again.
	if not writes_allowed():
		return
	if _log_file == null:
		_log_file = SaveGame.open_log(log_path)
	if _log_file != null:
		_log_file.store_line(SaveGame.log_line(entry))
		_log_file.flush()
	if farm:
		snapshot_farm(OS.get_user_data_dir())  # After the line, so the snapshot's log holds the farm.


## The log of the save just loaded, from `path`: an old save's in-save log is written to the file
## once (old builds rewrote that file from it anyway), else the file is read back. True when the
## save held a log (write it again so it drops it).
static func adopt_log(loaded: SaveGame, path: String, writable: bool) -> bool:
	if not loaded.playtest_log.is_empty():
		if writable:
			SaveGame.write_log(path, loaded.playtest_log)
		return true
	var text := FileAccess.get_file_as_string(path)
	loaded.playtest_log = SaveGame.parse_log(text)
	if writable and SaveGame.needs_header(text):
		var file := FileAccess.open(path, FileAccess.READ_WRITE)
		if file != null:
			file.seek_end()
			file.store_line(SaveGame.log_header())
	return false


## A new game's log: the old one becomes `prev` (replacing the one before), the next entry starts `path`.
static func rotate_log(path: String, prev: String) -> void:
	if not FileAccess.file_exists(path):
		return
	if FileAccess.file_exists(prev):
		DirAccess.remove_absolute(prev)
	DirAccess.rename_absolute(path, prev)


## Builds before the custom user folder kept the save and settings under Godot's own folder
## (`old_dir`): each one missing in `new_dir` is copied over once, so nobody loses their progress.
static func adopt_old_files(old_dir: String, new_dir: String) -> void:
	for file in ["savegame.tres", "settings.tres"]:
		if FileAccess.file_exists(old_dir.path_join(file)) and not FileAccess.file_exists(new_dir.path_join(file)):
			DirAccess.copy_absolute(old_dir.path_join(file), new_dir.path_join(file))


## The files of the demo build (`demo`) or the full game: never the other's.
static func build_files(demo: bool) -> Array[String]:
	return DEMO_FILES if demo else FULL_FILES


## Whether a new save of the full game (`demo` false) in `dir` asks to take the demo's progress over
## (SaveGame.demo_transfer): a demo save is there. The demo never reads the full game's.
static func demo_transfer_offered(dir: String, demo: bool) -> bool:
	return not demo and (FileAccess.file_exists(dir.path_join(DEMO_FILES[0])) or FileAccess.file_exists(dir.path_join(DEMO_FARM_FILES[0])))


## TRANSFER FILE on the transfer paper: the demo's save and log in `dir` replace the full game's (the
## full log moves to prev first), so the demo's progress carries on: the farm snapshot if there is
## one (DEMO_FARM_FILES: nothing played past the demo's end), else the demo save (from before the
## snapshot). The demo's files are only read. False, nothing changed: no demo save there, or it does
## not load.
static func adopt_demo_files(dir: String) -> bool:
	var from := DEMO_FARM_FILES if FileAccess.file_exists(dir.path_join(DEMO_FARM_FILES[0])) else DEMO_FILES
	if load_file(dir.path_join(from[0])) == null:
		return false
	rotate_log(dir.path_join(FULL_FILES[1]), dir.path_join(FULL_FILES[2]))
	for i in 2:
		if FileAccess.file_exists(dir.path_join(from[i])):
			DirAccess.copy_absolute(dir.path_join(from[i]), dir.path_join(FULL_FILES[i]))
	return true


## Whether the save `loaded` from disk (null: none, so a new game) asks about the demo transfer
## (SaveGame.demo_transfer): only a new save, and only while a demo save in `dir` can still be adopted
## (gone since, e.g. a cloud save on a PC without the demo: it never asks).
static func transfer_asked(loaded: SaveGame, dir: String, demo: bool) -> bool:
	return (loaded == null or loaded.demo_transfer) and demo_transfer_offered(dir, demo)


## The SaveGame at `path`, null if there is none or it does not load.
static func load_file(path: String) -> SaveGame:
	if not FileAccess.file_exists(path):
		return null
	return SafeResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveGame


## Test scenes and -s probe scripts never write the player's save, on any path (autosave, quit, reset).
static func writes_allowed() -> bool:
	return DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("-s") and not OS.get_cmdline_args().has("--script")


## Play time so far in seconds, this session included.
func played_now() -> int:
	return played_seconds(save.play_seconds, _played_since_msec, Time.get_ticks_msec())


func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		settings = SafeResourceLoader.load(SETTINGS_PATH, "",
				ResourceLoader.CACHE_MODE_IGNORE) as SettingsResource
	if settings == null:
		settings = SettingsResource.new()
		settings.screen_mode = SettingsResource.first_screen_mode(OS.has_feature("editor"))
		settings.version = get_current_version()
		write_settings()


func write_settings() -> void:
	ResourceSaver.save(settings, SETTINGS_PATH)


func load_save() -> void:
	save = load_file(save_path)
	saved_at = save.last_played if save != null else 0
	seconds_away = away_seconds(save.last_played, int(Time.get_unix_time_from_system())) if save != null else 0
	_played_since_msec = Time.get_ticks_msec()
	if save == null:
		save = _new_save()
		save.demo_transfer = writes_allowed() and transfer_asked(null, OS.get_user_data_dir(), Demo.active())
		write_save()
		return
	if save.demo_transfer:  # Cleared once no demo save is left to adopt: the paper never comes.
		save.demo_transfer = transfer_asked(save, OS.get_user_data_dir(), Demo.active())
	if adopt_log(save, log_path, writes_allowed()):
		write_save()


func write_save() -> void:
	var played := played_seconds(save.play_seconds, _played_since_msec, Time.get_ticks_msec())
	_played_since_msec += (played - save.play_seconds) * 1000
	save.play_seconds = played
	save.last_played = int(Time.get_unix_time_from_system())
	if not writes_allowed():
		return
	var error := write_resource(save, save_path)
	if error == OK:
		saved_at = save.last_played
	else:
		push_error("Saving %s failed: %s (%d)" % [save_path, error_string(error), error])


## Saves `resource` to `path` through a temp file renamed over it, so a failed or interrupted write
## never destroys the save already there. The error, OK on success.
static func write_resource(resource: Resource, path: String) -> Error:
	if path.get_file().is_empty():
		return ERR_FILE_BAD_PATH
	var temp := path.get_basename() + ".tmp." + path.get_extension()
	var error := ResourceSaver.save(resource, temp)
	if error != OK:
		DirAccess.remove_absolute(temp)
		return error
	return DirAccess.rename_absolute(temp, path)


func reset_save() -> void:
	_log_file = null  # Closed, so it can be moved.
	if writes_allowed():
		rotate_log(log_path, log_prev_path)
		Signatures.clear()  # A new run: the old run's signatures don't reach its credits.
		if Demo.active():
			clear_farm_snapshot(OS.get_user_data_dir())
	save = _new_save()
	seconds_away = 0
	_played_since_msec = Time.get_ticks_msec()
	write_save()
	get_tree().reload_current_scene()


## Swaps in `replacement` as the save (the debug start points, ui/sub/debug_starts), writes it over
## the real save and reloads the world.
## The player's log is rotated (log_prev_path) and the signatures cleared, like on a reset.
func replace_save(replacement: SaveGame) -> void:
	_log_file = null  # Closed, so it can be moved.
	if writes_allowed():
		rotate_log(log_path, log_prev_path)
		Signatures.clear()  # A new run: the old run's signatures don't reach its credits.
		if Demo.active():
			clear_farm_snapshot(OS.get_user_data_dir())
	save = replacement
	seconds_away = 0
	_played_since_msec = Time.get_ticks_msec()
	write_save()
	get_tree().reload_current_scene()


## TRANSFER FILE: the demo's progress replaces this new game (adopt_demo_files) and the world reloads on
## it. No demo save left to adopt (or the copy fails to load): the new game goes on. The question is
## answered either way, so it never comes again.
func transfer_demo() -> void:
	_log_file = null  # Closed, so it can be moved.
	if writes_allowed() and adopt_demo_files(OS.get_user_data_dir()):
		load_save()
	if save.demo_transfer:
		save.file_report("transfer")
	write_save()
	log_event("session", str(seconds_away))  # The adopted log lacks this launch's (it went to prev).
	get_tree().reload_current_scene()


func _new_save() -> SaveGame:
	var created := SaveGame.new()
	created.version = get_current_version()
	created.created = int(Time.get_unix_time_from_system())
	created.migration = SaveGame.MIGRATION
	created.fight_seed = randi()
	return created


static func played_seconds(play_seconds: int, since_msec: int, now_msec: int) -> int:
	return play_seconds + floori((now_msec - since_msec) / 1000.0)


static func away_seconds(last_played: int, now: int) -> int:
	return maxi(now - last_played, 0) if last_played > 0 else 0


static func master_bus_muted(focused: bool, mute_on_focus_exit: bool,
		master_muted: bool) -> bool:
	return master_muted || (!focused && mute_on_focus_exit)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		closing.emit()
		write_save()
		write_settings()
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN || what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		var focused := what == NOTIFICATION_APPLICATION_FOCUS_IN
		var muted := master_bus_muted(focused, settings.mute_on_focus_exit, settings.master_muted)
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), muted)


static func get_current_version() -> String:
	return str(ProjectSettings.get_setting_with_override("application/config/version"))


func apply_viewport_settings() -> void:
	settings.ui_scale = settings.ui_scale
	settings.monitor_used = settings.monitor_used
	settings.screen_mode = settings.screen_mode
	settings.display_size = settings.display_size
	settings.vsync = settings.vsync
	settings.max_fps = settings.max_fps
