extends GdUnitTestSuite

const SCENE := "res://entities/components/digital_readout.tscn"
const CABBAGE := Color(0.48, 0.75, 0.26)
const GameLocales := preload("res://tests/game_locales.gd")
## Every readout on the desk: its scene and the readout's path in it.
const HOSTS: Array[Dictionary] = [
	{scene = "res://worlds/MainStoryWorld.tscn", path = "CabbageFeeder/Model/Readout"},
	{scene = "res://entities/tally_machine/tally_machine.tscn", path = "Readout"},
	{scene = "res://entities/tally_machine/findings_counter.tscn", path = "Readout"},
]
## Amounts from an empty count to the largest int, through every suffix.
const AMOUNTS: Array[int] = [0, 7, 999, 12_500, 2_200_000, 1_200_000_000, 987_600_000_000_000, 9223372036854775807]
## The least dark glass left between the figures (or their ghost cells) and either edge of the window (m).
const MARGIN := 0.005

var _real_save: SaveGame
var _locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	SaveManager.save = SaveGame.new()
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	SaveManager.save = _real_save
	TranslationServer.set_locale(_locale)


func _readout() -> DigitalReadout:
	var readout: DigitalReadout = auto_free((load(SCENE) as PackedScene).instantiate())
	readout.mark = "$"
	add_child(readout)
	return readout


func _stamp() -> void:
	SaveManager.save.stamped.append(DigitalReadout.CARD)


func test_the_readout_stays_dark_until_print_larger_numbers_is_stamped() -> void:
	var readout := _readout()
	readout.show_value(1234)
	assert_bool(readout.visible).is_false()
	_stamp()
	readout.show_value(1234)
	assert_bool(readout.visible).is_true()


func test_a_loaded_save_with_the_card_shows_the_readout_at_once() -> void:
	_stamp()
	assert_bool(_readout().visible).is_true()


func test_the_readout_prints_the_value_as_num_text_after_its_sign() -> void:
	_stamp()
	var readout := _readout()
	readout.show_value(1234567)
	assert_str((readout.get_node("Figures/Ink") as Label3D).text).is_equal("$" + Num.text(1234567)).is_equal("$1.2M")


func test_in_german_the_readout_writes_a_decimal_comma() -> void:
	_stamp()
	var readout := _readout()
	TranslationServer.set_locale("de")
	readout.show_value(1234567)
	assert_str((readout.get_node("Figures/Ink") as Label3D).text).is_equal("$1,2M")


func test_the_readout_keeps_counting_past_999_999_999() -> void:
	_stamp()
	var readout := _readout()
	readout.show_value(4500000000)
	assert_str((readout.get_node("Figures/Ink") as Label3D).text).is_equal("$4.5B")
	readout.show_value(12000000000000)
	assert_str((readout.get_node("Figures/Ink") as Label3D).text).is_equal("$12T")


func test_stamped_live_the_figures_flicker_on_in_about_half_a_second() -> void:
	var total := 0.0
	for span in DigitalReadout.FLICKER:
		total += span
	assert_float(total).is_between(0.4, 0.6)
	var readout := _readout()
	_stamp()
	readout.show_value(5)
	var ink := readout.get_node("Figures/Ink") as Label3D
	# The flicker's own clock, stepped by hand (no real frames pass: the same under any load).
	readout.flicker_tween.custom_step(0.01)
	assert_bool(ink.visible).is_false()
	readout.flicker_tween.custom_step(0.29)
	assert_bool(readout.flicker_tween.is_running()).is_true()
	readout.flicker_tween.custom_step(0.4)
	assert_bool(ink.visible).is_true()
	assert_bool(readout.flicker_tween.is_running()).is_false()


func test_the_readout_green_is_pale_and_never_as_saturated_as_the_cabbage() -> void:
	assert_float(DigitalReadout.INK.s).is_less(CABBAGE.s * 0.6)
	assert_float(DigitalReadout.INK.v).is_greater(0.8)
	assert_bool((auto_free(load(SCENE).instantiate()).get_node("Figures/Ink") as Label3D).modulate.is_equal_approx(DigitalReadout.INK)).is_true()


func test_the_ghost_layer_lights_every_cell_of_the_window_right_aligned_with_the_figures() -> void:
	assert_str(DigitalReadout.ghost_for("$4.5B", 6)).is_equal("~.".repeat(6))
	assert_str(DigitalReadout.ghost_for("$4.5B", 2)).is_equal("~.".repeat(4))  # Never fewer cells than figures.
	assert_str(DigitalReadout.ghost_for("¶12", 5)).is_equal("~.~.¶~.~.")
	_stamp()
	var readout := _readout()
	readout.show_value(4500000000)
	assert_str((readout.get_node("Figures/Ghost") as Label3D).text).is_equal(DigitalReadout.ghost_for("$4.5B", readout.cells))


func test_the_readout_font_draws_every_character_it_prints() -> void:
	var font := (auto_free(load(SCENE).instantiate()).get_node("Figures/Ink") as Label3D).font
	var dseg: Font = (font as FontVariation).base_font
	for c in "0123456789KMBTQ$.,~":
		assert_bool(dseg.has_char(c.unicode_at(0))).override_failure_message(c).is_true()
	assert_bool(font.fallbacks.any(func(f: Font) -> bool: return f.has_char("¶".unicode_at(0)))).is_true()


## The readout's glass in its figures' frame (the figures' right edge at x 0, centred on y 0).
static func _glass_in_figures(readout: DigitalReadout) -> Transform3D:
	return (readout.get_node("Figures") as Node3D).transform.affine_inverse() * (readout.get_node("Glass") as Node3D).transform


func test_every_readout_glass_is_one_flat_window_behind_its_figures_and_centred_on_them() -> void:
	for host in HOSTS:
		var root: Node = load(host.scene).instantiate()
		var readout: DigitalReadout = root.get_node(host.path)
		var glass := _glass_in_figures(readout)
		var which: String = host.scene.get_file()
		# Its face lies in the figures' plane (no tilt between them), so the window reads as one pane.
		assert_float(absf(glass.basis.x.normalized().x)).override_failure_message(which).is_greater(0.999)
		assert_float(absf(glass.basis.y.normalized().y)).override_failure_message(which).is_greater(0.999)
		assert_float(glass.origin.y).override_failure_message(which).is_between(-0.002, 0.002)
		assert_float(glass.origin.z + glass.basis.z.length() / 2.0).override_failure_message(which).is_less(0.0)
		root.free()


func test_every_readout_prints_inside_its_glass_at_every_magnitude_in_every_language() -> void:
	var problems: Array[String] = []
	for host in HOSTS:
		var root: Node = load(host.scene).instantiate()
		var readout: DigitalReadout = root.get_node(host.path)
		var ink: Label3D = readout.get_node("Figures/Ink")
		var glass := _glass_in_figures(readout)
		var left := glass.origin.x - glass.basis.x.length() / 2.0
		var right := glass.origin.x + glass.basis.x.length() / 2.0
		for locale in GameLocales.all():
			for amount in AMOUNTS:
				var shown := readout.mark + Num.text(amount, locale)
				# The figures and the ghost cells behind them, right-aligned on x 0, clear of both glass edges.
				for line: String in [shown, DigitalReadout.ghost_for(shown, readout.cells)]:
					var wide := ink.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, ink.font_size).x * ink.pixel_size
					if right < MARGIN or -wide < left + MARGIN:
						problems.append("%s %s: \"%s\" spans %.3f..0 m in glass %.3f..%.3f m" % [locale, host.scene.get_file(), line, -wide, left, right])
		root.free()
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


func test_the_cabbage_readout_glass_covers_the_chute_counters_drum_window_end_to_end_and_centred() -> void:
	var world: Node = load("res://worlds/MainStoryWorld.tscn").instantiate()
	var readout: DigitalReadout = world.get_node("CabbageFeeder/Model/Readout")
	var mesh := (world.get_node("CabbageFeeder/Model").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	# Model space -> the glass box's own (a unit cube: ±0.5 is its edge); the armature sits at the model's origin.
	var to_glass := (readout.get_node("Glass") as Node3D).transform.affine_inverse() * readout.transform.affine_inverse()
	var low := Vector3.INF
	var high := -Vector3.INF
	# Surface 0 of supply_ramp.blend is the six stock drums, in the window between its caps and rails.
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		low = low.min(to_glass * v)
		high = high.max(to_glass * v)
	assert_float(low.x).is_greater_equal(-0.5)
	assert_float(high.x).is_less_equal(0.5)
	assert_float((low.x + high.x) / 2.0).is_between(-0.05, 0.05)
	# The drums' axle sits a little off the window's middle; the glass straddles it (it covered the bottom
	# rail and left the drums' tops bare when a third of its height off).
	assert_float((low.y + high.y) / 2.0).is_between(-0.25, 0.25)
	world.free()
