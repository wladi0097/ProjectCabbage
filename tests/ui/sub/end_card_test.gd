extends GdUnitTestSuite

const SCENE := "res://ui/sub/end_card.tscn"
const TallyTest := preload("res://tests/entities/tally_machine/tally_machine_test.gd")  # _peak_db


func after_test() -> void:
	Engine.time_scale = 1.0


func test_the_end_card_holds_the_logo_five_seconds_before_the_credits_roll_slowly() -> void:
	var at := EndCard.timeline()
	assert_float(at.scroll - at.logo_full).is_equal_approx(5.0, 0.001)  # The logo holds 5 s.
	assert_float(EndCard.SPEED).is_between(25.0, 40.0)
	assert_float(at.thud).is_less(at.logo_in)
	assert_float(at.thud).is_greater(0.0)


func test_the_end_card_rolls_the_same_credits_as_the_credits_menu() -> void:
	var card: EndCard = auto_free(load(SCENE).instantiate())
	add_child(card)
	var lines := card.get_node("Roll/Credits").get_children().filter(func(n: Node) -> bool: return n is Label).map(func(l: Label) -> String: return l.text)
	assert_array(lines).contains(["MADE BY", "No more Sleep"])
	assert_str(lines[-1]).is_equal("THANK YOU FOR YOUR COOPERATION.")


func test_the_end_card_says_finished_once_the_credits_are_through() -> void:
	var card: EndCard = auto_free(load(SCENE).instantiate())
	add_child(card)
	Engine.time_scale = 100.0
	card.play()
	await await_signal_on(card, "finished", [], 5000)
	Engine.time_scale = 1.0
	assert_float(card.get_node("Roll/Logo").modulate.a).is_equal_approx(1.0, 0.01)


func test_the_credits_stop_with_the_closing_line_in_the_middle_of_the_screen() -> void:
	var card: EndCard = auto_free(load(SCENE).instantiate())
	add_child(card)
	Engine.time_scale = 100.0
	card.play()
	await await_signal_on(card, "finished", [], 5000)
	var closing: Label = card.get_node("Roll/Credits/Closing")
	var middle := closing.get_global_rect().get_center().y
	assert_float(middle).is_equal_approx(card.get_viewport().get_visible_rect().size.y * 0.5, 1.0)


func test_holding_a_key_rolls_the_credits_eight_times_as_fast_but_not_the_logo() -> void:
	var card: EndCard = auto_free(load(SCENE).instantiate())
	add_child(card)
	Input.parse_input_event(_space(true))
	Input.flush_buffered_events()
	assert_float(card.speed()).is_equal(0.0)  # The logo's hold: nothing rolls.
	card.scrolling = true
	assert_float(card.speed()).is_equal(EndCard.SPEED * 8.0)
	Input.parse_input_event(_space(false))
	Input.flush_buffered_events()
	assert_float(card.speed()).is_equal(EndCard.SPEED)
	card.scrolling = false


static func _space(down: bool) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.physical_keycode = KEY_SPACE
	key.pressed = down
	return key


func test_holding_a_mouse_button_rolls_the_credits_eight_times_as_fast_too() -> void:
	var card: EndCard = auto_free(load(SCENE).instantiate())
	add_child(card)
	card.scrolling = true
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	assert_float(card.speed()).is_equal(EndCard.SPEED * 8.0)
	var up := click.duplicate() as InputEventMouseButton
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	assert_float(card.speed()).is_equal(EndCard.SPEED)
	card.scrolling = false


func test_the_audio_speeds_up_with_the_fast_credits_eased_and_comes_back_down() -> void:
	var rate := EndCard.rate_toward(1.0, true, EndCard.RATE_EASE / 2.0)
	assert_float(rate).is_greater(1.0)
	assert_float(rate).is_less(EndCard.FAST)  # Eased, no jump.
	rate = EndCard.rate_toward(rate, true, EndCard.RATE_EASE)
	assert_float(rate).is_equal(EndCard.FAST)
	rate = EndCard.rate_toward(rate, false, EndCard.RATE_EASE)
	assert_float(rate).is_equal(1.0)


func test_a_song_from_the_radio_plays_under_the_credits_and_the_logo_comes_with_a_sound() -> void:
	var list := EndCard.songs()
	assert_array(list).is_not_empty()
	assert_str(EndCard.pick_song(list, 0.0)).is_equal(list[0])
	assert_str(EndCard.pick_song(list, 0.9999)).is_equal(list[-1])
	assert_str(EndCard.pick_song(PackedStringArray(), 0.5)).is_empty()
	var card: EndCard = auto_free(load(SCENE).instantiate())
	assert_str(str((card.get_node("Song") as AudioStreamPlayer).bus)).is_equal("Music")
	assert_object((card.get_node("LogoSwell") as AudioStreamPlayer).stream).is_not_null()


func test_a_handed_in_player_follows_the_credits_speed() -> void:
	var card: EndCard = auto_free(load(SCENE).instantiate())
	add_child(card)
	var hum: AudioStreamPlayer = auto_free(AudioStreamPlayer.new())
	hum.pitch_scale = 1.15
	card.pitched = [hum]
	card.rate = EndCard.FAST
	card.scrolling = false
	card._process(0.0)
	assert_float(hum.pitch_scale).is_equal_approx(1.15 * EndCard.FAST, 0.001)
	card._process(1.0)  # Not rolling: back down.
	assert_float(hum.pitch_scale).is_equal_approx(1.15, 0.001)


func test_qa_names_and_music_titles_lie_in_rows_of_three_and_the_rest_one_per_line() -> void:
	assert_bool(EndCard.in_columns("QA", "Michael L.")).is_true()
	assert_bool(EndCard.in_columns("Music", "\"Jazz Brunch\"")).is_true()
	assert_bool(EndCard.in_columns("Music", "Kevin MacLeod (incompetech.com)")).is_false()
	assert_bool(EndCard.in_columns("Music", "Licensed under Creative Commons: By Attribution 4.0 License")).is_false()
	assert_bool(EndCard.in_columns("Fonts", "Oswald by Vernon Adams, Kalapi Gajjar, Cyreal")).is_false()
	var card: EndCard = auto_free(load(SCENE).instantiate())
	add_child(card)
	var grids := card.find_children("*", "GridContainer", true, false)
	assert_int(grids.size()).is_equal(2)  # QA's, the music's.
	for grid: GridContainer in grids:
		assert_int(grid.columns).is_equal(3)


func test_the_studio_logo_stands_in_the_made_by_section_of_the_roll() -> void:
	var card: EndCard = auto_free(load(SCENE).instantiate())
	add_child(card)
	var credits := card.get_node("Roll/Credits")
	var logos := credits.get_children().filter(func(n: Node) -> bool: return n is TextureRect)
	assert_int(logos.size()).is_equal(1)
	var logo := logos[0] as TextureRect
	assert_str(logo.texture.resource_path).is_equal("res://assets/sprites/ui/no_more_sleep_logo.png")
	var heading := credits.get_children().filter(func(n: Node) -> bool: return n is Label and n.text == "MADE BY")[0] as Node
	assert_int(logo.get_index()).is_equal(heading.get_index() + 1)  # Right under MADE BY.


func test_the_credits_start_right_under_the_logo_dark_and_fade_in_as_the_roll_starts() -> void:
	var card: EndCard = auto_free(load(SCENE).instantiate())
	add_child(card)
	assert_float((card.get_node("Roll/Gap") as Control).custom_minimum_size.y).is_less(100.0)  # Not a screen away.
	var credits := card.get_node("Roll/Credits") as Control
	var at := EndCard.timeline()
	Engine.time_scale = 10.0
	card.play()
	await get_tree().create_timer(at.scroll - EndCard.CREDITS_LEAD - 0.3).timeout
	var during_hold := credits.modulate.a
	# 0.8 s of slack (0.08 s real at 10x): a loaded full run drops frames and missed a 0.3 s margin.
	await get_tree().create_timer(EndCard.CREDITS_LEAD + EndCard.CREDITS_IN + 0.8).timeout
	Engine.time_scale = 1.0
	assert_float(during_hold).is_equal(0.0)  # Dark through the logo's hold.
	assert_float(credits.modulate.a).is_equal_approx(1.0, 0.01)  # In just after the roll starts.
	assert_float(EndCard.CREDITS_IN).is_between(0.3, 1.0)  # A short fade, not a pop.
	card.scrolling = false


func test_the_credit_roll_shows_every_saved_signature_on_alternating_sides() -> void:
	var Signatures := preload("res://globalScripts/signatures.gd")
	var real_dir := Signatures.dir
	Signatures.dir = OS.get_temp_dir().path_join("cabbage_end_card_signatures_test")
	Signatures.clear()
	for id in ["welcome", "supply_shock", "moon"]:
		Signatures.save(id, [PackedVector2Array([Vector2(40, 320), Vector2(120, 345), Vector2(200, 330)])] as Array[PackedVector2Array])
	var card: EndCard = auto_free(load(SCENE).instantiate())
	add_child(card)
	card.visible = true  # As play() shows it: a hidden roll is never laid out.
	var gap := card.get_node("Roll/Credits/ClosingGap") as Control
	for i in 10:  # The credits laid out (deferred sorts).
		if gap.position.y > 0.0:
			break
		await get_tree().process_frame
	card._add_signatures()
	Signatures.clear()
	Signatures.dir = real_dir
	var sprites := card.get_node("Roll/Credits/Signatures").get_children()
	assert_int(sprites.size()).is_equal(3)
	var width := (card.get_node("Roll/Credits") as Control).size.x
	var ys: Array[float] = []
	for i in sprites.size():
		var at := (sprites[i] as Sprite2D).position
		assert_bool(at.x < width * 0.3 if i % 2 == 0 else at.x > width * 0.7).is_true()  # Left, right, left.
		ys.append(at.y)
	assert_bool(ys[0] < ys[1] and ys[1] < ys[2]).is_true()  # Spread down the roll.
	assert_float(ys[2]).is_less(gap.position.y)


func test_signatures_lie_clear_of_the_credits_column_slightly_tilted() -> void:
	var spots := EndCard.signature_spots(6, 3000.0, 1920.0)
	for spot: Dictionary in spots:
		var x: float = spot.at.x
		assert_bool(x < 1920.0 * 0.25 or x > 1920.0 * 0.75).is_true()
		assert_float(absf(spot.tilt)).is_less_equal(deg_to_rad(EndCard.SIGN_TILT))
	assert_bool(spots.any(func(s: Dictionary) -> bool: return absf(s.tilt) > 0.01)).is_true()  # Not all straight.


func test_with_no_signatures_the_roll_is_as_before() -> void:
	var Signatures := preload("res://globalScripts/signatures.gd")
	var real_dir := Signatures.dir
	Signatures.dir = OS.get_temp_dir().path_join("cabbage_end_card_no_signatures_test")
	var card: EndCard = auto_free(load(SCENE).instantiate())
	add_child(card)
	card._add_signatures()
	Signatures.dir = real_dir
	assert_int(card.get_node("Roll/Credits/Signatures").get_child_count()).is_equal(0)


func test_the_last_beat_is_a_heavy_ledger_slam_loud_enough_to_hear_clearly() -> void:
	var card: EndCard = auto_free(load(SCENE).instantiate())
	var thud := card.get_node("Thud") as AudioStreamPlayer
	assert_str(thud.stream.resource_path).contains("end_slam")
	var level := TallyTest._peak_db(thud.stream.resource_path) + thud.volume_db
	assert_float(level).is_greater(-8.0)
	assert_float(thud.stream.get_length()).is_greater(1.5)  # The hall rings on after the slam.
