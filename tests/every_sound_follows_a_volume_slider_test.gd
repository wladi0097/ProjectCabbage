extends GdUnitTestSuite
## Every sound must answer to the Music or the SFX slider. A player left on Master (Godot's default)
## or a bus that bypasses both sliders plays at full volume whatever the settings say. Effects play on
## their table's bus (Mix, research/sound-mix-plan.md), never on plain SFX: tools/assign_buses.py
## puts them there.

const LOCK := preload("res://tests/gdmaim_lock_test.gd")
const PLAYER := r'^node name="([^"]+)" type="AudioStreamPlayer(?:2D|3D)?"'
## The settings' master test tone is the one sound meant for the Master slider alone.
const ON_MASTER := ["res://ui/sub/settings_ui.tscn:MasterAudioTest"]
## The slider's own bus and the old war bus: no sound plays on either directly.
const NEVER := ["SFX", "War"]


func test_every_audio_player_in_a_scene_sits_on_a_real_bus_other_than_master() -> void:
	var header := RegEx.create_from_string(PLAYER)
	var bus_line := RegEx.create_from_string(r'(?m)^bus = &"([^"]+)"')
	var bad: Array[String] = []
	var seen := 0
	for path in scenes():
		for section in FileAccess.get_file_as_string(path).split("\n["):
			var m := header.search(section)
			if m == null:
				continue
			seen += 1
			var where := "%s:%s" % [path, m.get_string(1)]
			var b := bus_line.search(section)
			var bus := b.get_string(1) if b != null else "Master"
			if where in ON_MASTER:
				continue
			if bus == "Master" or bus in NEVER or AudioServer.get_bus_index(bus) < 0:
				bad.append("%s (bus %s)" % [where, bus])
	assert_int(seen).is_greater(100)
	assert_array(bad).override_failure_message("Run tools/assign_buses.py, or put these on a table's Sfx* bus, Music, Radio or WarMusic:\n" + "\n".join(bad)).is_empty()


func test_every_sound_made_or_routed_in_code_names_a_table_bus_not_sfx_or_war() -> void:
	var named := RegEx.create_from_string(r'bus\b[^=\n]*= &?"(SFX|War)"')
	var bad: Array[String] = []
	for path in scripts():
		var m := named.search(FileAccess.get_file_as_string(path))
		if m != null:
			bad.append("%s: %s" % [path, m.get_string()])
	assert_array(bad).is_empty()


func test_every_table_bus_sends_into_the_sfx_slider_and_the_war_bus_is_gone() -> void:
	var tables := 0
	for i in AudioServer.bus_count:
		var bus_name := AudioServer.get_bus_name(i)
		if bus_name.begins_with("Sfx"):
			tables += 1
			assert_str(String(AudioServer.get_bus_send(i))).override_failure_message(bus_name).is_equal("SFX")
	assert_int(tables).is_equal(6)  # Desk, Map, Farm, Space, Room, Ui.
	assert_int(AudioServer.get_bus_index("War")).is_equal(-1)


func test_the_boss_report_and_the_milestone_memo_play_on_the_ui_bus_as_they_show_at_every_table() -> void:
	for path: String in ["res://entities/boss_report/boss_report.tscn", "res://entities/milestone/milestone_memo.tscn"]:
		var players := players_in(path)
		assert_dict(players).override_failure_message(path).is_not_empty()
		for player: String in players:
			assert_str(players[player].bus).override_failure_message("%s:%s" % [path, player]).is_equal("SfxUi")


func test_the_farm_remote_and_the_map_lamp_play_on_the_desk_bus_while_on_the_desk() -> void:
	var tv := players_in("res://entities/farm_tv/farm_tv.tscn")
	for desk: String in ["Thud", "DeskClick", "DeskHover"]:
		assert_str(tv[desk].bus).override_failure_message(desk).is_equal("SfxDesk")
	for at_tv: String in ["Click", "RemoteHover"]:
		assert_str(tv[at_tv].bus).override_failure_message(at_tv).is_equal("SfxFarm")
	# The desk's twins sound the same as the set's own.
	for twin: Array in [["DeskClick", "Click"], ["DeskHover", "RemoteHover"]]:
		assert_str(tv[twin[0]].stream).is_equal(tv[twin[1]].stream)
		assert_str(tv[twin[0]].volume).is_equal(tv[twin[1]].volume)
	assert_str(players_in("res://entities/map_table/map_table.tscn")["ViewIn"].bus).is_equal("SfxDesk")


## Player name -> {bus, stream, volume} as written in scene `path`.
static func players_in(path: String) -> Dictionary:
	var header := RegEx.create_from_string(PLAYER)
	var out := {}
	for section in FileAccess.get_file_as_string(path).split("\n["):
		var m := header.search(section)
		if m == null:
			continue
		var found := {}
		for key: String in ["bus", "stream", "volume_db"]:
			var line := RegEx.create_from_string("(?m)^%s = (.+)$" % key).search(section)
			found[key] = line.get_string(1) if line != null else ""
		out[m.get_string(1)] = {bus = found.bus.trim_prefix("&\"").trim_suffix("\""), stream = found.stream, volume = found.volume_db}
	return out


## A scene player pushed past +6 dB is a quiet file being shouted into the SFX compressor and the
## limiter: the file needs replacing instead (the loudness pass, tools/loudness.py, stops at +6).
func test_no_audio_player_in_a_scene_is_boosted_past_six_db() -> void:
	var header := RegEx.create_from_string(PLAYER)
	var volume := RegEx.create_from_string(r'(?m)^volume_db = (-?[\d.]+)')
	var bad: Array[String] = []
	for path in scenes():
		for section in FileAccess.get_file_as_string(path).split("\n["):
			var m := header.search(section)
			var v := volume.search(section) if m != null else null
			if v != null and float(v.get_string(1)) > 6.0:
				bad.append("%s:%s (%s dB)" % [path, m.get_string(1), v.get_string(1)])
	assert_array(bad).override_failure_message("Turn the file down instead:\n" + "\n".join(bad)).is_empty()


func test_every_audio_player_made_in_code_gets_a_bus() -> void:
	var made := RegEx.create_from_string(r'AudioStreamPlayer(?:2D|3D)?\.new\(\)')
	var bad: Array[String] = []
	for path in scripts():
		var source := FileAccess.get_file_as_string(path)
		# ponytail: per file, not per player; a file making two players with one .bus line slips by.
		if made.search(source) != null and not ".bus = " in source:
			bad.append(path)
	assert_array(bad).is_empty()


## Each bus but Master moves with exactly one slider: by sending into Music or SFX, or (WarMusic, kept
## clear of the war's duck) because the slider's setter drives it too.
func test_every_bus_follows_exactly_one_volume_slider() -> void:
	var settings := SettingsResource.new()
	settings.music_volume = 1.0
	settings.sfx_volume = 1.0
	var at_full := chain_gains()
	settings.music_volume = 0.5
	settings.sfx_volume = 0.25
	var turned_down := chain_gains()
	settings.music_volume = 1.0
	settings.sfx_volume = 1.0
	var bad: Array[String] = []
	for bus: String in at_full:
		var moved: float = turned_down[bus] - at_full[bus]
		if not (is_equal_approx(moved, linear_to_db(0.5)) or is_equal_approx(moved, linear_to_db(0.25))):
			bad.append("%s moved %.1f dB" % [bus, moved])
	assert_array(bad).override_failure_message("Route these into Music or SFX:\n" + "\n".join(bad)).is_empty()


## bus name -> summed volume (dB) along its sends down to (not counting) Master.
static func chain_gains() -> Dictionary:
	var gains := {}
	for i in range(1, AudioServer.bus_count):
		var db := 0.0
		var at := i
		while at > 0:
			db += AudioServer.get_bus_volume_db(at)
			at = AudioServer.get_bus_index(AudioServer.get_bus_send(at))
		gains[AudioServer.get_bus_name(i)] = db
	return gains


static func scenes() -> Array[String]:
	var out: Array[String] = []
	for dir: String in LOCK.SOURCE_DIRS:
		collect_files(dir, ".tscn", out)
	return out


static func scripts() -> Array[String]:
	var out: Array[String] = []
	for dir: String in LOCK.SOURCE_DIRS:
		LOCK.collect_scripts(dir, out)
	return out


static func collect_files(dir: String, ext: String, into: Array[String]) -> void:
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(ext):
			into.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		collect_files(dir.path_join(sub), ext, into)
