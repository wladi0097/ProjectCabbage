extends GdUnitTestSuite


func test_fresh_settings_play_everything_at_full_volume_capped_at_60_fps_with_vsync() -> void:
	var settings := SettingsResource.new()
	assert_float(settings.master_volume).is_equal(1.0)
	assert_float(settings.music_volume).is_equal(1.0)
	assert_float(settings.sfx_volume).is_equal(1.0)
	assert_bool(settings.master_muted or settings.music_muted or settings.sfx_muted).is_false()
	assert_bool(settings.vsync).is_true()
	assert_str(settings.max_fps).is_equal("60")
	assert_bool(settings.radio_filter).is_true()
	assert_int(settings.shadow_quality).is_equal(SettingsResource.ShadowQuality.HIGH)


func test_with_no_language_chosen_the_game_follows_the_system_language() -> void:
	assert_str(SettingsResource.new().language).is_equal(OS.get_locale_language())


func test_the_screen_mode_toggle_goes_windowed_from_any_fullscreen_and_fullscreen_from_windowed() -> void:
	assert_int(SettingsResource.toggled_screen_mode(SettingsResource.ScreenMode.WINDOWED)).is_equal(SettingsResource.ScreenMode.EXCLUSIVE_FULLSCREEN)
	assert_int(SettingsResource.toggled_screen_mode(SettingsResource.ScreenMode.EXCLUSIVE_FULLSCREEN)).is_equal(SettingsResource.ScreenMode.WINDOWED)
	assert_int(SettingsResource.toggled_screen_mode(SettingsResource.ScreenMode.BORDERLESS)).is_equal(SettingsResource.ScreenMode.WINDOWED)


func test_an_fps_cap_leaves_two_frames_of_headroom_and_infinity_uncaps() -> void:
	assert_int(SettingsResource.engine_max_fps("60")).is_equal(62)
	assert_int(SettingsResource.engine_max_fps("144")).is_equal(146)
	assert_int(SettingsResource.engine_max_fps("∞")).is_equal(0)


func test_the_war_sounds_follow_the_sfx_slider_and_mute() -> void:
	var sfx := AudioServer.get_bus_index("SFX")
	assert_str(String(AudioServer.get_bus_send(AudioServer.get_bus_index("SfxMap")))).is_equal("SFX")  # The war's table.
	var settings := SettingsResource.new()
	settings.sfx_volume = 0.5
	settings.sfx_muted = true
	assert_float(AudioServer.get_bus_volume_db(sfx)).is_equal_approx(linear_to_db(0.5 * SettingsResource.MUSIC_BOOST), 0.01)
	assert_bool(AudioServer.is_bus_mute(sfx)).is_true()
	settings.sfx_volume = 1.0
	settings.sfx_muted = false
	assert_float(AudioServer.get_bus_volume_db(sfx)).is_equal_approx(0.0, 0.01)
	assert_bool(AudioServer.is_bus_mute(sfx)).is_false()


func test_the_radio_filter_switch_never_touches_the_minutes_silence() -> void:
	var settings := SettingsResource.new()
	Mix.hold(&"silence", {&"Radio": Vector2(-80.0, 0.0)})
	settings.radio_filter = false
	var radio := AudioServer.get_bus_index("Radio")
	var held := false
	for i in AudioServer.get_bus_effect_count(radio):
		if AudioServer.get_bus_effect(radio, i) is AudioEffectAmplify:
			held = AudioServer.is_bus_effect_enabled(radio, i)
		else:
			assert_bool(AudioServer.is_bus_effect_enabled(radio, i)).is_false()  # Played clean,
	assert_bool(held).is_true()  # and still silent.
	settings.radio_filter = true
	Mix.release(&"silence")


func test_the_fights_music_follows_the_music_slider_and_mute() -> void:
	var war_music := AudioServer.get_bus_index("WarMusic")
	assert_int(war_music).is_greater(0)
	var settings := SettingsResource.new()
	settings.music_volume = 0.5
	settings.music_muted = true
	assert_float(AudioServer.get_bus_volume_db(war_music)).is_equal_approx(linear_to_db(0.5 * SettingsResource.MUSIC_BOOST), 0.01)
	assert_bool(AudioServer.is_bus_mute(war_music)).is_true()
	settings.music_volume = 1.0
	settings.music_muted = false
	assert_float(AudioServer.get_bus_volume_db(war_music)).is_equal_approx(linear_to_db(SettingsResource.MUSIC_BOOST), 0.01)
	assert_bool(AudioServer.is_bus_mute(war_music)).is_false()


func test_camera_shake_is_allowed_only_while_the_setting_is_on() -> void:
	var kept := SaveManager.settings
	SaveManager.settings = SettingsResource.new()
	assert_bool(SettingsResource.camera_shake_allowed()).is_true()
	SaveManager.settings.allow_camera_shake = false
	assert_bool(SettingsResource.camera_shake_allowed()).is_false()
	SaveManager.settings = kept


func test_the_very_first_start_of_the_game_is_fullscreen_but_never_from_the_editor_binary() -> void:
	assert_int(SettingsResource.new().screen_mode).is_equal(SettingsResource.ScreenMode.EXCLUSIVE_FULLSCREEN)
	assert_int(SettingsResource.first_screen_mode(false)).is_equal(SettingsResource.ScreenMode.EXCLUSIVE_FULLSCREEN)
	assert_int(SettingsResource.first_screen_mode(true)).is_equal(SettingsResource.ScreenMode.WINDOWED)


func test_a_saved_windowed_choice_is_kept_on_the_next_start() -> void:
	var path := "user://settings_resource_test.tres"
	var settings := SettingsResource.new()
	settings.screen_mode = SettingsResource.ScreenMode.WINDOWED
	assert_int(ResourceSaver.save(settings, path)).is_equal(OK)
	var loaded := SafeResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SettingsResource
	DirAccess.remove_absolute(path)
	assert_int(loaded.screen_mode).is_equal(SettingsResource.ScreenMode.WINDOWED)


func test_the_music_plays_twenty_percent_louder_than_the_slider_alone() -> void:
	var settings := SettingsResource.new()
	settings.music_volume = 1.0
	assert_float(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")))).is_equal_approx(1.2, 0.001)
