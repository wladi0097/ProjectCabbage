extends GdUnitTestSuite

const Mat := preload("res://entities/desk_mat/desk_mat.gd")
const SCENE := "res://entities/desk_mat/desk_mat.tscn"

var _real: SaveGame


func before_test() -> void:
	_real = SaveManager.save


func after_test() -> void:
	SaveManager.save = _real
	Mat.show_dye(Mat.SAGE)


func _save(reports: Array) -> SaveGame:
	var save := SaveGame.new()
	save.reports = PackedStringArray(reports)
	return save


func _desk(report: BossReport = null) -> Mat:
	var desk: Mat = auto_free(load(SCENE).instantiate())
	desk.report = report
	add_child(desk)
	return desk


func test_the_mat_keeps_its_own_grey_sage_leather_before_any_promotion() -> void:
	assert_object(Mat.dye_of(_save(["welcome"]))).is_equal(Mat.SAGE)
	# DeskMat.SAGE is the shader's `sage` (the texture's own leather): with it as the dye nothing changes.
	var sage := "uniform vec3 sage : source_color = vec3(%s, %s, %s);" % [
			snappedf(Mat.SAGE.r, 0.0001), snappedf(Mat.SAGE.g, 0.0001), snappedf(Mat.SAGE.b, 0.0001)]
	assert_str(Mat.MAT.shader.code).contains(sage)


func test_a_manager_works_on_oxblood_and_the_head_of_acquisitions_on_ink_navy() -> void:
	assert_object(Mat.dye_of(_save(["welcome", "promotion"]))).is_equal(Mat.RANKS.promotion)
	assert_object(Mat.dye_of(_save(["welcome", "promotion", "invest_in_growth"]))).is_equal(Mat.RANKS.invest_in_growth)


func test_every_rank_colour_stays_dark_so_the_cabbage_is_the_brightest_thing_on_the_mat() -> void:
	for id: String in Mat.RANKS:
		var dye: Color = Mat.RANKS[id]
		assert_float(dye.v).override_failure_message(id + " is too bright").is_less_equal(0.2)


func test_a_loaded_game_shows_its_rank_colour_at_once_without_a_soak() -> void:
	SaveManager.save = _save(["welcome", "promotion", "invest_in_growth"])
	_desk()
	assert_object(Mat.MAT.get_shader_parameter(&"dye_from")).is_equal(Mat.RANKS.invest_in_growth)
	assert_object(Mat.MAT.get_shader_parameter(&"dye_to")).is_equal(Mat.RANKS.invest_in_growth)
	assert_float(Mat.MAT.get_shader_parameter(&"progress")).is_equal(0.0)


func test_a_promotion_filed_live_soaks_the_new_colour_over_the_old_with_a_sound() -> void:
	SaveManager.save = _save(["welcome"])
	var boss: BossReport = auto_free(load("res://entities/boss_report/boss_report.tscn").instantiate())
	var desk := _desk(boss)
	SaveManager.save.file_report("promotion")
	boss.filed.emit("promotion")
	assert_object(Mat.MAT.get_shader_parameter(&"dye_from")).is_equal(Mat.SAGE)
	assert_object(Mat.MAT.get_shader_parameter(&"dye_to")).is_equal(Mat.RANKS.promotion)
	assert_bool((desk.get_node("Dye") as AudioStreamPlayer3D).playing).is_true()
	desk._soak.custom_step(Mat.SOAK_TIME + 0.1)
	assert_object(Mat.MAT.get_shader_parameter(&"dye_from")).is_equal(Mat.RANKS.promotion)
	assert_float(Mat.MAT.get_shader_parameter(&"progress")).is_equal(0.0)


func test_any_other_filed_report_leaves_the_mat_alone() -> void:
	SaveManager.save = _save([])
	var boss: BossReport = auto_free(load("res://entities/boss_report/boss_report.tscn").instantiate())
	var desk := _desk(boss)
	boss.filed.emit("welcome")
	assert_object(desk._soak).is_null()
	assert_object(Mat.MAT.get_shader_parameter(&"dye_to")).is_equal(Mat.SAGE)
