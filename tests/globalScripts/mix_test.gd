extends GdUnitTestSuite

const MixScript := preload("res://globalScripts/mix.gd")
const TABLES: Array[StringName] = [&"SfxDesk", &"SfxMap", &"SfxFarm", &"SfxSpace"]


func before_test() -> void:
	Mix.reset()


func after_test() -> void:
	Mix.reset()


## The depth on bus `bus_name` as the bus's effects have it: (dB down, dB more above its shelf; 0 while off).
func _duck_on(bus_name: String) -> Vector2:
	var bus := AudioServer.get_bus_index(bus_name)
	var out := Vector2.ZERO
	for i in AudioServer.get_bus_effect_count(bus):
		var effect := AudioServer.get_bus_effect(bus, i)
		if not AudioServer.is_bus_effect_enabled(bus, i):
			continue
		if effect is AudioEffectAmplify:
			out.x = (effect as AudioEffectAmplify).volume_db
		elif effect is AudioEffectHighShelfFilter:
			out.y = 2.0 * linear_to_db((effect as AudioEffectHighShelfFilter).gain)  # The shelf's gain counts twice.
	return out


func test_the_tables_you_are_not_at_are_quieter_than_the_one_you_are_at() -> void:
	for at: int in MixScript.Table.values():
		var focus := {} if at == MixScript.Table.DESK else {at: 1.0}
		for bus in TABLES:
			var depth := MixScript.depth_for(bus, focus, {})
			if bus == TABLES[at]:
				assert_vector(depth).override_failure_message(bus).is_equal(Vector2.ZERO)
			else:
				assert_vector(depth).override_failure_message(bus).is_equal(MixScript.AWAY)
	assert_float(MixScript.AWAY.x).is_less(0.0)
	assert_float(MixScript.AWAY.y).is_less(0.0)  # Muffled too, not only quieter.


func test_the_room_tone_the_menus_and_the_music_are_never_ducked_by_the_desk_map_or_farm() -> void:
	for at: int in [MixScript.Table.MAP, MixScript.Table.FARM]:
		for bus: StringName in [&"SfxRoom", &"SfxUi", &"Music", &"Radio"]:
			assert_vector(MixScript.depth_for(bus, {at: 1.0}, {})).is_equal(Vector2.ZERO)
	assert_vector(MixScript.depth_for(&"Music", {}, {})).is_equal(Vector2.ZERO)


func test_the_music_dips_while_the_survey_board_is_open_and_comes_back_as_it_closes() -> void:
	assert_float(MixScript.SPACE_MUSIC.x).is_between(-8.0, -4.0)
	assert_vector(MixScript.depth_for(&"Music", {MixScript.Table.SPACE: 1.0}, {})).is_equal(MixScript.SPACE_MUSIC)
	assert_vector(MixScript.depth_for(&"Radio", {MixScript.Table.SPACE: 1.0}, {})).is_equal(Vector2.ZERO)  # It rides the Music bus.
	Mix.set_focus(Mix.Table.SPACE, 1.0)
	assert_vector(_duck_on("Music")).is_equal_approx(MixScript.SPACE_MUSIC, Vector2(0.01, 0.01))
	Mix.set_focus(Mix.Table.SPACE, 0.0)
	assert_vector(_duck_on("Music")).is_equal(Vector2.ZERO)


func test_leaving_the_desk_for_the_map_fades_the_desk_with_the_camera() -> void:
	Mix.set_focus(Mix.Table.MAP, 0.5)  # Half way along the glide.
	assert_vector(_duck_on("SfxDesk")).is_equal_approx(MixScript.AWAY / 2.0, Vector2(0.01, 0.01))
	assert_vector(_duck_on("SfxMap")).is_equal_approx(MixScript.AWAY / 2.0, Vector2(0.01, 0.01))
	Mix.set_focus(Mix.Table.MAP, 1.0)
	assert_vector(_duck_on("SfxDesk")).is_equal_approx(MixScript.AWAY, Vector2(0.01, 0.01))
	assert_vector(_duck_on("SfxMap")).is_equal(Vector2.ZERO)
	Mix.set_focus(Mix.Table.MAP, 0.0)
	assert_vector(_duck_on("SfxDesk")).is_equal(Vector2.ZERO)


func test_a_war_hold_and_the_away_duck_on_the_same_bus_give_the_deeper_of_the_two_never_the_sum() -> void:
	var war := {&"war": {&"SfxDesk": Vector2(-12.0, -8.0)}}
	assert_vector(MixScript.depth_for(&"SfxDesk", {MixScript.Table.MAP: 1.0}, war)).is_equal(MixScript.AWAY)
	var shallow := {&"war": {&"SfxDesk": Vector2(-30.0, -2.0)}}
	assert_vector(MixScript.depth_for(&"SfxDesk", {MixScript.Table.MAP: 1.0}, shallow)).is_equal(Vector2(-30.0, MixScript.AWAY.y))


func test_releasing_one_hold_leaves_the_others_in_place() -> void:
	Mix.hold(&"war", {&"Music": Vector2(-12.0, -8.0)})
	Mix.hold(&"ending", {&"Music": Vector2(-6.0, 0.0)})
	assert_vector(_duck_on("Music")).is_equal_approx(Vector2(-12.0, -8.0), Vector2(0.01, 0.01))
	Mix.release(&"war")
	assert_vector(_duck_on("Music")).is_equal_approx(Vector2(-6.0, 0.0), Vector2(0.01, 0.01))
	Mix.release(&"ending")
	assert_vector(_duck_on("Music")).is_equal(Vector2.ZERO)


func test_a_scene_load_brings_every_table_and_hold_back() -> void:
	Mix.set_focus(Mix.Table.FARM, 1.0)
	Mix.hold(&"ending", {&"SfxFarm": Vector2(-80.0, 0.0)})
	Mix.reset()
	for bus in TABLES:
		assert_vector(Mix.depth(bus)).is_equal(Vector2.ZERO if bus == &"SfxDesk" else MixScript.AWAY)


func test_the_mix_clears_as_the_old_scene_leaves_so_the_new_scenes_ready_time_hold_stays() -> void:
	var old: Node = auto_free(Node.new())
	add_child(old)
	Mix.watch(old)
	Mix.set_focus(Mix.Table.FARM, 1.0)
	Mix.hold(&"ending", {&"SfxFarm": Vector2(-80.0, 0.0)})
	remove_child(old)  # A load takes the old scene out at once.
	for bus in TABLES:
		assert_vector(Mix.depth(bus)).is_equal(Vector2.ZERO if bus == &"SfxDesk" else MixScript.AWAY)
	Mix.hold(&"war", {&"Music": Vector2(-12.0, -8.0)})  # The new scene's _ready.
	get_tree().scene_changed.emit()  # Then the tree reports the change.
	assert_vector(Mix.depth(&"Music")).is_equal(Vector2(-12.0, -8.0))
	assert_bool(get_tree().scene_changed.is_connected(Mix.reset)).is_false()


func test_the_sfx_slider_changes_every_tables_level() -> void:
	var settings := SettingsResource.new()
	var was := {}
	for bus: StringName in [&"SfxDesk", &"SfxMap", &"SfxFarm", &"SfxSpace", &"SfxRoom", &"SfxUi"]:
		was[bus] = _chain_db(bus)
	settings.sfx_volume = 0.5
	for bus: StringName in was:
		assert_float(_chain_db(bus) - float(was[bus])).override_failure_message(bus).is_equal_approx(linear_to_db(0.5), 0.01)
	settings.sfx_volume = 1.0


func test_mix_never_changes_a_buss_volume() -> void:
	var volumes := []
	for i in AudioServer.bus_count:
		volumes.append(AudioServer.get_bus_volume_db(i))
	Mix.set_focus(Mix.Table.SPACE, 1.0)
	Mix.hold(&"war", {&"Music": Vector2(-12.0, -8.0), &"SfxDesk": Vector2(-12.0, -8.0)})
	Mix.hold(&"silence", {&"Radio": Vector2(-80.0, 0.0)})
	var now := []
	for i in AudioServer.bus_count:
		now.append(AudioServer.get_bus_volume_db(i))
	assert_array(now).is_equal(volumes)
	assert_float(_duck_on("Radio").x).is_equal(-80.0)  # Through its Duck instead.


## Bus `bus_name`'s volume summed along its sends down to Master (dB).
func _chain_db(bus_name: StringName) -> float:
	var db := 0.0
	var at := AudioServer.get_bus_index(bus_name)
	while at > 0:
		db += AudioServer.get_bus_volume_db(at)
		at = AudioServer.get_bus_index(AudioServer.get_bus_send(at))
	return db
