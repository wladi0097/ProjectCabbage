extends GdUnitTestSuite

const Signatures := preload("res://globalScripts/signatures.gd")

var _real_dir := ""


func before_test() -> void:
	_real_dir = Signatures.dir
	Signatures.dir = OS.get_temp_dir().path_join("cabbage_signatures_test")
	Signatures.clear()


func after_test() -> void:
	Signatures.clear()
	Signatures.dir = _real_dir


static func _scribble(from: Vector2, to: Vector2) -> Array[PackedVector2Array]:
	return [PackedVector2Array([from, (from + to) * 0.5 + Vector2(0, 12), to])]


func test_signing_a_boss_notice_saves_its_signature_as_a_transparent_png() -> void:
	Signatures.save("welcome", _scribble(Vector2(40, 320), Vector2(200, 340)))
	var path := Signatures.dir.path_join("welcome.png")
	assert_bool(FileAccess.file_exists(path)).is_true()
	var image := Image.load_from_file(path)
	assert_bool(image.detect_alpha() != Image.ALPHA_NONE).is_true()
	assert_float(image.get_pixel(0, 0).a).is_equal(0.0)  # Paper-free: the corner is clear.
	# Cropped round the ink: about 160 paper px wide at 2 px each, not the whole field.
	assert_int(image.get_width()).is_between(320, 360)
	var inked := 0
	for x in image.get_width():
		for y in image.get_height():
			if image.get_pixel(x, y).a > 0.9:
				inked += 1
	assert_int(inked).is_greater(500)  # The stroke itself is solid ink.


func test_signing_the_same_notice_again_overwrites_its_signature() -> void:
	Signatures.save("welcome", _scribble(Vector2(40, 320), Vector2(200, 340)))
	Signatures.save("welcome", _scribble(Vector2(40, 320), Vector2(100, 330)))
	assert_array(Array(Signatures.paths())).has_size(1)
	assert_int(Image.load_from_file(Signatures.dir.path_join("welcome.png")).get_width()).is_less(250)


func test_each_boss_notice_keeps_its_own_signature() -> void:
	Signatures.save("welcome", _scribble(Vector2(40, 320), Vector2(200, 340)))
	Signatures.save("supply_shock", _scribble(Vector2(40, 320), Vector2(200, 340)))
	assert_array(Array(Signatures.paths()).map(func(p: String) -> String: return p.get_file())).contains_exactly_in_any_order(["welcome.png", "supply_shock.png"])


func test_a_notice_left_without_ink_saves_nothing() -> void:
	Signatures.save("welcome", [] as Array[PackedVector2Array])
	assert_array(Array(Signatures.paths())).is_empty()


func test_a_new_game_clears_the_old_runs_signatures() -> void:
	Signatures.save("welcome", _scribble(Vector2(40, 320), Vector2(200, 340)))
	Signatures.clear()
	assert_array(Array(Signatures.paths())).is_empty()


func test_a_folder_that_cannot_be_written_is_skipped_quietly() -> void:
	Signatures.dir = "Z:/no/such/drive/signatures" if OS.has_feature("windows") else "/proc/no_signatures"
	Signatures.save("welcome", _scribble(Vector2(40, 320), Vector2(200, 340)))
	assert_array(Array(Signatures.paths())).is_empty()
	Signatures.dir = OS.get_temp_dir().path_join("cabbage_signatures_test")

