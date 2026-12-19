extends GdUnitTestSuite


func test_the_radio_only_arrives_once_its_card_is_stamped() -> void:
	var save := SaveGame.new()
	assert_bool(Radio.bought(save)).is_false()
	save.stamped.append("radio")
	assert_bool(Radio.bought(save)).is_true()


func test_the_playlist_is_every_audio_file_in_name_order() -> void:
	var files: PackedStringArray = ["b.ogg", "a.OGG", "notes.txt", "c.mp3", "d.wav", "e.ogg.import"]
	assert_array(Radio.track_paths(files)).is_equal(PackedStringArray(["a.OGG", "b.ogg", "c.mp3", "d.wav"]))


func test_after_the_last_song_the_radio_starts_over() -> void:
	assert_int(Radio.next_track(0, 3)).is_equal(1)
	assert_int(Radio.next_track(2, 3)).is_equal(0)


func test_with_no_songs_the_track_stays_at_the_first() -> void:
	assert_int(Radio.next_track(4, 0)).is_equal(0)


func test_a_crossfade_takes_the_new_song_from_silent_to_full() -> void:
	assert_float(Radio.fade_gain(0.0)).is_equal_approx(0.0, 0.0001)
	assert_float(Radio.fade_gain(1.0)).is_equal_approx(1.0, 0.0001)
	assert_float(Radio.fade_gain(2.0)).is_equal_approx(1.0, 0.0001)
	assert_float(Radio.fade_gain(-1.0)).is_equal_approx(0.0, 0.0001)


func test_a_crossfade_keeps_the_loudness_without_a_dip_in_the_middle() -> void:
	for t: float in [0.1, 0.5, 0.8]:
		var power := pow(Radio.fade_gain(t), 2) + pow(Radio.fade_gain(1.0 - t), 2)
		assert_float(power).is_equal_approx(1.0, 0.0001)


func test_silence_is_only_counted_while_the_radio_is_bought_and_stopped() -> void:
	assert_float(Radio.silent_after(1.0, 0.5, true, false)).is_equal_approx(1.5, 0.0001)
	assert_float(Radio.silent_after(1.0, 0.5, true, true)).is_equal(1.0)
	assert_float(Radio.silent_after(1.0, 0.5, false, false)).is_equal(1.0)


func test_a_war_pauses_the_radio_and_only_a_radio_left_on_plays_again_after_it() -> void:
	assert_bool(Radio.playing(true, true)).is_false()  # Paused while the war is on.
	assert_bool(Radio.playing(true, false)).is_true()  # On before: back after.
	assert_bool(Radio.playing(false, false)).is_false()  # Off before: stays off.
	assert_bool(Radio.playing(false, true)).is_false()


func test_hovering_a_key_sinks_its_cap_a_little_with_a_tick_and_it_comes_back_up_after() -> void:
	var real := SaveManager.save
	SaveManager.save = SaveGame.new()
	SaveManager.save.stamped.append("radio")
	var radio: Radio = auto_free(load("res://entities/radio/radio.tscn").instantiate())
	add_child(radio)
	var skeleton := radio.get_node("Model/Armature/Skeleton3D") as Skeleton3D
	var bone := skeleton.find_bone("PlayKey")
	var rest := skeleton.get_bone_rest(bone).origin
	var key := radio.get_node("PlayKey/Interactable") as Interactable
	key.hovered.emit()
	assert_bool((radio.get_node("HoverTick") as SoundCue).playing).is_true()
	await await_millis(int(Interactable.HOVER_IN * 1000.0) + 250)
	var sunk := rest.y - skeleton.get_bone_pose_position(bone).y
	assert_float(sunk).is_greater(0.0)
	assert_float(sunk).is_less(Radio.KEY_DEPTH * 0.5)
	key.unhovered.emit()
	await await_millis(int(Interactable.HOVER_OUT * 1000.0) + 250)
	assert_vector(skeleton.get_bone_pose_position(bone)).is_equal_approx(rest, Vector3.ONE * 0.0001)
	SaveManager.save = real


func _radio_in_tree() -> Radio:
	SaveManager.save.stamped.append("radio")
	var radio: Radio = auto_free(load("res://entities/radio/radio.tscn").instantiate())
	add_child(radio)
	radio.set_process(false)
	return radio


func test_the_radio_window_warms_up_like_a_valve_with_the_sound_and_cools_when_stopped() -> void:
	var real := SaveManager.save
	SaveManager.save = SaveGame.new()
	SaveManager.save.radio_on = false
	var radio := _radio_in_tree()
	var window := radio.get_node("Track") as Label3D
	assert_object(window.modulate).is_equal(Radio.AMBER_OFF)
	radio._toggle()
	assert_object(window.modulate).is_equal(Radio.AMBER_OFF)  # A valve: not lit at once.
	await radio._glow.finished
	assert_object(window.modulate).is_equal(Radio.AMBER)
	radio._toggle()
	await radio._glow.finished
	assert_object(window.modulate).is_equal(Radio.AMBER_OFF)
	assert_float(Radio.WARM_DELAY).is_less(Radio.FADE)
	SaveManager.save = real


func test_skipping_rolls_the_track_number_over_and_it_lands_upright_on_the_next_song() -> void:
	var real := SaveManager.save
	SaveManager.save = SaveGame.new()
	var radio := _radio_in_tree()
	var window := radio.get_node("Track") as Label3D
	var was := window.text
	radio._skip()
	var flattest := 1.0
	for i in int((Radio.ROLL_OUT + Radio.ROLL_IN) / 0.005) + 2:
		radio._flipping.custom_step(0.005)
		flattest = minf(flattest, window.scale.y)
	assert_float(flattest).is_less(0.5)  # It rolled over.
	assert_str(window.text).is_not_equal(was)
	assert_str(window.text).is_equal("%02d" % (SaveManager.save.radio_track + 1))
	assert_float(window.scale.y).is_equal_approx(1.0, 0.0001)
	SaveManager.save = real


func test_music_notes_only_drift_off_the_radio_while_it_is_heard() -> void:
	assert_bool(Radio.notes_show(1.0, 0.0)).is_true()  # Playing at full.
	assert_bool(Radio.notes_show(0.0, 0.0)).is_false()  # Stopped, paused or faded out for a war.
	assert_bool(Radio.notes_show(1.0, -INF)).is_false()  # Muted.
	assert_bool(Radio.notes_show(1.0, linear_to_db(0.0))).is_false()  # Music slider at 0.
	assert_bool(Radio.notes_show(1.0, -80.0)).is_false()  # Ducked to silence (the ending, a trailer capture).


func test_a_muted_or_slid_down_music_bus_silences_the_radio_but_master_does_not_count() -> void:
	var music := AudioServer.get_bus_index(&"Music")
	var master := AudioServer.get_bus_index(&"Master")
	var was_db := AudioServer.get_bus_volume_db(music)
	var master_muted := AudioServer.is_bus_mute(master)
	AudioServer.set_bus_volume_db(music, 0.0)
	assert_float(Radio.bus_gain_db(&"Radio")).is_greater(Radio.NOTES_DB)
	AudioServer.set_bus_mute(master, true)
	assert_float(Radio.bus_gain_db(&"Radio")).is_greater(Radio.NOTES_DB)
	AudioServer.set_bus_mute(master, master_muted)
	AudioServer.set_bus_volume_db(music, linear_to_db(0.0))
	assert_float(Radio.bus_gain_db(&"Radio")).is_less(Radio.NOTES_DB)
	AudioServer.set_bus_volume_db(music, was_db)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Radio"), true)
	assert_float(Radio.bus_gain_db(&"Radio")).is_equal(-INF)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Radio"), false)


func test_the_notes_emit_while_the_radio_plays_and_stop_when_it_is_switched_off() -> void:
	var real := SaveManager.save
	SaveManager.save = SaveGame.new()
	SaveManager.save.radio_on = true
	SaveManager.save.stamped.append("radio")
	var radio: Radio = auto_free(load("res://entities/radio/radio.tscn").instantiate())
	add_child(radio)
	var notes := radio.get_node("Notes") as GPUParticles3D
	await await_millis(int(Radio.FADE * 1000.0) + 200)
	assert_bool(notes.emitting).is_true()
	SaveManager.save.radio_on = false
	await await_millis(int(Radio.FADE * 1000.0) + 200)
	assert_bool(notes.emitting).is_false()
	SaveManager.save = real
