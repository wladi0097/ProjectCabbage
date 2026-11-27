extends GdUnitTestSuite

const SCENE := "res://entities/consolidated_readout/consolidated_readout.tscn"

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


func test_the_readout_shows_dollars_findings_cabbages_and_the_universe_share() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var save := SaveManager.save
	save.rocket_launched = true
	save.coins = 1600000
	save.findings = 900000
	save.stock = 49700
	save.universe_owned = 3.2e-20
	var readout: ConsolidatedReadout = auto_free((load(SCENE) as PackedScene).instantiate())
	add_child(readout)
	await await_idle_frame()
	var shown := []
	for line in ["Coins", "Findings", "Stock", "Universe"]:
		shown.append((readout.get_node("Lines/" + line) as Label3D).text)
	TranslationServer.set_locale(locale)
	assert_array(shown).is_equal(["$1.6M", "¶900K", "49.7K CABBAGES", "SHARE " + Num.percent(3.2e-20) + "%"])


func test_the_tape_prints_a_line_per_new_decimal_place() -> void:
	var save := SaveGame.new()
	save.universe_owned = 1e-28
	ConsolidatedReadout.print_places(save)
	assert_int(save.survey_tape.size()).is_equal(0)
	save.universe_owned = 3.2e-25
	ConsolidatedReadout.print_places(save)
	assert_array(Array(save.survey_tape)).is_equal([ConsolidatedReadout.place_line(1),
			ConsolidatedReadout.place_line(2), ConsolidatedReadout.place_line(3)])
	ConsolidatedReadout.print_places(save)
	assert_int(save.survey_tape.size()).is_equal(3)


func test_a_place_line_prints_the_share_at_that_place_with_every_leading_zero() -> void:
	assert_str(ConsolidatedReadout.place_line(1)).is_equal("0." + "0".repeat(26) + "1%")


func test_a_thirty_decimal_share_line_prints_on_one_line_of_the_paper() -> void:
	var readout: Node3D = auto_free(load(SCENE).instantiate())
	var paper := readout.get_node("Tape/Print") as Label3D
	var longest := "0." + "0".repeat(27) + "123%"  # 30 places, the longest the tape prints.
	var wide := paper.font.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, paper.font_size).x
	assert_float(wide).is_less_equal(paper.width)
	assert_int(paper.autowrap_mode).is_equal(TextServer.AUTOWRAP_WORD)  # Never broken mid-number.


func test_the_tape_keeps_only_its_last_forty_lines() -> void:
	var save := SaveGame.new()
	for k in 45:
		ConsolidatedReadout.tape(save, "LINE %d" % k)
	assert_int(save.survey_tape.size()).is_equal(ConsolidatedReadout.TAPE_KEEP)
	assert_str(save.survey_tape[0]).is_equal("LINE 5")


func test_the_seven_segment_glass_is_never_asked_for_a_v_it_cannot_draw() -> void:
	var locale := TranslationServer.get_locale()
	var save := SaveGame.new()
	save.universe_owned = 3.2e-20
	for lang: String in ["en", "de"]:
		TranslationServer.set_locale(lang)
		for line in ConsolidatedReadout.lines(save):
			assert_str(line.to_upper()).override_failure_message(lang + ": " + line).not_contains("V")
	TranslationServer.set_locale(locale)


func test_the_paper_shows_the_five_newest_lines_with_the_newest_at_the_slot() -> void:
	var lines := PackedStringArray()
	for k in 10:
		lines.append("LINE %d" % k)
	var text := ConsolidatedReadout.paper_text(lines)
	assert_str(text.get_slice("\n", 0)).is_equal("LINE 9")
	assert_int(text.get_slice_count("\n")).is_equal(5)


func test_the_tape_prints_with_the_view_closed_once_the_rocket_has_launched() -> void:
	var save := SaveManager.save
	save.rocket_launched = true
	save.universe_owned = 1e-26
	var readout: ConsolidatedReadout = auto_free((load(SCENE) as PackedScene).instantiate())
	add_child(readout)
	await await_idle_frame()
	await await_idle_frame()
	assert_int(save.survey_tape.size()).is_equal(2)
	assert_str((readout.get_node("Tape/Print") as Label3D).text.get_slice("\n", 0)).is_equal(ConsolidatedReadout.place_line(2))


## The readout, in (the rocket launched) or not yet, on a floor at y 0, with a coin pile to claim.
func _readout_on_desk(arrived: bool) -> ConsolidatedReadout:
	SaveManager.save.rocket_launched = arrived
	var floor_body: StaticBody3D = auto_free(StaticBody3D.new())
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	var readout: ConsolidatedReadout = auto_free((load(SCENE) as PackedScene).instantiate())
	readout.coin_pile = auto_free(CoinPile.new())
	add_child(readout)
	return readout


func test_a_cabbage_dropped_on_the_tape_paper_rolls_off_it() -> void:
	var readout := _readout_on_desk(true)
	await await_idle_frame()
	var paper := readout.get_node("Tape/Paper") as MeshInstance3D
	var cabbage: RigidBody3D = auto_free(RigidBody3D.new())
	var ball := CollisionShape3D.new()
	ball.shape = SphereShape3D.new()
	(ball.shape as SphereShape3D).radius = 0.11
	cabbage.add_child(ball)
	cabbage.mass = 0.5
	cabbage.angular_damp = 4.0  # The cabbage's own damping (cabbage.tscn).
	cabbage.linear_damp = 0.3
	add_child(cabbage)
	cabbage.global_position = paper.global_transform * Vector3(0, 0.15, 0)  # Over the paper's middle.
	for _frame in 240:  # 4 s of fixed physics steps: the count, not the clock.
		await get_tree().physics_frame
	var local := paper.global_transform.affine_inverse() * cabbage.global_position
	var half := (paper.mesh as BoxMesh).size * 0.5
	assert_bool(absf(local.x) < half.x and absf(local.z) < half.z).override_failure_message("still on the paper at %s" % local).is_false()


func test_the_tape_paper_stops_nothing_before_the_readout_is_in() -> void:
	var readout := _readout_on_desk(false)
	await await_idle_frame()
	assert_bool((readout.get_node("Tape/Paper/Body/Shape") as CollisionShape3D).disabled).is_true()
	assert_array(readout.coin_pile.keep_clear).is_empty()


func test_once_the_readout_is_in_no_coin_lands_on_its_tape_paper() -> void:
	var readout := _readout_on_desk(true)
	await await_idle_frame()
	assert_bool((readout.get_node("Tape/Paper/Body/Shape") as CollisionShape3D).disabled).is_false()
	var tape := readout.paper_cells()
	assert_bool(tape.has_area()).is_true()
	assert_array(readout.coin_pile.keep_clear).contains([tape])
	var centre := Vector2i((Vector2(tape.position) + Vector2(tape.size) * 0.5).floor())
	for i in 30:
		var cell := CoinPile.stack_cell({}, centre, CoinPile.MAX_STACK, tape.grow(4), readout.coin_pile.keep_clear)
		assert_bool(tape.has_point(cell)).is_false()
